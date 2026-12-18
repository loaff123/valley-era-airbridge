extends Node3D
## The only UI owner of the live simulation. UI actions are validated by SimEngine.
const E=preload("res://scripts/sim/sim_engine.gd")
const D=preload("res://scripts/sim/sim_defs.gd")
const S=preload("res://scripts/sim/sim_state.gd")
const Kit=preload("res://scripts/ui/ui_kit.gd")
const Files=preload("res://scripts/ui/dispatch_files.gd")
const PANELS={
	"build":[preload("res://scripts/ui/panel_build.gd"),"建造与设施"],
	"roster":[preload("res://scripts/ui/panel_roster.gd"),"街区排班"],
	"law":[preload("res://scripts/ui/panel_lawbook.gd"),"应急法典"],
	"manifest":[preload("res://scripts/ui/panel_manifest.gd"),"空投舱单"],
	"projects":[preload("res://scripts/ui/panel_projects.gd"),"河谷双工程"],
	"diagnose":[preload("res://scripts/ui/panel_diagnose.gd"),"因果瓶颈诊断"],
	"chronicle":[preload("res://scripts/ui/panel_chronicle.gd"),"河谷纪事"]}
const MODALS={"system":preload("res://scripts/ui/system_menu.gd"),
	"dinner":preload("res://scripts/ui/dinner_modal.gd"),
	"event":preload("res://scripts/ui/spotlight_card.gd"),
	"ending":preload("res://scripts/ui/ending_modal.gd")}
const SCREEN=Vector2(1600,900)
const HOT={KEY_B:"build",KEY_R:"roster",KEY_L:"law",KEY_M:"manifest",KEY_P:"projects",KEY_V:"diagnose",KEY_H:"chronicle"}
@onready var world=$ValleyWorld
@onready var ui=$Interface
var files:=Files.new()
var volume:=[.64,.45,.25,.45]
var muted:=[false,false,false,false]
var high_quality:=true
var auto_pause:=true
var fullscreen:=false
var slots:Array=[]
var recent:Dictionary={}
var state:S
var forecast:Dictionary={}
var candidate:Dictionary={}
var cache:Dictionary={}
var forecasts_run:=0
var fast:=false
var elapsed:=0.
var speed_before_pause:=1
var district:=0
var plot:=1
var project:=0
var review:=false
var seen:Array=[]
var event_index:=-1
var guide:=true
var autosave_ok:=false
var title_active:=true
var title_t:=0.
var panel_key:=""
var modal_key:=""
var title=preload("res://scripts/ui/title_overlay.gd").new()
var markers=preload("res://scripts/ui/world_markers.gd").new()
var top=preload("res://scripts/ui/top_bar.gd").new()
var dock=preload("res://scripts/ui/bottom_dock.gd").new()
var drawer:=Kit.new()
var panel
var shade:=Kit.new()
var modal
var prompt:=Kit.new()
var notes:=Kit.new()
var notices:Array=[]
var last_hover:=0
var stamp_count:=0
var seal_anim:Tween
var slide:Tween
var fade:Tween

func _ready() -> void:
	get_tree().auto_accept_quit=false
	get_window().min_size=Vector2i(1280,720)
	files.settings(self,false)
	if "--start-windowed" in OS.get_cmdline_user_args():
		fullscreen=false
	apply_settings(false)
	for node in [title,markers,dock,top,drawer,shade,prompt,notes]:
		node.mount(self,ui,Vector2.ZERO,SCREEN)
		node.visible=false
	drawer.size=Vector2(426,752)
	drawer.position=Vector2(1162,80)
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	prompt.mouse_filter=Control.MOUSE_FILTER_STOP
	notes.visible=true
	to_title()

func apply_settings(persist:=true) -> void:
	for i in 4:
		var bus:String=["Master","Music","Ambience","SFX"][i]
		world.audio.set_volume(bus,volume[i])
		world.audio.set_muted(bus,muted[i])
	world.sky.sun.shadow_enabled=high_quality
	world.sky.env.volumetric_fog_enabled=high_quality
	world.sky.env.ssao_enabled=high_quality
	world.sky.env.ssr_enabled=high_quality
	var mode:=Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	if get_window().mode!=mode: get_window().mode=mode
	if persist: files.settings(self,true)

func number(n:int) -> String:
	var string:=str(n)
	for i in range(string.length()-3,0,-3):
		string=string.insert(i,",")
	return string

func stock_delta(day:int) -> Array:
	var diff:=[0,0,0,0,0]
	if day>0 and day<=state.history.size():
		var prior:PackedInt32Array=state.initial if day==1 else state.history[day-2].stock
		for i in 5: diff[i]=state.history[day-1].stock[i]-prior[i]
	return diff

func hover_sound() -> void:
	var now:=Time.get_ticks_msec()
	if now-last_hover>125 and Input.get_last_mouse_velocity().length_squared()>0.1:
		world.audio.play_sfx("ui_hover")
		last_hover=now

func _clean() -> void:
	prompt.hide()
	if slide: slide.kill()
	if fade: fade.kill()
	notes.clear_ui()
	notices.clear()
	modal_key=""
	panel_key=""
	candidate={}
	drawer.hide()
	drawer.clear_ui()
	panel=null
	shade.hide()
	shade.clear_ui()
	modal=null
	top.weather_open=false
	fast=false
	elapsed=0
	world.audio.previous={}
	world.audio.celebration=0.
	world.train_clock=-1.
	world.stop_at_station=false
	world.drop_clock=-1.
	world.last_drop=0
	world.rig.camera.h_offset=0

func to_title() -> void:
	_clean()
	title_active=true
	files.inspect(self)
	state=E.new_game()
	state.speed=0
	title_t=0
	world.rig.interactive=false
	world.sync_state(state,true,17.79)
	_title_camera()
	for node in [top,dock,markers]: node.hide()
	title.show()
	title.modes=false
	title.redraw()

func _title_camera() -> void:
	var aim:=Vector3(-28,5,-8)
	world.rig.frame(aim,aim+Vector3(-55,88,137).rotated(Vector3.UP,.18*sin(title_t*.057)))

func show_modes() -> void:
	if not title_active: to_title()
	title.modes=true
	title.redraw()

func new_game(difficulty:int) -> void:
	var s:=E.new_game(difficulty)
	E.apply_command(s,{"type":"speed","speed":0})
	start_state(s,{"guide":true})

func start_state(s:S,view:Dictionary={}) -> void:
	_clean()
	state=s
	title_active=false
	title.hide()
	title.clear_ui()
	guide=view.get("guide",false)
	district=clampi(view.get("district",0),0,3)
	plot=clampi(view.get("plot",1),0,23)
	project=clampi(view.get("project",0),0,1)
	review=view.get("review",false)
	seen=view.get("seen",[]).duplicate()
	notices=view.get("notices",[]).duplicate()
	speed_before_pause=view.get("speed",1)
	world.rig.home()
	if view.has("center"):
		world.rig.focus=view.center
		world.rig.distance=view.zoom
		world.rig.yaw=view.yaw
		world.rig.pitch=view.pitch
	world.rig.update_view(true)
	world.rig.interactive=true
	world.last_drop=state.drops.size()
	for node in [top,dock,markers]: node.show()
	_update(true)
	if E.finished(s): _ending()
	elif PANELS.has(view.get("panel","")):
		open_panel(view.panel,view.get("selection",{}))

func view_state() -> Dictionary:
	var rig=world.rig
	var selected:Dictionary=panel.snapshot() if panel and panel.has_method("snapshot") else {}
	return {"guide":guide,"district":district,"plot":plot,"project":project,"review":review,
		"seen":seen.duplicate(),"panel":panel_key,"selection":selected,"speed":speed_before_pause,
		"center":rig.focus,"zoom":rig.distance,"yaw":rig.yaw,"pitch":rig.pitch,"notices":notices.duplicate()}

func _update(instant:=false) -> void:
	world.sync_state(state,instant)
	for dot in world.markers.values(): dot.hide()
	cache.clear()
	candidate={}
	forecast=state.last_dinner if E.finished(state) else E.forecast_next_dinner(state)
	forecasts_run+=1
	redraw()

func redraw() -> void:
	if title_active: return
	if panel: panel.redraw()
	markers.redraw()
	top.redraw()
	dock.redraw()

func preview_law(cat:int,opt:int) -> Dictionary:
	var key:=cat*3+opt
	var minutes_left:int=(forecast.day-state.day)*1440+(19-state.hour)*60-state.minute
	if state.laws[cat]==opt or state.cooldown>=minutes_left or E.finished(state):
		candidate={}
	else:
		if not cache.has(key):
			# During a cooldown, preview only the first legal signature before dinner.
			var source:=state
			if state.cooldown>0:
				if not cache.has("unlock"):
					var unlocked:=state.clone()
					while unlocked.cooldown>0: E.step_tick(unlocked)
					cache.unlock=unlocked
				source=cache.unlock
			cache[key]=E.forecast_next_dinner(source,{"type":"law","category":cat,"option":opt})
			forecasts_run+=1
		candidate=cache[key] if cache[key].ok else {}
	markers.redraw()
	return candidate

func command(cmd:Dictionary) -> bool:
	var result:=E.apply_command(state,cmd)
	if not result.ok:
		toast(result.reason)
		return false
	_update()
	return true

func open_panel(key:String,data:Dictionary={}) -> void:
	if not PANELS.has(key): return
	if modal_key: close_modal()
	var entering:=panel_key.is_empty()
	panel_key=key
	top.weather_open=false
	candidate={}
	drawer.clear_ui()
	drawer.show()
	drawer.box(0,0,426,752,Color("10232ef7"),Kit.EDGE,6,true).mouse_filter=Control.MOUSE_FILTER_STOP
	drawer.line(0,12,4,27,Kit.GOLD)
	drawer.icon(key,16,12,24,Kit.GOLD)
	drawer.txt(PANELS[key][1],51,3,320,42,21,Kit.PAPER,0,true)
	drawer.btn("drawer_close","×",371,5,41,37,close_panel,"quiet",24)
	drawer.line(16,45,394)
	panel=PANELS[key][0].new()
	panel.mount(self,drawer,Vector2(0,48),Vector2(426,704))
	if not data.is_empty() and panel.has_method("restore"): panel.restore(data)
	if key=="law" and world.rig.distance<188: world.rig.home()
	redraw()
	if slide: slide.kill()
	drawer.position.x=1235 if entering else 1175
	drawer.modulate.a=.47
	slide=create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	slide.tween_property(drawer,"position:x",1162.,.18)
	slide.tween_property(drawer,"modulate:a",1.,.13)

func close_panel() -> void:
	panel_key=""
	candidate={}
	panel=null
	drawer.hide()
	drawer.clear_ui()
	if not title_active: redraw()

func toggle_panel(key:String) -> void:
	if key==panel_key: close_panel()
	else:
		if key=="diagnose": review=false
		open_panel(key)

func open_forecast() -> void:
	review=false
	open_panel("diagnose")

func choose_district(d:int) -> void:
	district=d
	plot=d*6+1
	open_panel("roster")
	focus(world.hubs[d],85.)

func choose_project(i:int) -> void:
	project=i
	open_panel("projects")
	focus(Vector3(55,4,-73) if i else Vector3(0,3,31),62.)

func focus(pos:Vector3,zoom:=55.) -> void:
	world.focus_on_world_pos(pos,zoom)

func camera_action(i:int) -> void:
	var rig=world.rig
	match i:
		0: rig.yaw+=PI/6
		1,2: rig.focus_on_world_pos(rig.focus,rig.distance*(1.28 if i==1 else .78))
		3: rig.home()

func dismiss() -> void:
	guide=false
	dock.redraw()

func stamp() -> void:
	stamp_count+=1
	if seal_anim: seal_anim.kill()
	var mark:=drawer.icon("seal",315,580,81,Color("ffe9ad"))
	mark.pivot_offset=Vector2(40,40)
	mark.rotation=-.21
	mark.scale=Vector2.ONE*1.9
	seal_anim=mark.create_tween()
	seal_anim.tween_property(mark,"scale",Vector2.ONE,.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	seal_anim.tween_interval(1.23)
	seal_anim.tween_property(mark,"modulate:a",0.,.33)
	seal_anim.tween_callback(mark.queue_free)


func _modal(key:String,tab:=0) -> void:
	notes.clear_ui()
	shade.clear_ui()
	shade.show()
	modal_key=key
	world.rig.interactive=false
	_set_hud(false)
	shade.line(0,0,1600,900,Color("07152029") if key=="ending" else Color("07162080"))
	modal=MODALS[key].new() if MODALS.has(key) else Kit.new()
	modal.mount(self,shade,Vector2.ZERO,SCREEN)
	if key=="system": modal.tab=tab
	modal.render()

func _set_hud(on:bool) -> void:
	for node in [top,dock,markers]: node.visible=on and not title_active
	drawer.visible=on and not panel_key.is_empty()
	title.visible=on and title_active

func close_modal() -> void:
	if modal_key=="ending": return
	modal_key=""
	notes.clear_ui()
	shade.hide()
	shade.clear_ui()
	modal=null
	world.rig.interactive=not title_active
	_set_hud(true)
	if title_active: title.redraw()

func show_event(index:int) -> void:
	if index<0 or index>=state.events.size(): return
	event_index=index
	if not seen.has(index): seen.append(index)
	var event:Dictionary=state.events[index]
	var dest:Vector3=world.hubs[event.district]
	if event.person_id==D.CHEN:
		world.rig.yaw=.61
		dest+=Vector3(-1.5,3.58,3.55)
		focus(dest,22.)
	else: focus(dest+Vector3.UP*3,54.)
	markers.redraw()
	world.audio.play_sfx("spotlight_open")
	_modal("event")

func system(tab:=0) -> void:
	files.inspect(self)
	_modal("system",tab)

func save_slot(index:int) -> void:
	if title_active or index<1 or index>3: return
	if files.save(self,index):
		files.inspect(self)
		if modal_key=="system": modal.redraw()
		toast("已保存至手动档 %d"%index,false)

func load_slot(index:int) -> void:
	files.restore(self,index)

func continue_game() -> void:
	if recent: load_slot(recent.index)

func delete_slot(index:int) -> void:
	confirm("确定删除%s及其备份？此操作无法撤回。"%("自动档" if index==0 else "手动档 %d"%index),_delete.bind(index))

func _delete(index:int) -> void:
	files.erase(self,index)
	modal.redraw()

func ask_quit() -> void:
	confirm("确定退出游戏？请先保存需要保留的调度进度。",_exit_game)

func _notification(what:int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready(): ask_quit()

func _exit_game() -> void:
	set_process(false)
	world.audio.stop_all()
	ui.hide()
	await get_tree().create_timer(.32).timeout
	get_tree().quit()

func confirm(message:String,action:Callable) -> void:
	prompt.clear_ui()
	prompt.show()
	prompt.line(0,0,1600,900,Color("071420b9"))
	prompt.box(529,333,542,234,Kit.INK,Kit.EDGE,6,true)
	prompt.txt("请确认操作",559,350,425,41,23,Kit.GOLD,0,true)
	prompt.txt(message,559,394,483,84,17,Kit.PAPER,0,false,true)
	prompt.btn("reject","取消",732,498,140,45,prompt.hide)
	prompt.btn("accept","确认",890,498,149,45,_accept.bind(action),"danger")

func _accept(action:Callable) -> void:
	prompt.hide()
	if action.is_valid(): action.call()

func toast(message:String,record:=true) -> void:
	if record: notices.push_front("第 %d 日   %02d:%02d    %s"%[state.day,state.hour,state.minute,message])
	if notices.size()>64: notices.pop_back()
	if fade: fade.kill()
	notes.clear_ui()
	notes.modulate.a=1.
	var y:=835 if modal_key else 86
	notes.box(536,y,528,48,Kit.GLASS,Kit.EDGE,6,true)
	notes.txt(message,548,y,504,48,17,Kit.PAPER,1,true)
	fade=create_tween()
	fade.tween_interval(2.6)
	fade.tween_property(notes,"modulate:a",0.,.35)
	fade.tween_callback(notes.clear_ui)

func messages() -> void:
	_modal("messages")
	modal.box(453,159,694,582,Kit.GLASS,Kit.EDGE,6,true)
	modal.txt("调度日志",488,181,410,50,27,Kit.GOLD,0,true)
	modal.btn("log_close","×",1061,177,52,52,close_modal,"quiet",26)
	modal.line(488,244,620)
	if not notices: modal.txt("暂时没有新消息。",492,290,605,52,18,Kit.MUTED)
	for i in mini(notices.size(),9):
		modal.txt(notices[i],491,255+i*43,624,42,16,Kit.PAPER)
	modal.btn("log_history","查看每日纪事",889,669,224,49,open_panel.bind("chronicle",{}),"gold")

func set_speed(speed:int) -> void:
	if E.finished(state): return
	fast=false
	if speed>0: speed_before_pause=speed
	E.apply_command(state,{"type":"speed","speed":speed})
	top.redraw()
	dock.redraw()

func resume() -> void:
	close_modal()
	set_speed(speed_before_pause)

func toggle_pause() -> void:
	set_speed(0 if state.speed or fast else speed_before_pause)

func toggle_fast() -> void:
	if E.finished(state): return
	var go:=not fast
	set_speed(0)
	fast=go
	elapsed=0.
	top.redraw()
	dock.redraw()

func _end_of_day(stop:bool) -> void:
	fast=false
	if stop and not E.finished(state): E.apply_command(state,{"type":"speed","speed":0})
	autosave_ok=files.save(self,0)
	_update()
	if E.finished(state):
		_ending()
	elif stop:
		_modal("dinner")
	else:
		toast("晚餐已送达 %d 人  ·  %s"%[state.last_dinner.city.delivered,"已自动存档" if autosave_ok else "自动存档失败"])

func _ending() -> void:
	close_panel()
	_modal("ending")
	if state.outcome=="win":
		world.rig.frame(Vector3(41,4,-49),Vector3(92,25,-22),false)
		world.train_clock=0.
		world.stop_at_station=true
		world.audio.celebration=36.
		world.audio.play_sfx("train_horn")

func endless() -> void:
	if not E.apply_command(state,{"type":"endless","enabled":true}).ok: return
	modal_key=""
	world.stop_at_station=false
	close_modal()
	world.rig.home()
	set_speed(0)
	_update()
	toast("已进入无尽经营，河谷纪事将继续记录。")

func _process(dt:float) -> void:
	if title_active:
		title_t+=dt
		_title_camera()
		return
	var rig=world.rig
	rig.camera.h_offset=lerpf(rig.camera.h_offset,rig.radius*.164 if drawer.visible else 0.,1.-exp(-dt*11))
	if not rig.interactive and modal_key=="event": rig.update_view(false,dt)
	if modal_key=="ending" and state.outcome=="win":
		rig.update_view(false,.42*dt)
	if modal_key or prompt.visible: return
	if not fast and state.speed==0: return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): return
	elapsed+=minf(dt,.25)*(57. if fast else state.speed)
	if elapsed<1.45: return
	while elapsed>=1.45 and not E.finished(state):
		elapsed-=1.45
		var drops:=state.drops.size()
		E.step_tick(state)
		if state.day>1: guide=false
		if state.drops.size()>drops:
			toast("空投抵达东站  ·  5 箱物资已入库")
		if state.hour==19 and state.minute==0:
			elapsed=0.
			_end_of_day(auto_pause or fast)
			return
	_update()

func _unhandled_input(e:InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		var key:int=e.keycode
		if prompt.visible:
			if key==KEY_ESCAPE: prompt.hide()
			return
		if modal_key:
			if key==KEY_SPACE and modal_key=="dinner": resume()
			elif key==KEY_ESCAPE: close_modal()
			elif modal_key=="system" and key==KEY_F1: system(2)
			return
		if key==KEY_F1:
			system(2)
			return
		if title_active:
			if key==KEY_ESCAPE and title.modes: to_title()
			return
		if HOT.has(key): toggle_panel(HOT[key])
		match key:
			KEY_ESCAPE:
				if top.weather_open: top._weather()
				elif panel_key: close_panel()
				else: system(0)
			KEY_SPACE: toggle_pause()
			KEY_1: set_speed(1)
			KEY_2: set_speed(3)
			KEY_3: set_speed(8)
			KEY_F: toggle_fast()
			KEY_F5: save_slot(1)
			KEY_F9: load_slot(1)
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and not title_active and not modal_key and not prompt.visible:
		var hit:Dictionary=world.pick_at_screen_pos(e.position)
		if hit:
			world.audio.play_sfx("ui_click")
			match hit.kind:
				"plot":
					plot=hit.id
					district=hit.district
					open_panel("build")
				"district": choose_district(hit.id)
				"bridge","tunnel": choose_project(1 if hit.kind=="tunnel" else 0)
		elif panel_key: close_panel()

