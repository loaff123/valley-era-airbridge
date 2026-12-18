extends SceneTree
## Windowed Forward+ only. The input driver uses viewport events, never emits
## Button.pressed or calls the tested callbacks. Seed timelines use SimEngine.
const Main=preload("res://scenes/main.tscn")
const E=preload("res://scripts/sim/sim_engine.gd")
const D=preload("res://scripts/sim/sim_defs.gd")
const S=preload("res://scripts/sim/sim_state.gd")
const A=preload("res://scripts/sim/sim_archive.gd")
const Strategy=preload("res://tests/strategy.gd")
const FILES=["01_title_screen","02_hud_day1_opening","03_lawbook_live_preview","04_build_and_zone_bonus",
	"05_roster_and_airdrop","06_diagnose_five_decree_gate","07_spotlight_card_chen",
	"08_dinner_summary_dusk","09_ending_chronicle","10_layout_1280x720"]
var qa:=ProjectSettings.globalize_path("res://../qa/airbridge-godot").simplify_path()
var g
var errors:Array=[]
var checks:=0
var layouts:Dictionary={}
var samples:Dictionary={}
var shots:Dictionary={}
var stage:=""
var width:=1600
var clicks:=0
var quick:=false
var old_mouse:=Vector2.ZERO
var gate:S
var victory:S
var snow_day:S
var fail:S

func _initialize() -> void:
	var expected:=qa.path_join("m3_saves")
	if A.slot_path("autosave").get_base_dir().to_lower()!=expected.to_lower():
		printerr("Isolated run required. Append -- --data-dir="+expected)
		quit(2)
		return
	if RenderingServer.get_current_rendering_method()!="forward_plus" or DisplayServer.get_name()=="headless":
		printerr("Real Forward+ window required.")
		quit(2)
		return
	quick=OS.get_cmdline_user_args().has("--quick")
	DirAccess.make_dir_recursive_absolute(qa.path_join("m3_shots"))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_run.call_deferred()

func check(ok:bool,detail:String) -> void:
	checks+=1
	if not ok:
		var msg:="%d/%s %s"%[width,stage,detail]
		if errors.size()<38: print("FAIL ",msg)
		errors.append(msg)

func wait_frames(count:int) -> void:
	for i in count: await RenderingServer.frame_post_draw

func settle() -> void:
	for i in 100:
		await RenderingServer.frame_post_draw
		if not g.slide or not g.slide.is_running(): break
	await wait_frames(2)

func move(p:Vector2) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.global_position=p
	e.relative=p-old_mouse
	old_mouse=p
	root.push_input(e,true)

func click_pos(p:Vector2) -> void:
	move(p)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=p
		e.global_position=p
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		root.push_input(e,true)
	clicks+=1
	await wait_frames(2)

func widget(id:String) -> Control:
	for c in g.ui.find_children(id,"Control",true,false):
		if c.is_visible_in_tree(): return c
	return null

func click(id:String) -> void:
	await settle()
	var b:=widget(id)
	check(b!=null,"缺少控件 "+id)
	if b:
		if b is BaseButton: check(not b.disabled,"禁用 "+id)
		await click_pos(b.get_global_rect().get_center())

func key(k:Key) -> void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=k
		e.pressed=down
		root.push_input(e,true)
	await wait_frames(2)

func shot(i:int) -> void:
	if (i!=10 and width!=1600) or (i==10 and width!=1280): return
	await wait_frames(5)
	var image:=root.get_texture().get_image()
	var filename:String=FILES[i-1]+".png"
	check(image.get_size()==Vector2i(width,roundi(width*9./16.)),"PNG dimensions")
	check(image.save_png(qa.path_join("m3_shots").path_join(filename))==OK,"write "+filename)
	shots[filename]=[image.get_width(),image.get_height()]

func audit(label:String) -> void:
	stage=label
	await settle()
	var bounds:=Rect2(Vector2.ZERO,Vector2(1600,900)).grow(.6)
	var all_buttons:Array[Rect2]=[]
	var names:Array=[]
	var occupied:Array[Rect2]=[]
	var words:Array=[]
	var count:=0
	var before:=errors.size()
	for c:Control in g.ui.find_children("*","Control",true,false):
		if not c.is_visible_in_tree() or c.modulate.a<.01: continue
		count+=1
		var r:=c.get_global_rect()
		var slug:String=c.text if c is Label or c is Button else str(c.name)
		check(r.has_area(),"零尺寸 "+slug)
		check(bounds.encloses(r),"越界 "+slug+str(r))
		if c.has_meta("allocation"):
			var room:Vector2=c.get_meta("allocation")
			check(c.size.x<=room.x+.55 and c.size.y<=room.y+.55,"文本最小尺寸 "+slug+str(c.size)+" > "+str(room))
		if c is BaseButton or c is Slider:
			for j in all_buttons.size():
				if r.intersects(all_buttons[j]): check(false,"按钮重叠 "+names[j]+"/"+str(c.name))
			all_buttons.append(r)
			names.append(str(c.name))
		if c is Label and not c.text.is_empty():
			var f:Font=c.get_theme_font("font")
			var px:int=c.get_theme_font_size("font_size")
			check(px>=15,"字号低于下限 "+slug)
			var span:=f.get_multiline_string_size(c.text,HORIZONTAL_ALIGNMENT_LEFT,r.size.x if c.autowrap_mode!=TextServer.AUTOWRAP_OFF else -1.,px)
			check(span.x<=r.size.x+1.,"文字过宽 "+slug)
			var ink:=Rect2(Vector2(r.position.x+(r.size.x-span.x)*.5*c.horizontal_alignment,r.get_center().y-.5*c.get_line_count()*px),Vector2(span.x,c.get_line_count()*px))
			for k in occupied.size():
				if ink.intersects(occupied[k]): check(false,"文字重叠 "+words[k]+"/"+slug)
			occupied.append(ink)
			words.append(slug)
	if g.top.visible:
		var t:=Rect2(10,8,1580,64)
		var d:=Rect2(10,837,1580,57)
		check(not t.intersects(d),"顶栏与操作坞")
		if g.drawer.visible:
			var zone:Rect2=g.drawer.get_global_rect()
			check(not zone.intersects(t) and not zone.intersects(d),"抽屉与 HUD")
		for card in g.markers.cards:
			if card[0].visible:
				var r:Rect2=card[0].get_global_rect()
				check(not t.intersects(r) and not d.intersects(r) and (not g.drawer.visible or not g.drawer.get_global_rect().intersects(r)),"浮标冲突")
	check(count>0,"无界面")
	layouts[str(width)][label]={"nodes":count,"buttons":all_buttons.size(),"text":words.size(),"faults":errors.size()-before}

func _resize(w:int) -> void:
	width=w
	stage="resizing"
	root.size=Vector2i(w,roundi(w*9./16.))
	layouts[str(width)]={}
	await wait_frames(8)
	var physical:=root.get_texture().get_image().get_size()
	var expected:=Vector2i(w,roundi(w*9./16.))
	var actual:=DisplayServer.window_get_size()
	samples[str(w)]={"window":str(actual),"texture_width":root.get_texture().get_width(),"framebuffer":str(physical),"canvas":str(root.get_visible_rect().size)}
	print("SIZE ",samples[str(w)])
	check(root.size==expected and actual==expected,"窗口大小 "+str(actual))
	check(physical==expected,"帧缓冲大小 "+str(physical))
	check(root.get_visible_rect().size.is_equal_approx(Vector2(1600,900)),"逻辑画布 "+str(root.get_visible_rect()))

func advance(s:S,ticks:int) -> void:
	for i in ticks: E.step_tick(s)

func route() -> S:
	var s:=E.new_game()
	for t in 144*13+71:
		if s.day==12 and s.hour==12 and s.minute==0: snow_day=s.clone()
		if s.minute==0:
			for cmd in Strategy.orders(s.day,s.hour):
				check(E.apply_command(s,cmd).ok,"策略指令 "+str(cmd))
		E.step_tick(s)
	return s

func wait_dinner() -> void:
	for i in 900:
		if g.modal_key: break
		await RenderingServer.frame_post_draw
	check(g.modal_key in ["ending","dinner"],"未结算 "+str(g.state.hour))

func _layout_pass() -> void:
	await audit("title")
	await shot(1)
	await click("start")
	await audit("modes")
	await click("mode_0")
	await wait_frames(9)
	await audit("opening")
	check(g.state.speed==0 and g.state.difficulty==0 and g.forecast.city.delivered==1680,"标准开局")
	await shot(2)
	await click("weather")
	await audit("weather_during_guide")
	check(widget("guide_close")==null,"预报让位")
	await click("weather_close")
	await click("guide_close")
	check(not g.guide,"关闭引导")
	await click("weather")
	await audit("weather")
	await click("weather_close")
	await click("dock_law")
	await click("law_option_1")
	check(g.markers.preview_texts.size()==4 and g.candidate.city.delivered==2116,"照护豁免预估")
	var opt:=widget("law_option_2")
	if opt: move(opt.get_global_rect().get_center())
	await wait_frames(3)
	check(g.markers.preview_texts.size()==4 and g.candidate.get("city",{}).get("delivered")==2077,"全员动员预估")
	var n:int=g.forecasts_run
	var ticks:=Time.get_ticks_usec()
	var times:Array[float]=[]
	for frame in 90:
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		times.append((now-ticks)/1000.)
		ticks=now
	times.sort()
	samples[str(width)].preview={"frames":times.size(),"fps":90000./times.reduce(func(a,b):return a+b),"p95_ms":times[85]}
	check(g.forecasts_run==n,"预估被重复计算")
	if g.markers.preview_texts.size()==4:
		for i in 4:
			var expected:="%d → %d"%[g.forecast.districts[i].delivered,g.candidate.districts[i].delivered]
			check(g.markers.cards[i][0].visible and g.markers.preview_texts[i].begins_with(expected),expected)
	samples["law_arrows"]=g.markers.preview_texts.duplicate()
	await audit("law")
	await shot(3)
	await shot(10)
	if width==1600:
		for category in range(1,6):
			await click("law_cat_"+str(category))
			for opt_id in 3:
				await click("law_option_"+str(opt_id))
				await audit("law_%d_%d"%[category,opt_id])
		await click("law_cat_0")
	await click("law_option_1")
	await click("law_sign")
	check(g.state.cooldown==360 and g.state.laws[0]==1 and g.stamp_count>0,"法令盖章")
	check(g.world.audio.sounds.law_stamp.playing,"盖章音效")
	await audit("stamped")
	check(g.drawer.get_child(-1).get("key")=="seal","麦穗红章显示")
	await click("law_option_2")
	var test_law:=g.state.clone() as S
	advance(test_law,36)
	var estimate:=E.forecast_next_dinner(test_law,{"type":"law","category":0,"option":2})
	check(widget("law_sign").disabled and g.candidate==estimate and g.state.cooldown==360,"冷却仅预览首次合法时点")
	await audit("law_locked")
	await click("drawer_close")
	await wait_frames(24)
	var target:=1
	var p:Vector2=g.world.rig.camera.unproject_position(g.world.plots[target]+Vector3.UP*.7)
	check(g.world.pick_at_screen_pos(p).get("id")==target,"托育地块射线")
	await click_pos(p)
	check(g.panel_key=="build" and g.plot==target,"点击 3D 地块")
	if g.panel_key!="build": await click("dock_build")
	move(Vector2(800,810))
	await audit("build")
	await shot(4)
	var stock:int=g.state.materials
	await click("build_1")
	check(g.state.materials==stock-30 and g.state.plots[target].remaining==4,"托育施工")
	check(g.world.audio.sounds.build_start.playing,"开工音效")
	await audit("construction")
	if width==1600: await _operations()
	await click("dock_roster")
	await audit("roster")
	await click("pack_p1")
	check(g.state.pack_target[0]==121,"分装目标")
	await click("delivery_p10")
	check(g.state.delivery_target[0]==125,"配送目标")
	await click("dock_manifest")
	var original:int=g.state.manifest[0]
	await click("slot_0")
	check(g.state.manifest[0]==(original+1)%5,"修改舱单")
	await audit("manifest")
	await shot(5)
	await click("dock_projects")
	await click("project_0_p5")
	check(g.state.projects[0].target==5,"工程队")
	await audit("projects")
	await click("dock_chronicle")
	await audit("chronicle")
	await click("chron_families")
	await audit("families")
	await click("drawer_close")
	await click("menu")
	await audit("slots")
	await click("menu_tab_1")
	await audit("settings")
	if width==1600: await _preferences()
	await click("menu_tab_2")
	await audit("help")
	await click("menu_close")


func _gate_buttons() -> void:
	# Same inputs as the verified M1.5 counterexample. Only waiting periods
	# advance directly, all decisions here go through the UI.
	g.to_title()
	await click("start")
	await click("mode_0")
	await click("guide_close")
	await click("dock_build")
	for i in 4:
		await click("build_district_"+str(i))
		await click("plot_"+str(i*6+2))
		await click("build_3")
	await click("dock_manifest")
	for i in 5:
		var value:=0 if i<3 else 4
		await click("cargo_%d_%d"%[i,value])
	await click("dock_law")
	for cat in [3,2,1]:
		await click("law_cat_"+str(cat))
		await click("law_option_1")
		await click("law_sign")
		check(g.state.laws[cat]==1,"铁闸法典 "+str(cat))
		if cat!=1:
			advance(g.state,36)
			g._update()
	await click("drawer_close")
	advance(g.state,139)
	check(g.state.day==2 and g.state.hour==18 and g.state.minute==10,"晚餐前")
	gate=g.state.clone()

func _first_dinner() -> void:
	stage="fast"
	await key(KEY_F)
	check(g.fast,"F 快进")
	await key(KEY_F)
	check(not g.fast,"F 中断")
	await click("fast")
	await wait_dinner()
	check(g.state.speed==0 and not g.fast and g.state.hour==19 and g.state.day==1,"晚间自动暂停")
	check(g.autosave_ok and A.load_slot("autosave").state.to_dict()==g.state.to_dict(),"自动存档")
	check(g.state.drops.size()==1 and g.state.plots[1].remaining==0,"到货与竣工")
	await key(KEY_SPACE)
	check(g.state.speed>0 and g.modal_key=="","空格继续")
	await key(KEY_SPACE)
	await _gate_buttons()

func _story_pass() -> void:
	g.start_state(gate.clone())
	await wait_frames(12)
	await click("fast")
	await wait_dinner()
	check(g.state.climate.weather=="冷雨","第 2 日实景气象")
	await wait_frames(24)
	check(g.world.audio.sounds.dinner_bell.playing and g.world.audio.sounds.shutter_close.playing,"餐铃与落闸音效")
	check(g.state.last_dinner.city.window_missed==81 and g.state.missed_window[D.CHEN]==1,"陈铁生错窗")
	await audit("dinner")
	await shot(8)
	await click("dinnerDetail")
	await audit("diagnose")
	check(g.review and g.panel_key=="diagnose","实收复盘")
	var c:Dictionary=g.state.last_dinner.city
	check(c.alive-c.delivered==c.food_shortage+c.pack_shortage+c.delivery_shortage+c.window_missed,"四维对账")
	await wait_frames(20)
	await shot(6)
	var index:=-1
	for j in g.state.events.size():
		if g.state.events[j].title=="铁闸落下以后": index=j
	check(index>=0,"真实事件")
	await click("pin_"+str(index))
	if g.modal_key!="event": await click("unread_"+str(index))
	await audit("chen")
	var evidence:=widget("evtEvidence") as Label
	check(evidence!=null and evidence.text.contains("19:30"),"陈铁生实际抵达")
	if evidence: samples.chen=evidence.text
	await wait_frames(30)
	await shot(7)
	await click("evtClose")
	if width==1600:
		await click("menu")
		await click("save_1")
		check(g.slots[1].valid,"手动档")
		var previous:Dictionary=g.state.to_dict()
		var ui:Dictionary=g.view_state()
		await click("menu_close")
		await click("dock_projects")
		await click("project_0_p5")
		check(g.state.to_dict()!=previous,"读档前变更")
		await click("menu")
		await click("load_1")
		await settle()
		check(g.state.to_dict()==previous,"读档模拟逐字段")
		if g.view_state()!=ui: print("UI snapshot differs")
		check(g.view_state()==ui and g.panel_key=="diagnose" and g.review,"读档 UI 镜头与回访")
		await click("fix_law")
		check(g.panel_key=="law" and g.panel.option==2,"补救跳转夜窗")
		await key(KEY_F5)
		await key(KEY_ESCAPE)
		await key(KEY_F9)
		check(g.panel_key=="law" and g.panel.option==2,"F5/F9")
		await click("menu")
		await click("save_2")
		await click("delete_2")
		await click("reject")
		check(g.slots[2].valid,"取消删除")
		await click("menu_close")
		var backup:Dictionary=g.state.to_dict()
		await click("dock_projects")
		await click("project_0_p5")
		await click("menu")
		await click("save_2")
		# Only corrupt our own newly created QA slot, after a verified rotation.
		var scratch:=A.slot_path("manual_2")
		if FileAccess.file_exists(scratch+".bak") and scratch.get_base_dir()==qa.path_join("m3_saves"):
			var broken:=FileAccess.open(scratch,FileAccess.WRITE)
			broken.store_string("{truncated")
			broken.close()
		await click("menu_close")
		await click("menu")
		check(g.slots[2].backup and g.slots[2].valid,"系统菜单标出主档损坏")
		await audit("backup")
		await click("load_2")
		check(g.state.to_dict()==backup and g.panel_key=="law","损坏回退与对应界面快照")
		await click("menu")
		await click("delete_2")
		await click("accept")
		check(not g.slots[2].exists,"确认删除")
		await click("menu_close")
	g.start_state(victory.clone())
	await click("fast")
	await wait_dinner()
	var start_eye:Vector3=g.world.rig.camera.global_position
	var start_rail:float=g.world.train.position.z
	await create_timer(5.9 if width==1600 else .53).timeout
	check(start_eye.distance_to(g.world.rig.camera.global_position)>2. and g.world.train.position.z>start_rail,"镜头飞向专列且列车运动")
	check(g.world.audio.celebration>0.,"希望主题启动")
	await audit("ending")
	check(g.state.outcome=="win" and g.world.train.visible,"真实结局专列")
	await shot(9)
	await click("endingEndless")
	check(g.state.endless_mode and not E.finished(g.state),"无尽入口")
	await key(KEY_3)
	check(g.state.speed==8,"8倍速")
	await key(KEY_SPACE)
	g.start_state(fail.clone())
	await audit("loss")
	check(g.state.outcome=="loss" and widget("endingEndless")==null,"失败不可无尽")
	await click("endingTitle")
	check(g.title_active and not widget("continue_game").disabled,"继续调度可用")

func _run() -> void:
	g=Main.instantiate()
	root.add_child(g)
	g.fullscreen=false
	g.auto_pause=true
	g.high_quality=true
	g.muted.fill(false)
	g.apply_settings(false)
	await wait_frames(20)
	victory=route()
	fail=E.new_game()
	advance(fail,14*144)
	for w in ([1600] if quick else [1600,1920,1280]):
		await _resize(w)
		await _layout_pass()
		if w==1600: await _first_dinner()
		await _story_pass()
		if w==1600: await _extras()
		await _blizzard()
		print("LAYOUT ",w," views=",layouts[str(w)].size()," issues=",errors.size())
	check(shots.size()==(9 if quick else 10),"PNG 总数")
	var output:={"gpu":RenderingServer.get_video_adapter_name(),"method":RenderingServer.get_current_rendering_method(),
		"data_dir":g.files.folder,"assertions":checks,"pointer_clicks":clicks,"errors":errors,"layouts":layouts,
		"samples":samples,"shots":shots,"quick":quick,"ok":errors.is_empty()}
	var file:=FileAccess.open(qa.path_join("m3_e2e_results.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(output,"  ",false))
	file.close()
	print("M3 E2E assertions=",checks," clicks=",clicks," shots=",shots.size()," failures=",errors.size())
	g.queue_free()
	await create_timer(.38).timeout
	quit(0 if errors.is_empty() else 1)


func _operations() -> void:
	await click("plot_0")
	await audit("boiler")
	await click("build_enable")
	check(not g.state.plots[0].enabled and not g.world.smoke[0].visible,"停炉")
	await click("build_enable")
	await click("build_staff_1")
	check(g.state.plots[0].target==5,"设施减员")
	await click("build_staff_2")
	await click("build_district_3")
	await click("plot_23")
	await audit("salvage")
	await click("build_parts")
	check(g.state.plots[23].parts_mode,"加工组件")
	await click("build_parts")
	await click("build_demolish")
	check(g.prompt.visible,"拆除最后机修厂须确认")
	await click("reject")
	var stock:int=g.state.materials
	await click("plot_22")
	await click("build_6")
	await click("build_cancel")
	check(g.state.plots[22].kind==0 and g.state.materials==stock,"取消退还建材")
	await click("build_district_0")
	await click("plot_1")

func _preferences() -> void:
	await click("quality_balanced")
	check(not g.high_quality and not g.world.sky.sun.shadow_enabled and not g.world.sky.env.ssao_enabled,"平衡画质")
	await click("quality_high")
	check(g.high_quality and g.world.sky.env.volumetric_fog_enabled,"高画质")
	await click("auto_pause")
	check(not g.auto_pause,"晚间暂停开关")
	await click("auto_pause")
	for i in 4:
		var id:="mute_"+str(i)
		await click(id)
		check(g.muted[i] and AudioServer.is_bus_mute(i),"静音 "+id)
		await click(id)
		var slider:=widget("volume_"+str(i)) as HSlider
		var start:float=g.volume[i]
		var r:=slider.get_global_rect()
		await click_pos(r.position+r.size*Vector2(.75,.5))
		check(g.volume[i]>.70 and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(i)),g.volume[i]),"音量 "+id)
		slider.value=start*100.
	var cfg:=ConfigFile.new()
	check(cfg.load(g.files.folder.path_join("settings.cfg"))==OK,"设置落盘")
	check(cfg.get_value("settings","auto_pause",false) and cfg.get_value("settings","high_quality",false),"设置持久化")
	await click("fullscreen")
	await wait_frames(9)
	check(g.fullscreen and root.mode==Window.MODE_FULLSCREEN,"全屏")
	await click("fullscreen")
	await wait_frames(9)
	check(not g.fullscreen and root.mode==Window.MODE_WINDOWED,"窗口")
	root.size=Vector2i(1600,900)
	await wait_frames(8)

func _extras() -> void:
	await click("continue_game")
	check(g.state.day==14 and g.modal_key=="ending","继续最近自动档")
	await click("endingNew")
	await click("mode_1")
	check(g.state.difficulty==1 and g.state.climate.temp==1,"严苛")
	await key(KEY_F1)
	check(g.modal_key=="system" and g.modal.tab==2,"F1")
	await click("menu_title")
	await click("start")
	await click("mode_2")
	check(g.state.endless_mode and g.state.difficulty==2,"沙盒")
	await key(KEY_A)
	check(g.panel_key=="","单击 A 不打开舱单")
	for code in [KEY_W,KEY_A,KEY_S,KEY_D]:
		var rig=g.world.rig
		var origin:Vector3=rig.focus
		var down:=InputEventKey.new()
		down.keycode=code
		down.pressed=true
		Input.parse_input_event(down)
		await wait_frames(2)
		var travel:Vector3=(rig.focus-origin).rotated(Vector3.UP,-rig.spin)
		var direction:Vector3={KEY_W:Vector3.FORWARD,KEY_A:Vector3.LEFT,KEY_S:Vector3.BACK,KEY_D:Vector3.RIGHT}[code]
		var up:=down.duplicate() as InputEventKey
		up.pressed=false
		Input.parse_input_event(up)
		await wait_frames(2)
		check(travel.dot(direction)>.01 and g.panel_key=="","即时平移 "+OS.get_keycode_string(code))
	await key(KEY_HOME)
	await key(KEY_M)
	check(g.panel_key=="manifest","M 键打开舱单")
	await key(KEY_ESCAPE)
	await click("landmark_1")
	check(g.panel_key=="projects" and g.project==1,"隧道定位")
	await click("drawer_close")
	await key(KEY_HOME)
	await wait_frames(45)
	await click("district_2")
	check(g.panel_key=="roster" and g.district==2,"街区定位")
	await click("drawer_close")
	await key(KEY_HOME)
	await click("forecast")
	check(g.panel_key=="diagnose" and not g.review,"送达诊断")
	await click("drawer_close")
	await key(KEY_F9)
	check(g.panel_key=="law" and g.state.day==2,"跨局快读")
	await click("dock_chronicle")
	await audit("recorded_history")
	await click("chron_families")
	var idx:=-1
	for i in g.state.events.size():
		if g.state.events[i].person_id==D.CHEN: idx=i
	await click("chron_event_"+str(idx))
	check(g.event_index==idx and g.modal_key=="event","纪事重读")
	await click("evtAction")
	check(g.panel_key=="law" and g.panel.category==1,"黄点处置")
	await click("menu")
	await click("menu_title")


func _blizzard() -> void:
	g.start_state(snow_day.clone())
	g.set_speed(0)
	check(g.state.climate.weather=="大暴雪" and widget("forecast")!=null,"暴雪 HUD")
	await audit("day12")
	await click("weather")
	await audit("cancelled_flight")
	await click("weather_close")
	for k in ["manifest","projects","roster","chronicle","law","diagnose"]:
		await click("dock_"+k)
		if k=="law": await click("law_cat_5")
		await audit("day12_"+k)
		if k=="manifest":
			await click("drops_next")
			await audit("drops_back")
		if k=="chronicle":
			await click("chron_older")
			await click("chron_older")
			await audit("old_orders")
	await click("drawer_close")
	await click("log")
	await audit("messages")
	await click("log_close")
	g.to_title()

