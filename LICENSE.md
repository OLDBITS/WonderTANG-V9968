# Licenses

This repository combines code from several authors. **Each file follows the license in its own header.**

> **Non-commercial use only.** The headers of some V9968 core and slot interface files forbid selling them or using them in a commercial product or activity without prior written permission from the authors. In practice, this restriction applies to the whole project and to the bitstreams (`.fs`).

| Part | Author | License |
|---|---|---|
| `fpga/src/hra/` (V9968 core, SDRAM, HDMI converter) | Takayuki Hara (HRA!) | [MIT in the original project](licenses/HRA_V9968_MIT.txt); several files carry the [non-commercial condition](licenses/MSX_SLOT_NON_COMMERCIAL.txt) in their headers |
| `fpga/src/hra/geo3d/` | Alex Moncks | [MIT](licenses/GEO3D_MIT.txt) |
| `fpga/src/hra/hdmi_tx/` | Shun Osafune / J-7SYSTEM WORKS | [MIT](licenses/HDMI_TX_MIT.txt) |
| `fpga/src/wt/msx_slot_wt_mirror.v` | Takayuki Hara, Shinobu Hashimoto, Albert Herranz; mirror version by Nivardo Cavalcante | [Non-commercial](licenses/MSX_SLOT_NON_COMMERCIAL.txt) |
| `fpga/src/wt/wt_v9968_mirror.v` | Takayuki Hara; mirror version by Nivardo Cavalcante | MIT, in the file header |
| Other files in `fpga/src/wt/`, scripts and documentation | Nivardo Cavalcante | Same conditions as the whole project: non-commercial use, with credit |

Everything is provided "as is", without warranty of any kind.
