`default_nettype none

module m32_pynq_z2_clock (
    input  wire clk_in,
    input  wire rst,
    output wire clk_50m,
    output wire locked
);
    wire clkfb;
    wire clkfb_buf;
    wire clk_50m_unbuf;

    MMCME2_BASE #(
        .BANDWIDTH("OPTIMIZED"),
        .CLKIN1_PERIOD(8.000),
        .CLKFBOUT_MULT_F(8.000),
        .DIVCLK_DIVIDE(1),
        .CLKOUT0_DIVIDE_F(20.000),
        .CLKOUT0_DUTY_CYCLE(0.500),
        .CLKOUT0_PHASE(0.000),
        .STARTUP_WAIT("FALSE")
    ) mmcm (
        .CLKIN1(clk_in),
        .RST(rst),
        .PWRDWN(1'b0),
        .CLKFBIN(clkfb_buf),
        .CLKFBOUT(clkfb),
        .CLKFBOUTB(),
        .CLKOUT0(clk_50m_unbuf),
        .CLKOUT0B(),
        .CLKOUT1(),
        .CLKOUT1B(),
        .CLKOUT2(),
        .CLKOUT2B(),
        .CLKOUT3(),
        .CLKOUT3B(),
        .CLKOUT4(),
        .CLKOUT5(),
        .CLKOUT6(),
        .LOCKED(locked)
    );

    BUFG clkfb_bufg (
        .I(clkfb),
        .O(clkfb_buf)
    );

    BUFG clk50_bufg (
        .I(clk_50m_unbuf),
        .O(clk_50m)
    );
endmodule

`default_nettype wire
