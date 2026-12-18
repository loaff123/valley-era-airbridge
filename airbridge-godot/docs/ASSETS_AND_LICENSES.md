# 《河谷纪元：空桥》资产与许可清单

本清单对应 M4 Windows x64 版的工程源文件。模型、程序纹理、着色器、音乐、音效、界面图形和家庭版画均为本项目制作。下表按实际文件和生成脚本列出来源，便于复核与替换。

## 引擎和字体

| 组件 | 来源及本项目用途 | 发布包随附文件 |
|---|---|---|
| Godot 4.7.2 stable | Godot Windows x86_64 导出模板，MIT 许可 | `LICENSES/GODOT-LICENSE.txt` |
| Godot 随附第三方组件 | 作者、组件及各自条款见随附声明 | `LICENSES/GODOT-THIRD-PARTY.txt` |
| Noto Sans SC | 项目提供的 `NotoSansSC.ttf` 和 `NotoSansSC-Medium.ttf`，SIL Open Font License 1.1 | `LICENSES/OFL-NotoSansSC.txt` |

字体位于 [`assets/fonts/`](../assets/fonts/)，源许可为 [OFL.txt](../assets/fonts/OFL.txt)。两个 TTF 的名称表均记载 Adobe 2014–2021、保留字体名 `Source`、版本 `2.004-H2` 和 SIL OFL 1.1。`project.godot` 将第一份设为默认字体，`ui_kit.gd` 用 Medium 及其运行时加粗变体绘制主要文字。

**来源与授权范围**。本次核对的项目资产及脚本中，付费素材、外部模型包、商用采样库、下载图标包和未经授权的第三方美术或音乐引用均未发现。引擎、引擎依赖和字体按各自许可列示。自制内容随本游戏交付，本清单未为这些内容另授第三方独立复用许可。来源核对覆盖本地工程、生成链和元数据，无法替代全球范围的权利检索或作出绝对无侵权保证。

## 28 件模型与程序纹理

模型位于 [`assets/models/`](../assets/models/)。使用 Blender 5.1.1 的 Python 接口 `bpy` 构建几何和材质，导出二进制 glTF。[总入口](../tools/generate_assets.py) 可分别生成 `buildings`、`landmarks`、`transport` 三组。

以下三角形数直接取自各 GLB 中三角形图元的索引数除以 3。每个文件只计一次，合计 **330,654**，不含场景复用、运行时地形和临时附挂件。

### 地标 · [generate_landmarks.py](../tools/generate_landmarks.py)

| 模型 | 用途 | 三角形 |
|---|---|---:|
| `bridge_north.glb` | 北桥，完整钢桁架 | 26,456 |
| `bridge_south_broken.glb` | 南桥，震断残跨 | 27,076 |
| `bridge_south_scaffold.glb` | 南桥，支架、吊臂和吊装跨 | 38,696 |
| `bridge_south_fixed.glb` | 南桥，修复通车 | 27,320 |
| `tunnel_portal_blocked.glb` | 东岭隧道，封堵洞口 | 16,196 |
| `tunnel_portal_open.glb` | 东岭隧道，贯通洞口 | 10,712 |

南桥施工的两个阶段共享一个模型，动画节点为 `CraneJib` 和 `LiftSpan`。隧道施工时在封堵洞口旁叠加工地，三种状态由两个洞口模型和通用工地组成。

### 街区与设施 · [generate_assets.py](../tools/generate_assets.py)

| 模型 | 用途 | 三角形 |
|---|---|---:|
| `canteen_hub.glb` | 街区配餐中心，含铁闸与钟针 | 23,402 |
| `tenement_a.glb` | 红砖居民楼 | 5,164 |
| `tenement_b.glb` | 灰泥居民楼 | 6,388 |
| `airdrop_yard.glb` | 东站空投货场 | 7,184 |
| `bldg_nursery.glb` | 托育所 | 3,996 |
| `bldg_kitchen.glb` | 蒸汽公灶 | 5,564 |
| `bldg_depot.glb` | 车队工棚 | 8,626 |
| `bldg_boiler.glb` | 锅炉供暖站 | 9,174 |
| `bldg_clinic.glb` | 应急诊所 | 3,892 |
| `bldg_greenhouse.glb` | 保温温室 | 10,864 |
| `bldg_salvage.glb` | 建材回收厂 | 3,918 |
| `bldg_coalpit.glb` | 浅层煤窖 | 6,936 |

`texture()` 以 NumPy 生成 512 × 512 纹理。六种基础图案为 `Brick`、`Stone`、`Plaster`、`Oak`、`RoofSlate`、`RoofRed`。28 个 GLB 共含 47 条内嵌图像记录，图像和缓冲区未引用外部 URI。源目录中按模型展开的 47 份 `*_QY_*.png` 按文件 SHA-256 去重后对应六种图案。公灶可动节点为 `Shutter`、`HourHand`、`MinuteHand`。

### 交通与道具 · [generate_transport.py](../tools/generate_transport.py)

| 模型 | 用途 | 三角形 |
|---|---|---:|
| `tram_car.glb` | 红白有轨电车 | 13,024 |
| `supply_truck.glb` | 帆布货车 | 9,430 |
| `cargo_plane.glb` | 双发运输机，左右螺旋桨分离 | 6,528 |
| `parachute_crate.glb` | 条纹降落伞、悬索与木箱 | 6,588 |
| `rescue_train.glb` | 救援机车与车厢 | 34,368 |
| `citizen_figure.glb` | 冬装居民，左右腿分离 | 3,288 |
| `street_lamp.glb` | 铸铁路灯 | 1,408 |
| `pine_tree.glb` | 冷杉 | 1,276 |
| `birch_tree.glb` | 秋色桦树 | 3,116 |
| `construction_site.glb` | 通用工地，含升降架和吊钩 | 10,064 |

地形、石堤、轨道和重复植被由 [`valley_fabric.gd`](../scripts/world/valley_fabric.gd) 组装。电车货运附挂件、蒸汽和街区设施由 [`valley_world.gd`](../scripts/world/valley_world.gd) 创建或实例化。

## 5 套项目着色器

全部为 [`assets/shaders/`](../assets/shaders/) 下的 Godot 空间着色器，使用项目内的 `noise.gdshaderinc` 共享哈希、插值噪声和多尺度噪声函数。该包含文件不另计为一套着色器。

| 文件 | 画面作用 |
|---|---|
| `river_water.gdshader` | 双向水纹、水深染色、岸沫、冰缘与夜间暖色光带 |
| `ground_weather.gdshader` | 山坡草岩混色、石板接缝、积水高光与降雪 |
| `masonry.gdshader` | 砖石错缝、灰缝、湿润度与朝上表面的积雪 |
| `roof_weather.gdshader` | 瓦面纹理、雨湿反光、屋坡积雪与供暖消融 |
| `building_window.gdshader` | 按空间位置、夜色与供暖比例点灯，车辆独立处理 |

## 16 条自制立体声音频

[`tools/generate_audio.py`](../tools/generate_audio.py) 内置音符和和弦序列，以 NumPy、SciPy 进行泛音合成、噪声滤波、包络、声像与卷积混响。生成用随机种子为 `195711`。脚本的 `score()`、`ambience()` 和 `foley()` 直接生成三类声音，`measure()` 回读成品做质检，无需外部录音或采样包。

已核对 [`assets/audio/`](../assets/audio/) 中每个 WAV 的文件头，全部为 44,100 Hz、16 位、双声道 PCM。前三条配乐与三条环境音由 [音频管理器](../scripts/audio/audio_manager.gd) 循环并交叉淡化，余下十条按事件播放。

| 文件 | 总线 | 用途 | 秒 |
|---|---|---|---:|
| `music_day_valley.wav` | Music | 河谷日常 | 48 |
| `music_crisis_storm.wav` | Music | 暴雪与危机 | 40 |
| `music_hope_breakthrough.wav` | Music | 工程贯通与胜利 | 36 |
| `amb_valley_river.wav` | Ambience | 河水 | 18 |
| `amb_cold_rain.wav` | Ambience | 冷雨 | 18 |
| `amb_blizzard_wind.wav` | Ambience | 暴雪风声 | 18 |
| `sfx_ui_click.wav` | SFX | 点击 | 0.16 |
| `sfx_ui_hover.wav` | SFX | 悬停 | 0.12 |
| `sfx_law_stamp.wav` | SFX | 颁令盖章 | 0.60 |
| `sfx_build_start.wav` | SFX | 开工 | 1.10 |
| `sfx_build_done.wav` | SFX | 竣工 | 1.50 |
| `sfx_airdrop_plane.wav` | SFX | 空投飞越 | 5.00 |
| `sfx_dinner_bell.wav` | SFX | 晚餐铃 | 2.70 |
| `sfx_shutter_close.wav` | SFX | 公灶落闸 | 1.80 |
| `sfx_spotlight_open.wav` | SFX | 展开家庭回访 | 1.05 |
| `sfx_train_horn.wav` | SFX | 救援列车鸣笛 | 3.30 |

## 矢量徽记与家庭版画

麦穗红章、山谷日轮和钢桁架桥采用本项目的矢量造型。[`tools/make_icon.gd`](../tools/make_icon.gd) 用 Godot 读取 [`assets/icon.svg`](../assets/icon.svg)，以 Lanczos 算法缩放，生成 `assets/icon.ico`。已读取 ICO 目录，含 16、32、48、64、128、256 像素六档。

[`glyph.gd`](../scripts/ui/glyph.gd) 在 Godot 中绘制标题徽记、资源与操作图标，[`panel_build.gd`](../scripts/ui/panel_build.gd) 绘制八种设施图形，[`system_menu.gd`](../scripts/ui/system_menu.gd) 内嵌滑块与勾选框的 SVG。

五户插画由 [`family_print.gd`](../scripts/ui/family_print.gd) 在 672 × 264 的画幅中以线、面和定种子颗粒绘制。[`sim_spotlights.gd`](../scripts/sim/sim_spotlights.gd) 记录事件，[`spotlight_card.gd`](../scripts/ui/spotlight_card.gd) 按家庭和当时的化解标记选图。下列十种画面均由程序生成。

| 家庭与构图 | 困境 | 化解 |
|---|---|---|
| 林家 · 货车与秋千 | 放下车把的林致远 | 小安有人照看 |
| 陈家 · 铁闸与搪瓷碗 | 铁闸落下以后 | 热碗留灯 |
| 赵家 · 断桥、课本与证书 | 分拣台旁的课本 | 赵明珠的结业证 |
| 周家 · 雪夜诊所与病床 | 周家的冷夜 | 病床旁的交班 |
| 孙家 · 隧道与救援列车 | 孙师傅的末班车 | 孙师傅等到的汽笛 |

## 更新清单时

更换模型时同步检查材质名、活动节点和 [导入测试](../tests/verify_m2.gd) 的预期清单。更换音频后用 `generate_audio.py --check` 复测格式、时长、峰值和循环接缝。修改回访后运行 [家庭分支测试](../tests/test_family_art.gd)。Blender、Python、NumPy 和 SciPy 仅用于离线生产，玩家运行游戏无需安装这些工具。
