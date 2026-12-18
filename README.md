# 河谷纪元：空桥 · Valley Era: Airbridge

**[下载 Windows x64 版](https://github.com/loaff123/valley-era-airbridge/releases/download/v0.4.0/Valley-Era-Airbridge-v0.4.0-Windows-x64.zip)**　·　[itch.io](https://roguevariable.itch.io/valley-era-airbridge)　·　[玩家操作指南](Play-Airbridge-Godot/玩家操作指南.txt)　·　[发行说明](https://github.com/loaff123/valley-era-airbridge/releases/tag/v0.4.0)

![空投抵达河谷，货箱正落向两岸的街区](screenshots/airdrop.png)

**19:00，公灶落闸。19:30，陈铁生才赶回东站。** 家里人都在上班，谁也没能替他领饭。

明天，你会给公灶增开夜窗，恢复客运电车，还是先修好断桥，让环线车把饭捎回来？

《河谷纪元：空桥》是一款简体中文单人城市生存经营游戏。地震切断了铁路，你有 14 天时间，让四个街区的 2,400 名居民吃上饭、熬过暴雪，并在第 14 天 19:00 前打通东岭隧道。

*The canteen closes at seven. Chen gets home at seven thirty. What would you change tomorrow?* Manage work shifts, food deliveries and heating for 600 households while you race to reopen a railway. **Windows x64 · Simplified Chinese only.**

## 先过好第一天

完整解压上方的 Windows 发行包。双击 `Play-Airbridge-Godot.cmd` 以 1600×900 窗口启动，也可进入 `Play-Airbridge-Godot` 文件夹直接运行 `AirbridgeGodot.exe`。无需安装编辑器。此版本未签名，使用 Godot Forward+，请使用支持 Vulkan 的显卡和驱动。

| 时间 | 可以做的事 |
| --- | --- |
| 07:00 | 选择「新的一局 → 标准调度」。先保持暂停，用 **V** 找出晚餐缺口，用 **L** 比较法令对四区的影响。 |
| 12:00 前 | 按 **M** 决定空投的五格物资。用 **P** 给桥梁派工，再按 **R** 看配送队还剩多少人。 |
| 19:00 | 按 **F** 快进到晚饭。点开晚报的详细诊断，再点家庭黄点，看看谁没赶上这顿饭。 |

**空格** 暂停或继续，**F1** 打开指南。通过标准调度或严苛寒冬后可以继续经营，也可以直接选择无尽沙盒。

| 比较法令的影响 | 回访错过晚饭的陈家 |
| --- | --- |
| ![法典与四个街区的预估变化](screenshots/laws.png) | ![陈铁生的到达时间和公灶落闸时间](screenshots/chen.png) |

## 从源码运行

1. 下载或克隆本仓库，用 **Godot 4.7.2 stable** 导入 [airbridge-godot/project.godot](airbridge-godot/project.godot)。
2. 等待首次资源导入完成，按 **F5** 运行。全新工作区第一次导入时，编辑器可能会在生成字体缓存前提示找不到 `NotoSansSC.ttf`。等待导入结束后重新打开工程即可。此提示与 Windows 发行包无关。
3. 需要自行导出时，安装同版本的标准导出模板，使用 **Windows Desktop** 预设。仓库中已包含可用模型、音频与字体。只有重新生成资源才需要相应的制作工具。

[构建与测试命令](airbridge-godot/README.md) · [架构](airbridge-godot/docs/ARCHITECTURE.md) · [模拟接口](airbridge-godot/docs/M1_SIM_API.md) · [设计文档](airbridge-godot/docs/GDD.md) · [美术与音频设计](airbridge-godot/docs/ART_AUDIO_BIBLE.md)

## 制作与权利声明

开发过程中使用了生成式 AI 协助编写程序、叙事文本和资产生成脚本。模型由 Blender 脚本构建，家庭版画由代码绘制，配乐和音效由脚本合成。

本项目公开源工程供查阅，保留原有权利声明。游戏自制内容未另授第三方独立复用许可。Godot、第三方组件和 Noto Sans SC 各自适用随附许可，详见[资产与许可清单](airbridge-godot/docs/ASSETS_AND_LICENSES.md)及[许可原文](Play-Airbridge-Godot/LICENSES/)。

The source project is available for inspection. No separate reuse license is granted for the original game content. Third-party components retain their respective licenses.

