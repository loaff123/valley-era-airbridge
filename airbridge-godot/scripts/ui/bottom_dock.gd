extends "res://scripts/ui/ui_kit.gd"
const KEYS=["build","roster","law","manifest","projects","diagnose","chronicle"]
func render() -> void:
	box(12,842,151,50,GLASS,EDGE,6,true)
	for i in 2:
		var p:=btn(["log","help"][i],"",17+71*i,846,66,42,[game.messages,game.system.bind(2)][i],"quiet")
		p.tooltip_text=["调度日志","快捷键与规则  F1"][i]
		icon(["bell","help"][i],37+71*i,854,25,PAPER)
	line(87,851,1,31)
	box(192,837,1216,57,GLASS,EDGE,6,true).mouse_filter=MOUSE_FILTER_STOP
	for i in 7:
		var x:=200+i*137
		var active:bool=game.panel_key==KEYS[i]
		btn("dock_"+KEYS[i],"",x,843,132,45,game.toggle_panel.bind(KEYS[i]),"selected" if active else "quiet")
		icon(KEYS[i],x+10,853,25,GOLD)
		txt(["建造","排班","法典","空投","工程","诊断","纪事"][i],x+44,844,53,43,19,PAPER,0,true)
		box(x+98,854,23,23,Color("11222c"),EDGE,4)
		txt(["B","R","L","M","P","V","H"][i],x+98,854,23,23,14,MUTED,1)
		if i<6: line(x+134,854,1,24)
	btn("fast","",1166,843,235,45,game.toggle_fast,"gold")
	icon("pause" if game.fast else "fast",1180,852,26,INK)
	txt("中断快进" if game.fast else "快进至晚饭",1216,843,138,45,19,INK,0,true)
	txt("[ F ]",1350,843,39,45,16,INK,1)
	box(1423,842,166,50,GLASS,EDGE,6,true)
	for i in 4:
		var p:=btn("camera_"+str(i),["↻","−","+",""][i],1427+39*i,846,39,42,game.camera_action.bind(i),"quiet",22)
		p.tooltip_text=["旋转视角  Q / E","拉远","拉近","复位  Home"][i]
	icon("reset",1553,856,22,PAPER)
	if game.guide and not game.top.weather_open and game.panel_key=="":
		var y:=98
		box(22,y,318,212,GLASS,EDGE,6,true).mouse_filter=MOUSE_FILTER_STOP
		line(22,y+16,3,25,GOLD)
		txt("首日调度指引",42,y+9,234,36,20,GOLD,0,true)
		btn("guide_close","×",292,y+8,34,34,game.dismiss,"quiet",23)
		line(40,y+49,275)
		var hints:=["照护占用人手，预计送达 %s 份。"%game.number(game.forecast.city.delivered),"在法典预览四区复工前后的送达。","空投选组件，派人抢修南钢桥。"]
		for i in 3:
			txt("0%d"%(i+1),39,y+59+i*48,34,29,15,GOLD,0,true)
			txt(hints[i],75,y+53+i*48,253,46,15,PAPER)

