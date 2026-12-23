# Changelog

Each version has a Git tag (`R01`, `R02`, `R03`) with the sources that built it. The bitstreams are in [`releases/`](releases), with their checksums in [`releases/SHA256SUMS`](releases/SHA256SUMS).

## R03 - 2026-12-23

### Fixed
- Leftover pixels at the border of split screens. R#1 (display on), R#2, R#23, R#26 and R#27 now take effect only between two lines.

### Changed
- S2 modes: 2, 3 and 0 switch the screen between lines, each with a different core delay; 1 keeps the R02 behavior. All are synchronized, with scanlines.

### Known limits
- A program that changes the screen in the middle of a line on purpose may lose that effect (use mode 1).
- It does not synchronize on an MSX with an NTSC crystal.

## R02 - 2026-12-23

### Added
- Frame synchronization with the internal VDP of the MSX.
- Scanlines on by default.
- S2 button to change modes, with an on-screen marker for 5 seconds.

### Changed
- 800x480 DVI output, 1359 x 524 pixels at 42.624 MHz.
- Core clock from 85.5 to 86.4 MHz.

### Fixed
- Cuts and tearing caused by the lack of synchronization.
- Flicker caused by the output alternating often between 524 and 525 lines.

### Known limits
- A few leftover pixels at the border of split screens (seen in Aleste 2).
- It does not synchronize on an MSX with an NTSC crystal.

## R01 - 2026-12-22

### Added
- V9968 core adapted to the pins and crystal of the WonderTANG PCB V1.2.
- Mirror mode at 98h: the board listens to ports 98h to 9Ch and never drives the data bus or `/INT`.
- `/WAIT` with a time limit per access.
- Script that checks timing and pins after the build.

### Known limits
- No synchronization with the internal VDP: split screens look cut or show leftovers on HDMI.
