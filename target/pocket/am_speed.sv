// SPDX-License-Identifier: GPL-3.0-or-later
// Alpha Mission for Analogue Pocket - game speed: PLL reconfiguration
// Author: @RndMnkIII
//
// The PLL is compiled (and timed) at the native 53.6 MHz. All its outputs come from one
// VCO, so writing only the fractional part K of the feedback multiplier moves every clock
// by the same ratio, keeping the 8:1 and phase relations:
//   0 NTSC      52.263896 MHz   59.94 Hz
//   1 native    53.600000 MHz   61.47 Hz, as the original 1.x releases
//   2 Y/C NTSC  52.363636 MHz   60.05 Hz, 227.5 subcarrier cycles per line (am_yc)
//   3 Y/C PAL   52.369417 MHz   60.06 Hz, 281.75 subcarrier cycles per line
// The game is held in reset (busy) while the clocks move.
// K = (12 x core / 74.25 - 8) x 2^32, with M = 8 and VCO = 12 x core (see core_pll.v).
`default_nettype none

module am_speed #(
    parameter [31:0] K_NATIVE = 32'd0,
    parameter [31:0] K_NTSC   = 32'd0,
    parameter [31:0] K_YC_NTSC = 32'd0,
    parameter [31:0] K_YC_PAL = 32'd0,
    parameter integer STABLE  = 4096,            // clk cycles a request must hold
    parameter integer SETTLE  = 200_000          // clk cycles locked before releasing (2.7 ms)
)(
    input  wire        clk,                      // 74.25 MHz, not from this PLL
    input  wire        locked,                   // synchronised to clk
    input  wire [1:0]  want,
    output reg  [1:0]  speed = 2'd1,             // speed the PLL is set to
    output wire        busy,

    output wire        mgmt_reset,
    output reg         mgmt_write = 1'b0,
    output reg  [5:0]  mgmt_address = 6'd0,
    output reg  [31:0] mgmt_writedata = 32'd0,
    input  wire        mgmt_waitrequest
);
    localparam [2:0] BOOT = 3'd0, IDLE = 3'd1, MODE = 3'd2, KVAL = 3'd3, START = 3'd4, WAIT = 3'd5;
    reg [2:0]  state = BOOT;
    reg [17:0] cnt = 18'd0;
    reg [7:0]  rst_cnt = 8'd0;

    assign mgmt_reset = !rst_cnt[7];
    assign busy = state != IDLE || want != speed;

    // part of the request comes from the clock being changed: take it once it holds
    reg [1:0]  want_q = 2'd1;
    reg [16:0] held = 17'd0;
    wire       stable = want == want_q && held == STABLE[16:0];
    wire [31:0] k = speed == 2'd0 ? K_NTSC : speed == 2'd1 ? K_NATIVE :
                    speed == 2'd2 ? K_YC_NTSC : K_YC_PAL;

    always @(posedge clk) begin
        want_q <= want;
        if (want != want_q) held <= 17'd0;
        else if (held != STABLE[16:0]) held <= held + 17'd1;
        if (!rst_cnt[7]) rst_cnt <= rst_cnt + 8'd1;
        case (state)
        BOOT: if (rst_cnt[7] && locked) state <= IDLE;

        IDLE: if (want != speed && stable && locked) begin
            speed  <= want;
            state  <= MODE;
        end

        // Avalon writes: held until a cycle without waitrequest
        MODE, KVAL, START: begin
            if (mgmt_write && !mgmt_waitrequest) begin
                mgmt_write <= 1'b0;
                cnt   <= 18'd0;
                state <= state == MODE ? KVAL : state == KVAL ? START : WAIT;
            end else begin
                mgmt_write     <= 1'b1;
                mgmt_address   <= state == MODE ? 6'd0 : state == KVAL ? 6'd7 : 6'd2;
                mgmt_writedata <= state == KVAL ? k : 32'd0;
            end
        end

        WAIT: begin
            if (mgmt_waitrequest || !locked) cnt <= 18'd0;
            else if (cnt == SETTLE[17:0]) state <= IDLE;
            else cnt <= cnt + 18'd1;
        end

        default: state <= IDLE;
        endcase
    end
endmodule

`default_nettype wire
