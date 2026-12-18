extends "res://scripts/ui/ui_kit.gd"
var modes:=false
func render() -> void:
	var wash:=GradientTexture2D.new()
	wash.gradient=Gradient.new()
	wash.gradient.colors=PackedColorArray([Color("081b26fe"),Color("0c222fee"),Color("0b202ed3"),Color("0c212913"),Color("071a2100")])
	wash.gradient.offsets=PackedFloat32Array([0.,.23,.53,.89,1.])
	var canvas:=TextureRect.new()
	canvas.texture=wash
	canvas.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	put(canvas,0,0,1030,900)
	line(49,44,1,812,Color("a997705e"))
	for y in [44,855]:
		line(49,y,44,1,Color("d2b487"))
		line(46,y-3,7,7,GOLD)
	icon("seal",101,92,104,Color("ffe8b4"))
	txt("河  谷  市  应  急  调  度  局",226,110,365,32,20,PAPER,0,true)
	txt("M U N I C I P A L    D I S P A T C H",227,146,370,25,14,GOLD)
	txt("河谷纪元：空桥",93,204,625,113,76,PAPER,0,true)
	txt("V A L L E Y   E R A    ·    A I R B R I D G E",104,312,555,36,21,GOLD)
	line(104,366,486,1,Color("9c8867"))
	line(104,364,61,4,GOLD)
	if not modes:
		txt("地震切断了山路，2,400 名居民困守河谷。\n你签下的每一道法令，都会改写每一户人家的晚饭与命运。",104,389,615,85,20,PAPER)
		var info:Dictionary=game.recent
		var cont:=btn("continue_game","",104,518,392,64,game.continue_game,"gold" if info else "normal")
		cont.disabled=info.is_empty()
		txt("继续调度",127,518,155,64,22,INK if info else MUTED,0,true)
		txt(info.get("date","暂无存档"),275,518,196,64,16,INK if info else MUTED,2)
		btn("start","",104,595,392,64,game.show_modes,"normal" if info else "gold")
		txt("新的一局",127,595,245,64,22,PAPER if info else INK,0,true)
		icon("arrow",443,613,28,GOLD if info else INK)
		btn("title_settings","设置与指南",104,675,210,53,game.system.bind(1),"normal",18)
		btn("quit","退出游戏",327,675,169,53,game.ask_quit,"quiet",18)
	else:
		txt("选择调度模式",104,387,320,40,22,PAPER,0,true)
		var titles:=["标准调度","严苛寒冬","无尽沙盒"]
		var details:=["14 日脱困主线   ·   推荐首次游玩","初始库存紧缺   ·   极寒 −28°C","自由试验   ·   无失败判定"]
		for i in 3:
			var y:=450+i*90
			btn("mode_"+str(i),"",104,y,532,76,game.new_game.bind(i),"gold" if i==0 else "normal")
			icon(["projects","snow","settings"][i],125,y+22,32,INK if i==0 else GOLD)
			txt(titles[i],177,y,120,76,22,INK if i==0 else PAPER,0,true)
			txt(details[i],301,y,316,76,17,INK if i==0 else MUTED)
		btn("title_back","返回标题",104,735,172,46,game.to_title)
	txt("河谷调度手册      /      第一卷     ·     震后十四日",104,812,558,34,14,MUTED)

