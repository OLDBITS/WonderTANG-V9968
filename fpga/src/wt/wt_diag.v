// wt_diag.v - starts in mode 2, no marker. S2 shows the marker for 5 seconds and steps through modes 0 to 3, the marker shows the mode and the history of the last sync mode (1 to 3).
module wt_diag (
	input				clk28m,
	input				button,			// 1: pressed
	input		[1:0]	sync_state,		// other clock domain, quasi static
	input				hdmi_locked,
	output reg	[1:0]	mode,
	input				in_de,
	input				in_vs,			// 1: sync
	input		[7:0]	in_r,
	input		[7:0]	in_g,
	input		[7:0]	in_b,
	output		[7:0]	out_r,
	output		[7:0]	out_g,
	output		[7:0]	out_b
);
	initial mode = 2'd2;
	reg		[8:0]	ff_show_cnt = 9'd0;		// HDMI frames left with the marker on
	reg				ff_show = 1'b0, ff_vs_d = 1'b0;
	reg		[18:0]	ff_btn_cnt = 19'd0;
	reg		[1:0]	ff_btn = 2'd0;
	reg				ff_btn_on = 1'b0;
	always @( posedge clk28m ) begin
		ff_btn <= { ff_btn[0], button };
		ff_vs_d <= in_vs;
		ff_show <= ff_show_cnt != 9'd0;
		if( in_vs && !ff_vs_d && ff_show_cnt != 9'd0 ) ff_show_cnt <= ff_show_cnt - 9'd1;
		if( ff_btn[1] == ff_btn_on )
			ff_btn_cnt <= 19'd0;
		else if( ff_btn_cnt == 19'h7FFFF ) begin		// 12ms
			ff_btn_cnt <= 19'd0;
			ff_btn_on  <= ff_btn[1];
			if( ff_btn[1] ) begin
				mode <= mode + 2'd1;
				ff_show_cnt <= 9'd300;		// 5 seconds at 60Hz
			end
		end
		else
			ff_btn_cnt <= ff_btn_cnt + 19'd1;
	end

	reg		[1:0]	ff_state_a, ff_state_b, ff_dig_mode, ff_sq_state;
	// ---- what happened in the last mode 1 to 3; kept after going back to mode 0 ----
	reg				ff_used = 1'b0, ff_lk = 1'b0;
	reg		[1:0]	ff_mode_d = 2'd0, ff_drops = 2'd0, ff_best = 2'd0, ff_state_c = 2'd0;
	always @( posedge clk28m ) begin
		ff_mode_d	<= mode;
		ff_lk		<= hdmi_locked;
		ff_state_c	<= ff_state_b;
		if( mode != 2'd0 && mode != ff_mode_d ) begin
			ff_used <= 1'b1;  ff_drops <= 2'd0;  ff_best <= 2'd0;
		end
		else if( mode != 2'd0 ) begin
			if( ff_lk && !hdmi_locked && ff_drops != 2'd3 ) ff_drops <= ff_drops + 2'd1;
			if( ff_state_c == ff_state_b && !ff_best[1] && ff_state_b != 2'd0 ) ff_best <= ff_state_b;
		end
	end

	reg		[9:0]	ff_mark_x;
	reg		[6:0]	ff_mark_y;
	reg				ff_mark_de;
	reg				ff_row_on, ff_dig, ff_sq, ff_box;
	reg		[7:0]	ff_glyph;
	wire	[9:0]	w_nx	= ff_mark_x + 10'd1;		// one pixel ahead of the registered position
	always @( posedge clk28m ) begin
		ff_state_a	<= sync_state;
		ff_state_b	<= ff_state_a;
		// history cells: x >= 128. The glyph is ready long before its first pixel at x 128+4.
		ff_dig_mode	<= w_nx[7] ? ff_drops : mode;
		ff_sq_state	<= w_nx[7] ? ff_best : ff_state_b;
		ff_mark_de	<= in_de;
		ff_mark_x	<= !in_de ? 10'd0 : w_nx;
		if( in_vs )
			ff_mark_y <= 7'd0;
		else if( ff_mark_de && !in_de && ff_mark_y != 7'd127 )
			ff_mark_y <= ff_mark_y + 7'd1;
		ff_row_on	<= ff_mark_y[6:5] == 2'd1;			// lines 32..63
		case( { ff_dig_mode, ff_mark_y[4:2] } )
			{2'd0,3'd1}: ff_glyph <= 8'h3C; {2'd0,3'd2}: ff_glyph <= 8'h66; {2'd0,3'd3}: ff_glyph <= 8'h66;
			{2'd0,3'd4}: ff_glyph <= 8'h66; {2'd0,3'd5}: ff_glyph <= 8'h66; {2'd0,3'd6}: ff_glyph <= 8'h3C;
			{2'd1,3'd1}: ff_glyph <= 8'h18; {2'd1,3'd2}: ff_glyph <= 8'h38; {2'd1,3'd3}: ff_glyph <= 8'h18;
			{2'd1,3'd4}: ff_glyph <= 8'h18; {2'd1,3'd5}: ff_glyph <= 8'h18; {2'd1,3'd6}: ff_glyph <= 8'h7E;
			{2'd2,3'd1}: ff_glyph <= 8'h3C; {2'd2,3'd2}: ff_glyph <= 8'h66; {2'd2,3'd3}: ff_glyph <= 8'h0C;
			{2'd2,3'd4}: ff_glyph <= 8'h18; {2'd2,3'd5}: ff_glyph <= 8'h30; {2'd2,3'd6}: ff_glyph <= 8'h7E;
			{2'd3,3'd1}: ff_glyph <= 8'h3C; {2'd3,3'd2}: ff_glyph <= 8'h66; {2'd3,3'd3}: ff_glyph <= 8'h0C;
			{2'd3,3'd4}: ff_glyph <= 8'h0C; {2'd3,3'd5}: ff_glyph <= 8'h66; {2'd3,3'd6}: ff_glyph <= 8'h3C;
			default:     ff_glyph <= 8'h00;
		endcase
		// x 64..95: digit, 96..127: square, 128..159: digit, 160..191: square
		ff_box	<= ff_show && in_de && ff_row_on && ( w_nx[9:6] == 4'd1 || ( w_nx[9:6] == 4'd2 && ff_used ) );
		ff_dig	<= !w_nx[5] && ff_glyph[ ~w_nx[4:2] ];
		ff_sq	<= w_nx[5];
	end
	wire			w_mark		= ff_box && in_de;
	assign			out_r		= w_mark ? { 8{ ff_dig | ( ff_sq & ~ff_sq_state[1] ) } } : in_r;
	assign			out_g		= w_mark ? { 8{ ff_dig | ( ff_sq & ( ff_sq_state == 2'd1 || ff_sq_state == 2'd2 ) ) } } : in_g;
	assign			out_b		= w_mark ? { 8{ ff_dig | ( ff_sq & ( &ff_sq_state ) ) } } : in_b;
endmodule
