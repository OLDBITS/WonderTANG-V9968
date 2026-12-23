# Flashing the WonderTANG

The bitstream goes into the external flash of the Tang Nano 20K and is loaded every time the MSX is turned on. Flashing is reversible: just write another `.fs` file.

## Before you start

1. **Turn the MSX off and remove the WonderTANG from the slot.** Flash it with only the USB-C cable connected to the PC.
2. **Keep the `.fs` file your board uses today**, so you can go back to it.
3. Download `WT_V9968_MIRROR_R03.fs` from [`releases/R03`](../releases/R03).

Tested board: WonderTANG PCB V1.2 with Tang Nano 20K (`GW2AR-LV18QN88C8/I7`). Other revisions have not been tested.

## Check the file (optional)

PowerShell:

```powershell
Get-FileHash .\WT_V9968_MIRROR_R03.fs -Algorithm SHA256
```

Compare the result with [`releases/SHA256SUMS`](../releases/SHA256SUMS).

## Windows, with openFPGALoader

1. Download the [OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build/releases) and extract it to `C:\oss-cad-suite`.
2. Connect the Tang Nano 20K to the PC with the USB-C cable.
3. If it is not detected, open [Zadig](https://zadig.akeo.ie/), check *Options → List All Devices*, select **JTAG Debugger (Interface 0)** and install the **WinUSB** driver. Do not change Interface 1.
4. In the Command Prompt, inside the folder with the `.fs` file:

```bat
call C:\oss-cad-suite\environment.bat
openFPGALoader -b tangnano20k -f --external-flash WT_V9968_MIRROR_R03.fs
```

5. Wait until it reaches 100% without errors, then unplug the USB-C cable.

## Linux, with openFPGALoader

```bash
openFPGALoader -b tangnano20k -f --external-flash WT_V9968_MIRROR_R03.fs
```

## Windows, with Gowin Programmer

This method has not been tested with this version. It uses the Gowin driver instead of the WinUSB driver installed by Zadig: choose only one of them.

1. Open Gowin Programmer and click **Scan Device** (`GW2AR-18C`).
2. Under **Operation**, set *Access Mode* to `External Flash Mode` and *Operation* to `exFlash Erase, Program thru GAO-Bridge`, address `0x000000`.
3. Select the `.fs` file, save and click **Program/Configure**.

## First use

1. With the MSX off, insert the WonderTANG into the slot.
2. Connect the HDMI output of the board to a TV or monitor. The regular MSX monitor keeps working.
3. Turn the MSX on. Both screens should show the same picture.

## If something goes wrong

| Symptom | What to do |
|---|---|
| No HDMI picture, MSX works | Try another TV or monitor: the output is DVI, 800x480 |
| Tearing, with a yellow or red square after pressing S2 | The board did not synchronize; see the limits in the [README](../README.md#limits) |
| The MSX does not start with the cartridge | Turn it off, remove the board and flash the previous `.fs` file |

## Going back to the previous firmware

Repeat the procedure with the old `.fs` file, for example the one from [WonderTANG Trinity](https://github.com/mgoulartBR/WonderTANG-Trinity).
