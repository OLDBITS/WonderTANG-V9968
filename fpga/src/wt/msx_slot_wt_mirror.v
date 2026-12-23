//
//	msx_slot_wt_mirror.v
//  Listen-only (mirror) slot interface for WonderTANG! at 98h.
//  Changes: listen-only (mirror) version by Nivardo Cavalcante, 2026. Based on msx_slot_trinity.v (v84)
//
//  Based on msx_slot_wtall.v
//  Copyright (C) 2025 Albert Herranz
//
//  Based on Shinobu Hashimoto port of HRA! TangCartMSX:
//	msx_slot_tncart_rev1.v
//	 MSX Slot top entity
//
//	Copyright (C) 2025 Takayuki Hara
//
//	本ソフトウェアおよび本ソフトウェアに基づいて作成された派生物は、以下の条件を
//	満たす場合に限り、再頒布および使用が許可されます。
//
//	1.ソースコード形式で再頒布する場合、上記の著作権表示、本条件一覧、および下記
//	  免責条項をそのままの形で保持すること。
//	2.バイナリ形式で再頒布する場合、頒布物に付属のドキュメント等の資料に、上記の
//	  著作権表示、本条件一覧、および下記免責条項を含めること。
//	3.書面による事前の許可なしに、本ソフトウェアを販売、および商業的な製品や活動
//	  に使用しないこと。
//
//	本ソフトウェアは、著作権者によって「現状のまま」提供されています。著作権者は、
//	特定目的への適合性の保証、商品性の保証、またそれに限定されない、いかなる明示
//	的もしくは暗黙な保証責任も負いません。著作権者は、事由のいかんを問わず、損害
//	発生の原因いかんを問わず、かつ責任の根拠が契約であるか厳格責任であるか（過失
//	その他の）不法行為であるかを問わず、仮にそのような損害が発生する可能性を知ら
//	されていたとしても、本ソフトウェアの使用によって発生した（代替品または代用サ
//	ービスの調達、使用の喪失、データの喪失、利益の喪失、業務の中断も含め、またそ
//	れに限定されない）直接損害、間接損害、偶発的な損害、特別損害、懲罰的損害、ま
//	たは結果損害について、一切責任を負わないものとします。
//
//	Note that above Japanese version license is the formal document.
//	The following translation is only for reference.
//
//	Redistribution and use of this software or any derivative works,
//	are permitted provided that the following conditions are met:
//
//	1. Redistributions of source code must retain the above copyright
//	   notice, this list of conditions and the following disclaimer.
//	2. Redistributions in binary form must reproduce the above
//	   copyright notice, this list of conditions and the following
//	   disclaimer in the documentation and/or other materials
//	   provided with the distribution.
//	3. Redistributions may not be sold, nor may they be used in a
//	   commercial product or activity without specific prior written
//	   permission.
//
//	THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
//	"AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
//	LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS
//	FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE
//	COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT,
//	INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING,
//	BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
//	LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
//	CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT
//	LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN
//	ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
//	POSSIBILITY OF SUCH DAMAGE.
//
//-----------------------------------------------------------------------------

// MIRROR: this module only listens. The MSX data bus is an INPUT, so there is
// no driver that could fight the internal VDP. Reads are still forwarded to
// the V9968 core, because they move the VRAM pointer and clear status flags,
// but the returned byte is discarded here.
module msx_slot_wt_mirror #(
	parameter [7:0]	IO_BASE		= 8'h98,
	parameter		WAIT_LIMIT	= 2047			// clk cycles: 24us at 86.4MHz
) (
	input			clk,
	input			initial_busy,
	//	MSX slot signals
	input			p_slot_wr_n,
	input			p_slot_rd_n,
	input	[7:0]	p_slot_data,
	output	[2:0]	p_buf_cs,
	input	[7:0]	p_buf_d,
	output			p_slot_reset_n,
	output			p_slot_wait,			// 1: request WAIT
	//	Local bus
	output	[2:0]	bus_address,
	output			bus_ioreq,
	output			bus_write,
	output			bus_valid,
	input			bus_ready,
	output	[7:0]	bus_wdata,
	input			bus_rdata_en,
	input			bus_vdp_write_done,
	//	What the internal VDP does (listen only)
	output			mon_inta,				// interrupt acknowledge cycle, pulse
	output			mon_st_valid,			// IN (base+1) has just finished, pulse
	output	[7:0]	mon_st_data				// byte the internal VDP answered
);
	localparam		BIT_RESET		= 4;		// buffer with RESET and IORQ
	localparam		BIT_IOREQ		= 1;
	localparam		C_WR_SAMPLE		= 4'd8;		// clocks after /WR (about 94ns)

	reg		[2:0]	ff_state		= 3'd0;
	reg		[1:0]	ff_buf_cs		= 2'b10;
	reg				ff_initial_busy	= 1'b1;
	reg				ff_iorq_rd_pre	= 1'b0;
	reg				ff_iorq_wr_pre	= 1'b0;
	reg				ff_iorq_rd		= 1'b0;
	reg				ff_iorq_wr		= 1'b0;
	reg		[3:0]	ff_wr_count		= 4'd0;
	reg				ff_pending		= 1'b0;
	reg				ff_pend_write	= 1'b0;
	reg				ff_pend_sampled	= 1'b0;
	reg		[2:0]	ff_pend_address	= 3'd0;
	reg		[7:0]	ff_pend_data	= 8'd0;
	reg		[2:0]	ff_bus_address	= 3'd0;
	reg		[7:0]	ff_bus_data		= 8'd0;
	reg				ff_ioreq		= 1'b0;
	reg				ff_write		= 1'b1;
	reg				ff_valid		= 1'b0;
	reg				ff_wait			= 1'b0;
	reg		[11:0]	ff_wait_count	= 12'd0;

	wire			w_slot_rd_n;
	wire			w_slot_wr_n;
	wire			w_slot_ioreq_n;
	wire			w_slot_reset_n;
	wire	[7:0]	w_slot_address;
	wire			w_start_cond	= ~w_slot_ioreq_n & ~(w_slot_rd_n & w_slot_wr_n);
	wire			w_active		= ff_iorq_wr | ff_iorq_rd;

	// --------------------------------------------------------------------
	//	Address scanner: same sequence as Trinity v84 (proven on the board)
	// --------------------------------------------------------------------
	always @( posedge clk ) begin
		if( ff_state == 3'd0 ) begin
			if( w_start_cond ) begin
				ff_state	<= 3'd1;
				ff_buf_cs	<= 2'b01;
			end
		end
		else if( ff_state == 3'd4 ) begin
			ff_state	<= 3'd0;
			ff_buf_cs	<= 2'b10;
		end
		else begin
			ff_state	<= ff_state + 3'd1;
		end
	end

	assign p_buf_cs[2]	= ff_buf_cs[0];			// RESET, IORQ
	assign p_buf_cs[1]	= ff_buf_cs[1];			// A0-A7
	assign p_buf_cs[0]	= 1'b1;					// A8-A15: never used

	wire			w_ena_ctrl	= (ff_state == 3'd0);
	wire			w_ena_addr	= (ff_state == 3'd2) || (ff_state == 3'd3);

	wt_sig_input u_rd_n    ( .clk(clk), .ena(1'b1      ), .in(p_slot_rd_n       ), .out(w_slot_rd_n    ) );
	wt_sig_input u_wr_n    ( .clk(clk), .ena(1'b1      ), .in(p_slot_wr_n       ), .out(w_slot_wr_n    ) );
	wt_sig_input u_ioreq_n ( .clk(clk), .ena(w_ena_ctrl), .in(p_buf_d[BIT_IOREQ]), .out(w_slot_ioreq_n ) );
	wt_sig_input u_reset_n ( .clk(clk), .ena(w_ena_ctrl), .in(p_buf_d[BIT_RESET]), .out(w_slot_reset_n ) );
	genvar g;
	generate
		for( g = 0; g < 8; g = g + 1 ) begin : gen_addr
			wt_sig_input u_addr( .clk(clk), .ena(w_ena_addr), .in(p_buf_d[g]), .out(w_slot_address[g]) );
		end
	endgenerate

	assign p_slot_reset_n = w_slot_reset_n;

	always @( posedge clk ) begin
		ff_initial_busy <= !w_slot_reset_n ? 1'b1 : initial_busy;
	end

	always @( posedge clk ) begin
		if( ff_state == 3'd0 && w_start_cond ) begin
			ff_iorq_rd_pre	<= ~w_slot_rd_n;
			ff_iorq_wr_pre	<= ~w_slot_wr_n;
		end
	end

	always @( posedge clk ) begin
		if( !w_slot_reset_n ) begin
			ff_iorq_wr	<= 1'b0;
			ff_iorq_rd	<= 1'b0;
		end
		else if( ff_initial_busy ) begin
			//	hold
		end
		else if( ff_state == 3'd0 ) begin
			if( w_slot_ioreq_n | w_slot_wr_n ) ff_iorq_wr <= 1'b0;
			if( w_slot_ioreq_n | w_slot_rd_n ) ff_iorq_rd <= 1'b0;
		end
		else if( ff_state == 3'd4 ) begin
			ff_iorq_wr	<= ff_iorq_wr_pre;
			ff_iorq_rd	<= ff_iorq_rd_pre;
		end
	end

	// --------------------------------------------------------------------
	//	Claim: base+0..5 and base+7. Offset 6 is reserved (MegaRAM).
	//	Only the first scan of each I/O cycle counts (!w_active).
	// --------------------------------------------------------------------
	wire			w_hit	= (w_slot_address[7:3] == IO_BASE[7:3]) && (w_slot_address[2:0] != 3'd6);
	wire			w_claim	= (ff_state == 3'd4) && !w_active && !ff_initial_busy && w_hit;

	// --------------------------------------------------------------------
	//	Write data: some bits are still rising just after /WR (HRA, SX-2),
	//	so sample once after a fixed delay.
	// --------------------------------------------------------------------
	always @( posedge clk ) begin
		if( w_slot_wr_n )
			ff_wr_count <= 4'd0;
		else if( ff_wr_count != C_WR_SAMPLE )
			ff_wr_count <= ff_wr_count + 4'd1;
	end

	wire			w_pend_ready	= ff_pending && (!ff_pend_write || ff_pend_sampled);
	wire			w_issue			= w_pend_ready && !ff_valid;

	always @( posedge clk ) begin
		if( !w_slot_reset_n ) begin
			ff_pending		<= 1'b0;
			ff_pend_sampled	<= 1'b0;
		end
		else if( w_claim ) begin
			ff_pending		<= 1'b1;
			ff_pend_sampled	<= 1'b0;
			ff_pend_write	<= ff_iorq_wr_pre;
			ff_pend_address	<= w_slot_address[2:0];
		end
		else begin
			if( ff_pending && ff_pend_write && !ff_pend_sampled && ff_wr_count == C_WR_SAMPLE ) begin
				ff_pend_data	<= p_slot_data;
				ff_pend_sampled	<= 1'b1;
			end
			if( w_issue ) ff_pending <= 1'b0;
		end
	end

	// --------------------------------------------------------------------
	//	Local bus
	// --------------------------------------------------------------------
	always @( posedge clk ) begin
		if( !w_slot_reset_n ) begin
			ff_valid	<= 1'b0;
			ff_ioreq	<= 1'b0;
			ff_write	<= 1'b1;
		end
		else if( ff_valid ) begin
			if( bus_ready ) ff_valid <= 1'b0;
		end
		else if( w_issue ) begin
			ff_bus_address	<= ff_pend_address;
			ff_bus_data		<= ff_pend_data;
			ff_write		<= ff_pend_write;
			ff_ioreq		<= 1'b1;
			ff_valid		<= 1'b1;
		end
		else if( !w_active && !ff_pending ) begin
			ff_ioreq	<= 1'b0;
			ff_write	<= 1'b1;
		end
	end

	// --------------------------------------------------------------------
	//	WAIT: VDP ports only (base+0..4), until the core has finished the
	//	access. The limit guarantees that a stuck core never freezes the MSX.
	// --------------------------------------------------------------------
	wire			w_done	= ff_ioreq && !ff_valid && !ff_pending &&
							  (ff_write ? bus_vdp_write_done : bus_rdata_en);

	always @( posedge clk ) begin
		if( !w_slot_reset_n || ff_initial_busy ) begin
			ff_wait			<= 1'b0;
			ff_wait_count	<= 12'd0;
		end
		else if( w_claim && w_slot_address[2:0] <= 3'd4 ) begin
			ff_wait			<= 1'b1;
			ff_wait_count	<= 12'd0;
		end
		else if( ff_wait ) begin
			ff_wait_count	<= ff_wait_count + 12'd1;
			if( w_done || ff_wait_count == WAIT_LIMIT ) ff_wait <= 1'b0;
		end
	end

	// --------------------------------------------------------------------
	//	Monitor. The byte is taken from a short history, about 45ns before the
	//	end of /RD, because the internal VDP releases the bus right after it.
	// --------------------------------------------------------------------
	reg		[7:0]	ff_hist0, ff_hist1, ff_hist2, ff_hist3, ff_hist4, ff_hist5, ff_hist6;
	reg				ff_rd_n_d		= 1'b1;
	reg				ff_st_cycle		= 1'b0;
	reg				ff_mon_valid	= 1'b0;
	reg		[7:0]	ff_mon_data		= 8'd0;
	reg		[3:0]	ff_inta_count	= 4'd0;
	reg				ff_mon_inta		= 1'b0;

	always @( posedge clk ) begin
		ff_hist0 <= p_slot_data;
		ff_hist1 <= ff_hist0;
		ff_hist2 <= ff_hist1;
		ff_hist3 <= ff_hist2;
		ff_hist4 <= ff_hist3;
		ff_hist5 <= ff_hist4;
		ff_hist6 <= ff_hist5;
		ff_rd_n_d		<= w_slot_rd_n;
		ff_mon_valid	<= 1'b0;
		if( !w_slot_reset_n ) begin
			ff_st_cycle	<= 1'b0;
		end
		else if( w_claim ) begin
			ff_st_cycle	<= ff_iorq_rd_pre && w_slot_address[2:0] == 3'd1;
		end
		else if( w_slot_rd_n && !ff_rd_n_d ) begin
			ff_mon_valid	<= ff_st_cycle;
			ff_mon_data		<= ff_hist6;
			ff_st_cycle		<= 1'b0;
		end
	end

	//	/IORQ low with /RD and /WR high for 8 clocks: only the acknowledge does that.
	always @( posedge clk ) begin
		ff_mon_inta <= 1'b0;
		if( !w_slot_reset_n || ff_state != 3'd0 || w_slot_ioreq_n || !w_slot_rd_n || !w_slot_wr_n ) begin
			ff_inta_count <= 4'd0;
		end
		else if( ff_inta_count != 4'd9 ) begin
			ff_inta_count	<= ff_inta_count + 4'd1;
			ff_mon_inta		<= (ff_inta_count == 4'd8);
		end
	end

	assign mon_inta		= ff_mon_inta;
	assign mon_st_valid	= ff_mon_valid;
	assign mon_st_data	= ff_mon_data;

	assign p_slot_wait	= ff_wait;
	assign bus_ioreq	= ff_ioreq;
	assign bus_address	= ff_bus_address;
	assign bus_wdata	= ff_bus_data;
	assign bus_write	= ff_write;
	assign bus_valid	= ff_valid;
endmodule

// Two equal consecutive samples are required (from Trinity / wtall).
module wt_sig_input (
	input	clk,
	input	in,
	input	ena,
	output	out
) /* synthesis syn_preserve=1 */;
	reg ff_out = 1'b1;
	reg ff_pre = 1'b1;
	assign out = ff_out;
	always @( posedge clk ) begin
		if( ena ) begin
			if( ff_pre == in ) ff_out <= ff_pre;
			ff_pre <= in;
		end
	end
endmodule
