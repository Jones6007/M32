`default_nettype none

module m32_plic_axi (
    input  wire        clk,
    input  wire        rst_n,

    input  wire [31:0] s_axi_awaddr,
    input  wire        s_axi_awvalid,
    output wire        s_axi_awready,
    input  wire [31:0] s_axi_wdata,
    input  wire [3:0]  s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output wire        s_axi_wready,
    output wire [1:0]  s_axi_bresp,
    output reg         s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [31:0] s_axi_araddr,
    input  wire        s_axi_arvalid,
    output wire        s_axi_arready,
    output reg  [31:0] s_axi_rdata,
    output wire [1:0]  s_axi_rresp,
    output reg         s_axi_rvalid,
    input  wire        s_axi_rready,

    input  wire [31:1] irq_sources,
    output wire        external_irq
);
    localparam [21:0] ADDR_PENDING   = 22'h001000;
    localparam [21:0] ADDR_ENABLE    = 22'h002000;
    localparam [21:0] ADDR_THRESHOLD = 22'h200000;
    localparam [21:0] ADDR_CLAIM     = 22'h200004;
    localparam [1:0]  AXI_RESP_OKAY  = 2'b00;

    reg [95:0] priority_q;
    reg [31:0] pending_q;
    reg [31:0] enable_q;
    reg [31:0] claimed_q;
    reg [2:0] threshold_q;
    reg        aw_hold_valid;
    reg [31:0] aw_hold_addr;
    reg        w_hold_valid;
    reg [31:0] w_hold_data;
    reg [3:0]  w_hold_strb;

    wire write_can_accept = !s_axi_bvalid || s_axi_bready;
    wire aw_accept = s_axi_awvalid && s_axi_awready;
    wire w_accept = s_axi_wvalid && s_axi_wready;
    wire have_aw = aw_hold_valid || aw_accept;
    wire have_w = w_hold_valid || w_accept;
    wire write_fire = write_can_accept && have_aw && have_w;
    wire [31:0] write_addr = aw_hold_valid ? aw_hold_addr : s_axi_awaddr;
    wire [31:0] write_data = w_hold_valid ? w_hold_data : s_axi_wdata;
    wire [3:0]  write_strb = w_hold_valid ? w_hold_strb : s_axi_wstrb;
    wire [21:0] write_offset = write_addr[21:0];
    wire [21:0] read_offset = s_axi_araddr[21:0];
    wire read_can_accept = !s_axi_rvalid || s_axi_rready;
    wire read_fire = s_axi_arvalid && s_axi_arready;

    reg [31:0] pending_next;
    reg [31:0] read_data_next;
    reg [4:0]  claim_id;
    reg [2:0]  claim_prio;
    reg [4:0]  write_id;
    reg [31:0] priority_word;
    reg [31:0] write_priority_word;
    reg [31:0] threshold_word;
    integer i;

    assign s_axi_awready = write_can_accept && !aw_hold_valid;
    assign s_axi_wready = write_can_accept && !w_hold_valid;
    assign s_axi_bresp = AXI_RESP_OKAY;
    assign s_axi_arready = read_can_accept;
    assign s_axi_rresp = AXI_RESP_OKAY;

    function [31:0] apply_wstrb;
        input [31:0] old_data;
        input [31:0] new_data;
        input [3:0]  strb;
        integer j;
        begin
            apply_wstrb = old_data;
            for (j = 0; j < 4; j = j + 1) begin
                if (strb[j]) begin
                    apply_wstrb[(j * 8) +: 8] = new_data[(j * 8) +: 8];
                end
            end
        end
    endfunction

    function [2:0] get_priority;
        input [4:0] id;
        begin
            get_priority = priority_q[(id * 3) +: 3];
        end
    endfunction

    always @* begin
        pending_next = pending_q;
        pending_next[0] = 1'b0;
        for (i = 1; i < 32; i = i + 1) begin
            if (claimed_q[i]) begin
                pending_next[i] = 1'b0;
            end else begin
                pending_next[i] = irq_sources[i];
            end
        end
    end

    always @* begin
        claim_id = 5'd0;
        claim_prio = threshold_q;
        for (i = 1; i < 32; i = i + 1) begin
            if (enable_q[i] && pending_q[i] && (get_priority(i[4:0]) > claim_prio)) begin
                claim_id = i[4:0];
                claim_prio = get_priority(i[4:0]);
            end
        end
    end

    assign external_irq = (claim_id != 5'd0);

    always @* begin
        priority_word = 32'b0;
        if ((read_offset[21:7] == 15'b0) && (read_offset[1:0] == 2'b00)) begin
            priority_word = {29'b0, get_priority(read_offset[6:2])};
        end

        case (read_offset)
            ADDR_PENDING:   read_data_next = pending_q;
            ADDR_ENABLE:    read_data_next = enable_q;
            ADDR_THRESHOLD: read_data_next = {29'b0, threshold_q};
            ADDR_CLAIM:     read_data_next = {27'b0, claim_id};
            default:        read_data_next = priority_word;
        endcase
    end

    always @* begin
        write_id = write_data[4:0];
        write_priority_word = 32'b0;
        if ((write_offset[21:7] == 15'b0) && (write_offset[1:0] == 2'b00)) begin
            write_priority_word = apply_wstrb({29'b0, get_priority(write_offset[6:2])},
                                              write_data, write_strb);
        end
        threshold_word = apply_wstrb({29'b0, threshold_q}, write_data, write_strb);
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            priority_q <= 96'b0;
            pending_q <= 32'b0;
            enable_q <= 32'b0;
            claimed_q <= 32'b0;
            threshold_q <= 3'b000;
            aw_hold_valid <= 1'b0;
            aw_hold_addr <= 32'b0;
            w_hold_valid <= 1'b0;
            w_hold_data <= 32'b0;
            w_hold_strb <= 4'b0000;
            s_axi_bvalid <= 1'b0;
            s_axi_rdata <= 32'b0;
            s_axi_rvalid <= 1'b0;
        end else begin
            pending_q <= pending_next;
            pending_q[0] <= 1'b0;
            claimed_q[0] <= 1'b0;

            if (s_axi_bvalid && s_axi_bready) begin
                s_axi_bvalid <= 1'b0;
            end
            if (s_axi_rvalid && s_axi_rready) begin
                s_axi_rvalid <= 1'b0;
            end

            if (aw_accept) begin
                aw_hold_valid <= 1'b1;
                aw_hold_addr <= s_axi_awaddr;
            end
            if (w_accept) begin
                w_hold_valid <= 1'b1;
                w_hold_data <= s_axi_wdata;
                w_hold_strb <= s_axi_wstrb;
            end

            if (write_fire) begin
                aw_hold_valid <= 1'b0;
                w_hold_valid <= 1'b0;
                s_axi_bvalid <= 1'b1;
                if ((write_offset[21:7] == 15'b0) && (write_offset[1:0] == 2'b00) &&
                    (write_offset[6:2] != 5'd0)) begin
                    priority_q[(write_offset[6:2] * 3) +: 3] <= write_priority_word[2:0];
                end else begin
                    case (write_offset)
                        ADDR_ENABLE: begin
                            enable_q <= apply_wstrb(enable_q, write_data, write_strb) & 32'hffff_fffe;
                        end
                        ADDR_THRESHOLD: begin
                            threshold_q <= threshold_word[2:0];
                        end
                        ADDR_CLAIM: begin
                            if (write_id != 5'd0) begin
                                claimed_q[write_id] <= 1'b0;
                            end
                        end
                        default: begin
                        end
                    endcase
                end
            end

            if (read_fire) begin
                s_axi_rdata <= read_data_next;
                s_axi_rvalid <= 1'b1;
                if ((read_offset == ADDR_CLAIM) && (claim_id != 5'd0)) begin
                    claimed_q[claim_id] <= 1'b1;
                    pending_q[claim_id] <= 1'b0;
                end
            end
        end
    end
endmodule

`default_nettype wire
