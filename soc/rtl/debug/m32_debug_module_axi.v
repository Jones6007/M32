`default_nettype none

module m32_debug_module_axi (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        dmi_req_valid,
    output wire        dmi_req_ready,
    input  wire [6:0]  dmi_req_addr,
    input  wire [31:0] dmi_req_wdata,
    input  wire [1:0]  dmi_req_op,
    output reg         dmi_resp_valid,
    input  wire        dmi_resp_ready,
    output reg  [31:0] dmi_resp_rdata,
    output reg  [1:0]  dmi_resp_op,

    output wire        debug_req,
    output wire        ndmreset_req,

    input  wire        dbgmem_req_valid,
    input  wire        dbgmem_we,
    input  wire [31:0] dbgmem_addr,
    input  wire [31:0] dbgmem_wdata,
    input  wire [3:0]  dbgmem_wstrb,
    output wire        dbgmem_req_ready,
    output reg         dbgmem_resp_valid,
    output reg  [31:0] dbgmem_rdata,

    output wire [31:0] m_axi_awaddr,
    output wire        m_axi_awvalid,
    input  wire        m_axi_awready,
    output wire [31:0] m_axi_wdata,
    output wire [3:0]  m_axi_wstrb,
    output wire        m_axi_wvalid,
    input  wire        m_axi_wready,
    input  wire [1:0]  m_axi_bresp,
    input  wire        m_axi_bvalid,
    output wire        m_axi_bready,
    output wire [31:0] m_axi_araddr,
    output wire        m_axi_arvalid,
    input  wire        m_axi_arready,
    input  wire [31:0] m_axi_rdata,
    input  wire [1:0]  m_axi_rresp,
    input  wire        m_axi_rvalid,
    output wire        m_axi_rready
);
    localparam [1:0] DMI_OP_READ = 2'b01;
    localparam [1:0] DMI_OP_WRITE = 2'b10;
    localparam [1:0] DMI_RESP_SUCCESS = 2'b00;
    localparam [1:0] DMI_RESP_FAILED = 2'b10;

    localparam [6:0] DMI_DATA0 = 7'h04;
    localparam [6:0] DMI_DATA1 = 7'h05;
    localparam [6:0] DMI_DMCONTROL = 7'h10;
    localparam [6:0] DMI_DMSTATUS = 7'h11;
    localparam [6:0] DMI_HARTINFO = 7'h12;
    localparam [6:0] DMI_HALTSUM1 = 7'h13;
    localparam [6:0] DMI_HAWINDOWSEL = 7'h14;
    localparam [6:0] DMI_HAWINDOW = 7'h15;
    localparam [6:0] DMI_ABSTRACTCS = 7'h16;
    localparam [6:0] DMI_COMMAND = 7'h17;
    localparam [6:0] DMI_ABSTRACTAUTO = 7'h18;
    localparam [6:0] DMI_CONFSTRPTR0 = 7'h19;
    localparam [6:0] DMI_CONFSTRPTR1 = 7'h1a;
    localparam [6:0] DMI_CONFSTRPTR2 = 7'h1b;
    localparam [6:0] DMI_CONFSTRPTR3 = 7'h1c;
    localparam [6:0] DMI_NEXTDM = 7'h1d;
    localparam [6:0] DMI_PROGBUF0 = 7'h20;
    localparam [6:0] DMI_PROGBUF1 = 7'h21;
    localparam [6:0] DMI_AUTHDATA = 7'h30;
    localparam [6:0] DMI_SBCS = 7'h38;
    localparam [6:0] DMI_SBADDRESS0 = 7'h39;
    localparam [6:0] DMI_SBDATA0 = 7'h3c;
    localparam [6:0] DMI_HALTSUM0 = 7'h40;
    localparam [6:0] DMI_HALTSUM2 = 7'h34;
    localparam [6:0] DMI_HALTSUM3 = 7'h35;

    localparam [31:0] DBG_HALTED = 32'h0000_0100;
    localparam [31:0] DBG_GOING = 32'h0000_0104;
    localparam [31:0] DBG_RESUMING = 32'h0000_0108;
    localparam [31:0] DBG_EXCEPTION = 32'h0000_010c;
    localparam [31:0] DBG_WHERETO = 32'h0000_0300;
    localparam [31:0] DBG_ABSTRACT0 = 32'h0000_0340;
    localparam [31:0] DBG_ABSTRACT1 = 32'h0000_0344;
    localparam [31:0] DBG_ABSTRACT_EBREAK = 32'h0000_0348;
    localparam [31:0] DBG_PROGBUF0 = 32'h0000_0360;
    localparam [31:0] DBG_PROGBUF1 = 32'h0000_0364;
    localparam [31:0] DBG_PROGBUF_EBREAK = 32'h0000_0368;
    localparam [31:0] DBG_DATA0 = 32'h0000_0380;
    localparam [31:0] DBG_DATA1 = 32'h0000_0384;
    localparam [31:0] DBG_FLAGS = 32'h0000_0400;
    localparam [31:0] INSN_NOP = 32'h0000_0013;
    localparam [31:0] INSN_EBREAK = 32'h0010_0073;
    localparam [31:0] INSN_DRET = 32'h7b20_0073;
    localparam [4:0]  REG_S0 = 5'd8;
    localparam [4:0]  REG_S1 = 5'd9;

    localparam [1:0] AXI_RESP_OKAY = 2'b00;
    localparam [1:0] SBA_IDLE = 2'd0;
    localparam [1:0] SBA_WRITE = 2'd1;
    localparam [1:0] SBA_READ = 2'd2;
    localparam [2:0] SBA_ACCESS_8 = 3'd0;
    localparam [2:0] SBA_ACCESS_16 = 3'd1;
    localparam [2:0] SBA_ACCESS_32 = 3'd2;
    localparam [2:0] SBA_ERR_NONE = 3'd0;
    localparam [2:0] SBA_ERR_BADADDR = 3'd2;
    localparam [2:0] SBA_ERR_BADACCESS = 3'd3;

    localparam [1:0] CMD_IDLE = 2'd0;
    localparam [1:0] CMD_WAIT_GOING = 2'd1;
    localparam [1:0] CMD_WAIT_HALTED = 2'd2;

    reg [31:0] dmcontrol_q;
    reg [31:0] data0_q;
    reg [31:0] data1_q;
    reg        dbg_data_write_pending_q;
    reg        dbg_data_write_sel_q;
    reg [31:0] dbg_data_write_value_q;
    reg [31:0] command_q;
    reg [31:0] abstractauto_q;
    reg [31:0] progbuf0_q;
    reg [31:0] progbuf1_q;
    reg [2:0]  abstract_cmderr_q;
    reg        abstract_busy_q;
    reg [31:0] sbcs_q;
    reg [31:0] sbaddress0_q;
    reg [31:0] sbdata0_q;
    reg [31:0] sba_addr_q;
    reg [2:0]  sba_access_q;
    reg [1:0]  sba_state_q;
    reg        sba_aw_done_q;
    reg        sba_w_done_q;
    reg [2:0]  sba_error_q;
    reg        sba_busy_error_q;

    reg        halted_q;
    reg        resumeack_q;
    reg        havereset_q;
    reg        flags_go_q;
    reg        flags_resume_q;
    reg [31:0] whereto_q;
    reg [31:0] abstract0_q;
    reg [31:0] abstract1_q;
    reg [1:0]  cmd_state_q;
    reg        command_postincrement_q;
    reg [31:0] command_saved_q;

    wire dmi_fire = dmi_req_valid && dmi_req_ready;
    wire dmi_write = dmi_req_op == DMI_OP_WRITE;
    wire dmi_read = dmi_req_op == DMI_OP_READ;
    wire dmi_nop = dmi_req_op == 2'b00;
    wire dmi_op_supported = dmi_nop || dmi_read || dmi_write;
    wire sba_busy = sba_state_q != SBA_IDLE;
    wire [2:0] sba_access = sbcs_q[19:17];
    wire [31:0] sba_start_addr =
        (dmi_req_addr == DMI_SBADDRESS0) ? dmi_req_wdata : sbaddress0_q;
    wire sba_access_supported =
        (sba_access == SBA_ACCESS_8) ||
        (sba_access == SBA_ACCESS_16) ||
        (sba_access == SBA_ACCESS_32);
    wire sba_access_aligned =
        ((sba_access == SBA_ACCESS_8) ||
         ((sba_access == SBA_ACCESS_16) && (sba_start_addr[0] == 1'b0)) ||
         ((sba_access == SBA_ACCESS_32) && (sba_start_addr[1:0] == 2'b00)));
    wire sba_can_start = !sba_busy && (sba_error_q == SBA_ERR_NONE) && !sba_busy_error_q;
    wire start_sba_write =
        dmi_fire && dmi_write && (dmi_req_addr == DMI_SBDATA0) && sba_can_start &&
        sba_access_supported && sba_access_aligned;
    wire start_sba_read_explicit =
        dmi_fire && dmi_read && (dmi_req_addr == DMI_SBDATA0) && sba_can_start &&
        sba_access_supported && sba_access_aligned;
    wire start_sba_read_on_addr =
        dmi_fire && dmi_write && (dmi_req_addr == DMI_SBADDRESS0) && sbcs_q[20] &&
        sba_can_start && sba_access_supported && sba_access_aligned;
    wire start_sba_read_on_data =
        dmi_fire && dmi_read && (dmi_req_addr == DMI_SBDATA0) && sbcs_q[15] &&
        sba_can_start && sba_access_supported && sba_access_aligned;
    wire start_sba_read = start_sba_read_explicit || start_sba_read_on_addr ||
                          start_sba_read_on_data;
    wire sba_start_invalid =
        dmi_fire &&
        (((dmi_write && (dmi_req_addr == DMI_SBDATA0)) ||
          (dmi_read && (dmi_req_addr == DMI_SBDATA0)) ||
          (dmi_write && (dmi_req_addr == DMI_SBADDRESS0) && sbcs_q[20])) &&
         sba_can_start && (!sba_access_supported || !sba_access_aligned));
    wire dmi_sba_transaction_access =
        (dmi_read || dmi_write) &&
        ((dmi_req_addr == DMI_SBADDRESS0) || (dmi_req_addr == DMI_SBDATA0));
    wire dmi_abstract_explicit_start = dmi_write && (dmi_req_addr == DMI_COMMAND);
    wire dmi_abstract_autoexec =
        (((dmi_req_addr == DMI_DATA0) && abstractauto_q[0]) ||
         ((dmi_req_addr == DMI_DATA1) && abstractauto_q[1])) ||
        ((dmi_req_addr == DMI_PROGBUF0) && abstractauto_q[16]) ||
        ((dmi_req_addr == DMI_PROGBUF1) && abstractauto_q[17]);
    wire dmi_abstract_auto_start = (dmi_read || dmi_write) && dmi_abstract_autoexec;
    wire dmi_abstract_start = dmi_abstract_explicit_start || dmi_abstract_auto_start;
    wire dmi_abstract_busy_register_access =
        abstract_busy_q &&
        (((dmi_req_addr == DMI_DATA0) || (dmi_req_addr == DMI_DATA1) ||
          (dmi_req_addr == DMI_PROGBUF0) || (dmi_req_addr == DMI_PROGBUF1)) ||
         (dmi_write && ((dmi_req_addr == DMI_COMMAND) ||
                        (dmi_req_addr == DMI_ABSTRACTAUTO) ||
                        (dmi_req_addr == DMI_ABSTRACTCS))));
    wire dmi_busy_conflict = (sba_busy && dmi_sba_transaction_access) ||
                             dmi_abstract_busy_register_access;
    wire axi_write_done = (sba_state_q == SBA_WRITE) && m_axi_bvalid && m_axi_bready;
    wire axi_read_done = (sba_state_q == SBA_READ) && m_axi_rvalid && m_axi_rready;
    wire abstract_command_start =
        dmi_fire && !dmi_busy_conflict && (abstract_cmderr_q == 3'b000) &&
        (dmi_abstract_explicit_start || dmi_abstract_auto_start);
    wire [31:0] active_abstract_command =
        dmi_abstract_explicit_start ? dmi_req_wdata : command_q;
    wire [31:0] active_data1 =
        (dmi_fire && dmi_write && (dmi_req_addr == DMI_DATA1)) ? dmi_req_wdata : data1_q;

    wire abstract_command_is_access_reg = active_abstract_command[31:24] == 8'h00;
    wire abstract_command_is_access_mem = active_abstract_command[31:24] == 8'h02;
    wire abstract_command_transfer = active_abstract_command[17];
    wire abstract_command_write_reg = active_abstract_command[16];
    wire abstract_command_write_mem = active_abstract_command[16];
    wire abstract_command_postexec = active_abstract_command[18];
    wire abstract_command_postincrement = active_abstract_command[19];
    wire [2:0] abstract_command_aamsize = active_abstract_command[22:20];
    wire abstract_command_aarsize_32 = active_abstract_command[22:20] == 3'd2;
    wire abstract_command_is_gpr = active_abstract_command[15:5] == 11'h080;
    wire abstract_command_is_csr = active_abstract_command[15:12] == 4'h0;
    wire [4:0] abstract_gpr = active_abstract_command[4:0];
    wire [11:0] abstract_csr = active_abstract_command[11:0];
    wire dbgmem_fire = dbgmem_req_valid && dbgmem_req_ready;
    wire dbgmem_write = dbgmem_fire && dbgmem_we;
    wire hart_wrote_halted = dbgmem_write && (dbgmem_addr[11:0] == DBG_HALTED[11:0]);
    wire hart_wrote_going = dbgmem_write && (dbgmem_addr[11:0] == DBG_GOING[11:0]);
    wire hart_wrote_resuming = dbgmem_write && (dbgmem_addr[11:0] == DBG_RESUMING[11:0]);
    wire hart_wrote_exception = dbgmem_write && (dbgmem_addr[11:0] == DBG_EXCEPTION[11:0]);

    assign dmi_req_ready = !dmi_resp_valid;
    assign dbgmem_req_ready = 1'b1;
    assign debug_req = dmcontrol_q[0] && dmcontrol_q[31] && !halted_q;
    assign ndmreset_req = dmcontrol_q[0] && dmcontrol_q[1];

    assign m_axi_awaddr = sba_addr_q;
    assign m_axi_awvalid = (sba_state_q == SBA_WRITE) && !sba_aw_done_q;
    assign m_axi_wdata = sba_write_data(sbdata0_q, sba_addr_q[1:0], sba_access_q);
    assign m_axi_wstrb = sba_write_strobe(sba_addr_q[1:0], sba_access_q);
    assign m_axi_wvalid = (sba_state_q == SBA_WRITE) && !sba_w_done_q;
    assign m_axi_bready = sba_state_q == SBA_WRITE;
    assign m_axi_araddr = sba_addr_q;
    assign m_axi_arvalid = sba_state_q == SBA_READ;
    assign m_axi_rready = sba_state_q == SBA_READ;

    function [31:0] encode_i;
        input [11:0] imm;
        input [4:0] rs1;
        input [2:0] funct3;
        input [4:0] rd;
        input [6:0] opcode;
        begin
            encode_i = {imm, rs1, funct3, rd, opcode};
        end
    endfunction

    function [31:0] encode_s;
        input [11:0] imm;
        input [4:0] rs2;
        input [4:0] rs1;
        input [2:0] funct3;
        begin
            encode_s = {imm[11:5], rs2, rs1, funct3, imm[4:0], 7'b0100011};
        end
    endfunction

    function [31:0] encode_csr;
        input [11:0] csr;
        input [4:0] rs1;
        input [2:0] funct3;
        input [4:0] rd;
        begin
            encode_csr = {csr, rs1, funct3, rd, 7'b1110011};
        end
    endfunction

    function [31:0] encode_jal;
        input [31:0] pc;
        input [31:0] target;
        reg signed [31:0] off;
        begin
            off = $signed(target) - $signed(pc);
            encode_jal = {off[20], off[10:1], off[11], off[19:12], 5'd0, 7'b1101111};
        end
    endfunction

    function [31:0] load_instr;
        input [4:0] rd;
        input [4:0] rs1;
        input [11:0] imm;
        input [2:0] size;
        begin
            case (size)
                SBA_ACCESS_8: load_instr = encode_i(imm, rs1, 3'b100, rd, 7'b0000011);
                SBA_ACCESS_16: load_instr = encode_i(imm, rs1, 3'b101, rd, 7'b0000011);
                default: load_instr = encode_i(imm, rs1, 3'b010, rd, 7'b0000011);
            endcase
        end
    endfunction

    function [31:0] store_instr;
        input [4:0] rs2;
        input [4:0] rs1;
        input [11:0] imm;
        input [2:0] size;
        begin
            case (size)
                SBA_ACCESS_8: store_instr = encode_s(imm, rs2, rs1, 3'b000);
                SBA_ACCESS_16: store_instr = encode_s(imm, rs2, rs1, 3'b001);
                default: store_instr = encode_s(imm, rs2, rs1, 3'b010);
            endcase
        end
    endfunction

    function [31:0] abstract0_instr;
        input [31:0] command;
        begin
            if (command[31:24] == 8'h02) begin
                abstract0_instr = command[16] ?
                    load_instr(REG_S1, 5'd0, DBG_DATA0[11:0], SBA_ACCESS_32) :
                    load_instr(REG_S1, REG_S0, 12'd0, command[22:20]);
            end else if (!command[17]) begin
                abstract0_instr = command[18] ?
                    encode_jal(DBG_ABSTRACT0, DBG_PROGBUF0) : INSN_NOP;
            end else if (command[15:5] == 11'h080) begin
                if (command[4:0] == REG_S0) begin
                    abstract0_instr = command[16] ?
                        load_instr(REG_S0, 5'd0, DBG_DATA0[11:0], SBA_ACCESS_32) :
                        encode_csr(12'h7b2, 5'd0, 3'b010, REG_S0);
                end else begin
                    abstract0_instr = command[16] ?
                        load_instr(command[4:0], 5'd0, DBG_DATA0[11:0], SBA_ACCESS_32) :
                        store_instr(command[4:0], 5'd0, DBG_DATA0[11:0], SBA_ACCESS_32);
                end
            end else if (command[15:12] == 4'h0) begin
                abstract0_instr = command[16] ?
                    load_instr(REG_S0, 5'd0, DBG_DATA0[11:0], SBA_ACCESS_32) :
                    encode_csr(command[11:0], 5'd0, 3'b010, REG_S0);
            end else begin
                abstract0_instr = INSN_NOP;
            end
        end
    endfunction

    function [31:0] abstract1_instr;
        input [31:0] command;
        begin
            if (command[31:24] == 8'h02) begin
                abstract1_instr = command[16] ?
                    store_instr(REG_S1, REG_S0, 12'd0, command[22:20]) :
                    store_instr(REG_S1, 5'd0, DBG_DATA0[11:0], SBA_ACCESS_32);
            end else if (!command[17]) begin
                abstract1_instr = INSN_NOP;
            end else if ((command[15:5] == 11'h080) && (command[4:0] == REG_S0)) begin
                abstract1_instr = command[16] ?
                    encode_csr(12'h7b2, REG_S0, 3'b001, 5'd0) :
                    store_instr(REG_S0, 5'd0, DBG_DATA0[11:0], SBA_ACCESS_32);
            end else if (command[15:5] == 11'h080) begin
                abstract1_instr = command[18] ?
                    encode_jal(DBG_ABSTRACT1, DBG_PROGBUF0) : INSN_NOP;
            end else if (command[15:12] == 4'h0) begin
                abstract1_instr = command[16] ?
                    encode_csr(command[11:0], REG_S0, 3'b001, 5'd0) :
                    store_instr(REG_S0, 5'd0, DBG_DATA0[11:0], SBA_ACCESS_32);
            end else begin
                abstract1_instr = INSN_NOP;
            end
        end
    endfunction

    function abstract_command_supported;
        input [31:0] command;
        input [31:0] address;
        reg access_reg_ok;
        reg access_mem_ok;
        begin
            access_reg_ok =
                (command[31:24] == 8'h00) &&
                (command[22:20] == 3'd2) &&
                ((command[15:5] == 11'h080) || (command[15:12] == 4'h0)) &&
                (!command[18] || !command[17] || (command[15:5] == 11'h080));
            access_mem_ok =
                (command[31:24] == 8'h02) &&
                !command[23] &&
                ((command[22:20] == SBA_ACCESS_8) ||
                 (command[22:20] == SBA_ACCESS_16) ||
                 (command[22:20] == SBA_ACCESS_32)) &&
                ((command[22:20] == SBA_ACCESS_8) ||
                 ((command[22:20] == SBA_ACCESS_16) && (address[0] == 1'b0)) ||
                 ((command[22:20] == SBA_ACCESS_32) && (address[1:0] == 2'b00)));
            abstract_command_supported = halted_q && (access_reg_ok || access_mem_ok);
        end
    endfunction

    function [31:0] abstract_command_incremented;
        input [31:0] command;
        begin
            abstract_command_incremented = {command[31:16], command[15:0] + 16'd1};
        end
    endfunction

    function [31:0] dmstatus_value;
        input unused;
        begin
            dmstatus_value = 32'b0;
            dmstatus_value[22] = 1'b1;
            dmstatus_value[17] = resumeack_q;
            dmstatus_value[16] = resumeack_q;
            dmstatus_value[19] = havereset_q;
            dmstatus_value[18] = havereset_q;
            dmstatus_value[13] = ndmreset_req;
            dmstatus_value[12] = ndmreset_req;
            dmstatus_value[11] = !ndmreset_req && !halted_q;
            dmstatus_value[10] = !ndmreset_req && !halted_q;
            dmstatus_value[9] = !ndmreset_req && halted_q;
            dmstatus_value[8] = !ndmreset_req && halted_q;
            dmstatus_value[7] = 1'b1;
            dmstatus_value[3:0] = 4'd2;
        end
    endfunction

    function [31:0] abstractcs_value;
        input unused;
        begin
            abstractcs_value = 32'b0;
            abstractcs_value[29] = 1'b1;
            abstractcs_value[28:24] = 5'd2;
            abstractcs_value[12] = abstract_busy_q;
            abstractcs_value[10:8] = abstract_cmderr_q;
            abstractcs_value[3:0] = 4'd2;
        end
    endfunction

    function [31:0] sba_write_data;
        input [31:0] data;
        input [1:0] addr_low;
        input [2:0] access;
        begin
            case (access)
                SBA_ACCESS_8: begin
                    case (addr_low)
                        2'd0: sba_write_data = {24'b0, data[7:0]};
                        2'd1: sba_write_data = {16'b0, data[7:0], 8'b0};
                        2'd2: sba_write_data = {8'b0, data[7:0], 16'b0};
                        default: sba_write_data = {data[7:0], 24'b0};
                    endcase
                end
                SBA_ACCESS_16: begin
                    if (addr_low[1]) begin
                        sba_write_data = {data[15:0], 16'b0};
                    end else begin
                        sba_write_data = {16'b0, data[15:0]};
                    end
                end
                default: sba_write_data = data;
            endcase
        end
    endfunction

    function [3:0] sba_write_strobe;
        input [1:0] addr_low;
        input [2:0] access;
        begin
            case (access)
                SBA_ACCESS_8: sba_write_strobe = 4'b0001 << addr_low;
                SBA_ACCESS_16: sba_write_strobe = 4'b0011 << {addr_low[1], 1'b0};
                default: sba_write_strobe = 4'b1111;
            endcase
        end
    endfunction

    function [31:0] sba_read_data;
        input [31:0] data;
        input [1:0] addr_low;
        input [2:0] access;
        begin
            case (access)
                SBA_ACCESS_8: begin
                    case (addr_low)
                        2'd0: sba_read_data = {24'b0, data[7:0]};
                        2'd1: sba_read_data = {24'b0, data[15:8]};
                        2'd2: sba_read_data = {24'b0, data[23:16]};
                        default: sba_read_data = {24'b0, data[31:24]};
                    endcase
                end
                SBA_ACCESS_16: begin
                    if (addr_low[1]) begin
                        sba_read_data = {16'b0, data[31:16]};
                    end else begin
                        sba_read_data = {16'b0, data[15:0]};
                    end
                end
                default: sba_read_data = data;
            endcase
        end
    endfunction

    function [31:0] sba_increment;
        input [2:0] access;
        begin
            case (access)
                SBA_ACCESS_8: sba_increment = 32'd1;
                SBA_ACCESS_16: sba_increment = 32'd2;
                default: sba_increment = 32'd4;
            endcase
        end
    endfunction

    function [31:0] sbcs_value;
        input unused;
        reg [31:0] value;
        begin
            value = 32'b0;
            value[31:29] = 3'd1;
            value[22] = sba_busy_error_q;
            value[21] = sba_busy;
            value[20] = sbcs_q[20];
            value[19:17] = sbcs_q[19:17];
            value[16] = sbcs_q[16];
            value[15] = sbcs_q[15];
            value[14:12] = sba_error_q;
            value[11:5] = 7'd32;
            value[2] = 1'b1;
            value[1] = 1'b1;
            value[0] = 1'b1;
            sbcs_value = value;
        end
    endfunction

    function [31:0] read_dmi_reg;
        input [6:0] addr;
        begin
            case (addr)
                DMI_DATA0: read_dmi_reg = data0_q;
                DMI_DATA1: read_dmi_reg = data1_q;
                DMI_DMCONTROL: read_dmi_reg = dmcontrol_q;
                DMI_DMSTATUS: read_dmi_reg = dmstatus_value(1'b0);
                DMI_HARTINFO: read_dmi_reg = 32'h0020_0000;
                DMI_HALTSUM1: read_dmi_reg = 32'b0;
                DMI_HAWINDOWSEL: read_dmi_reg = 32'b0;
                DMI_HAWINDOW: read_dmi_reg = 32'b0;
                DMI_ABSTRACTCS: read_dmi_reg = abstractcs_value(1'b0);
                DMI_COMMAND: read_dmi_reg = 32'b0;
                DMI_ABSTRACTAUTO: read_dmi_reg = abstractauto_q;
                DMI_CONFSTRPTR0: read_dmi_reg = 32'b0;
                DMI_CONFSTRPTR1: read_dmi_reg = 32'b0;
                DMI_CONFSTRPTR2: read_dmi_reg = 32'b0;
                DMI_CONFSTRPTR3: read_dmi_reg = 32'b0;
                DMI_NEXTDM: read_dmi_reg = 32'b0;
                DMI_PROGBUF0: read_dmi_reg = progbuf0_q;
                DMI_PROGBUF1: read_dmi_reg = progbuf1_q;
                DMI_AUTHDATA: read_dmi_reg = 32'b0;
                DMI_SBCS: read_dmi_reg = sbcs_value(1'b0);
                DMI_SBADDRESS0: read_dmi_reg = sbaddress0_q;
                DMI_SBDATA0: read_dmi_reg = sbdata0_q;
                DMI_HALTSUM0: read_dmi_reg = {31'b0, halted_q && !ndmreset_req};
                DMI_HALTSUM2: read_dmi_reg = 32'b0;
                DMI_HALTSUM3: read_dmi_reg = 32'b0;
                default: read_dmi_reg = 32'b0;
            endcase
        end
    endfunction

    function [31:0] dmcontrol_write_value;
        input [31:0] value;
        begin
            dmcontrol_write_value = 32'b0;
            dmcontrol_write_value[31] = value[31];
            dmcontrol_write_value[1] = value[1];
            dmcontrol_write_value[0] = value[0];
        end
    endfunction

    function [31:0] dbgmem_read_value;
        input [11:0] addr;
        begin
            case (addr)
                DBG_WHERETO[11:0]: dbgmem_read_value = whereto_q;
                DBG_ABSTRACT0[11:0]: dbgmem_read_value = abstract0_q;
                DBG_ABSTRACT1[11:0]: dbgmem_read_value = abstract1_q;
                DBG_ABSTRACT_EBREAK[11:0]: dbgmem_read_value = INSN_EBREAK;
                DBG_PROGBUF0[11:0]: dbgmem_read_value = progbuf0_q;
                DBG_PROGBUF1[11:0]: dbgmem_read_value = progbuf1_q;
                DBG_PROGBUF_EBREAK[11:0]: dbgmem_read_value = INSN_EBREAK;
                DBG_DATA0[11:0]: dbgmem_read_value = data0_q;
                DBG_DATA1[11:0]: dbgmem_read_value = data1_q;
                DBG_FLAGS[11:0]: dbgmem_read_value = {30'b0, flags_resume_q, flags_go_q};
                12'h800: dbgmem_read_value = 32'h7b24_1073; // csrw dscratch0,s0
                12'h804: dbgmem_read_value = 32'h1080_2023; // sw s0,0x100(x0)
                12'h808: dbgmem_read_value = 32'h4000_2403; // lw s0,0x400(x0)
                12'h80c: dbgmem_read_value = 32'h0014_7413; // andi s0,s0,1
                12'h810: dbgmem_read_value = 32'h0004_1e63; // bnez s0,0x82c
                12'h814: dbgmem_read_value = 32'h4000_2403; // lw s0,0x400(x0)
                12'h818: dbgmem_read_value = 32'h0024_7413; // andi s0,s0,2
                12'h81c: dbgmem_read_value = 32'h0004_1e63; // bnez s0,0x838
                12'h820: dbgmem_read_value = 32'hfe9f_f06f; // jal x0,0x808
                12'h824: dbgmem_read_value = 32'h1080_2623; // sw s0,0x10c(x0)
                12'h828: dbgmem_read_value = 32'hfe1f_f06f; // jal x0,0x808
                12'h82c: dbgmem_read_value = 32'h1080_2223; // sw s0,0x104(x0)
                12'h830: dbgmem_read_value = 32'h3840_2403; // lw s0,0x384(x0)
                12'h834: dbgmem_read_value = 32'hacdf_f06f; // jal x0,0x300
                12'h838: dbgmem_read_value = 32'h1080_2423; // sw s0,0x108(x0)
                12'h83c: dbgmem_read_value = 32'h7b20_2473; // csrr s0,dscratch0
                12'h840: dbgmem_read_value = INSN_DRET;
                default: dbgmem_read_value = INSN_EBREAK;
            endcase
        end
    endfunction

    wire [31:0] unused_active_data1 = active_data1;
    wire unused_abstract_decode =
        abstract_command_is_access_reg ^ abstract_command_is_access_mem ^
        abstract_command_transfer ^ abstract_command_write_reg ^
        abstract_command_write_mem ^ abstract_command_postexec ^
        abstract_command_postincrement ^ abstract_command_aarsize_32 ^
        abstract_command_is_gpr ^ abstract_command_is_csr ^
        abstract_gpr[0] ^ abstract_csr[0] ^ unused_active_data1[0];
    wire unused_dbgmem_wdata = ^dbgmem_wdata;
    wire unused_dbgmem_wstrb = ^dbgmem_wstrb;
    wire unused_function_inputs = unused_abstract_decode ^ unused_dbgmem_wdata ^
                                  unused_dbgmem_wstrb;

    always @(posedge clk) begin
        if (!rst_n) begin
            dmcontrol_q <= 32'b0;
            data0_q <= 32'b0;
            data1_q <= 32'b0;
            dbg_data_write_pending_q <= 1'b0;
            dbg_data_write_sel_q <= 1'b0;
            dbg_data_write_value_q <= 32'b0;
            command_q <= 32'b0;
            abstractauto_q <= 32'b0;
            progbuf0_q <= INSN_EBREAK;
            progbuf1_q <= INSN_EBREAK;
            sbcs_q <= {12'b0, SBA_ACCESS_32, 17'b0};
            sbaddress0_q <= 32'b0;
            sbdata0_q <= 32'b0;
            sba_addr_q <= 32'b0;
            sba_access_q <= SBA_ACCESS_32;
            sba_state_q <= SBA_IDLE;
            sba_aw_done_q <= 1'b0;
            sba_w_done_q <= 1'b0;
            sba_error_q <= SBA_ERR_NONE;
            sba_busy_error_q <= 1'b0;
            abstract_cmderr_q <= 3'b000;
            abstract_busy_q <= 1'b0;
            halted_q <= 1'b0;
            resumeack_q <= 1'b0;
            havereset_q <= 1'b0;
            flags_go_q <= 1'b0;
            flags_resume_q <= 1'b0;
            whereto_q <= encode_jal(DBG_WHERETO, DBG_ABSTRACT0);
            abstract0_q <= INSN_NOP;
            abstract1_q <= INSN_NOP;
            cmd_state_q <= CMD_IDLE;
            command_postincrement_q <= 1'b0;
            command_saved_q <= 32'b0;
            dmi_resp_valid <= 1'b0;
            dmi_resp_rdata <= 32'b0;
            dmi_resp_op <= DMI_RESP_SUCCESS;
            dbgmem_resp_valid <= 1'b0;
            dbgmem_rdata <= 32'b0;
        end else begin
            if (dbg_data_write_pending_q) begin
                if (dbg_data_write_sel_q) begin
                    data1_q <= dbg_data_write_value_q;
                end else begin
                    data0_q <= dbg_data_write_value_q;
                end
                dbg_data_write_pending_q <= 1'b0;
            end
            if (dmi_resp_valid && dmi_resp_ready) begin
                dmi_resp_valid <= 1'b0;
            end

            dbgmem_resp_valid <= dbgmem_fire;
            dbgmem_rdata <= dbgmem_read_value(dbgmem_addr[11:0]);

            if (dbgmem_write) begin
                case (dbgmem_addr[11:0])
                    DBG_DATA0[11:0]: begin
                        dbg_data_write_pending_q <= 1'b1;
                        dbg_data_write_sel_q <= 1'b0;
                        dbg_data_write_value_q <= dbgmem_wdata;
                    end
                    DBG_DATA1[11:0]: begin
                        dbg_data_write_pending_q <= 1'b1;
                        dbg_data_write_sel_q <= 1'b1;
                        dbg_data_write_value_q <= dbgmem_wdata;
                    end
                    default: begin end
                endcase
            end

            if (hart_wrote_halted) begin
                halted_q <= 1'b1;
                if (cmd_state_q == CMD_WAIT_HALTED) begin
                    abstract_busy_q <= 1'b0;
                    cmd_state_q <= CMD_IDLE;
                    if (command_postincrement_q) begin
                        if (command_saved_q[31:24] == 8'h02) begin
                            data1_q <= data1_q + sba_increment(command_saved_q[22:20]);
                        end else begin
                            command_q <= abstract_command_incremented(command_saved_q);
                        end
                    end
                end
            end
            if (hart_wrote_going) begin
                flags_go_q <= 1'b0;
                cmd_state_q <= CMD_WAIT_HALTED;
            end
            if (hart_wrote_resuming) begin
                flags_resume_q <= 1'b0;
                halted_q <= 1'b0;
                resumeack_q <= 1'b1;
            end
            if (hart_wrote_exception) begin
                flags_go_q <= 1'b0;
                abstract_busy_q <= 1'b0;
                abstract_cmderr_q <= 3'd3;
                cmd_state_q <= CMD_IDLE;
            end

            if ((sba_state_q == SBA_WRITE) && m_axi_awvalid && m_axi_awready) begin
                sba_aw_done_q <= 1'b1;
            end
            if ((sba_state_q == SBA_WRITE) && m_axi_wvalid && m_axi_wready) begin
                sba_w_done_q <= 1'b1;
            end
            if (axi_write_done) begin
                sba_state_q <= SBA_IDLE;
                sba_error_q <= (m_axi_bresp == AXI_RESP_OKAY) ? SBA_ERR_NONE : SBA_ERR_BADADDR;
                if ((m_axi_bresp == AXI_RESP_OKAY) && sbcs_q[16]) begin
                    sbaddress0_q <= sba_addr_q + sba_increment(sba_access_q);
                end
            end
            if (axi_read_done) begin
                sba_state_q <= SBA_IDLE;
                sbdata0_q <= sba_read_data(m_axi_rdata, sba_addr_q[1:0], sba_access_q);
                sba_error_q <= (m_axi_rresp == AXI_RESP_OKAY) ? SBA_ERR_NONE : SBA_ERR_BADADDR;
                if ((m_axi_rresp == AXI_RESP_OKAY) && sbcs_q[16]) begin
                    sbaddress0_q <= sba_addr_q + sba_increment(sba_access_q);
                end
            end

            if (dmi_fire) begin
                dmi_resp_valid <= 1'b1;
                dmi_resp_rdata <= dmi_read ? read_dmi_reg(dmi_req_addr) : 32'b0;
                dmi_resp_op <= (!dmi_op_supported || dmi_busy_conflict) ?
                               DMI_RESP_FAILED : DMI_RESP_SUCCESS;

                if (sba_busy && dmi_sba_transaction_access) begin
                    sba_busy_error_q <= 1'b1;
                end
                if (dmi_abstract_busy_register_access) begin
                    abstract_cmderr_q <= 3'd1;
                end

                if (!dmi_busy_conflict && dmi_write) begin
                    case (dmi_req_addr)
                        DMI_DATA0: data0_q <= dmi_req_wdata;
                        DMI_DATA1: data1_q <= dmi_req_wdata;
                        DMI_ABSTRACTAUTO: abstractauto_q <= {
                            14'b0, dmi_req_wdata[17:16], 14'b0, dmi_req_wdata[1:0]
                        };
                        DMI_PROGBUF0: progbuf0_q <= dmi_req_wdata;
                        DMI_PROGBUF1: progbuf1_q <= dmi_req_wdata;
                        DMI_DMCONTROL: begin
                            if (!dmi_req_wdata[0]) begin
                                dmcontrol_q <= 32'b0;
                                data0_q <= 32'b0;
                                data1_q <= 32'b0;
                                command_q <= 32'b0;
                                abstractauto_q <= 32'b0;
                                progbuf0_q <= INSN_EBREAK;
                                progbuf1_q <= INSN_EBREAK;
                                abstract_cmderr_q <= 3'b000;
                                abstract_busy_q <= 1'b0;
                                sbcs_q <= {12'b0, SBA_ACCESS_32, 17'b0};
                                sbaddress0_q <= 32'b0;
                                sbdata0_q <= 32'b0;
                                sba_state_q <= SBA_IDLE;
                                sba_aw_done_q <= 1'b0;
                                sba_w_done_q <= 1'b0;
                                sba_error_q <= SBA_ERR_NONE;
                                sba_busy_error_q <= 1'b0;
                                halted_q <= 1'b0;
                                resumeack_q <= 1'b0;
                                havereset_q <= 1'b0;
                                flags_go_q <= 1'b0;
                                flags_resume_q <= 1'b0;
                                cmd_state_q <= CMD_IDLE;
                            end else begin
                                dmcontrol_q <= dmcontrol_write_value(dmi_req_wdata);
                                if (dmi_req_wdata[1]) begin
                                    havereset_q <= 1'b1;
                                    resumeack_q <= 1'b0;
                                end
                                if (dmi_req_wdata[28]) begin
                                    havereset_q <= 1'b0;
                                end
                                if (dmi_req_wdata[31]) begin
                                    resumeack_q <= 1'b0;
                                end
                                if (dmi_req_wdata[30] && halted_q) begin
                                    flags_resume_q <= 1'b1;
                                    resumeack_q <= 1'b0;
                                end
                            end
                        end
                        DMI_ABSTRACTCS: begin
                            if (dmi_req_wdata[10:8] != 3'b000) begin
                                abstract_cmderr_q <= 3'b000;
                            end
                        end
                        DMI_COMMAND: command_q <= dmi_req_wdata;
                        DMI_SBCS: begin
                            sbcs_q[20] <= dmi_req_wdata[20];
                            sbcs_q[19:17] <= dmi_req_wdata[19:17];
                            sbcs_q[16] <= dmi_req_wdata[16];
                            sbcs_q[15] <= dmi_req_wdata[15];
                            if (dmi_req_wdata[22]) begin
                                sba_busy_error_q <= 1'b0;
                            end
                            if (dmi_req_wdata[14:12] != 3'b000) begin
                                sba_error_q <= SBA_ERR_NONE;
                            end
                        end
                        DMI_SBADDRESS0: sbaddress0_q <= dmi_req_wdata;
                        DMI_SBDATA0: sbdata0_q <= dmi_req_wdata;
                        default: begin end
                    endcase
                end

                if (sba_start_invalid) begin
                    sba_error_q <= SBA_ERR_BADACCESS;
                end
                if (start_sba_write) begin
                    sba_state_q <= SBA_WRITE;
                    sba_aw_done_q <= 1'b0;
                    sba_w_done_q <= 1'b0;
                    sba_addr_q <= sbaddress0_q;
                    sba_access_q <= sba_access;
                end
                if (start_sba_read) begin
                    sba_state_q <= SBA_READ;
                    sba_addr_q <= sba_start_addr;
                    sba_access_q <= sba_access;
                end

                if (abstract_command_start) begin
                    if (abstract_command_supported(active_abstract_command, active_data1)) begin
                        if (abstract_command_postexec && !abstract_command_transfer) begin
                            whereto_q <= encode_jal(DBG_WHERETO, DBG_PROGBUF0);
                            abstract0_q <= INSN_NOP;
                            abstract1_q <= INSN_NOP;
                        end else begin
                            whereto_q <= encode_jal(DBG_WHERETO, DBG_ABSTRACT0);
                            abstract0_q <= abstract0_instr(active_abstract_command);
                            abstract1_q <= abstract1_instr(active_abstract_command);
                        end
                        abstract_busy_q <= 1'b1;
                        flags_go_q <= 1'b1;
                        halted_q <= 1'b0;
                        cmd_state_q <= CMD_WAIT_GOING;
                        command_postincrement_q <= active_abstract_command[19];
                        command_saved_q <= active_abstract_command;
                    end else begin
                        abstract_cmderr_q <= halted_q ? 3'd2 : 3'd4;
                    end
                end
            end

            if (unused_function_inputs) begin
            end
        end
    end
endmodule

`default_nettype wire
