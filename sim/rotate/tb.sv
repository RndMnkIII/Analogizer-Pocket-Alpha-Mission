// Rotation frame buffer with PSRAM models: pixels and standard video timing
// (480i NTSC with equalising pulses, 480p, VGA 640x480).
`timescale 1ns/1ps
module tb;
    reg clk = 0;
    always #9.567 clk = ~clk;                       // 52.263896 MHz

    // game raster: 416 x 262, 288 x 216 visible, one pixel every 8 clocks
    integer div = 0, gx = 0, gy = 0;
    reg in_ce = 0, in_hs = 0, in_hb = 1, in_vb = 1;
    reg [11:0] in_rgb = 0;
    function automatic [11:0] pat(input integer r, input integer c);   // game pixel (x, y)
        pat = 12'((r * 263 + c * 101 + (r >> 4) * 7) & 'hFFF);
    endfunction

    reg enable = 1, ccw = 0, smooth = 0;
    reg [1:0] mode = 1;
    always @(posedge clk) begin
        div <= (div == 7) ? 0 : div + 1;
        in_ce <= 0;
        if (div == 7) begin
            in_ce <= 1;
            in_hb <= !(gx < 288);
            in_vb <= !(gy < 216);
            in_hs <= gx >= 320 && gx < 352;
            if (gx < 288 && gy < 216) in_rgb <= pat(gx, gy);
            else in_rgb <= 12'h000;
            gx <= (gx == 415) ? 0 : gx + 1;
            if (gx == 415) gy <= (gy == 261) ? 0 : gy + 1;
        end
    end

    wire active, ce, hs, vs, cs, hb, vb;
    wire [11:0] rgb, rgb_b;
    wire [1:0] mix;
    wire [21:16] a0, a1;
    wire [15:0] dq0, dq1;
    wire adv0, ce0, oe0, we0, adv1, ce1, oe1, we1;

    am_rotate dut (.clk(clk), .enable(enable), .ccw(ccw), .mode(mode), .smooth(smooth),
        .in_ce(in_ce), .in_rgb(in_rgb), .in_hs(in_hs), .in_hb(in_hb), .in_vb(in_vb),
        .out_active(active), .out_ce(ce), .out_rgb(rgb), .out_rgb_b(rgb_b), .out_mix(mix), .out_hs(hs), .out_vs(vs), .out_cs(cs),
        .out_hb(hb), .out_vb(vb),
        .cram0_a(a0), .cram0_dq(dq0), .cram0_adv_n(adv0), .cram0_ce_n(ce0), .cram0_oe_n(oe0), .cram0_we_n(we0),
        .cram1_a(a1), .cram1_dq(dq1), .cram1_adv_n(adv1), .cram1_ce_n(ce1), .cram1_oe_n(oe1), .cram1_we_n(we1));

    psram_model m0 (.a(a0), .dq(dq0), .adv_n(adv0), .ce_n(ce0), .oe_n(oe0), .we_n(we0));
    psram_model m1 (.a(a1), .dq(dq1), .adv_n(adv1), .ce_n(ce1), .oe_n(oe1), .we_n(we1));

    reg [7:0] ma = 0, mb = 0;
    reg [1:0] mw = 0;
    wire [7:0] my;
    ikari_mix mixer (.a(ma), .b(mb), .mix(mw), .y(my));

    integer errors = 0, nmsg = 0;
    task fail(input string s, input integer got, input integer want);
        errors = errors + 1; nmsg = nmsg + 1;
        if (nmsg < 20) $display("ERROR mode %0d: %s: got %0d want %0d", mode, s, got, want);
    endtask
    function automatic bit near_(input integer v, input integer w, input integer tol);
        near_ = v >= w - tol && v <= w + tol;
    endfunction

    // --------------------------------------------- sync decoding and pixel check
    integer t = 0, t_fall = 0, t_line = 0;
    reg csn_q = 0, hb_q = 1;
    reg checking = 0;
    integer checked = 0, ox = 0, oy = 0, odd = 0, t_de = 0;
    // sync signal under test: composite sync, or VGA hsync (negative)
    wire syncn = mode == 2 ? hs : cs;
    // recorded pulses
    integer np = 0;
    integer p_t [0:8191];
    integer p_w [0:8191];
    integer vs_t = 0, vs_w = 0, nvs = 0, vs_per = 0;
    reg vsact_q = 0;
    wire vsact = mode == 2 ? !vs : vs;

    always @(posedge clk) begin
        t <= t + 1;
        csn_q <= syncn; hb_q <= hb; vsact_q <= vsact;
        if (csn_q && !syncn) t_fall <= t;
        if (!csn_q && syncn && checking && np < 8192) begin p_t[np] = t_fall; p_w[np] = t - t_fall; np = np + 1; end
        // line reference: sync pulses that start a full line
        if (csn_q && !syncn && t - t_line > (mode == 0 ? 2500 : 1200)) t_line <= t;
        if (vsact && !vsact_q) begin
            vs_per <= t - vs_t; vs_t <= t; nvs <= nvs + 1;
            oy <= 0;
            // 480i: vertical sync in the middle of a line = second (lower) field
            odd <= mode == 0 && near_(t - t_line, 1661, 200);
        end
        if (!vsact && vsact_q) vs_w <= t - vs_t;
        if (hb_q && !hb) begin
            t_de <= t;
            if (checking) begin
                integer w; w = mode == 0 ? 492 : mode == 1 ? 236 : 300;
                if (!near_(t - t_line, w, 3)) fail("DE start after hsync", t - t_line, w);
            end
        end
        if (!hb_q && hb) begin
            oy <= oy + 1;
            if (checking) begin
                integer w; w = mode == 0 ? 688 * 4 : mode == 1 ? 697 * 2 : 664 * 2;
                if (!near_(t - t_de, w, 1)) fail("DE width", t - t_de, w);
                w = mode == 0 ? 688 : mode == 1 ? 697 : 664;
                if (ox != w) fail("pixels per line", ox, w);
            end
        end
        if (hb) ox <= 0;
        else if (ce) begin
            if (active && checking) begin : check
                integer ix, col, row, line, iw, dw, wm; reg [11:0] e, eb;
                iw = mode == 2 ? 374 : 378; dw = mode == 0 ? 688 : mode == 1 ? 697 : 664;
                ix = ox - (dw - iw) / 2;
                line = mode == 0 ? 2 * oy + odd : oy;
                e = 0; eb = 0; wm = 0;
                if (ix >= 0 && ix < iw) begin
                    col = (ix * 216) / iw; row = (line * 3) / 5;
                    e = ccw ? pat(287 - row, col) : pat(row, 215 - col);
                    wm = !smooth ? 0 : (line * 3) % 5 == 3 ? 1 : (line * 3) % 5 == 4 ? 2 : 0;
                    if (wm != 0) eb = ccw ? pat(286 - row, col) : pat(row + 1, 215 - col);
                end
                checked = checked + 1;
                if (rgb !== e) fail("pixel", rgb, e);
                if (mix !== 2'(wm)) fail("filter weight", mix, wm);
                if (wm != 0 && rgb_b !== eb) fail("pixel below", rgb_b, eb);
            end
            ox <= ox + 1;
        end
    end

    // expected 480i pulse train, one frame = 1050 half lines of 1660.83 clocks
    function automatic bit has_pulse(input integer h);
        has_pulse = (h % 525) < 18 || (h % 2) == 0;
    endfunction
    function automatic integer pulse_w(input integer h);
        integer r; r = h % 525;
        pulse_w = r < 6 ? 120 : r < 12 ? 1415 : r < 18 ? 120 : 246;
    endfunction

    task check_sync;
        integer i, j, h, n, d, first, lines;
        begin
            if (mode == 0) begin
                // from some pulse on, the whole train must be the NTSC one starting at half line 0
                n = 0;
                for (first = 0; first < 1100 && !n; first++) begin
                    h = 0; j = first; d = 0;
                    while (j + 1 < np && d == 0) begin
                        i = 1; while (!has_pulse((h + i) % 1050)) i++;
                        if (!near_(p_w[j], pulse_w(h), 2) || !near_(p_t[j+1] - p_t[j], (i * 871936) / 525, 3)) d = 1;
                        else begin h = (h + i) % 1050; j++; end
                    end
                    if (d == 0 && j - first > 1200) n = 1;
                end
                if (!n) fail("480i pulse train does not match NTSC", 0, 1);
            end else begin
                lines = 0;
                for (i = 0; i + 1 < np; i++) begin
                    d = p_t[i+1] - p_t[i];
                    if (!near_(d, 1661, 3)) fail("line period", d, 1661);
                    if (mode == 2) begin if (!near_(p_w[i], 199, 1)) fail("hsync width", p_w[i], 199); end
                    else if (near_(p_w[i], 1537, 2)) lines++;
                    else if (!near_(p_w[i], 123, 1)) fail("sync width", p_w[i], 123);
                end
                if (mode == 1 && (lines < 12 || lines % 6 != 0)) fail("broad pulse lines", lines, 12);
            end
        end
    endtask

    task run(input [1:0] p_mode, input p_ccw, input integer n, input integer want);
        integer e0, c0, v0;
        begin
            checking = 0; mode = p_mode; ccw = p_ccw; v0 = nvs;
            wait (nvs == v0 + 4);
            wait (hb); c0 = checked; e0 = errors; nmsg = 0; np = 0; checking = 1;
            v0 = nvs;
            wait (nvs == v0 + n);
            checking = 0;
            check_sync;
            if (!near_(vs_per, 871936, 2)) fail("field/frame period", vs_per, 871936);
            if (mode == 1 && !near_(vs_w, 6 * 1661, 6)) fail("vsync width", vs_w, 6 * 1661);
            if (mode == 2 && !near_(vs_w, 2 * 1661, 4)) fail("vsync width", vs_w, 2 * 1661);
            if (mode == 0 && !near_(vs_w, 3 * 3322, 6)) fail("vsync width", vs_w, 3 * 3322);
            if (checked - c0 < want) fail("pixels checked", checked - c0, want);
            $display("mode %0d %s %s: %0d pixels, %0d sync pulses, %0d errors", p_mode, p_ccw ? "ccw" : "cw ", smooth ? "smooth" : "sharp ",
                     checked - c0, np, errors - e0);
        end
    endtask

    initial begin
        run(1, 0, 4, 697*480*3);
        run(1, 1, 3, 697*480*2);
        run(2, 0, 3, 664*480*2);
        run(2, 1, 3, 664*480*2);
        run(0, 0, 6, 688*240*4);
        run(0, 1, 6, 688*240*4);
        smooth = 1;
        run(1, 0, 3, 697*480*2);
        run(1, 1, 3, 697*480*2);
        run(2, 0, 3, 664*480*2);
        run(0, 0, 6, 688*240*4);
        run(0, 1, 6, 688*240*4);
        // the filter arithmetic, all inputs
        for (int a = 0; a < 256; a++)
            for (int b = 0; b < 256; b++)
                for (int w = 0; w < 3; w++) begin
                    ma = 8'(a); mb = 8'(b); mw = 2'(w); #1;
                    if (my !== 8'(((3 - w) * a + w * b) / 3)) fail("mix", my, ((3 - w) * a + w * b) / 3);
                end
        enable = 0; repeat (10) @(posedge clk);
        if (active) fail("active while disabled", 1, 0);
        $display("%s", errors ? "FAIL" : "PASS");
        if (errors) $fatal(1);
        $finish;
    end
endmodule

module psram_model (input [21:16] a, inout [15:0] dq, input adv_n, input ce_n, input oe_n, input we_n);
    reg [15:0] mem [0:(1<<17)-1];
    reg [16:0] addr = 0;
    reg [15:0] q = 0;
    reg drive = 0;
    realtime t_ce = 0, t_we = 0;
    assign dq = drive && !oe_n && !ce_n ? q : 16'hZZZZ;
    always @(negedge ce_n) t_ce = $realtime;
    always @(posedge adv_n) if (!ce_n) addr <= {a[16], dq};
    always @(negedge oe_n) if (!ce_n) begin
        drive <= 0;
        #(70.0 - ($realtime - t_ce)) if (!oe_n && !ce_n) begin q <= mem[addr]; drive <= 1; end
    end
    always @(posedge oe_n) drive <= 0;
    always @(negedge we_n) t_we = $realtime;
    always @(posedge we_n) if (!ce_n) begin
        if ($realtime - t_we < 45.0) begin $display("write pulse too short"); $fatal(1); end
        mem[addr] <= dq;
    end
endmodule
