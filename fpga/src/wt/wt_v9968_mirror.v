// -----------------------------------------------------------------------------
//	tangnano20k_vdp_cartridge.v
//	Copyright (C)2025 Takayuki Hara (HRA!)
//	
//	 Permission is hereby granted, free of charge, to any person obtaining a 
//	copy of this software and associated documentation files (the "Software"), 
//	to deal in the Software without restriction, including without limitation 
//	the rights to use, copy, modify, merge, publish, distribute, sublicense, 
//	and/or sell copies of the Software, and to permit persons to whom the 
//	Software is furnished to do so, subject to the following conditions:
//	
//	The above copyright notice and this permission notice shall be included in 
//	all copies or substantial portions of the Software.
//	
//	The Software is provided "as is", without warranty of any kind, express or 
//	implied, including but not limited to the warranties of merchantability, 
//	fitness for a particular purpose and noninfringement. In no event shall the 
//	authors or copyright holders be liable for any claim, damages or other 
//	liability, whether in an action of contract, tort or otherwise, arising 
//	from, out of or in connection with the Software or the use or other dealings 
//	in the Software.
// -----------------------------------------------------------------------------

// WonderTANG MIRROR top: V9968 listening at 98h.
// Derived from tangnano20k_vdp_cartridge.v (HRA!). Board signals and pins from
// WonderTANG Trinity v84. The MSX data bus is INPUT ONLY and /INT, DATA_DIR and
// BUSDIR are tied to their idle levels: the internal VDP answers the MSX.

module wt_v9968_mirror (
	input			clk27m,			//	PIN04
	input			slot_rd_n,		//	PIN15
	input			slot_wr_n,		//	PIN16
	output			slot_wait,		//	PIN42  1: WAIT
	output			slot_intr,		//	PIN73  1: idle (never asserted)
	output			slot_data_dir,	//	PIN52  1: MSX -> board (always)
	output			slot_busdir_n,	//	PIN74  1: idle (always)
	input	[7:0]	slot_d,			//	listen only
	output	[2:0]	buf_cs,			//	PIN19, 17, 20
	input	[7:0]	buf_d,
	input	[1:0]	button,			//	PIN87, 88

	//	HDMI
	output			tmds_clk_p,		//	(PIN33/34)
	output	[2:0]	tmds_d_p,		//	(PIN39/40), (PIN37/38), (PIN35/36)

	output			O_sdram_clk,
	output			O_sdram_cke,
	output			O_sdram_cs_n,	// chip select
	output			O_sdram_ras_n,	// row address select
	output			O_sdram_cas_n,	// columns address select
	output			O_sdram_wen_n,	// write enable
	inout	[31:0]	IO_sdram_dq,	// 32 bit bidirectional data bus
	output	[10:0]	O_sdram_addr,	// 11 bit multiplexed address bus
	output	[ 1:0]	O_sdram_ba,		// two banks
	output	[ 3:0]	O_sdram_dqm		// data mask
);
	reg				ff_reset_n0 = 1'b0;		/* synthesis syn_preserve = 1 */
	reg				ff_reset_n1 = 1'b0;		/* synthesis syn_preserve = 1 */
	reg				ff_reset_n2 = 1'b0;		/* synthesis syn_preserve = 1 */
	reg				ff_reset2_n0 = 1'b0;	/* synthesis syn_preserve = 1 */
	reg				ff_reset2_n1 = 1'b0;	/* synthesis syn_preserve = 1 */
	reg				ff_reset2_n2 = 1'b0;	/* synthesis syn_preserve = 1 */
	reg				ff_reset3_n0 = 1'b0;	/* synthesis syn_preserve = 1 */
	reg				ff_reset3_n1 = 1'b0;	/* synthesis syn_preserve = 1 */
	reg				ff_reset3_n2 = 1'b0;	/* synthesis syn_preserve = 1 */
	wire			clk85m;				//	86.4MHz
	wire			clk85m_n;			//	86.4MHz (180deg phase shift)
	wire			clk42m;				//	43.2MHz
	wire			clk143m;			//	144MHz (HDMI serializer)
	wire			clk28m;				//	42.624MHz (HDMI pixel clock)
	wire			pll_lock;
	wire			slot_reset_n;
	wire			reset_n;
	wire			reset_n2;
	wire			reset_n3;
	wire	[22:2]	w_sdram_address;
	wire			w_sdram_write;
	wire			w_sdram_valid;
	wire			w_sdram_refresh;
	wire	[31:0]	w_sdram_wdata;
	wire	[3:0]	w_sdram_wdata_mask;
	wire	[31:0]	w_sdram_rdata;
	wire			w_sdram_rdata_en;
	wire			w_video_de;
	wire			w_video_hs;
	wire			w_video_vs;
	wire	[7:0]	w_video_r;
	wire	[7:0]	w_video_g;
	wire	[7:0]	w_video_b;
	wire			w_hdmi_de;
	wire			w_hdmi_hs;
	wire			w_hdmi_vs;
	wire	[7:0]	w_hdmi_r;
	wire	[7:0]	w_hdmi_g;
	wire	[7:0]	w_hdmi_b;
	wire	[2:0]	w_bus_address;
	wire			w_bus_ioreq;
	wire			w_bus_write;
	wire			w_bus_valid;
	wire			w_bus_ready;
	wire	[7:0]	w_bus_wdata;
	wire			w_bus_rdata_en;
	wire			w_bus_vdp_hit;
	wire			w_bus_vdp_ready;
	wire	[7:0]	w_bus_vdp_rdata;
	wire			w_bus_vdp_rdata_en;
	wire			w_bus_vdp_write_done;
	wire			w_slot_vdp_wait;
	wire			w_sdram_init_busy;
	wire			w_int_n;
	wire			w_mon_inta;
	wire			w_mon_st_valid;
	wire	[7:0]	w_mon_st_data;
	wire			w_intr_frame;
	wire			w_line_end;
	wire			w_interlace;
	wire			w_hdmi_locked;
	wire	[3:0]	w_status_pointer;
	wire	[7:0]	w_line_hold;
	wire	[1:0]	w_sync_state;
	wire			w_line_park;
	wire			w_line_parked;
	wire	[9:0]	w_sync_v_count;

	// --------------------------------------------------------------------
	//	Power on in mode 2. S2 steps through the modes, RESET keeps the mode.
	//	All synchronized, with scanlines. 1: screen registers change at once
	//	3, 2, 0: they change between two lines, core 0, 200 and 400 VDP cycles later
	// --------------------------------------------------------------------
	wire	[1:0]	ff_mode;		// clk28m, changes only with S2
	// clk85m side: the loop restarts whenever the mode changes
	reg		[1:0]	ff_mode_a = 2'd2, ff_mode_b = 2'd2, ff_mode_c = 2'd2;
	reg				ff_sync_en = 1'b0;
	reg				ff_by_line = 1'b1;
	reg		[1:0]	ff_late = 2'd1;
	always @( posedge clk85m ) begin
		ff_mode_a  <= ff_mode;
		ff_mode_b  <= ff_mode_a;
		if( ff_mode_b == ff_mode_a ) ff_mode_c <= ff_mode_b;
		ff_sync_en <= ff_mode_c == ff_mode_b;
		ff_by_line <= ff_mode_c != 2'd1;
		ff_late    <= ff_mode_c == 2'd2 ? 2'd1 : ff_mode_c == 2'd0 ? 2'd2 : 2'd0;
	end

	// --------------------------------------------------------------------
	//	Mirror: idle levels, never change (1.01c convention, same as v84)
	// --------------------------------------------------------------------
	assign slot_intr		= 1'b1;
	assign slot_data_dir	= 1'b1;
	assign slot_busdir_n	= 1'b1;
	assign slot_wait		= w_sdram_init_busy | w_slot_vdp_wait;

	//	The SDRAM controller stays busy until both PLLs are locked, so the MSX
	//	is held in WAIT until the V9968 can accept the first BIOS access.
	wire			w_reset_in	= slot_reset_n & pll_lock;

	always @( posedge clk85m ) begin
		ff_reset_n0		<= w_reset_in;
		ff_reset_n1		<= ff_reset_n0;
		ff_reset_n2		<= ff_reset_n1;
	end

	always @( posedge clk28m ) begin
		ff_reset2_n0	<= w_reset_in;
		ff_reset2_n1	<= ff_reset2_n0;
		ff_reset2_n2	<= ff_reset2_n1;
	end

	always @( posedge clk85m ) begin
		ff_reset3_n0	<= w_reset_in;
		ff_reset3_n1	<= ff_reset3_n0;
		ff_reset3_n2	<= ff_reset3_n1;
	end

	assign reset_n	= ff_reset_n2;
	assign reset_n2	= ff_reset2_n2;
	assign reset_n3	= ff_reset3_n2;

	wt_clocks u_clocks (
		.clk27m				( clk27m					),
		.clk85m				( clk85m					),
		.clk85m_n			( clk85m_n					),
		.clk42m				( clk42m					),
		.clk143m			( clk143m					),
		.clk28m				( clk28m					),
		.lock				( pll_lock					)
	);

	msx_slot_wt_mirror #(
		.IO_BASE			( 8'h98						)
	) u_msx_slot (
		.clk				( clk85m					),
		.initial_busy		( w_sdram_init_busy			),
		.p_slot_wr_n		( slot_wr_n					),
		.p_slot_rd_n		( slot_rd_n					),
		.p_slot_data		( slot_d					),
		.p_buf_cs			( buf_cs					),
		.p_buf_d			( buf_d						),
		.p_slot_reset_n		( slot_reset_n				),
		.p_slot_wait		( w_slot_vdp_wait			),
		.bus_address		( w_bus_address				),
		.bus_ioreq			( w_bus_ioreq				),
		.bus_write			( w_bus_write				),
		.bus_valid			( w_bus_valid				),
		.bus_ready			( w_bus_ready				),
		.bus_wdata			( w_bus_wdata				),
		.bus_rdata_en		( w_bus_rdata_en			),
		.bus_vdp_write_done	( w_bus_vdp_write_done		),
		.mon_inta			( w_mon_inta				),
		.mon_st_valid		( w_mon_st_valid			),
		.mon_st_data		( w_mon_st_data				)
	);

	// --------------------------------------------------------------------
	//	Frame sync with the internal VDP (listen only)
	// --------------------------------------------------------------------
	wt_frame_sync u_frame_sync (
		.clk				( clk85m					),
		.reset_n			( reset_n3					),
		.enable				( ff_sync_en				),
		.mode				( 2'd1						),
		.late				( ff_late					),
		.v_count			( w_sync_v_count			),
		.line_park			( w_line_park				),
		.line_parked		( w_line_parked				),
		.intr_frame			( w_intr_frame				),
		.line_end			( w_line_end				),
		.interlace			( w_interlace				),
		.inta				( w_mon_inta				),
		.st_valid			( w_mon_st_valid			),
		.st_data			( w_mon_st_data				),
		.st_reg				( w_status_pointer			),
		.line_hold			( w_line_hold				),
		.state				( w_sync_state				)
	);

	// --------------------------------------------------------------------
	//	geo3d coprocessor (9Dh / 9Fh). In mirror mode the MSX cannot read it.
	// --------------------------------------------------------------------
	wire			w_geo_hit;
	wire			w_geo_ready;
	wire	[7:0]	w_geo_rdata;
	wire			w_geo_rdata_en;
	wire			w_geo_cmd_wr;
	wire	[5:0]	w_geo_cmd_num;
	wire	[7:0]	w_geo_cmd_data;
	wire			w_geo_cmd_fill_span;
	wire			w_geo_cmd_ce;
	wire			w_geo_run_busy;

	geo3d_bus u_geo3d (
		.clk				( clk85m					),
		.clk_eng			( clk42m					),
		.reset_n			( reset_n3					),
		.bus_address		( w_bus_address				),
		.bus_ioreq			( w_bus_ioreq				),
		.bus_write			( w_bus_write				),
		.bus_valid			( w_bus_valid				),
		.bus_wdata			( w_bus_wdata				),
		.hit				( w_geo_hit					),
		.bus_ready			( w_geo_ready				),
		.bus_rdata			( w_geo_rdata				),
		.bus_rdata_en		( w_geo_rdata_en			),
		.cmd_wr				( w_geo_cmd_wr				),
		.cmd_num			( w_geo_cmd_num				),
		.cmd_data			( w_geo_cmd_data			),
		.cmd_fill_span		( w_geo_cmd_fill_span		),
		.cmd_ce				( w_geo_cmd_ce				),
		.run_busy			( w_geo_run_busy			)
	);

	assign w_bus_rdata_en	= w_bus_vdp_rdata_en | w_geo_rdata_en;
	assign w_bus_vdp_hit	= w_bus_ioreq && w_bus_address <= 3'd4;
	assign w_bus_ready		= w_geo_hit ? w_geo_ready:
							  w_bus_vdp_hit ? w_bus_vdp_ready: 1'b1;

	// --------------------------------------------------------------------
	//	V9968 core. Commands always run at high speed: the software polls the
	//	internal VDP, so the mirror must never finish later than it does.
	// --------------------------------------------------------------------
	vdp u_v9968 (
		.reset_n			( reset_n3					),
		.clk				( clk85m					),
		.initial_busy		( w_sdram_init_busy			),
		.bus_address		( w_bus_address				),
		.bus_ioreq			( w_bus_ioreq				),
		.bus_write			( w_bus_write				),
		.bus_valid			( w_bus_valid & w_bus_vdp_hit ),
		.bus_ready			( w_bus_vdp_ready			),
		.bus_wdata			( w_bus_wdata				),
		.bus_rdata			( w_bus_vdp_rdata			),
		.bus_rdata_en		( w_bus_vdp_rdata_en		),
		.bus_write_done		( w_bus_vdp_write_done		),
		.int_n				( w_int_n					),
		.vram_address		( w_sdram_address[21:2]		),
		.vram_write			( w_sdram_write				),
		.vram_valid			( w_sdram_valid				),
		.vram_wdata			( w_sdram_wdata				),
		.vram_wdata_mask	( w_sdram_wdata_mask		),
		.vram_rdata			( w_sdram_rdata				),
		.vram_rdata_en		( w_sdram_rdata_en			),
		.vram_refresh		( w_sdram_refresh			),
		.display_hs			( w_video_hs				),
		.display_vs			( w_video_vs				),
		.display_en			( w_video_de				),
		.display_r			( w_video_r					),
		.display_g			( w_video_g					),
		.display_b			( w_video_b					),
		.ext_cmd_wr			( w_geo_cmd_wr				),
		.ext_cmd_num		( w_geo_cmd_num				),
		.ext_cmd_data		( w_geo_cmd_data			),
		.ext_cmd_fill_span	( w_geo_cmd_fill_span		),
		.ext_cmd_ce			( w_geo_cmd_ce				),
		.force_highspeed	( 1'b1						),
		.scanline			( 1'b1						),
		.regs_by_line		( ff_by_line				),
		.line_hold			( w_line_hold				),
		.line_end			( w_line_end				),
		.line_park			( w_line_park				),
		.line_parked		( w_line_parked				),
		.sync_v_count		( w_sync_v_count			),
		.intr_frame			( w_intr_frame				),
		.reg_status_pointer	( w_status_pointer			),
		.interlace_on		( w_interlace				),
		.button				( button					),
		.pulse0				(							),
		.pulse1				(							),
		.pulse2				(							),
		.pulse3				(							),
		.pulse4				(							),
		.pulse5				(							),
		.pulse6				(							),
		.pulse7				(							)
	);

	assign w_sdram_address[22]	= 1'b0;

	// --------------------------------------------------------------------
	//	DVI on the HDMI connector, 800x480 as Trinity: no data packets, no sound
	// --------------------------------------------------------------------
	hdmi_converter u_hdmi_converter (
		.reset_n			( slot_reset_n & pll_lock		),
		.clk42m				( clk42m					),
		.clk28m				( clk28m					),
		.video_de			( w_video_de				),
		.video_hs			( w_video_hs				),
		.video_vs			( w_video_vs				),
		.half_line			( w_interlace & ff_sync_en	),
		.fine				( 1'b1						),
		.video_r			( w_video_r					),
		.video_g			( w_video_g					),
		.video_b			( w_video_b					),
		.display_hs			( w_hdmi_hs					),
		.display_vs			( w_hdmi_vs					),
		.display_en			( w_hdmi_de					),
		.display_r			( w_hdmi_r					),
		.display_g			( w_hdmi_g					),
		.display_b			( w_hdmi_b					),
		.locked				( w_hdmi_locked				),
		.overflow			(							),
		.underflow			(							),
		.input_error		(							)
	);

	// --------------------------------------------------------------------
	//	Marker, on for 5 seconds after S2: digit = mode, square = sync state, then what happened the
	//	last time a sync mode (1 to 3) was on: digit = HDMI interruptions (3: 3 or more), square = best state
	//	red: no source, yellow: source seen, green: locked, blue: locked by status only
	// --------------------------------------------------------------------
	wire	[7:0]	w_tx_r, w_tx_g, w_tx_b;
	wt_diag u_diag (
		.clk28m				( clk28m					),
		.button				( button[1]					),
		.sync_state			( w_sync_state				),
		.hdmi_locked		( w_hdmi_locked				),
		.mode				( ff_mode					),
		.in_de				( w_hdmi_de					),
		.in_vs				( w_hdmi_vs					),
		.in_r				( w_hdmi_r					),
		.in_g				( w_hdmi_g					),
		.in_b				( w_hdmi_b					),
		.out_r				( w_tx_r					),
		.out_g				( w_tx_g					),
		.out_b				( w_tx_b					)
	);

	hdmi_tx #(
		.DEVICE_FAMILY		( ""						),
		.CLOCK_FREQUENCY	( 42.624					),		//	Input clock frequency (MHz)
		.ENCODE_MODE		( "DVI"						),		//	DVI, as Trinity
		.USE_EXTCONTROL		( "OFF"						),		//	Generate HDMI preamble/guardband from active
		.SYNC_POLARITY		( "NEGATIVE"				),		//	Invert HSYNC/VSYNC to send
		.SCANMODE			( "AUTO"					),		//	Displays decides
		.PICTUREASPECT		( "NONE"					),		//	Picture aspect ratio information not present
		.FORMATASPECT		( "AUTO"					),		//	Same as picture
		.PICTURESCALING		( "FIT"						),		//	Picture has been scaled H and V
		.COLORSPACE			( "RGB"						),		//	RGB888 (Fixed at Full range)
		.YCC_DATARANGE		( "LIMITED"					),		//	Limited data range(16-235,240)
		.CONTENTTYPE		( "GRAPHICS"				),		//	for PC use(IT Content)
		.REPETITION			( 0							),		//	Pixel Repetition Factor (0-9)
		.VIDEO_CODE			( 0							),		//	Video Information Codes (1-59, 0=No data)
		.USE_AUDIO_PACKET	( "OFF"						),		//	no packets in DVI
		.AUDIO_FREQUENCY	( 48.0						),		//	Audio sampling frequency (KHz)
		.PCMFIFO_DEPTH		( 8							),		//	Sample data fifo depth : 8=256word(35sample)
		.CATEGORY_CODE		( 8'h00						)
	) u_hdmi_tx (
		.reset				( ~reset_n2					),		//	active high
		.clk				( clk28m					),		//	42.624MHz pixel clock
		.clk_x5				( clk143m					),		//	213.12MHz = 5 * 42.624MHz
		.cc_swap			( 							),		//	Type-C AltMode swap option
		.control			( 4'd0						),		//	HDMI control from video_syncgen
		.active				( w_hdmi_de					),		//	Pixel data active
		.r_data				( w_tx_r					),		//	R
		.g_data				( w_tx_g					),		//	G
		.b_data				( w_tx_b					),		//	B
		.hsync				( w_hdmi_hs					),		//	Horizontal sync
		.vsync				( w_hdmi_vs					),		//	Vertical sync
		.pcm_fs				( 1'b0						),		//	sound
		.pcm_l				( 24'd0					),		//	sound
		.pcm_r				( 24'd0					),		//	sound
		.data				( tmds_d_p					),		//	TMDS data
		.data_n				( 							),		//	unused: LVDS25 output by CST
		.clock				( tmds_clk_p				),		//	TMDS clock
		.clock_n			( 							)		//	unused: LVDS25 output by CST
	);

	// --------------------------------------------------------------------
	//	SDRAM
	// --------------------------------------------------------------------
	ip_sdram #(
		.FREQ				( 86_400_000				)		//	Hz
	) u_sdram (
		.reset_n			( reset_n					),
		.clk				( clk85m					),		//	86.4MHz
		.clk_sdram			( clk85m_n					),
		.sdram_init_busy	( w_sdram_init_busy			),
		.bus_address		( w_sdram_address			),
		.bus_valid			( w_sdram_valid				),
		.bus_write			( w_sdram_write				),
		.bus_refresh		( w_sdram_refresh			),
		.bus_wdata			( w_sdram_wdata				),
		.bus_wdata_mask		( w_sdram_wdata_mask		),
		.bus_rdata			( w_sdram_rdata				),
		.bus_rdata_en		( w_sdram_rdata_en			),
		.O_sdram_clk		( O_sdram_clk				),
		.O_sdram_cke		( O_sdram_cke				),
		.O_sdram_cs_n		( O_sdram_cs_n				),		// chip select
		.O_sdram_ras_n		( O_sdram_ras_n				),		// row address select
		.O_sdram_cas_n		( O_sdram_cas_n				),		// columns address select
		.O_sdram_wen_n		( O_sdram_wen_n				),		// write enable
		.IO_sdram_dq		( IO_sdram_dq				),		// 32 bit bidirectional data bus
		.O_sdram_addr		( O_sdram_addr				),		// 11 bit multiplexed address bus
		.O_sdram_ba			( O_sdram_ba				),		// two banks
		.O_sdram_dqm		( O_sdram_dqm				)		// data mask
	);
endmodule
