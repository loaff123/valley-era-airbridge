extends Control
## All HUD coordinates are logical pixels on the 1600×900 canvas.
const D=preload("res://scripts/sim/sim_defs.gd")
const S=preload("res://scripts/sim/sim_state.gd")
const E=preload("res://scripts/sim/sim_engine.gd")
const Art=preload("res://scripts/ui/glyph.gd")
const MEDIUM=preload("res://assets/fonts/NotoSansSC-Medium.ttf")
const PAPER=Color("f3efe0")
const MUTED=Color("9fb5c0")
const GOLD=Color("f4b950")
const MINT=Color("6ed8b3")
const RED=Color("ee7660")
const INK=Color("11222c")
const EDGE=Color("3d5a6b")
const TILE=Color("1b3543")
const SEAL=Color("c84736")
const GLASS=Color("10232ef2")
static var heavy:FontVariation
var game

func mount(host,parent:Node,at:Vector2,area:Vector2) -> void:
	game=host
	mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(self)
	position=at
	size=area

func clear_ui() -> void:
	for node in get_children():
		remove_child(node)
		node.queue_free()

func render() -> void:
	pass

func redraw() -> void:
	clear_ui()
	render()

func style(fill:Color,edge:Color,radius:=5,shadow:=false) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=edge
	s.set_border_width_all(1 if edge.a>0 else 0)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(0)
	if shadow:
		s.shadow_color=Color(0.01,.04,.06,.4)
		s.shadow_size=8
		s.shadow_offset=Vector2(0,4)
	return s

func put(c:Control,x:float,y:float,w:float,h:float) -> void:
	c.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(c)
	c.position=Vector2(x,y)
	c.size=Vector2(w,h)

func box(x:float,y:float,w:float,h:float,fill:Color=TILE,edge:Color=EDGE,radius:=5,shadow:=false) -> Panel:
	var c:=Panel.new()
	c.add_theme_stylebox_override("panel",style(fill,edge,radius,shadow))
	put(c,x,y,w,h)
	return c

func txt(value:String,x:float,y:float,w:float,h:float,px:=16,color:Color=PAPER,align:=0,bold:=false,wrap:=false) -> Label:
	var c:=Label.new()
	c.text=value
	c.horizontal_alignment=align as HorizontalAlignment
	c.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	c.add_theme_font_size_override("font_size",maxi(15,px))
	c.add_theme_color_override("font_color",color)
	if heavy==null:
		heavy=FontVariation.new()
		heavy.base_font=MEDIUM
		heavy.variation_embolden=.36
	c.add_theme_font_override("font",heavy if bold else MEDIUM)
	c.add_theme_constant_override("line_spacing",1)
	if wrap:
		c.size=Vector2(w,h)
		c.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	c.set_meta("allocation",Vector2(w,h))
	put(c,x,y,w,h)
	return c

func btn(id:String,value:String,x:float,y:float,w:float,h:float,action:Callable,kind:="normal",px:=16) -> Button:
	var b:=Button.new()
	b.name=id
	b.text=value
	b.focus_mode=FOCUS_NONE
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",maxi(15,px))
	b.add_theme_font_override("font",MEDIUM)
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	var fill:=TILE
	var rim:=EDGE
	var ink:=PAPER
	match kind:
		"gold":
			fill=GOLD
			rim=Color("ffd789")
			ink=INK
		"quiet":
			fill=Color.TRANSPARENT
			rim=Color.TRANSPARENT
			ink=MUTED
		"selected":
			fill=Color("433b2a")
			rim=GOLD
			ink=GOLD
		"danger":
			fill=Color("492c2c")
			rim=Color("ad5240")
			ink=Color("ffa08d")
	b.add_theme_stylebox_override("normal",style(fill,rim))
	b.add_theme_stylebox_override("hover",style(Color("ffd488") if kind=="gold" else Color("32505c"),GOLD))
	b.add_theme_stylebox_override("pressed",style(Color("db9e39") if kind=="gold" else Color("426475"),PAPER))
	b.add_theme_stylebox_override("disabled",style(Color("182c37"),Color("2e4650")))
	b.add_theme_color_override("font_color",ink)
	b.add_theme_color_override("font_hover_color",INK if kind=="gold" else PAPER)
	b.add_theme_color_override("font_pressed_color",INK if kind=="gold" else GOLD)
	b.add_theme_color_override("font_disabled_color",Color("8397a0"))
	b.set_meta("allocation",Vector2(w,h))
	put(b,x,y,w,h)
	b.mouse_filter=MOUSE_FILTER_STOP
	b.mouse_entered.connect(func():
		if not b.disabled: game.hover_sound())
	b.pressed.connect(func():
		game.world.audio.play_sfx("ui_click")
		if action.is_valid(): action.call())
	return b

func line(x:float,y:float,w:float,h:=1.0,color:Color=EDGE) -> ColorRect:
	var c:=ColorRect.new()
	c.color=color
	put(c,x,y,w,h)
	return c

func bar(x:float,y:float,w:float,h:float,ratio:float,color:Color=GOLD) -> void:
	box(x,y,w,h,Color("0a1922"),Color.TRANSPARENT,3)
	if ratio>0: box(x,y,maxf(1.,w*clampf(ratio,0.,1.)),h,color,Color.TRANSPARENT,3)

func icon(key:String,x:float,y:float,sz:float,color:Color=GOLD) -> Control:
	var c:=Art.new()
	c.key=key
	c.ink=color
	put(c,x,y,sz,sz)
	return c
