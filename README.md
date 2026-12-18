# Valley Era: Airbridge · 河谷纪元：空桥

[English](#english) · [简体中文](#简体中文)

**[Download for Windows x64](https://github.com/loaff123/valley-era-airbridge/releases/download/v0.4.0/Valley-Era-Airbridge-v0.4.0-Windows-x64.zip)**　·　[Play in your browser](https://roguevariable.itch.io/valley-era-airbridge)　·　[Player guide (Chinese)](Play-Airbridge-Godot/玩家操作指南.txt)　·　[Release notes](https://github.com/loaff123/valley-era-airbridge/releases/tag/v0.4.0)

## English

**The canteen closes at 7 pm. Chen Tiesheng reaches East Station at 7:30.** Everyone else in his family was at work. Nobody could pick up his dinner.

Tomorrow, will you keep the canteen open later, restore passenger trams, or repair the bridge so the loop bus can bring his meal home?

![An airdrop reaches the districts on both sides of the river · 空投抵达河谷](screenshots/airdrop.png)

Valley Era: Airbridge is a single-player city survival game. An earthquake has cut the railway. You have 14 days to keep 2,400 people in 600 households fed and warm through a blizzard and reopen Dongling Tunnel by 7 pm on the last day.

### Choose a version

**The game is available in Simplified Chinese only.** The browser and Windows editions keep separate saves.

- **Browser.** [Play on itch.io](https://roguevariable.itch.io/valley-era-airbridge). This version uses simplified graphics.
- **Windows x64.** Extract the entire release ZIP. Double-click `Play-Airbridge-Godot.cmd` for a 1600 × 900 window, or run `Play-Airbridge-Godot/AirbridgeGodot.exe` directly. This unsigned build uses Godot Forward+ and requires a Vulkan-capable graphics card and driver. You can play without installing the editor.

### Your first day

| Time | What to try |
| --- | --- |
| 07:00 | Choose **新的一局 → 标准调度** (New Game → Standard). Stay paused. Press **V** to find households at risk of missing dinner and **L** to compare how each law would affect the four districts. |
| Before noon | Press **M** to fill the five airdrop slots, **P** to assign a bridge crew and **R** to check how many people are left to make deliveries. |
| 19:00 | Press **F** to fast-forward to dinner. Open the detailed evening report and select a yellow household marker to see who missed the meal and why. |

Press **Space** to pause or resume and **F1** to open the guide. You can keep managing the valley after finishing Standard (标准调度) or Harsh Winter (严苛寒冬), or start directly in Endless Sandbox (无尽沙盒).

| Compare laws · 比较法令的影响 | Check on the Chens · 回访错过晚饭的陈家 |
| --- | --- |
| ![Projected effects across four districts · 法典与四个街区的预估变化](screenshots/laws.png) | ![Chen’s arrival and the canteen closing time · 陈铁生的到达时间和公灶落闸时间](screenshots/chen.png) |

### Run from source

1. Clone or download this repository. In **Godot 4.7.2 stable**, import [airbridge-godot/project.godot](airbridge-godot/project.godot).
2. Wait for the first import to finish and press **F5**. A fresh checkout may show a missing `NotoSansSC.ttf` warning while Godot builds its font cache. If that happens, reopen the project after the import finishes. The warning does not affect the Windows release.
3. To export your own Windows build, install the matching standard export templates and select **Windows Desktop**. The repository includes the models, audio and fonts. You only need the asset creation tools if you plan to regenerate those files.

[Build and test](airbridge-godot/README.md) · [Architecture](airbridge-godot/docs/ARCHITECTURE.md) · [Simulation API](airbridge-godot/docs/M1_SIM_API.md) · [Game design](airbridge-godot/docs/GDD.md) · [Art and audio](airbridge-godot/docs/ART_AUDIO_BIBLE.md)

### Credits and rights

Generative AI assisted with programming, narrative text and asset generation scripts. Blender scripts built the models, code drew the household illustrations, and scripts synthesized the music and sound effects.

The source project is available for inspection. No separate reuse license is granted for the original game content. Third-party components retain their respective licenses. See the [asset and license inventory](airbridge-godot/docs/ASSETS_AND_LICENSES.md) and [license texts](Play-Airbridge-Godot/LICENSES/) for Godot, Noto Sans SC and other third-party components.

## 简体中文

**[下载 Windows x64 版](https://github.com/loaff123/valley-era-airbridge/releases/download/v0.4.0/Valley-Era-Airbridge-v0.4.0-Windows-x64.zip)**　·　[在 itch.io 在线游玩](https://roguevariable.itch.io/valley-era-airbridge)　·　[玩家操作指南](Play-Airbridge-Godot/玩家操作指南.txt)　·　[发行说明](https://github.com/loaff123/valley-era-airbridge/releases/tag/v0.4.0)

**游戏仅支持简体中文。** 网页版简化了部分画面，网页版与 Windows 版的存档互不通用。

**19:00，公灶落闸。19:30，陈铁生才赶回东站。** 家里人都在上班，谁也没能替他领饭。

明天，你会给公灶增开夜窗，恢复客运电车，还是先修好断桥，让环线车把饭捎回来？

《河谷纪元：空桥》是一款简体中文单人城市生存经营游戏。地震切断了铁路，你有 14 天时间，让四个街区的 2,400 名居民吃上饭、熬过暴雪，并在第 14 天 19:00 前打通东岭隧道。

### 先过好第一天

完整解压上方的 Windows 发行包。双击 `Play-Airbridge-Godot.cmd` 以 1600×900 窗口启动，也可进入 `Play-Airbridge-Godot` 文件夹直接运行 `AirbridgeGodot.exe`。无需安装编辑器。此版本未签名，使用 Godot Forward+，请使用支持 Vulkan 的显卡和驱动。

| 时间 | 可以做的事 |
| --- | --- |
| 07:00 | 选择「新的一局 → 标准调度」。先保持暂停，用 **V** 找出晚餐缺口，用 **L** 比较法令对四区的影响。 |
| 12:00 前 | 按 **M** 决定空投的五格物资。用 **P** 给桥梁派工，再按 **R** 看配送队还剩多少人。 |
| 19:00 | 按 **F** 快进到晚饭。点开晚报的详细诊断，再点家庭黄点，看看谁没赶上这顿饭。 |

**空格** 暂停或继续，**F1** 打开指南。通过标准调度或严苛寒冬后可以继续经营，也可以直接选择无尽沙盒。

### 从源码运行

1. 下载或克隆本仓库，用 **Godot 4.7.2 stable** 导入 [airbridge-godot/project.godot](airbridge-godot/project.godot)。
2. 等待首次资源导入完成，按 **F5** 运行。全新工作区第一次导入时，编辑器可能会在生成字体缓存前提示找不到 `NotoSansSC.ttf`。等待导入结束后重新打开工程即可。此提示与 Windows 发行包无关。
3. 需要自行导出时，安装同版本的标准导出模板，使用 **Windows Desktop** 预设。仓库中已包含可用模型、音频与字体。只有重新生成资源才需要相应的制作工具。

[构建与测试命令](airbridge-godot/README.md) · [架构](airbridge-godot/docs/ARCHITECTURE.md) · [模拟接口](airbridge-godot/docs/M1_SIM_API.md) · [设计文档](airbridge-godot/docs/GDD.md) · [美术与音频设计](airbridge-godot/docs/ART_AUDIO_BIBLE.md)

### 制作与权利声明

开发过程中使用了生成式 AI 协助编写程序、叙事文本和资产生成脚本。模型由 Blender 脚本构建，家庭版画由代码绘制，配乐和音效由脚本合成。

本项目公开源工程供查阅，保留原有权利声明。游戏自制内容未另授第三方独立复用许可。Godot、第三方组件和 Noto Sans SC 各自适用随附许可，详见[资产与许可清单](airbridge-godot/docs/ASSETS_AND_LICENSES.md)及[许可原文](Play-Airbridge-Godot/LICENSES/)。
