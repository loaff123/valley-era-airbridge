extends "res://scripts/ui/ui_kit.gd"
## Modal pages retain their selected tab while a slot is saved or recovered.
const TABS := ["存档与读取","偏好设置","操作指南"]
const BUS_LABELS := ["主音量","背景配乐","环境声","操作音效"]
const BINDINGS := [
	["左键","选择地块、建筑或家庭黄点"],
	["W A S D / 中键","即时平移镜头"],
	["Q E / 右键","环视河谷，用滚轮缩放"],
	["Home","复位全景视角"],
	["Space","暂停或继续调度"],
	["1   2   3","切换至 1×、3×、8×"],
	["F","快进至晚饭，再按一次中断"],
	["B   R   L","建造、排班、法典"],
	["M   P","空投舱单、双工程"],
	["V   H","因果诊断、河谷纪事"],
	["F5   F9","快存、快读手动档 1"],
	["Esc   F1","菜单或返回、操作指南"]
]
const RULES := [
	["家庭照护","家中幼儿与病患会占用成人。托育、邻里拼托或诊所收治能让陪护者重返岗位。"],
	["五令铁闸","集中公灶 19:00 关窗。跨区延班、停客车、南桥断且无人代领时会错窗。开夜窗、恢复客车站台取餐，或通桥后由环线车代取。"],
	["选址与工时","街心适合托育和供暖，通途利配送，坡麓建煤窖可避粉尘。白班 07:00 至 17:00 逐时计产。"],
	["暴雪与脱困","奇数日 12:00 空投，第 11、13 日停飞。主线须在第 14 日 19:00 前贯通隧道，病亡至多 120 人。"]
]
var tab := 0


func render() -> void:
	box(330,83,940,734,GLASS,EDGE,6,true)
	line(356,83,888,2,GOLD)
	icon("seal",361,108,60,Color("ffe7b6"))
	txt("河谷调度室",439,103,353,47,29,PAPER,0,true)
	txt("V A L L E Y    /    A I R B R I D G E",440,146,350,25,14,GOLD)
	var caption := "标题画面" if game.title_active else "第 %d 日    %02d:%02d     ·     调度暂停"%[game.state.day,game.state.hour,game.state.minute]
	txt(caption,857,112,319,44,16,MUTED,2)
	btn("menu_close","×",1196,111,44,44,game.close_modal,"quiet",27)
	for i in 3:
		var x := 360+i*296
		btn("menu_tab_%d"%i,TABS[i],x,188,288,48,_switch.bind(i),"selected" if tab==i else "normal",18)
		icon(["chronicle","settings","help"][i],x+24,200,24,GOLD if tab==i else MUTED)
	match tab:
		0: _archives()
		1: _settings()
		2: _guide()
	line(360,727,880)
	btn("menu_quit","退出游戏",360,748,125,46,game.ask_quit,"quiet",17)
	if not game.title_active:
		btn("menu_title","返回标题",912,748,145,46,game.to_title,"normal",17)
	btn("menu_back","返回标题" if game.title_active else "返回调度",1072,748,168,46,game.close_modal,"gold",18)


func _switch(index:int) -> void:
	if tab==index: return
	tab = index
	redraw()


func _archives() -> void:
	txt("每日 19:00 自动存档",360,248,319,41,17,GOLD,0,true)
	txt("F5  快速保存至手动档 1      /      F9  快速读取",678,248,562,41,15,MUTED,2)
	for i in 4:
		var slot: Dictionary = game.slots[i]
		var y := 300+103*i
		var used: bool = slot.valid
		var backup: bool = slot.backup
		box(360,y,880,95,TILE if used else Color("152b37"),EDGE)
		line(360,y+14,3,67,RED if backup else (GOLD if i==0 else EDGE))
		txt("自动存档" if i==0 else "手动档  %d"%i,381,y+10,122,37,18,PAPER,0,true)
		var mode: String = slot.mode if used else ("损坏" if slot.exists else "未使用")
		txt(mode,381,y+49,127,31,15,RED if slot.exists and not used else MUTED)
		line(511,y+16,1,63)
		if used:
			txt(slot.date,534,y+5,185,32,17,GOLD,0,true)
			if backup:
				txt("主档损坏，已回退备份",730,y+5,176,32,15,RED,2,true)
			var servings := "%d 份"%slot.served if slot.served>=0 else "尚未结算"
			txt("存活 %d 人      上餐 %s"%[slot.alive,servings],534,y+36,367,26,15,PAPER)
			txt("保存于  "+str(slot.saved),534,y+62,367,25,14,MUTED)
		else:
			txt("主档与备份均无法读取" if slot.exists else "暂无调度记录",534,y+24,367,47,16,RED if slot.exists else MUTED)
		if i>0:
			btn("save_%d"%i,"保存",922,y+26,91,43,game.save_slot.bind(i)).disabled = game.title_active
		btn("load_%d"%i,"读取",1025,y+26,91,43,game.load_slot.bind(i),"selected" if used else "normal").disabled = not used
		btn("delete_%d"%i,"删除",1128,y+26,91,43,game.delete_slot.bind(i),"danger").disabled = not slot.exists


func _settings() -> void:
	box(360,259,421,446,TILE,EDGE)
	txt("声音",381,272,230,44,21,GOLD,0,true)
	line(381,324,378)
	# Give the native slider and checkboxes consistent amber handles at every DPI.
	var normal := _symbol('<circle cx="10" cy="10" r="8" fill="#f4b950" stroke="#11222c" stroke-width="2"/>')
	var hovered := _symbol('<circle cx="10" cy="10" r="9" fill="#ffe1a1" stroke="#11222c" stroke-width="2"/>')
	var on := _symbol('<rect x="1" y="1" width="18" height="18" rx="4" fill="#f4b950"/><path d="M5 10L9 14L15 6" fill="none" stroke="#11222c" stroke-width="2"/>')
	var off := _symbol('<rect x="1" y="1" width="18" height="18" rx="4" fill="#11222c" stroke="#9fb5c0"/>')
	for i in 4:
		var y := 334+i*89
		txt(BUS_LABELS[i],382,y,165,37,17,PAPER,0,true)
		var level := txt("%d%%"%roundi(game.volume[i]*100.),583,y,164,37,17,GOLD,2,true)
		var fader := HSlider.new()
		fader.name = "volume_%d"%i
		fader.min_value = 0.
		fader.max_value = 100.
		fader.step = 1.
		fader.value = game.volume[i]*100.
		fader.focus_mode = FOCUS_NONE
		fader.add_theme_icon_override("grabber",normal)
		fader.add_theme_icon_override("grabber_highlight",hovered)
		var track := style(INK,Color.TRANSPARENT,3)
		track.content_margin_top = 3
		track.content_margin_bottom = 3
		fader.add_theme_stylebox_override("slider",track)
		for key in ["grabber_area","grabber_area_highlight"]:
			fader.add_theme_stylebox_override(key,style(GOLD,Color.TRANSPARENT,3))
		put(fader,377,y+34,281,37)
		fader.mouse_filter = MOUSE_FILTER_STOP
		fader.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		fader.mouse_entered.connect(game.hover_sound)
		fader.drag_started.connect(game.world.audio.play_sfx.bind("ui_click"))
		fader.value_changed.connect(_volume.bind(i,level))
		var mute := CheckBox.new()
		mute.name = "mute_%d"%i
		mute.text = "静音"
		mute.button_pressed = game.muted[i]
		mute.focus_mode = FOCUS_NONE
		mute.add_theme_icon_override("checked",on)
		mute.add_theme_icon_override("unchecked",off)
		mute.add_theme_color_override("font_color",PAPER)
		mute.add_theme_font_size_override("font_size",16)
		put(mute,678,y+35,83,36)
		mute.mouse_filter = MOUSE_FILTER_STOP
		mute.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		mute.mouse_entered.connect(game.hover_sound)
		mute.toggled.connect(_mute.bind(i))
	box(799,259,441,446,TILE,EDGE)
	txt("画面与调度",821,272,335,44,21,GOLD,0,true)
	line(821,324,396)
	txt("画质档位",821,337,221,33,17,PAPER,0,true)
	btn("quality_high","高画质",821,382,192,43,_quality.bind(true),"selected" if game.high_quality else "normal")
	btn("quality_balanced","平衡画质",1025,382,192,43,_quality.bind(false),"normal" if game.high_quality else "selected")
	txt("平衡模式降低阴影、体积雾和环境光遮蔽的负载。",821,432,396,34,15,MUTED)
	line(821,483,396)
	txt("晚间结算自动暂停",821,505,242,42,17,PAPER,0,true)
	btn("auto_pause","开启" if game.auto_pause else "关闭",1099,505,118,42,_pause,"selected" if game.auto_pause else "normal")
	txt("每天 19:00 保存进度，开启后暂停并展示简报。",821,553,396,32,15,MUTED)
	line(821,600,396)
	txt("显示模式",821,626,224,45,17,PAPER,0,true)
	btn("fullscreen","全屏" if game.fullscreen else "窗口",1099,626,118,45,_fullscreen,"selected" if game.fullscreen else "normal")


func _symbol(body:String) -> ImageTexture:
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20">'+body+"</svg>")
	return ImageTexture.create_from_image(image)


func _volume(value:float,index:int,label:Label) -> void:
	game.volume[index] = value*.01
	label.text = "%d%%"%roundi(value)
	game.apply_settings()


func _mute(enabled:bool,index:int) -> void:
	game.muted[index] = enabled
	game.apply_settings()
	game.world.audio.play_sfx("ui_click")


func _pause() -> void:
	game.auto_pause = not game.auto_pause
	game.apply_settings()
	redraw()


func _quality(high:bool) -> void:
	game.high_quality = high
	game.apply_settings()
	redraw()


func _fullscreen() -> void:
	game.fullscreen = not game.fullscreen
	game.apply_settings()
	redraw()


func _guide() -> void:
	txt("快捷操作",360,246,306,38,19,GOLD,0,true)
	for i in BINDINGS.size():
		var item: Array = BINDINGS[i]
		var y := 292+i*35
		box(360,y,145,29,TILE,EDGE,4)
		txt(item[0],360,y,145,29,15,PAPER,1,true)
		txt(item[1],520,y,244,29,16,PAPER)
	line(779,259,1,443)
	txt("调度规则",806,246,363,38,19,GOLD,0,true)
	for i in RULES.size():
		var y: int = [291,381,497,612][i]
		icon(["people","clock","build","snow"][i],806,y+4,22,GOLD)
		txt(RULES[i][0],838,y,376,30,17,PAPER,0,true)
		txt(RULES[i][1],806,y+30,434,76 if i==1 else 52,16,MUTED,0,false,true)
