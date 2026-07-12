`default_nettype none

module m32_spi_flash_axi #(
    parameter [31:0] XIP_BASE = 32'h2000_0000,
    parameter [15:0] RESET_DIVIDER = 16'd4
) (
    input  wire        clk,
    input  wire        rst_n,

    input  wire [31:0] s_axi_awaddr,
    input  wire        s_axi_awvalid,
    output wire        s_axi_awready,
    input  wire [31:0] s_axi_wdata,
    input  wire [3:0]  s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output wire        s_axi_wready,
    output reg  [1:0]  s_axi_bresp,
    output reg         s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [31:0] s_axi_araddr,
    input  wire        s_axi_arvalid,
    output wire        s_axi_arready,
    output reg  [31:0] s_axi_rdata,
    output reg  [1:0]  s_axi_rresp,
    output reg         s_axi_rvalid,
    input  wire        s_axi_rready,

    input  wire [31:0] xip_axi_awaddr,
    input  wire        xip_axi_awvalid,
    output wire        xip_axi_awready,
    input  wire [31:0] xip_axi_wdata,
    input  wire [3:0]  xip_axi_wstrb,
    input  wire        xip_axi_wvalid,
    output wire        xip_axi_wready,
    output wire [1:0]  xip_axi_bresp,
    output reg         xip_axi_bvalid,
    input  wire        xip_axi_bready,
    input  wire [31:0] xip_axi_araddr,
    input  wire        xip_axi_arvalid,
    output wire        xip_axi_arready,
    output reg  [31:0] xip_axi_rdata,
    output reg  [1:0]  xip_axi_rresp,
    output reg         xip_axi_rvalid,
    input  wire        xip_axi_rready,

    output wire        spi_cs_no,
    output wire [3:0]  spi_dq_o,
    output wire [3:0]  spi_dq_oe,
    input  wire [3:0]  spi_dq_i,
    output wire        spi_sck_o,
    output wire        flash_rst_no
);
    localparam [1:0] AXI_RESP_OKAY = 2'b00;
    localparam [1:0] AXI_RESP_SLVERR = 2'b10;

    reg        aw_hold_valid;
    reg [31:0] aw_hold_addr;
    reg        w_hold_valid;
    reg [31:0] w_hold_data;
    reg [3:0]  w_hold_strb;
    reg [15:0] clk_divider;
    reg [1:0]  xip_width;
    reg        xip_fast_read;
    reg        cs_manual_n;
    reg        mmio_done;
    reg        rx_valid;
    reg [7:0]  rx_data;

    reg        byte_busy;
    reg [15:0] div_count;
    reg        sck_q;
    reg [3:0]  bits_left;
    reg [7:0]  tx_shift;
    reg [7:0]  rx_shift;
    reg [1:0]  byte_width;
    reg        byte_drive;
    reg        byte_phase;
    reg        byte_done;

    reg        mmio_active;
    reg        xip_active;
    reg        xip_stream_active;
    reg [3:0]  xip_index;
    reg [23:0] xip_addr;
    reg [1:0]  xip_active_width;
    reg        xip_active_fast;
    reg [23:0] xip_stream_addr;
    reg [1:0]  xip_stream_width;
    reg        xip_stream_fast;
    reg [31:0] xip_data_shift;
    reg        start_byte;
    reg [7:0]  start_data;
    reg [1:0]  start_width;
    reg        start_drive;

    wire spi_busy = byte_busy || mmio_active || xip_active || xip_stream_active;
    wire xip_transfer_busy = byte_busy || mmio_active || xip_active;
    wire write_busy = s_axi_bvalid || (aw_hold_valid && w_hold_valid);
    wire aw_accept = s_axi_awvalid && s_axi_awready;
    wire w_accept = s_axi_wvalid && s_axi_wready;
    wire write_fire = (aw_hold_valid || aw_accept) && (w_hold_valid || w_accept) && !s_axi_bvalid;
    wire [31:0] write_addr = aw_hold_valid ? aw_hold_addr : s_axi_awaddr;
    wire [31:0] write_data = w_hold_valid ? w_hold_data : s_axi_wdata;
    wire [3:0]  write_strb = w_hold_valid ? w_hold_strb : s_axi_wstrb;
    wire read_accept = s_axi_arvalid && s_axi_arready;
    wire xip_aw_accept = xip_axi_awvalid && xip_axi_awready;
    wire xip_w_accept = xip_axi_wvalid && xip_axi_wready;
    wire xip_accept = xip_axi_arvalid && xip_axi_arready;
    wire [23:0] xip_req_addr = xip_axi_araddr[23:0] - XIP_BASE[23:0];
    wire xip_stream_hit = xip_stream_active &&
        (xip_req_addr == xip_stream_addr) &&
        (xip_width == xip_stream_width) &&
        (xip_fast_read == xip_stream_fast);
    wire xip_read_idle = !xip_transfer_busy && !xip_axi_rvalid;
    wire [15:0] effective_divider = (clk_divider == 16'd0) ? 16'd1 : clk_divider;
    wire xip_response_done = xip_axi_rvalid && xip_axi_rready;
    wire [31:0] ctrl_value = {13'b0, xip_fast_read, xip_width, clk_divider};
    wire [31:0] ctrl_write_merged = apply_wstrb(ctrl_value, write_data, write_strb);
    wire [7:0]  rx_shift_next = sample_shift(rx_shift, byte_width, spi_dq_i);
    wire [3:0]  bits_left_next = bits_left - width_bits(byte_width);

    assign s_axi_awready = !write_busy && !aw_hold_valid;
    assign s_axi_wready = !write_busy && !w_hold_valid;
    assign s_axi_arready = !s_axi_rvalid;
    assign xip_axi_awready = !xip_axi_bvalid;
    assign xip_axi_wready = !xip_axi_bvalid;
    assign xip_axi_bresp = AXI_RESP_SLVERR;
    assign xip_axi_arready = xip_read_idle && (!xip_stream_active || xip_stream_hit);
    assign spi_cs_no = (xip_active || xip_stream_active) ? 1'b0 : cs_manual_n;
    assign spi_dq_o = {2'b11, 1'b0, tx_shift[7]};
    assign spi_dq_oe = byte_drive ? 4'b1101 : ((byte_busy && (byte_width == 2'd2)) ? 4'b0000 : 4'b1100);
    assign spi_sck_o = sck_q;
    assign flash_rst_no = 1'b1;

    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] unused_xip_awaddr = xip_axi_awaddr;
    wire [31:0] unused_xip_wdata = xip_axi_wdata;
    wire [3:0] unused_xip_wstrb = xip_axi_wstrb;
    /* verilator lint_on UNUSEDSIGNAL */

    function [31:0] apply_wstrb;
        input [31:0] old_value;
        input [31:0] new_value;
        input [3:0]  strobe;
        begin
            apply_wstrb = old_value;
            if (strobe[0]) apply_wstrb[7:0] = new_value[7:0];
            if (strobe[1]) apply_wstrb[15:8] = new_value[15:8];
            if (strobe[2]) apply_wstrb[23:16] = new_value[23:16];
            if (strobe[3]) apply_wstrb[31:24] = new_value[31:24];
        end
    endfunction

    function [31:0] read_reg;
        input [3:0] addr;
        begin
            case (addr[3:2])
                2'd0: read_reg = ctrl_value;
                2'd1: read_reg = {28'b0, rx_valid, mmio_done, spi_busy, !cs_manual_n};
                2'd2: read_reg = {24'b0, rx_data};
                2'd3: read_reg = {31'b0, !cs_manual_n};
                default: read_reg = 32'b0;
            endcase
        end
    endfunction

    function [7:0] xip_tx_byte;
        input [3:0] index;
        input [23:0] addr;
        input [1:0] width;
        input       fast_read;
        begin
            case (index)
                4'd0: begin
                    case (width)
                        2'd1: xip_tx_byte = 8'h3b;
                        2'd2: xip_tx_byte = 8'h6b;
                        default: xip_tx_byte = fast_read ? 8'h0b : 8'h03;
                    endcase
                end
                4'd1: xip_tx_byte = addr[23:16];
                4'd2: xip_tx_byte = addr[15:8];
                4'd3: xip_tx_byte = addr[7:0];
                default: xip_tx_byte = 8'h00;
            endcase
        end
    endfunction

    function xip_has_dummy;
        input [1:0] width;
        input       fast_read;
        begin
            xip_has_dummy = fast_read || (width != 2'd0);
        end
    endfunction

    function xip_data_step;
        input [3:0] index;
        input [1:0] width;
        input       fast_read;
        begin
            xip_data_step = xip_has_dummy(width, fast_read) ? (index >= 4'd5) : (index >= 4'd4);
        end
    endfunction

    function xip_last_step;
        input [3:0] index;
        input [1:0] width;
        input       fast_read;
        begin
            xip_last_step = xip_has_dummy(width, fast_read) ? (index == 4'd8) : (index == 4'd7);
        end
    endfunction

    function [1:0] xip_step_width;
        input [3:0] index;
        input [1:0] width;
        input       fast_read;
        begin
            if (xip_data_step(index, width, fast_read)) begin
                xip_step_width = width;
            end else begin
                xip_step_width = 2'd0;
            end
        end
    endfunction

    function [3:0] xip_first_data_index;
        input [1:0] width;
        input       fast_read;
        begin
            xip_first_data_index = xip_has_dummy(width, fast_read) ? 4'd5 : 4'd4;
        end
    endfunction

    function xip_step_drive;
        input [3:0] index;
        input [1:0] width;
        input       fast_read;
        begin
            xip_step_drive = !xip_data_step(index, width, fast_read) && !(xip_has_dummy(width, fast_read) && (index == 4'd4));
        end
    endfunction

    function [3:0] width_bits;
        input [1:0] width;
        begin
            case (width)
                2'd1: width_bits = 4'd2;
                2'd2: width_bits = 4'd4;
                default: width_bits = 4'd1;
            endcase
        end
    endfunction

    function [7:0] sample_shift;
        input [7:0] old_shift;
        input [1:0] width;
        input [3:0] dq_i;
        begin
            case (width)
                2'd1: sample_shift = {old_shift[5:0], dq_i[1], dq_i[0]};
                2'd2: sample_shift = {old_shift[3:0], dq_i[3], dq_i[2], dq_i[1], dq_i[0]};
                default: sample_shift = {old_shift[6:0], dq_i[1]};
            endcase
        end
    endfunction

    always @(posedge clk) begin
        if (!rst_n) begin
            aw_hold_valid <= 1'b0;
            aw_hold_addr <= 32'b0;
            w_hold_valid <= 1'b0;
            w_hold_data <= 32'b0;
            w_hold_strb <= 4'b0000;
            clk_divider <= RESET_DIVIDER;
            xip_width <= 2'd0;
            xip_fast_read <= 1'b0;
            cs_manual_n <= 1'b1;
            mmio_done <= 1'b0;
            rx_valid <= 1'b0;
            rx_data <= 8'b0;
            byte_busy <= 1'b0;
            div_count <= 16'b0;
            sck_q <= 1'b0;
            bits_left <= 4'd8;
            tx_shift <= 8'b0;
            rx_shift <= 8'b0;
            byte_width <= 2'd0;
            byte_drive <= 1'b0;
            byte_phase <= 1'b0;
            byte_done <= 1'b0;
            mmio_active <= 1'b0;
            xip_active <= 1'b0;
            xip_stream_active <= 1'b0;
            xip_index <= 4'b0;
            xip_addr <= 24'b0;
            xip_active_width <= 2'd0;
            xip_active_fast <= 1'b0;
            xip_stream_addr <= 24'b0;
            xip_stream_width <= 2'd0;
            xip_stream_fast <= 1'b0;
            xip_data_shift <= 32'b0;
            start_byte <= 1'b0;
            start_data <= 8'b0;
            start_width <= 2'd0;
            start_drive <= 1'b0;
            s_axi_bresp <= AXI_RESP_OKAY;
            s_axi_bvalid <= 1'b0;
            s_axi_rdata <= 32'b0;
            s_axi_rresp <= AXI_RESP_OKAY;
            s_axi_rvalid <= 1'b0;
            xip_axi_rdata <= 32'b0;
            xip_axi_rresp <= AXI_RESP_OKAY;
            xip_axi_rvalid <= 1'b0;
            xip_axi_bvalid <= 1'b0;
        end else begin
            byte_done <= 1'b0;
            start_byte <= 1'b0;
            start_width <= 2'd0;
            start_drive <= 1'b0;

            if (s_axi_bvalid && s_axi_bready) begin
                s_axi_bvalid <= 1'b0;
            end
            if (s_axi_rvalid && s_axi_rready) begin
                s_axi_rvalid <= 1'b0;
            end
            if (xip_response_done) begin
                xip_axi_rvalid <= 1'b0;
            end
            if (xip_axi_bvalid && xip_axi_bready) begin
                xip_axi_bvalid <= 1'b0;
            end
            if (xip_aw_accept && xip_w_accept) begin
                xip_stream_active <= 1'b0;
                xip_axi_bvalid <= 1'b1;
            end
            if (xip_axi_arvalid && xip_read_idle && xip_stream_active && !xip_stream_hit) begin
                xip_stream_active <= 1'b0;
            end

            if (aw_accept && !write_fire) begin
                aw_hold_valid <= 1'b1;
                aw_hold_addr <= s_axi_awaddr;
            end
            if (w_accept && !write_fire) begin
                w_hold_valid <= 1'b1;
                w_hold_data <= s_axi_wdata;
                w_hold_strb <= s_axi_wstrb;
            end

            if (write_fire) begin
                xip_stream_active <= 1'b0;
                aw_hold_valid <= 1'b0;
                w_hold_valid <= 1'b0;
                s_axi_bresp <= AXI_RESP_OKAY;
                s_axi_bvalid <= 1'b1;
                case (write_addr[3:2])
                    2'd0: begin
                        clk_divider <= ctrl_write_merged[15:0];
                        xip_width <= (ctrl_write_merged[17:16] == 2'b11) ? 2'd0 : ctrl_write_merged[17:16];
                        xip_fast_read <= ctrl_write_merged[18];
                    end
                    2'd1: begin
                        if (write_strb[0] && write_data[1]) begin
                            mmio_done <= 1'b0;
                            rx_valid <= 1'b0;
                        end
                    end
                    2'd2: begin
                        if (!spi_busy) begin
                            mmio_active <= 1'b1;
                            mmio_done <= 1'b0;
                            rx_valid <= 1'b0;
                            start_byte <= 1'b1;
                            start_data <= write_data[7:0];
                            start_width <= 2'd0;
                            start_drive <= 1'b1;
                        end else begin
                            s_axi_bresp <= AXI_RESP_SLVERR;
                        end
                    end
                    2'd3: begin
                        if (write_strb[0] && !xip_active) begin
                            cs_manual_n <= !write_data[0];
                        end
                    end
                    default: begin end
                endcase
            end

            if (read_accept) begin
                s_axi_rdata <= read_reg(s_axi_araddr[3:0]);
                s_axi_rresp <= AXI_RESP_OKAY;
                s_axi_rvalid <= 1'b1;
            end

            if (xip_accept) begin
                xip_active <= 1'b1;
                xip_addr <= xip_req_addr;
                xip_stream_active <= 1'b0;
                xip_active_width <= xip_stream_hit ? xip_stream_width : xip_width;
                xip_active_fast <= xip_stream_hit ? xip_stream_fast : xip_fast_read;
                xip_data_shift <= 32'b0;
                start_byte <= 1'b1;
                if (xip_stream_hit) begin
                    xip_index <= xip_first_data_index(xip_stream_width, xip_stream_fast);
                    start_data <= 8'h00;
                    start_width <= xip_stream_width;
                    start_drive <= 1'b0;
                end else begin
                    xip_index <= 4'd0;
                    start_data <= xip_tx_byte(4'd0, xip_req_addr, xip_width, xip_fast_read);
                    start_width <= 2'd0;
                    start_drive <= 1'b1;
                end
            end

            if (start_byte) begin
                byte_busy <= 1'b1;
                div_count <= effective_divider - 16'd1;
                sck_q <= 1'b0;
                bits_left <= 4'd8;
                tx_shift <= start_data;
                rx_shift <= 8'b0;
                byte_width <= start_width;
                byte_drive <= start_drive;
                byte_phase <= 1'b0;
            end else if (byte_busy) begin
                if (div_count != 16'd0) begin
                    div_count <= div_count - 16'd1;
                end else begin
                    div_count <= effective_divider - 16'd1;
                    if (!byte_phase) begin
                        sck_q <= 1'b1;
                        rx_shift <= rx_shift_next;
                        byte_phase <= 1'b1;
                    end else begin
                        sck_q <= 1'b0;
                        byte_phase <= 1'b0;
                        if (bits_left_next == 4'd0) begin
                            byte_busy <= 1'b0;
                            byte_done <= 1'b1;
                        end else begin
                            bits_left <= bits_left_next;
                            case (byte_width)
                                2'd1: tx_shift <= {tx_shift[5:0], 2'b00};
                                2'd2: tx_shift <= {tx_shift[3:0], 4'b0000};
                                default: tx_shift <= {tx_shift[6:0], 1'b0};
                            endcase
                        end
                    end
                end
            end

            if (byte_done && mmio_active) begin
                mmio_active <= 1'b0;
                mmio_done <= 1'b1;
                rx_valid <= 1'b1;
                rx_data <= rx_shift;
            end

            if (byte_done && xip_active) begin
                if (xip_data_step(xip_index, xip_active_width, xip_active_fast)) begin
                    xip_data_shift <= {rx_shift, xip_data_shift[31:8]};
                end

                if (xip_last_step(xip_index, xip_active_width, xip_active_fast)) begin
                    xip_active <= 1'b0;
                    xip_stream_active <= 1'b1;
                    xip_stream_addr <= xip_addr + 24'd4;
                    xip_stream_width <= xip_active_width;
                    xip_stream_fast <= xip_active_fast;
                    xip_axi_rdata <= {rx_shift, xip_data_shift[31:8]};
                    xip_axi_rresp <= AXI_RESP_OKAY;
                    xip_axi_rvalid <= 1'b1;
                end else begin
                    xip_index <= xip_index + 4'd1;
                    start_byte <= 1'b1;
                    start_data <= xip_tx_byte(xip_index + 4'd1, xip_addr, xip_active_width, xip_active_fast);
                    start_width <= xip_step_width(xip_index + 4'd1, xip_active_width, xip_active_fast);
                    start_drive <= xip_step_drive(xip_index + 4'd1, xip_active_width, xip_active_fast);
                end
            end
        end
    end
endmodule

`default_nettype wire
