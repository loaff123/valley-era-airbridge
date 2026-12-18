extends "res://scripts/ui/ui_kit.gd"
## ETA is conditional on keeping the current shifts, crew, bridge and material supply.
const STAGE := [["震断待修","架设栈桥","中跨吊装","已通车"],["塌方封堵","清障支护","掘进清运","已贯通"]]
const STEPS := [-5,-1,1,5]
const SUFFIX := ["m5","m1","p1","p5"]
const SITES := [Vector3(0,2,31),Vector3(55,5,-73)]


func render() -> void:
	var s: S = game.state
	for i in 2:
		_card(s,i,2+i*295)
	var bridge: bool = s.projects[0].complete
	icon("projects",18,601,21,GOLD)
	txt("通车后配送损耗解除，隧道施工效率恢复。" if bridge else "南桥未通，配送 −12%，隧道工效 −25%。",47,596,362,30,15,PAPER)
	txt("通桥后跨岸客车 28→18 分钟，步行 55→40 分钟。",16,627,394,29,15,MUTED)
	if s.difficulty==D.Difficulty.SANDBOX or s.day>14:
		txt("无尽经营  ·  工期按现有班次、人力和不断供估算",16,659,394,30,15,MINT)
	else:
		txt("主线目标  ·  第 14 日 19:00 前贯通东岭隧道",16,659,394,30,16,GOLD,0,true)


func _card(s: S,i: int,y: int) -> void:
	var p: Dictionary = s.projects[i]
	var goal: Dictionary = D.PROJECTS[i]
	var active: bool = game.project==i
	var done: bool = p.complete
	var tint: Color = MINT if done else GOLD
	box(16,y,394,285,TILE,GOLD if active else EDGE)
	var stage: String = STAGE[i][p.stage]
	if p.stage==0 and p.hours>0: stage = "抢修中" if i==0 else "清障中"
	txt(goal.name,30,y+9,127,34,21,PAPER,0,true)
	txt(stage,159,y+11,112,30,16,tint,0,true)
	btn("locate_%d"%i,"定位镜头",301,y+10,96,32,_locate.bind(i),"normal",14)
	var ratio:float = float(p.hours)/goal.hours
	txt("有效工时   %d / %d"%[p.hours,goal.hours],30,y+47,251,28,16)
	txt("%d%%"%floori(ratio*100.),292,y+47,104,28,16,tint,2,true)
	bar(30,y+80,366,8,ratio,tint)
	icon("materials",30,y+101,21,MUTED)
	txt("建材  %d / %d"%[p.materials,goal.materials],59,y+96,149,30,15,PAPER)
	icon("parts",232,y+101,21,MUTED)
	txt("组件  %d / %d"%[p.parts,goal.parts],261,y+96,135,30,15,PAPER)
	line(30,y+132,366)
	txt("在岗 %d 人    其中技工 %d 人"%[p.staff,p.graduates],30,y+138,270,30,15,PAPER)
	txt("工效 +%d"%p.graduates,297,y+138,99,30,15,MINT if p.graduates>0 else MUTED,2)
	txt("派驻  %d"%p.target,30,y+172,111,38,18,PAPER,0,true)
	for k in 4:
		var n: int = STEPS[k]
		var target := clampi(p.target+n,0,600)
		var order := {"type":"project","project":i,"target":target}
		var b := btn("project_%d_%s"%[i,SUFFIX[k]],"%+d"%n,145+64*k,y+172,59,38,game.command.bind(order))
		b.disabled = done or target==p.target
	if done:
		txt("工程竣工，工程队已返回街区。",30,y+223,366,40,16,MINT)
		return
	# Match the engine's stage rounding. The next payment can already be funded.
	var stage_no: int = p.stage+1
	var materials := ceili(goal.materials*stage_no/3.)-int(p.materials)
	var parts := floori(goal.parts*stage_no/3.)-int(p.parts)
	var enough := materials<=s.materials and parts<=s.parts
	var deposit := "本段已备料" if materials+parts==0 else "本段还需 %d 材、%d 组件"%[materials,parts]
	var note := deposit+"  ·  "+"库存不足，工程将停工" if not enough else deposit+"  ·  每名技工按两人计"
	txt(note,30,y+216,366,27,14,MUTED if enough else RED)
	var finish := _estimate(s,i)
	if finish<0:
		txt("暂无工期  ·  需先安排工程队上岗",30,y+244,366,30,15,MUTED)
	else:
		var late := finish>14 and s.difficulty!=D.Difficulty.SANDBOX and s.day<=14
		txt("照现有工效且不断供，预计第 %d 日完工"%finish,30,y+244,366,30,16,RED if late else MINT,0,true)


func _estimate(s: S,i:int) -> int:
	var p: Dictionary = s.projects[i]
	var crew: int = p.staff+p.graduates
	if crew==0: return -1
	var pace := 75 if i==1 and not s.projects[0].complete else 100
	var unpaid: int = (D.PROJECTS[i].hours-p.hours)*6000-p.progress
	var minutes := ceili(float(unpaid)/(pace*crew))
	var hour := s.hour
	var day := s.day
	var start := s.segment_minute
	while minutes>0:
		if hour>=7 and hour<17:
			minutes -= 60-start
		elif s.laws[D.Law.SHIFT]==2 and (hour>=20 or hour<6):
			minutes -= (60-start)>>1
		start = 0
		hour += 1
		if hour==24:
			day += 1
			hour = 0
	return day


func _locate(i:int) -> void:
	game.project = i
	game.focus(SITES[i],62.)
	redraw()
