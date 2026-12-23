// wt_frame_sync.v - keeps the V9968 frame in step with the internal VDP.
// It only listens. Sources of "the internal VDP finished a frame":
//   IN 99h answered with S#0 bit 7 = 1 (F), and, when seen just before it, the
//   interrupt acknowledge cycle (/IORQ low with /RD and /WR high), which is closer in time.
// The only actuator is the length of the core line, 5472 + 6k clocks, held in an idle phase.
//   Measured on the target MSX (PAL-M crystal, 17957 frames in 300s, 1100ppm below NTSC): one
//   line = 1368 / 21.453669MHz = 5509.32 clocks at 86.4MHz, so k = 6 plus about
//   332 clocks per frame, spread over some lines. The top uses only mode 1. Input mode:
//   enable = 0: every frame gets FREE extra clocks in blank lines, to match the HDMI frame
//   (524 lines of 1359 pixels = 1443478.4 clocks, the core alone makes 1443096)
//   1: extra clocks only in lines that are blank on the HDMI side
//   2: at most 6 extra clocks (one HDMI pixel) per line, over more lines
//   3: extra clocks over 40 lines, no line_park
//   Modes 1 and 2 remove a large error at once: a blank line is repeated (line_park).
module wt_frame_sync #(
	parameter signed [22:0]	REF_INTA	= 23'sd5426,	// core F -> acknowledge, when aligned
	parameter signed [22:0]	REF_POLL	= 23'sd7300,	// core F -> status read, when aligned
	parameter signed [22:0]	LATE		= 23'sd800,		// about 200 VDP cycles
	parameter signed [19:0]	FREE		= 20'sd384		// clocks per frame when enable = 0
) (
	input				clk,
	input				reset_n,
	input				enable,
	input		[1:0]	mode,
	input		[1:0]	late,				// quasi static: the core runs late * LATE clocks later
	input		[9:0]	v_count,			// core half line
	input				line_parked,		// pulse, together with line_end
	output reg			line_park,			// repeat the blank line
	input				intr_frame,			// core F, pulse
	input				line_end,			// core: end of a full line, pulse
	input				interlace,			// R#9 IL: the MSX frame has half a line more
	input				inta,				// interrupt acknowledge seen, pulse
	input				st_valid,			// IN 99h finished, pulse
	input		[7:0]	st_data,			// what the internal VDP answered
	input		[3:0]	st_reg,				// R#15
	output reg	[7:0]	line_hold,			// 36 + 6k', clocks added to this core line
	output		[1:0]	state				// 0: no source, 1: acquiring, 2: locked (INTA), 3: locked (status)
);
	reg	signed	[22:0]	ff_ref_inta, ff_ref_poll;
	always @( posedge clk ) begin
		ff_ref_inta <= REF_INTA - ( late[1] ? ( LATE <<< 1 ) : late[0] ? LATE : 23'sd0 );
		ff_ref_poll <= REF_POLL - ( late[1] ? ( LATE <<< 1 ) : late[0] ? LATE : 23'sd0 );
	end
	localparam [20:0]			C_MIN_FRAME	= 21'd1000000;	// a second F in the same frame is ignored
	localparam signed [22:0]	C_FAR		= 23'sd5500;	// one line

	reg			[20:0]	ff_cnt;
	reg			[20:0]	ff_len;
	reg					ff_inta_seen;
	reg	signed	[22:0]	ff_inta_pos;
	reg			[6:0]	ff_inta_age;		// frames since the last useful acknowledge
	reg			[6:0]	ff_src_age;			// frames since the last measurement
	reg					ff_src_inta;
	reg			[1:0]	ff_warm;			// two whole core frames before the first measurement

	reg					ff_fast;			// removing a large error
	reg					ff_jump;			// ... by repeating a blank line
	reg					ff_intr_frame;
	reg					ff_line_end;
	reg					ff_cnt_ok;
	always @( posedge clk ) begin
		ff_intr_frame	<= intr_frame & reset_n;
		ff_line_end		<= line_end & reset_n;
		ff_cnt_ok		<= ff_cnt >= C_MIN_FRAME;
	end

	// position of "now" in relation to the nearest core F
	wire				w_after	= ff_cnt < { 1'b0, ff_len[20:1] };
	wire signed	[22:0]	w_pos	= w_after ? $signed( { 2'b00, ff_cnt } )
									  : $signed( { 2'b00, ff_cnt } ) - $signed( { 2'b00, ff_len } );
	wire				w_frame	= ff_intr_frame && ff_cnt_ok;
	reg	signed	[22:0]	ff_pos;
	always @( posedge clk ) ff_pos <= w_pos;
	wire				w_s0	= st_valid && st_reg == 4'd0;

	// ---- measurement -------------------------------------------------------
	reg					ff_m_valid;
	reg	signed	[22:0]	ff_m_err;
	always @( posedge clk ) begin
		ff_m_valid <= 1'b0;
		if( !reset_n ) begin
			ff_cnt <= 21'd0;  ff_len <= 21'd1441942;
			ff_inta_seen <= 1'b0;  ff_inta_pos <= 23'sd0;
			ff_inta_age <= 7'd127;  ff_src_age <= 7'd127;  ff_src_inta <= 1'b0;
			ff_m_err <= 23'sd0;  ff_warm <= 2'd0;
		end
		else begin
			if( w_frame ) begin
				ff_cnt <= 21'd0;
				ff_len <= ff_cnt;
				if( ff_warm != 2'd2 ) ff_warm <= ff_warm + 2'd1;
				if( ff_inta_age != 7'd127 ) ff_inta_age <= ff_inta_age + 7'd1;
				if( ff_src_age  != 7'd127 ) ff_src_age  <= ff_src_age  + 7'd1;
			end
			else if( ff_cnt != 21'h1FFFFF ) ff_cnt <= ff_cnt + 21'd1;
			// the frame with the jump is long: measure again only after a normal one
			if( ff_fast && ff_jump ) ff_warm <= 2'd0;

			if( inta ) begin
				ff_inta_seen <= 1'b1;
				ff_inta_pos  <= ff_pos;
			end
			else if( w_s0 ) begin
				ff_inta_seen <= 1'b0;
				if( st_data[7] && ff_warm == 2'd2 ) begin
					if( ff_inta_seen ) begin
						ff_m_valid <= 1'b1;  ff_m_err <= ff_inta_pos - ff_ref_inta;
						ff_inta_age <= 7'd0;  ff_src_age <= 7'd0;  ff_src_inta <= 1'b1;
					end
					else if( ff_inta_age == 7'd127 ) begin
						ff_m_valid <= 1'b1;  ff_m_err <= ff_pos - ff_ref_poll;
						ff_src_age <= 7'd0;  ff_src_inta <= 1'b0;
					end
				end
			end
		end
	end

	// ---- loop --------------------------------------------------------------
	// The source can only be late, never early: late errors count little (+256),
	// early errors count more (-1024), so the loop settles on the earliest arrivals.
	// Late by more than 1024 for 7 frames running is a real offset: then it counts too.
	reg					ff_have;
	reg	signed	[22:0]	ff_err;
	reg			[5:0]	ff_far;
	reg	signed	[22:0]	ff_far_min;
	reg					ff_locked;
	reg			[2:0]	ff_late;
	reg			[20:0]	ff_budget;			// clocks still to be added
	reg	signed	[19:0]	ff_trim;			// clocks per frame, 6 fractional bits
	reg			[7:0]	ff_lines;
	reg					ff_blank, ff_parked;
	reg			[7:0]	ff_lines_init;
	reg			[3:0]	ff_step;

	reg					ff_m2_valid, ff_is_far, ff_is_late, ff_go;
	reg	signed	[22:0]	ff_m2_err;
	always @( posedge clk ) begin
		ff_m2_valid	<= ff_m_valid & reset_n;
		ff_m2_err	<= ff_m_err;
		ff_is_far	<= ff_m_err > C_FAR || ff_m_err < -C_FAR;
		ff_is_late	<= ff_m_err > 23'sd1024;
	end
	wire signed	[22:0]	w_min	= ( ff_far == 6'd0 || ff_m2_err < ff_far_min ) ? ff_m2_err : ff_far_min;
	wire signed	[11:0]	w_clip	= !ff_have         ? 12'sd0    :
								  ff_err >  23'sd1024 ? ( ff_late == 3'd7 ? 12'sd1024 : 12'sd256 ) :
								  ff_err >  23'sd256  ? 12'sd256  :
								  ff_err < -23'sd1024 ? -12'sd1024 : ff_err[11:0];
	// Everything below is computed in steps of one clock. The inputs change only once per
	// line or per frame, long before the results are used.
	reg	signed	[11:0]	ff_clip;
	reg	signed	[19:0]	ff_trim_next, ff_nominal, ff_sum;
	reg			[3:0]	ff_step_next, ff_units_next;
	wire signed	[19:0]	w_trim_next	= ff_trim + ff_clip;								// integral: 1/64
	wire signed	[19:0]	w_nominal	= (ff_trim >>> 6) + ( ( interlace && enable ) ? 20'sd2754 : 20'sd0 );
	wire signed	[19:0]	w_sum		= ff_nominal + (ff_clip >>> 2) + $signed( { 14'd0, ff_budget[5:0] } );
	wire		[3:0]	w_units		= ( ff_lines == 8'd0 && !ff_fast ) ? 4'd0 :
									  ( ff_fast && ff_jump ) ? 4'd0 :
									  ( mode == 2'd1 && !interlace && !ff_blank ) ? 4'd0 :
									  ( ff_budget >= { 12'd0, ff_step } * 21'd6 ) ? ff_step :
									  ( ff_budget >= 21'd6 ) ? 4'd1 : 4'd0;
	wire		[7:0]	w_units6	= { 2'd0, ff_units_next, 2'd0 } + { 3'd0, ff_units_next, 1'b0 };

	always @( posedge clk ) begin
		ff_clip			<= w_clip;
		ff_trim_next	<= w_trim_next[19] ? 20'sd0 : ( w_trim_next > (20'sd3300 <<< 6) ) ? (20'sd3300 <<< 6) : w_trim_next;
		ff_nominal		<= w_nominal;
		ff_sum			<= w_sum;
		// The line that starts next is blank on the HDMI side, and so are its neighbours.
		ff_blank		<= v_count >= 10'd495 || v_count <= 10'd9;
		ff_parked		<= line_parked & reset_n;
		ff_jump			<= mode == 2'd1 || mode == 2'd2;
		ff_lines_init	<= interlace ? 8'd40 : ( mode == 2'd1 ) ? 8'd60 : ( mode == 2'd2 ) ? 8'd240 : 8'd40;
		line_park		<= enable && ff_fast && ff_jump && ff_budget >= 21'd5508;
		ff_step_next	<= ( mode == 2'd2 && !interlace ) ? 4'd1 :
						   ( mode == 2'd1 && !interlace ) ? ( ( ff_sum > 20'sd1500 ) ? 4'd15 : { 1'b0, ff_sum[9:7] } + ( ff_sum[10] ? 4'd9 : 4'd1 ) ) :
						   ( ff_sum > 20'sd720 ) ? 4'd15 : ( ff_sum > 20'sd480 ) ? 4'd3 : ( ff_sum > 20'sd240 ) ? 4'd2 : 4'd1;
		ff_units_next	<= w_units;
	end

	always @( posedge clk ) begin
		if( !reset_n || !enable ) begin
			ff_have <= 1'b0;  ff_err <= 23'sd0;  ff_far <= 6'd0;  ff_far_min <= 23'sd0;
			ff_locked <= 1'b0;  ff_fast <= 1'b0;  ff_trim <= FREE <<< 6;
			ff_go <= 1'b0;  ff_late <= 3'd0;
			if( !reset_n || ff_fast ) begin
				ff_budget <= 21'd0;  ff_lines <= 8'd0;  ff_step <= 4'd1;  line_hold <= 8'd36;
			end
			else if( w_frame ) begin
				ff_lines  <= ff_lines_init;
				ff_budget <= ff_sum[19] ? 21'd0 : { 1'b0, ff_sum };
				ff_step   <= ff_step_next;
			end
			else if( ff_line_end ) begin
				line_hold <= 8'd36 + w_units6;
				ff_budget <= ff_budget - { 13'd0, w_units6 };
				if( ff_lines != 8'd0 ) ff_lines <= ff_lines - 8'd1;
			end
		end
		else begin
			ff_go <= 1'b0;
			if( ff_go ) begin
				ff_fast   <= 1'b1;
				ff_locked <= 1'b0;
				ff_step   <= 4'd10;
				// a jump goes to the nearest whole line, and what is left is corrected at full strength
				ff_budget <= ( ff_far_min[22] ? ff_far_min[20:0] + ff_len : ff_far_min[20:0] ) + ( ff_jump ? 21'd2754 : 21'd0 );
				if( ff_jump ) ff_late <= 3'd7;
			end
			else if( ff_m2_valid && !ff_fast ) begin
				if( ff_is_far ) begin
					ff_far_min <= w_min;
					ff_far     <= ff_far + 6'd1;
					if( ff_far == ( ff_locked ? 6'd63 : 6'd7 ) ) begin
						// Far for 8 frames (64 when it was locked: a disk load delays the interrupts
						// for a while): lengthen every line until the phase comes round.
						ff_far    <= 6'd0;
						ff_go     <= 1'b1;
					end
				end
				else begin
					ff_far    <= 6'd0;
					ff_locked <= 1'b1;
					ff_have   <= 1'b1;
					ff_err    <= ff_m2_err;
					ff_late   <= ( !ff_is_late ) ? 3'd0 : ( ff_late == 3'd7 ) ? 3'd7 : ff_late + 3'd1;
				end
			end

			if( w_frame && !ff_fast ) begin
				ff_have  <= 1'b0;
				ff_lines <= ff_lines_init;
				ff_trim  <= ff_trim_next;
				ff_budget <= ff_sum[19] ? 21'd0 : { 1'b0, ff_sum };
				ff_step  <= ff_step_next;
			end
			else if( w_frame ) begin
				ff_budget <= ff_budget + { 1'b0, ff_nominal };
			end
			else if( ff_line_end ) begin
				line_hold  <= 8'd36 + w_units6;
				ff_budget  <= ff_budget - ( ff_parked ? 21'd5508 : { 13'd0, w_units6 } );
				if( ff_lines != 8'd0 ) ff_lines <= ff_lines - 8'd1;
				if( ff_fast && ff_budget < ( ff_jump ? 21'd5508 : 21'd60 ) ) begin
					ff_fast <= 1'b0;
					ff_lines <= 8'd0;
				end
			end
		end
	end

	assign state = ( ff_src_age == 7'd127 ) ? 2'd0 : !ff_locked ? 2'd1 : ff_src_inta ? 2'd2 : 2'd3;
endmodule
