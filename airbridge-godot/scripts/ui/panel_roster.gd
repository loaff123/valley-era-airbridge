extends "res://scripts/ui/ui_kit.gd"
## Count duties by home district, including commuters working outside this district.
const U := D.Duty
const ROLES := [U.SERVICES,U.CARE_CHILD,U.CARE_PATIENT,U.BRIDGE,U.TUNNEL,
	U.FACILITY,U.PACK,U.DELIVERY,U.NIGHT_KITCHEN,U.IDLE,U.HOME,U.SCHOOL,U.REST,U.SICK,U.DEAD]
const ROLE_LABELS := ["基础维生","居家育儿","病患陪护","南桥工队","隧道工队",
	"设施岗位","分装","配送","夜窗厨房","待命","居家","学龄学生","疲劳轮休","病患","病亡"]
const TONES := [Color("80b7de"),Color("c79fc6"),Color("d98496"),Color("c1a573"),Color("c98c4a"),
	Color("b1c8ab"),GOLD,MINT,Color("54b393"),PAPER,Color("728aa0"),Color("87979a"),Color("ad9dc0"),RED,Color("83574e")]
const STEPS := [-10,-1,1,10]
const SUFFIX := ["m10","m1","p1","p10"]


func render() -> void:
	var s: S = game.state
	var d: int = game.district
	var next: Dictionary = game.forecast.districts[d]
	for i in 4:
		btn("roster_district_%d"%i,D.DISTRICTS[i],16+i*100,2,94,34,_district.bind(i),"selected" if d==i else "normal")
	var counts := PackedInt32Array()
	counts.resize(ROLES.size())
	var spare := 0
	for i in range(d*600,d*600+600):
		counts[s.duty[i]] += 1
		if s.duty[i]==U.IDLE and s.stage[i]==D.Stage.ADULT:
			spare += 1
	box(16,46,394,80,TILE,EDGE)
	icon("people",30,60,20,MINT)
	txt("可用成人余量",58,57,128,26,15,MUTED)
	txt("%d 人"%spare,30,80,148,40,24,MINT if spare>0 else GOLD,0,true)
	line(190,59,1,55)
	txt("第 %d 日晚餐预计送达"%game.forecast.day,212,56,185,27,15,MUTED)
	txt("%d / %d"%[next.delivered,next.alive],212,80,182,40,24,PAPER,0,true)
	txt("全区 600 人",16,131,128,33,17,PAPER,0,true)
	var reason := _constraint(next)
	txt(reason,146,131,264,33,15,RED if next.alive>next.delivered else MINT,2)
	var total := 0
	for i in ROLES.size():
		var n: int = counts[ROLES[i]]
		if n>0:
			line(16+394.*total/600.,168,394.*n/600.,9,TONES[i])
			total += n
		var x := 16+i%3*135
		var y := 186+floori(i/3.)*25
		line(x,y+8,6,9,TONES[i])
		txt(ROLE_LABELS[i],x+12,y,76,25,15,MUTED)
		txt(str(n),x+88,y,35,25,15,PAPER,2,true)
	line(16,318,394)
	txt("岗位调度",16,321,109,31,17,PAPER,0,true)
	txt("在岗 / 目标",117,321,96,31,14,MUTED,1)
	txt("按步长增减，满编封顶",219,321,191,31,14,MUTED,2)
	_row(0,"分装",s.pack_staff[d],s.pack_target[d],600,"pack",{"type":"pack","district":d})
	_row(1,"配送",s.delivery_staff[d],s.delivery_target[d],600,"delivery",{"type":"delivery","district":d})
	for j in 6:
		var id := d*6+j
		var p: Dictionary = s.plots[id]
		var y := 355+(2+j)*42
		if p.kind==0 or p.remaining>0:
			var status: String = "空地" if p.kind==0 else D.BUILDINGS[p.kind]+"施工中"
			btn("roster_plot_%d"%id,"",16,y,394,36,_manage.bind(id),"normal")
			txt("%02d  ·  %s"%[id+1,status],27,y,196,36,15,PAPER)
			txt(D.ZONE_NAMES[D.ZONES[j]],211,y,80,36,14,MUTED,1)
			txt("建造  →" if p.kind==0 else "查看  →",300,y,99,36,15,GOLD,2)
			continue
		_row(j+2,D.BUILDINGS[p.kind],p.staff,p.target,D.STAFF[p.kind],"staff_%d"%id,{"type":"staff","plot":id},p.enabled)


func _constraint(r: Dictionary) -> String:
	var worst := 0
	var reason := "各环节满足本餐需求"
	for k in ["food_shortage","pack_shortage","delivery_shortage","window_missed"]:
		if r[k]>worst:
			var labels := {"food_shortage":"原料不足","pack_shortage":"分装不足","delivery_shortage":"运力不足","window_missed":"铁闸错窗"}
			worst = r[k]
			reason = "首要瓶颈  ·  %s %d 份"%[labels[k],worst]
	return reason


func _row(index:int,title:String,actual:int,target:int,cap:int,key:String,cmd:Dictionary,enabled:=true) -> void:
	var y := 355+index*42
	if cmd.type=="staff":
		btn("manage_%d"%cmd.plot,"",16,y,109,36,_manage.bind(cmd.plot),"quiet")
		txt("%02d"%(cmd.plot+1),18,y,23,36,14,MUTED)
		txt(title,42,y,82,36,15,GOLD if enabled else MUTED)
	else:
		icon("food" if index==0 else "manifest",18,y+8,20,GOLD)
		txt(title,46,y,70,36,16,PAPER,0,true)
	var value := "%d / %d"%[actual,target] if enabled else "停用 / %d"%target
	txt(value,124,y,89,36,15,RED if actual<target and enabled else PAPER,1,true)
	for i in STEPS.size():
		var n: int = STEPS[i]
		var order := cmd.duplicate()
		order.target = clampi(target+n,0,cap)
		var adjust := btn(key+"_"+SUFFIX[i],"%+d"%n,218+49*i,y,45,36,game.command.bind(order),"normal",15)
		adjust.disabled = order.target==target


func _district(d:int) -> void:
	game.district = d
	game.plot = d*6+game.plot%6
	game.redraw()


func _manage(id:int) -> void:
	game.plot = id
	game.open_panel("build")
