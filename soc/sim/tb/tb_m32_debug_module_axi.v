`default_nettype none

module tb_m32_debug_module_axi;
    localparam [6:0] DMI_DATA0 = 7'h04;
    localparam [6:0] DMI_DATA1 = 7'h05;
    localparam [6:0] DMI_DMCONTROL = 7'h10;
    localparam [6:0] DMI_DMSTATUS = 7'h11;
    localparam [6:0] DMI_ABSTRACTCS = 7'h16;
    localparam [6:0] DMI_COMMAND = 7'h17;
    localparam [6:0] DMI_PROGBUF0 = 7'h20;
    localparam [6:0] DMI_SBCS = 7'h38;
    localparam [6:0] DMI_SBADDRESS0 = 7'h39;
    localparam [6:0] DMI_SBDATA0 = 7'h3c;
    localparam [1:0] DMI_OP_READ = 2'b01;
    localparam [1:0] DMI_OP_WRITE = 2'b10;

    localparam [31:0] DBG_HALTED = 32'h0000_0100;
    localparam [31:0] DBG_GOING = 32'h0000_0104;
    localparam [31:0] DBG_RESUMING = 32'h0000_0108;
    localparam [31:0] DBG_WHERETO = 32'h0000_0300;
    localparam [31:0] DBG_ABSTRACT0 = 32'h0000_0340;
    localparam [31:0] DBG_ABSTRACT1 = 32'h0000_0344;
    localparam [31:0] DBG_PROGBUF0 = 32'h0000_0360;
    localparam [31:0] DBG_DATA0 = 32'h0000_0380;
    localparam [31:0] DBG_DATA1 = 32'h0000_0384;
    localparam [31:0] DBG_FLAGS = 32'h0000_0400;
    localparam [31:0] INSN_EBREAK = 32'h0010_0073;
    localparam [31:0] INSN_NOP = 32'h0000_0013;

    reg clk;
    reg rst_n;
    reg dmi_req_valid;
    wire dmi_req_ready;
    reg [6:0] dmi_req_addr;
    reg [31:0] dmi_req_wdata;
    reg [1:0] dmi_req_op;
    wire dmi_resp_valid;
    reg dmi_resp_ready;
    wire [31:0] dmi_resp_rdata;
    wire [1:0] dmi_resp_op;
    wire debug_req;
    wire ndmreset_req;

    reg dbgmem_req_valid;
    reg dbgmem_we;
    reg [31:0] dbgmem_addr;
    reg [31:0] dbgmem_wdata;
    reg [3:0] dbgmem_wstrb;
    wire dbgmem_req_ready;
    wire dbgmem_resp_valid;
    wire [31:0] dbgmem_rdata;

    wire [31:0] m_axi_awaddr;
    wire m_axi_awvalid;
    wire m_axi_awready;
    wire [31:0] m_axi_wdata;
    wire [3:0] m_axi_wstrb;
    wire m_axi_wvalid;
    wire m_axi_wready;
    reg [1:0] m_axi_bresp;
    reg m_axi_bvalid;
    wire m_axi_bready;
    wire [31:0] m_axi_araddr;
    wire m_axi_arvalid;
    wire m_axi_arready;
    reg [31:0] m_axi_rdata;
    reg [1:0] m_axi_rresp;
    reg m_axi_rvalid;
    wire m_axi_rready;

    reg aw_seen;
    reg w_seen;
    reg [31:0] aw_addr_q;
    reg [31:0] w_data_q;
    reg [3:0] w_strb_q;
    reg [31:0] readback;
    reg [31:0] gpr [0:31];
    reg [31:0] hart_mem [0:255];
    reg hart_halted;
    reg hart_running;
    reg [31:0] flags_value;
    reg [31:0] instr0;
    reg [31:0] instr1;
    reg [31:0] whereto_value;
    reg [31:0] data1_value;
    reg [31:0] sba_mem [0:255];
    integer i;

    assign m_axi_awready = 1'b1;
    assign m_axi_wready = 1'b1;
    assign m_axi_arready = !m_axi_rvalid;

    m32_debug_module_axi dut (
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
        .debug_req(debug_req),
        .ndmreset_req(ndmreset_req),
        .dbgmem_req_valid(dbgmem_req_valid),
        .dbgmem_we(dbgmem_we),
        .dbgmem_addr(dbgmem_addr),
        .dbgmem_wdata(dbgmem_wdata),
        .dbgmem_wstrb(dbgmem_wstrb),
        .dbgmem_req_ready(dbgmem_req_ready),
        .dbgmem_resp_valid(dbgmem_resp_valid),
        .dbgmem_rdata(dbgmem_rdata),
        .m_axi_awaddr(m_axi_awaddr),
        .m_axi_awvalid(m_axi_awvalid),
        .m_axi_awready(m_axi_awready),
        .m_axi_wdata(m_axi_wdata),
        .m_axi_wstrb(m_axi_wstrb),
        .m_axi_wvalid(m_axi_wvalid),
        .m_axi_wready(m_axi_wready),
        .m_axi_bresp(m_axi_bresp),
        .m_axi_bvalid(m_axi_bvalid),
        .m_axi_bready(m_axi_bready),
        .m_axi_araddr(m_axi_araddr),
        .m_axi_arvalid(m_axi_arvalid),
        .m_axi_arready(m_axi_arready),
        .m_axi_rdata(m_axi_rdata),
        .m_axi_rresp(m_axi_rresp),
        .m_axi_rvalid(m_axi_rvalid),
        .m_axi_rready(m_axi_rready)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    function [31:0] access_reg_command;
        input write;
        input transfer;
        input postexec;
        input [15:0] regno;
        begin
            access_reg_command = {8'h00, 1'b0, 3'd2, 1'b0, postexec, transfer,
                                  write, regno};
        end
    endfunction

    function [31:0] access_mem_command;
        input write;
        input postincrement;
        input [2:0] size;
        begin
            access_mem_command = {8'h02, 1'b0, size, postincrement, 2'b00, write, 16'b0};
        end
    endfunction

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

    function [31:0] encode_jal;
        input [31:0] pc;
        input [31:0] target;
        reg signed [31:0] off;
        begin
            off = $signed(target) - $signed(pc);
            encode_jal = {off[20], off[10:1], off[11], off[19:12], 5'd0, 7'b1101111};
        end
    endfunction

    task fail;
        input [1023:0] msg;
        begin
            $display("FAIL: %0s", msg);
            $fatal;
        end
    endtask

    task dmi_write;
        input [6:0] addr;
        input [31:0] data;
        begin
            @(posedge clk);
            while (!dmi_req_ready) @(posedge clk);
            dmi_req_addr = addr;
            dmi_req_wdata = data;
            dmi_req_op = DMI_OP_WRITE;
            dmi_req_valid = 1'b1;
            @(posedge clk);
            dmi_req_valid = 1'b0;
            dmi_req_op = 2'b00;
            while (!dmi_resp_valid) @(posedge clk);
            if (dmi_resp_op != 2'b00) fail("DMI write returned failure");
            @(posedge clk);
        end
    endtask

    task dmi_read;
        input [6:0] addr;
        output [31:0] data;
        begin
            @(posedge clk);
            while (!dmi_req_ready) @(posedge clk);
            dmi_req_addr = addr;
            dmi_req_wdata = 32'b0;
            dmi_req_op = DMI_OP_READ;
            dmi_req_valid = 1'b1;
            @(posedge clk);
            dmi_req_valid = 1'b0;
            dmi_req_op = 2'b00;
            while (!dmi_resp_valid) @(posedge clk);
            if (dmi_resp_op != 2'b00) fail("DMI read returned failure");
            data = dmi_resp_rdata;
            @(posedge clk);
        end
    endtask

    task dbg_write;
        input [31:0] addr;
        input [31:0] data;
        begin
            @(posedge clk);
            dbgmem_addr = addr;
            dbgmem_wdata = data;
            dbgmem_wstrb = 4'hf;
            dbgmem_we = 1'b1;
            dbgmem_req_valid = 1'b1;
            @(posedge clk);
            dbgmem_req_valid = 1'b0;
            dbgmem_we = 1'b0;
            dbgmem_wstrb = 4'h0;
        end
    endtask

    task dbg_read;
        input [31:0] addr;
        output [31:0] data;
        begin
            @(posedge clk);
            dbgmem_addr = addr;
            dbgmem_wdata = 32'b0;
            dbgmem_wstrb = 4'h0;
            dbgmem_we = 1'b0;
            dbgmem_req_valid = 1'b1;
            @(posedge clk);
            dbgmem_req_valid = 1'b0;
            @(posedge clk);
            data = dbgmem_rdata;
        end
    endtask

    task execute_instr;
        input [31:0] instr;
        reg [4:0] rd;
        reg [4:0] rs1;
        reg [4:0] rs2;
        reg [11:0] imm_i;
        reg [11:0] imm_s;
        reg [31:0] value;
        reg [31:0] mem_addr;
        begin
            rd = instr[11:7];
            rs1 = instr[19:15];
            rs2 = instr[24:20];
            imm_i = instr[31:20];
            imm_s = {instr[31:25], instr[11:7]};
            if ((instr == INSN_NOP) || (instr == INSN_EBREAK)) begin
            end else if (instr[6:0] == 7'b0000011) begin
                if ((rs1 == 5'd0) && (imm_i == DBG_DATA0[11:0])) begin
                    dbg_read(DBG_DATA0, value);
                    gpr[rd] = value;
                end else if ((rs1 == 5'd0) && (imm_i == DBG_DATA1[11:0])) begin
                    dbg_read(DBG_DATA1, value);
                    gpr[rd] = value;
                end else if (rs1 == 5'd8) begin
                    mem_addr = gpr[8] + {{20{imm_i[11]}}, imm_i};
                    value = hart_mem[mem_addr[9:2]];
                    if (instr[14:12] == 3'b100) begin
                        gpr[rd] = {24'b0, value[7:0]};
                    end else if (instr[14:12] == 3'b101) begin
                        gpr[rd] = {16'b0, value[15:0]};
                    end else begin
                        gpr[rd] = value;
                    end
                end
            end else if (instr[6:0] == 7'b0100011) begin
                if ((rs1 == 5'd0) && (imm_s == DBG_DATA0[11:0])) begin
                    dbg_write(DBG_DATA0, gpr[rs2]);
                end else if ((rs1 == 5'd0) && (imm_s == DBG_DATA1[11:0])) begin
                    dbg_write(DBG_DATA1, gpr[rs2]);
                end else if (rs1 == 5'd8) begin
                    mem_addr = gpr[8] + {{20{imm_s[11]}}, imm_s};
                    hart_mem[mem_addr[9:2]] = gpr[rs2];
                end
            end else if (instr[6:0] == 7'b0010011) begin
                if (instr[14:12] == 3'b000) begin
                    gpr[rd] = gpr[rs1] + {{20{imm_i[11]}}, imm_i};
                end
            end else if (instr == encode_jal(DBG_ABSTRACT1, DBG_PROGBUF0)) begin
                dbg_read(DBG_PROGBUF0, value);
                execute_instr(value);
            end else begin
                $display("unsupported instr=%08x", instr);
                fail("behavioral hart saw unsupported synthesized instruction");
            end
            gpr[0] = 32'b0;
        end
    endtask

    task execute_debug_command;
        begin
            dbg_read(DBG_DATA1, data1_value);
            gpr[8] = data1_value;
            dbg_read(DBG_WHERETO, whereto_value);
            if (whereto_value == encode_jal(DBG_WHERETO, DBG_PROGBUF0)) begin
                dbg_read(DBG_PROGBUF0, instr0);
                execute_instr(instr0);
            end else begin
                dbg_read(DBG_ABSTRACT0, instr0);
                dbg_read(DBG_ABSTRACT1, instr1);
                execute_instr(instr0);
                execute_instr(instr1);
            end
        end
    endtask

    initial begin : hart_model
        hart_halted = 1'b0;
        hart_running = 1'b1;
        wait (rst_n);
        forever begin
            @(posedge clk);
            if (debug_req && !hart_halted) begin
                hart_running = 1'b0;
                dbg_write(DBG_HALTED, 32'd0);
                hart_halted = 1'b1;
            end
            if (hart_halted) begin
                dbg_read(DBG_FLAGS, flags_value);
                if (flags_value[0]) begin
                    dbg_write(DBG_GOING, 32'd0);
                    execute_debug_command();
                    dbg_write(DBG_HALTED, 32'd0);
                end else if (flags_value[1]) begin
                    dbg_write(DBG_RESUMING, 32'd0);
                    hart_halted = 1'b0;
                    hart_running = 1'b1;
                end
            end
        end
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            aw_seen <= 1'b0;
            w_seen <= 1'b0;
            aw_addr_q <= 32'b0;
            w_data_q <= 32'b0;
            w_strb_q <= 4'b0;
            m_axi_bresp <= 2'b00;
            m_axi_bvalid <= 1'b0;
            m_axi_rdata <= 32'b0;
            m_axi_rresp <= 2'b00;
            m_axi_rvalid <= 1'b0;
        end else begin
            if (m_axi_awvalid && m_axi_awready) begin
                aw_seen <= 1'b1;
                aw_addr_q <= m_axi_awaddr;
            end
            if (m_axi_wvalid && m_axi_wready) begin
                w_seen <= 1'b1;
                w_data_q <= m_axi_wdata;
                w_strb_q <= m_axi_wstrb;
            end
            if (aw_seen && w_seen && !m_axi_bvalid) begin
                if (w_strb_q == 4'hf) begin
                    sba_mem[aw_addr_q[9:2]] <= w_data_q;
                end
                m_axi_bresp <= 2'b00;
                m_axi_bvalid <= 1'b1;
                aw_seen <= 1'b0;
                w_seen <= 1'b0;
            end
            if (m_axi_bvalid && m_axi_bready) begin
                m_axi_bvalid <= 1'b0;
            end
            if (m_axi_arvalid && m_axi_arready) begin
                m_axi_rdata <= sba_mem[m_axi_araddr[9:2]];
                m_axi_rresp <= 2'b00;
                m_axi_rvalid <= 1'b1;
            end
            if (m_axi_rvalid && m_axi_rready) begin
                m_axi_rvalid <= 1'b0;
            end
        end
    end

    initial begin
        rst_n = 1'b0;
        dmi_req_valid = 1'b0;
        dmi_req_addr = 7'b0;
        dmi_req_wdata = 32'b0;
        dmi_req_op = 2'b00;
        dmi_resp_ready = 1'b1;
        dbgmem_req_valid = 1'b0;
        dbgmem_we = 1'b0;
        dbgmem_addr = 32'b0;
        dbgmem_wdata = 32'b0;
        dbgmem_wstrb = 4'b0;
        for (i = 0; i < 32; i = i + 1) begin
            gpr[i] = 32'b0;
        end
        for (i = 0; i < 256; i = i + 1) begin
            hart_mem[i] = 32'h1000_0000 + i;
            sba_mem[i] = 32'h2000_0000 + i;
        end
        repeat (5) @(posedge clk);
        rst_n = 1'b1;
        repeat (5) @(posedge clk);

        dmi_write(DMI_DMCONTROL, 32'h8000_0001);
        repeat (20) begin
            dmi_read(DMI_DMSTATUS, readback);
            if (readback[9]) begin
                repeat (2) @(posedge clk);
            end
        end
        dmi_read(DMI_DMSTATUS, readback);
        if (!readback[9] || !readback[8] || readback[11]) fail("haltreq did not report halted");

        dmi_write(DMI_DATA0, 32'hdead_beef);
        dmi_write(DMI_COMMAND, access_reg_command(1'b1, 1'b1, 1'b0, 16'h1001));
        dmi_read(DMI_ABSTRACTCS, readback);
        if (!readback[12]) fail("abstractcs.busy did not set for GPR write");
        repeat (30) @(posedge clk);
        dmi_read(DMI_ABSTRACTCS, readback);
        if (readback[12] || (readback[10:8] != 3'b000)) fail("GPR write did not complete cleanly");
        if (gpr[1] != 32'hdead_beef) fail("GPR write x1 mismatch");

        dmi_write(DMI_DATA0, 32'h0);
        dmi_write(DMI_COMMAND, access_reg_command(1'b0, 1'b1, 1'b0, 16'h1001));
        repeat (30) @(posedge clk);
        dmi_read(DMI_DATA0, readback);
        if (readback != 32'hdead_beef) fail("GPR read x1 did not round-trip DATA0");

        dmi_write(DMI_PROGBUF0, encode_i(12'd1, 5'd1, 3'b000, 5'd1, 7'b0010011));
        dmi_write(DMI_COMMAND, access_reg_command(1'b0, 1'b0, 1'b1, 16'h1001));
        repeat (30) @(posedge clk);
        if (gpr[1] != 32'hdead_bef0) fail("pure program buffer postexec did not execute");

        hart_mem[32'h40] = 32'hcafe_f00d;
        dmi_write(DMI_DATA1, 32'h0000_0100);
        dmi_write(DMI_COMMAND, access_mem_command(1'b0, 1'b0, 3'd2));
        repeat (30) @(posedge clk);
        dmi_read(DMI_DATA0, readback);
        if (readback != 32'hcafe_f00d) fail("Access Memory read mismatch");

        dmi_write(DMI_DATA0, 32'h1234_5678);
        dmi_write(DMI_DATA1, 32'h0000_0104);
        dmi_write(DMI_COMMAND, access_mem_command(1'b1, 1'b1, 3'd2));
        repeat (30) @(posedge clk);
        if (hart_mem[32'h41] != 32'h1234_5678) fail("Access Memory write mismatch");
        dmi_read(DMI_DATA1, readback);
        if (readback != 32'h0000_0108) fail("Access Memory postincrement mismatch");

        dmi_write(DMI_SBCS, {12'b0, 3'd2, 17'b0});
        dmi_write(DMI_SBADDRESS0, 32'h0000_0020);
        dmi_write(DMI_SBDATA0, 32'ha5a5_5a5a);
        repeat (10) @(posedge clk);
        if (sba_mem[8] != 32'ha5a5_5a5a) fail("SBA write mismatch");
        sba_mem[9] = 32'h55aa_aa55;
        dmi_write(DMI_SBADDRESS0, 32'h0000_0024);
        dmi_read(DMI_SBDATA0, readback);
        repeat (10) @(posedge clk);
        dmi_read(DMI_SBDATA0, readback);
        if (readback != 32'h55aa_aa55) fail("SBA read mismatch");

        dmi_write(DMI_DMCONTROL, 32'h4000_0001);
        repeat (20) @(posedge clk);
        dmi_read(DMI_DMSTATUS, readback);
        if (!readback[17] || !readback[11] || readback[9]) fail("resume did not ack/run");
        if (!hart_running) fail("hart model did not resume");
        if (ndmreset_req) fail("unexpected ndmreset");

        $display("PASS: debug module execution-based DMI, abstract, progbuf, Access Memory, resume, and SBA");
        $finish;
    end
endmodule

`default_nettype wire
