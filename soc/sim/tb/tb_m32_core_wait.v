`default_nettype none

module tb_m32_core_wait;
    localparam DREQ_NONE = 1'b0;
    localparam DREQ_WAIT = 1'b1;

    reg clk;
    reg rst_n;

    wire [31:0] imem_addr;
    wire        imem_valid;
    wire        imem_ready;
    wire [31:0] imem_rdata;
    wire        imem_resp_valid;
    wire        imem_resp_ready;
    wire        imem_resp_err;
    wire        unused_imem_redirect_valid;
    wire [31:0] unused_imem_redirect_addr;
    wire        dmem_valid;
    wire        dmem_we;
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire [3:0]  dmem_wstrb;
    wire        dmem_ready;
    reg         dmem_resp_valid;
    wire        dmem_resp_ready;
    reg  [31:0] dmem_rdata;
    wire        dmem_resp_err;
    wire        trap;
    wire [31:0] trap_pc;
    wire [31:0] trap_instr;
    wire [31:0] trap_cause;
    wire        timer_irq = 1'b0;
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
    wire        unused_debug_mode;

    localparam [31:0] RESET_VECTOR = 32'h8000_0000;

    reg [31:0] imem [0:15];
    reg [31:0] data_word;
    reg [31:0] pending_addr;
    reg [31:0] pending_wdata;
    reg [3:0]  pending_wstrb;
    reg        pending_we;
    reg        dreq_state;
    integer    delay_count;
    integer    hold_ready_low_count;
    integer    retire_load_count;
    integer    cycle;

    m32_core #(
        .RESET_VECTOR(RESET_VECTOR)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .timer_irq(timer_irq),
        .software_irq(software_irq),
        .external_irq(1'b0),
        .debug_req(1'b0),
        .dmem_is_local(1'b1),
        .dmem_is_dtcm(1'b1),
        .debug_mode(unused_debug_mode),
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

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    assign imem_ready = 1'b1;
    assign imem_resp_valid = imem_valid;
    assign imem_rdata = imem[imem_addr[5:2]];
    assign imem_resp_err = 1'b0;
    assign dmem_ready = (dreq_state == DREQ_NONE);
    assign dmem_resp_err = 1'b0;

    initial begin
        imem[0] = 32'h8002_00b7; // lui  x1, 0x80020
        imem[1] = 32'h0000_a103; // lw   x2, 0(x1)
        imem[2] = 32'h0011_0193; // addi x3, x2, 1
        imem[3] = 32'h02a0_0213; // addi x4, x0, 42
        imem[4] = 32'h0041_8463; // beq  x3, x4, store_ok
        imem[5] = 32'h0000_a423; // sw   x0, 8(x1)
        imem[6] = 32'h0030_a223; // sw   x3, 4(x1)
        imem[7] = 32'h0000_0013;
        imem[8] = 32'h0000_0013;
        imem[9] = 32'h0000_0013;
        imem[10] = 32'h0000_0013;
        imem[11] = 32'h0000_0013;
        imem[12] = 32'h0000_0013;
        imem[13] = 32'h0000_0013;
        imem[14] = 32'h0000_0013;
        imem[15] = 32'h0000_0013;

        data_word = 32'd41;
        pending_addr = 32'b0;
        pending_wdata = 32'b0;
        pending_wstrb = 4'b0000;
        pending_we = 1'b0;
        dreq_state = DREQ_NONE;
        delay_count = 0;
        dmem_resp_valid = 1'b0;
        dmem_rdata = 32'b0;
        hold_ready_low_count = 0;
        retire_load_count = 0;
        cycle = 0;

        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            dreq_state <= DREQ_NONE;
            dmem_resp_valid <= 1'b0;
            dmem_rdata <= 32'b0;
            hold_ready_low_count <= 0;
            retire_load_count <= 0;
            cycle <= 0;
        end else begin
            cycle <= cycle + 1;
            dmem_resp_valid <= 1'b0;

            if (retire_valid) begin
                if (retire_trap) begin
                    $display("FAIL: unexpected retire trap cause=%0d pc=0x%08x instr=0x%08x",
                             retire_trap_cause, retire_pc, retire_instr);
                    $fatal(1);
                end
                if (retire_pc == (RESET_VECTOR + 32'h0000_0004)) begin
                    if (!retire_wb_en || (retire_wb_rd != 5'd2) ||
                        (retire_wb_data != 32'd41) || !retire_mem_valid ||
                        retire_mem_we || (retire_mem_addr != 32'h8002_0000)) begin
                        $display("FAIL: load retire metadata pc=0x%08x wb_en=%0d rd=%0d data=0x%08x mem_valid=%0d mem_we=%0d mem_addr=0x%08x",
                                 retire_pc, retire_wb_en, retire_wb_rd, retire_wb_data,
                                 retire_mem_valid, retire_mem_we, retire_mem_addr);
                        $fatal(1);
                    end
                    retire_load_count <= retire_load_count + 1;
                end
                if (retire_pc == (RESET_VECTOR + 32'h0000_0014)) begin
                    $display("FAIL: wrong-path store retired");
                    $fatal(1);
                end
            end

            if (trap) begin
                $display("FAIL: unexpected trap cause=%0d pc=0x%08x instr=0x%08x",
                         trap_cause, trap_pc, trap_instr);
                $fatal(1);
            end

            if ((dreq_state == DREQ_WAIT) && !dmem_resp_valid && !imem_resp_ready) begin
                hold_ready_low_count <= hold_ready_low_count + 1;
            end

            if ((dreq_state == DREQ_NONE) && dmem_valid && dmem_ready) begin
                pending_addr <= dmem_addr;
                pending_wdata <= dmem_wdata;
                pending_wstrb <= dmem_wstrb;
                pending_we <= dmem_we;
                dreq_state <= DREQ_WAIT;
                delay_count <= 3;
            end else if (dreq_state == DREQ_WAIT) begin
                if (delay_count != 0) begin
                    delay_count <= delay_count - 1;
                end else if (dmem_resp_ready) begin
                    dmem_resp_valid <= 1'b1;
                    dmem_rdata <= data_word;
                    dreq_state <= DREQ_NONE;
                    if (pending_we) begin
                        if (pending_addr != 32'h8002_0004) begin
                            $display("FAIL: store address got 0x%08x", pending_addr);
                            $fatal(1);
                        end
                        if (pending_wstrb != 4'b1111) begin
                            $display("FAIL: store strobe got 0x%01x", pending_wstrb);
                            $fatal(1);
                        end
                        if (pending_wdata != 32'd42) begin
                            $display("FAIL: store data got 0x%08x", pending_wdata);
                            $fatal(1);
                        end
                        if (hold_ready_low_count == 0) begin
                            $display("FAIL: imem_resp_ready did not deassert during D-side wait");
                            $fatal(1);
                        end
                        if (retire_load_count != 1) begin
                            $display("FAIL: load retire count got %0d expected 1", retire_load_count);
                            $fatal(1);
                        end
                        $display("PASS: core instruction hold and branch flush during D-side wait smoke");
                        $finish;
                    end
                end
            end

            if (cycle > 100) begin
                $display("FAIL: timeout");
                $fatal(1);
            end
        end
    end
endmodule

`default_nettype wire
