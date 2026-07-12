`default_nettype none

module tb_m32_ifetch_prefetch_buffer;
    reg clk;
    reg rst_n;
    reg flush;
    reg redirect_valid;
    reg [31:0] redirect_addr;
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

    m32_ifetch_prefetch_buffer dut (
        .clk(clk),
        .rst_n(rst_n),
        .flush(flush),
        .redirect_valid(redirect_valid),
        .redirect_addr(redirect_addr),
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

    task expect_mem_req;
        input [31:0] addr;
        begin
            #1;
            if (!mem_req_valid || (mem_req_addr != addr)) begin
                $display("FAIL: expected mem req addr=0x%08x got valid=%0d addr=0x%08x",
                         addr, mem_req_valid, mem_req_addr);
                $fatal(1);
            end
        end
    endtask

    task send_mem_resp;
        input [31:0] data;
        input        err;
        begin
            @(negedge clk);
            mem_resp_valid = 1'b1;
            mem_resp_rdata = data;
            mem_resp_err = err;
            #1;
            if (!mem_resp_ready) begin
                $display("FAIL: mem response was not ready");
                $fatal(1);
            end
            @(posedge clk);
            @(negedge clk);
            mem_resp_valid = 1'b0;
            mem_resp_err = 1'b0;
        end
    endtask

    task send_mem_resp_expect_req;
        input [31:0] data;
        input        err;
        input [31:0] next_addr;
        begin
            @(negedge clk);
            mem_resp_valid = 1'b1;
            mem_resp_rdata = data;
            mem_resp_err = err;
            #1;
            if (!mem_resp_ready) begin
                $display("FAIL: mem response was not ready");
                $fatal(1);
            end
            expect_mem_req(next_addr);
            @(posedge clk);
            @(negedge clk);
            mem_resp_valid = 1'b0;
            mem_resp_err = 1'b0;
        end
    endtask

    task expect_instr;
        input [31:0] addr;
        input [31:0] data;
        input        err;
        begin
            #1;
            if (!instr_valid || (instr_addr != addr) ||
                (instr_rdata != data) || (instr_err != err)) begin
                $display("FAIL: expected instr addr=0x%08x data=0x%08x err=%0d got ready=%0d valid=%0d addr=0x%08x data=0x%08x err=%0d",
                         addr, data, err, req_ready, instr_valid, instr_addr, instr_rdata, instr_err);
                $fatal(1);
            end
        end
    endtask

    initial begin
        flush = 1'b0;
        redirect_valid = 1'b0;
        redirect_addr = 32'b0;
        req_valid = 1'b0;
        req_addr = 32'b0;
        instr_ready = 1'b1;
        mem_req_ready = 1'b1;
        mem_resp_valid = 1'b0;
        mem_resp_rdata = 32'b0;
        mem_resp_err = 1'b0;

        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;

        @(negedge clk);
        req_valid = 1'b1;
        req_addr = 32'h0000_0000;
        #1;
        if (!req_ready || instr_valid) begin
            $display("FAIL: initial miss should be accepted without instruction");
            $fatal(1);
        end
        expect_mem_req(32'h0000_0000);
        @(posedge clk);

        send_mem_resp_expect_req(32'h1111_1111, 1'b0, 32'h0000_0004);
        expect_instr(32'h0000_0000, 32'h1111_1111, 1'b0);
        req_addr = 32'h0000_0004;
        @(posedge clk);

        @(negedge clk);
        mem_resp_valid = 1'b1;
        mem_resp_rdata = 32'h2222_2222;
        mem_resp_err = 1'b0;
        #1;
        expect_instr(32'h0000_0004, 32'h2222_2222, 1'b0);
        expect_mem_req(32'h0000_0008);
        @(posedge clk);

        @(negedge clk);
        mem_resp_valid = 1'b0;
        @(posedge clk);

        @(negedge clk);
        req_addr = 32'h0000_0004;
        #1;
        if (!req_ready || !instr_valid || (instr_addr != 32'h0000_0004)) begin
            $display("FAIL: stalled same-PC refetch should hold FIFO head");
            $fatal(1);
        end
        @(posedge clk);

        @(negedge clk);
        req_addr = 32'h0000_0020;
        #1;
        if (!req_ready || instr_valid) begin
            $display("FAIL: redirect miss should be accepted and clear old FIFO");
            $fatal(1);
        end
        @(posedge clk);

        send_mem_resp_expect_req(32'h3333_3333, 1'b0, 32'h0000_0020);
        @(posedge clk);

        send_mem_resp_expect_req(32'h4444_4444, 1'b1, 32'h0000_0024);
        expect_instr(32'h0000_0020, 32'h4444_4444, 1'b1);
        @(posedge clk);

        @(negedge clk);
        req_valid = 1'b0;
        flush = 1'b1;
        #1;
        if (req_ready || instr_valid || mem_req_valid || mem_resp_ready) begin
            $display("FAIL: flush should block visible handshakes");
            $fatal(1);
        end
        @(posedge clk);

        // Zero-bubble redirect: consume the initial response and launch the
        // non-sequential target request in that same cycle.
        @(negedge clk);
        flush = 1'b0;
        rst_n = 1'b0;
        req_valid = 1'b0;
        mem_resp_valid = 1'b0;
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        req_valid = 1'b1;
        req_addr = 32'h0000_0100;
        expect_mem_req(32'h0000_0100);
        @(posedge clk);
        @(negedge clk);
        mem_resp_valid = 1'b1;
        mem_resp_rdata = 32'haaaa_0100;
        redirect_valid = 1'b1;
        redirect_addr = 32'h0000_0200;
        expect_instr(32'h0000_0100, 32'haaaa_0100, 1'b0);
        expect_mem_req(32'h0000_0200);
        @(posedge clk);
        @(negedge clk);
        redirect_valid = 1'b0;
        req_addr = 32'h0000_0200;
        mem_resp_rdata = 32'hbbbb_0200;
        expect_instr(32'h0000_0200, 32'hbbbb_0200, 1'b0);
        @(posedge clk);

        // Redirect while a sequential fill is outstanding. The stale fill is
        // accepted only as a discard, then the target request replaces it.
        @(negedge clk);
        rst_n = 1'b0;
        req_valid = 1'b0;
        mem_resp_valid = 1'b0;
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        req_valid = 1'b1;
        req_addr = 32'h0000_0300;
        expect_mem_req(32'h0000_0300);
        @(posedge clk);
        @(negedge clk);
        mem_resp_valid = 1'b1;
        mem_resp_rdata = 32'hcccc_0300;
        expect_instr(32'h0000_0300, 32'hcccc_0300, 1'b0);
        expect_mem_req(32'h0000_0304);
        @(posedge clk);
        @(negedge clk);
        mem_resp_valid = 1'b0;
        redirect_valid = 1'b1;
        redirect_addr = 32'h0000_0400;
        expect_instr(32'h0000_0300, 32'hcccc_0300, 1'b0);
        #1;
        if (mem_req_valid) begin
            $display("FAIL: redirect must wait for stale fill in flight");
            $fatal(1);
        end
        @(posedge clk);
        @(negedge clk);
        redirect_valid = 1'b0;
        req_valid = 1'b0;
        mem_resp_valid = 1'b1;
        mem_resp_rdata = 32'hdddd_0304;
        #1;
        if (!mem_resp_ready || instr_valid) begin
            $display("FAIL: stale sequential response was not silently discarded");
            $fatal(1);
        end
        expect_mem_req(32'h0000_0400);
        @(posedge clk);
        @(negedge clk);
        req_valid = 1'b1;
        req_addr = 32'h0000_0400;
        mem_resp_rdata = 32'heeee_0400;
        expect_instr(32'h0000_0400, 32'heeee_0400, 1'b0);
        @(posedge clk);

        // Spurious redirect: demand a different word and verify the normal miss
        // machinery discards the hinted response and recovers by address.
        @(negedge clk);
        rst_n = 1'b0;
        req_valid = 1'b0;
        mem_resp_valid = 1'b0;
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        req_valid = 1'b1;
        req_addr = 32'h0000_0500;
        expect_mem_req(32'h0000_0500);
        @(posedge clk);
        @(negedge clk);
        mem_resp_valid = 1'b1;
        mem_resp_rdata = 32'h1111_0500;
        redirect_valid = 1'b1;
        redirect_addr = 32'h0000_0600;
        expect_instr(32'h0000_0500, 32'h1111_0500, 1'b0);
        expect_mem_req(32'h0000_0600);
        @(posedge clk);
        @(negedge clk);
        redirect_valid = 1'b0;
        req_addr = 32'h0000_0504;
        mem_resp_valid = 1'b0;
        #1;
        if (!req_ready || instr_valid) begin
            $display("FAIL: spurious-hint recovery demand was not accepted as a miss");
            $fatal(1);
        end
        @(posedge clk);
        @(negedge clk);
        mem_resp_valid = 1'b1;
        mem_resp_rdata = 32'h2222_0600;
        #1;
        if (!mem_resp_ready || instr_valid) begin
            $display("FAIL: spurious hinted response leaked to mismatched demand");
            $fatal(1);
        end
        expect_mem_req(32'h0000_0504);
        @(posedge clk);
        @(negedge clk);
        mem_resp_rdata = 32'h3333_0504;
        expect_instr(32'h0000_0504, 32'h3333_0504, 1'b0);
        @(posedge clk);

        // Same-word target: replay matches by word address, so PC+2 is available
        // immediately even while the pure hint request remains outstanding.
        @(negedge clk);
        rst_n = 1'b0;
        req_valid = 1'b0;
        mem_resp_valid = 1'b0;
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;
        req_valid = 1'b1;
        req_addr = 32'h0000_0700;
        expect_mem_req(32'h0000_0700);
        @(posedge clk);
        @(negedge clk);
        mem_resp_valid = 1'b1;
        mem_resp_rdata = 32'h4444_0700;
        redirect_valid = 1'b1;
        redirect_addr = 32'h0000_0702;
        expect_instr(32'h0000_0700, 32'h4444_0700, 1'b0);
        expect_mem_req(32'h0000_0702);
        @(posedge clk);
        @(negedge clk);
        redirect_valid = 1'b0;
        mem_resp_valid = 1'b0;
        req_addr = 32'h0000_0702;
        expect_instr(32'h0000_0700, 32'h4444_0700, 1'b0);
        @(posedge clk);

        @(negedge clk);
        $display("PASS: instruction prefetch buffer fill/hit/replay/redirect/flush tests");
        $finish;
    end

    initial begin
        repeat (400) @(posedge clk);
        $display("FAIL: instruction prefetch buffer timed out");
        $fatal(1);
    end
endmodule

`default_nettype wire
