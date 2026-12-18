extends "res://scripts/ui/ui_kit.gd"
## Clicking a slot cycles immediately. Its five direct selectors issue the same command.
const GOODS := ["口粮","烟煤","建材","医药","组件"]
const KEYS := ["food","coal","materials","medicine","parts"]
const COLORS := [GOLD,Color("b0b9ce"),Color("eca676"),MINT,Color("8abfe6")]
var page := 0


func snapshot() -> Dictionary:
	return {"page":page}


func restore(data:Dictionary) -> void:
	page = maxi(0,int(data.get("page",0)))


func render() -> void:
	var s: S = game.state
	var day: int = s.day + int(s.hour>=12)
	while not D.flight(day):
		day += 1
	box(16,2,394,91)
	icon("manifest",32,20,48,GOLD)
	txt("下一班  ·  第 %d 日 12:00"%day,94,11,303,36,20,PAPER,0,true)
	var cycle := floori((s.day-1)/14.0)*14
	txt("第 %d、%d 日大暴雪停飞"%[cycle+11,cycle+13],94,50,303,29,16,RED,0,true)
	txt("5 格 × 4 吨",16,100,184,33,18,PAPER,0,true)
	txt("20 / 20 吨",208,100,202,33,17,GOLD,2,true)
	for i in D.SLOTS:
		var current: int = s.manifest[i]
		var y := 140+51*i
		var x := 16+79*i
		line(x,133,76,3,COLORS[current])
		btn("slot_%d"%i,"",16,y,159,45,_assign.bind(i,(current+1)%D.CARGO.size()))
		txt("%02d"%(i+1),24,y,24,45,14,MUTED,1)
		icon(KEYS[current],53,y+11,22,COLORS[current])
		txt("%s +%d"%[GOODS[current],D.DROP[current]],80,y,92,45,15,PAPER,0,true)
		for k in D.CARGO.size():
			var b := btn("cargo_%d_%d"%[i,k],GOODS[k],184+46*k,y,42,45,_assign.bind(i,k),"selected" if current==k else "normal",15)
			b.tooltip_text = "%s  ·  每格 +%d"%[D.CARGO[k],D.DROP[k]]
	txt("点左侧轮换，或点右侧货品直换，立即生效。",16,394,394,28,15,MUTED)
	box(16,430,394,103)
	txt("本班预计入库",29,434,185,28,16,PAPER,0,true)
	txt("持续沿用至下次改单",206,434,190,28,14,MUTED,2)
	for i in 5:
		var x := 24+76*i
		var amount: int = s.manifest.count(i)*D.DROP[i]
		icon(KEYS[i],x+9,469,18,COLORS[i])
		txt(GOODS[i],x+33,465,39,25,14,MUTED)
		txt("+%d"%amount,x,491,74,33,18,COLORS[i] if amount else MUTED,1,true)
	_history(s.drops)


func _history(drops:Array) -> void:
	var pages := maxi(1,ceili(drops.size()/3.))
	page = clampi(page,0,pages-1)
	txt("空投记录  ·  %d 班"%drops.size(),16,544,208,36,17,PAPER,0,true)
	if pages>1:
		btn("drops_prior","‹",258,546,37,32,_flip.bind(-1),"normal",20).disabled = page==0
		txt("%d / %d"%[page+1,pages],296,544,74,36,14,MUTED,1)
		btn("drops_next","›",373,546,37,32,_flip.bind(1),"normal",20).disabled = page==pages-1
	line(16,585,394)
	if drops.is_empty():
		txt("首班尚未抵达  ·  每个可飞的奇数日中午投放",16,602,394,38,15,MUTED,1)
	for i in 3:
		var j := drops.size()-1-page*3-i
		if j<0: break
		var drop: Dictionary = drops[j]
		var goods := PackedStringArray()
		for k in 5:
			var n: int = drop.slots.count(k)*D.DROP[k]
			if n>0:
				goods.append("%s%d"%[["粮","煤","材","药","件"][k],n])
		txt("第 %d 日"%drop.day,16,589+i*32,91,32,15,MUTED)
		txt("  ·  ".join(goods),105,589+i*32,305,32,15,PAPER,2)


func _flip(step:int) -> void:
	page += step
	redraw()


func _assign(slot:int,kind:int) -> void:
	var target: PackedInt32Array = game.state.manifest.duplicate()
	if target[slot]==kind: return
	target[slot] = kind
	game.command({"type":"manifest","slots":target})
