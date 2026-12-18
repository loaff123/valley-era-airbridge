extends "res://scripts/ui/ui_kit.gd"
## The site selector and its estimates always read the command's actual target.
const Work = preload("res://scripts/sim/sim_production.gd")
const SHORT := ["空地","托育","公灶","车棚","锅炉","诊所","温室","回收","煤窖"]
const ZONE := ["街心核心","通途临路","坡麓边缘"]
const NOTES := [
	["托育、公灶、锅炉与诊所效率 +15%，锅炉日省 1 煤。","煤窖或回收厂开工满一白班，粉尘致病风险 +4%。"],
	["公灶、车棚与诊所效率 +20%。","任一上岗，本区跨区通勤缩短 5 分钟，不叠加。"],
	["温室、煤窖、回收厂产出 +15%，无粉尘惩罚。","坡路难行，托育与诊所服务效率 −10%。"]
]
const EFFECT := ["","照看幼儿，释放家长","扩充分装，日耗 2 煤","增加运力，雨雪减速减半","供暖防寒，保护温室","收治病人，释放陪护","生产口粮，断暖低温减产","回收建材，可改制组件","供应燃煤，维持供暖"]
const STEPS := [-10,-1,1,10]


# Enamel pictograms match the eight building silhouettes, even at small sizes.
class Facade extends Control:
	var kind: int
	var ink: Color

	func _stroke(points: PackedVector2Array) -> void:
		draw_polyline(points,ink,1.7,true)

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE*size.x/36.)
		_stroke([Vector2(2,32),Vector2(34,32)])
		match kind:
			1:
				_stroke([Vector2(2,16),Vector2(15,5),Vector2(28,16)])
				draw_rect(Rect2(6,14,18,18),ink,false,1.6)
				draw_rect(Rect2(11,20,6,12),ink,false,1.6)
				_stroke([Vector2(31,32),Vector2(31,10),Vector2(27,9),Vector2(31,6),Vector2(31,10)])
			2:
				_stroke([Vector2(4,20),Vector2(9,29),Vector2(26,29),Vector2(31,20),Vector2(4,20)])
				for i in [10,18,26]:
					_stroke([Vector2(i,15),Vector2(i+2,11),Vector2(i,7),Vector2(i+1,4)])
			3:
				draw_rect(Rect2(2,9,20,16),ink,false,1.6)
				_stroke([Vector2(22,14),Vector2(28,14),Vector2(33,20),Vector2(33,25),Vector2(22,25)])
				for i in [9,27]:
					draw_circle(Vector2(i,28),3,ink,false,1.6,true)
			4:
				_stroke([Vector2(5,32),Vector2(7,5),Vector2(12,5),Vector2(14,32)])
				_stroke([Vector2(6,10),Vector2(13,10)])
				draw_circle(Vector2(24,23),8,ink,false,1.6,true)
				_stroke([Vector2(24,23),Vector2(27,19)])
			5:
				draw_rect(Rect2(5,8,26,24),ink,false,1.6)
				draw_rect(Rect2(16,12,4,14),ink)
				draw_rect(Rect2(11,17,14,4),ink)
			6:
				for i in [10,25]:
					draw_arc(Vector2(i,17),7.5,PI,TAU,16,ink,1.6,true)
					_stroke([Vector2(i,10),Vector2(i,32)])
				for i in [3,18,32]:
					_stroke([Vector2(i,17),Vector2(i,32)])
				_stroke([Vector2(3,21),Vector2(32,21)])
			7:
				draw_rect(Rect2(2,6,32,5),ink,false,1.6)
				for i in [6,30]:
					_stroke([Vector2(i,11),Vector2(i,32)])
				_stroke([Vector2(18,11),Vector2(18,17),Vector2(20,19),Vector2(18,22),Vector2(16,20)])
				draw_rect(Rect2(11,26,14,6),ink,false,1.6)
			8:
				_stroke([Vector2(3,32),Vector2(15,6),Vector2(22,6),Vector2(27,32)])
				draw_circle(Vector2(19,8),5,ink,false,1.6,true)
				for y in [17,22,27]:
					_stroke([Vector2(10,y),Vector2(24,y)])
				_stroke([Vector2(23,6),Vector2(34,23)])


func _mark(kind: int, x: int, y: int, side: int, tint: Color) -> void:
	var mark := Facade.new()
	mark.kind = kind
	mark.ink = tint
	mark.position = Vector2(x,y)
	mark.size = Vector2.ONE*side
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mark)


func render() -> void:
	var s: S = game.state
	var id: int = game.plot
	var d := floori(id / 6.0)
	var z: int = D.ZONES[id%6]
	for i in 4:
		btn("build_district_%d"%i,D.DISTRICTS[i],16+100*i,2,94,34,_district.bind(i),"selected" if i==d else "normal")
	for i in 6:
		var lot := d*6+i
		var p: Dictionary = s.plots[lot]
		var x := 16+i*66
		var flag: String = "施工" if p.remaining>0 else SHORT[p.kind]
		btn("plot_%d"%lot,"",x,43,62,52,_select.bind(lot),"selected" if id==lot else "quiet")
		txt("%02d"%(lot+1),x,44,62,24,15,GOLD if id==lot else MUTED,1,true)
		txt(flag,x,68,62,24,15,MINT if p.kind==0 else PAPER,1)
	var tint: Color = [GOLD,Color("e7a063"),Color("93cbe1")][z]
	box(16,104,394,94,TILE,EDGE)
	line(16,112,3,78,tint)
	txt("%s  ·  %02d  /  %s"%[D.DISTRICTS[d],id+1,ZONE[z]],30,109,268,28,18,tint,0,true)
	btn("locate_site","定位",340,109,58,28,game.focus.bind(game.world.plots[id],46.),"quiet",14)
	txt(NOTES[z][0],30,141,372,24,14)
	txt(NOTES[z][1],30,165,372,24,14,RED if z==0 else MUTED)
	var site: Dictionary = s.plots[id]
	if site.kind == 0:
		_catalog(s,id)
	else:
		_manage(s,id,site)


func _select(id: int) -> void:
	game.plot = id
	game.district = floori(id/6.0)
	game.redraw()


func _district(d: int) -> void:
	_select(d*6+game.plot%6)


func _catalog(s: S,id: int) -> void:
	txt("选择设施开工",16,201,216,35,17,PAPER,0,true)
	icon("materials",269,209,20,GOLD)
	txt("建材  %d"%s.materials,293,201,117,35,16,GOLD,2,true)
	for k in range(1,9):
		var y := 238+(k-1)*56
		var ok: bool = s.materials>=D.COST[k]
		var bonus: int = D.zone_bonus(id,k)-100
		var dusty := id%6<2 and k in [D.Building.COALPIT,D.Building.SALVAGE]
		var note := "粉尘" if dusty else (("%+d%%"%bonus) if bonus else "")
		var tint: Color = RED if dusty or bonus<0 else MINT
		var command := {"type":"build","plot":id,"kind":k}
		var b := btn("build_%d"%k,"",16,y,394,52,game.command.bind(command))
		b.disabled = not ok
		_mark(k,28,y+9,34,GOLD if ok else MUTED)
		txt(D.BUILDINGS[k],73,y+1,102,26,17,PAPER,0,true)
		txt(note,178,y+1,60,26,14,tint,0,true)
		txt(EFFECT[k],73,y+27,219,23,14,MUTED)
		txt("%d 材   %d 时   %d 人"%[D.COST[k],D.HOURS[k],D.STAFF[k]],248,y+1,149,26,15,GOLD if ok else RED,2)
		txt("建造  →" if ok else "缺 %d 材"%(D.COST[k]-s.materials),293,y+27,104,23,14,GOLD if ok else RED,2,true)


func _manage(s: S,id: int,p: Dictionary) -> void:
	var k: int = p.kind
	var bonus: int = D.zone_bonus(id,k)-100
	var building: bool = p.remaining>0
	var status := "施工中" if building else ("已启用" if p.enabled else "已停用")
	box(16,216,394,96)
	_mark(k,32,233,58,GOLD)
	txt(D.BUILDINGS[k],106,226,190,34,22,PAPER,0,true)
	txt(status,290,227,104,30,16,MINT if p.enabled else RED,2)
	txt(EFFECT[k],106,267,282,26,16,MUTED)
	txt("满编 %d 人     标准工期 %d 小时     区位 %+d%%"%[D.STAFF[k],D.HOURS[k],bonus],16,320,394,32,16)
	if building:
		var left: int = maxi(0,p.remaining*60-p.build_minutes-Work.work_minutes(s,s.minute-s.segment_minute))
		var total: int = D.HOURS[k]*60
		var unspent := floori(float(D.COST[k])*left/total)
		var ratio := 1.-float(left)/total
		txt("有效工期还剩 %d 小时 %02d 分"%[floori(left/60.),left%60],16,373,300,32,18,PAPER)
		txt("%d%%"%floori(ratio*100.),325,373,85,32,18,GOLD,2,true)
		bar(16,416,394,10,ratio,GOLD)
		txt("白班逐时施工，双班制夜间按半速推进。",16,439,394,30,15,MUTED)
		var stop := btn("build_cancel","取消施工  ·  退回 %d 建材"%unspent,16,616,394,48,game.command.bind({"type":"cancel","plot":id}),"danger")
		stop.disabled = left==0
		return
	txt("在岗 %d 人   /   目标 %d 人"%[p.staff,p.target],16,366,260,36,17,PAPER,0,true)
	btn("build_enable","停用" if p.enabled else "启用",302,366,108,36,game.command.bind({"type":"enable","plot":id,"enabled":not p.enabled}),"normal" if p.enabled else "gold")
	for i in 4:
		var n: int = STEPS[i]
		var target := clampi(p.target+n,0,D.STAFF[k])
		var adjust := btn("build_staff_%d"%i,"%+d"%n,16+100*i,418,94,37,game.command.bind({"type":"staff","plot":id,"target":target}))
		adjust.disabled = target==p.target
	if k==D.Building.SALVAGE:
		btn("build_parts","切回建材回收" if p.parts_mode else "改为加工工程组件",16,474,394,38,game.command.bind({"type":"parts_mode","plot":id,"enabled":not p.parts_mode}),"selected" if p.parts_mode else "normal")
		txt("加工 1 组消耗 %d 建材，标准满编需 %d 小时。"%[D.PART_COST,D.PART_HOURS],16,519,394,30,15,MUTED)
		bar(16,557,394,6,clampf(float(p.progress)/(D.PART_HOURS*60*8*100),0.,1.),MINT)
	elif k==D.Building.BOILER:
		txt("停炉可节煤，也会提高本区风寒与温室减产风险。",16,474,394,32,15,RED)
	var last := k==D.Building.SALVAGE and s.plots.filter(func(lot): return lot.kind==D.Building.SALVAGE and lot.remaining==0).size()==1
	if last:
		txt("最后一座回收厂  ·  拆除后无法自产工程组件",16,586,394,34,15,RED,1,true)
	var refund := floori(D.COST[k]*.5)
	btn("build_demolish","拆除设施  ·  退回 %d 建材"%refund,16,626,394,46,_demolish.bind(id,k,last,refund),"danger")


func _demolish(id: int,k: int,last: bool,refund: int) -> void:
	var note := "拆除 %02d 号地块的%s，退回 %d 建材？"%[id+1,D.BUILDINGS[k],refund]
	if last:
		note = "最后一座回收厂！停飞期间可能无法完成隧道。仍要拆除吗？"
	game.confirm(note,game.command.bind({"type":"demolish","plot":id}))
