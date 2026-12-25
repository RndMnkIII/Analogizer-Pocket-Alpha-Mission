// SPDX-License-Identifier: GPL-3.0-or-later
// Alpha Mission for Analogue Pocket - 90 degree rotation for the Analogizer output
// Author: @RndMnkIII
//
// Turns the 288x216 raster into a rotated 480-line one: 216x288 scaled by 5/3 to the full
// height, centred, black at both sides. Every output frame has standard timing:
//   mode 0  480i NTSC (SMPTE 170M): 525 lines in two fields, equalising pulses, serrated
//           vertical sync, half line offset          (RGBS and YPbPr on a 15 kHz CRT)
//   mode 1  480p (CEA-770.2): 525 lines, 6 lines of serrated vertical sync (YPbPr)
//   mode 2  VGA 640x480 (VESA): negative syncs                                (SVGA)
// With clk = 52.263896 MHz the game runs at 60000/1001 = 59.94 Hz and one game frame is one
// NTSC field (480i) or one frame (480p, VGA): 15.734 kHz or 31.469 kHz.
// Frame buffer in the two cellular PSRAMs: one is written with the current frame while
// the other one, holding the previous frame, is read; they swap at vertical blank.
`default_nettype none

module am_rotate (
    input  wire        clk,              // 52.263896 MHz
    input  wire        enable,           // rotate the Analogizer output
    input  wire        ccw,              // 0: 90 clockwise, 1: counter-clockwise
    input  wire [1:0]  mode,             // 0: 480i, 1: 480p, 2: VGA 640x480

    // game raster, one pixel per in_ce
    input  wire        in_ce,
    input  wire [11:0] in_rgb,           // {r4, g4, b4}
    input  wire        in_hs,
    input  wire        in_hb,
    input  wire        in_vb,

    // rotated raster
    output reg         out_active = 1'b0,
    output wire        out_ce,
    output reg  [11:0] out_rgb = 12'd0,
    output reg         out_hs = 1'b0,    // VGA: active low
    output reg         out_vs = 1'b0,    // VGA: active low
    output reg         out_cs = 1'b1,    // composite sync, low = sync
    output reg         out_hb = 1'b1,
    output reg         out_vb = 1'b1,

    // PSRAM 0 and 1
    output wire [21:16] cram0_a,
    inout  wire [15:0]  cram0_dq,
    output wire         cram0_adv_n,
    output wire         cram0_ce_n,
    output wire         cram0_oe_n,
    output wire         cram0_we_n,
    output wire [21:16] cram1_a,
    inout  wire [15:0]  cram1_dq,
    output wire         cram1_adv_n,
    output wire         cram1_ce_n,
    output wire         cram1_oe_n,
    output wire         cram1_we_n
);
    // ------------------------------------------------------------- game raster
    reg        hb_q = 1'b1, vb_q = 1'b1, hs_q = 1'b0;
    reg [8:0]  x = 9'd0;                 // 0..287
    reg [7:0]  y = 8'd0;                 // 0..215
    reg        line_had_video = 1'b0;
    wire       hs_rise = in_hs & ~hs_q;
    wire       vb_rise = in_vb & ~vb_q;
    wire       pix = in_ce & ~in_hb & ~in_vb;

    reg        ccw_q = 1'b0;           // orientation of the frame being written
    reg        wr_start = 1'b0;
    reg [16:0] wr_addr;
    reg [11:0] wr_data;

    always @(posedge clk) begin
        hs_q <= in_hs;
        vb_q <= in_vb;
        wr_start <= 1'b0;
        if (in_ce) begin
            hb_q <= in_hb;
            if (in_hb & ~hb_q) begin
                x <= 9'd0;
                if (line_had_video) y <= y + 8'd1;
                line_had_video <= 1'b0;
            end
        end
        if (in_vb) y <= 8'd0;
        if (pix) begin
            x <= x + 9'd1;
            line_had_video <= 1'b1;
            // rotated picture: 216 wide, 288 high, address {row, column}
            wr_addr  <= ccw_q ? {9'd287 - x, y} : {x, 8'd215 - y};
            wr_data  <= in_rgb;
            wr_start <= enable && x < 9'd288 && y < 8'd216;
        end
    end

    // --------------------------------------------------------------- timing
    reg        vb_pend = 1'b0;
    wire       frame_start = hs_rise & vb_pend;      // first game HS of the vertical blank

    reg [20:0] fcnt = 21'd0;             // clocks since the last frame start
    reg [20:0] flen = 21'd871936;        // clocks per game frame (262 lines of 3328)

    // 525 ticks per game frame, spread evenly: half lines (480i) or lines
    reg [20:0] nco = 21'd0;
    reg [9:0]  tick = 10'd0;             // tick inside the frame
    reg [10:0] hf = 11'd0;               // 480i: half line 0..1049; else the line 0..524
    reg        field = 1'b0;             // 480i: 1 = second field (vsync mid line)
    wire       step = !frame_start && nco + 21'd525 >= flen && tick != 10'd524;

    reg [12:0] tcnt = 13'd0;             // clocks inside the tick
    reg [12:0] cnt = 13'd0;              // clocks inside the output line
    reg [9:0]  vline = 10'd0;            // line since the frame (interlaced: full frame) start
    reg        new_line = 1'b0;
    reg        wbank = 1'b0;
    reg [1:0]  frames = 2'd0;
    reg [1:0]  mode_q = 2'd1;

    wire       il_q = mode_q == 2'd0;
    wire       vga = mode_q == 2'd2;
    wire       changed = ccw != ccw_q || mode != mode_q;

    assign out_ce = il_q ? cnt[1:0] == 2'd3 : cnt[0];
    wire [10:0] h = il_q ? {1'b0, cnt[11:2]} : cnt[11:1];

    always @(posedge clk) begin
        new_line <= 1'b0;
        if (vb_rise) vb_pend <= 1'b1;

        fcnt <= frame_start ? 21'd0 : fcnt + 21'd1;
        if (frame_start) flen <= fcnt + 21'd1;

        nco  <= frame_start ? 21'd0 : (nco + 21'd525 >= flen) ? nco + 21'd525 - flen : nco + 21'd525;
        cnt  <= cnt + 13'd1;
        tcnt <= tcnt + 13'd1;

        if (frame_start) begin                        // new output frame or field
            vb_pend <= 1'b0;
            wbank   <= ~wbank;
            ccw_q   <= ccw;
            mode_q  <= mode;
            tick    <= 10'd0;
            tcnt    <= 13'd0;
            if (!enable || changed) frames <= 2'd0;
            else if (frames != 2'd2) frames <= frames + 2'd1;
            out_active <= enable && frames == 2'd2 && !changed;
            if (mode == 2'd0 && !field) begin         // second field: starts in the middle of a line
                field <= 1'b1; hf <= 11'd525;
            end else begin
                field <= 1'b0; hf <= 11'd0; vline <= 10'd0;
                cnt <= 13'd0; new_line <= 1'b1;
            end
        end else if (step) begin
            tick <= tick + 10'd1;
            tcnt <= 13'd0;
            hf   <= hf + 11'd1;
            if (!il_q || hf[0]) begin                 // a line starts
                cnt <= 13'd0; new_line <= 1'b1;
                vline <= il_q ? 10'((hf + 11'd1) >> 1) : 10'(hf + 11'd1);
            end
        end
        if (!enable) out_active <= 1'b0;
    end

    // ---------------------------------------------------------------- syncs
    // clocks at 52.263896 MHz
    localparam [12:0] I_HS = 13'd246, I_EQ = 13'd120, I_BROAD = 13'd1415;   // 4.7 / 2.3 / 27.1 us
    localparam [12:0] P_HS = 13'd123, P_BROAD = 13'd1537;                   // 2.35 us / line - 2.35 us
    localparam [12:0] V_HS = 13'd199;                                       // 96 VGA pixels

    wire [10:0] hfield = hf >= 11'd525 ? hf - 11'd525 : hf;   // half line inside the field
    wire        i_broad = hfield >= 11'd6 && hfield < 11'd12;
    wire        p_vsync = hf >= 11'd6 && hf < 11'd12;
    wire        i_low = hfield < 11'd18 ? tcnt < (i_broad ? I_BROAD : I_EQ)
                                        : !hf[0] && cnt < I_HS;
    wire        p_low = cnt < (p_vsync ? P_BROAD : P_HS);

    always @(posedge clk) begin
        out_cs <= ~(il_q ? i_low : p_low);
        case (mode_q)
        2'd0: begin out_hs <= !hf[0] && cnt < I_HS;  out_vs <= i_broad; end
        2'd1: begin out_hs <= cnt < P_HS;            out_vs <= p_vsync; end
        default: begin out_hs <= ~(cnt < V_HS);      out_vs <= ~(hf < 11'd2); end
        endcase
    end

    // ------------------------------------------------- active picture, ticks of out_ce
    // Data appears two ticks after h: DE from clock 492 (480i), 236 (480p), 300 (VGA).
    wire [10:0] de_h  = il_q ? 11'd121 : vga ? 11'd148 : 11'd116;
    wire [10:0] de_w  = il_q ? 11'd688 : vga ? 11'd664 : 11'd697;        // 52.65 / 25.4 / 26.67 us
    wire [9:0]  img_w = vga ? 10'd374 : 10'd378;                         // 3/4 of the height
    wire [10:0] img_h = il_q ? 11'd276 : vga ? 11'd293 : 11'd275;        // centred in DE

    // first active line: CEA-770.2 line 22 and 285 (480i), 43 (480p), VGA line 36
    wire [9:0] v_first = il_q ? (field ? 10'd284 : 10'd21) : vga ? 10'd35 : 10'd42;
    wire [9:0] v_count = il_q ? 10'd240 : 10'd480;

    // ---------------------------------------------------------- row prefetch
    // Every line shows the row read during the previous one and reads the next one.
    wire       v_active = vline >= v_first && vline < v_first + v_count;
    wire       v_prefetch = vline >= v_first - 10'd1 && vline < v_first + v_count - 10'd1;
    wire       rbank = ~wbank;

    // row = picture line * 3 / 5; an interlaced field has every other picture line
    reg [8:0]  nrow = 9'd0;              // row of the next line
    reg [3:0]  nfrac = 4'd0;
    wire [3:0] fsum = nfrac + (il_q ? 4'd6 : 4'd3);
    wire [1:0] fadv = fsum >= 4'd10 ? 2'd2 : fsum >= 4'd5 ? 2'd1 : 2'd0;
    wire [3:0] frem = fsum - (fadv == 2'd2 ? 4'd10 : fadv == 2'd1 ? 4'd5 : 4'd0);

    reg        fetch = 1'b0;             // reading a row
    reg        fetch_buf = 1'b0;
    reg        show_buf = 1'b1;
    reg [8:0]  fetch_row;
    reg [7:0]  fetch_col;
    reg        rd_kick = 1'b0;

    wire       done0, done1;
    wire [15:0] q0, q1;
    wire       rd_done = rbank ? done1 : done0;
    wire [15:0] rd_q = rbank ? q1 : q0;

    // the next read starts in the cycle the previous one ends: 216 x 7 clocks per row
    wire       rd_more = fetch && rd_done && fetch_col != 8'd215;
    wire       rd_start = rd_kick | rd_more;
    wire [7:0] rd_col = rd_more ? fetch_col + 8'd1 : fetch_col;

    (* ramstyle = "MLAB, no_rw_check" *)   // no free M10K block in this core
    reg [11:0] linebuf [0:511];          // two rows of 256
    reg [7:0]  col = 8'd0;
    reg [11:0] pixel;

    always @(posedge clk) begin
        rd_kick <= 1'b0;
        if (fetch && rd_done) begin
            linebuf[{fetch_buf, fetch_col}] <= rd_q[11:0];
            if (fetch_col == 8'd215) fetch <= 1'b0;
            else fetch_col <= fetch_col + 8'd1;
        end
        if (new_line) begin
            show_buf  <= fetch_buf;
            if (v_prefetch) begin
                fetch <= 1'b1; rd_kick <= 1'b1; fetch_col <= 8'd0;
                fetch_buf <= ~fetch_buf;
                if (vline == v_first - 10'd1) begin   // first line of the picture
                    fetch_row <= 9'd0;                // field 1 starts on picture line 1
                    nrow  <= 9'd0;
                    nfrac <= (il_q && field) ? 4'd3 : 4'd0;
                end else begin
                    fetch_row <= nrow + fadv;
                    nrow  <= nrow + fadv;
                    nfrac <= frem;
                end
            end
        end
        pixel <= linebuf[{show_buf, col}];
    end

    // ---------------------------------------------------------------- output
    reg [9:0] acc = 10'd0;
    reg       img = 1'b0, de = 1'b0;
    wire      img_next = v_active && h >= img_h && h < img_h + img_w;

    always @(posedge clk) begin
        if (out_ce) begin
            // source column for tick h
            if (!img_next || !img) begin col <= 8'd0; acc <= 10'd0; end      // first tick: column 0
            else if (acc >= img_w - 10'd216) begin acc <= acc - (img_w - 10'd216); col <= col + 8'd1; end
            else acc <= acc + 10'd216;
            img <= img_next;
            de  <= v_active && h >= de_h && h < de_h + de_w;
            // one tick later: the pixel is out of the line buffer
            out_rgb <= img ? pixel : 12'd0;
            out_hb  <= ~de;
            out_vb  <= ~de;
        end
    end

    // ----------------------------------------------------------------- PSRAM
    ikari_psram ram0 (
        .clk(clk),
        .start(wbank ? rd_start : wr_start), .write(~wbank),
        .addr(wbank ? {fetch_row, rd_col} : wr_addr), .wdata({4'd0, wr_data}),
        .done(done0), .rdata(q0),
        .a(cram0_a), .dq(cram0_dq), .adv_n(cram0_adv_n), .ce_n(cram0_ce_n), .oe_n(cram0_oe_n), .we_n(cram0_we_n)
    );
    ikari_psram ram1 (
        .clk(clk),
        .start(wbank ? wr_start : rd_start), .write(wbank),
        .addr(wbank ? wr_addr : {fetch_row, rd_col}), .wdata({4'd0, wr_data}),
        .done(done1), .rdata(q1),
        .a(cram1_a), .dq(cram1_dq), .adv_n(cram1_adv_n), .ce_n(cram1_ce_n), .oe_n(cram1_oe_n), .we_n(cram1_we_n)
    );
endmodule

// Cellular PSRAM in asynchronous mode (multiplexed address / data), one 16-bit access.
// At 52.3 MHz: 7 clocks per access (115 ns from address to read data, 70 ns part; 57 ns write pulse).
module ikari_psram (
    input  wire         clk,
    input  wire         start,
    input  wire         write,
    input  wire [16:0]  addr,
    input  wire [15:0]  wdata,
    output reg          done = 1'b0,
    output reg  [15:0]  rdata,

    output reg  [21:16] a = 6'd0,
    inout  wire [15:0]  dq,
    output reg          adv_n = 1'b1,
    output reg          ce_n = 1'b1,
    output reg          oe_n = 1'b1,
    output reg          we_n = 1'b1
);
    reg        dq_oe = 1'b0;
    reg [15:0] dq_out;
    assign dq = dq_oe ? dq_out : 16'hZZZZ;

    reg [2:0] c = 3'd0;
    reg       wr;
    reg [15:0] data;

    always @(posedge clk) begin
        done <= 1'b0;
        if (c != 3'd0) c <= c + 3'd1;
        case (c)
        3'd0: if (start) begin
            wr <= write; data <= wdata;
            a <= {5'd0, addr[16]}; dq_out <= addr[15:0]; dq_oe <= 1'b1;
            ce_n <= 1'b0; adv_n <= 1'b0;
            c <= 3'd1;
        end
        3'd1: adv_n <= 1'b1;                        // address latched
        3'd2: if (wr) begin dq_out <= data; we_n <= 1'b0; end
              else    begin dq_oe <= 1'b0; oe_n <= 1'b0; end
        3'd5: if (wr) we_n <= 1'b1;                 // data latched
        3'd6: begin
            if (!wr) rdata <= dq;
            done <= 1'b1; ce_n <= 1'b1; oe_n <= 1'b1; dq_oe <= 1'b0; c <= 3'd0;
        end
        default: ;
        endcase
    end
endmodule

`default_nettype wire
