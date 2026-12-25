// Y/C encoder test: feeds solid colour lines and dumps the chroma samples for check.py.
`timescale 1ns/1ps
module tb;
    reg clk = 0; always #5 clk = ~clk;
    reg [39:0] inc; reg pal; reg [26:0] burst;
    reg hs = 0; reg [23:0] din = 0;
    wire [23:0] dout;
    yc_out_legacy dut (.clk(clk), .PHASE_INC(inc), .PAL_EN(pal), .COLORBURST_RANGE(burst), .CHRADD(5'd0), .CHRMUL(5'd0), .MULFLAG(1'b0),
        .hsync(hs), .vsync(1'b0), .csync(~hs), .din(din), .dout(dout), .hsync_o(), .vsync_o(), .csync_o());

    integer f, n = 0, line, i, col, hsw, len, p;
    reg [23:0] colors [0:5];
    initial begin
        colors[0] = 24'hFF0000; colors[1] = 24'h00FF00; colors[2] = 24'h0000FF;
        colors[3] = 24'hFFFF00; colors[4] = 24'h00FFFF; colors[5] = 24'hFF00FF;
        if (!$value$plusargs("inc=%d", inc) || !$value$plusargs("pal=%d", p) || !$value$plusargs("burst=%d", burst) ||
            !$value$plusargs("hsw=%d", hsw) || !$value$plusargs("len=%d", len)) $fatal(1, "plusargs");
        pal = p[0];
        f = $fopen("c.txt", "w");
        for (line = 0; line < 24; line++) begin
            for (i = 0; i < len; i++) begin
                @(negedge clk);
                hs = i < hsw;
                din = (i >= 700 && i < 3000) ? colors[(line / 2) % 6] : 24'd0;
                @(posedge clk); #1;
                $fwrite(f, "%0d %0d %0d %0d\n", line, i, n, dout[23:16]);
                n++;
            end
        end
        $fclose(f);
        $finish;
    end
endmodule
