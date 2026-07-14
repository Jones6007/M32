`default_nettype none

// ============================================================================
// m32_csr — Control and Status Register file (M-mode + debug + triggers)
// ----------------------------------------------------------------------------
// Holds every architectural CSR the core implements and centralises all of the
// read/write/side-effect behaviour that the RISC-V privileged and debug specs
// attach to them:
//
//   * Machine ISA/trap CSRs: mstatus, mie, mtvec, mscratch, mepc, mcause, mtval,
//     mip, plus the mcycle/minstret 64-bit counters and read-only misa/mhartid.
//   * Debug-mode CSRs: dcsr, dpc, dscratch0/1 (Debug spec 0.13.2).
//   * Trigger CSRs: tselect + two mcontrol triggers (tdata1/2 and tdata1b/2b).
//   * Zc jump-table base: jvt.
//
// Write-forwarding ("views"): a CSR written by the instruction currently in WB
// is not yet in its register on the same cycle the next instruction reads it, so
// every read and every dependent decision is taken from a *_view that forwards
// the in-flight WB write.  The core hands us that write bus (wb_csr_*) and we
// both commit it and forward it, keeping the single-cycle CSR read/modify/write
// (CSRRW/S/C) correct without an extra bubble.
//
// Update priority each cycle (mirrors the pipeline's flush arbitration):
//   mcycle always ticks -> debug entry -> breakpoint-in-debug -> trap -> normal.
// ============================================================================
module m32_csr #(
    parameter [31:0] RESET_VECTOR = 32'h8000_0000
) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        trap,            // core latched a fatal trap: freeze
    input  wire        debug_mode,      // debug_mode_q (privilege for D-mode CSRs)
    input  wire        timer_irq,
    input  wire        software_irq,
    input  wire        external_irq,
    input  wire [31:0] misa_value,

    // ---- Combinational read port (CSRRW/S/C) --------------------------------
    input  wire [11:0] read_addr,
    output reg  [31:0] read_data,
    output reg         read_valid,

    // ---- Exposed views / raw state for the core's control logic -------------
    output wire [31:0] mstatus_view,
    output wire [31:0] mie_view,
    output wire [31:0] mtvec_q_o,
    output wire [31:0] jvt_view,
    output wire [31:0] mepc_view,
    output wire [31:0] mepc_q_o,
    output wire [31:0] mcause_q_o,
    output wire [31:0] dpc_view,
    output wire [31:0] dpc_q_o,
    output wire [31:0] dcsr_view,
    output wire [31:0] dcsr_q_o,
    output wire [31:0] tdata1_q_o,
    output wire [31:0] tdata2_q_o,
    output wire [31:0] tdata1b_q_o,
    output wire [31:0] tdata2b_q_o,

    // ---- Writeback CSR write (commits and drives the forwarding views) ------
    input  wire        wb_csr_write,
    input  wire [11:0] wb_csr_addr,
    input  wire [31:0] wb_csr_write_data,

    // ---- Counter enables ----------------------------------------------------
    input  wire        minstret_en,

    // ---- Trap / mret / debug-entry events (priority-ordered, exclusive) -----
    input  wire        dbg_entry_en,
    input  wire [31:0] dbg_entry_dpc,
    input  wire [2:0]  dbg_entry_cause,
    input  wire        dbg_bp_in_debug,
    input  wire        trap_enter,
    input  wire [31:0] trap_epc,
    input  wire [31:0] trap_cause,
    input  wire [31:0] trap_value,
    input  wire        mret_en
);
    localparam [11:0] CSR_JVT = 12'h017;
    localparam [11:0] CSR_MSTATUS = 12'h300;
    localparam [11:0] CSR_MISA = 12'h301;
    localparam [11:0] CSR_MIE = 12'h304;
    localparam [11:0] CSR_MTVEC = 12'h305;
    localparam [11:0] CSR_MSCRATCH = 12'h340;
    localparam [11:0] CSR_MEPC = 12'h341;
    localparam [11:0] CSR_MCAUSE = 12'h342;
    localparam [11:0] CSR_MTVAL = 12'h343;
    localparam [11:0] CSR_MIP = 12'h344;
    localparam [11:0] CSR_MHARTID = 12'hf14;
    localparam [11:0] CSR_MCYCLE = 12'hb00;
    localparam [11:0] CSR_MINSTRET = 12'hb02;
    localparam [11:0] CSR_MCYCLEH = 12'hb80;
    localparam [11:0] CSR_MINSTRETH = 12'hb82;
    localparam [11:0] CSR_TSELECT = 12'h7a0;
    localparam [11:0] CSR_TDATA1 = 12'h7a1;
    localparam [11:0] CSR_TDATA2 = 12'h7a2;
    localparam [11:0] CSR_TINFO = 12'h7a4;
    localparam [11:0] CSR_DCSR = 12'h7b0;
    localparam [11:0] CSR_DPC = 12'h7b1;
    localparam [11:0] CSR_DSCRATCH0 = 12'h7b2;
    localparam [11:0] CSR_DSCRATCH1 = 12'h7b3;

    reg [31:0] csr_mstatus_q;
    reg [31:0] csr_mie_q;
    reg [31:0] csr_mtvec_q;
    reg [31:0] csr_jvt_q;
    reg [31:0] csr_mscratch_q;
    reg [31:0] csr_mepc_q;
    reg [31:0] csr_mcause_q;
    reg [31:0] csr_mtval_q;
    reg [31:0] csr_mip_q;
    reg [63:0] csr_mcycle_q;
    reg [63:0] csr_minstret_q;
    reg [31:0] csr_dcsr_q;
    reg [31:0] csr_dpc_q;
    reg [31:0] csr_dscratch0_q;
    reg [31:0] csr_dscratch1_q;
    reg [31:0] csr_tselect_q;
    reg [31:0] csr_tdata1_q;
    reg [31:0] csr_tdata2_q;
    reg [31:0] csr_tdata1b_q;
    reg [31:0] csr_tdata2b_q;

    function [31:0] trigger_mcontrol_warl;
        input [31:0] value;
        begin
            trigger_mcontrol_warl = (value & 32'h0ff7_fffc) | 32'h2000_0000;
        end
    endfunction

    // ---- Write-forwarding views ---------------------------------------------
    wire [31:0] csr_mstatus_view = (wb_csr_write && (wb_csr_addr == CSR_MSTATUS)) ? wb_csr_write_data : csr_mstatus_q;
    wire [31:0] csr_mie_view = (wb_csr_write && (wb_csr_addr == CSR_MIE)) ? wb_csr_write_data : csr_mie_q;
    wire [31:0] csr_mtvec_view = (wb_csr_write && (wb_csr_addr == CSR_MTVEC)) ?
                                 {wb_csr_write_data[31:2], 1'b0, wb_csr_write_data[0]} :
                                 csr_mtvec_q;
    wire [31:0] csr_jvt_view = (wb_csr_write && (wb_csr_addr == CSR_JVT)) ? wb_csr_write_data : csr_jvt_q;
    wire [31:0] csr_mscratch_view = (wb_csr_write && (wb_csr_addr == CSR_MSCRATCH)) ? wb_csr_write_data : csr_mscratch_q;
    wire [31:0] csr_mepc_view = (wb_csr_write && (wb_csr_addr == CSR_MEPC)) ? {wb_csr_write_data[31:1], 1'b0} : csr_mepc_q;
    wire [31:0] csr_mcause_view = (wb_csr_write && (wb_csr_addr == CSR_MCAUSE)) ? wb_csr_write_data : csr_mcause_q;
    wire [31:0] csr_mtval_view = (wb_csr_write && (wb_csr_addr == CSR_MTVAL)) ? wb_csr_write_data : csr_mtval_q;
    wire [31:0] csr_mip_base_view = (wb_csr_write && (wb_csr_addr == CSR_MIP)) ? wb_csr_write_data : csr_mip_q;
    wire [31:0] csr_mip_irq_bits = {20'b0, external_irq, 3'b0, timer_irq, 3'b000, software_irq, 3'b000};
    wire [31:0] csr_mip_view = csr_mip_base_view | csr_mip_irq_bits;
    wire [63:0] csr_mcycle_view =
        (wb_csr_write && (wb_csr_addr == CSR_MCYCLE)) ? {csr_mcycle_q[63:32], wb_csr_write_data} :
        (wb_csr_write && (wb_csr_addr == CSR_MCYCLEH)) ? {wb_csr_write_data, csr_mcycle_q[31:0]} :
        csr_mcycle_q;
    wire [63:0] csr_minstret_view =
        (wb_csr_write && (wb_csr_addr == CSR_MINSTRET)) ? {csr_minstret_q[63:32], wb_csr_write_data} :
        (wb_csr_write && (wb_csr_addr == CSR_MINSTRETH)) ? {wb_csr_write_data, csr_minstret_q[31:0]} :
        csr_minstret_q;
    wire [31:0] csr_dcsr_view = (wb_csr_write && (wb_csr_addr == CSR_DCSR)) ?
                                {4'd4, wb_csr_write_data[27:0]} : csr_dcsr_q;
    wire [31:0] csr_dpc_view = (wb_csr_write && (wb_csr_addr == CSR_DPC)) ?
                               {wb_csr_write_data[31:1], 1'b0} : csr_dpc_q;
    wire [31:0] csr_dscratch0_view = (wb_csr_write && (wb_csr_addr == CSR_DSCRATCH0)) ?
                                     wb_csr_write_data : csr_dscratch0_q;
    wire [31:0] csr_dscratch1_view = (wb_csr_write && (wb_csr_addr == CSR_DSCRATCH1)) ?
                                     wb_csr_write_data : csr_dscratch1_q;
    wire [31:0] csr_tselect_view = (wb_csr_write && (wb_csr_addr == CSR_TSELECT)) ?
                                   {31'b0, wb_csr_write_data[0]} : csr_tselect_q;
    wire [31:0] csr_tdata1_selected_view = csr_tselect_view[0] ? csr_tdata1b_q : csr_tdata1_q;
    wire [31:0] csr_tdata2_selected_view = csr_tselect_view[0] ? csr_tdata2b_q : csr_tdata2_q;

    assign mstatus_view = csr_mstatus_view;
    assign mie_view     = csr_mie_view;
    assign mtvec_q_o    = csr_mtvec_q;
    assign jvt_view     = csr_jvt_view;
    assign mepc_view    = csr_mepc_view;
    assign mepc_q_o     = csr_mepc_q;
    assign mcause_q_o   = csr_mcause_q;
    assign dpc_view     = csr_dpc_view;
    assign dpc_q_o      = csr_dpc_q;
    assign dcsr_view    = csr_dcsr_view;
    assign dcsr_q_o     = csr_dcsr_q;
    assign tdata1_q_o   = csr_tdata1_q;
    assign tdata2_q_o   = csr_tdata2_q;
    assign tdata1b_q_o  = csr_tdata1b_q;
    assign tdata2b_q_o  = csr_tdata2b_q;

    // ---- Combinational read port + legality ---------------------------------
    always @* begin
        case (read_addr)
            CSR_MSTATUS: read_data = csr_mstatus_view;
            CSR_MISA: read_data = misa_value;
            CSR_MIE: read_data = csr_mie_view;
            CSR_MTVEC: read_data = csr_mtvec_view;
            CSR_JVT: read_data = csr_jvt_view;
            CSR_MSCRATCH: read_data = csr_mscratch_view;
            CSR_MEPC: read_data = csr_mepc_view;
            CSR_MCAUSE: read_data = csr_mcause_view;
            CSR_MTVAL: read_data = csr_mtval_view;
            CSR_MIP: read_data = csr_mip_view;
            CSR_MHARTID: read_data = 32'b0;
            CSR_MCYCLE: read_data = csr_mcycle_view[31:0];
            CSR_MINSTRET: read_data = csr_minstret_view[31:0];
            CSR_MCYCLEH: read_data = csr_mcycle_view[63:32];
            CSR_MINSTRETH: read_data = csr_minstret_view[63:32];
            CSR_DCSR: read_data = csr_dcsr_view;
            CSR_DPC: read_data = csr_dpc_view;
            CSR_DSCRATCH0: read_data = csr_dscratch0_view;
            CSR_DSCRATCH1: read_data = csr_dscratch1_view;
            CSR_TSELECT: read_data = csr_tselect_view;
            CSR_TDATA1: read_data = csr_tdata1_selected_view;
            CSR_TDATA2: read_data = csr_tdata2_selected_view;
            CSR_TINFO: read_data = 32'h0000_0004;
            default: read_data = 32'b0;
        endcase
        case (read_addr)
            CSR_MSTATUS, CSR_MIE, CSR_MTVEC, CSR_MSCRATCH,
            CSR_JVT,
            CSR_MEPC, CSR_MCAUSE, CSR_MTVAL, CSR_MIP,
            CSR_MCYCLE, CSR_MINSTRET, CSR_MCYCLEH, CSR_MINSTRETH,
            CSR_MISA, CSR_MHARTID: read_valid = 1'b1;
            CSR_DCSR, CSR_DPC, CSR_DSCRATCH0, CSR_DSCRATCH1:
                read_valid = debug_mode;
            CSR_TSELECT, CSR_TDATA1, CSR_TDATA2, CSR_TINFO:
                read_valid = 1'b1;
            default: read_valid = 1'b0;
        endcase
    end

    // ---- Sequential update --------------------------------------------------
    always @(posedge clk) begin
        if (!rst_n) begin
            csr_mstatus_q <= 32'h0000_1800;
            csr_mie_q <= 32'b0;
            csr_mtvec_q <= RESET_VECTOR;
            csr_jvt_q <= 32'b0;
            csr_mscratch_q <= 32'b0;
            csr_mepc_q <= 32'b0;
            csr_mcause_q <= 32'b0;
            csr_mtval_q <= 32'b0;
            csr_mip_q <= 32'b0;
            csr_mcycle_q <= 64'b0;
            csr_minstret_q <= 64'b0;
            csr_dcsr_q <= 32'h4000_0003;
            csr_dpc_q <= 32'b0;
            csr_dscratch0_q <= 32'b0;
            csr_dscratch1_q <= 32'b0;
            csr_tselect_q <= 32'b0;
            csr_tdata1_q <= 32'h2000_0040;
            csr_tdata2_q <= 32'b0;
            csr_tdata1b_q <= 32'h2000_0040;
            csr_tdata2b_q <= 32'b0;
        end else if (!trap) begin
            csr_mcycle_q <= csr_mcycle_q + 64'd1;

            if (dbg_entry_en) begin
                csr_dpc_q <= dbg_entry_dpc;
                csr_dcsr_q[8:6] <= dbg_entry_cause;
                csr_dcsr_q[1:0] <= 2'b11;
            end else if (dbg_bp_in_debug) begin
                // Breakpoint taken while already in debug: pipeline flush only.
            end else if (trap_enter) begin
                csr_mepc_q <= trap_epc;
                csr_mcause_q <= trap_cause;
                csr_mtval_q <= trap_value;
                csr_mstatus_q <= {csr_mstatus_q[31:13], 2'b11, csr_mstatus_q[10:8],
                                  csr_mstatus_q[3], csr_mstatus_q[6:4],
                                  1'b0, csr_mstatus_q[2:0]};
            end else begin
                if (minstret_en) begin
                    csr_minstret_q <= csr_minstret_q + 64'd1;
                end
                if (wb_csr_write) begin
                    case (wb_csr_addr)
                        CSR_MSTATUS: csr_mstatus_q <= wb_csr_write_data;
                        CSR_MIE: csr_mie_q <= wb_csr_write_data;
                        CSR_MTVEC: csr_mtvec_q <= {wb_csr_write_data[31:2], 1'b0,
                                                  wb_csr_write_data[0]};
                        CSR_JVT: csr_jvt_q <= wb_csr_write_data;
                        CSR_MSCRATCH: csr_mscratch_q <= wb_csr_write_data;
                        CSR_MEPC: csr_mepc_q <= {wb_csr_write_data[31:1], 1'b0};
                        CSR_MCAUSE: csr_mcause_q <= wb_csr_write_data;
                        CSR_MTVAL: csr_mtval_q <= wb_csr_write_data;
                        CSR_MIP: csr_mip_q <= wb_csr_write_data;
                        CSR_MCYCLE: csr_mcycle_q[31:0] <= wb_csr_write_data;
                        CSR_MCYCLEH: csr_mcycle_q[63:32] <= wb_csr_write_data;
                        CSR_MINSTRET: csr_minstret_q[31:0] <= wb_csr_write_data;
                        CSR_MINSTRETH: csr_minstret_q[63:32] <= wb_csr_write_data;
                        CSR_DCSR: csr_dcsr_q <= {4'd4, wb_csr_write_data[27:0]};
                        CSR_DPC: csr_dpc_q <= {wb_csr_write_data[31:1], 1'b0};
                        CSR_DSCRATCH0: csr_dscratch0_q <= wb_csr_write_data;
                        CSR_DSCRATCH1: csr_dscratch1_q <= wb_csr_write_data;
                        CSR_TSELECT: csr_tselect_q <= {31'b0, wb_csr_write_data[0]};
                        CSR_TDATA1: begin
                            if (csr_tselect_q[0]) begin
                                csr_tdata1b_q <= trigger_mcontrol_warl(wb_csr_write_data);
                            end else begin
                                csr_tdata1_q <= trigger_mcontrol_warl(wb_csr_write_data);
                            end
                        end
                        CSR_TDATA2: begin
                            if (csr_tselect_q[0]) begin
                                csr_tdata2b_q <= {wb_csr_write_data[31:1], 1'b0};
                            end else begin
                                csr_tdata2_q <= {wb_csr_write_data[31:1], 1'b0};
                            end
                        end
                        default: begin
                        end
                    endcase
                end
                if (mret_en) begin
                    csr_mstatus_q <= {csr_mstatus_view[31:13], 2'b00, csr_mstatus_view[10:8],
                                      1'b1, csr_mstatus_view[6:4],
                                      csr_mstatus_view[7], csr_mstatus_view[2:0]};
                end
            end
        end
    end
endmodule

`default_nettype wire
