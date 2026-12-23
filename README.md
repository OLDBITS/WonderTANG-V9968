# WonderTANG V9968 (mirror mode at 98h)

Firmware for the **WonderTANG** board (Tang Nano 20K) that shows the picture of the MSX2/MSX2+ main VDP on **HDMI**, redrawn by the **V9968** core.

The board listens to everything the MSX writes to the main VDP ports (98h to 9Ch) and draws the same screen, in sync with the internal VDP. The MSX does not have to be opened or modified, and programs need no changes.

**Current version: R03** · [Bitstream](releases/R03) · [How to flash](docs/FLASHING.md) · [Changelog](CHANGELOG.md)

> **Warning:** educational and experimental project, without warranty. Use it at your own risk.

## Features

- 800x480 DVI picture on the HDMI connector, with scanlines.
- Frame synchronized with the internal VDP of the MSX, without tearing.
- Screen changes applied between two lines, leaving no leftovers at the border of split screens.
- Listen-only bus: the board never answers the MSX and never raises an interrupt.
- The regular MSX monitor keeps working at the same time.

## Requirements

- MSX2 or MSX2+ with its internal VDP at 98h.
- WonderTANG PCB V1.2 with Tang Nano 20K (`GW2AR-LV18QN88C8/I7`).
- TV or monitor that accepts 800x480 DVI on its HDMI input.

## Usage

Flash the bitstream as described in [docs/FLASHING.md](docs/FLASHING.md), insert the board and turn the MSX on. There is nothing to configure.

The **S2** button changes the mode and shows a marker at the top of the screen for 5 seconds. Turning the MSX off and on returns to mode 2.

| Mode | Screen change | Core delay |
|---|---|---|
| **2** (power on) | between lines | about 200 VDP cycles |
| 3 | between lines | none |
| 0 | between lines | about 400 VDP cycles |
| 1 | immediate, as in R02 | none |

In the marker, the first number is the mode and the square next to it is the synchronization state: green or blue, synchronized; yellow, searching; red, the board does not receive the VDP status. The second number counts the picture interruptions in that mode, and the second square shows the best state reached.

## Limits

- **Programs cannot detect the V9968.** The internal VDP answers all reads. V9968 features that depend on reading or detection do not work.
- It does not include the V9990 or the V9968 at 88h. For those, use [WonderTANG Trinity](https://github.com/mgoulartBR/WonderTANG-Trinity).
- **Synchronization is tuned for an MSX with a PAL-M crystal** (59.857 frames per second). It does not lock on an MSX with an NTSC crystal.
- A program that changes the screen in the middle of a line on purpose may lose that effect. In that case, use mode 1.
- The output is DVI, without sound.

## How it works

```
MSX (98h-9Ch) --> slot interface --> V9968 core --> converter --> DVI/HDMI
                  (listen only)  |       ^  |        800x480
                                 v       |  v
                            frame sync --+  SDRAM
```

| Item | Value |
|---|---|
| Core and SDRAM | 86.4 MHz |
| HDMI pixel | 42.624 MHz, 1359 x 524 |
| Serializer | 213.12 MHz |
| Usage (CLS / BSRAM / DSP) | 91% / 79% / 38% |

- **Synchronization:** the board detects the end of the internal VDP frame by watching the interrupt acknowledge and the status read (S#0), and adjusts the length of the core lines.
- **Change between lines:** R#1 (display on), R#2, R#23, R#26 and R#27 are held and take effect only at the end of the line.
- **Bus:** the 8 data pins are input only; `/INT`, `DATA_DIR` and `BUSDIR` are fixed at their idle levels. `/WAIT` is used at power on and during VDP accesses.

## Structure

| Folder | Contents |
|---|---|
| `fpga/src/wt/` | modules of this project: top, slot, clocks, frame sync, marker, pins and timing |
| `fpga/src/hra/` | V9968 core and support modules, with the adaptations marked `WonderTANG` |
| `fpga/build.tcl` | Gowin build |
| `fpga/check_build.py` | checks timing and pins after the build |
| `releases/` | bitstreams of each version and SHA-256 checksums |
| `docs/` | flashing instructions |

## Building

Requires Gowin EDA V1.9.11.03 Education and Python 3. In the `fpga` folder:

```bat
gw_sh.exe build.tcl
python check_build.py impl/pnr
```

The result is `impl/pnr/wt_v9968_mirror.fs`. Flash it only if the script ends with `RESULT: PASSED`. The FPGA is almost full, and a small change in the code can make the timing fail.

## Tests on a real MSX (R03)

MSX2+ with a PAL-M crystal and WonderTANG PCB V1.2.

| Test | Result |
|---|---|
| Cold start | same picture on both screens |
| SCREEN 8, 256 colors | same colors on both screens |
| Aleste 2 | no glitch at the status bar border |
| Space Manbow | steady picture, no glitches |

## Credits

- **Nivardo Cavalcante (OldBitsBR):** mirror version, synchronization and tests.
- **Takayuki Hara (HRA!):** V9968 core, [V9968_Cartridge](https://github.com/hra1129/V9968_Cartridge).
- **Luis Antoniosi and Victor Trucco:** [WonderTANG](https://github.com/lfantoniosi/WonderTANG) board.
- **mgoulartBR:** [WonderTANG Trinity](https://github.com/mgoulartBR/WonderTANG-Trinity), reference for pins, slot and video.
- **Albert Herranz and Shinobu Hashimoto** (slot interface), **Alex Moncks** (Geo3D) and **Shun Osafune** ([hdmi_tx](https://github.com/osafune/hdmi_tx)).

## License

**Non-commercial** use. Each file follows the license in its header; see [LICENSE.md](LICENSE.md).
