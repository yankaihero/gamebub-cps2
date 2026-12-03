# Game Bub CPS-2 FPGA Core

Capcom Play System 2 (CPS-2) arcade FPGA core ported to **Game Bub (rev 4)**.

## Features

* **Full-Width Display (Zero Clipping)**: Outputs the native `384×224` CPS-2 resolution with centered `384 → 720` horizontal scaling and `2×` integer vertical scaling (`720×448`), fitting cleanly inside the Game Bub rev 4 visible screen area without cutting off HUD elements or coin counters.
* **CRT Scanlines**: Built-in CRT scanline filter (`25%` / `50%` / `75%`) toggleable from the OSD menu. Paired with integer `2×` vertical scaling for sharp, authentic arcade visuals without moiré artifacts.
* **Test Menu Support**: Access the built-in CPS-2 Test Menu directly from the core settings to configure game difficulty, sound, and system options.

## Installation

1. Download the latest release package from [Releases](../../releases).
2. Extract the archive and copy the `yank.CPS2` core files (`*.bit`, `core.json`, `files.json`, `settings.json`) to your Game Bub SD card.
3. Place your converted CPS-2 ROMs in the ROMs folder and launch from the Game Bub menu.

## Changelog

### v1.1.0
* **Display**: Restored full `384×224` native horizontal output and added centered `384 → 720` scaling to eliminate left/right edge clipping on Game Bub rev 4.
* **Video**: Added toggleable CRT scanline effect (`25%` / `50%` / `75%`).
* **Settings**: Added CPS-2 Test Menu support in `settings.json`.

### v1.0.0
* Initial port of the CPS-2 arcade FPGA core to Game Bub rev 4.
