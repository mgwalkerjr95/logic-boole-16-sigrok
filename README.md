# PulseView and sigrok-cli for the Logic Boole 16

Builds the ready-made downloads for macOS and Linux: [sigrok](https://sigrok.org)'s PulseView and `sigrok-cli`, with the driver
for the [Logic Boole 16](https://github.com/mgwalkerjr95/logic-boole-16) and all protocol decoders.

**[Downloads](https://github.com/mgwalkerjr95/logic-boole-16-sigrok/releases/latest)** and [how to start them](https://github.com/mgwalkerjr95/logic-boole-16/blob/main/docs/sigrok.md#ready-made-downloads).

| File | What it does |
|---|---|
| `versions.sh` | The exact commits everything is built from |
| `build.sh` | Builds the library, the decoders, `sigrok-cli` and PulseView into `prefix/` |
| `macos/bundle.py` | Makes the Mac app |
| `linux/bundle.sh` | Makes the two AppImages |
| `get-firmware.sh` | Fetches the board's firmware at the first start; it is not in the downloads |
| `test.sh` | Checks a finished download, without a board |
| `board-test.sh` | Checks it with a board plugged in |
| `licenses.sh` | Collects the licence texts |

`.github/workflows/build.yml` runs all of it on GitHub's machines. The scripts are under the GNU GPL, version 3 or later, like
the programs they build.
