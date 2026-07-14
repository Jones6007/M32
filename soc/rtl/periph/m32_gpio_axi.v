`default_nettype none

module m32_gpio_axi #(
    parameter GPIO_WIDTH = 8
) (
    input  wire                  clk,
    input  wire                  rst_n,

    input  wire [31:0]           s_axi_awaddr,
    input  wire                  s_axi_awvalid,
    output wire                  s_axi_awready,

    input  wire [31:0]           s_axi_wdata,
    input  wire [3:0]            s_axi_wstrb,
    input  wire                  s_axi_wvalid,
    output wire                  s_axi_wready,

    output reg  [1:0]            s_axi_bresp,
    output reg                   s_axi_bvalid,
    input  wire                  s_axi_bready,

    input  wire [31:0]           s_axi_araddr,
    input  wire                  s_axi_arvalid,
    output wire                  s_axi_arready,

    output reg  [31:0]           s_axi_rdata,
    output reg  [1:0]            s_axi_rresp,
    output reg                   s_axi_rvalid,
    input  wire                  s_axi_rready,

    input  wire [GPIO_WIDTH-1:0] gpio_in,
    output wire [GPIO_WIDTH-1:0] gpio_out,
    output wire [GPIO_WIDTH-1:0] gpio_oe,

    // Simulation pass/fail scratch register (offset 0x10). Firmware and the
    // core/SoC testbenches signal completion by writing here instead of a magic
    // memory address, so the result marker is a real peripheral register rather
    // than a reserved hole inside RAM.
    output reg                   sim_pass_valid,
    output reg  [31:0]           sim_pass_value
);
    localparam [1:0] AXI_RESP_OKAY = 2'b00;

    reg        aw_hold_valid;
    reg [31:0] aw_hold_addr;
    reg        w_hold_valid;
    reg [31:0] w_hold_data;
    reg [3:0]  w_hold_strb;
    reg [31:0] gpio_out_q;
    reg [31:0] gpio_oe_q;
    reg [GPIO_WIDTH-1:0] gpio_in_meta;
    reg [GPIO_WIDTH-1:0] gpio_in_sync;

    wire write_busy = s_axi_bvalid || (aw_hold_valid && w_hold_valid);
    wire aw_accept = s_axi_awvalid && s_axi_awready;
    wire w_accept = s_axi_wvalid && s_axi_wready;
    wire write_fire = (aw_hold_valid || aw_accept) && (w_hold_valid || w_accept) && !s_axi_bvalid;
    wire [31:0] write_addr = aw_hold_valid ? aw_hold_addr : s_axi_awaddr;
    wire [31:0] write_data = w_hold_valid ? w_hold_data : s_axi_wdata;
    wire [3:0]  write_strb = w_hold_valid ? w_hold_strb : s_axi_wstrb;
    wire read_accept = s_axi_arvalid && s_axi_arready;

    assign s_axi_awready = !write_busy && !aw_hold_valid;
    assign s_axi_wready = !write_busy && !w_hold_valid;
    assign s_axi_arready = !s_axi_rvalid;
    assign gpio_out = gpio_out_q[GPIO_WIDTH-1:0];
    assign gpio_oe = gpio_oe_q[GPIO_WIDTH-1:0];

    function [31:0] apply_wstrb;
        input [31:0] old_value;
        input [31:0] new_value;
        input [3:0]  strobe;
        begin
            apply_wstrb = old_value;
            if (strobe[0]) apply_wstrb[7:0] = new_value[7:0];
            if (strobe[1]) apply_wstrb[15:8] = new_value[15:8];
            if (strobe[2]) apply_wstrb[23:16] = new_value[23:16];
            if (strobe[3]) apply_wstrb[31:24] = new_value[31:24];
        end
    endfunction

    function [31:0] read_reg;
        input [4:0] addr;
        begin
            case (addr[4:2])
                3'd0: read_reg = gpio_out_q;
                3'd1: read_reg = gpio_oe_q;
                3'd2: read_reg = {{(32-GPIO_WIDTH){1'b0}}, gpio_in_sync};
                3'd4: read_reg = sim_pass_value;
                default: read_reg = 32'b0;
            endcase
        end
    endfunction

    always @(posedge clk) begin
        if (!rst_n) begin
            aw_hold_valid <= 1'b0;
            aw_hold_addr <= 32'b0;
            w_hold_valid <= 1'b0;
            w_hold_data <= 32'b0;
            w_hold_strb <= 4'b0000;
            gpio_out_q <= 32'b0;
            gpio_oe_q <= 32'b0;
            gpio_in_meta <= {GPIO_WIDTH{1'b0}};
            gpio_in_sync <= {GPIO_WIDTH{1'b0}};
            s_axi_bresp <= AXI_RESP_OKAY;
            s_axi_bvalid <= 1'b0;
            s_axi_rdata <= 32'b0;
            s_axi_rresp <= AXI_RESP_OKAY;
            s_axi_rvalid <= 1'b0;
            sim_pass_valid <= 1'b0;
            sim_pass_value <= 32'b0;
        end else begin
            gpio_in_meta <= gpio_in;
            gpio_in_sync <= gpio_in_meta;
            sim_pass_valid <= 1'b0;

            if (s_axi_bvalid && s_axi_bready) begin
                s_axi_bvalid <= 1'b0;
            end

            if (s_axi_rvalid && s_axi_rready) begin
                s_axi_rvalid <= 1'b0;
            end

            if (aw_accept && !write_fire) begin
                aw_hold_valid <= 1'b1;
                aw_hold_addr <= s_axi_awaddr;
            end
            if (w_accept && !write_fire) begin
                w_hold_valid <= 1'b1;
                w_hold_data <= s_axi_wdata;
                w_hold_strb <= s_axi_wstrb;
            end

            if (write_fire) begin
                aw_hold_valid <= 1'b0;
                w_hold_valid <= 1'b0;
                case (write_addr[4:2])
                    3'd0: gpio_out_q <= apply_wstrb(gpio_out_q, write_data, write_strb);
                    3'd1: gpio_oe_q <= apply_wstrb(gpio_oe_q, write_data, write_strb);
                    3'd4: begin
                        sim_pass_value <= apply_wstrb(sim_pass_value, write_data, write_strb);
                        sim_pass_valid <= 1'b1;
                    end
                    default: begin end
                endcase
                s_axi_bresp <= AXI_RESP_OKAY;
                s_axi_bvalid <= 1'b1;
            end

            if (read_accept) begin
                s_axi_rdata <= read_reg(s_axi_araddr[4:0]);
                s_axi_rresp <= AXI_RESP_OKAY;
                s_axi_rvalid <= 1'b1;
            end
        end
    end
endmodule

`default_nettype wire
