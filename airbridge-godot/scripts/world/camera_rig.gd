extends Node3D

var camera := Camera3D.new()
var focus := Vector3(0,1,0)
var yaw := -0.10
var pitch := 0.79
var distance := 248.0
var center := focus
var spin := yaw
var tilt := pitch
var radius := distance
var interactive := true

func _ready() -> void:
	camera.fov = 38
	camera.near = 0.18
	camera.far = 900
	add_child(camera)
	camera.current = true
	update_view(true)

func home() -> void:
	focus=Vector3(0,1,0)
	yaw=-0.10
	pitch=0.79
	distance=248

func focus_on_world_pos(pos:Vector3,zoom:float=42.0) -> void:
	focus=pos
	distance=clampf(zoom,10,308)
	pitch=clampf(0.31+0.0025*distance,0.31,0.86)

func frame(pos:Vector3, eye:Vector3, snap:=true) -> void:
	focus=pos
	var v:=eye-pos
	yaw=atan2(v.x,v.z)
	pitch=asin(v.normalized().y)
	distance=v.length()
	if snap: update_view(true)

func update_view(snap:bool,dt:=0.0) -> void:
	var k:=1.0 if snap else 1-exp(-dt*10)
	center=center.lerp(focus,k)
	spin=lerp_angle(spin,yaw,k)
	tilt=lerpf(tilt,pitch,k)
	radius=lerpf(radius,distance,k)
	var offset:=Vector3(sin(spin)*cos(tilt),sin(tilt),cos(spin)*cos(tilt))*radius
	camera.global_position=center+offset
	camera.look_at(center)

func _unhandled_input(e:InputEvent) -> void:
	if not interactive: return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			distance=clampf(distance*(0.86 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.16),10,308)
			pitch=clampf(pitch*0.68+0.32*clampf(0.25+distance*0.0023,0.27,0.86),0.15,1.45)
	if e is InputEventMouseMotion:
		if e.button_mask&MOUSE_BUTTON_MASK_RIGHT:
			yaw-=e.relative.x*0.006
			pitch=clampf(pitch+e.relative.y*0.005,0.16,1.45)
		if e.button_mask&MOUSE_BUTTON_MASK_MIDDLE:
			focus+=Vector3(-e.relative.x,0,-e.relative.y).rotated(Vector3.UP,spin)*radius*0.001
	if e is InputEventKey and e.pressed and e.keycode==KEY_HOME:
		home()

func _process(dt:float) -> void:
	if not interactive: return
	var motion:=Vector3(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),0,
		float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
	focus+=motion.limit_length().rotated(Vector3.UP,spin)*maxf(radius*0.49,10.0)*dt
	yaw+=(float(Input.is_key_pressed(KEY_Q))-float(Input.is_key_pressed(KEY_E)))*1.25*dt
	focus.x=clampf(focus.x,-111,111)
	focus.z=clampf(focus.z,-115,115)
	update_view(false,dt)
