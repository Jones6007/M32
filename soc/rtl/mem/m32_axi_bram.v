`default_nettype none

module m32_axi_bram #(
    parameter MEM_WORDS = 65536,
    parameter MEM_ADDR_MSB = 17,
    parameter [1023:0] INIT_FILE = 0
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
    input  wire        s_axi_rready
);
    localparam [1:0] AXI_RESP_OKAY = 2'b00;

    reg        aw_hold_valid;
    reg [31:0] aw_hold_addr;
    reg        w_hold_valid;
    reg [31:0] w_hold_data;
    reg [3:0]  w_hold_strb;

    wire write_can_accept = !s_axi_bvalid || s_axi_bready;
    wire aw_accept = s_axi_awvalid && s_axi_awready;
    wire w_accept = s_axi_wvalid && s_axi_wready;
    wire write_fire = (aw_hold_valid || aw_accept) && (w_hold_valid || w_accept) && write_can_accept;

    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] write_addr = aw_hold_valid ? aw_hold_addr : s_axi_awaddr;
    wire [31:0] read_addr = s_axi_araddr;
    /* verilator lint_on UNUSEDSIGNAL */
    wire [31:0] write_data = w_hold_valid ? w_hold_data : s_axi_wdata;
    wire [3:0]  write_strb = w_hold_valid ? w_hold_strb : s_axi_wstrb;
    wire        read_accept = s_axi_arvalid && s_axi_arready;

    reg [31:0] mem [0:MEM_WORDS-1];

    initial begin
        if (INIT_FILE != 0) begin
            $readmemh(INIT_FILE, mem);
        end
    end

    assign s_axi_awready = write_can_accept && !aw_hold_valid;
    assign s_axi_wready = write_can_accept && !w_hold_valid;
    assign s_axi_arready = !s_axi_rvalid || s_axi_rready;

    always @(posedge clk) begin
        if (!rst_n) begin
            aw_hold_valid <= 1'b0;
            aw_hold_addr <= 32'b0;
            w_hold_valid <= 1'b0;
            w_hold_data <= 32'b0;
            w_hold_strb <= 4'b0000;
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
                aw_hold_addr <= s_axi_awaddr;
            end
            if (w_accept && !write_fire) begin
                w_hold_valid <= 1'b1;
                w_hold_data <= s_axi_wdata;
                w_hold_strb <= s_axi_wstrb;
            end

            if (write_fire) begin
                if (write_strb[0]) mem[write_addr[MEM_ADDR_MSB:2]][7:0] <= write_data[7:0];
                if (write_strb[1]) mem[write_addr[MEM_ADDR_MSB:2]][15:8] <= write_data[15:8];
                if (write_strb[2]) mem[write_addr[MEM_ADDR_MSB:2]][23:16] <= write_data[23:16];
                if (write_strb[3]) mem[write_addr[MEM_ADDR_MSB:2]][31:24] <= write_data[31:24];
                aw_hold_valid <= 1'b0;
                w_hold_valid <= 1'b0;
                s_axi_bresp <= AXI_RESP_OKAY;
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
