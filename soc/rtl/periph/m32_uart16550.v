`default_nettype none

module m32_uart16550 (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        mmio_valid,
    input  wire        mmio_we,
    input  wire [3:0]  mmio_wstrb,
    input  wire [4:0]  mmio_addr,
    input  wire [31:0] mmio_wdata,
    output reg  [31:0] mmio_rdata,

    input  wire        rx_valid,
    input  wire [7:0]  rx_data,
    input  wire        rx_error,
    input  wire        tx_ready,
    output reg         tx_valid,
    output reg  [7:0]  tx_data,

    output wire        irq,
    output wire [15:0] clks_per_bit
);
    localparam [2:0] REG_RBR_THR_DLL = 3'd0;
    localparam [2:0] REG_IER_DLM     = 3'd1;
    localparam [2:0] REG_IIR_FCR     = 3'd2;
    localparam [2:0] REG_LCR         = 3'd3;
    localparam [2:0] REG_MCR         = 3'd4;
    localparam [2:0] REG_LSR         = 3'd5;
    localparam [2:0] REG_MSR         = 3'd6;
    localparam [2:0] REG_SCR         = 3'd7;

    localparam [4:0] FIFO_DEPTH_COUNT = 5'd16;
    localparam [2:0] IIR_ID_MODEM     = 3'b000;
    localparam [2:0] IIR_ID_THRE      = 3'b001;
    localparam [2:0] IIR_ID_RX_DATA   = 3'b010;
    localparam [2:0] IIR_ID_LINE      = 3'b011;
    localparam [2:0] IIR_ID_TIMEOUT   = 3'b110;

    reg [7:0] rx_fifo_data [0:15];
    reg [3:0] rx_rd_ptr;
    reg [3:0] rx_wr_ptr;
    reg [4:0] rx_count;

    reg [7:0] tx_fifo_data [0:15];
    reg [3:0] tx_rd_ptr;
    reg [3:0] tx_wr_ptr;
    reg [4:0] tx_count;

    reg [7:0] dll;
    reg [7:0] dlm;
    reg [3:0] ier;
    reg       fifo_enable;
    reg [1:0] fcr_trigger_sel;
    reg [7:0] lcr;
    reg [4:0] mcr;
    reg [7:0] scr;

    reg       lsr_oe;
    reg       lsr_pe;
    reg       lsr_fe;
    reg       lsr_bi;
    reg       lsr_fifo_error;
    reg       thre_irq_pending;
    reg       timeout_pending;
    reg [31:0] stale_count;

    wire [2:0] reg_sel = mmio_addr[4:2];
    wire       dlab = lcr[7];
    wire       mmio_read = mmio_valid && !mmio_we;
    wire       mmio_write = mmio_valid && mmio_we;
    wire       byte_write = mmio_write && mmio_wstrb[0];
    wire       rbr_read = mmio_read && (reg_sel == REG_RBR_THR_DLL) && !dlab;
    wire       iir_read = mmio_read && (reg_sel == REG_IIR_FCR);
    wire       lsr_read = mmio_read && (reg_sel == REG_LSR);
    wire       msr_read = mmio_read && (reg_sel == REG_MSR);
    wire       thr_write = byte_write && (reg_sel == REG_RBR_THR_DLL) && !dlab;
    wire       fcr_write = byte_write && (reg_sel == REG_IIR_FCR);

    /* verilator lint_off UNUSEDSIGNAL */
    wire [28:0] unused_mmio_inputs = {mmio_wstrb[3:1], mmio_addr[1:0], mmio_wdata[31:8]};
    /* verilator lint_on UNUSEDSIGNAL */

    wire       rx_empty = (rx_count == 5'd0);
    wire       rx_full = (rx_count == FIFO_DEPTH_COUNT);
    wire       tx_empty = (tx_count == 5'd0);
    wire       tx_full = (tx_count == FIFO_DEPTH_COUNT);
    wire       tx_has_room = !tx_full;
    wire       tx_fire = tx_ready && !tx_empty && !mcr[4];
    wire       loop_fire = !tx_empty && mcr[4] && !rx_full;
    wire       tx_pop = tx_fire || loop_fire;
    wire       rx_ext_push = rx_valid && !rx_full;
    wire       rx_loop_push = loop_fire;
    wire       rx_push = rx_ext_push || rx_loop_push;
    wire       rx_pop = rbr_read && !rx_empty;

    wire [7:0] rx_push_data = rx_loop_push ? tx_fifo_data[tx_rd_ptr] : rx_data;
    wire       rx_push_error = rx_loop_push ? 1'b0 : rx_error;

    wire [4:0] trigger_level =
        (fcr_trigger_sel == 2'b00) ? 5'd1 :
        (fcr_trigger_sel == 2'b01) ? 5'd4 :
        (fcr_trigger_sel == 2'b10) ? 5'd8 : 5'd14;

    wire       line_irq_active = lsr_oe || lsr_pe || lsr_fe || lsr_bi;
    wire       rx_data_irq_active = (rx_count >= trigger_level);
    wire       timeout_irq_active = fifo_enable && timeout_pending && !rx_empty && (rx_count < trigger_level);
    wire       thre_irq_active = thre_irq_pending && tx_has_room;
    wire       modem_irq_active = 1'b0;

    wire       line_irq_enabled = ier[2] && line_irq_active;
    wire       rx_data_irq_enabled = ier[0] && rx_data_irq_active;
    wire       timeout_irq_enabled = ier[0] && timeout_irq_active;
    wire       thre_irq_enabled = ier[1] && thre_irq_active;
    wire       modem_irq_enabled = ier[3] && modem_irq_active;

    wire [2:0] iir_id =
        line_irq_enabled    ? IIR_ID_LINE :
        rx_data_irq_enabled ? IIR_ID_RX_DATA :
        timeout_irq_enabled ? IIR_ID_TIMEOUT :
        thre_irq_enabled    ? IIR_ID_THRE :
        modem_irq_enabled   ? IIR_ID_MODEM : 3'b000;
    wire       iir_pending = line_irq_enabled || rx_data_irq_enabled || timeout_irq_enabled ||
                             thre_irq_enabled || modem_irq_enabled;
    wire [7:0] iir_value = {fifo_enable, fifo_enable, 2'b00, iir_id, !iir_pending};
    wire [7:0] rbr_value = rx_empty ? 8'b0 : rx_fifo_data[rx_rd_ptr];
    wire [7:0] lsr_value = {
        lsr_fifo_error,
        tx_ready && tx_empty,
        tx_has_room,
        lsr_bi,
        lsr_fe,
        lsr_pe,
        lsr_oe,
        !rx_empty
    };
    wire [15:0] divisor = {dlm, dll};
    wire [31:0] timeout_limit = {16'b0, clks_per_bit} * 32'd40;

    assign clks_per_bit = divisor << 4;
    assign irq = !iir_value[0];

    always @* begin
        case (reg_sel)
            REG_RBR_THR_DLL: begin
                if (dlab) begin
                    mmio_rdata = {24'b0, dll};
                end else begin
                    mmio_rdata = {24'b0, rbr_value};
                end
            end
            REG_IER_DLM: begin
                if (dlab) begin
                    mmio_rdata = {24'b0, dlm};
                end else begin
                    mmio_rdata = {28'b0, ier};
                end
            end
            REG_IIR_FCR: mmio_rdata = {24'b0, iir_value};
            REG_LCR:     mmio_rdata = {24'b0, lcr};
            REG_MCR:     mmio_rdata = {27'b0, mcr};
            REG_LSR:     mmio_rdata = {24'b0, lsr_value};
            REG_MSR:     mmio_rdata = 32'b0;
            REG_SCR:     mmio_rdata = {24'b0, scr};
            default:     mmio_rdata = 32'b0;
        endcase
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            rx_rd_ptr <= 4'b0;
            rx_wr_ptr <= 4'b0;
            rx_count <= 5'b0;
            tx_rd_ptr <= 4'b0;
            tx_wr_ptr <= 4'b0;
            tx_count <= 5'b0;
            dll <= 8'd27;
            dlm <= 8'd0;
            ier <= 4'b0;
            fifo_enable <= 1'b0;
            fcr_trigger_sel <= 2'b00;
            lcr <= 8'b0;
            mcr <= 5'b0;
            scr <= 8'b0;
            lsr_oe <= 1'b0;
            lsr_pe <= 1'b0;
            lsr_fe <= 1'b0;
            lsr_bi <= 1'b0;
            lsr_fifo_error <= 1'b0;
            thre_irq_pending <= 1'b1;
            timeout_pending <= 1'b0;
            stale_count <= 32'b0;
            tx_valid <= 1'b0;
            tx_data <= 8'b0;
        end else begin
            tx_valid <= 1'b0;

            if (byte_write) begin
                case (reg_sel)
                    REG_RBR_THR_DLL: begin
                        if (dlab) begin
                            dll <= mmio_wdata[7:0];
                        end
                    end
                    REG_IER_DLM: begin
                        if (dlab) begin
                            dlm <= mmio_wdata[7:0];
                        end else begin
                            ier <= mmio_wdata[3:0];
                        end
                    end
                    REG_IIR_FCR: begin
                        fifo_enable <= mmio_wdata[0];
                        fcr_trigger_sel <= mmio_wdata[7:6];
                    end
                    REG_LCR: lcr <= mmio_wdata[7:0];
                    REG_MCR: mcr <= mmio_wdata[4:0];
                    REG_SCR: scr <= mmio_wdata[7:0];
                    default: begin end
                endcase
            end

            if (fcr_write && mmio_wdata[1]) begin
                rx_rd_ptr <= 4'b0;
                rx_wr_ptr <= 4'b0;
                rx_count <= 5'b0;
                timeout_pending <= 1'b0;
            end else if (rx_push || rx_pop) begin
                if (rx_push) begin
                    rx_fifo_data[rx_wr_ptr] <= rx_push_data;
                    rx_wr_ptr <= rx_wr_ptr + 4'd1;
                end
                if (rx_pop) begin
                    rx_rd_ptr <= rx_rd_ptr + 4'd1;
                end
                case ({rx_push, rx_pop})
                    2'b10: rx_count <= rx_count + 5'd1;
                    2'b01: rx_count <= rx_count - 5'd1;
                    default: begin end
                endcase
            end

            if ((rx_valid && rx_full) || (mcr[4] && !tx_empty && rx_full)) begin
                lsr_oe <= 1'b1;
            end
            if (rx_push_error) begin
                lsr_fe <= 1'b1;
                lsr_fifo_error <= 1'b1;
            end
            if (lsr_read) begin
                lsr_oe <= 1'b0;
                lsr_pe <= 1'b0;
                lsr_fe <= 1'b0;
                lsr_bi <= 1'b0;
                lsr_fifo_error <= 1'b0;
            end

            if (fcr_write && mmio_wdata[2]) begin
                tx_rd_ptr <= 4'b0;
                tx_wr_ptr <= 4'b0;
                tx_count <= 5'b0;
                thre_irq_pending <= 1'b1;
            end else begin
                if (thr_write && !tx_full) begin
                    tx_fifo_data[tx_wr_ptr] <= mmio_wdata[7:0];
                    tx_wr_ptr <= tx_wr_ptr + 4'd1;
                end
                if (tx_pop) begin
                    tx_rd_ptr <= tx_rd_ptr + 4'd1;
                end
                case ({thr_write && !tx_full, tx_pop})
                    2'b10: tx_count <= tx_count + 5'd1;
                    2'b01: tx_count <= tx_count - 5'd1;
                    default: begin end
                endcase
            end

            if (tx_fire) begin
                tx_valid <= 1'b1;
                tx_data <= tx_fifo_data[tx_rd_ptr];
            end

            if (thr_write) begin
                thre_irq_pending <= 1'b0;
            end else if (iir_read && (iir_value[3:1] == IIR_ID_THRE) && !iir_value[0]) begin
                thre_irq_pending <= 1'b0;
            end else if (tx_pop) begin
                thre_irq_pending <= 1'b1;
            end

            if (rbr_read || rx_push) begin
                stale_count <= 32'b0;
                timeout_pending <= 1'b0;
            end else if (!rx_empty && fifo_enable && (rx_count < trigger_level)) begin
                if (stale_count >= timeout_limit) begin
                    timeout_pending <= 1'b1;
                end else begin
                    stale_count <= stale_count + 32'd1;
                end
            end else begin
                stale_count <= 32'b0;
                timeout_pending <= 1'b0;
            end

            if (msr_read) begin
            end
        end
    end
endmodule

`default_nettype wire
