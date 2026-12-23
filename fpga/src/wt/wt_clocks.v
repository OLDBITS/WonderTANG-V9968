// wt_clocks.v - WonderTANG clock tree for the V9968 (27MHz crystal of the Tang Nano 20K)
//   27MHz   x 16/5 = 86.4MHz   core and SDRAM     (a V9968 line can match the MSX line)
//   86.4MHz / 2    = 43.2MHz   geo3d, HDMI input  (CLKOUTD, phase related)
//   86.4MHz x 37/15 = 213.12MHz  HDMI serializer  (Trinity has 213.75MHz)
//   213.12MHz / 5   = 42.624MHz  HDMI pixel. 1359 pixels last half a line of the target MSX
//   (2 x 21.453669MHz / 1368 = 31365.0Hz) within 25ppm. The old names clk143m, clk28m stay.
module wt_clocks (
	input	clk27m,
	output	clk85m,
	output	clk85m_n,
	output	clk42m,
	output	clk143m,
	output	clk28m,
	output	lock
);
	wire	lock_base, lock_hdmi;
	assign	lock = lock_base & lock_hdmi;

	rPLL u_pll_base (
		.CLKOUT(clk85m), .LOCK(lock_base), .CLKOUTP(clk85m_n), .CLKOUTD(clk42m), .CLKOUTD3(),
		.RESET(1'b0), .RESET_P(1'b0), .CLKIN(clk27m), .CLKFB(1'b0),
		.FBDSEL(6'd0), .IDSEL(6'd0), .ODSEL(6'd0), .PSDA(4'd0), .DUTYDA(4'd0), .FDLY(4'b1111)
	);
	defparam u_pll_base.FCLKIN = "27";
	defparam u_pll_base.DYN_IDIV_SEL = "false";
	defparam u_pll_base.IDIV_SEL = 4;
	defparam u_pll_base.DYN_FBDIV_SEL = "false";
	defparam u_pll_base.FBDIV_SEL = 15;
	defparam u_pll_base.DYN_ODIV_SEL = "false";
	defparam u_pll_base.ODIV_SEL = 8;
	defparam u_pll_base.PSDA_SEL = "1000";
	defparam u_pll_base.DYN_DA_EN = "false";
	defparam u_pll_base.DUTYDA_SEL = "1000";
	defparam u_pll_base.CLKOUT_FT_DIR = 1'b1;
	defparam u_pll_base.CLKOUTP_FT_DIR = 1'b1;
	defparam u_pll_base.CLKOUT_DLY_STEP = 0;
	defparam u_pll_base.CLKOUTP_DLY_STEP = 0;
	defparam u_pll_base.CLKFB_SEL = "internal";
	defparam u_pll_base.CLKOUT_BYPASS = "false";
	defparam u_pll_base.CLKOUTP_BYPASS = "false";
	defparam u_pll_base.CLKOUTD_BYPASS = "false";
	defparam u_pll_base.DYN_SDIV_SEL = 2;
	defparam u_pll_base.CLKOUTD_SRC = "CLKOUT";
	defparam u_pll_base.CLKOUTD3_SRC = "CLKOUT";
	defparam u_pll_base.DEVICE = "GW2AR-18C";

	rPLL u_pll_hdmi (
		.CLKOUT(clk143m), .LOCK(lock_hdmi), .CLKOUTP(), .CLKOUTD(), .CLKOUTD3(),
		.RESET(1'b0), .RESET_P(1'b0), .CLKIN(clk85m), .CLKFB(1'b0),
		.FBDSEL(6'd0), .IDSEL(6'd0), .ODSEL(6'd0), .PSDA(4'd0), .DUTYDA(4'd0), .FDLY(4'd0)
	);
	defparam u_pll_hdmi.FCLKIN = "86.4";
	defparam u_pll_hdmi.DYN_IDIV_SEL = "false";
	defparam u_pll_hdmi.IDIV_SEL = 14;
	defparam u_pll_hdmi.DYN_FBDIV_SEL = "false";
	defparam u_pll_hdmi.FBDIV_SEL = 36;
	defparam u_pll_hdmi.DYN_ODIV_SEL = "false";
	defparam u_pll_hdmi.ODIV_SEL = 4;
	defparam u_pll_hdmi.PSDA_SEL = "0000";
	defparam u_pll_hdmi.DYN_DA_EN = "true";
	defparam u_pll_hdmi.DUTYDA_SEL = "1000";
	defparam u_pll_hdmi.CLKOUT_FT_DIR = 1'b1;
	defparam u_pll_hdmi.CLKOUTP_FT_DIR = 1'b1;
	defparam u_pll_hdmi.CLKOUT_DLY_STEP = 0;
	defparam u_pll_hdmi.CLKOUTP_DLY_STEP = 0;
	defparam u_pll_hdmi.CLKFB_SEL = "internal";
	defparam u_pll_hdmi.CLKOUT_BYPASS = "false";
	defparam u_pll_hdmi.CLKOUTP_BYPASS = "false";
	defparam u_pll_hdmi.CLKOUTD_BYPASS = "false";
	defparam u_pll_hdmi.DYN_SDIV_SEL = 2;
	defparam u_pll_hdmi.CLKOUTD_SRC = "CLKOUT";
	defparam u_pll_hdmi.CLKOUTD3_SRC = "CLKOUT";
	defparam u_pll_hdmi.DEVICE = "GW2AR-18C";

	CLKDIV u_div (
		.CLKOUT(clk28m), .HCLKIN(clk143m), .RESETN(1'b1), .CALIB(1'b0)
	);
	defparam u_div.DIV_MODE = "5";
	defparam u_div.GSREN = "false";
endmodule
