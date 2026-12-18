extends "res://scripts/ui/ui_kit.gd"
## Each plate and caption is driven by one immutable family event, including replays.
const Print=preload("res://scripts/ui/family_print.gd")
const STOCK=Color("ebddbd")
const RULE=Color("b6a783")
const NOTE=Color("535849")
const RUST=Color("973a2d")
const MOSS=Color("246354")
const ROUTES={"home":"住址领取","night":"随班夜窗","family":"家人代领","station":"站台取餐","ring":"环线车代取","closed":"铁闸关闭"}
const JOBS=["待命","维生岗","居家陪护","照看幼儿","桥梁工程","隧道工程","设施岗","分装岗","配送岗","病休","病亡","轮休","在校","居家","夜窗值班"]
const DEST=["build","law","law","build","projects"]
const ACTIONS=["安排托育","调整法典","查看教育法","增设诊所","查看工程"]

func render() -> void:
	var ev:Dictionary=game.state.events[game.event_index]
	var who:=0
	for i in D.FAMILIES.size():
		if D.FAMILIES[i].household==ev.household_id: who=i
	var resolved:bool=ev.resolved
	var accent:=MOSS if resolved else RUST
	var copy:=_caption(who,ev)
	box(440,94,720,712,INK,EDGE,6,true)
	line(456,94,688,2,GOLD)
	icon("seal",465,111,32,Color("ffe8b4"))
	txt("河谷纪事   /   家庭回访",507,109,275,36,18,PAPER,0,true)
	txt("第 %d 日   %02d:%02d    ·    %s" % [ev.day,ev.hour,ev.minute,D.DISTRICTS[ev.district]],782,109,289,36,16,MUTED,2)
	btn("evtClose","×",1090,106,44,42,game.close_modal,"quiet",26)
	box(456,157,688,564,STOCK,Color("caba94"),3)
	var picture:=Print.new()
	picture.family=who
	picture.resolved=resolved
	picture.clip_contents=true
	put(picture,464,165,672,264)
	txt("%s   /   %s" % [ev.family,"困境已化解" if resolved else "困境记录"],488,443,288,30,16,accent,0,true)
	txt("家庭档案   %03d     ·     居民   %04d" % [ev.household_id,ev.person_id],776,443,336,30,15,NOTE,2)
	txt(ev.title,486,474,616,55,32,INK,0,true).name="evtTitle"
	line(488,539,624,1,RULE)
	txt(copy[0],488,552,624,34,19,INK)
	txt(copy[1],488,589,624,34,19,INK)
	box(488,642,624,52,Color("e1cfa9"),Color("ceba94"),4)
	line(488,642,4,52,accent)
	txt(copy[2],506,647,591,42,17,accent,0,true).name="evtEvidence"
	btn("evtFocus","定位%s街区" % D.DISTRICTS[ev.district],464,740,184,46,_locate.bind(ev.district))
	btn("evtHide","收起回访",664,740,166,46,game.close_modal,"quiet")
	btn("evtAction","回到街区" if resolved else ACTIONS[who],888,740,248,46,_act.bind(who,ev),"gold",18)

func _caption(who:int,ev:Dictionary) -> Array:
	var facts:Dictionary=ev.evidence
	var yes:bool=ev.resolved
	match who:
		0:
			return [
				"林致远又握住了车把。这一班，他能把热饭送到街坊手里。" if yes else "小安还离不开人。林致远放下车把，留在家里照看孩子。",
				"小安有人照看，配送名单上也就多了一位熟手。" if yes else "照护岗占用了一名成人。这一班，林致远无法外出配送。",
				"林致远  ·  %s       林阿婆  ·  %s       小安  ·  %04d" % [JOBS[ev.duty],JOBS[facts.grandmother],facts.child]]
		1:
			var at:="%02d:%02d" % [floori(facts.arrival/60.),int(facts.arrival)%60]
			var route:String=ROUTES[facts.pickup]
			var workplace:String=D.DISTRICTS[facts.work_district]
			var home:String=D.DISTRICTS[ev.district]
			return [
				"陈铁生从%s下班，回到%s时是 %s。" % [workplace,home,at],
				"靠着%s，他的搪瓷碗里还有一份热饭。" % route if yes else "全户在岗，无人代领。公灶在 19:00 落闸，他只带回了空碗。",
				"抵达  %s      ·      %s      ·      %s" % [at,route,"错过窗口" if facts.missed_window else "领到晚饭"]]
		2:
			return [
				"赵明珠拿到了结业证，从今天起可以作为技工参加工程。" if yes else "赵明珠把课本搁在了分拣台旁。这一天，她在分装岗上度过。",
				"南钢桥已经通车。桥那头，还有她可以去的地方。" if facts.bridge else "南钢桥仍未修通。眼下跨岸调度还得绕行北桥。",
				"青年技训  ·  %s       南钢桥  ·  %s       父亲赵建国  ·  %04d" % ["已结业" if facts.graduate else "未结业","通车" if facts.bridge else "未通",facts.father]]
		3:
			return [
				"周家的病人住进了诊所。床边的照护工作终于有人接手。" if yes else "周家的病人还在家里，家中一名成人要留下陪护。",
				"这一班，周婉清和家里另一位成人都不用再居家陪护。" if yes else "诊所的床位和在岗人员，决定了家里何时能有人腾出手。",
				"病患  %04d      ·      %s      ·      周婉清  %s" % [facts.patient,"已入院" if facts.admitted else "在家照护",JOBS[ev.duty]]]
		_:
			return [
				"隧道那边传来了一声汽笛。孙师傅等到铁路通了。" if yes else "电车先运货。这一晚，孙师傅没能吃上晚饭。",
				"今晚他领到了饭。城外的列车也有了进山的路。" if yes else "这份记录只记下当晚的结果。漏餐还要结合全城账本查明。",
				"气温  %d°C      ·      %s      ·      东岭隧道  %s" % [facts.temperature,"货运优先" if facts.freight else "保留客运","贯通" if facts.tunnel else "未通"]]

func _locate(d:int) -> void:
	game.district=d
	game.close_modal()
	game.close_panel()
	game.focus(game.world.hubs[d],42.)

func _act(who:int,ev:Dictionary) -> void:
	if ev.resolved:
		_locate(ev.district)
		return
	game.district=ev.district
	game.plot=ev.district*6
	for i in range(game.plot,game.plot+6):
		if game.state.plots[i].kind==0:
			game.plot=i
			break
	game.project=1
	game.close_modal()
	if who in [1,2]:
		game.open_panel("law",{"category":D.Law.MEAL if who==1 else D.Law.EDUCATION})
	else:
		game.open_panel(DEST[who])

