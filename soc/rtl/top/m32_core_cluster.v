`default_nettype none
`include "rtl/m32_memory_map.vh"

// ============================================================================
// m32_core_cluster
// ----------------------------------------------------------------------------
// Pedagogical CPU-cluster wrapper for the M32 SoC.
//
// This module encapsulates everything "inside" the processor complex so the
// top-level SoC (m32_soc_axi_top) is left with only the bus fabric, memories
// and peripherals.  It is a purely structural grouping: no behaviour, memory
// map or timing is changed relative to a flat top-level instantiation.
//
// Contents:
//   * m32_core                    - the 32-bit RISC-V pipeline
//   * m32_ifetch_prefetch_buffer  - instruction prefetch/FIFO
//   * m32_ifetch_axi_adapter      - fetch -> AXI read master
//   * m32_lsu_axi_adapter         - load/store -> AXI read/write master
//   * m32_tcm (itcm, dtcm)        - tightly-coupled instr/data memories
//   * Debug (optional)            - m32_jtag_dtm + m32_debug_module_axi
//   * Local address decode / request routing between the core, the TCMs,
//     the debug memory port and the AXI adapters.
//
// The cluster exposes three AXI *master* ports (instruction fetch, data, and
// debug) which the SoC connects to its crossbar, plus the interrupt inputs,
// the JTAG pins, the retire/trap observation signals used by the testbenches,
// and the computed `soc_rst_n` (core reset gated by the debug ndmreset).
// ============================================================================

module m32_core_cluster #(
    parameter [31:0] RESET_VECTOR = 32'h8000_0000,
    parameter        ENABLE_RVC = 1'b1,
    parameter        ENABLE_DEBUG = 1'b0,
    parameter        TCM_WORDS = 4096,
    parameter        TCM_ADDR_MSB = 13,
    parameter [1023:0] ITCM_INIT_FILE = 0,
    parameter [1023:0] DTCM_INIT_FILE = 0
) (
    input  wire        clk,
    input  wire        rst_n,

    // Interrupt inputs (from CLINT / PLIC in the SoC)
    input  wire        timer_irq,
    input  wire        software_irq,
    input  wire        external_irq,

    // JTAG pins
    input  wire        jtag_tck,
    input  wire        jtag_tms,
    input  wire        jtag_tdi,
    output wire        jtag_tdo,

    // Core reset (gated by debug ndmreset) consumed by the SoC fabric
    output wire        soc_rst_n,

    // Trap observation
    output wire        trap,
    output wire [31:0] trap_pc,
    output wire [31:0] trap_instr,
    output wire [31:0] trap_cause,

    // Data-memory observation (used by the SoC sim_pass block and TBs)
    output wire        dmem_valid,
    output wire        dmem_we,
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    output wire        dmem_ready,
    output wire        dmem_resp_ready,
    output wire        dmem_resp_valid,
    output wire        dmem_resp_err,

    // AXI master: instruction fetch (read-only)
    output wire [31:0] m_ifetch_axi_araddr,
    output wire        m_ifetch_axi_arvalid,
    input  wire        m_ifetch_axi_arready,
    input  wire [31:0] m_ifetch_axi_rdata,
    input  wire [1:0]  m_ifetch_axi_rresp,
    input  wire        m_ifetch_axi_rvalid,
    output wire        m_ifetch_axi_rready,

    // AXI master: data (read/write)
    output wire [31:0] m_data_axi_awaddr,
    output wire        m_data_axi_awvalid,
    input  wire        m_data_axi_awready,
    output wire [31:0] m_data_axi_wdata,
    output wire [3:0]  m_data_axi_wstrb,
    output wire        m_data_axi_wvalid,
    input  wire        m_data_axi_wready,
    input  wire [1:0]  m_data_axi_bresp,
    input  wire        m_data_axi_bvalid,
    output wire        m_data_axi_bready,
    output wire [31:0] m_data_axi_araddr,
    output wire        m_data_axi_arvalid,
    input  wire        m_data_axi_arready,
    input  wire [31:0] m_data_axi_rdata,
    input  wire [1:0]  m_data_axi_rresp,
    input  wire        m_data_axi_rvalid,
    output wire        m_data_axi_rready,

    // AXI master: debug module (read/write)
    output wire [31:0] m_debug_axi_awaddr,
    output wire        m_debug_axi_awvalid,
    input  wire        m_debug_axi_awready,
    output wire [31:0] m_debug_axi_wdata,
    output wire [3:0]  m_debug_axi_wstrb,
    output wire        m_debug_axi_wvalid,
    input  wire        m_debug_axi_wready,
    input  wire [1:0]  m_debug_axi_bresp,
    input  wire        m_debug_axi_bvalid,
    output wire        m_debug_axi_bready,
    output wire [31:0] m_debug_axi_araddr,
    output wire        m_debug_axi_arvalid,
    input  wire        m_debug_axi_arready,
    input  wire [31:0] m_debug_axi_rdata,
    input  wire [1:0]  m_debug_axi_rresp,
    input  wire        m_debug_axi_rvalid,
    output wire        m_debug_axi_rready
);
    localparam [31:0] ITCM_BASE = 32'h8001_0000;
    localparam [31:0] ITCM_MASK = 32'hffff_c000;
    localparam [31:0] DTCM_BASE = 32'h8002_0000;
    localparam [31:0] DTCM_MASK = 32'hffff_c000;

    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] imem_addr;
    /* verilator lint_on UNUSEDSIGNAL */
    wire        imem_valid;
    wire        imem_ready;
    wire [31:0] imem_rdata;
    wire        imem_resp_valid;
    wire        imem_resp_ready;
    wire        imem_resp_err;
    wire [3:0]  dmem_wstrb;
    wire [31:0] dmem_rdata;
    wire [31:0] dmem_local_rdata;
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
    /* verilator lint_on UNUSEDSIGNAL */

    wire        lsu_req_ready;
    wire        lsu_resp_valid;
    wire [31:0] lsu_resp_rdata;
    wire        lsu_resp_err;

    wire        core_debug_req;
    /* verilator lint_off UNOPTFLAT */
    wire        core_dmem_is_local;
    /* verilator lint_on UNOPTFLAT */
    wire        core_debug_mode;
    wire        debug_ndmreset_req;

    wire        dmi_req_valid;
    wire        dmi_req_ready;
    wire [6:0]  dmi_req_addr;
    wire [31:0] dmi_req_wdata;
    wire [1:0]  dmi_req_op;
    wire        dmi_resp_valid;
    wire        dmi_resp_ready;
    wire [31:0] dmi_resp_rdata;
    wire [1:0]  dmi_resp_op;

    wire [31:0] ifetch_mem_req_addr;
    wire        ifetch_mem_req_valid;
    wire        ifetch_mem_req_ready;
    wire [31:0] ifetch_mem_resp_rdata;
    wire        ifetch_mem_resp_valid;
    wire        ifetch_mem_resp_ready;
    wire        ifetch_mem_resp_err;
    wire        ifetch_to_itcm = ((ifetch_mem_req_addr & ITCM_MASK) == ITCM_BASE);
    wire        ifetch_to_debug =
        ENABLE_DEBUG && ((ifetch_mem_req_addr & `M32_DEBUG_MASK) == `M32_DEBUG_BASE);
    wire        ifetch_axi_req_ready;
    wire        ifetch_axi_resp_valid;
    wire [31:0] ifetch_axi_resp_rdata;
    wire        ifetch_axi_resp_err;
    wire        itcm_ready;
    wire        itcm_resp_valid;
    wire [31:0] itcm_rdata;
    wire        itcm_resp_err;
    wire        itcm_req_from_dmem;
    wire        itcm_req_valid;
    wire        itcm_req_we;
    wire [31:0] itcm_req_addr;
    wire [31:0] itcm_req_wdata;
    wire [3:0]  itcm_req_wstrb;
    wire        itcm_resp_ready;
    reg         itcm_resp_to_dmem;
    wire        dbgmem_req_from_dmem;
    wire        dbgmem_req_valid;
    wire        dbgmem_req_ready;
    wire        dbgmem_req_we;
    wire [31:0] dbgmem_req_addr;
    wire [31:0] dbgmem_req_wdata;
    wire [3:0]  dbgmem_req_wstrb;
    wire        dbgmem_resp_valid;
    wire [31:0] dbgmem_resp_rdata;
    reg         dbgmem_resp_to_dmem;
    wire        dmem_to_itcm = ((dmem_addr & ITCM_MASK) == ITCM_BASE);
    wire        dmem_to_dtcm = ((dmem_addr & DTCM_MASK) == DTCM_BASE);
    wire        dmem_to_debug =
        ENABLE_DEBUG && ((dmem_addr & `M32_DEBUG_MASK) == `M32_DEBUG_BASE);
    assign core_dmem_is_local = dmem_to_itcm || dmem_to_dtcm || dmem_to_debug;
    wire        dtcm_ready;
    wire        dtcm_resp_valid;
    wire [31:0] dtcm_rdata;
    wire        dtcm_resp_err;
    assign soc_rst_n = rst_n && !debug_ndmreset_req;
    wire        imem_redirect_valid;
    wire [31:0] imem_redirect_addr;
    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] unused_ifetch_instr_addr;
    wire        unused_core_debug_mode = core_debug_mode;
    /* verilator lint_on UNUSEDSIGNAL */

    generate
        if (ENABLE_DEBUG == 1'b0) begin : gen_debug_disabled
            assign debug_ndmreset_req = 1'b0;
            assign core_debug_req = 1'b0;
            assign jtag_tdo = 1'b0;

            assign dbgmem_req_ready = 1'b1;
            assign dbgmem_resp_valid = 1'b0;
            assign dbgmem_resp_rdata = 32'b0;

            assign dmi_req_ready = 1'b1;
            assign dmi_req_valid = 1'b0;
            assign dmi_req_addr = 7'b0;
            assign dmi_req_wdata = 32'b0;
            assign dmi_req_op = 2'b00;
            assign dmi_resp_valid = 1'b0;
            assign dmi_resp_ready = 1'b1;
            assign dmi_resp_rdata = 32'b0;
            assign dmi_resp_op = 2'b00;

            assign m_debug_axi_awaddr = 32'b0;
            assign m_debug_axi_awvalid = 1'b0;
            assign m_debug_axi_wdata = 32'b0;
            assign m_debug_axi_wstrb = 4'b0000;
            assign m_debug_axi_wvalid = 1'b0;
            assign m_debug_axi_bready = 1'b1;
            assign m_debug_axi_araddr = 32'b0;
            assign m_debug_axi_arvalid = 1'b0;
            assign m_debug_axi_rready = 1'b1;

            /* verilator lint_off UNUSEDSIGNAL */
            wire        unused_jtag_tck = jtag_tck;
            wire        unused_jtag_tms = jtag_tms;
            wire        unused_jtag_tdi = jtag_tdi;
            /* verilator lint_on UNUSEDSIGNAL */
        end else begin : gen_debug_enabled
            m32_jtag_dtm jtag_dtm (
                .clk(clk),
                .rst_n(rst_n),
                .jtag_tck(jtag_tck),
                .jtag_tms(jtag_tms),
                .jtag_tdi(jtag_tdi),
                .jtag_tdo(jtag_tdo),
                .dmi_req_valid(dmi_req_valid),
                .dmi_req_ready(dmi_req_ready),
                .dmi_req_addr(dmi_req_addr),
                .dmi_req_wdata(dmi_req_wdata),
                .dmi_req_op(dmi_req_op),
                .dmi_resp_valid(dmi_resp_valid),
                .dmi_resp_ready(dmi_resp_ready),
                .dmi_resp_rdata(dmi_resp_rdata),
                .dmi_resp_op(dmi_resp_op)
            );

            m32_debug_module_axi debug_module (
                .clk(clk),
                .rst_n(rst_n),
                .dmi_req_valid(dmi_req_valid),
                .dmi_req_ready(dmi_req_ready),
                .dmi_req_addr(dmi_req_addr),
                .dmi_req_wdata(dmi_req_wdata),
                .dmi_req_op(dmi_req_op),
                .dmi_resp_valid(dmi_resp_valid),
                .dmi_resp_ready(dmi_resp_ready),
                .dmi_resp_rdata(dmi_resp_rdata),
                .dmi_resp_op(dmi_resp_op),
                .debug_req(core_debug_req),
                .ndmreset_req(debug_ndmreset_req),
                .dbgmem_req_valid(dbgmem_req_valid),
                .dbgmem_we(dbgmem_req_we),
                .dbgmem_addr(dbgmem_req_addr),
                .dbgmem_wdata(dbgmem_req_wdata),
                .dbgmem_wstrb(dbgmem_req_wstrb),
                .dbgmem_req_ready(dbgmem_req_ready),
                .dbgmem_resp_valid(dbgmem_resp_valid),
                .dbgmem_rdata(dbgmem_resp_rdata),
                .m_axi_awaddr(m_debug_axi_awaddr),
                .m_axi_awvalid(m_debug_axi_awvalid),
                .m_axi_awready(m_debug_axi_awready),
                .m_axi_wdata(m_debug_axi_wdata),
                .m_axi_wstrb(m_debug_axi_wstrb),
                .m_axi_wvalid(m_debug_axi_wvalid),
                .m_axi_wready(m_debug_axi_wready),
                .m_axi_bresp(m_debug_axi_bresp),
                .m_axi_bvalid(m_debug_axi_bvalid),
                .m_axi_bready(m_debug_axi_bready),
                .m_axi_araddr(m_debug_axi_araddr),
                .m_axi_arvalid(m_debug_axi_arvalid),
                .m_axi_arready(m_debug_axi_arready),
                .m_axi_rdata(m_debug_axi_rdata),
                .m_axi_rresp(m_debug_axi_rresp),
                .m_axi_rvalid(m_debug_axi_rvalid),
                .m_axi_rready(m_debug_axi_rready)
            );
        end
    endgenerate

    m32_core #(
        .RESET_VECTOR(RESET_VECTOR),
        .TRAP_TO_HANDLER(1'b1),
        .ENABLE_RVC(ENABLE_RVC)
    ) core (
        .clk(clk),
        .rst_n(soc_rst_n),
        .timer_irq(timer_irq),
        .software_irq(software_irq),
        .external_irq(external_irq),
        .debug_req(core_debug_req),
        .dmem_is_local(core_dmem_is_local),
        .dmem_is_dtcm(dmem_to_dtcm),
        .debug_mode(core_debug_mode),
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
        .dmem_local_rdata(dmem_local_rdata),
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

    m32_ifetch_prefetch_buffer #(
        .PREFETCH_FIFO_LIMIT(1)
    ) ifetch_buffer (
        .clk(clk),
        .rst_n(soc_rst_n),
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

    m32_ifetch_axi_adapter ifetch_axi (
        .clk(clk),
        .rst_n(soc_rst_n),
        .req_valid(ifetch_mem_req_valid && !ifetch_to_itcm && !ifetch_to_debug),
        .req_ready(ifetch_axi_req_ready),
        .req_addr(ifetch_mem_req_addr),
        .resp_valid(ifetch_axi_resp_valid),
        .resp_ready(ifetch_mem_resp_ready),
        .resp_rdata(ifetch_axi_resp_rdata),
        .resp_err(ifetch_axi_resp_err),
        .m_axi_araddr(m_ifetch_axi_araddr),
        .m_axi_arvalid(m_ifetch_axi_arvalid),
        .m_axi_arready(m_ifetch_axi_arready),
        .m_axi_rdata(m_ifetch_axi_rdata),
        .m_axi_rresp(m_ifetch_axi_rresp),
        .m_axi_rvalid(m_ifetch_axi_rvalid),
        .m_axi_rready(m_ifetch_axi_rready)
    );

    m32_tcm #(
        .MEM_WORDS(TCM_WORDS),
        .MEM_ADDR_MSB(TCM_ADDR_MSB),
        .ALWAYS_READY(1'b1),
        .INIT_FILE(ITCM_INIT_FILE)
    ) itcm (
        .clk(clk),
        .rst_n(soc_rst_n),
        .req_valid(itcm_req_valid),
        .req_ready(itcm_ready),
        .req_we(itcm_req_we),
        .req_addr(itcm_req_addr),
        .req_wdata(itcm_req_wdata),
        .req_wstrb(itcm_req_wstrb),
        .resp_valid(itcm_resp_valid),
        .resp_ready(itcm_resp_ready),
        .resp_rdata(itcm_rdata),
        .resp_err(itcm_resp_err)
    );

    assign itcm_req_from_dmem = dmem_valid && dmem_to_itcm;
    assign itcm_req_valid = itcm_req_from_dmem || (ifetch_mem_req_valid && ifetch_to_itcm);
    assign itcm_req_we = itcm_req_from_dmem && dmem_we;
    assign itcm_req_addr = itcm_req_from_dmem ? dmem_addr : ifetch_mem_req_addr;
    assign itcm_req_wdata = itcm_req_from_dmem ? dmem_wdata : 32'b0;
    assign itcm_req_wstrb = itcm_req_from_dmem ? dmem_wstrb : 4'b0000;
    assign itcm_resp_ready = itcm_resp_to_dmem ? dmem_resp_ready : ifetch_mem_resp_ready;

    always @(posedge clk) begin
        if (!soc_rst_n) begin
            itcm_resp_to_dmem <= 1'b0;
        end else if (itcm_req_valid && itcm_ready) begin
            itcm_resp_to_dmem <= itcm_req_from_dmem;
        end
    end

    assign dbgmem_req_from_dmem = dmem_valid && dmem_to_debug;
    assign dbgmem_req_valid =
        dbgmem_req_from_dmem || (ifetch_mem_req_valid && ifetch_to_debug);
    assign dbgmem_req_we = dbgmem_req_from_dmem && dmem_we;
    assign dbgmem_req_addr = dbgmem_req_from_dmem ? dmem_addr : ifetch_mem_req_addr;
    assign dbgmem_req_wdata = dbgmem_req_from_dmem ? dmem_wdata : 32'b0;
    assign dbgmem_req_wstrb = dbgmem_req_from_dmem ? dmem_wstrb : 4'b0000;

    always @(posedge clk) begin
        if (!soc_rst_n) begin
            dbgmem_resp_to_dmem <= 1'b0;
        end else if (dbgmem_req_valid && dbgmem_req_ready) begin
            dbgmem_resp_to_dmem <= dbgmem_req_from_dmem;
        end
    end

    assign ifetch_mem_req_ready = ifetch_to_itcm ? (itcm_ready && !itcm_req_from_dmem)
                                : ifetch_to_debug ? (dbgmem_req_ready && !dbgmem_req_from_dmem)
                                : ifetch_axi_req_ready;
    assign ifetch_mem_resp_valid = (itcm_resp_valid && !itcm_resp_to_dmem) ||
                                   (dbgmem_resp_valid && !dbgmem_resp_to_dmem) ||
                                   ifetch_axi_resp_valid;
    assign ifetch_mem_resp_rdata = (itcm_resp_valid && !itcm_resp_to_dmem) ? itcm_rdata
                                  : (dbgmem_resp_valid && !dbgmem_resp_to_dmem) ? dbgmem_resp_rdata
                                  : ifetch_axi_resp_rdata;
    assign ifetch_mem_resp_err = (itcm_resp_valid && !itcm_resp_to_dmem) ? itcm_resp_err
                                : (dbgmem_resp_valid && !dbgmem_resp_to_dmem) ? 1'b0
                                : ifetch_axi_resp_err;

    m32_lsu_axi_adapter lsu_axi (
        .clk(clk),
        .rst_n(soc_rst_n),
        .req_valid(dmem_valid && !dmem_to_itcm && !dmem_to_dtcm && !dmem_to_debug),
        .req_ready(lsu_req_ready),
        .req_we(dmem_we),
        .req_addr(dmem_addr),
        .req_wdata(dmem_wdata),
        .req_wstrb(dmem_wstrb),
        .resp_valid(lsu_resp_valid),
        .resp_ready(dmem_resp_ready),
        .resp_rdata(lsu_resp_rdata),
        .resp_err(lsu_resp_err),
        .m_axi_awaddr(m_data_axi_awaddr),
        .m_axi_awvalid(m_data_axi_awvalid),
        .m_axi_awready(m_data_axi_awready),
        .m_axi_wdata(m_data_axi_wdata),
        .m_axi_wstrb(m_data_axi_wstrb),
        .m_axi_wvalid(m_data_axi_wvalid),
        .m_axi_wready(m_data_axi_wready),
        .m_axi_bresp(m_data_axi_bresp),
        .m_axi_bvalid(m_data_axi_bvalid),
        .m_axi_bready(m_data_axi_bready),
        .m_axi_araddr(m_data_axi_araddr),
        .m_axi_arvalid(m_data_axi_arvalid),
        .m_axi_arready(m_data_axi_arready),
        .m_axi_rdata(m_data_axi_rdata),
        .m_axi_rresp(m_data_axi_rresp),
        .m_axi_rvalid(m_data_axi_rvalid),
        .m_axi_rready(m_data_axi_rready)
    );

    m32_tcm #(
        .MEM_WORDS(TCM_WORDS),
        .MEM_ADDR_MSB(TCM_ADDR_MSB),
        .ALWAYS_READY(1'b1),
        .INIT_FILE(DTCM_INIT_FILE)
    ) dtcm (
        .clk(clk),
        .rst_n(soc_rst_n),
        .req_valid(dmem_valid && dmem_to_dtcm),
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

    assign dmem_ready = dmem_to_itcm ? itcm_ready
                      : dmem_to_dtcm ? dtcm_ready
                      : dmem_to_debug ? dbgmem_req_ready
                      : lsu_req_ready;
    assign dmem_resp_valid = (itcm_resp_valid && itcm_resp_to_dmem) ||
                             dtcm_resp_valid ||
                             (dbgmem_resp_valid && dbgmem_resp_to_dmem) ||
                             lsu_resp_valid;
    assign dmem_rdata = (itcm_resp_valid && itcm_resp_to_dmem) ? itcm_rdata
                      : dtcm_resp_valid ? dtcm_rdata
                      : (dbgmem_resp_valid && dbgmem_resp_to_dmem) ? dbgmem_resp_rdata
                      : lsu_resp_rdata;
    assign dmem_local_rdata = dtcm_resp_valid ? dtcm_rdata : 32'b0;
    assign dmem_resp_err = (itcm_resp_valid && itcm_resp_to_dmem) ? itcm_resp_err
                         : dtcm_resp_valid ? dtcm_resp_err
                         : (dbgmem_resp_valid && dbgmem_resp_to_dmem) ? 1'b0
                         : lsu_resp_err;

endmodule

`default_nettype wire
