`default_nettype none

module tb_m32_tcm;
    reg clk;
    reg rst_n;
    reg req_valid;
    wire req_ready;
    reg req_we;
    reg [31:0] req_addr;
    reg [31:0] req_wdata;
    reg [3:0] req_wstrb;
    wire resp_valid;
    reg resp_ready;
    wire [31:0] resp_rdata;
    wire resp_err;

    m32_tcm #(
        .MEM_WORDS(64),
        .MEM_ADDR_MSB(7)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .req_valid(req_valid),
        .req_ready(req_ready),
        .req_we(req_we),
        .req_addr(req_addr),
        .req_wdata(req_wdata),
        .req_wstrb(req_wstrb),
        .resp_valid(resp_valid),
        .resp_ready(resp_ready),
        .resp_rdata(resp_rdata),
        .resp_err(resp_err)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task write_word;
        input [31:0] addr;
        input [31:0] data;
        input [3:0] strb;
        begin
            @(negedge clk);
            req_valid = 1'b1;
            req_we = 1'b1;
            req_addr = addr;
            req_wdata = data;
            req_wstrb = strb;
            resp_ready = 1'b1;
            while (!req_ready) @(negedge clk);
            @(posedge clk);
            @(negedge clk);
            req_valid = 1'b0;
            if (!resp_valid || resp_err) begin
                $display("FAIL: TCM write response valid=%0d err=%0d", resp_valid, resp_err);
                $fatal(1);
            end
            @(posedge clk);
        end
    endtask

    task read_expect;
        input [31:0] addr;
        input [31:0] expect_data;
        begin
            @(negedge clk);
            req_valid = 1'b1;
            req_we = 1'b0;
            req_addr = addr;
            req_wdata = 32'b0;
            req_wstrb = 4'b0000;
            resp_ready = 1'b1;
            while (!req_ready) @(negedge clk);
            @(posedge clk);
            @(negedge clk);
            req_valid = 1'b0;
            if (!resp_valid || resp_err || (resp_rdata !== expect_data)) begin
                $display("FAIL: TCM read addr=0x%08x data=0x%08x expect=0x%08x valid=%0d err=%0d",
                         addr, resp_rdata, expect_data, resp_valid, resp_err);
                $fatal(1);
            end
            @(posedge clk);
        end
    endtask

    initial begin
        repeat (80) @(posedge clk);
        $display("FAIL: TCM smoke timed out");
        $fatal(1);
    end

    initial begin
        req_valid = 1'b0;
        req_we = 1'b0;
        req_addr = 32'b0;
        req_wdata = 32'b0;
        req_wstrb = 4'b0000;
        resp_ready = 1'b0;

        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;

        write_word(32'h8002_0000, 32'h1122_3344, 4'b1111);
        read_expect(32'h8002_0000, 32'h1122_3344);
        write_word(32'h8002_0001, 32'haabb_ccdd, 4'b0110);
        read_expect(32'h8002_0000, 32'h11bb_cc44);

        @(negedge clk);
        req_valid = 1'b1;
        req_we = 1'b0;
        req_addr = 32'h8002_0004;
        resp_ready = 1'b0;
        if (!req_ready) begin
            $display("FAIL: TCM should accept first read request");
            $fatal(1);
        end
        @(posedge clk);
        @(negedge clk);
        if (!resp_valid || req_ready) begin
            $display("FAIL: TCM should hold response and backpressure next request");
            $fatal(1);
        end
        resp_ready = 1'b1;
        @(posedge clk);
        @(negedge clk);
        req_valid = 1'b0;
        resp_ready = 1'b0;

        $display("PASS: TCM local memory smoke");
        $finish;
    end
endmodule

`default_nettype wire
