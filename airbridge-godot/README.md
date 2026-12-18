# 河谷纪元：空桥 · Valley Era: Airbridge

一款以震后十四天为主线的 3D 河谷生存经营游戏。管理四区 600 户人家的照护、送餐、供暖与复工，抢修南钢桥和东岭隧道。当前构建使用 Godot 4.7.2 stable、Forward+，发行目标为 Windows x64。

## 直接试玩

- [下载并解压 Windows 版](https://github.com/loaff123/valley-era-airbridge/releases/download/v0.4.0/Valley-Era-Airbridge-v0.4.0-Windows-x64.zip)，双击包内的 AirbridgeGodot.exe，或用上一级的 [Play-Airbridge-Godot.cmd](../Play-Airbridge-Godot.cmd) 以 1600×900 居中窗口启动。玩家无需安装编辑器或 Blender。
- 新的一局 → 标准调度。开局暂停，先按 **V** 看晚餐缺口，再按 **L** 预览法令。**M** 打开空投舱单，**P** 安排工程，**F** 快进到晚饭，再按一次可中断。**WASD** 即时平移镜头，**F1** 打开指南。
- 19:00 自动存档。F5 快存至手动档 1，F9 读取。Windows 默认位置为 `%APPDATA%\Godot\app_userdata\河谷纪元：空桥\saves`。项目使用固定用户目录，双语标题不改变 M3 的存档位置。
- [玩家操作指南](../Play-Airbridge-Godot/玩家操作指南.txt) · [架构与扩展](docs/ARCHITECTURE.md) · [模拟接口](docs/M1_SIM_API.md) · [资产与许可](docs/ASSETS_AND_LICENSES.md)

## 打开工程

Godot 项目管理器导入本目录中的 [project.godot](project.godot)，等待资源导入完成后按 F5 运行 [scenes/main.tscn](scenes/main.tscn)。编辑器运行项目时使用 F5，游戏窗口获得焦点后 F5 是快存。最低窗口 1280×720，16:9 等比缩放。

下列 PowerShell 片段使用同一个终端，起始位置为本仓库根目录。其他机器请修改引擎、解释器和导出模板路径。首次运行先导入。

```powershell
$godot = 'godot'
$py = 'python'
$project = (Resolve-Path .\airbridge-godot).Path
$qa = Join-Path $PWD 'qa\airbridge-godot'
$null = New-Item -ItemType Directory -Force -Path $qa
$isolated = '--data-dir=' + (Join-Path $qa 'm3_saves').Replace('\','/')
& $godot --headless --path $project --import
& $godot --editor --path $project
```

## 回归与截图

模拟、分支和导入检查可无头运行。后两项窗口测试需要可见的 Vulkan 桌面。命令按顺序单独运行，检查每条的 `$LASTEXITCODE` 和控制台。仅将测试数据放在 QA 下，E2E 会修改配置、覆盖存档并主动测试备份和删除。实机截图会刷新同名文件。

```powershell
& $godot --headless --path $project --script res://tests/test_simulation.gd -- $isolated --m3-check
& $godot --headless --path $project --script res://tests/verify_m2.gd -- $isolated --m3-check
& $godot --headless --path $project --script res://tests/test_family_art.gd -- $isolated
& $py .\airbridge-godot\tools\generate_audio.py --check
& $godot --path $project --script res://tests/capture_views.gd -- $isolated --m3-check
& $godot --path $project --script res://tests/test_gameplay_e2e.gd -- $isolated
```

- `--m3-check` 将模拟输出定向到 `m3_saves/regression/`，导入结果写入 `m3_import_checks.json`，无 HUD 世界截图写入 `m3_world/`。家庭证据见 `m3_story.json`。音频检查默认刷新 `m2_audio_metrics.json`。
- 三档交互测试固定核对 `qa/airbridge-godot/m3_saves`。输出 `m3_e2e_results.json`、`m3_shots/`。运行期间请勿移动鼠标或更改窗口。只做单档开发回归时可在末尾加 `--quick`，此选项不覆盖全部分辨率。

## 导出 Windows x64

[导出预设](export_presets.cfg) 使用 Godot 4.7.2 的标准 Windows 导出模板。请先在 Godot 中安装对应版本的导出模板。导出会覆盖同名 EXE，先退出运行中的游戏。游戏数据内嵌于 EXE，测试与生产工具不随游戏分发。

```powershell
$release = Join-Path $PWD 'Play-Airbridge-Godot'
$null = New-Item -ItemType Directory -Force -Path $release
$exe = Join-Path $release 'AirbridgeGodot.exe'
& $godot --headless --path $project --export-release "Windows Desktop" $exe
if ($LASTEXITCODE -ne 0) { throw 'Windows export failed' }
& $py .\airbridge-godot\tools\check_release.py
Get-FileHash -Algorithm SHA256 -LiteralPath $exe
```

[包检查](tools/check_release.py) 使用 Python 标准库，核对 PE、PCK 条目、排除清单及导入资源映射。更改资产数量后需同步更新期望清单。每次导出后重新核对摘要。交付时保留 [LICENSES](../Play-Airbridge-Godot/LICENSES/) 与玩家指南，启动脚本和发布目录保持同级。

### 独立程序回归

在可交互的 Windows 桌面下运行。脚本只对刚启动的游戏窗口发送输入，用 `release_saves` 和 `release_profile` 隔离存档及用户缓存。测试切换自动暂停、改舱单、存档、正常退出、重启读回，再保存并比较 SHA-256。请保持窗口前台，不要遮挡。结果见 `m4_windows.json`、`m4_release_*.log` 与 `m4_release_*.png`，再次运行会覆盖原结果。

```powershell
powershell.exe -NoProfile -File .\airbridge-godot\tests\test_windows_release.ps1
# 如需单独启动隔离的试玩进程
& $exe -- --data-dir="$qa\release_saves"
```

## 可选的离线资产再生成

仓库已有成品。下列命令会改写相应资产，只有修改模型、声音或图标源文件时才需要运行。模型生成使用 Blender 5.1.1 内置 Python，声音生成需要 NumPy 与 SciPy。只做音频校验时务必保留上面的 `--check`。

```powershell
& 'blender' -b --factory-startup --python-exit-code 1 -P "$project\tools\generate_assets.py"
& $py "$project\tools\generate_audio.py"
& $godot --headless --path $project --script res://tools/make_icon.gd
& $godot --headless --path $project --import
```
