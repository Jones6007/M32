`default_nettype none

module m32_tcm #(
    parameter MEM_WORDS = 2048,
    parameter MEM_ADDR_MSB = 12,
    parameter READ_ONLY = 1'b0,
    parameter ALWAYS_READY = 1'b0,
    parameter [1023:0] INIT_FILE = 0
) (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        req_valid,
    output wire        req_ready,
    input  wire        req_we,
    input  wire [31:0] req_addr,
    input  wire [31:0] req_wdata,
    input  wire [3:0]  req_wstrb,

    output reg         resp_valid,
    input  wire        resp_ready,
    output reg  [31:0] resp_rdata,
    output wire        resp_err
);
    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] req_addr_unused = req_addr;
    /* verilator lint_on UNUSEDSIGNAL */

    reg [31:0] mem [0:MEM_WORDS-1];

    initial begin
        if (INIT_FILE != 0) begin
            $readmemh(INIT_FILE, mem);
        end
    end

    wire fire = req_valid && req_ready;
    wire [31:0] read_data = mem[req_addr[MEM_ADDR_MSB:2]];

    assign req_ready = ALWAYS_READY || !resp_valid || resp_ready;
    assign resp_err = 1'b0;

    always @(posedge clk) begin
        if (!rst_n) begin
            resp_valid <= 1'b0;
            resp_rdata <= 32'b0;
        end else begin
            if (resp_valid && resp_ready) begin
                resp_valid <= 1'b0;
            end

            if (fire) begin
                resp_valid <= 1'b1;
                resp_rdata <= read_data;
                if (!READ_ONLY && req_we) begin
                    if (req_wstrb[0]) mem[req_addr[MEM_ADDR_MSB:2]][7:0] <= req_wdata[7:0];
                    if (req_wstrb[1]) mem[req_addr[MEM_ADDR_MSB:2]][15:8] <= req_wdata[15:8];
                    if (req_wstrb[2]) mem[req_addr[MEM_ADDR_MSB:2]][23:16] <= req_wdata[23:16];
                    if (req_wstrb[3]) mem[req_addr[MEM_ADDR_MSB:2]][31:24] <= req_wdata[31:24];
                end
            end
        end
    end
endmodule

`default_nettype wire
