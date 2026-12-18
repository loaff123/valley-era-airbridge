# 《河谷纪元：空桥》程序架构

游戏由 [`scenes/main.tscn`](../scenes/main.tscn) 启动。主场景控制器持有本局唯一的正式 `SimState`。模拟决定谁上班、谁吃到饭，场景决定什么时候推进、怎么呈现和何时保存。这让无头测试、地图预估和实际调度使用同一套规则。

## 一条指令的去向

```mermaid
flowchart TD
    UI["Interface · CanvasLayer<br/>按钮、地图、快捷键"] -->|玩家意图| Main["scenes/main.gd<br/>时间控制、面板和本局状态"]
    Main -->|apply_command / step_tick| Engine["sim_engine.gd"]
    Engine -->|排班、生产、晚餐、回访| State["SimState<br/>居民列、库存、地块、工程、晚报"]
    State -->|读取| Main
    Main -->|forecast_next_dinner| Copy["独立副本执行同一模拟"]
    Copy -->|候选晚报| Main
    Main -->|预估和实收| UI
    Main -->|sync_state| World["ValleyWorld<br/>地形、建筑、天气、镜头"]
    World -->|拾取和投影| UI
    World -->|sync_state| Audio["AudioManager"]
    UI -->|play_sfx| Audio
    Main <-->|槽位、设置| Files["dispatch_files.gd"]
    Files <-->|模拟快照| Archive["sim_archive.gd"]
```

以建造为例，`panel_build.gd` 提交 `{"type":"build","plot":1,"kind":1}`，表示在松岭 02 号地块建托育所。[`main.gd`](../scenes/main.gd) 的 `command()` 调用模拟引擎。引擎校验地块和库存，按旧排班结清已经过的工时，再扣建材、登记施工。失败会返回中文原因。成功后，控制器调用 `_update()` 同步工地与开工音、清理预估缓存、重算下一餐并刷新界面。只在模拟确认竣工后才替换为正式建筑。

## 模拟层

[`scripts/sim/`](../scripts/sim/) 下各脚本继承 `RefCounted`。规则计算不依赖场景树、帧率或音频。文件读写集中在存档模块。指令参数和晚报字段见 [模拟接口](M1_SIM_API.md)。

| 文件 | 职责与数据约定 |
|---|---|
| `sim_defs.gd` | 难度、数值表、枚举、地块区位、气候、家庭绑定。枚举值会写入存档。 |
| `sim_state.gd` | 2,400 个固定居民编号及平行整数列。每户 4 人，每区 150 户。居民编号为户号 × 4 ＋ 户内序号，地块编号为区号 × 6 ＋ 区内序号，均从 0 开始。 |
| `sim_engine.gd` | 建局、验证和执行指令、推进 10 分钟、判断终局、预演晚餐。调用者决定推进次数。 |
| `sim_workforce.gd` | 先核算诊所和托育实际可提供的服务，反复收紧缺人的岗位上限，直到有人支撑这些床位与托位。照护及维生优先，随后分配夜窗、工程、其他设施、分装与配送。每人只有一个 `duty`。 |
| `sim_production.gd` | 分段累加工时、整点入账，按已获物资推进两项工程。五项库存经 `book()` 登记，逐项满足「初存 ＋ 流入 − 流出 ＝ 现存」。 |
| `sim_dinner.gd` | 下班快照、通勤和代领、供暖、领餐、疾病与轮休。各区晚报同时保留实际送达与四项互斥缺口。 |
| `sim_spotlights.gd` | 从实名居民及当次结算提取证据，写入 `events`。困境和化解分别去重。 |
| `sim_archive.gd` | 独立的磁盘读写入口，处理槽名、目录、版本、完整性、回读和备份。 |

### 时序决定结算口径

一天 144 格。每格推进 10 分钟并减少法典冷却。跨整点时先结清上一小时的剩余工时。改派人手只能影响此后的时段，无法补记早先的分装量。

| 时点 | 执行内容 |
|---|---|
| 00:00 | 切日并按难度更新气象，气象表按 14 日循环。 |
| 07:00 | 刷新白班。第 10 日仅在仍复课且已有至少 5 个复课结算日时结业。 |
| 12:00 | 有航班时按此刻的五格舱单入库，记录实际投放。 |
| 17:00 | `freeze_routes()` 保存职责、工作地、家庭代领条件和班次法令快照。 |
| 19:00 | 按冻结的班次取下班时间，按结算时的餐制、电车和南桥通行情况判断领餐途径。退回未送餐份，核算病亡与回访，记录晚报和结局，再排班。控制器负责自动存档、暂停和弹窗。 |

例如，铁闸复盘要读取晚报的 `gate` 和当次的 `event.evidence`。结算后重新查询当前岗位，可能会将次日排班误当作当晚的返程条件。每区都要满足以下两条等式。

```text
alive  = delivered + food_shortage + pack_shortage + delivery_shortage + window_missed
packed = delivered + returned
```

`alive` 是用餐前的存活人数，和本晚新增病亡后的顶栏人数可能不同。

### 预估和复盘

`forecast_next_dinner()` 深复制状态，在副本上执行可选指令，再用 `step_tick()` 推进到下一次 19:00。若玩家随后改变排班或舱单，控制器会刷新基线。法典候选按类别和选项缓存，冷却能在下餐前结束时，在副本上推进到首个合法签署时点再预演。预演不签令，也不写盘。

`panel_diagnose.gd` 直接读取预估晚报或 `last_dinner`，用同一份账绘制缺口、区表和铁闸时间线。`diagnose_bottlenecks()` 另提供可独立调用的结构化诊断。变更归因规则时要同时复查这两个入口的建议及跳转。

## 画面、声音与界面

| 入口 | 更新方式 |
|---|---|
| [`valley_world.gd`](../scripts/world/valley_world.gd) | `sync_state()` 对照地块、工程、法令和晚报切换建筑、桥段、铁闸、列车与空投。`_motion()` 逐帧驱动车辆、居民和吊机。路人模型只表现气氛，真实人口在模拟层。 |
| [`valley_fabric.gd`](../scripts/world/valley_fabric.gd) | 构建山体、河道、道路、林地和堤岸，批量放置重复网格。`camera_rig.gd` 维护镜头的目标与平滑跟随。世界拾取使用相机射线和包围盒，取最近命中。 |
| [`atmosphere_controller.gd`](../scripts/world/atmosphere_controller.gd) | 平滑更新光源、雾、降水和全局着色器参数 `night_factor`、`rain_wetness`、`snow_amount`、`ice_edge`。世界脚本另为各区窗户和屋顶设置 `heat_ratio`。 |
| [`audio_manager.gd`](../scripts/audio/audio_manager.gd) | 三条配乐与三条环境音保持循环，按天气、危机和贯通事件交叉淡化。比较前后状态触发结算等声音，界面直接触发操作音。`Music`、`Ambience`、`SFX` 汇入 `Master`。 |
| [`scripts/ui/`](../scripts/ui/) | 主场景将控件挂到 `Interface`。共用 `ui_kit.gd` 的排版和交互，`world_markers.gd` 投影位置并避让 HUD。抽屉和模态页由 `PANELS` 与 `MODALS` 注册。 |

## 存档边界

默认使用 `user://saves`，测试可在 `--` 后传入 `--data-dir=<绝对目录>`。同一槽位按单写者设计。

- **模拟**。槽位文件为 `autosave.json` 和 `manual_1.json` 至 `manual_3.json`。版本 1 的 JSON 信封保存正文和 SHA-256，`@i32` 标记紧凑整数列。写入临时文件后，回读并逐字段比对，再轮换有效旧档到 `.bak`，最后重命名替换主档。读取主档失败时尝试备份。摘要用于检测损坏。
- **界面**。[`dispatch_files.gd`](../scripts/ui/dispatch_files.gd) 用整个模拟档的文件摘要匹配 `.json.cfg` 中的镜头、面板、已读记录和日志。缺少匹配快照时仍可加载有效模拟。声音、画质、自动暂停和全屏另存于 `settings.cfg`。
- **兼容性**。新增状态要登记到 `SimState.KEYS` 或相应的居民、街区字段表，检查 `clone()`、`from_dict()` 与 `valid()`。旧档字段缺失需明确迁移。现有 `school_days` 从旧晚报恢复，提供了迁移实例。

## 扩展清单

### 增加一种设施

1. 在 `sim_defs.gd` 的 `Building` 末尾追加编号，同步名称、成本、工期、满编、产出和 `zone_bonus()`。保留已有编号。同步修改 `sim_engine._validate()` 的种类上界和 `SimState.valid()` 的地块上界。
2. 在 `sim_workforce.gd` 决定用工顺序。若服务能释放家庭照护人手，应加入 `_support_capacity()` 的可行性计算并避免重复配员。按功能更新生产、晚餐或健康计算。
3. 在 `tools/generate_assets.py` 注册 `bldg_<名称>`，同步世界脚本的 `FACILITY`、拾取高度和必要特效。保留 `MatWindowGlow` 与 `MatRoof` 材质前缀以接入光照和积雪。
4. 在 `panel_build.gd` 更新图形、短名和作用说明。现有目录按 8 项布局，增加第 9 项前应分页或重排。同步导入检查的模型清单及数量，复测建拆、退材、调岗和读档。

### 增加法令

先确定法令在排班、工时、下班冻结或晚餐的哪个时点生效。更新 `Law`、`LAWS`、有关计算和 `panel_lawbook.gd` 的规则及后果说明。现有结构固定为 6 类 × 3 项，改变维度还要更新指令校验、状态列长度、历史校验、按选项索引的倍率表、`preview_law()` 的缓存键和面板循环。测试应包含冷却边界、17:00 前后改签与预估逐字段等于实收。

### 增加家庭或回访

在 `FAMILIES` 绑定现有户号和居民编号。照护变化接入 `observe_care()`，晚餐或结业结果接入 `observe_dinner()`。把叙事需要的当时数值写入 `evidence`。同步世界锚点、`spotlight_card.gd`、`family_print.gd`、纪事和年鉴。

当前 `triggered` 与 `resolved` 各为五个首次发生日，每户每种结果只记一次。第六户需要扩容并调整界面。若同一家庭有多组独立故事，应先引入事件编号并按「家庭、事件、分支」去重，迁移旧记录，避免新故事被已有黄点吞掉。

## 离线生产与验证

Blender 通过 `tools/generate_assets.py` 生成建筑，并调用 `generate_landmarks.py` 与 `generate_transport.py`。Python 通过 `generate_audio.py` 合成音频。Godot 导入这些产物，游戏运行时无需启动外部生成器。具体文件与许可见 [资产清单](ASSETS_AND_LICENSES.md)。

规则改动先跑 `test_simulation.gd`，回访改动加跑 `test_family_art.gd`。模型或音频变动后重新导入并跑 `verify_m2.gd`。最后用 `capture_views.gd` 和 `test_gameplay_e2e.gd` 复核真实渲染、操作与布局。命令见 [项目入口](../README.md)。
