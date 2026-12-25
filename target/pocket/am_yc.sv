// SPDX-License-Identifier: GPL-3.0-or-later
// Alpha Mission for Analogue Pocket - Y/C encoder settings for the clock in use
// Author: @RndMnkIII
//
// The colour subcarrier is made by a 40 bit phase accumulator on clk_sys, and the
// PLL moves clk_sys (am_speed), so every clock needs its own increment and its own
// burst window:
//   speed  clk_sys MHz  frame Hz  used for                  subcarrier cycles per line
//   0      52.263896    59.94     NTSC speed, rotated Y/C   227.5 (NTSC, 480i lines)
//   1      53.600000    61.47     native game speed         222.3 (NTSC, not standard)
//   2      52.363636    60.05     Y/C NTSC, not rotated     227.5 (locked to the line)
//   3      52.369417    60.06     Y/C PAL, not rotated      281.75 (locked to the line)
// increment = subcarrier / clk_sys * 2^40; locked ones = cycles per line * 2^40 / 3328.
// Burst: NTSC 9 cycles from 5.3 us after the start of the sync pulse, PAL 10 cycles
// from 5.6 us. The encoder counts from the end of the pulse: 256 clocks in the game
// raster, 246 in the rotated 480i one. {start, NTSC end, PAL end}.
`default_nettype none

module am_yc (
    input  wire        clk,
    input  wire [1:0]  speed,            // as am_speed
    input  wire        pal,
    input  wire        rot,              // the rotated raster is encoded
    output reg  [39:0] phase_inc = 40'd0,
    output reg  [26:0] burst = 27'd0
);
    always @(posedge clk) begin
        case ({speed, pal})
        3'b00_0: phase_inc <= 40'd75305366623;
        3'b00_1: phase_inc <= 40'd93273095614;
        3'b01_0: phase_inc <= 40'd73428206146;
        3'b01_1: phase_inc <= 40'd90948047924;
        3'b10_0: phase_inc <= 40'd75161927680;
        3'b10_1: phase_inc <= 40'd93095432389;
        3'b11_0: phase_inc <= 40'd75153631365;
        3'b11_1: phase_inc <= 40'd93085156588;
        endcase
        case ({speed == 2'd1, rot, pal})
        3'b0_0_0: burst <= {7'd21, 10'd152, 10'd0};
        3'b0_0_1: burst <= {7'd37, 10'd0,   10'd154};
        3'b0_1_0: burst <= {7'd31, 10'd162, 10'd0};
        3'b0_1_1: burst <= {7'd47, 10'd0,   10'd164};
        3'b1_0_0: burst <= {7'd28, 10'd162, 10'd0};
        3'b1_0_1: burst <= {7'd44, 10'd0,   10'd164};
        3'b1_1_0: burst <= {7'd38, 10'd172, 10'd0};
        3'b1_1_1: burst <= {7'd54, 10'd0,   10'd174};
        endcase
    end
endmodule

`default_nettype wire
