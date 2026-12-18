extends RefCounted
## Commands are transactions. No time, accounting or roster change precedes validation.
const D = preload("res://scripts/sim/sim_defs.gd")
const S = preload("res://scripts/sim/sim_state.gd")
const W = preload("res://scripts/sim/sim_workforce.gd")
const P = preload("res://scripts/sim/sim_production.gd")
const Dinner = preload("res://scripts/sim/sim_dinner.gd")
const Stories = preload("res://scripts/sim/sim_spotlights.gd")
const B = D.Building

static func new_game(mode := D.Difficulty.STANDARD) -> S:
	var s := S.new(mode)
	W.solve(s)
	return s

static func finished(s: S) -> bool:
	return s.outcome != "" and not s.endless_mode

static func _index(v: Variant, limit: int) -> bool:
	return v is int and v >= 0 and v < limit

static func _validate(s: S, c: Dictionary) -> String:
	var op: Variant = c.get("type")
	if not op is String:
		return "缺少指令类型"
	if op == "endless":
		if not c.get("enabled") is bool or c.enabled == s.endless_mode:
			return "无尽模式开关无效或重复"
		if not s.projects[1].complete or s.outcome == "loss":
			return "需先贯通东岭隧道并守住城市"
		if not c.enabled and (s.difficulty == D.Difficulty.SANDBOX or s.day > 14):
			return "沙盒与超期存档无法返回主线"
		return ""
	if finished(s):
		return "本局已结束"
	match op:
		"build", "cancel", "demolish", "staff", "enable", "parts_mode":
			if not _index(c.get("plot"), 24):
				return "地块编号无效"
			var p: Dictionary = s.plots[c.plot]
			if op == "build":
				if not _index(c.get("kind"), 9) or c.kind == 0:
					return "设施种类无效"
				if p.kind != 0:
					return "地块已占用"
				if s.materials < D.COST[c.kind]:
					return "建材不足"
				return ""
			if p.kind == 0:
				return "地块为空"
			if op == "cancel":
				var pending := P.work_minutes(s, s.minute - s.segment_minute)
				if p.remaining * 60 <= p.build_minutes + pending:
					return "施工工时已满，不能取消"
				return ""
			if p.remaining > 0:
				return "设施仍在施工"
			if op == "staff" and not _index(c.get("target"), D.STAFF[p.kind] + 1):
				return "岗位数超出编制"
			if op in ["enable", "parts_mode"] and not c.get("enabled") is bool:
				return "开关值无效"
			if op == "parts_mode" and p.kind != B.SALVAGE:
				return "仅回收厂能加工组件"
		"pack", "delivery":
			if not _index(c.get("district"), 4) or not _index(c.get("target"), 601):
				return "街区或目标人数无效"
		"project":
			if not _index(c.get("project"), 2) or not _index(c.get("target"), 601):
				return "工程编号或派驻人数无效"
			if s.projects[c.project].complete:
				return "该工程已完工"
		"manifest":
			if not (c.get("slots") is Array or c.get("slots") is PackedInt32Array) or c.slots.size() != D.SLOTS:
				return "舱单必须恰好五格，每格四吨"
			for slot in c.slots:
				if not _index(slot, 5):
					return "货物种类无效"
		"law":
			if not _index(c.get("category"), 6) or not _index(c.get("option"), 3):
				return "法典条文无效"
			if s.laws[c.category] == c.option:
				return "该法令已在执行"
			if s.cooldown > 0:
				return "法典冷却尚余 %d 分钟" % s.cooldown
		"speed":
			if not c.get("speed") is int or c.speed not in [0, 1, 3, 8]:
				return "仅支持暂停、一倍、三倍或八倍"
		_:
			return "未知调度指令"
	return ""

static func apply_command(s: S, c: Dictionary) -> Dictionary:
	var reason := _validate(s, c)
	if not reason.is_empty():
		return {"ok":false, "reason":reason}
	# Post the elapsed fraction under the OLD roster. No changes can backdate output.
	if c.type not in ["manifest", "endless", "speed"]:
		P.accrue(s, s.minute)
	match c.type:
		"build":
			s.book(2, -D.COST[c.kind])
			s.plots[c.plot] = D.plot(c.kind, D.HOURS[c.kind])
		"cancel", "demolish":
			var p: Dictionary = s.plots[c.plot]
			var refund: int = D.COST[p.kind] / 2
			if c.type == "cancel":
				refund = D.COST[p.kind] * (p.remaining * 60 - p.build_minutes) / (60 * D.HOURS[p.kind])
			s.book(2, refund)
			s.plots[c.plot] = D.plot(0)
		"staff": s.plots[c.plot].target = c.target
		"enable": s.plots[c.plot].enabled = c.enabled
		"parts_mode": s.plots[c.plot].parts_mode = c.enabled
		"pack": s.pack_target[c.district] = c.target
		"delivery": s.delivery_target[c.district] = c.target
		"project": s.projects[c.project].target = c.target
		"manifest": s.manifest = PackedInt32Array(c.slots).duplicate()
		"law":
			s.laws[c.category] = c.option
			s.cooldown = D.COOLDOWN
			s.law_log.append({"day":s.day, "hour":s.hour, "minute":s.minute,
				"category":c.category, "option":c.option})
		"endless": s.endless_mode = c.enabled
		"speed": s.speed = c.speed
	if c.type not in ["manifest", "endless", "speed", "build", "cancel", "parts_mode"]:
		W.solve(s)
		Stories.observe_care(s)
	return {"ok":true, "reason":""}

## Explicit stepping is independent of wall-clock playback speed/pause.
static func step_tick(s: S) -> void:
	if finished(s):
		return
	s.clock += 10
	s.cooldown = maxi(0, s.cooldown - 10)
	s.minute += 10
	if s.minute < 60:
		return
	P.accrue(s, 60)
	s.minute = 0
	s.segment_minute = 0
	if s.hour == 16:
		Dinner.freeze_routes(s)
	var changed := P.settle_hour(s)
	s.hour = (s.hour + 1) % 24
	if s.hour == 0:
		s.day += 1
		s.climate = D.climate(s.day, s.difficulty)
		changed = true
	if s.hour == 7:
		changed = true
		if s.day == 10 and s.laws[D.Law.EDUCATION] == 1 and s.school_days >= 5:
			_graduate(s)
	if s.hour == 12 and D.flight(s.day):
		for slot in s.manifest:
			s.book(slot, D.DROP[slot])
		s.drops.append({"day":s.day, "slots":s.manifest.duplicate()})
	# Reuse the deterministic solution between changes of any scheduling input.
	if changed:
		W.solve(s)
		Stories.observe_care(s)
	# Frozen routes survive subsequent reassignment and construction completion.
	if s.hour == 19:
		if s.laws[D.Law.EDUCATION] == 1:
			s.school_days += 1
		Dinner.settle(s)
		Stories.observe_dinner(s)
		if s.difficulty != D.Difficulty.SANDBOX and s.outcome == "":
			# An early request for endless continuation does not waive the story limit.
			if s.deaths > 120 or (s.day >= 14 and not s.projects[1].complete):
				s.outcome = "loss"
				s.endless_mode = false
			elif s.day >= 14:
				s.outcome = "win"
		s.last_dinner.outcome = s.outcome
		s.history.append(s.last_dinner.duplicate(true))
		W.solve(s)
		Stories.observe_care(s)

static func _graduate(s: S) -> void:
	s.graduated = true
	for d in 4:
		var left := 6
		for step in 150:
			var i := d * 600 + ((100 + 37 * step) % 150) * 4 + 3
			if s.stage[i] == D.Stage.SCHOOL and s.health[i] != 3:
				s.youth_grad[i] = 1
				left -= 1
				if left == 0:
					break

static func forecast_next_dinner(s: S, optional_cmd: Dictionary = {}) -> Dictionary:
	var shadow := s.clone()
	if not optional_cmd.is_empty():
		var result := apply_command(shadow, optional_cmd)
		if not result.ok:
			return result
	if finished(shadow):
		return {"ok":false, "reason":"本局已结束"}
	for tick in 144:
		step_tick(shadow)
		if shadow.hour == 19 and shadow.minute == 0:
			return shadow.last_dinner
	return {"ok":false, "reason":"未到达晚餐节点"}

## Default to the most recent audited dinner. The map may request a live preview.
static func diagnose_bottlenecks(s: S, upcoming := false) -> Dictionary:
	var predicted := upcoming or s.last_dinner.is_empty()
	var ledger := forecast_next_dinner(s) if predicted else s.last_dinner
	if not ledger.ok:
		return ledger
	var rows := []
	for r in ledger.districts:
		var tips := []
		if r.food_shortage > 0:
			tips.append({"panel":"manifest", "action":"增加口粮包，坡麓建温室"})
		if r.pack_shortage > 0:
			tips.append({"panel":"roster", "action":"早班增派分装员或扩建蒸汽公灶"})
		if r.delivery_shortage > 0:
			tips.append({"panel":"roster", "action":"调配配送员，在通途建车棚或抢通南桥"})
		if r.window_missed > 0:
			tips.append({"panel":"law", "action":"开随班夜窗、恢复客车或取消延班"})
			tips.append({"panel":"project", "action":"抢通南桥，开行环线送餐车"})
		if r.care_patient > 0 or r.sick > 0:
			tips.append({"panel":"build", "action":"确保锅炉供煤，增建诊所并优先收治老幼"})
		if r.care_child > 0:
			tips.append({"panel":"law", "action":"启用互助拼托或在街心建托育所"})
		var row: Dictionary = r.duplicate(true)
		row.suggestions = tips
		rows.append(row)
	return {"ok":true, "day":ledger.day, "predicted":predicted, "districts":rows,
		"city":ledger.city.duplicate(true), "causes":ledger.gate.duplicate(true)}
