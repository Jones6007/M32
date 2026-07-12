`default_nettype none

module m32_axi_rom #(
    parameter MEM_WORDS = 1024,
    parameter MEM_ADDR_MSB = 11,
    parameter IF_PORT_ENABLE = 1,
    parameter [1023:0] INIT_FILE = 0
) (
    input  wire        clk,
    input  wire        rst_n,

    input  wire [31:0] if_addr,
    output wire [31:0] if_rdata,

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
    input  wire        s_axi_rready
);
    localparam [1:0] AXI_RESP_OKAY = 2'b00;
    localparam [1:0] AXI_RESP_SLVERR = 2'b10;

    reg        aw_hold_valid;
    reg        w_hold_valid;

    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] unused_awaddr = s_axi_awaddr;
    wire [31:0] unused_wdata = s_axi_wdata;
    wire [3:0] unused_wstrb = s_axi_wstrb;
    wire [31:0] unused_if_addr = if_addr;
    wire [31:0] read_addr = s_axi_araddr;
    /* verilator lint_on UNUSEDSIGNAL */

    wire write_can_accept = !s_axi_bvalid || s_axi_bready;
    wire aw_accept = s_axi_awvalid && s_axi_awready;
    wire w_accept = s_axi_wvalid && s_axi_wready;
    wire write_fire = (aw_hold_valid || aw_accept) && (w_hold_valid || w_accept) && write_can_accept;
    wire read_accept = s_axi_arvalid && s_axi_arready;

    reg [31:0] mem [0:MEM_WORDS-1];

    initial begin
        if (INIT_FILE != 0) begin
            $readmemh(INIT_FILE, mem);
        end
    end

    assign if_rdata = IF_PORT_ENABLE ? mem[if_addr[MEM_ADDR_MSB:2]] : 32'b0;

    assign s_axi_awready = write_can_accept && !aw_hold_valid;
    assign s_axi_wready = write_can_accept && !w_hold_valid;
    assign s_axi_arready = !s_axi_rvalid || s_axi_rready;

    always @(posedge clk) begin
        if (!rst_n) begin
            aw_hold_valid <= 1'b0;
            w_hold_valid <= 1'b0;
            s_axi_bresp <= AXI_RESP_OKAY;
            s_axi_bvalid <= 1'b0;
            s_axi_rdata <= 32'b0;
            s_axi_rresp <= AXI_RESP_OKAY;
            s_axi_rvalid <= 1'b0;
        end else begin
            if (s_axi_bvalid && s_axi_bready) begin
                s_axi_bvalid <= 1'b0;
            end

            if (s_axi_rvalid && s_axi_rready) begin
                s_axi_rvalid <= 1'b0;
            end

            if (aw_accept && !write_fire) begin
                aw_hold_valid <= 1'b1;
            end
            if (w_accept && !write_fire) begin
                w_hold_valid <= 1'b1;
            end

            if (write_fire) begin
                aw_hold_valid <= 1'b0;
                w_hold_valid <= 1'b0;
                s_axi_bresp <= AXI_RESP_SLVERR;
                s_axi_bvalid <= 1'b1;
            end

            if (read_accept) begin
                s_axi_rdata <= mem[read_addr[MEM_ADDR_MSB:2]];
                s_axi_rresp <= AXI_RESP_OKAY;
                s_axi_rvalid <= 1'b1;
            end
        end
    end
endmodule

`default_nettype wire
