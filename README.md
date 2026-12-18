# Valley Era: Airbridge

**English** · [简体中文](README.zh-CN.md)

**[Download for Windows x64](https://github.com/loaff123/valley-era-airbridge/releases/download/v0.4.0/Valley-Era-Airbridge-v0.4.0-Windows-x64.zip)**　·　[Play in your browser](https://roguevariable.itch.io/valley-era-airbridge)　·　[Player guide (Chinese)](Play-Airbridge-Godot/玩家操作指南.txt)　·　[Release notes](https://github.com/loaff123/valley-era-airbridge/releases/tag/v0.4.0)

**The canteen closes at 7 pm. Chen Tiesheng reaches East Station at 7:30.** Everyone else in his family was at work. Nobody could pick up his dinner.

Tomorrow, will you keep the canteen open later, restore passenger trams, or repair the bridge so the loop bus can bring his meal home?

![An airdrop reaches the districts on both sides of the river](screenshots/airdrop.png)

Valley Era: Airbridge is a single-player city survival game. An earthquake has cut the railway. For the next 14 days, keep 600 households across four districts fed and warm through a blizzard. All 2,400 residents depend on you to reopen Dongling Tunnel by 7 pm on the last day.

## Choose a version

**The game is available in Simplified Chinese only.** The browser and Windows editions keep separate saves.

- **Browser.** [Play on itch.io](https://roguevariable.itch.io/valley-era-airbridge). This version uses simplified graphics.
- **Windows x64.** Extract the entire release ZIP. Double-click `Play-Airbridge-Godot.cmd` for a 1600 × 900 window, or run `Play-Airbridge-Godot/AirbridgeGodot.exe` directly. This unsigned build uses Godot Forward+ and requires a Vulkan-capable graphics card and driver. You can play without installing the editor.

## Your first day

| Time | What to try |
| --- | --- |
| 07:00 | Choose **新的一局 → 标准调度** (New Game → Standard). Stay paused. Press **V** to find households at risk of missing dinner and **L** to compare how each law would affect the four districts. |
| Before noon | Press **M** to fill the five airdrop slots, **P** to assign a bridge crew and **R** to check how many people are left to make deliveries. |
| 19:00 | Press **F** to fast-forward to dinner. Open the detailed evening report and select a yellow household marker to see who missed the meal and why. |

Press **Space** to pause or resume and **F1** to open the guide. You can keep managing the valley after finishing Standard (标准调度) or Harsh Winter (严苛寒冬), or start directly in Endless Sandbox (无尽沙盒).

| Compare laws | Check on the Chens |
| --- | --- |
| ![Projected effects across four districts](screenshots/laws.png) | ![Chen’s arrival and the canteen closing time](screenshots/chen.png) |

## Run from source

1. Clone or download this repository. In **Godot 4.7.2 stable**, import [airbridge-godot/project.godot](airbridge-godot/project.godot).
2. Wait for the first import to finish and press **F5**. A fresh checkout may show a missing `NotoSansSC.ttf` warning while Godot builds its font cache. If that happens, reopen the project after the import finishes. The warning does not affect the Windows release.
3. To export your own Windows build, install the matching standard export templates and select **Windows Desktop**. The repository includes the models, audio and fonts. You only need the asset creation tools if you plan to regenerate those files.

[Build and test](airbridge-godot/README.md) · [Architecture](airbridge-godot/docs/ARCHITECTURE.md) · [Simulation API](airbridge-godot/docs/M1_SIM_API.md) · [Game design](airbridge-godot/docs/GDD.md) · [Art and audio](airbridge-godot/docs/ART_AUDIO_BIBLE.md)

## Credits and rights

Generative AI assisted with programming, narrative text and asset generation scripts. Blender scripts built the models, code drew the household illustrations, and scripts synthesized the music and sound effects.

The source project is available for inspection. No separate reuse license is granted for the original game content. Third-party components retain their respective licenses. See the [asset and license inventory](airbridge-godot/docs/ASSETS_AND_LICENSES.md) and [license texts](Play-Airbridge-Godot/LICENSES/) for Godot, Noto Sans SC and other third-party components.
