extends Node3D
## Presentation layer. Only sync_state reads simulation state. No renderer mutates the ledger.
const D=preload("res://scripts/sim/sim_defs.gd")
const S=preload("res://scripts/sim/sim_state.gd")
const CameraRig=preload("res://scripts/world/camera_rig.gd")
const Air=preload("res://scripts/world/atmosphere_controller.gd")
const Fabric=preload("res://scripts/world/valley_fabric.gd")
const Mixer=preload("res://scripts/audio/audio_manager.gd")
const RoofShader=preload("res://assets/shaders/roof_weather.gdshader")
const WindowShader=preload("res://assets/shaders/building_window.gdshader")
const FACILITY=["","nursery","kitchen","depot","boiler","clinic","greenhouse","salvage","coalpit"]
var rig:=CameraRig.new()
var sky:=Air.new()
var fabric:=Fabric.new()
var audio:=Mixer.new()
var prefabs:Dictionary={}
var windows:Array[ShaderMaterial]=[]
var plots:Array[Vector3]=[]
var hubs:Array[Vector3]=[]
var units:Dictionary={}
var pickers:Array=[]
var lights:Array=[]
var shutters:Array=[]
var clocks:Array=[]
var steps:Dictionary={}
var costumes:=0
var waiters:Array=[]
var crowd:Array=[]
var signal_lamps:Array=[]
var markers:Dictionary={}
var roofs:Array[Dictionary]=[]
var fleet:Array=[]
var cargo:Array=[]
var smoke:Dictionary={}
var structures:Array=[]
var rail_sites:Array=[]
var jib:Node3D
var hoists:Dictionary={}
var train:Node3D
var plane:Node3D
var propellers:Array=[]
var chutes:Array=[]
var t:=0.0
var drop_clock:=-1.0
var train_clock:=-1.0
var stop_at_station:=false
var last_drop:=0
var bridge_stage:=-1
var tunnel_stage:=-1
var hover:MeshInstance3D
var closed:=false
var freight:=false
var initialized:=false
var manual:=false
var lamp_power:=0.0

func _ready() -> void:
	add_child(rig)
	sky.camera=rig.camera
	add_child(sky)
	add_child(audio)
	for d in 5:
		var window:=ShaderMaterial.new()
		window.shader=WindowShader
		if d==4: window.set_shader_parameter("vehicle",true)
		windows.append(window)
		roofs.append({})
	add_child(fabric)
	fabric.build(self)
	_landmarks()
	for d in 4:
		_district(d)
	fabric.flush()
	_animate_city()
	hover=_block(self,Vector3.ZERO,Vector3(16,.13,12.8),_highlight())
	hover.visible=false

func asset(key:String) -> Node3D:
	if not prefabs.has(key):
		prefabs[key]=load("res://assets/models/"+key+".glb")
	var result:Node3D=prefabs[key].instantiate()
	return result

func place(key:String,pos:Vector3,angle:=0.,district:=4,parent:Node3D=self) -> Node3D:
	var result:=asset(key)
	parent.add_child(result)
	result.position=pos
	result.rotation.y=angle
	if key=="construction_site":
		hoists[result]=[result.find_child("Hoist",true,false),result.find_child("Hook",true,false)]
	for mesh:MeshInstance3D in result.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var mat:Material=mesh.mesh.surface_get_material(i)
			if key=="citizen_figure" and mat.resource_name in ["Overcoat","Excavator"]:
				var dyes:=["24384e","795335","34453f","54475c","26467a"] if mat.resource_name=="Overcoat" else ["a15d1f","43413b","d98831","433945","db9835"]
				mesh.set_surface_override_material(i,fabric.paint(dyes[costumes%5]))
			elif mat and mat.resource_name.begins_with("MatWindowGlow"):
				mesh.set_surface_override_material(i,windows[district])
			elif mat and mat.resource_name.begins_with("MatRoof"):
				if not roofs[district].has(mat):
					var tiles:=ShaderMaterial.new()
					tiles.shader=RoofShader
					tiles.set_shader_parameter("tint",mat.albedo_color)
					tiles.set_shader_parameter("tiles",mat.albedo_texture)
					roofs[district][mat]=tiles
				mesh.set_surface_override_material(i,roofs[district][mat])
	if key=="citizen_figure":
		steps[result]=[result.find_child("LeftLeg",true,false),result.find_child("RightLeg",true,false)]
		costumes+=1
	return result

func _highlight() -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color=Color(1.,.73,.24,.42)
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func _block(parent:Node3D,pos:Vector3,size:Vector3,material:Material) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	var box:=BoxMesh.new()
	box.size=size
	m.mesh=box
	m.material_override=material
	parent.add_child(m)
	m.position=pos
	return m

func _lamp(pos:Vector3,energy:float,reach:float,parent:Node3D=self) -> OmniLight3D:
	var light:=OmniLight3D.new()
	light.light_color=Color("ffad51")
	light.omni_range=reach
	light.omni_attenuation=1.27
	light.light_energy=energy
	light.light_volumetric_fog_energy=.42
	light.shadow_enabled=false
	parent.add_child(light)
	light.position=pos
	lights.append([light,energy])
	return light

func _steam(origin:Vector3,parent:Node3D) -> GPUParticles3D:
	var p:=GPUParticles3D.new()
	var m:=ParticleProcessMaterial.new()
	m.direction=Vector3(.21,1.,.07)
	m.spread=8
	m.initial_velocity_min=1.7
	m.initial_velocity_max=2.7
	m.gravity=Vector3(.44,-.14,.1)
	m.scale_min=.62
	m.scale_max=1.21
	m.angular_velocity_min=-18
	m.angular_velocity_max=18
	var grad:=Gradient.new()
	grad.colors=PackedColorArray([Color(1,1,1,.0),Color(1,1,1,.32),Color(.86,.91,1,.0)])
	grad.offsets=PackedFloat32Array([0.,.17,1.])
	m.color_ramp=GradientTexture1D.new()
	m.color_ramp.gradient=grad
	var curve:=Curve.new()
	curve.add_point(Vector2(0,.16))
	curve.add_point(Vector2(1.,1.))
	m.scale_curve=CurveTexture.new()
	m.scale_curve.curve=curve
	p.process_material=m
	p.amount=34
	p.lifetime=5.
	p.preprocess=5.
	p.visibility_aabb=AABB(Vector3(-6,-2,-6),Vector3(24,24,16))
	var quad:=QuadMesh.new()
	quad.size=Vector2(6.,6.)
	var tex:=GradientTexture2D.new()
	tex.fill=GradientTexture2D.FILL_RADIAL
	tex.fill_from=Vector2(.5,.5)
	tex.fill_to=Vector2(1.,.5)
	tex.gradient=Gradient.new()
	tex.gradient.colors=PackedColorArray([Color(.96,.98,1.,.84),Color(.8,.9,.94,0)])
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=tex
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo=true
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_keep_scale=true
	quad.material=mat
	p.draw_pass_1=quad
	p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.position=origin
	return p

func _pick(kind:String,id:int,d:int,pos:Vector3,size:Vector3) -> void:
	pickers.append({"kind":kind,"id":id,"district":d,"world_pos":pos,
		"bounds":AABB(pos-Vector3(size.x*.5,0,size.z*.5),size)})

func pick_at_screen_pos(pos:Vector2) -> Dictionary:
	var eye:=rig.camera.project_ray_origin(pos)
	var ray:=rig.camera.project_ray_normal(pos)
	var closest:=INF
	var best:Dictionary={}
	for item in pickers:
		if item.kind=="spotlight" and not markers[item.id].visible: continue
		var point:Variant=item.bounds.intersects_ray(eye,ray)
		if point==null: continue
		var dist:=eye.distance_to(point)
		if dist<closest:
			closest=dist
			best=item
	if best.is_empty() and ray.y<-.001:
		var ground:=eye-ray*(eye.y/ray.y)
		if absf(ground.x)>21 and absf(ground.x)<106 and absf(ground.z)<90:
			var d:=(2 if ground.x>0 else 0)+int(ground.z>0)
			return {"kind":"district","id":d,"district":d,"world_pos":hubs[d]}
	return best.duplicate()

func focus_on_world_pos(pos:Vector3,zoom:=42.) -> void:
	rig.focus_on_world_pos(pos,zoom)

func _landmarks() -> void:
	place("bridge_north",Vector3(0,0,-31))
	_pick("bridge",0,-1,Vector3(0,0,-31),Vector3(42,6,10))
	for name_id in ["broken","scaffold","fixed"]:
		structures.append(place("bridge_south_"+name_id,Vector3(0,0,31)))
	jib=structures[1].find_child("CraneJib",true,false)
	_pick("bridge",1,-1,Vector3(0,-3,31),Vector3(42,9,11))
	for name_id in ["blocked","open"]:
		rail_sites.append(place("tunnel_portal_"+name_id,Vector3(55,0,-73)))
	rail_sites.append(place("construction_site",Vector3(69,0,-72),0.))
	var work_light:=OmniLight3D.new()
	rail_sites[2].add_child(work_light)
	work_light.position=Vector3(-7.8,4.6,2.)
	work_light.light_color=Color("ffbc6d")
	work_light.light_energy=14.
	work_light.omni_range=14.
	_pick("tunnel",1,2,Vector3(55,0,-75),Vector3(16,12,9))
	place("airdrop_yard",Vector3(41,0,-76))
	_block(self,Vector3(55,11,-88),Vector3(11.,3.,21.),fabric.rock)
	_block(self,Vector3(55,4,-95),Vector3(14.,12.,2.),fabric.iron)
	train=place("rescue_train",Vector3(55,.225,-72))
	train.visible=false
	var beam:=SpotLight3D.new()
	train.add_child(beam)
	beam.position=Vector3(0,3.25,.1)
	beam.rotation.y=PI
	beam.light_color=Color("ffda89")
	beam.light_energy=175
	beam.spot_range=30
	beam.spot_angle=22
	beam.light_volumetric_fog_energy=2.1
	var headlight:=OmniLight3D.new()
	train.add_child(headlight)
	headlight.position=Vector3(0,2.65,.85)
	headlight.light_color=Color("ffbc60")
	headlight.omni_range=7.
	headlight.light_energy=8.
	_steam(Vector3(0,4.43,-1.777),train)
	plane=place("cargo_plane",Vector3(0,50,0))
	plane.rotation.y=PI/2.
	for key in ["PropLeft","PropRight"]:
		propellers.append(plane.find_child(key,true,false))
	for i in 5:
		chutes.append(place("parachute_crate",Vector3.ZERO))

func _district(d:int) -> void:
	var side:=1 if d>=2 else -1
	var zdir:=1 if d%2==1 else -1
	var hub:=Vector3(side*43,0,zdir*42)
	hubs.append(hub)
	var angle:=0. if zdir<0 else PI
	var canteen:=place("canteen_hub",hub,angle,d)
	clocks.append([canteen.find_child("HourHand",true,false),canteen.find_child("MinuteHand",true,false)])
	shutters.append(canteen.find_child("Shutter",true,false))
	_pick("district",d,d,hub,Vector3(15,8,9))
	fabric.box(hub-Vector3.UP*.104,Vector3(16.8,.21,13),fabric.walk)
	_lamp(Vector3(-2,3.2,5.36),3.2,8.5,canteen)
	_lamp(Vector3(1,7.8,4.1),2.,7.,canteen)
	var waiting:=Node3D.new()
	canteen.add_child(waiting)
	waiters.append(waiting)
	var warning:=_lamp(Vector3(-2,1.7,5.5),1.,4.4,waiting)
	warning.light_color=Color("ff6537")
	signal_lamps.append(warning)
	for i in 5:
		var pedestrian:=place("citizen_figure",Vector3(-2.6+i*.86,.19,5.13+i*.29),PI+.04*i,d,waiting)
		pedestrian.scale=Vector3.ONE*(1.+.03*(i%3))
	for x in [24.6,38.,72.]:
		_lamp(Vector3(side*x,4.,zdir*33),6.,11.)
	for along in [7.,20.,47.,60.,73.]:
		_lamp(Vector3(side*25,4.25,zdir*along),10.,12.)
	for j in [7.,47.,75.]:
		for dx in [52.,77.]:
			_lamp(Vector3(side*dx,3.2,zdir*j),4.6,9.5)
	_lamp(Vector3(side*17.,4.,zdir*31.),6.,14.)
	for j in 6:
		var id:=6*d+j
		var x:float=side*[65.,65.,43.,43.,84.,84.][j]
		var z:float=zdir*[18.6,42.6,18.6,60.,18.6,42.6][j]
		var v:=Vector3(x,.22,z)
		plots.append(v)
		_pick("plot",id,d,v,Vector3(16,1.2,12.6))
		var trim:=fabric.paint(["eed383","ffa832","83bdd2"][j>>1],.13,.5)
		fabric.box(v-Vector3.UP*.28,Vector3(16,.53,12.8),fabric.rock)
		fabric.box(v,Vector3(15.64,.09,12.55),fabric.walk)
		for edge in [-1,1]:
			fabric.box(v+Vector3(edge*7.64,.09,0),Vector3(.29,.14,12.45),trim)
			if j>>1==1:
				for line in 8:
					fabric.box(v+Vector3(-6.86+1.96*line,.096,edge*6.05),Vector3(1.27,.16,.32),trim)
			else:
				fabric.box(v+Vector3(0,.09,edge*6.05),Vector3(15.5,.18,.29),trim)
			for corner in [-1,1]:
				fabric.box(v+Vector3(edge*7.65,.26,corner*6.04),Vector3(.62,.56,.62),fabric.rock)
				fabric.box(v+Vector3(edge*7.65,.56,corner*6.04),Vector3(.7,.13,.7),trim)

func _animate_city() -> void:
	for j in 2:
		var tram:=place("tram_car",Vector3.ZERO)
		var trail:=Node3D.new()
		tram.add_child(trail)
		_block(trail,Vector3(0,.63,-7.15),Vector3(2.65,.51,5.),fabric.iron)
		for axle in [-8.7,-5.6]:
			for edge in [-1,1]:
				var wheel:=MeshInstance3D.new()
				var hub:=CylinderMesh.new()
				hub.top_radius=.36
				hub.bottom_radius=.36
				hub.height=.24
				hub.radial_segments=12
				wheel.mesh=hub
				wheel.rotation.z=PI*.5
				wheel.material_override=fabric.iron
				wheel.position=Vector3(.8*edge,.32,axle)
				trail.add_child(wheel)
		for k in 3:
			_block(trail,Vector3(0,1.61,-5.6-k*1.52),Vector3(2.17,1.63,1.44),fabric.wood)
			for ring in [-.5,.5]:
				_block(trail,Vector3(0,1.61,-5.6-k*1.52+ring),Vector3(2.21,1.68,.08),fabric.iron)
		cargo.append(trail)
		fleet.append(tram)
	for j in 6:
		fleet.append(place("supply_truck",Vector3.ZERO))
	for i in 48:
		crowd.append(place("citizen_figure",Vector3.ZERO))


func _sync_plots(s:S) -> void:
	var heat:=[0.,0.,0.,0.]
	for id in 24:
		var p:Dictionary=s.plots[id]
		var d:=floori(id/6.0)
		var kind:int=-1 if p.remaining>0 else p.kind
		if not units.has(id) or units[id].kind!=kind:
			if units.has(id) and units[id].node:
				hoists.erase(units[id].node)
				units[id].node.queue_free()
				smoke.erase(id)
			var node:Node3D
			if kind!=0:
				var key:String="construction_site" if kind==-1 else "bldg_"+FACILITY[kind]
				node=place(key,plots[id]+Vector3.UP*.05,0.,d)
				if kind in [2,4]:
					smoke[id]=_steam(Vector3(-4,15,-2.7) if kind==4 else Vector3(4.6,10,-2.6),node)
			units[id]={"kind":kind,"node":node}
			for pick in pickers:
				if pick.kind=="plot" and pick.id==id:
					pick.bounds.size.y=1.2 if not kind else (15. if kind==4 else 7.)
		if kind==4 and s.coal>0:
			heat[d]=minf(1.,heat[d]+p.staff*D.zone_bonus(id,kind)/(115.*D.STAFF[kind]))
		if smoke.has(id):
			smoke[id].emitting=p.staff>0 and s.coal>0
			smoke[id].visible=smoke[id].emitting
	for d in 4:
		var coverage:float=heat[d]
		if s.history.size()>0 and s.hour>=19:
			coverage=minf(coverage,s.heat_ratio[d]/100.)
		windows[d].set_shader_parameter("heat_ratio",coverage)
		for roof in roofs[d].values():
			roof.set_shader_parameter("heat_ratio",coverage)

func _spots(s:S) -> void:
	# Replaying an earlier save must retire the old household's marker and hit box.
	for id in markers:
		markers[id].visible=false
	for event in s.events:
		var id:int=event.person_id
		if markers.has(id):
			markers[id].visible=true
			continue
		var d:int=event.district
		var pos:Vector3=hubs[d]+Vector3(0,10.75,0)
		if id!=D.CHEN:
			# Residential row, clear of all six building footprints.
			pos=Vector3((64. if id!=D.SUN else 87.)*(1 if d>=2 else -1),11.,5.15*(1 if d%2 else -1))
		var dot:=MeshInstance3D.new()
		dot.mesh=SphereMesh.new()
		var mat:=StandardMaterial3D.new()
		mat.emission_enabled=true
		mat.emission=Color("ffbb35")
		mat.emission_energy_multiplier=1.84
		mat.albedo_color=Color("f0a72a")
		dot.material_override=mat
		add_child(dot)
		dot.position=pos
		markers[id]=dot
		_pick("spotlight",id,d,pos-Vector3.UP*1.4,Vector3.ONE*2.8)

func sync_state(s:S,instant:=false,display_hour:float=-1.,override_temp:int=999) -> void:
	var h:=display_hour if display_hour>=0 else s.hour+s.minute/60.
	sky.set_weather(h,s.climate.weather,s.climate.temp if override_temp==999 else override_temp,instant)
	audio.sync_state(s)
	_sync_plots(s)
	var stage:int=s.projects[0].stage
	var railway:int=2 if s.projects[1].complete else int(s.projects[1].stage>0 or s.projects[1].hours>0)
	structures[0].visible=stage==0
	structures[1].visible=stage in [1,2]
	structures[1].find_child("LiftSpan",true,false).visible=stage==2
	structures[2].visible=stage==3
	rail_sites[0].visible=railway!=2
	rail_sites[1].visible=railway==2
	rail_sites[2].visible=railway==1
	if railway==2 and tunnel_stage!=2: train_clock=0.
	if railway!=2: train_clock=-1.
	bridge_stage=stage
	tunnel_stage=railway
	freight=s.laws[D.Law.TRAM]==1
	closed=(s.laws[D.Law.MEAL]==1 and (h>=19 or h<6.5)) or (s.laws[D.Law.MEAL]==2 and (h>=20 or h<6.5))
	for d in 4:
		var door:Node3D=shutters[d]
		clocks[d][0].rotation.z=-h*TAU/12.
		clocks[d][1].rotation.z=-h*TAU
		if instant: door.position.y=0 if closed else 2.46
		var missed:int=s.last_dinner.districts[d].window_missed if not s.last_dinner.is_empty() else 0
		waiters[d].visible=closed and missed>0
	var n:=s.drops.size()
	if n!=last_drop:
		drop_clock=0. if n>0 and s.drops.back().day==s.day and h>=12. and h<12.5 else -1.
		last_drop=n
	_spots(s)
	initialized=true
	_motion(0.)

func _motion(dt:float) -> void:
	t+=dt
	# The tower head swings around its slewing ring until the suspended span engages.
	if bridge_stage in [1,2]:
		var pivot:=Vector3(-13,10.6,5.7)
		jib.rotation.y=.21*sin(.39*t) if bridge_stage==1 else 0.
		jib.position=pivot-jib.basis*pivot
	for site in hoists:
		if site.visible:
			var lift:=1.45*(.5+.5*sin(t*.97+site.position.x))
			hoists[site][0].scale.y=(6.09-lift)/6.09
			hoists[site][1].position.y=4.308+lift
	lamp_power=sky.night
	for pair in lights:
		pair[0].light_energy=pair[1]*(.025+lamp_power)
	for key in markers:
		markers[key].scale=Vector3.ONE*(1.2+.27*sin(t*3.))
	for d in 4:
		var door:Node3D=shutters[d]
		door.position.y=move_toward(door.position.y,0. if closed else 2.46,dt*2.35)
		door.visible=door.position.y<2.44
		if waiters[d].visible:
			signal_lamps[d].light_energy=2.2+sin(t*3)
			for j in 5:
				var citizen:Node3D=waiters[d].get_child(j+1)
				citizen.position.x=-2.7+j*.91+.28*sin(t+j*3)
				citizen.position.y=.22+.026*sin(t*5+j)
				citizen.rotation.y=PI+j*.16+.32*sin(t+j)
				steps[citizen][0].rotation.x=-.13+.077*sin(t*4+j)
				steps[citizen][1].rotation.x=-steps[citizen][0].rotation.x
	for i in fleet.size():
		var v:Node3D=fleet[i]
		var north:=i%2==0
		var available:=north or bridge_stage==3
		var length_m:=86. if available else 26.
		var origin:=0. if available else (56. if i==1 else -56.)
		# Quarter-cycle spacing keeps cross-river freight clear of tram silhouettes.
		var phase:float=t*(.075 if available else .176)+[.18,.25,.18+PI/2.,.25+PI/2.,1.71,-.49,.3,2.6][i]
		var travel:=sin(phase)*length_m+origin
		var facing:=1. if cos(phase)>0 else -1.
		if i<2:
			v.position=Vector3(travel,.12,(-31. if north else 31.)-1.8)
			v.rotation.y=facing*PI/2.
			cargo[i].visible=freight
		elif i<4:
			v.position=Vector3(travel,.12,(-31. if north else 31.)+2.35)
			v.rotation.y=facing*PI/2.
		else:
			v.position=Vector3((27.2 if i<6 else 31.5)*(1. if north else -1.),.07,sin(phase)*88)
			v.rotation.y=0 if facing>0 else PI
	for i in crowd.size():
		var c:Node3D=crowd[i]
		var swing:=-.18+.32*sin(t*5.9+i*4.2)
		steps[c][0].rotation.x=swing
		steps[c][1].rotation.x=-swing
		var a:=t*.029+i*2.397
		c.position=Vector3((22.8+float(i%3)*.42)*(1 if i%2 else -1),.146+.032*sin(t*9.+i),sin(a)*82)
		c.rotation.y=0. if cos(a)>0 else PI
	if train_clock>=0:
		var rate:=1.-smoothstep(4.,5.5,train_clock) if stop_at_station else 1.
		train_clock+=dt*rate
	train.visible=train_clock>=0
	train.position.z=-73.+clampf(train_clock*4.4,0.,61.)
	if drop_clock>=0: drop_clock+=dt
	plane.visible=drop_clock>=0 and drop_clock<13
	if plane.visible:
		plane.rotation=Vector3(.026,1.634,.34)
		plane.position=Vector3(-86+drop_clock*19,47,-15-drop_clock*1.2)
		for prop in propellers: prop.rotate_z(dt*51)
	for i in 5:
		var p:Node3D=chutes[i]
		var age:=drop_clock-2.95-i*.65
		p.visible=age>=0 and age<9.
		if p.visible:
			var gust:=Vector3(-29.+i*13+age*1.85,38.-age*4.17,-24.+(i%2)*14-age*2)
			var landing:Vector3=[Vector3(-43,.34,-60),Vector3(-28,.34,-46),Vector3(28,.34,-46),
				Vector3(43,.34,-60),Vector3(41,.34,-76)][i]
			p.position=gust.lerp(landing,smoothstep(3.7,9.,age))
			p.position.y=gust.y
			p.rotation.z=.097*sin(age*2.2+i)

func _process(dt:float) -> void:
	if not initialized: return
	_motion(0. if manual else dt)
	if not manual:
		if not rig.interactive or get_viewport().gui_get_hovered_control()!=null:
			hover.visible=false
			return
		var hit:=pick_at_screen_pos(get_viewport().get_mouse_position())
		hover.visible=hit.get("kind")=="plot"
		if hover.visible: hover.position=hit.world_pos+Vector3.UP*.19

