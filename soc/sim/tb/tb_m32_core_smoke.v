`default_nettype none

module tb_m32_core_smoke;
    localparam MAGIC_ADDR = 32'h1000_1010;
    localparam TIMEOUT_CYCLES = 200000;
    localparam MEM_WORDS = 65536;
    localparam MEM_ADDR_MSB = 17;
`ifdef M32_TRAP_TO_HANDLER
    localparam TRAP_TO_HANDLER = 1'b1;
`else
    localparam TRAP_TO_HANDLER = 1'b0;
`endif
`ifdef M32_ENABLE_RVC
    localparam ENABLE_RVC = 1'b1;
`else
    localparam ENABLE_RVC = 1'b0;
`endif

    reg clk;
    reg rst_n;

    wire [31:0] imem_addr;
    wire        imem_valid;
    wire        imem_ready;
    wire [31:0] imem_rdata;
    wire        imem_resp_valid;
    /* verilator lint_off UNUSEDSIGNAL */
    wire        imem_resp_ready;
    /* verilator lint_on UNUSEDSIGNAL */
    wire        imem_resp_err;
    wire        unused_imem_redirect_valid;
    wire [31:0] unused_imem_redirect_addr;
    wire        dmem_valid;
    wire        dmem_we;
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire [3:0]  dmem_wstrb;
    wire        dmem_ready;
    wire        dmem_resp_ready;
    wire        dmem_resp_valid;
    wire [31:0] dmem_rdata;
    wire        dmem_resp_err;
    wire        trap;
    wire [31:0] trap_pc;
    wire [31:0] trap_instr;
    wire [31:0] trap_cause;
    wire        timer_irq;
    wire        software_irq = 1'b0;
    wire        retire_valid;
    wire [31:0] retire_pc;
    wire [31:0] retire_instr;
    wire        retire_wb_en;
    wire [4:0]  retire_wb_rd;
    wire [31:0] retire_wb_data;
    wire        retire_mem_valid;
    wire        retire_mem_we;
    wire [31:0] retire_mem_addr;
    wire [31:0] retire_mem_wdata;
    wire [3:0]  retire_mem_wstrb;
    wire        retire_trap;
    wire [31:0] retire_trap_cause;
    wire        core_debug_mode;

    reg [31:0] imem [0:MEM_WORDS-1];
    reg [31:0] dmem [0:MEM_WORDS-1];
    integer cycle;
    integer idx;
    integer expect_trap;
    integer expect_trap_cause;
    integer hex_words;
    integer hex_last_word;
    integer trap_test_seen_dmem_write;
    integer retire_trace_fd;
    integer pass_pending;
    integer pass_cycle;
    integer trap_pending;
    integer trap_cycle;
    integer timer_irq_cycle;
    integer itcm_legacy_req_count;
    integer itcm_path_retire_index;
    reg [1023:0] hex_path;
    reg [1023:0] data_hex_path;
    reg [1023:0] test_name;
    reg [1023:0] retire_trace_path;

    m32_core #(
        .RESET_VECTOR(32'h8000_0000),
        .TRAP_TO_HANDLER(TRAP_TO_HANDLER),
        .ENABLE_RVC(ENABLE_RVC)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .timer_irq(timer_irq),
        .software_irq(software_irq),
        .external_irq(1'b0),
        .debug_req(1'b0),
        .dmem_is_local(1'b1),
        .dmem_is_dtcm(dmem_addr[31:16] == 16'h8002),
        .debug_mode(core_debug_mode),
        .imem_addr(imem_addr),
        .imem_valid(imem_valid),
        .imem_ready(imem_ready),
        .imem_rdata(imem_rdata),
        .imem_resp_valid(imem_resp_valid),
        .imem_resp_ready(imem_resp_ready),
        .imem_resp_err(imem_resp_err),
        .imem_redirect_valid(unused_imem_redirect_valid),
        .imem_redirect_addr(unused_imem_redirect_addr),
        .dmem_valid(dmem_valid),
        .dmem_we(dmem_we),
        .dmem_addr(dmem_addr),
        .dmem_wdata(dmem_wdata),
        .dmem_wstrb(dmem_wstrb),
        .dmem_ready(dmem_ready),
        .dmem_resp_ready(dmem_resp_ready),
        .dmem_resp_valid(dmem_resp_valid),
        .dmem_rdata(dmem_rdata),
        .dmem_local_rdata(dmem_rdata),
        .dmem_resp_err(dmem_resp_err),
        .trap(trap),
        .trap_pc(trap_pc),
        .trap_instr(trap_instr),
        .trap_cause(trap_cause),
        .retire_valid(retire_valid),
        .retire_pc(retire_pc),
        .retire_instr(retire_instr),
        .retire_wb_en(retire_wb_en),
        .retire_wb_rd(retire_wb_rd),
        .retire_wb_data(retire_wb_data),
        .retire_mem_valid(retire_mem_valid),
        .retire_mem_we(retire_mem_we),
        .retire_mem_addr(retire_mem_addr),
        .retire_mem_wdata(retire_mem_wdata),
        .retire_mem_wstrb(retire_mem_wstrb),
        .retire_trap(retire_trap),
        .retire_trap_cause(retire_trap_cause)
    );

    task close_retire_trace;
        begin
            if (retire_trace_fd != 0) begin
                $fclose(retire_trace_fd);
                retire_trace_fd = 0;
            end
        end
    endtask

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    initial begin
        for (idx = 0; idx < MEM_WORDS; idx = idx + 1) begin
            imem[idx] = 32'h0000_0013;
            dmem[idx] = 32'b0;
        end

        hex_path = "build/tests/core_smoke.hex";
        data_hex_path = "";
        test_name = "core_smoke";
        retire_trace_path = "";
        if (!$value$plusargs("hex=%s", hex_path)) begin
            hex_path = "build/tests/core_smoke.hex";
        end
        if (!$value$plusargs("data_hex=%s", data_hex_path)) begin
            data_hex_path = "";
        end
        if (!$value$plusargs("test=%s", test_name)) begin
            test_name = "core_smoke";
        end
        if (!$value$plusargs("retire_trace=%s", retire_trace_path)) begin
            retire_trace_path = "";
        end
        expect_trap = 0;
        if (!$value$plusargs("expect_trap=%d", expect_trap)) begin
            expect_trap = 0;
        end
        hex_words = MEM_WORDS;
        if (!$value$plusargs("hex_words=%d", hex_words)) begin
            hex_words = MEM_WORDS;
        end
        hex_last_word = hex_words - 1;
        trap_test_seen_dmem_write = 0;
        retire_trace_fd = 0;
        pass_pending = 0;
        pass_cycle = 0;
        trap_pending = 0;
        trap_cycle = 0;
        itcm_legacy_req_count = 0;
        itcm_path_retire_index = 0;
        expect_trap_cause = -1;
        if (!$value$plusargs("expect_trap_cause=%d", expect_trap_cause)) begin
            expect_trap_cause = -1;
        end
        timer_irq_cycle = -1;
        if (!$value$plusargs("timer_irq_cycle=%d", timer_irq_cycle)) begin
            timer_irq_cycle = -1;
        end
        if (retire_trace_path != "") begin
            retire_trace_fd = $fopen(retire_trace_path, "w");
            if (retire_trace_fd == 0) begin
                $display("FAIL: could not open retire trace path %0s", retire_trace_path);
                $fatal(1);
            end
        end
        $display("RUN: %0s hex=%0s expect_trap=%0d expect_trap_cause=%0d",
                 test_name, hex_path, expect_trap, expect_trap_cause);
        $readmemh(hex_path, imem, 0, hex_last_word);
        if (data_hex_path != "") begin
            $readmemh(data_hex_path, dmem, 0, hex_last_word);
        end

        rst_n = 1'b0;
        cycle = 0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
    end

    assign imem_rdata = imem[imem_addr[MEM_ADDR_MSB:2]];
    assign imem_ready = 1'b1;
    assign imem_resp_valid = imem_valid;
    assign imem_resp_err = 1'b0;
    assign dmem_rdata = dmem[dmem_addr[MEM_ADDR_MSB:2]];
    assign dmem_ready = 1'b1;
    assign dmem_resp_valid = dmem_valid;
    assign dmem_resp_err = 1'b0;
    assign timer_irq = (timer_irq_cycle >= 0) && (cycle == timer_irq_cycle);

    always @(posedge clk) begin
        if (rst_n) begin
            cycle <= cycle + 1;

            if ((test_name == "core_itcm_dside_legacy") && dmem_valid &&
                (dmem_addr[31:16] == 16'h8001)) begin
                if (dut.ex_local_mem_overlap) begin
                    $display("FAIL: ITCM D-side request entered WB-overlap path");
                    $fatal(1);
                end
                itcm_legacy_req_count <= itcm_legacy_req_count + 1;
            end

            if ((test_name == "core_itcm_dside_legacy") && retire_valid && retire_mem_valid &&
                (retire_mem_addr != MAGIC_ADDR)) begin
                case (itcm_path_retire_index)
                    0: if (retire_mem_addr != 32'h8002_0000 || !retire_mem_we) $fatal(1, "DTCM-before store retire order");
                    1: if (retire_mem_addr != 32'h8002_0000 || retire_mem_we) $fatal(1, "DTCM-before load retire order");
                    2: if (retire_mem_addr != 32'h8001_1000 || !retire_mem_we) $fatal(1, "ITCM store retire order");
                    3: if (retire_mem_addr != 32'h8001_1000 || retire_mem_we) $fatal(1, "ITCM load retire order");
                    4: if (retire_mem_addr != 32'h8002_0004 || !retire_mem_we) $fatal(1, "DTCM-after store retire order");
                    5: if (retire_mem_addr != 32'h8002_0004 || retire_mem_we) $fatal(1, "DTCM-after load retire order");
                    default: $fatal(1, "unexpected memory retirement in ITCM legacy test");
                endcase
                itcm_path_retire_index <= itcm_path_retire_index + 1;
            end

            if (retire_valid && !core_debug_mode && (retire_trace_fd != 0)) begin
                $fwrite(retire_trace_fd,
                        "pc=%08x instr=%08x wb=%0d rd=%0d wbdata=%08x mem=%0d mem_we=%0d mem_addr=%08x mem_wdata=%08x mem_wstrb=%01x trap=%0d cause=%08x\n",
                        retire_pc, retire_instr, retire_wb_en, retire_wb_rd,
                        retire_wb_data, retire_mem_valid, retire_mem_we,
                        retire_mem_addr, retire_mem_wdata, retire_mem_wstrb,
                        retire_trap, retire_trap_cause);
            end

            if ((pass_pending != 0) && retire_valid && retire_mem_valid &&
                retire_mem_we && (retire_mem_addr == MAGIC_ADDR)) begin
                if ((test_name == "core_itcm_dside_legacy") &&
                    ((itcm_legacy_req_count != 2) || (itcm_path_retire_index != 6))) begin
                    $display("FAIL: ITCM legacy coverage requests=%0d retires=%0d",
                             itcm_legacy_req_count, itcm_path_retire_index);
                    $fatal(1);
                end
                $display("PASS: %0s completed in %0d cycles", test_name, pass_cycle);
                close_retire_trace();
                $finish;
            end

            if ((trap_pending != 0) && retire_valid && retire_trap) begin
                if ((retire_pc !== trap_pc) || (retire_instr !== trap_instr) ||
                    (retire_trap_cause !== trap_cause)) begin
                    $display("FAIL: %0s trap retire mismatch retire_pc=0x%08x trap_pc=0x%08x retire_cause=%0d trap_cause=%0d",
                             test_name, retire_pc, trap_pc, retire_trap_cause, trap_cause);
                    $fatal(1);
                end
                $display("PASS: %0s trapped cause=%0d at pc=0x%08x instr=0x%08x in %0d cycles",
                         test_name, trap_cause, trap_pc, trap_instr, trap_cycle);
                close_retire_trace();
                $finish;
            end

            if (dmem_valid && dmem_we) begin
                if (expect_trap != 0) begin
                    trap_test_seen_dmem_write <= 1;
                end

                // The pass/fail marker is a device (GPIO scratch) address, not
                // RAM: never fold it back into the flat imem/dmem model or it
                // would alias onto — and corrupt — the test's own code/data.
                if (dmem_addr != MAGIC_ADDR) begin
                    if (dmem_wstrb[0]) dmem[dmem_addr[MEM_ADDR_MSB:2]][7:0] <= dmem_wdata[7:0];
                    if (dmem_wstrb[1]) dmem[dmem_addr[MEM_ADDR_MSB:2]][15:8] <= dmem_wdata[15:8];
                    if (dmem_wstrb[2]) dmem[dmem_addr[MEM_ADDR_MSB:2]][23:16] <= dmem_wdata[23:16];
                    if (dmem_wstrb[3]) dmem[dmem_addr[MEM_ADDR_MSB:2]][31:24] <= dmem_wdata[31:24];
                    if (dmem_wstrb[0]) imem[dmem_addr[MEM_ADDR_MSB:2]][7:0] <= dmem_wdata[7:0];
                    if (dmem_wstrb[1]) imem[dmem_addr[MEM_ADDR_MSB:2]][15:8] <= dmem_wdata[15:8];
                    if (dmem_wstrb[2]) imem[dmem_addr[MEM_ADDR_MSB:2]][23:16] <= dmem_wdata[23:16];
                    if (dmem_wstrb[3]) imem[dmem_addr[MEM_ADDR_MSB:2]][31:24] <= dmem_wdata[31:24];
                end

                if (dmem_addr == MAGIC_ADDR) begin
                    if (expect_trap != 0) begin
                        $display("FAIL: %0s reached magic pass/fail path while expecting trap", test_name);
                        $fatal(1);
                    end
                    if (dmem_wdata == 32'h0000_0001) begin
                        pass_pending <= 1;
                        pass_cycle <= cycle;
                    end else begin
                        $display("FAIL: magic value 0x%08x", dmem_wdata);
                        $fatal(1);
                    end
                end
            end

            if (trap) begin
                if (expect_trap != 0) begin
                    if (imem_addr !== trap_pc) begin
                        $display("FAIL: %0s trap PC mismatch imem_addr=0x%08x trap_pc=0x%08x",
                                 test_name, imem_addr, trap_pc);
                        $fatal(1);
                    end
                    if (trap_test_seen_dmem_write != 0) begin
                        $display("FAIL: %0s performed dmem write before expected trap", test_name);
                        $fatal(1);
                    end
                    if ((expect_trap_cause >= 0) && (trap_cause !== expect_trap_cause[31:0])) begin
                        $display("FAIL: %0s trap cause got %0d expected %0d at pc=0x%08x instr=0x%08x",
                                 test_name, trap_cause, expect_trap_cause, trap_pc, trap_instr);
                        $fatal(1);
                    end
                    if (retire_valid && retire_trap) begin
                        if ((retire_pc !== trap_pc) || (retire_instr !== trap_instr) ||
                            (retire_trap_cause !== trap_cause)) begin
                            $display("FAIL: %0s trap retire mismatch retire_pc=0x%08x trap_pc=0x%08x retire_cause=%0d trap_cause=%0d",
                                     test_name, retire_pc, trap_pc, retire_trap_cause, trap_cause);
                            $fatal(1);
                        end
                        $display("PASS: %0s trapped cause=%0d at pc=0x%08x instr=0x%08x in %0d cycles",
                                 test_name, trap_cause, trap_pc, trap_instr, cycle);
                        close_retire_trace();
                        $finish;
                    end else begin
                        trap_pending <= 1;
                        trap_cycle <= cycle;
                    end
                end else begin
                    $display("FAIL: trap cause=%0d at pc=0x%08x instr=0x%08x",
                             trap_cause, trap_pc, trap_instr);
                    $fatal(1);
                end
            end

            if (cycle > TIMEOUT_CYCLES) begin
                $display("FAIL: timeout");
                $fatal(1);
            end
        end
    end
endmodule

`default_nettype wire
