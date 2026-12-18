extends "res://scripts/ui/ui_kit.gd"
## The exact same immutable dinner ledger feeds the chart, table and commute trace.
## At 19:00 the ledger's population precedes that night's medical outcomes.
const FIELDS := ["food_shortage","pack_shortage","delivery_shortage","window_missed"]
const LABELS := ["原料不足","分装不足","运力不足","铁闸错窗"]
const COLORS := [Color("8fbfd5"),Color("d5a270"),Color("f4ce75"),Color("ee7660")]
const ROUTES := {"home":"住址领餐","night":"随班夜窗","station":"站台取餐","ring":"环线车代取",
	"family":"家人代领","closed":"铁闸关闭","":"无跨区记录"}

func _switch(review: bool) -> void:
	game.review = review
	game.redraw()

func _clock(minutes: int) -> String:
	return "%02d:%02d" % [floori(minutes/60.0),minutes%60]

func render() -> void:
	var s: S = game.state
	var review: bool = (game.review or E.finished(s)) and not s.last_dinner.is_empty()
	var ledger: Dictionary = s.last_dinner if review else game.forecast
	var upcoming := "今晚预计诊断" if s.hour < 19 else "明晚预计诊断"
	var previous := "昨晚实收复盘" if s.hour < 19 else "今晚实收复盘"
	var next := btn("diag_next",upcoming,16,4,193,36,_switch.bind(false),"normal" if review else "selected")
	var last := btn("diag_last",previous,217,4,193,36,_switch.bind(true),"selected" if review else "normal")
	last.disabled = s.last_dinner.is_empty()
	next.disabled = E.finished(s)
	_breakdown(ledger)
	_districts(ledger.districts)
	_trace(ledger.gate,ledger.city.window_missed,ledger.laws[D.Law.MEAL])
	_remedies(ledger)

func _breakdown(ledger: Dictionary) -> void:
	var city: Dictionary = ledger.city
	var missed: int = city.alive-city.delivered
	box(16,52,394,145,Color("122934"),EDGE)
	txt("第 %d 日  ·  漏餐归因" % ledger.day,30,60,196,34,18,PAPER,0,true)
	txt("%d 人漏餐" % missed if missed else "全员送达",226,58,168,36,22,RED if missed else MINT,2,true)
	var x := 30.0
	if missed == 0:
		line(30,102,366,9,MINT)
	for i in 4:
		var amount: int = city[FIELDS[i]]
		if amount > 0:
			var span := 366.0 * amount / missed
			line(x,102,span,9,COLORS[i])
			x += span
		var left := 22 + i*96
		txt(LABELS[i],left,115,94,24,15,COLORS[i],1)
		txt(str(amount),left,139,94,29,19,PAPER if amount == 0 else COLORS[i],1,true)
	txt("用餐前存活 %d   −   送达 %d   =   漏餐 %d" % [city.alive,city.delivered,missed],24,169,378,25,14,MUTED,1)

func _districts(rows: Array) -> void:
	var headers := ["街区", "主要缺口", "供暖", "照护", "病患"]
	var widths := [53,122,69,65,65]
	var x := 26
	for i in headers.size():
		txt(headers[i],x,205,widths[i],26,15,MUTED,0 if i<2 else 2)
		x += int(widths[i])
	line(16,233,394,1)
	for d in 4:
		var r: Dictionary = rows[d]
		var worst := -1
		var count := 0
		for i in 4:
			if r[FIELDS[i]] > count:
				worst = i
				count = r[FIELDS[i]]
		var y := 236 + d*31
		if d%2 == 0:
			box(16,y,394,31,Color("1b3543ab"),Color.TRANSPARENT,3)
		txt(D.DISTRICTS[d],26,y,53,31,16,PAPER,0,true)
		txt("送达齐全" if worst == -1 else "%s %d" % [LABELS[worst],count],79,y,122,31,16,
			MINT if worst == -1 else COLORS[worst])
		txt("%d%%" % r.heat_ratio,201,y,69,31,16,RED if r.heat_ratio < 80 else PAPER,2)
		txt(str(r.care_child+r.care_patient),270,y,65,31,16,PAPER,2)
		txt(str(r.sick),335,y,65,31,16,RED if r.sick else PAPER,2)

func _trace(g: Dictionary, missed: int, meal: int) -> void:
	var accent := RED if missed else MINT
	box(16,374,394,160,Color("35272a") if missed else Color("162f37"),Color("974d40") if missed else EDGE)
	icon("clock",29,388,21,accent)
	txt("五令铁闸门追踪",58,382,197,30,18,PAPER,0,true)
	txt("错窗 %d 人" % missed,264,382,132,30,16,accent,2,true)
	var meal_text: String = ["分户自炊","公灶 19:00 关窗","夜窗至 20:00"][meal]
	var tram := "货运优先" if g.freight else "客车运行"
	var bridge := "南桥未通" if g.broken_bridge else "南桥已通"
	txt("%s  ·  %s  ·  %s" % [meal_text,tram,bridge],28,414,370,25,15,PAPER)
	var release := _clock(g.release)
	var arrival := _clock(g.chen_arrival) if g.chen_cross else "—"
	var pickup: String = ROUTES.get(g.chen_pickup,"无记录")
	txt("延班下班" if g.extended else "下班",26,442,89,24,14,MUTED,1)
	txt("陈铁生抵达",143,442,109,24,14,MUTED,1)
	txt("取餐渠道",273,442,126,24,14,MUTED,1)
	txt(release,26,466,89,31,20,PAPER,1,true)
	txt("→",115,466,28,29,18,MUTED,1)
	txt(arrival,143,466,109,31,20,RED if g.chen_pickup=="closed" else PAPER,1,true)
	txt("→",252,466,21,29,18,MUTED,1)
	txt(pickup,273,466,126,29,18,RED if g.chen_pickup=="closed" else PAPER,1,true)
	txt("全城跨区 %d 人，其中 %d 人无人代领" % [g.cross,g.no_proxy],28,499,370,26,15,MUTED,1)

func _remedies(ledger: Dictionary) -> void:
	var c: Dictionary = ledger.city
	var law_tip := "调整复工条款"
	var category := D.Law.SENIOR
	var option := 2 if game.state.laws[category] == 1 else 1
	var roster_tip := "复查岗位"
	if c.delivery_shortage or c.pack_shortage:
		roster_tip = "增派配送员" if c.delivery_shortage >= c.pack_shortage else "补充分装岗"
	var build_tip := "复查设施"
	if c.sick or c.care_patient:
		build_tip = "增设诊所"
	elif c.heat_ratio < 100:
		build_tip = "补建锅炉"
	elif c.delivery_shortage:
		build_tip = "通途建车棚"
	elif c.pack_shortage:
		build_tip = "扩建公灶"
	elif c.care_child:
		build_tip = "增设托育所"
	if c.window_missed:
		law_tip = "开夜窗或恢复客车"
		category = D.Law.MEAL
		option = 2
	elif c.care_patient and game.state.laws[D.Law.CARE] != 2:
		law_tip = "优先收治老幼"
		category = D.Law.CARE
		option = 2
	elif c.care_child and game.state.laws[D.Law.CARE] != 1:
		law_tip = "启用邻里拼托"
		category = D.Law.CARE
		option = 1
	var first := "law" if c.window_missed else "roster"
	if not c.window_missed:
		if c.food_shortage or c.coal < c.coal_need: first = "manifest"
		elif c.heat_ratio < 100 or c.care_patient: first = "build"
		elif c.alive == c.delivered: first = "projects"
	var tips := {
		"law":"法典  ·  "+law_tip,
		"roster":"排班  ·  "+roster_tip,
		"manifest":"空投  ·  "+("增订烟煤" if c.coal < c.coal_need else ("补充口粮" if c.food_shortage else "核对舱单")),
		"build":"建造  ·  "+build_tip,
		"projects":"工程  ·  "+("抢通南桥" if not game.state.projects[0].complete else "查看隧道")
	}
	var draft := {"category":category,"option":option,"pinned":option}
	btn("fix_"+first,"前往"+tips[first]+"  →",16,550,394,44,_jump.bind(first,ledger,draft),"gold",17)
	var n := 0
	for key: String in tips:
		if key == first:
			continue
		btn("fix_"+key,tips[key],16+(n%2)*201,602+(n>>1)*47,193,40,_jump.bind(key,ledger,draft),"normal",15)
		n += 1

func _jump(target: String, ledger: Dictionary, draft: Dictionary) -> void:
	# Open the district that could benefit most from the chosen action.
	if target == "law":
		game.open_panel("law",draft)
		return
	if target in ["build","roster"]:
		var most := -1
		var district := 0
		for r in ledger.districts:
			var impact: int = r.delivery_shortage if ledger.city.delivery_shortage >= ledger.city.pack_shortage else r.pack_shortage
			if target == "build":
				if ledger.city.sick or ledger.city.care_patient: impact = r.sick+r.care_patient
				elif ledger.city.heat_ratio < 100: impact = 100-r.heat_ratio
				elif ledger.city.delivery_shortage: impact = r.delivery_shortage
				elif ledger.city.pack_shortage: impact = r.pack_shortage
				else: impact = r.care_child
			if impact > most:
				most = impact
				district = r.district
		game.district = district
		game.plot = district*6
		var depot: bool = ledger.city.delivery_shortage > 0 and ledger.city.sick == 0 and ledger.city.care_patient == 0 and ledger.city.heat_ratio == 100
		var order := [2,3,0,1,4,5] if depot else [0,1,2,3,4,5]
		for lot in order:
			if game.state.plots[district*6+lot].kind == D.Building.EMPTY:
				game.plot = district*6+lot
				break
	elif target == "projects":
		game.project = int(game.state.projects[0].complete)
	game.open_panel(target)
