# SNK Alpha Mission / ASO for Analogue Pocket (with Analogizer support)

![Alpha Mission / ASO](docs/alphamission_banner.png)

openFPGA core **RndMnkIII.alphamission_Analogizer** for the Analogue Pocket, version 1.4, with support for the Analogizer adapter by @RndMnkIII: analog video to CRT TVs and monitors, and SNAC controllers.

Follow core updates and news on Twitter: [@RndMnkIII](https://twitter.com/RndMnkIII). This project is a hobby, but it requires investing in arcade game boards and specific tools, so any donation is welcome: [ko-fi.com/rndmnkiii](https://ko-fi.com/rndmnkiii).

## What is new in 1.4

* Two players: the second pad also plays the turn of player 2.
* The **SNAC pads** menu option is gone: players are assigned only in `analogizer.bin`.

## What is new in 1.3

* Screen rotation also in Y/C (NTSC and PAL), as 480i.
* **Rotated filter** option: Sharp or Smooth.
* Y/C: colour burst with standard position and length, and the game clock locked to the colour subcarrier (see [Analogizer.md](Analogizer.md#7-game-speed-and-the-analog-output)).

## What is new in 1.2
* Analogizer layer v1.4, configured with `analogizer.bin`: more SNAC controllers (PSX, N64, PS/2 keyboard, besides DB15, NES, SNES and PC Engine).
* 90 degree rotation of the analog output: RGBS 480i, YPbPr 480i or 480p, and VGA 640x480.
* **Game speed** option. The default is now NTSC 59.94 Hz; 1.1 always ran at the board's 61.47 Hz.
* The button names in the Pocket menu now match what each button does.

## The games
*ASO: Armored Scrum Object* is a vertical scrolling shooter developed by SNK in 1985, released outside Japan as *Alpha Mission*. The ship collects parts of an armor and can put it on when enough energy is stored. *Arian Mission* is a related set.

Supported sets: ASO - Armored Scrum Object, Alpha Mission and Arian Mission.

## Installation
1. Download `analogizer-alphamission-pocket-v<version>.zip` from [Releases](https://github.com/RndMnkIII/Analogizer-Pocket-Alpha-Mission/releases). Development builds are the `analogizer-alphamission-pocket` artifact of each run in the Actions tab.
2. **Coming from 1.1:** delete `Presets/RndMnkIII.alphamission_Analogizer` from the SD card. The old presets still list menu entries that no longer exist.
3. Unzip onto the root of the SD card.
4. Add your own ROMs. No ROMs are distributed. Build `aso.rom`, `alphamis.rom` and `arian.rom` from your MAME sets with the `.mra` files in `Assets/alphamission/mra/`, and copy them to `Assets/alphamission/common/`.
5. Configure the Analogizer with **[Analogizer Toolbox](https://github.com/RndMnkIII/AnalogizerToolbox)**, the recommended method: it writes `Assets/analogizer/common/analogizer.bin`, which this core reads at start-up. See [Analogizer.md](Analogizer.md).

**Remove any game cartridge from the Pocket:** the core drives the cartridge port for the Analogizer.

## Controls
| Action | Pocket / Dock pad | Keyboard P1 | Keyboard P2 |
|---|---|---|---|
| Move | D-pad | Arrows | R, F, D, G (up, down, left, right) |
| Fire | A | Left Ctrl | A |
| Missile | B | Left Alt | S |
| Armor | X | Space | Q |
| Start | Start | 1 | 2 |
| Start player 2 (from the player 1 pad) | L | — | — |
| Coin | Select | 5 | 6 |

The keyboard is a PS/2 keyboard on the Analogizer SNAC port. The buttons of each SNAC controller are in [Analogizer.md](Analogizer.md#8-snac-controllers).

## Core menu
* **Reset Core**.
* **Screen Rotation**: rotation of the Pocket screen and Dock picture (openFPGA scaler).
* **Game speed**: NTSC 59.94 Hz (default) or native 61.47 Hz. Changing it restarts the game. The native rate is slightly above the range documented by Analogue (about 47 to 61 Hz), and its analog output is not strictly NTSC.
* **Analog rotate**: Off, 90 CW or 90 CCW. Affects the Analogizer output only.
* **Rotated YPbPr**: 480i or 480p.
* **Rotated filter**: Sharp (default) or Smooth.
* The players of the SNAC controllers are assigned only in `analogizer.bin`.

The DIP switches of the board are fixed.

## Analogizer
Video modes, screen rotation and SNAC controllers are explained in **[Analogizer.md](Analogizer.md)**. In short:

* Without rotation (native picture): RGBS, RGsB, YPbPr, Y/C (NTSC and PAL) at 15 kHz, and the SVGA scandoubler (31 kHz, scanlines or HQ2x).
* With rotation (picture upright on a horizontal screen): RGBS 480i, YPbPr 480i or 480p, Y/C 480i, and SVGA 640x480.
* Controllers (two players at most): DB15, NES, SNES, PC Engine, PSX, N64 and PS/2 keyboard.

![Video modes and screen rotation](docs/pocket_video_modes.png)

## Repository layout
| Path | Contents |
|---|---|
| `rtl/`, `modules/` | The arcade hardware: SNK "Triple Z80" board, T80 and JTOPL. |
| `target/pocket/` | Pocket top level, PLL, game speed, rotation and keyboard. |
| `analogizer/` | Analogizer layer. |
| `platform/pocket/` | OpenGateware framework for the Pocket. |
| `projects/` | Quartus project (`alphamission_pocket`). |
| `dist/` | SD card files. |
| `tools/`, `sim/` | Packaging and CI helpers; Verilator tests of the 1.2 modules. |

## Building
GitHub Actions (`.github/workflows/build.yml`) runs on pushes to `main` and `analogizer-*` and on pull requests:
1. Verilator tests: rotation frame buffer and video timing, PS/2 keyboard, game speed and Y/C colour.
2. Quartus 21.1 compile, with reports of resources, PLL and timing.
3. Packaging of the SD card ZIP from `dist/`, with the bit-reversed bitstream.

To build locally, compile `projects/alphamission_pocket.qpf` with Quartus Prime Lite 21.1.

## Authorship
The recreation of the Alpha Mission arcade hardware and its first Pocket port are the work of **@RndMnkIII** (Francisco Javier Fuentes Moreno). The 1.2 and 1.3 changes to the Pocket and Analogizer adaptation were developed by **Claude** (Anthropic's AI model), under the direction of @RndMnkIII. The Analogizer adapter and its original modules are the work of @RndMnkIII.

## Third party
* Analogue Pocket Framework (APF) by Analogue.
* OpenGateware framework by Marcus Andrade ([@marcusjordan](https://twitter.com/marcusjordan)) and contributors.
* Analogizer modules: their authors are credited in the header of each file.
* T80 core by Daniel Wallner ([opencores.org](https://opencores.org/projects/t80)).
* JTOPL by Jose Tejada, @topapate ([github.com/jotego/jtopl](https://github.com/jotego/jtopl)).
* 7400 TTL library based on Tim Rudy's work ([ice-chips-verilog](https://github.com/TimRudy/ice-chips-verilog)).
* PLL reconfiguration modules (`target/pocket/pll_cfg`) from the MiSTer framework.

Thanks also to Adam Gastineau, @caiusarcade, @topapate, @FCochise, @alanswx and all the Ko-fi supporters who backed the original port.

## Legal
ASO - Armored Scrum Object, Alpha Mission and Arian Mission © SNK. All rights reserved. This project is not affiliated with or endorsed by SNK.

## License
GPL-3.0, see [LICENSE](LICENSE). Some framework files carry their own license in their header.
