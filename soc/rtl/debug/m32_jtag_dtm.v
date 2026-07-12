`default_nettype none

module m32_jtag_dtm #(
    parameter [31:0] IDCODE = 32'h04d3_2db3
) (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        jtag_tck,
    input  wire        jtag_tms,
    input  wire        jtag_tdi,
    output wire        jtag_tdo,

    output reg         dmi_req_valid,
    input  wire        dmi_req_ready,
    output reg  [6:0]  dmi_req_addr,
    output reg  [31:0] dmi_req_wdata,
    output reg  [1:0]  dmi_req_op,
    input  wire        dmi_resp_valid,
    output wire        dmi_resp_ready,
    input  wire [31:0] dmi_resp_rdata,
    input  wire [1:0]  dmi_resp_op
);
    localparam [3:0] TEST_LOGIC_RESET = 4'd0;
    localparam [3:0] RUN_TEST_IDLE = 4'd1;
    localparam [3:0] SELECT_DR_SCAN = 4'd2;
    localparam [3:0] CAPTURE_DR = 4'd3;
    localparam [3:0] SHIFT_DR = 4'd4;
    localparam [3:0] EXIT1_DR = 4'd5;
    localparam [3:0] PAUSE_DR = 4'd6;
    localparam [3:0] EXIT2_DR = 4'd7;
    localparam [3:0] UPDATE_DR = 4'd8;
    localparam [3:0] SELECT_IR_SCAN = 4'd9;
    localparam [3:0] CAPTURE_IR = 4'd10;
    localparam [3:0] SHIFT_IR = 4'd11;
    localparam [3:0] EXIT1_IR = 4'd12;
    localparam [3:0] PAUSE_IR = 4'd13;
    localparam [3:0] EXIT2_IR = 4'd14;
    localparam [3:0] UPDATE_IR = 4'd15;

    localparam [4:0] IR_IDCODE = 5'h01;
    localparam [4:0] IR_DTMCS = 5'h10;
    localparam [4:0] IR_DMI = 5'h11;
    localparam [1:0] DMI_OP_NOP = 2'b00;
    localparam [1:0] DMI_RESP_BUSY = 2'b11;

    reg [3:0] tap_state_q;
    reg [4:0] ir_q;
    reg [4:0] ir_shift_q;
    reg [40:0] dr_shift_q;
    reg tdo_q;

    reg        tck_req_toggle_q;
    reg [6:0]  tck_req_addr_q;
    reg [31:0] tck_req_wdata_q;
    reg [1:0]  tck_req_op_q;
    reg        tck_req_pending_q;
    reg [6:0]  tck_resp_addr_q;
    reg [31:0] tck_resp_data_q;
    reg [1:0]  tck_resp_op_q;
    reg [2:0]  tck_resp_toggle_sync_q;

    reg [2:0]  clk_req_toggle_sync_q;
    reg        clk_req_seen_q;
    reg        clk_resp_toggle_q;
    reg [31:0] clk_resp_data_q;
    reg [1:0]  clk_resp_op_q;

    wire req_toggle_seen = clk_req_toggle_sync_q[2] ^ clk_req_seen_q;
    wire tck_resp_seen = tck_resp_toggle_sync_q[2] ^ tck_resp_toggle_sync_q[1];

    assign jtag_tdo = tdo_q;
    assign dmi_resp_ready = 1'b1;

    function [3:0] next_tap_state;
        input [3:0] state;
        input tms;
        begin
            case (state)
                TEST_LOGIC_RESET: next_tap_state = tms ? TEST_LOGIC_RESET : RUN_TEST_IDLE;
                RUN_TEST_IDLE: next_tap_state = tms ? SELECT_DR_SCAN : RUN_TEST_IDLE;
                SELECT_DR_SCAN: next_tap_state = tms ? SELECT_IR_SCAN : CAPTURE_DR;
                CAPTURE_DR: next_tap_state = tms ? EXIT1_DR : SHIFT_DR;
                SHIFT_DR: next_tap_state = tms ? EXIT1_DR : SHIFT_DR;
                EXIT1_DR: next_tap_state = tms ? UPDATE_DR : PAUSE_DR;
                PAUSE_DR: next_tap_state = tms ? EXIT2_DR : PAUSE_DR;
                EXIT2_DR: next_tap_state = tms ? UPDATE_DR : SHIFT_DR;
                UPDATE_DR: next_tap_state = tms ? SELECT_DR_SCAN : RUN_TEST_IDLE;
                SELECT_IR_SCAN: next_tap_state = tms ? TEST_LOGIC_RESET : CAPTURE_IR;
                CAPTURE_IR: next_tap_state = tms ? EXIT1_IR : SHIFT_IR;
                SHIFT_IR: next_tap_state = tms ? EXIT1_IR : SHIFT_IR;
                EXIT1_IR: next_tap_state = tms ? UPDATE_IR : PAUSE_IR;
                PAUSE_IR: next_tap_state = tms ? EXIT2_IR : PAUSE_IR;
                EXIT2_IR: next_tap_state = tms ? UPDATE_IR : SHIFT_IR;
                UPDATE_IR: next_tap_state = tms ? SELECT_DR_SCAN : RUN_TEST_IDLE;
                default: next_tap_state = TEST_LOGIC_RESET;
            endcase
        end
    endfunction

    function [31:0] dtmcs_value;
        input unused;
        begin
            dtmcs_value = 32'b0;
            dtmcs_value[14:12] = 3'b000; // idle cycles
            dtmcs_value[11:10] = 2'b00;  // dmistat
            dtmcs_value[9:4] = 6'd7;     // abits
            dtmcs_value[3:0] = 4'd1;    // debug transport version
        end
    endfunction

    always @(posedge jtag_tck) begin
        if (!rst_n) begin
            tap_state_q <= TEST_LOGIC_RESET;
            ir_q <= IR_IDCODE;
            ir_shift_q <= 5'b00001;
            dr_shift_q <= {9'h1ff, IDCODE};
            tck_req_toggle_q <= 1'b0;
            tck_req_addr_q <= 7'b0;
            tck_req_wdata_q <= 32'b0;
            tck_req_op_q <= DMI_OP_NOP;
            tck_req_pending_q <= 1'b0;
            tck_resp_addr_q <= 7'b0;
            tck_resp_data_q <= 32'b0;
            tck_resp_op_q <= DMI_OP_NOP;
            tck_resp_toggle_sync_q <= 3'b000;
        end else begin
            tap_state_q <= next_tap_state(tap_state_q, jtag_tms);
            tck_resp_toggle_sync_q <= {tck_resp_toggle_sync_q[1:0], clk_resp_toggle_q};

            if (tck_resp_seen) begin
                tck_resp_data_q <= clk_resp_data_q;
                tck_resp_op_q <= clk_resp_op_q;
                tck_req_pending_q <= 1'b0;
            end

            case (tap_state_q)
                TEST_LOGIC_RESET: begin
                    ir_q <= IR_IDCODE;
                    tck_req_pending_q <= 1'b0;
                end

                CAPTURE_IR: begin
                    ir_shift_q <= {3'b001, 2'b01};
                end

                SHIFT_IR: begin
                    ir_shift_q <= {jtag_tdi, ir_shift_q[4:1]};
                end

                UPDATE_IR: begin
                    ir_q <= ir_shift_q;
                end

                CAPTURE_DR: begin
                    case (ir_q)
                        IR_IDCODE: dr_shift_q <= {9'h1ff, IDCODE};
                        IR_DTMCS: dr_shift_q <= {9'h1ff, dtmcs_value(1'b0)};
                        IR_DMI: begin
                            if (tck_req_pending_q) begin
                                dr_shift_q <= {tck_req_addr_q, 32'b0, DMI_RESP_BUSY};
                            end else begin
                                dr_shift_q <= {tck_resp_addr_q, tck_resp_data_q, tck_resp_op_q};
                            end
                        end
                        default: dr_shift_q <= 41'd1;
                    endcase
                end

                SHIFT_DR: begin
                    dr_shift_q <= {jtag_tdi, dr_shift_q[40:1]};
                end

                UPDATE_DR: begin
                    if ((ir_q == IR_DMI) && (dr_shift_q[1:0] != DMI_OP_NOP) && !tck_req_pending_q) begin
                        tck_req_op_q <= dr_shift_q[1:0];
                        tck_req_wdata_q <= dr_shift_q[33:2];
                        tck_req_addr_q <= dr_shift_q[40:34];
                        tck_resp_addr_q <= dr_shift_q[40:34];
                        tck_req_toggle_q <= !tck_req_toggle_q;
                        tck_req_pending_q <= 1'b1;
                    end
                end

                default: begin end
            endcase
        end
    end

    always @(negedge jtag_tck) begin
        if (!rst_n) begin
            tdo_q <= 1'b1;
        end else if (tap_state_q == SHIFT_IR) begin
            tdo_q <= ir_shift_q[0];
        end else if (tap_state_q == SHIFT_DR) begin
            tdo_q <= dr_shift_q[0];
        end else begin
            tdo_q <= 1'b1;
        end
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            clk_req_toggle_sync_q <= 3'b000;
            clk_req_seen_q <= 1'b0;
            clk_resp_toggle_q <= 1'b0;
            clk_resp_data_q <= 32'b0;
            clk_resp_op_q <= DMI_OP_NOP;
            dmi_req_valid <= 1'b0;
            dmi_req_addr <= 7'b0;
            dmi_req_wdata <= 32'b0;
            dmi_req_op <= DMI_OP_NOP;
        end else begin
            clk_req_toggle_sync_q <= {clk_req_toggle_sync_q[1:0], tck_req_toggle_q};

            if (!dmi_req_valid && req_toggle_seen) begin
                clk_req_seen_q <= clk_req_toggle_sync_q[2];
                dmi_req_valid <= 1'b1;
                dmi_req_addr <= tck_req_addr_q;
                dmi_req_wdata <= tck_req_wdata_q;
                dmi_req_op <= tck_req_op_q;
            end else if (dmi_req_valid && dmi_req_ready) begin
                dmi_req_valid <= 1'b0;
            end

            if (dmi_resp_valid) begin
                clk_resp_data_q <= dmi_resp_rdata;
                clk_resp_op_q <= dmi_resp_op;
                clk_resp_toggle_q <= !clk_resp_toggle_q;
            end
        end
    end
endmodule

`default_nettype wire
