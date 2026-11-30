# Game Bub - Capcom CPS-1.5 Core

Capcom Play System 1.5 (CPS-1.5 / QSound) FPGA arcade core ported from [JOTEGO's jtcores](https://github.com/jotego/jtcores) for the **Game Bub** handheld (`gamebub_rev4`).

## Features
- Based on `jtcps15_game` with full **QSound (`jtdsp16`)** stereo audio support
- **Kabuki** Z80 decryption support (`jtframe_kabuki`)
- Native 59.64 Hz refresh rate

## Installation
1. Download `yank.CPS15-v1.0.0.zip` from [Releases](https://github.com/yankaihero/gamebub-cps15/releases).
2. Extract the `yank.CPS15` folder into `cores/` on your Game Bub SD card.
3. Place CPS-1.5 `.rom` files (with 64-byte header) in your ROM directory and launch.

## Build
Run `./build_bitstream.sh` in the repository root.

## Credits
- Core HDL: [JOTEGO (jtcores / jtdsp16)](https://github.com/jotego/jtcores)
- Game Bub Port: [yankaihero](https://github.com/yankaihero)
