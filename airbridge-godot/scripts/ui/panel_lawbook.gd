extends "res://scripts/ui/ui_kit.gd"
## A click pins a draft. Passing across another card en route to the seal
## briefly previews it, then restores the pinned draft before signing.

const CATEGORIES := ["老人复工", "供灶领餐", "班次工时", "电车客货", "照护医疗", "青年教育"]
const RULES := [
	["老人留在家中，可照看自家幼儿。", "家有幼儿或需照护者可豁免，其余老人复工。", "健康老人参加轻岗，家中幼儿改由成人照看。"],
	["分装效率降 15%，基础耗煤增 30%，随到随领。", "分装效率增 20%，基础耗煤降 30%，19:00 关窗。", "夜窗延至 20:00，每区另需 4 名灶厨和 2 份煤。"],
	["日间作业，18:00 下班，保留通常运力。", "运力增 10%，18:40 下班，部分工人次日轮休。", "夜间 20:00 至次日 06:00，工程和生产按半效运作。"],
	["客货常规运行，晚归时可在站台取餐。", "配送运力增 15%，末班客车停驶。", "配送运力降 7%，跨区工人免除延班疲劳。"],
	["病患在家由家人陪护，诊所优先收治青壮年。", "相邻家庭合并看护幼儿，诊所先收青壮年。", "诊所先收幼儿与老人，让陪护家人有机会返岗。"],
	["学龄孩子停课，不进分装岗，也不累计课日。", "每天 19:00 记录课日，第 10 日 07:00 考核。", "未结业学生参与分拣，效率相当于成人的六成。"]
]
const CONSEQUENCES := [
	["老人能替家人看孩子，但能上分装岗的人少了。\n若分装不足，试试只让无照护负担的老人复工。",
	 "老人接手分装，成人有机会腾出手跑配送。\n家有幼儿的老人继续照看孩子，保留家庭人力。",
	 "老人都去上工，部分配送员就得回家看孩子。\n先建托育所或启用拼托，再看各区送达变化。"],
	["晚归也能领粮，但入冬后供暖更费煤。\n可在坡麓建煤窖，或把空投的一格改装烟煤。",
	 "延班跨区又停客车，桥断且无人代领会错窗。\n恢复客车可在站台取餐，通桥后由环线车代取。",
	 "晚归者可随班转餐，避开 19:00 的铁闸。\n灶厨先于工程队排班，人手不足会挤占其他岗位。"],
	["常规班能赶上集中公灶。17:00 锁定下班班次，\n之后改签不改变当日已排定的下班时刻。",
	 "集中公灶 19:00 关窗。停客车又断桥，晚归会错窗。\n可开夜窗、恢复客车站台取餐，或通桥让环线代取。",
	 "夜班不补当日漏餐，生产增加也会带来轮休。\n关注次日配送岗，避免疲劳拖慢晚饭。"],
	["客车恢复后，延班工人可在站台领取留餐。\n货运加成取消，宜补配送岗或在通途建车棚。",
	 "延班后赶不及 19:00 铁闸，桥断又无人代领会挨饿。\n恢复客车可在站台取餐，通桥后由环线车代取。",
	 "跨区工人有客车回家，晚归可在站台取餐。\n运力下降，先确认各区没有新的配送缺口。"],
	["老幼未能入院时，家中的成人可能无法上工。\n若居家陪护过多，可建诊所或优先收治老幼。",
	 "成人可能从育儿岗回到配送岗。\n拼托只缓解幼儿照看，病患仍需家人陪护。",
	 "收治老幼可释放陪护成人，其他患者可能等得更久。\n先确认诊所已有在岗人员，也要备足药品。"],
	["停课不增加课日，也不能补充分装人手。\n要培养技工，第 10 日考核前需至少 5 天复课。",
	 "考核时仍须复课且累计满 5 天，每区最多 6 人结业。\n结业青年在工程队可贡献双倍工时。",
	 "分拣增加患病风险，轻劳期间不累计课日。\n若错过第 10 日考核，将失去本局培养技工的机会。"]
]
var category := 0
var option := -1
var pinned := -1
var tags: Array[Label] = []
var accents: Array[ColorRect] = []
var after_labels: Array[Label] = []
var gains: Array[Label] = []
var caution: Label
var intent: Label
var sign_button: Button
var heading: Label

func snapshot() -> Dictionary:
	return {"category":category, "option":option, "pinned":pinned}

func restore(data: Dictionary) -> void:
	category = clampi(int(data.get("category",0)),0,5)
	option = clampi(int(data.get("option",-1)),-1,2)
	pinned = clampi(int(data.get("pinned",-1)),-1,2)

func _category(index: int) -> void:
	if index == category:
		return
	category = index
	option = -1
	pinned = -1
	game.redraw()

func _pin(index: int) -> void:
	pinned = index
	_show_option(index)

func _leave(index: int) -> void:
	if option == index and pinned >= 0 and option != pinned and is_inside_tree() and is_instance_valid(sign_button) and sign_button.is_inside_tree():
		_show_option(pinned)

func _sign() -> void:
	# The action must always match the visible draft, even on a restored save.
	if game.command({"type":"law", "category":category, "option":option}):
		game.stamp()

func _values(ledger: Dictionary) -> Array:
	var city: Dictionary = ledger.city
	# Day 10's graduation check is before dinner. Only prior dinners count.
	var trained: int = ledger.graduates
	if ledger.day < 10:
		trained = game.state.school_days + int(ledger.laws[D.Law.EDUCATION] == 1)
	return [city.delivered,city.window_missed,city.care_child+city.care_patient,city.coal,city.heat_ratio,trained]

func _value_text(index: int, amount: int) -> String:
	if index == 4:
		return str(amount)+"%"
	if index == 5 and game.forecast.day < 10:
		return str(amount)+" 天"
	return str(amount)

func _show_option(index: int) -> void:
	if not is_instance_valid(sign_button) or not sign_button.is_inside_tree():
		return
	option = index
	var active: int = game.state.laws[category]
	var candidate: Dictionary = game.preview_law(category,index)
	var projected: bool = not candidate.is_empty() and candidate.get("ok",false) == true
	var can_sign: bool = projected and game.state.cooldown==0
	for i in 3:
		var tone := MINT if i == active else (GOLD if i == index else MUTED)
		tags[i].text = "施行中" if i == active else (("已选定" if pinned == i else "预览") if i == index else "")
		tags[i].add_theme_color_override("font_color",tone)
		accents[i].color = tone if i == active or i == index else EDGE
	caution.text = CONSEQUENCES[category][index]
	if category == D.Law.EDUCATION and (game.state.day > 10 or (game.state.day == 10 and game.state.hour >= 7)):
		caution.text = "第 10 日考核已结束，本局共有 %d 人结业。\n此后改签只影响未结业学生的安排。" % game.state.youth_grad.count(1)
	var before := _values(game.forecast)
	var after := _values(candidate) if projected else before
	heading.text = "签后" if can_sign else ("解锁签" if projected else "待签")
	for i in after.size():
		var delta: int = after[i] - before[i]
		var tone := MUTED
		if delta != 0:
			tone = MINT if (delta > 0) == (i in [0,4,5]) else RED
		after_labels[i].text = _value_text(i,after[i]) if projected else "—"
		after_labels[i].add_theme_color_override("font_color",PAPER if delta == 0 else tone)
		gains[i].text = "%+d" % delta if delta != 0 else "—"
		gains[i].add_theme_color_override("font_color",tone)
	sign_button.disabled = not can_sign
	if can_sign:
		sign_button.text = "盖章颁布《"+D.LAWS[category][index]+"》"
		intent.text = "签署后，全城所有类别须等 6 小时才能改签。"
	elif projected:
		sign_button.text = "冷却中  ·  暂不可颁布"
		intent.text = "按冷却结束时立即签署预估，不会自动颁布。"
	elif index == active:
		sign_button.text = "本条已施行"
		intent.text = "选择同类其他条文，在地图上比较四区得失。"
	else:
		sign_button.text = "暂不可颁布"
		intent.text = "下一餐结算前无法再签，当前法令继续生效。" if game.state.cooldown > 0 else "本局已结束。"

func render() -> void:
	var s: S = game.state
	tags.clear()
	accents.clear()
	after_labels.clear()
	gains.clear()
	icon("clock",16,5,20,MUTED)
	txt("全城共用冷却",44,1,132,28,15,MUTED)
	var cool := s.cooldown
	var status := "可立即签署" if cool == 0 else "还需 %d 小时 %02d 分" % [floori(cool/60.0),cool%60]
	txt(status,189,0,220,30,16,MINT if cool == 0 else GOLD,2,true)
	for i in 6:
		btn("law_cat_%d" % i,CATEGORIES[i],16+(i%3)*134,37+floori(i/3.0)*38,126,33,
			_category.bind(i),"selected" if i == category else "normal",16)
	if option == -1:
		option = 1 if s.laws[category] == 0 else 0
	for i in 3:
		var y := 123+i*63
		var card := btn("law_option_%d" % i,"",16,y,394,57,_pin.bind(i))
		card.mouse_entered.connect(_show_option.bind(i))
		card.mouse_exited.connect(_leave.bind(i))
		accents.append(line(17,y+6,3,45,EDGE))
		txt(D.LAWS[category][i],30,y+2,288,28,18,PAPER,0,true)
		tags.append(txt("",318,y+2,78,28,15,MUTED,2,true))
		txt(RULES[category][i],30,y+30,368,24,14,MUTED)
	line(16,322,4,46,GOLD)
	caution = txt("",31,318,379,54,15,PAPER)
	box(16,384,394,228,Color("122934"),EDGE)
	txt("第 %d 日晚饭" % game.forecast.day,31,390,123,27,15,GOLD,0,true)
	txt("现行",155,390,65,27,15,MUTED,2)
	heading = txt("",252,390,69,27,15,MUTED,2)
	txt("增减",327,390,66,27,15,MUTED,2)
	line(30,422,364,1)
	var fields := ["晚饭送达","铁闸错窗","居家照护成人","当日耗煤","平均供暖","技训课日" if game.forecast.day < 10 else "结业人数"]
	var before := _values(game.forecast)
	for i in 6:
		var y := 426 + 30*i
		var px := 19 if i == 0 else 16
		txt(fields[i],31,y,119,29,16,PAPER if i == 0 else MUTED,0,i == 0)
		txt(_value_text(i,before[i]),152,y,68,29,px,PAPER,2,i == 0)
		txt("→",225,y,25,29,16,EDGE,1)
		after_labels.append(txt("",252,y,69,29,px,PAPER,2,true))
		gains.append(txt("",327,y,66,29,16,MUTED,2,true))
	intent = txt("",16,616,394,26,14,MUTED,1)
	sign_button = btn("law_sign","",16,648,394,44,_sign,"gold",18)
	_show_option(option)
