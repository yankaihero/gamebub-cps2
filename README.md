# Capcom CPS-2 FPGA Core for Game Bub (Rev4)

Port of JOTEGO's **JTCPS2** arcade core to the **Game Bub (Rev4)** FPGA handheld, featuring full **dual-chip 64 MiB SDRAM** support for large-capacity CPS-2 titles (24-32 MiB).

## Features

- **Dual-Chip 64 MiB SDRAM (`AW=23`)**: Utilizes both onboard 32 MiB SDRAM chips (`sdram_cs[1:0]`) on Game Bub Rev4 via `addr[22]` chip selection, preventing address wraparound on 16-32 MiB sprite/tilemap ROMs.
- **Cross-Chip Row-Match Protection**: Extends row tracking to 14 bits (`{chip_bit, row[12:0]}`) in `jtframe_sdram64` to avoid false row hits when switching between Chip 0 and Chip 1, with broadcast initialization and refresh across both chips.
- **26-Bit Host ROM Loader**: Expanded host memory unpacker in `cps_gamebub_top.sv` to support up to 64 MiB ROM transfers without 16 MiB wraparound.
- **CPS-2 Decryption & QSound Audio**: Full 20-byte Kabuki/CPS-2 key loading (`JTFRAME_HEADER=64`), 8 MHz pixel clock enable (`JTFRAME_PXLCLK=8`), and stereo QSound audio output.

## Installation 

1. Copy the entire `release/yank.CPS2` folder to `cores/yank.CPS2` on your Game Bub SD card (`CpsCore-gamebub_rev4.bit`, `core.json`, `files.json`, `settings.json`).
2. Place JOTEGO MRA-converted `.rom` files (with 64-byte header + 20-byte decryption key) into your CPS-2 ROM folder on the SD card.
3. Launch the core on Game Bub Rev4 and select a `.rom` file.

## Building from Source

Run `./build_bitstream.sh` in a Linux/WSL2 environment with Xilinx Vivado and Mill installed. Output: `build/CpsCore-gamebub_rev4/CpsCore-gamebub_rev4.bit`.

## Credits & License

- **JTCPS2 / JTFRAME**: Copyright (c) Jose Tejada Gomez (@jotego), licensed under **GPL-3.0-or-later**.
- **Game Bub Hardware Framework**: Game Bub open-source platform interfaces.
