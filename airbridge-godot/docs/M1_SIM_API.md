# M1 模拟接口 · Godot 4.7.2

## 接入

由场景持有一份状态。用 `EngineSim.new_game()` 建局，它会完成首轮排班。普通游戏逻辑只通过下列接口改变状态。模拟脚本没有节点、信号、计时器或渲染依赖。

```gdscript
const EngineSim = preload("res://scripts/sim/sim_engine.gd")
const Defs = preload("res://scripts/sim/sim_defs.gd")
const Archive = preload("res://scripts/sim/sim_archive.gd")

var city = EngineSim.new_game(Defs.Difficulty.STANDARD)

func inspect_law() -> Dictionary:
    var cmd := {"type":"law", "category":Defs.Law.SENIOR, "option":1}
    var baseline := EngineSim.forecast_next_dinner(city)
    var changed := EngineSim.forecast_next_dinner(city, cmd)
    if not changed.ok:
        return changed
    return {"ok":true, "before":baseline.districts, "after":changed.districts}

func advance_one_tick() -> void:
    if city.speed == 0 or EngineSim.finished(city):
        return
    EngineSim.step_tick(city)
    if city.hour == 19 and city.minute == 0:
        # 在场景层决定暂停、弹出晚报和自动存档。
        print(city.last_dinner.city)
```

- `step_tick` 显式推进 10 分钟，忽略墙钟与播放速度。1 日 144 格。场景控制每帧调用次数，跳转到下餐最多循环 144 次，每次推进后检查整点及 `finished`。
- `apply_command(city, cmd)` 返回 `{ok:bool, reason:String}`。失败保留原状态。冷却为 `city.cooldown` 分钟。所有序号从 0 开始，整数指令请用 int，开关请用 bool。
- `forecast_next_dinner(city, cmd = {})` 直接返回下一次结算的完整晚报，或失败字典。若当前恰是 19:00，将预测下一日。预览成功后仍须显式调用 `apply_command` 才能生效。可按模拟时钟及指令变化缓存预览结果。
- `diagnose_bottlenecks(city)` 默认查最近一餐，开局尚无记录时自动预测。传第二参 `true` 可直接诊断下一餐。结果含 `day, predicted, city, districts, causes`，各区 `suggestions` 中的 `panel` 可跳转 `manifest/roster/law/build/project`。先检查 `ok`。
- `city.clone()` 深复制。不要让 UI 修改状态列、嵌套字典或历史记录。输出给第三方调试面板时用 `city.to_dict()`。

## 指令

| type | 其余必填字段 | 规则 |
|---|---|---|
| build | plot, kind | 仅空地，支付全款。建筑编号 1–8 |
| cancel | plot | 仅施工中，按未用工时向下取整退材。已足工时待整点入账时拒绝 |
| demolish | plot | 仅完工，返还一半建材并向下取整 |
| staff | plot, target | 0 到对应建筑满编 |
| enable | plot, enabled | 包括锅炉在内的已完工设施 |
| parts_mode | plot, enabled | 仅回收厂，加工阶段停产普通建材 |
| pack / delivery | district, target | 0–600，受本区实际人手限制 |
| project | project, target | 0 南钢桥，1 东岭隧道。目标 0–600，0 暂停 |
| manifest | slots | 5 个货种 ID，可重复，如 [0,0,1,2,4]。按 12:00 到达前最后有效配置执行 |
| law | category, option | 类别 0–5，选项 0–2，对应 `Defs.LAWS`。全城共用 360 分钟冷却 |
| speed | speed | 0、1、3、8 |
| endless | enabled | 隧道贯通后可预约，胜利后可续玩。超期及沙盒不能退回主线 |

资源和货种顺序相同，依次为粮、煤、材、药、组件。四区依次为松岭、河湾、东站、南埠，前两区在西岸。地块编号为 `district * 6 + local_index`，每区按街心、通途、坡麓各两块排列。人员编号为 `household_id * 4 + member`。枚举与配置见 `scripts/sim/sim_defs.gd`，合法通关指令见 `tests/strategy.gd`。

## 读取状态

| 用途 | 字段与口径 |
|---|---|
| 时钟 | day 从 1 开始，hour、minute 为 24 小时制，clock 为自开局起累计分钟。climate 含 act、weather、temp、slow，未来天气可用 Defs.climate(day, difficulty) |
| 人口 | 2,400 行固定编号，health 为 0 健康、1 风寒、2 重病、3 死亡。duty 含病、亡、照护及待命。admitted 与 cross_work 是标记。工作地 work_district，设施地块 plot_job，-1 表示未分配设施 |
| 工时 | plots 每项含 kind、remaining、build_minutes、enabled、target、staff、parts_mode。projects 每项含 hours、materials、parts、stage、complete、target、staff、graduates |
| 当日物流 | packed_accum 已锁粮份数，delivery_progress / 60000 向下取整为当日累计配送能力。结餐后清空，查账请读 last_dinner。heat_ratio、coal_today 是最近一次结算结果 |
| 晚餐 | last_dinner 含 day、city、districts、gate、stock、temperature、laws、graduates、deaths、bridge、tunnel、outcome。districts 为 4 行。每行 alive 为结算前活人，deaths 为新增死亡，顶层 deaths 为累计。sick 和 admitted 为治疗前人数，最新健康状况从当前居民列读取 |
| 归因 | alive = delivered + window_missed + food_shortage + pack_shortage + delivery_shortage。packed = delivered + returned。gate 中的 release、close、chen_arrival 是自 00:00 起的分钟数。gate.chen_cross 为假时不展示抵达时刻 |
| 黄点 | events 仅保留实名回访，含 person_id、household_id、title、resolved、evidence、day/hour/minute 和当时状态。triggered / resolved 各为五个首次发生日，0 表示尚未发生 |
| 终局 | outcome 为空字符串、win 或 loss。history 为逐日结算，law_log 为签令轨迹，drops 为已到达航班。无尽续玩保留 win。模拟层不负责展示结局与镜头 |

## 存档

```gdscript
var saved := Archive.save(city, "manual_1")
var loaded := Archive.load_slot("manual_1")
if loaded.ok:
    city = loaded.state
    if loaded.used_backup:
        print(loaded.reason)
```

默认目录为 `user://saves`，支持 `-- --data-dir <路径>` 和 `-- --data-dir=<路径>`。也可向 save 传第三参、向 load_slot 传第二参指定目录，显式路径优先。槽名只允许英文字母、数字、下划线和连字符。单写者，主档及 .bak 均须通过版本、摘要、类型和状态校验。回退时不改磁盘上的坏档，下一次正常保存才修复。存档操作具有 I/O 副作用，刻意独立于可预览的模拟指令。
