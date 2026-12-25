# Analogizer setup for the Alpha Mission / ASO core

The Analogizer connects to the cartridge port of the Analogue Pocket. It gives the core an analog video output for CRT TVs, PVMs, VGA monitors and scalers, plus a SNAC port for original controllers. This core adds a **90 degree screen rotation** to that output, so the vertical arcade picture can be shown upright on a normal horizontal screen.

Contents:
1. [Requirements](#1-requirements)
2. [analogizer.bin](#2-analogizerbin)
3. [Video modes](#3-video-modes)
4. [Screen rotation](#4-screen-rotation)
5. [Rotated output formats](#5-rotated-output-formats)
6. [SVGA: scandoubler and 640x480 are different modes](#6-svga-scandoubler-and-640x480-are-different-modes)
7. [Game speed and the analog output](#7-game-speed-and-the-analog-output)
8. [SNAC controllers](#8-snac-controllers)
9. [Quick recipes](#9-quick-recipes)

## 1. Requirements
* An Analogizer adapter in the cartridge port. **Remove any game cartridge**: the core drives the port for the Analogizer.
* `analogizer.bin` in `Assets/analogizer/common/` on the SD card.
* The core reads the file when it starts. Without it, the output is RGBS with no SNAC controller.

## 2. analogizer.bin
**The recommended way to make it is [Analogizer Toolbox](https://github.com/RndMnkIII/AnalogizerToolbox)**, a configuration core for the Pocket: run it, pick the options and it writes `Assets/analogizer/common/analogizer.bin`. The file is shared by every Analogizer core. It holds:

| Setting | What it chooses |
|---|---|
| Video mode | One of the modes in [section 3](#3-video-modes). |
| SNAC controller | The type of controller on the SNAC port ([section 8](#8-snac-controllers)). |
| SNAC assignment | Which player each SNAC controller is. The core menu option **SNAC pads** can replace it. |
| Pocket screen blanking | Turns the Pocket screen black while the analog output is used. |

## 3. Video modes
The video mode in `analogizer.bin` sets the signal type. The rotation option ([section 4](#4-screen-rotation)) decides whether the picture is the native one or the rotated one.

| # | Mode | Without rotation | With rotation |
|---|---|---|---|
| 0 | RGBS | 240p, 15 kHz, composite sync | **480i** NTSC, 15 kHz |
| 1 | RGsB (sync on green) | 240p, 15 kHz | not rotated (240p native) |
| 2 | YPbPr (component) | 240p, 15 kHz | **480i or 480p** (menu **Rotated YPbPr**) |
| 3 | Y/C NTSC (S-Video / composite) | 240p, 15 kHz | **480i** NTSC |
| 4 | Y/C PAL (S-Video / composite) | 240p, 15 kHz, PAL colour at 60 Hz | **480i** at 60 Hz with PAL colour |
| 5 | SVGA scandoubler, no scanlines | 31 kHz, 240p lines doubled | **640x480** VESA |
| 6 | SVGA scandoubler, scanlines 25% | 31 kHz, 240p lines doubled | **640x480** VESA, with the scanline setting |
| 7 | SVGA scandoubler, scanlines 50% | 31 kHz, 240p lines doubled | **640x480** VESA, with the scanline setting |
| 8 | SVGA scandoubler, scanlines 75% | 31 kHz, 240p lines doubled | **640x480** VESA, with the scanline setting |
| 9 | SVGA scandoubler, HQ2x | 31 kHz, HQ2x filter | **640x480** VESA, without HQ2x |

**Rotation works in every mode except RGsB (1)**, which always shows the native picture.

PAL colour here is "PAL60": a PAL subcarrier with 60 Hz video. The TV must support it.

## 4. Screen rotation
ASO / Alpha Mission / Arian Mission is a vertical game. The board makes a 288x216 raster that the arcade monitor showed turned on its side. On the analog output there are two ways to view it:

| Core menu, **Analog rotate** | Picture on the screen | Use it with |
|---|---|---|
| **Off** (default) | The native 288x216 picture, lying on its side | A monitor turned 90 degrees (cabinet, "tate") |
| **90 CW** | Turned 90 degrees clockwise, upright | A normal horizontal screen |
| **90 CCW** | Turned 90 degrees counter-clockwise, upright | A normal horizontal screen whose picture needs the other direction |

With rotation on, the picture becomes 216x288 and is scaled by 5/3 to the full height of a 480-line frame. It keeps its 3:4 shape, centred, with black bars at both sides.

The rotation is done with a frame buffer in the two PSRAMs of the Pocket. One holds the frame being written and the other the previous one, and they swap at vertical blank. Because of this, the rotated output shows the game one frame later than the native output.

The menu option **Rotated filter** selects **Sharp** (default, one source row per line) or **Smooth** (vertical blend of the two rows a line covers: less 480i flicker and more even row heights, with a slightly softer picture). It adds no frame of latency.

**Analog rotate** changes only the Analogizer output. The Pocket screen and the Dock keep showing the game with the openFPGA scaler.

## 5. Rotated output formats
When the picture is rotated, the output is no longer the 240p of the arcade board. Each mode uses a standard 480-line format, so TVs, monitors and scalers accept it as a normal signal. With **Game speed** at NTSC 59.94 Hz, one game frame is exactly one NTSC field (480i) or one frame (480p and 640x480).

### RGBS 480i (mode 0)
For 15 kHz CRTs through SCART or a similar RGB input.
* NTSC 480i (SMPTE 170M): 525 lines in two interlaced fields, 15.734 kHz, 59.94 fields per second.
* Composite sync with equalising pulses and serrated vertical sync, and the half-line offset between fields. Many TVs need these to interlace correctly.
* Each field shows every other line of the rotated picture, so the full 480-line picture appears over two fields.

### YPbPr 480i (mode 2, menu **Rotated YPbPr** = 480i, default)
For component inputs that accept 15 kHz: CRT TVs with component input, PVMs and scalers.
* The same NTSC 480i timing as RGBS, with sync on Y.

### YPbPr 480p (mode 2, menu **Rotated YPbPr** = 480p)
For component inputs that accept 31 kHz: most flat TVs, PVMs/BVMs with 31 kHz support, and scalers.
* 480p (CEA-770.2): 525 progressive lines, 31.469 kHz, 59.94 Hz.
* Sync on Y with 6 lines of serrated vertical sync.

### Y/C 480i (modes 3 and 4)
For S-Video or composite inputs.
* The same 525-line interlaced timing as RGBS. In NTSC the subcarrier has 227.5 cycles per line, as the standard asks.

The **Rotated YPbPr** option only matters in YPbPr with rotation on. RGBS and Y/C always use 480i, and SVGA always uses 640x480.

### SVGA 640x480 (modes 5 to 9)
For VGA monitors and scalers with a VGA input.
* VESA 640x480 at 59.94 Hz, 31.469 kHz, with separate negative horizontal and vertical syncs.
* The scanline setting of modes 6 to 8 is still applied to the 480 lines. For a plain picture, use mode 5.
* HQ2x (mode 9) is not used with rotation: the picture is the same as mode 5.

## 6. SVGA: scandoubler and 640x480 are different modes
The SVGA modes produce two different signals, depending on the rotation:

| | SVGA scandoubler (rotation Off) | SVGA 640x480 (rotation on) |
|---|---|---|
| Source picture | The native 288x216, on its side | Rotated 216x288, upright |
| How the 31 kHz signal is made | Each 240p line is drawn twice (line doubling) | The picture is scaled to a standard 640x480 frame from the frame buffer |
| Timing | The 240p timing of the board with doubled line rate (about 31 kHz) | Standard VESA 640x480, 31.469 kHz |
| Scanlines | 25 / 50 / 75 % (modes 6 to 8) | The same setting, applied to the 480 lines |
| HQ2x | Yes (mode 9) | No |
| Frame buffer (PSRAM) | Not used | Used |

The scandoubler keeps the native resolution of the game. 640x480 is a fixed VESA mode for the rotated picture, so it works with VGA monitors that do not accept non-standard 31 kHz signals.

## 7. Game speed and the analog output
The core menu option **Game speed** changes the clock of the whole game board, and the analog output with it:

| Game speed | Frame rate | 15 kHz modes | 31 kHz modes |
|---|---|---|---|
| NTSC 59.94 Hz (default) | 59.94 Hz | 15.734 kHz in 480i | 31.469 kHz |
| Native 61.47 Hz | 61.47 Hz | about 2.5 % faster | about 2.5 % faster |

* At **NTSC 59.94 Hz**, the rotated modes have exact NTSC, CEA-770.2 or VESA timing.
* At **native 61.47 Hz**, the game runs at the speed of the original board. Every frequency rises by about 2.5 %, so the output is no longer strictly NTSC or VESA. Many CRTs accept it, but some monitors and scalers may not. The rate is also slightly above the range documented by Analogue (about 47 to 61 Hz).
* The Y/C subcarrier and colour burst are set for the clock in use.

### Y/C and the game clock
A TV separates colour best when each line holds a standard number of subcarrier cycles. At 59.94 Hz the 240p raster of the board would hold 227.9. So with **Game speed** at NTSC, a Y/C mode and rotation **Off**, the core runs the board a little faster:

| Video mode | Frame rate | Line rate | Subcarrier cycles per line |
|---|---|---|---|
| Y/C NTSC, native picture | 60.05 Hz | 15.734 kHz | 227.5 |
| Y/C PAL, native picture | 60.06 Hz | 15.736 kHz | 281.75 |
| Y/C, rotated | 59.94 Hz | 15.734 kHz | 227.5 (NTSC) |

* The rate applies to the whole game, the Pocket screen and Dock included.
* In Y/C, turning **Analog rotate** on or off therefore changes the clock and restarts the game.
* With **Native 61.47 Hz** the clock is not changed. The subcarrier stays correct, but it is not locked to the lines, so composite shows more colour crawl.
* Changing **Game speed** restarts the game.

## 8. SNAC controllers
At most two players. The controller type comes from `analogizer.bin`; nothing about it is set in the core menu except the player assignment.

| Controller | Players | Fire | Missile | Armor | Start / Coin |
|---|---|---|---|---|---|
| Pocket / Dock pad | 1 or 2 | A | B | X | Start / Select |
| DB15 (arcade stick, normal or fast) | 1 or 2 | A | B | C | Start / Select |
| SNES | 1 or 2 | A | B | X | Start / Select |
| NES | 1 or 2 | A | B | **none** | Start / Select |
| PSX (digital or analog, normal or fast) | 1 or 2 | Circle | Cross | Triangle | Start / Select |
| N64 | 1 or 2 | A | B | C-left | Start / Z |
| PC Engine, 6 buttons | 1 | I | II | III | Run / Select |
| PC Engine, 2 buttons | 1 | I | II | **none** | Run / Select |
| PS/2 keyboard, player 1 | 1 | Left Ctrl | Left Alt | Space | 1 / 5 |
| PS/2 keyboard, player 2 | 1 | A | S | Q | 2 / 6 |

* **Pads without a third button** (NES and 2-button PC Engine) cannot use **Armor**. Use a 6-button pad, another controller type, or the keyboard with the PS/2 adapter.
* **Two players with one pad set**: the cabinet option of the board is upright, so both players take turns on the player 1 controls. L of player 1 (PSX L1, DB15 E, PC Engine V) is also **Start 2**.
* **Player assignment**: as set in `analogizer.bin`, or with the core menu option **SNAC pads**: 1st > P1, 1st > P2, 1>P1 2>P2, or 1>P2 2>P1.
* A player who is assigned a SNAC controller is played with it. A player without one keeps the Pocket controls, or the pad in the Dock.
* **PS/2 keyboard** (the PS/2 SNAC adapter): keyboard keys and pad work at the same time. With NES or SNES, only one pad can be used, on the adapter's pass-through, as player 1.

## 9. Quick recipes
| Display | `analogizer.bin` video mode | Analog rotate | Rotated YPbPr |
|---|---|---|---|
| 15 kHz CRT turned 90 degrees (tate) | RGBS | Off | — |
| 15 kHz CRT, horizontal | RGBS | 90 CW or 90 CCW | — |
| Component, horizontal, 15 kHz | YPbPr | 90 CW or 90 CCW | 480i |
| Component, horizontal, flat TV | YPbPr | 90 CW or 90 CCW | 480p |
| VGA monitor, horizontal | SVGA scandoubler, no scanlines | 90 CW or 90 CCW | — |
| VGA monitor turned 90 degrees | SVGA scandoubler (any scanline option or HQ2x) | Off | — |
| Scaler (OSSC, RetroTINK...) | RGBS or YPbPr | Off, or rotated if the scaler cannot rotate | 480i or 480p |

![Video modes and screen rotation](docs/pocket_video_modes.png)
