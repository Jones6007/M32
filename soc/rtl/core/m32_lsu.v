`default_nettype none

// ============================================================================
// m32_lsu — Load/Store datapath formatting (byte-lane steering + alignment)
// ----------------------------------------------------------------------------
// A purely combinational block that turns a memory access description into the
// byte-lane signals the data bus needs, and turns a response word back into a
// register value.  The effective address itself (base register + immediate) is
// computed by the decode logic; this unit handles everything that depends on
// the low address bits and the access size:
//
//   * load_data   — extract and sign/zero-extend the addressed sub-word from the
//                   response word, per the RV32 load funct3 encoding
//                   (000 LB, 001 LH, 010 LW, 100 LBU, 101 LHU).
//   * store_wdata — the source register replicated into the correct byte lanes.
//   * store_wstrb — the per-byte write strobe for the addressed sub-word.
//   * misaligned  — a half access to an odd address, or a word access not on a
//                   4-byte boundary (bytes are always aligned).
//
// The multi-cycle request/response handshake, stall, and access-fault handling
// live in the core pipeline; this unit is a pure function of its inputs and is
// instantiated both in EX (the live access) and in WB (the overlap-forwarded
// local-memory load).
// ============================================================================
module m32_lsu (
    input  wire [2:0]  funct3,      // RV32 load/store funct3 (size in [1:0])
    input  wire [31:0] addr,        // effective address (only [1:0] used here)
    input  wire [31:0] store_src,   // raw source register for stores
    input  wire [31:0] mem_rdata,   // response word for loads
    output reg  [31:0] load_data,
    output reg  [31:0] store_wdata,
    output reg  [3:0]  store_wstrb,
    output wire        misaligned
);
    wire [1:0] size = funct3[1:0];  // 00 byte, 01 half, 10 word
    wire [1:0] lane = addr[1:0];
    // Only the low address bits steer byte lanes / alignment.
    /* verilator lint_off UNUSEDSIGNAL */
    wire [29:0] unused_addr_hi = addr[31:2];
    /* verilator lint_on UNUSEDSIGNAL */

    assign misaligned = (size == 2'b01) ? addr[0] :
                        (size == 2'b10) ? (addr[1:0] != 2'b00) : 1'b0;

    // ---- Load extract / extend ----------------------------------------------
    // Under zero-latency test memories the core's request address feeds back as
    // combinational response data, so this pure function appears to sit in a
    // loop (mem_rdata -> load_data -> ... -> addr -> mem_rdata). It is not a real
    // synthesizable cycle; the core waives the same apparent loop on its side.
    /* verilator lint_off UNOPTFLAT */
    always @* begin
        case (funct3)
            3'b000: begin  // LB
                case (lane)
                    2'b00: load_data = {{24{mem_rdata[7]}},  mem_rdata[7:0]};
                    2'b01: load_data = {{24{mem_rdata[15]}}, mem_rdata[15:8]};
                    2'b10: load_data = {{24{mem_rdata[23]}}, mem_rdata[23:16]};
                    default: load_data = {{24{mem_rdata[31]}}, mem_rdata[31:24]};
                endcase
            end
            3'b001: load_data = lane[1] ? {{16{mem_rdata[31]}}, mem_rdata[31:16]} :
                                          {{16{mem_rdata[15]}}, mem_rdata[15:0]};  // LH
            3'b100: begin  // LBU
                case (lane)
                    2'b00: load_data = {24'b0, mem_rdata[7:0]};
                    2'b01: load_data = {24'b0, mem_rdata[15:8]};
                    2'b10: load_data = {24'b0, mem_rdata[23:16]};
                    default: load_data = {24'b0, mem_rdata[31:24]};
                endcase
            end
            3'b101: load_data = lane[1] ? {16'b0, mem_rdata[31:16]} : {16'b0, mem_rdata[15:0]};  // LHU
            default: load_data = mem_rdata;  // LW (010) and don't-cares
        endcase
    end
    /* verilator lint_on UNOPTFLAT */

    // ---- Store byte-lane steering -------------------------------------------
    always @* begin
        case (size)
            2'b00: begin  // SB
                store_wdata = {4{store_src[7:0]}};
                store_wstrb = 4'b0001 << lane;
            end
            2'b01: begin  // SH
                store_wdata = {2{store_src[15:0]}};
                store_wstrb = lane[1] ? 4'b1100 : 4'b0011;
            end
            2'b10: begin  // SW
                store_wdata = store_src;
                store_wstrb = 4'b1111;
            end
            default: begin
                store_wdata = store_src;
                store_wstrb = 4'b0000;
            end
        endcase
    end
endmodule

`default_nettype wire
