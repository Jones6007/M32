`default_nettype none

module tb_m32_ifetch_buffer;
    reg clk;
    reg rst_n;
    reg flush;
    reg req_valid;
    wire req_ready;
    reg [31:0] req_addr;
    wire instr_valid;
    reg instr_ready;
    wire [31:0] instr_addr;
    wire [31:0] instr_rdata;
    wire instr_err;
    wire mem_req_valid;
    reg mem_req_ready;
    wire [31:0] mem_req_addr;
    reg mem_resp_valid;
    wire mem_resp_ready;
    reg [31:0] mem_resp_rdata;
    reg mem_resp_err;

    integer accepted;

    m32_ifetch_buffer dut (
        .clk(clk),
        .rst_n(rst_n),
        .flush(flush),
        .req_valid(req_valid),
        .req_ready(req_ready),
        .req_addr(req_addr),
        .instr_valid(instr_valid),
        .instr_ready(instr_ready),
        .instr_addr(instr_addr),
        .instr_rdata(instr_rdata),
        .instr_err(instr_err),
        .mem_req_valid(mem_req_valid),
        .mem_req_ready(mem_req_ready),
        .mem_req_addr(mem_req_addr),
        .mem_resp_valid(mem_resp_valid),
        .mem_resp_ready(mem_resp_ready),
        .mem_resp_rdata(mem_resp_rdata),
        .mem_resp_err(mem_resp_err)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task expect_fetch_request;
        input [31:0] addr;
        begin
            #1;
            if (!req_ready || !mem_req_valid || (mem_req_addr != addr)) begin
                $display("FAIL: fetch request addr=0x%08x req_ready=%0d mem_req_valid=%0d mem_req_addr=0x%08x",
                         addr, req_ready, mem_req_valid, mem_req_addr);
                $fatal(1);
            end
        end
    endtask

    task expect_instr;
        input [31:0] addr;
        input [31:0] data;
        input        err;
        begin
            #1;
            if (!instr_valid || (instr_addr != addr) || (instr_rdata != data) || (instr_err != err)) begin
                $display("FAIL: instr addr=0x%08x data=0x%08x err=%0d got valid=%0d addr=0x%08x data=0x%08x err=%0d",
                         addr, data, err, instr_valid, instr_addr, instr_rdata, instr_err);
                $fatal(1);
            end
        end
    endtask

    initial begin
        flush = 1'b0;
        req_valid = 1'b0;
        req_addr = 32'b0;
        instr_ready = 1'b1;
        mem_req_ready = 1'b1;
        mem_resp_valid = 1'b0;
        mem_resp_rdata = 32'b0;
        mem_resp_err = 1'b0;
        accepted = 0;

        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;

        @(negedge clk);
        req_valid = 1'b1;
        req_addr = 32'h0000_0000;
        expect_fetch_request(32'h0000_0000);
        @(posedge clk);

        @(negedge clk);
        mem_resp_valid = 1'b1;
        mem_resp_rdata = 32'h1111_1111;
        mem_resp_err = 1'b0;
        req_addr = 32'h0000_0004;
        expect_instr(32'h0000_0000, 32'h1111_1111, 1'b0);
        expect_fetch_request(32'h0000_0004);
        @(posedge clk);

        @(negedge clk);
        mem_resp_rdata = 32'h2222_2222;
        req_addr = 32'h0000_0008;
        expect_instr(32'h0000_0004, 32'h2222_2222, 1'b0);
        expect_fetch_request(32'h0000_0008);
        @(posedge clk);

        @(negedge clk);
        instr_ready = 1'b0;
        mem_resp_rdata = 32'h3333_3333;
        req_addr = 32'h0000_000c;
        expect_instr(32'h0000_0008, 32'h3333_3333, 1'b0);
        #1;
        if (req_ready || !mem_resp_ready) begin
            $display("FAIL: stalled consumer req_ready=%0d mem_resp_ready=%0d", req_ready, mem_resp_ready);
            $fatal(1);
        end
        @(posedge clk);

        @(negedge clk);
        mem_resp_valid = 1'b0;
        #1;
        if (!instr_valid || (instr_addr != 32'h0000_0008) || (instr_rdata != 32'h3333_3333)) begin
            $display("FAIL: held response missing");
            $fatal(1);
        end
        if (req_ready) begin
            $display("FAIL: accepted request while held response is stalled");
            $fatal(1);
        end
        @(posedge clk);

        @(negedge clk);
        instr_ready = 1'b1;
        req_addr = 32'h0000_000c;
        expect_fetch_request(32'h0000_000c);
        @(posedge clk);

        @(negedge clk);
        mem_resp_valid = 1'b1;
        mem_resp_rdata = 32'h4444_4444;
        mem_resp_err = 1'b0;
        req_addr = 32'h0000_0010;
        expect_instr(32'h0000_000c, 32'h4444_4444, 1'b0);
        expect_fetch_request(32'h0000_0010);
        @(posedge clk);

        @(negedge clk);
        flush = 1'b1;
        req_addr = 32'h0000_0020;
        #1;
        if (req_ready || mem_resp_ready || instr_valid) begin
            $display("FAIL: flush did not block/clear visible handshakes");
            $fatal(1);
        end
        @(posedge clk);

        @(negedge clk);
        flush = 1'b0;
        mem_resp_valid = 1'b0;
        req_addr = 32'h0000_0020;
        expect_fetch_request(32'h0000_0020);
        @(posedge clk);

        @(negedge clk);
        mem_resp_valid = 1'b1;
        mem_resp_rdata = 32'h5555_5555;
        mem_resp_err = 1'b1;
        req_valid = 1'b0;
        expect_instr(32'h0000_0020, 32'h5555_5555, 1'b1);
        @(posedge clk);

        @(negedge clk);
        $display("PASS: instruction fetch buffer back-to-back/stall/flush smoke");
        $finish;
    end

    always @(posedge clk) begin
        if (rst_n && mem_req_valid && mem_req_ready) begin
            accepted <= accepted + 1;
        end
    end

    initial begin
        repeat (160) @(posedge clk);
        $display("FAIL: instruction fetch buffer timed out");
        $fatal(1);
    end
endmodule

`default_nettype wire
