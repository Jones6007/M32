`default_nettype none

module m32_clint_axi (
    input  wire        clk,
    input  wire        rst_n,

    input  wire [31:0] s_axi_awaddr,
    input  wire        s_axi_awvalid,
    output wire        s_axi_awready,
    input  wire [31:0] s_axi_wdata,
    input  wire [3:0]  s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output wire        s_axi_wready,
    output wire [1:0]  s_axi_bresp,
    output reg         s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [31:0] s_axi_araddr,
    input  wire        s_axi_arvalid,
    output wire        s_axi_arready,
    output reg  [31:0] s_axi_rdata,
    output wire [1:0]  s_axi_rresp,
    output reg         s_axi_rvalid,
    input  wire        s_axi_rready,

    output wire        timer_irq,
    output wire        software_irq
);
    localparam [15:0] ADDR_MSIP       = 16'h0000;
    localparam [15:0] ADDR_MTIMECMP_L = 16'h4000;
    localparam [15:0] ADDR_MTIMECMP_H = 16'h4004;
    localparam [15:0] ADDR_MTIME_L    = 16'hbff8;
    localparam [15:0] ADDR_MTIME_H    = 16'hbffc;
    localparam [1:0]  AXI_RESP_OKAY   = 2'b00;

    reg [31:0] msip_q;
    reg [63:0] mtimecmp_q;
    reg [63:0] mtime_q;
    reg        aw_hold_valid;
    reg [31:0] aw_hold_addr;
    reg        w_hold_valid;
    reg [31:0] w_hold_data;
    reg [3:0]  w_hold_strb;

    wire write_can_accept = !s_axi_bvalid || s_axi_bready;
    wire aw_accept = s_axi_awvalid && s_axi_awready;
    wire w_accept = s_axi_wvalid && s_axi_wready;
    wire have_aw = aw_hold_valid || aw_accept;
    wire have_w = w_hold_valid || w_accept;
    wire write_fire = write_can_accept && have_aw && have_w;
    wire [31:0] write_addr = aw_hold_valid ? aw_hold_addr : s_axi_awaddr;
    wire [31:0] write_data = w_hold_valid ? w_hold_data : s_axi_wdata;
    wire [3:0]  write_strb = w_hold_valid ? w_hold_strb : s_axi_wstrb;
    wire [15:0] write_offset = write_addr[15:0];
    wire [15:0] read_offset = s_axi_araddr[15:0];
    wire read_can_accept = !s_axi_rvalid || s_axi_rready;
    wire read_fire = s_axi_arvalid && s_axi_arready;

    reg [63:0] mtime_next;
    reg [31:0] read_data_next;

    assign s_axi_awready = write_can_accept && !aw_hold_valid;
    assign s_axi_wready = write_can_accept && !w_hold_valid;
    assign s_axi_bresp = AXI_RESP_OKAY;
    assign s_axi_arready = read_can_accept;
    assign s_axi_rresp = AXI_RESP_OKAY;
    assign timer_irq = (mtime_q >= mtimecmp_q);
    assign software_irq = msip_q[0];

    function [31:0] apply_wstrb;
        input [31:0] old_data;
        input [31:0] new_data;
        input [3:0]  strb;
        integer i;
        begin
            apply_wstrb = old_data;
            for (i = 0; i < 4; i = i + 1) begin
                if (strb[i]) begin
                    apply_wstrb[(i * 8) +: 8] = new_data[(i * 8) +: 8];
                end
            end
        end
    endfunction

    always @* begin
        mtime_next = mtime_q + 64'd1;
        if (write_fire) begin
            case (write_offset)
                ADDR_MTIME_L: mtime_next[31:0] = apply_wstrb(mtime_q[31:0], write_data, write_strb);
                ADDR_MTIME_H: mtime_next[63:32] = apply_wstrb(mtime_q[63:32], write_data, write_strb);
                default: begin
                end
            endcase
        end
    end

    always @* begin
        case (read_offset)
            ADDR_MSIP:       read_data_next = msip_q;
            ADDR_MTIMECMP_L: read_data_next = mtimecmp_q[31:0];
            ADDR_MTIMECMP_H: read_data_next = mtimecmp_q[63:32];
            ADDR_MTIME_L:    read_data_next = mtime_q[31:0];
            ADDR_MTIME_H:    read_data_next = mtime_q[63:32];
            default:         read_data_next = 32'b0;
        endcase
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            msip_q <= 32'b0;
            mtimecmp_q <= 64'hffff_ffff_ffff_ffff;
            mtime_q <= 64'b0;
            aw_hold_valid <= 1'b0;
            aw_hold_addr <= 32'b0;
            w_hold_valid <= 1'b0;
            w_hold_data <= 32'b0;
            w_hold_strb <= 4'b0000;
            s_axi_bvalid <= 1'b0;
            s_axi_rdata <= 32'b0;
            s_axi_rvalid <= 1'b0;
        end else begin
            mtime_q <= mtime_next;

            if (s_axi_bvalid && s_axi_bready) begin
                s_axi_bvalid <= 1'b0;
            end
            if (s_axi_rvalid && s_axi_rready) begin
                s_axi_rvalid <= 1'b0;
            end

            if (aw_accept) begin
                aw_hold_valid <= 1'b1;
                aw_hold_addr <= s_axi_awaddr;
            end
            if (w_accept) begin
                w_hold_valid <= 1'b1;
                w_hold_data <= s_axi_wdata;
                w_hold_strb <= s_axi_wstrb;
            end

            if (write_fire) begin
                aw_hold_valid <= 1'b0;
                w_hold_valid <= 1'b0;
                s_axi_bvalid <= 1'b1;
                case (write_offset)
                    ADDR_MSIP:       msip_q <= apply_wstrb(msip_q, write_data, write_strb);
                    ADDR_MTIMECMP_L: mtimecmp_q[31:0] <= apply_wstrb(mtimecmp_q[31:0], write_data, write_strb);
                    ADDR_MTIMECMP_H: mtimecmp_q[63:32] <= apply_wstrb(mtimecmp_q[63:32], write_data, write_strb);
                    default: begin
                    end
                endcase
            end

            if (read_fire) begin
                s_axi_rdata <= read_data_next;
                s_axi_rvalid <= 1'b1;
            end
        end
    end
endmodule

`default_nettype wire
