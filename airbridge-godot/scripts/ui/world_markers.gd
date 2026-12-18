extends "res://scripts/ui/ui_kit.gd"
const Kit=preload("res://scripts/ui/ui_kit.gd")
const ZONES=["街心核心","通途临路","坡麓边缘"]
const BONUS=["托育、公灶、锅炉和诊所 +15% · 锅炉省 1 煤\n煤窖与回收厂满班粉尘风险 +4%","公灶、车棚和诊所效率 +20%\n任一在岗，跨区通勤缩短 5 分钟","温室、回收厂及煤窖产出 +15% · 无粉尘\n托育和诊所效率 −10%"]
var cards:Array=[]
var pins:Array=[]
var tip:Control
var tip_id:=-1
var threads:Array=[]
var preview_texts:Array=[]

func _add(where:Vector3,w:int,h:int):
	var c:=Kit.new()
	c.mount(game,self,Vector2.ZERO,Vector2(w,h))
	cards.append([c,where])
	return c

func render() -> void:
	cards.clear()
	pins.clear()
	preview_texts.clear()
	tip_id=-1
	var s:S=game.state
	var comparison:bool=not game.candidate.is_empty()
	for d in 4:
		var replay:bool=game.panel_key=="diagnose" and game.review and not s.last_dinner.is_empty()
		var a:Dictionary=(s.last_dinner if replay else game.forecast).districts[d]
		var c=_add(game.world.hubs[d]+Vector3.UP*8,222 if comparison else 173,97 if comparison else 68)
		var b:Button=c.btn("district_"+str(d),"",0,0,c.size.x,c.size.y,game.choose_district.bind(d))
		b.add_theme_stylebox_override("normal",style(GLASS,Color("78909a"),5,true))
		c.line(0,10,3,23,GOLD)
		c.txt(D.DISTRICTS[d],13,4,62,32,19,PAPER,0,true)
		c.icon("heat",c.size.x-102,12,16,MINT if a.heat_ratio>=80 else RED)
		c.txt("%d%%"%a.heat_ratio,c.size.x-82,6,50,26,14,MINT if a.heat_ratio>=80 else RED)
		c.txt("病%d"%a.sick,c.size.x-48,6,42,26,14,MUTED if a.sick==0 else RED,2)
		if comparison:
			var after:Dictionary=game.candidate.districts[d]
			var diff:int=after.delivered-a.delivered
			var value:="%d → %d  (%+d)"%[a.delivered,after.delivered,diff]
			preview_texts.append(value)
			c.txt(value,13,34,204,32,20,MINT if diff>0 else (RED if diff<0 else PAPER),0,true)
			var warning:bool=after.window_missed!=a.window_missed
			var note:="错窗  %d → %d"%[a.window_missed,after.window_missed] if warning else "居家照护  %d → %d"%[a.care_child+a.care_patient,after.care_child+after.care_patient]
			var burden:int=after.window_missed-a.window_missed if warning else after.care_child+after.care_patient-a.care_child-a.care_patient
			c.txt(note,13,65,199,25,15,RED if burden>0 else (MINT if burden<0 else MUTED))
		else:
			c.icon("meal",13,39,19,GOLD)
			c.txt("%d / %d"%[a.delivered,a.alive],41,31,119,33,20,PAPER,0,true)
			c.bar(12,61,149,3,float(a.delivered)/maxi(1,a.alive),MINT if a.delivered>=a.alive else GOLD)
	for i in 2:
		var p:Dictionary=s.projects[i]
		var loc:Vector3=[Vector3(0,4,31),Vector3(55,10,-74)][i]
		var c=_add(loc,184,37)
		var status:String=["已通车","已贯通"][i] if p.complete else (["断裂","塌方"][i] if p.hours==0 else (["施工","掘进"][i]+" %d%%"%floori(100.*p.hours/D.PROJECTS[i].hours)))
		var b:Button=c.btn("landmark_"+str(i),"",0,0,184,37,game.choose_project.bind(i))
		b.add_theme_stylebox_override("normal",style(GLASS,EDGE,5,true))
		c.icon("projects" if not i else "build",9,9,19,GOLD)
		c.txt(D.PROJECTS[i].name,34,3,77,31,16)
		c.txt(status,102,3,74,31,14,MINT if p.complete else (RED if p.hours==0 else GOLD),2)
	var shown:={}
	var row:=0
	for j in range(s.events.size()-1,-1,-1):
		if j in game.seen: continue
		var evt:Dictionary=s.events[j]
		if not shown.has(evt.family):
			shown[evt.family]=true
			var anchor:Vector3=game.world.markers[evt.person_id].global_position
			var c=_add(anchor,44,44)
			var b:Button=c.btn("pin_"+str(j),evt.family.left(1),0,0,44,44,game.show_event.bind(j),"gold",20)
			for st in ["normal","hover","pressed"]:
				b.add_theme_stylebox_override(st,style(GOLD if st=="normal" else PAPER,Color("fff2b6"),22,true))
			pins.append(b)
		var y:=341+row*43
		var hint:=btn("unread_"+str(j),"",16,y,100,37,game.show_event.bind(j))
		hint.tooltip_text=evt.title
		txt("●   "+evt.family,20,y,92,37,16,GOLD,1,true)
		row+=1
	tip=Kit.new()
	tip.mount(game,self,Vector2.ZERO,Vector2(354,100))
	tip.visible=false
	_place()

func _place() -> void:
	var camera:Camera3D=game.world.rig.camera
	var right:=1148. if game.panel_key!="" else 1590.
	var area:=Rect2(10,80,right-10,748)
	var taken:Array[Rect2]=[]
	if game.top.weather_open: taken.append(Rect2(66,76,410,162))
	elif game.guide and game.panel_key=="": taken.append(Rect2(18,93,330,223))
	if pins: taken.append(Rect2(12,332,114,444))
	threads.clear()
	for entry in cards:
		var item:Control=entry[0]
		var p:=camera.unproject_position(entry[1])
		item.visible=false
		if camera.is_position_behind(entry[1]) or not area.has_point(p): continue
		for delta in [0,100,-100,190,-190]:
			var at:=(p-Vector2(item.size.x*.5,item.size.y+19)+Vector2(0,delta)).round()
			at=at.clamp(area.position,area.end-item.size)
			var r:=Rect2(at,item.size)
			var free:=true
			for used in taken:
				if r.intersects(used): free=false
			if not free: continue
			item.position=at
			item.visible=true
			taken.append(r.grow(7))
			threads.append([p,p.clamp(r.position,r.end)])
			break
	queue_redraw()

func _draw() -> void:
	for link in threads:
		draw_line(link[0],link[1],Color("f7d89fd2"),1.45,true)
		draw_circle(link[0],3.3,GOLD,true,-1,true)

func _process(_dt:float) -> void:
	if not is_visible_in_tree() or cards.is_empty(): return
	_place()
	for pin in pins:
		pin.modulate=Color(1,1,1,.87+.13*sin(Time.get_ticks_msec()*.005))
	var mouse:=get_local_mouse_position()
	var hit:Dictionary=game.world.pick_at_screen_pos(mouse) if not get_viewport().gui_get_hovered_control() else {}
	tip.visible=hit.get("kind")=="plot" and mouse.y>80 and mouse.y<830
	if tip.visible:
		tip.position=(mouse+Vector2(20,22)).clamp(Vector2(8,80),Vector2(790 if game.panel_key else 1230,724))
		if tip_id!=hit.id:
			tip_id=hit.id
			tip.clear_ui()
			tip.box(0,0,354,100,GLASS,EDGE,5,true)
			var zone:int=D.ZONES[tip_id%6]
			tip.txt("%s  ·  %02d  /  %s   %s"%[D.DISTRICTS[hit.district],tip_id+1,ZONES[zone],D.BUILDINGS[game.state.plots[tip_id].kind]],13,6,329,30,17,GOLD,0,true)
			tip.txt(BONUS[zone],13,38,330,54,15,PAPER)

