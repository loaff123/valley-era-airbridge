extends SceneTree
## Run with --headless --path airbridge-godot --script res://tests/test_simulation.gd
const D = preload("res://scripts/sim/sim_defs.gd")
const S = preload("res://scripts/sim/sim_state.gd")
const E = preload("res://scripts/sim/sim_engine.gd")
const Meals = preload("res://scripts/sim/sim_dinner.gd")
const P = preload("res://scripts/sim/sim_production.gd")
const Roster = preload("res://tests/roster_audit.gd")
const Strategy = preload("res://tests/strategy.gd")
const ArchiveChecks = preload("res://tests/archive_checks.gd")
const B = D.Building
const NAMES := ["职责与人口", "资源与指令", "老人和托育", "整点工时", "铁闸门",
	"地块与南桥", "煤热与诊所", "技训与轻劳", "主线与失败", "无尽30日", "精确预测", "存档与性能"]

var groups := {}
var failures := []
var assertions := 0
var ticks := 0
var audits := 0
var ledgers := 0
var comparisons := 0
var qa := ""
var win_state: S
var sample: S

func _initialize() -> void:
	qa = ProjectSettings.globalize_path("res://../qa/airbridge-godot").simplify_path()
	if OS.get_cmdline_user_args().has("--m3-check"):
		qa = qa.path_join("m3_saves/regression")
		DirAccess.make_dir_recursive_absolute(qa)
	for i in 12:
		groups[str(i + 1)] = {"name":NAMES[i], "ok":true, "assertions":0, "data":{}}
	print("M1 suite | ", Engine.get_version_info().string)
	_run()
	var passed := 0
	for k in groups:
		var group: Dictionary = groups[k]
		if group.assertions == 0 or group.data.is_empty():
			group.ok = false
			failures.append({"group":k,"message":"场景未正常完成"})
		passed += int(group.ok)
		print("%02d %s %s | %d" % [int(k), "PASS" if group.ok else "FAIL", group.name, group.assertions])
	var result := {"version":Engine.get_version_info().string, "passed":passed, "total":12,
		"ok":passed == 12 and failures.is_empty(), "assertions":assertions, "failures":failures,
		"groups":groups, "processor":OS.get_processor_name(), "debug_build":OS.is_debug_build()}
	var file := FileAccess.open(qa.path_join("m1_test_results.json"), FileAccess.WRITE)
	if file == null:
		print("FAIL 无法写入报告 ",qa)
		quit(2)
		return
	file.store_string(JSON.stringify(result, "  ", false, true))
	file.close()
	print("RESULT %d/12 | assertions=%d failures=%d | ticks=%d rosters=%d dinners=%d forecasts=%d" %
		[passed, assertions, failures.size(), ticks, audits, ledgers, comparisons])
	quit(0 if result.ok else 1)

func _run() -> void:
	_resources()
	_elder()
	_hours()
	_gate()
	_space()
	_medical()
	_spotlights()
	_campaigns()
	_deadline()
	_endless()
	_forecasts()
	_save_and_speed()
	_data(1, {"roster_audits":audits, "people_per_audit":2400, "ticks":ticks, "meal_audits":ledgers})
	_data(11, {"exact_dictionary_comparisons":comparisons})

func _check(n: int, ok: bool, reason: String) -> void:
	assertions += 1
	var g: Dictionary = groups[str(n)]
	g.assertions += 1
	if not ok:
		g.ok = false
		if failures.size() < 25:
			print("FAIL ",n," ",reason)
		failures.append({"group":n,"message":reason})

func _data(n: int, details: Dictionary) -> void:
	groups[str(n)].data.merge(details, true)

func _audit(s: S) -> void:
	audits += 1
	var error := Roster.check(s)
	_check(1, error == "", error)
	var stock := s.stock()
	var balanced := true
	for i in 5:
		balanced = balanced and stock[i] >= 0 and stock[i] == s.initial[i] + s.inflow[i] - s.outflow[i]
	_check(2, balanced, "库存守恒 %d日%d时" % [s.day,s.hour])

func _dinner_audit(s: S) -> void:
	ledgers += 1
	var c: Dictionary = s.last_dinner.city
	_check(1, s.ate_last.count(1) == c.delivered and s.missed_window.count(1) == c.window_missed
		and c.alive == 2400 - s.deaths + c.deaths, "个人晚饭与全城记录不匹配")
	for r in s.last_dinner.districts:
		_check(2, r.packed == r.returned + r.delivered and r.alive == r.delivered + r.food_shortage
			+ r.pack_shortage + r.delivery_shortage + r.window_missed, "餐份去向或缺口重复归因")
	var missed := 0
	for value in s.missed_meals:
		missed += value
	var expected := 0
	for entry in s.history:
		expected += entry.city.alive - entry.city.delivered
	_check(1, missed == expected, "累计个人漏餐和日报不一致")

func _order(s: S, cmd: Dictionary) -> void:
	var response := E.apply_command(s,cmd)
	_check(2, response.ok, "%s %s D%d %d:%02d" % [str(cmd),response.reason,s.day,s.hour,s.minute])
	_audit(s)

func _law(s: S, category: int, option: int) -> void:
	_order(s,{"type":"law","category":category,"option":option})

func _build(s: S, plot: int, kind: int) -> void:
	_order(s,{"type":"build","plot":plot,"kind":kind})

func _reject(s: S, cmd: Dictionary) -> void:
	var before := s.to_dict()
	var response := E.apply_command(s,cmd)
	_check(2, not response.ok and not response.reason.is_empty() and before == s.to_dict(), "非法指令有副作用 "+str(cmd))

func _advance(s: S, count: int) -> void:
	for tick in count:
		if E.finished(s):
			return
		E.step_tick(s)
		ticks += 1
		if s.minute == 0:
			_audit(s)
			if s.hour == 19:
				_dinner_audit(s)

func _until(s: S, hour: int, minute := 0) -> void:
	var delta := posmod(hour * 60 + minute - s.hour * 60 - s.minute, 1440)
	_advance(s, roundi(delta / 10.0))

func _verify_forecast(s: S, cmd: Dictionary = {}) -> void:
	var prior := s.to_dict()
	var forecast := E.forecast_next_dinner(s,cmd)
	_check(11, forecast.ok and prior == s.to_dict(), "预测修改原状态或拒绝合法命令")
	if not cmd.is_empty():
		_order(s,cmd)
	if s.hour == 19 and s.minute == 0:
		_advance(s,144)
	else:
		_until(s,19)
	comparisons += 1
	_check(11, forecast == s.last_dinner and forecast == s.history.back(), "第%d日晚餐字典不等" % s.day)

func _resources() -> void:
	var s := E.new_game()
	_audit(s)
	for cmd in [{}, {"type":"bad"}, {"type":"cancel","plot":0}, {"type":"build","plot":24,"kind":1},
			{"type":"build","plot":0,"kind":1}, {"type":"staff","plot":0,"target":7},
			{"type":"law","category":1,"option":0}, {"type":"law","category":-1,"option":1},
			{"type":"pack","district":0,"target":1.5}, {"type":"delivery","district":0,"target":-1},
			{"type":"manifest","slots":[0,0,0,0,5]}, {"type":"manifest","slots":[0]},
			{"type":"manifest","slots":[0,0,0,0,true]}, {"type":"project","project":2,"target":1},
			{"type":"enable","plot":0,"enabled":0}, {"type":"parts_mode","plot":0,"enabled":true},
			{"type":"endless","enabled":true}, {"type":"speed","speed":4}]:
		_reject(s,cmd)
	_law(s,4,1)
	_until(s,12,50)
	_reject(s,{"type":"law","category":0,"option":1})
	_advance(s,1)
	_law(s,0,1)
	var old := s.materials
	_build(s,1,B.KITCHEN)
	_check(2,s.materials == old - 35,"造价")
	_order(s,{"type":"cancel","plot":1})
	_check(2,s.materials == old,"零工时退款")
	_build(s,1,B.KITCHEN)
	_until(s,17)
	_check(2,s.plots[1].remaining == 0 and s.plots[1].staff == 6,"完工工时")
	var current := s.materials
	_order(s,{"type":"demolish","plot":1})
	_check(2,s.materials == current + 17 and s.plots[1].kind == 0,"半价拆除")
	var partial := E.new_game()
	_advance(partial,1)
	_build(partial,1,B.NURSERY)
	_until(partial,11,50)
	var before_cancel := partial.materials
	_reject(partial,{"type":"cancel","plot":1})
	_until(partial,12)
	_check(2,partial.plots[1].remaining==0 and partial.materials >= before_cancel,"非整点开工不能出现负退款")
	var poor := E.new_game()
	poor.book(2,-poor.materials)
	_reject(poor,{"type":"build","plot":1,"kind":B.CLINIC})
	var air := E.new_game()
	_until(air,11,50)
	_order(air,{"type":"manifest","slots":[0,1,2,3,4]})
	var no_air := air.clone()
	_order(no_air,{"type":"manifest","slots":[0,0,0,0,0]})
	_advance(air,1)
	_advance(no_air,1)
	_check(2,air.food + 2800 == no_air.food and air.coal == no_air.coal + 28
		and air.materials == no_air.materials + 45 and air.medicine == no_air.medicine + 18
		and air.parts == no_air.parts + 1 and D.SLOT_TONS * air.manifest.size() == 20,"12时舱单")
	var fabrication := E.new_game()
	_order(fabrication,{"type":"manifest","slots":[0,0,0,0,0]})
	_order(fabrication,{"type":"parts_mode","plot":23,"enabled":true})
	_advance(fabrication,144 + 36)
	_check(2,fabrication.parts == 1 and fabrication.materials == fabrication.initial[2]-36,"回收厂无空投自制")
	var few := E.new_game()
	few.book(0,7 - few.food)
	few.book(1,5 - few.coal)
	_order(few,{"type":"manifest","slots":[3,3,3,3,3]})
	_until(few,8)
	var limited := few.packed_accum.duplicate()
	_check(2,few.food == 0 and limited == PackedInt32Array([2,2,2,1]),"稀缺粮公平分配 "+str(limited))
	_until(few,19)
	_check(2,few.last_dinner.city.food_shortage > 0 and few.coal_today == PackedInt32Array([1,2,1,1]),"稀缺煤公平分配")
	var rotated := S.zeros(4)
	for cursor in 4:
		var grant := P.fair(PackedInt32Array([10,10,10,10]),5,cursor)
		for i in 4:
			rotated[i] += grant[i]
	_check(2,rotated == PackedInt32Array([5,5,5,5]),"配额游标轮换")
	_data(2,{"flight_units":D.DROP, "fabricated":fabrication.parts,"scarce_coal":few.coal_today,"scarce_food":limited,
		"scarce_food_gap":few.last_dinner.city.food_shortage,"four_rotations":rotated})


func _elder() -> void:
	var cases := []
	for mode in 4:
		var s := E.new_game()
		if mode > 0:
			_law(s,0,mini(mode,2))
		if mode == 3:
			for d in 4:
				_build(s,6*d+1,B.NURSERY)
		_until(s,17)
		var row := {"child_carers":s.care_child.duplicate(),"elder_pack":s.elder_pack.duplicate(),
			"delivery_staff":s.delivery_staff.duplicate(),"delivered":[]}
		if mode == 3:
			_check(3,s.triggered[0] == 1 and s.resolved[0] == 1,"林家照护与返岗")
		_until(s,19)
		for r in s.last_dinner.districts:
			row.delivered.append(r.delivered)
		row.total = s.last_dinner.city.delivered
		cases.append(row)
	for d in 4:
		_check(3,cases[0].child_carers[d] == 35 and cases[1].child_carers[d] == 35
			and cases[2].child_carers[d] == 75 and cases[3].child_carers[d] < 75,"成人照护变化")
		_check(3,cases[1].elder_pack[d] == 20 and cases[2].elder_pack[d] == 60
			and cases[3].delivery_staff[d] > cases[2].delivery_staff[d],"老人替岗与托育净释放")
		_check(3,cases[1].delivered[d] > cases[0].delivered[d] and cases[3].delivered[d] >= cases[2].delivered[d],"街区送达变化")
	_check(3,cases[0].total == 1680 and cases[1].total != cases[2].total and cases[3].total > cases[2].total,"送达差异")
	_data(3,{"cases":cases})
	print("ELDERS ",cases.map(func(x):return x.total))

func _hours() -> void:
	var packed := []
	for time in [[7,0],[16,0],[16,50],[17,50]]:
		var s := E.new_game()
		for d in 4:
			_order(s,{"type":"pack","district":d,"target":0})
		_until(s,time[0],time[1])
		for d in 4:
			_order(s,{"type":"pack","district":d,"target":600})
		_until(s,18)
		var locked := 0
		for portions in s.packed_accum:
			locked += portions
		_check(4,s.food == s.initial[0] + 1400 - locked,"实时锁粮")
		_until(s,19)
		_check(4,s.food == s.initial[0]+1400-s.last_dinner.city.delivered,"剩餐退回")
		packed.append(locked)
	_check(4,packed[0] > 0 and packed[1] > 0 and packed[1]*5 < packed[0] and packed[2] < packed[1]/4.0 and packed[3] == 0,"临下班超额产出")
	var shifts := E.new_game()
	_order(shifts,{"type":"project","project":0,"target":2})
	_until(shifts,19)
	var double := shifts.clone()
	_law(double,2,2)
	_until(shifts,6)
	_until(double,6)
	_check(4,double.projects[0].hours > shifts.projects[0].hours and double.materials > shifts.materials,"双班工程与设施生产")
	var constant_staff := []
	for start in [7,16]:
		var equal := E.new_game()
		_order(equal,{"type":"pack","district":0,"target":0})
		_until(equal,start)
		_order(equal,{"type":"pack","district":0,"target":100})
		_until(equal,17)
		constant_staff.append(equal.packed_accum[0])
	_check(4,constant_staff[0] > 0 and abs(constant_staff[0]-10*constant_staff[1]) < 10,"同编制十小时与一小时比")
	_data(4,{"packed_at_0700_1600_1650_1750":packed, "equal_staff":constant_staff,
		"next_morning_bridge_hours":[shifts.projects[0].hours,double.projects[0].hours]})
	print("HOURS ",packed)

func _has(s: S, title: String) -> bool:
	for event in s.events:
		if event.title == title and event.household_id == s.household_id[event.person_id]:
			return true
	return false

func _gate() -> void:
	var base := E.new_game()
	for d in 4:
		_build(base,6*d+2,B.DEPOT)
	_law(base,3,1)
	_order(base,{"type":"manifest","slots":[0,0,0,4,4]})
	_until(base,13)
	_law(base,2,1)
	_until(base,19)
	_law(base,1,1)
	_until(base,7)
	# No prior hot-bowl event is allowed to masquerade as a successful rescue.
	var cases := {}
	for variant in ["closed","night","passenger","bridge","proxy","regular"]:
		var s := base.clone()
		match variant:
			"night": _law(s,1,2)
			"passenger": _law(s,3,0)
			"bridge": _order(s,{"type":"project","project":0,"target":24})
			"proxy":
				_until(s,16,50)
				_order(s,{"type":"pack","district":2,"target":0})
				_order(s,{"type":"delivery","district":2,"target":1})
			"regular": _law(s,2,0)
		_until(s,17)
		var chen := D.CHEN
		_check(5,s.shift_work[chen] != 2 and s.shift_duty[chen] == D.Duty.DELIVERY,"陈铁生须真实跨岸 "+variant)
		if variant == "closed":
			_until(s,17,50)
			_order(s,{"type":"delivery","district":2,"target":0})
		var prior_missed := s.missed_meals[chen]
		_verify_forecast(s)
		var r: Dictionary = s.last_dinner
		cases[variant] = {"missed":r.city.window_missed, "ate":s.ate_last[chen], "chen":r.gate.chen_pickup,
			"arrival":r.gate.chen_arrival, "served":r.city.delivered,"night":r.city.night_window,
			"station":r.city.station_pickup,"ring":r.city.ring_pickup,"family":r.city.proxy}
		if variant == "closed":
			_check(5,r.city.window_missed > 0 and s.missed_window[chen] == 1 and s.ate_last[chen] == 0
				and s.missed_meals[chen] == prior_missed+1 and _has(s,"铁闸落下以后"),"关窗真实漏餐")
			_check(5,r.city.packed == 2400 and r.city.delivery_shortage == 0 and r.city.returned == r.city.window_missed,"足粮足车仍错窗")
			var diag := E.diagnose_bottlenecks(s)
			_check(5,diag.causes.central and diag.causes.freight and diag.causes.extended and diag.causes.broken_bridge
				and diag.causes.no_proxy > 0 and diag.districts[2].suggestions.size() >= 2,"结构化诊断")
			_order(s,{"type":"delivery","district":2,"target":115})
			_law(s,1,2)
			_verify_forecast(s)
			print("FOLLOWUP ",s.last_dinner.gate," ",s.resolved," ",s.shift_duty[D.CHEN])
			_check(5,s.resolved[1] == 3 and s.triggered[1] == 2 and s.missed_window[chen] == 0 and s.ate_last[chen] == 1,"事后改令回访")
		elif variant == "proxy":
			_check(5,r.city.proxy > 0 and s.missed_window[chen] == 0 and r.gate.chen_pickup == "family","家庭代领")
		else:
			_check(5,r.city.window_missed == 0 and s.ate_last[chen] == 1 and s.missed_window[chen] == 0,"补救后仍漏餐 "+variant)
			if variant != "regular":
				_check(5,_has(s,"热碗留灯") and s.resolved[1] == 2 and s.triggered[1] == 0,"提前化解回访 "+variant)
	var late := base.clone()
	_until(late,18,50)
	_law(late,2,0)
	_until(late,19)
	_check(5,late.last_dinner.gate.release == 1120 and late.missed_window[D.CHEN] == 1,"禁止18:50倒改下班时刻")
	_check(5,cases.night.night > 0 and cases.passenger.station > 0 and cases.bridge.ring > 0,"三条路径必须各自生效")
	_data(5,cases)
	print("GATE ",JSON.stringify(cases))

func _space() -> void:
	var zones := []
	for central in [true,false]:
		var s := E.new_game()
		_law(s,0,2)
		_order(s,{"type":"demolish","plot":0})
		_build(s,0 if central else 4,B.BOILER)
		_build(s,7 if central else 10,B.NURSERY)
		_build(s,13 if central else 16,B.COALPIT)
		_until(s,17)
		var used := s.nursery_used[1]
		_until(s,19)
		var rows: Array = s.last_dinner.districts
		zones.append({"heat":rows[0].heat_ratio,"coal":rows[0].coal,"nursery":used,
			"dust":rows[2].dust_cases,"ill":rows[2].new_cases,"mined":s.inflow[1]-28})
	_check(6,zones[0].heat > zones[1].heat and zones[0].coal < zones[1].coal and zones[0].nursery > zones[1].nursery,"街心锅炉与托育")
	_check(6,zones[0].dust > 0 and zones[0].ill > zones[1].ill and zones[1].dust == 0 and zones[1].mined > zones[0].mined,"坡麓无粉尘且增产")
	var s := E.new_game()
	_order(s,{"type":"manifest","slots":[4,4,4,0,0]})
	_until(s,12)
	var fixed := s.clone()
	_order(fixed,{"type":"project","project":0,"target":40})
	_until(fixed,7)
	_until(s,7)
	var before := Meals.commute(s,2,1)
	var after := Meals.commute(fixed,2,1)
	_check(6,before == 28 and after == 18 and fixed.projects[0].complete,"客车跨岸通勤")
	for world in [s,fixed]:
		_law(world,3,1)
		_order(world,{"type":"project","project":1,"target":8})
	_until(s,8)
	_until(fixed,8)
	_check(6,Meals.commute(s,2,1)==55 and Meals.commute(fixed,2,1)==40 and Meals.commute(s,3,2)==35 and Meals.commute(s,2,2)==10,"步行通勤表")
	_check(6,s.projects[1].hours==6 and fixed.projects[1].hours==8,"隧道过桥折损")
	# Compare per-worker capacity, independently of any illness on the previous evening.
	var rates := [float(s.delivery_progress[2])/s.delivery_staff[2],float(fixed.delivery_progress[2])/fixed.delivery_staff[2]]
	_check(6,absf(rates[0]/rates[1]-0.88)<0.001,"实际配送折损")
	_data(6,{"zones":zones,"rail":[before,after],"walk":[Meals.commute(s,2,1),Meals.commute(fixed,2,1)],
		"capacity_ratio":rates[0]/rates[1],"tunnel_hours":[s.projects[1].hours,fixed.projects[1].hours]})


func _medical() -> void:
	var warm := E.new_game()
	for day in range(1,7):
		_strategy_day(warm,1)
	var cold := warm.clone()
	for d in 4:
		_order(cold,{"type":"enable","plot":d*6,"enabled":false})
	_until(warm,19)
	_until(cold,19)
	var sick := cold.health.count(1)
	var carers := cold.duty.count(D.Duty.CARE_PATIENT)
	_check(7,cold.last_dinner.city.heat_ratio == 0 and warm.last_dinner.city.heat_ratio == 100
		and sick > warm.health.count(1) and carers > warm.duty.count(D.Duty.CARE_PATIENT),"断暖与居家陪护")
	_law(cold,4,2)
	_until(cold,7)
	for d in 4:
		_build(cold,6*d+1,B.CLINIC)
	_until(cold,11,50)
	var before := cold.duty.duplicate()
	var general := cold.clone()
	_law(general,4,0)
	_advance(general,1)
	_advance(cold,1)
	var released := 0
	for i in D.PEOPLE:
		if before[i] == D.Duty.CARE_PATIENT and cold.duty[i] in [D.Duty.SERVICES,D.Duty.FACILITY,D.Duty.DELIVERY,D.Duty.PACK]:
			released += 1
	var now := cold.duty.count(D.Duty.CARE_PATIENT)
	var beds := cold.admitted.count(1)
	_check(7,beds > 0 and released > 0 and now < carers and now < general.duty.count(D.Duty.CARE_PATIENT),"真实收治释放陪护")
	var dose := cold.medicine
	_until(cold,19)
	_check(7,cold.medicine < dose and cold.last_dinner.city.recovered > 0,"药品和康复")
	# A powered clinic with no patients must not reserve the last available dose.
	var one := E.new_game()
	for i in [1,7]:
		_build(one,i,B.CLINIC)
	_order(one,{"type":"enable","plot":0,"enabled":false})
	_order(one,{"type":"enable","plot":6,"enabled":false})
	_until(one,12)
	# Controlled medical fixture. Only the dose-allocation test injects a mild case.
	one.health[9] = 1
	one.book(3,1-one.medicine)
	_order(one,{"type":"staff","plot":1,"target":5})
	_until(one,19)
	_check(7,one.medicine==0 and one.last_dinner.districts[0].admitted==1,"无病区不应预占唯一药品")
	_data(7,{"warm_sick":warm.health.count(1),"cold_sick":sick,"carers_before":carers,"admitted":beds,
		"carers_after":now,"adult_priority_carers":general.duty.count(D.Duty.CARE_PATIENT),
		"identified_returnees":released,"medicine_used":dose-cold.medicine})

func _strategy_day(s: S, edu: int, finish_at_dinner := false) -> void:
	for hour in [7,13]:
		_until(s,hour)
		for cmd in Strategy.orders(s.day,hour,edu):
			_order(s,cmd)
	_verify_forecast(s)
	if not finish_at_dinner and not E.finished(s):
		_until(s,7)

func _summary(s: S) -> Dictionary:
	var summary := {"outcome":s.outcome,"day":s.history.size(),"deaths":s.deaths,
		"stock":s.stock(),"bridge":s.projects[0].hours,"tunnel":s.projects[1].hours,
		"meals":0,"days":[],"flights":[],"events":[]}
	for entry in s.history:
		summary.meals += entry.city.delivered
		summary.days.append({"day":entry.day,"delivered":entry.city.delivered,"deaths":entry.deaths,
			"stock":entry.stock,"bridge":entry.bridge,"tunnel":entry.tunnel,"graduates":entry.graduates})
	for drop in s.drops:
		summary.flights.append(drop.day)
	for event in s.events:
		summary.events.append(event.title)
	return summary

func _campaigns() -> void:
	win_state = E.new_game()
	var light := E.new_game()
	var late: S
	var skilled := 0
	var school_pack := 0
	for day in range(1,15):
		if day == 10:
			skilled = win_state.projects[1].graduates
			school_pack = light.youth_pack[0]
		_strategy_day(win_state,1,day == 14)
		if day <= 10:
			_strategy_day(light,2,day == 10)
		if day == 4:
			# Start at D5 07:00 from the same light-work household roster.
			var boundaries := {}
			for days in [4,5]:
				var trial := light.clone()
				while trial.day < 10:
					if trial.day == 10-days:
						_law(trial,D.Law.EDUCATION,1)
					_strategy_day(trial,1)
				var count := trial.youth_grad.count(1)
				_check(8,trial.school_days==days and count==(24 if days==5 else 0),
					"结业门槛 " + str(days))
				boundaries[str(days)]=count
			_data(8,{"attendance_boundary":boundaries})
		if day == 8:
			sample = win_state.clone()
			late = light.clone()
			_law(late,D.Law.EDUCATION,1)
			_strategy_day(late,1)
			_check(8,late.day == 10 and late.hour == 7 and late.school_days == 1
				and not late.graduated and late.youth_grad.count(1) == 0,"第九日临时复课不结业")
			_data(8,{"late_school_days":late.school_days,"late_graduates":late.youth_grad.count(1)})
		if day == 9:
			_check(8,win_state.history.back().graduates == 0 and win_state.youth_grad.count(1)==24,"D10晨结业时点")
	var s := win_state
	_check(8,s.history[9].graduates == 24 and skilled > 0 and s.youth_grad[D.MINGZHU] == 1
		and _has(s,"赵明珠的结业证") and s.resolved[2]==10,"24人结业与技工上岗")
	_check(8,light.youth_grad.count(1)==0 and school_pack>0 and not _has(light,"赵明珠的结业证")
		and _has(light,"分拣台旁的课本"),"少年轻劳无结业")
	_check(8,_has(s,"孙师傅等到的汽笛") and s.resolved[4] >= 10, "孙家真实正向结局")
	_data(8,{"graduates":s.youth_grad.count(1),"on_tunnel_d10":skilled,"light_graduates":light.youth_grad.count(1),
		"light_sorters_district_0":school_pack,"mingzhu_id":D.MINGZHU,"light_branch":light.triggered[2]})
	var route := _summary(s)
	_check(9,route.flights == [1,3,5,7,9] and s.history.size()==14 and s.hour==19 and s.outcome=="win"
		and s.deaths<=120 and s.projects[1].complete and s.projects[0].complete,"标准通关与停飞")
	for i in 2:
		_check(9,s.projects[i].materials==D.PROJECTS[i].materials and s.projects[i].parts==D.PROJECTS[i].parts
			and s.projects[i].hours==D.PROJECTS[i].hours and s.projects[i].stage == 3,"工程投入对账")
	var results := {"standard":route}
	for mode in [0,1]:
		var idle := E.new_game(mode)
		_advance(idle,144*14)
		_check(9,idle.outcome=="loss" and not idle.projects[1].complete and idle.deaths > 120,"不操作/严苛崩溃")
		var frozen := idle.to_dict()
		E.step_tick(idle)
		_check(9,frozen == idle.to_dict(),"终局冻结")
		results["hard_idle" if mode == 1 else "idle"] = _summary(idle)
	var stalled := sample.clone()
	_order(stalled,{"type":"project","project":1,"target":0})
	_advance(stalled,144*6)
	_check(9,stalled.outcome=="loss" and stalled.day==14 and stalled.hour==19 and stalled.deaths<=120,"低死亡仍超期失败")
	results.timeout = _summary(stalled)
	_data(9,results)
	print("CAMPAIGN ",route.outcome," D",route.day," deaths=",route.deaths," meals=",route.meals,
		" idle=D",results.idle.day," hard=D",results.hard_idle.day," timeout=D",stalled.day)

func _finite(value: Variant) -> bool:
	match typeof(value):
		TYPE_FLOAT: return is_finite(value)
		TYPE_ARRAY, TYPE_PACKED_INT32_ARRAY:
			for item in value:
				if not _finite(item):
					return false
		TYPE_DICTIONARY:
			for key in value:
				if not _finite(value[key]):
					return false
	return true

func _endless() -> void:
	var s := win_state.clone()
	_order(s,{"type":"endless","enabled":true})
	var initial_clock := s.clock
	for i in 30:
		_advance(s,144)
		_check(10,s.valid() and _finite(s.to_dict()) and s.day == 15+i and s.history.size()==15+i,"第%d日无尽数据" % s.day)
		for key in S.DISTRICT_FIELDS:
			var nonnegative := true
			for v in s.get(key):
				nonnegative = nonnegative and v >= 0
			_check(10,nonnegative,"负值 "+key)
	_check(10,s.clock-initial_clock==43200 and s.endless_mode and s.outcome=="win","无尽模式额外30天")
	var sandbox := E.new_game(D.Difficulty.SANDBOX)
	_advance(sandbox,144*15)
	_check(10,sandbox.endless_mode and sandbox.day==16 and sandbox.outcome=="","沙盒免失败")
	_data(10,{"extra_days":30,"ticks":(s.clock-initial_clock)/10.0, "final_day":s.day,
		"deaths":s.deaths,"stock":s.stock(),"sandbox_day":sandbox.day,"sandbox_deaths":sandbox.deaths})
	print("ENDLESS D",s.day," deaths=",s.deaths," stock=",s.stock())

func _forecasts() -> void:
	var s := E.new_game()
	_until(s,9,20)
	_verify_forecast(s,{"type":"build","plot":1,"kind":B.NURSERY})
	_verify_forecast(s,{"type":"law","category":0,"option":2})
	_until(s,11,50)
	_verify_forecast(s,{"type":"manifest","slots":[4,3,2,1,0]})
	_until(s,16,50)
	_verify_forecast(s,{"type":"pack","district":0,"target":0})
	var prior := s.to_dict()
	var refusal := E.forecast_next_dinner(s,{"type":"build","plot":0,"kind":2})
	_check(11,not refusal.ok and prior==s.to_dict(),"预览拒绝无效建造")
	_check(11,not E.forecast_next_dinner(win_state).ok,"终局预测有界")
	var diagnostics := E.diagnose_bottlenecks(s,true)
	_check(11,diagnostics.ok and diagnostics.predicted and diagnostics.city == E.forecast_next_dinner(s).city,"诊断实时预估")
	var protected := E.new_game()
	_law(protected,2,1)
	_until(protected,13)
	_law(protected,3,2)
	_verify_forecast(protected)
	for i in D.PEOPLE:
		if protected.shift_work[i] != protected.district[i]:
			_check(11,protected.rested[i] == 1,"通勤保底跨区轮休")

func _stats(values: Array) -> Dictionary:
	values.sort()
	var total := 0.0
	for v in values:
		total += v
	return {"samples":values.size(),"mean_ms":snappedf(total / values.size(),0.001),
		"median_ms":values[values.size() >> 1],"p95_ms":values[ceili(values.size()*0.95)-1],"max_ms":values.back()}

func _save_and_speed() -> void:
	var s := sample.clone()
	_until(s,10,30)
	_order(s,{"type":"staff","plot":0,"target":5})
	var result := ArchiveChecks.run(s,qa.path_join("m1_saves"))
	var restored: S = result.get("restored")
	result.erase("restored")
	_check(12,result.ok,"存读档 "+str(result.checks))
	if restored != null:
		_advance(restored,144)
		_advance(s,144)
		_check(12,restored.to_dict()==s.to_dict(),"中途存档继续一日逐字段相同")
	var days := []
	var forecasts := []
	var clones := []
	var tomorrow := []
	var evening := sample.clone()
	_until(evening,19)
	for i in 35:
		var start := Time.get_ticks_usec()
		var copy := sample.clone()
		var mid := Time.get_ticks_usec()
		for step in 144:
			E.step_tick(copy)
		var end := Time.get_ticks_usec()
		var ledger := E.forecast_next_dinner(sample)
		var done := Time.get_ticks_usec()
		var next := E.forecast_next_dinner(evening,{"type":"law","category":3,"option":2})
		var future := Time.get_ticks_usec()
		if i >= 5:
			tomorrow.append((future-done)/1000.0)
			days.append((end-mid)/1000.0)
			forecasts.append((done-end)/1000.0)
			clones.append((mid-start)/1000.0)
		_check(12,copy.clock==sample.clock+1440 and ledger==copy.last_dinner and next.ok
			and next.day==evening.day+1,"基准必须实际推进到晚饭")
	var metrics := {"day":_stats(days),"forecast":_stats(forecasts),"clone":_stats(clones),
		"forecast_144_with_law":_stats(tomorrow)}
	_check(12,metrics.day.p95_ms<15.0 and metrics.forecast.p95_ms<25.0 and metrics.forecast_144_with_law.p95_ms<25.0,"Gate 1 性能门槛")
	_data(12,{"archive":result,"perf":metrics})
	print("PERF ",JSON.stringify(metrics))


func _spotlights() -> void:
	# Real ids, no scripted health or outcome changes. Disable heat and wait.
	var s := E.new_game(D.Difficulty.SANDBOX)
	_law(s,D.Law.TRAM,1)
	for d in 4:
		_order(s,{"type":"enable","plot":d*6,"enabled":false})
	_advance(s,3*144+72)
	_check(7,_has(s,"周家的冷夜") and _has(s,"孙师傅的末班车")
		and s.health[D.ZHOU+2] == 1, "周家风寒陪护及孙家困境")
	_law(s,4,2)
	for i in [19,20,21]:
		_build(s,i,B.CLINIC)
	_until(s,12)
	_check(7,_has(s,"病床旁的交班") and s.admitted[D.ZHOU+2] == 1, "周家病患真实入院")
	var facts := []
	for event in s.events:
		_check(7,event.household_id == s.household_id[event.person_id],"重点户编号")
		facts.append([event.day,event.title,event.person_id,event.household_id])
	_data(7,{"family_events":facts})

func _deadline() -> void:
	var early := sample.clone()
	_advance(early,2*144)
	_check(9,early.projects[1].complete and early.day==11,"提前贯通")
	_order(early,{"type":"endless","enabled":true})
	_advance(early,4*144)
	_check(9,early.day==15 and early.outcome=="win" and early.endless_mode,"提前预约无尽")
	# Synthetic boundary fixtures exercise the exact comparator, separately from full playthroughs.
	for count in [120,121]:
		var s := sample.clone()
		_advance(s,5*144)
		_order(s,{"type":"endless","enabled":true})
		for i in count:
			s.health[i] = 3
		s.deaths = count
		_order(s,{"type":"staff","plot":0,"target":6})
		_until(s,19)
		_check(9,s.deaths==count and ((count==120 and s.outcome=="win" and s.endless_mode)
			or (count==121 and s.outcome=="loss" and E.finished(s))),"120/121死亡边界")
	_data(9,{"tested_death_boundary":[120,121],"early_endless_day":early.day})

