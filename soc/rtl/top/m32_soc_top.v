`default_nettype none

module m32_soc_top #(
    parameter MEM_WORDS = 4096,
    parameter MEM_ADDR_MSB = 13,
    parameter ENABLE_RVC = 1'b1
) (
    input  wire       clk,
    input  wire       rst_n,

    output wire       uart_tx_valid,
    output wire [7:0] uart_tx_data,
    input  wire       uart_tx_ready,
    output reg        sim_pass_valid,
    output reg [31:0] sim_pass_value,
    output wire       trap,
    output wire [31:0] trap_pc,
    output wire [31:0] trap_instr,
    output wire [31:0] trap_cause
);
    localparam [31:0] RESET_VECTOR = 32'h8000_0000;
    localparam [31:0] SIM_MAGIC_ADDR = 32'h1000_1010;
    localparam [31:0] UART_BASE = 32'h1000_0000;
    localparam [31:0] UART_MASK = 32'hffff_f000;

    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] imem_addr;
    /* verilator lint_on UNUSEDSIGNAL */
    wire        imem_valid;
    wire        imem_ready;
    wire [31:0] imem_rdata;
    wire        imem_resp_valid;
    /* verilator lint_off UNUSEDSIGNAL */
    wire        imem_resp_ready;
    /* verilator lint_on UNUSEDSIGNAL */
    wire        imem_resp_err;
    // dmem_valid participates in the same apparent (non-synthesizable) request/
    // response loop waived on dmem_resp_valid below; the core's decode gates
    // dmem_valid with dmem_resp_valid, so the SCC representative can land here.
    /* verilator lint_off UNOPTFLAT */
    wire        dmem_valid;
    /* verilator lint_on UNOPTFLAT */
    wire        dmem_we;
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire [3:0]  dmem_wstrb;
    wire        dmem_ready;
    /* verilator lint_off UNUSEDSIGNAL */
    wire        dmem_resp_ready;
    /* verilator lint_on UNUSEDSIGNAL */
    /* verilator lint_off UNOPTFLAT */
    wire        dmem_resp_valid;
    wire [31:0] dmem_rdata;
    /* verilator lint_on UNOPTFLAT */
    wire        dmem_resp_err;
    wire        timer_irq = 1'b0;
    wire        software_irq = 1'b0;
    /* verilator lint_off UNUSEDSIGNAL */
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
    /* verilator lint_on UNUSEDSIGNAL */

    wire uart_sel = dmem_valid && ((dmem_addr & UART_MASK) == UART_BASE);
    wire mem_sel = dmem_valid && !uart_sel;
    wire [31:0] uart_rdata;
    wire [31:0] itcm_rdata;
    wire        itcm_ready;
    wire        itcm_resp_valid;
    wire        itcm_resp_err;
    wire        ifetch_mem_req_valid;
    wire        ifetch_mem_req_ready;
    wire [31:0] ifetch_mem_req_addr;
    wire        ifetch_mem_resp_valid;
    wire        ifetch_mem_resp_ready;
    wire [31:0] ifetch_mem_resp_rdata;
    wire        ifetch_mem_resp_err;
    wire        imem_redirect_valid;
    wire [31:0] imem_redirect_addr;
    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] unused_ifetch_instr_addr;
    /* verilator lint_on UNUSEDSIGNAL */
    wire        dtcm_ready;
    wire        dtcm_resp_valid;
    wire [31:0] dtcm_rdata;
    wire        dtcm_resp_err;
    /* verilator lint_off UNUSEDSIGNAL */
    wire        unused_uart_irq;
    wire [15:0] unused_uart_clks_per_bit;
    /* verilator lint_on UNUSEDSIGNAL */

    m32_core #(
        .RESET_VECTOR(RESET_VECTOR),
        .ENABLE_RVC(ENABLE_RVC)
    ) core (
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
        .imem_redirect_valid(imem_redirect_valid),
        .imem_redirect_addr(imem_redirect_addr),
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

    m32_uart16550 uart (
        .clk(clk),
        .rst_n(rst_n),
        .mmio_valid(uart_sel),
        .mmio_we(dmem_we),
        .mmio_wstrb({3'b000, dmem_wstrb[0]}),
        .mmio_addr({dmem_addr[4:2], 2'b00}),
        .mmio_wdata({24'b0, dmem_wdata[7:0]}),
        .mmio_rdata(uart_rdata),
        .rx_valid(1'b0),
        .rx_data(8'b0),
        .rx_error(1'b0),
        .tx_ready(uart_tx_ready),
        .tx_valid(uart_tx_valid),
        .tx_data(uart_tx_data),
        .irq(unused_uart_irq),
        .clks_per_bit(unused_uart_clks_per_bit)
    );

    m32_tcm #(
        .MEM_WORDS(MEM_WORDS),
        .MEM_ADDR_MSB(MEM_ADDR_MSB),
        .READ_ONLY(1'b1),
        .ALWAYS_READY(1'b1)
    ) itcm (
        .clk(clk),
        .rst_n(rst_n),
        .req_valid(ifetch_mem_req_valid),
        .req_ready(itcm_ready),
        .req_we(1'b0),
        .req_addr(ifetch_mem_req_addr),
        .req_wdata(32'b0),
        .req_wstrb(4'b0000),
        .resp_valid(itcm_resp_valid),
        .resp_ready(ifetch_mem_resp_ready),
        .resp_rdata(itcm_rdata),
        .resp_err(itcm_resp_err)
    );

    m32_ifetch_prefetch_buffer ifetch_buffer (
        .clk(clk),
        .rst_n(rst_n),
        .flush(trap),
        .redirect_valid(imem_redirect_valid),
        .redirect_addr(imem_redirect_addr),
        .req_valid(imem_valid),
        .req_ready(imem_ready),
        .req_addr(imem_addr),
        .instr_valid(imem_resp_valid),
        .instr_ready(imem_resp_ready),
        .instr_addr(unused_ifetch_instr_addr),
        .instr_rdata(imem_rdata),
        .instr_err(imem_resp_err),
        .mem_req_valid(ifetch_mem_req_valid),
        .mem_req_ready(ifetch_mem_req_ready),
        .mem_req_addr(ifetch_mem_req_addr),
        .mem_resp_valid(ifetch_mem_resp_valid),
        .mem_resp_ready(ifetch_mem_resp_ready),
        .mem_resp_rdata(ifetch_mem_resp_rdata),
        .mem_resp_err(ifetch_mem_resp_err)
    );

    m32_tcm #(
        .MEM_WORDS(MEM_WORDS),
        .MEM_ADDR_MSB(MEM_ADDR_MSB),
        .ALWAYS_READY(1'b1)
    ) dtcm (
        .clk(clk),
        .rst_n(rst_n),
        .req_valid(mem_sel),
        .req_ready(dtcm_ready),
        .req_we(dmem_we),
        .req_addr(dmem_addr),
        .req_wdata(dmem_wdata),
        .req_wstrb(dmem_wstrb),
        .resp_valid(dtcm_resp_valid),
        .resp_ready(dmem_resp_ready),
        .resp_rdata(dtcm_rdata),
        .resp_err(dtcm_resp_err)
    );

    assign ifetch_mem_req_ready = itcm_ready;
    assign ifetch_mem_resp_valid = itcm_resp_valid;
    assign ifetch_mem_resp_rdata = itcm_rdata;
    assign ifetch_mem_resp_err = itcm_resp_err;
    assign dmem_rdata = uart_sel ? uart_rdata : dtcm_rdata;
    assign dmem_ready = uart_sel ? 1'b1 : dtcm_ready;
    assign dmem_resp_valid = uart_sel ? dmem_valid : dtcm_resp_valid;
    assign dmem_resp_err = uart_sel ? 1'b0 : dtcm_resp_err;

    always @(posedge clk) begin
        if (!rst_n) begin
            sim_pass_valid <= 1'b0;
            sim_pass_value <= 32'b0;
        end else begin
            sim_pass_valid <= 1'b0;
            if (mem_sel && dmem_we) begin
                if (dmem_addr == SIM_MAGIC_ADDR) begin
                    sim_pass_valid <= 1'b1;
                    sim_pass_value <= dmem_wdata;
                end
            end
        end
    end
endmodule

`default_nettype wire
