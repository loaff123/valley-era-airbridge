extends Node3D

var env := Environment.new()
var sun := DirectionalLight3D.new()
var sky_mat := ProceduralSkyMaterial.new()
var rain: GPUParticles3D
var flakes: GPUParticles3D
var wet := 0.0
var snow := 0.0
var night := 0.0
var ice := 0.0
var mist := 0.0
var hour := 8.5
var goals := [0.,0.,0.,0.,0.,8.5]
var camera: Camera3D

func _ready() -> void:
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.sky_material=sky_mat
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=.79
	env.adjustment_enabled=true
	env.adjustment_contrast=1.1
	env.adjustment_saturation=1.06
	env.glow_enabled=true
	env.glow_intensity=.55
	env.glow_bloom=.021
	env.glow_hdr_threshold=1.15
	env.ssao_enabled=true
	env.ssao_radius=1.85
	env.ssao_intensity=2.4
	env.ssao_power=1.57
	env.ssr_enabled=true
	env.ssr_max_steps=42
	env.fog_enabled=true
	env.fog_sky_affect=.33
	env.volumetric_fog_enabled=true
	env.volumetric_fog_length=178
	env.volumetric_fog_detail_spread=1.1
	env.volumetric_fog_albedo=Color("c2ccd1")
	env.volumetric_fog_ambient_inject=.22
	env.volumetric_fog_sky_affect=.22
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=420
	sun.directional_shadow_blend_splits=true
	sun.shadow_normal_bias=1.3
	sun.shadow_bias=.045
	sun.light_angular_distance=.58
	add_child(sun)
	rain=_precip(false)
	flakes=_precip(true)
	_apply()

func _precip(blizzard:bool) -> GPUParticles3D:
	var p:=GPUParticles3D.new()
	var m:=ParticleProcessMaterial.new()
	p.process_material=m
	p.amount=35000 if blizzard else 19500
	p.lifetime=6.0 if blizzard else 2.0
	p.preprocess=p.lifetime
	p.visibility_aabb=AABB(Vector3(-180,-85,-180),Vector3(360,210,360))
	m.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents=Vector3(115,8,110)
	m.direction=Vector3(.46,-1,.18) if blizzard else Vector3(-.14,-1,.05)
	m.spread=18 if blizzard else 2
	m.initial_velocity_min=9 if blizzard else 33
	m.initial_velocity_max=15 if blizzard else 42
	m.gravity=Vector3(1,-1,0) if blizzard else Vector3(0,-7,0)
	m.scale_min=.48
	m.scale_max=1.34
	m.particle_flag_align_y=true
	var shape:=QuadMesh.new()
	shape.size=Vector2(.131,.219) if blizzard else Vector2(.029,.79)
	var mat:=StandardMaterial3D.new()
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale=true
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color(.8,.88,.98,.68 if blizzard else .26)
	shape.material=mat
	p.draw_pass_1=shape
	p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting=false
	add_child(p)
	p.position=Vector3(-24 if blizzard else 4,39,0)
	return p

func set_weather(time_of_day:float, weather:String, temperature:int, instant:=false) -> void:
	goals=[float(weather=="冷雨"),1.0 if weather=="大暴雪" else (clampf(.24+(-18.-temperature)*.075,.24,.55) if weather=="霜冻" else 0.),
		smoothstep(16.4,19.4,time_of_day)+1.-smoothstep(5.,7.5,time_of_day),
		clampf((-10.-temperature)/11.,0.,1.),float(weather=="山雾"),time_of_day]
	if instant:
		hour=time_of_day
		_update(1.)

func _process(delta:float) -> void:
	_update(1.-exp(-delta*1.5))
	if camera:
		var target:Vector3=camera.global_position-camera.global_basis.z*minf(52,camera.global_position.y*.83)
		var near:=clampf(1.-camera.global_position.y/120.,0.,1.)
		for p in [rain,flakes]:
			p.position.z=target.z*near
			p.position.x=target.x*near+(-24 if p==flakes else 4)

func _update(k:float) -> void:
	wet=lerpf(wet,goals[0],k)
	snow=lerpf(snow,goals[1],k)
	night=lerpf(night,goals[2],k)
	ice=lerpf(ice,goals[3],k)
	mist=lerpf(mist,goals[4],k)
	hour=fposmod(hour+k*(fposmod(float(goals[5])-hour+12.,24.)-12.),24.)
	_apply()

func _apply() -> void:
	RenderingServer.global_shader_parameter_set("night_factor",night)
	RenderingServer.global_shader_parameter_set("snow_amount",snow)
	RenderingServer.global_shader_parameter_set("rain_wetness",wet)
	RenderingServer.global_shader_parameter_set("ice_edge",ice)
	rain.visible=wet>.06
	rain.emitting=wet>.06
	flakes.visible=snow>.65
	flakes.emitting=snow>.65
	rain.amount_ratio=wet
	flakes.amount_ratio=snow
	var overcast:=maxf(wet,maxf(mist,snow))
	var noon:=clampf(1.-absf(hour-12.5)/5.5,0.,1.)
	var amber:=Color("ffbf81").lerp(Color("fff0d5"),noon)
	sun.rotation_degrees=Vector3(-28.-noon*29.,-52. if hour<13 else 47.,0.)
	sun.light_color=amber.lerp(Color("b4d7ff"),maxf(overcast*.72,night))
	sun.light_energy=lerpf(1.62,.26,night)*(1.-overcast*.35)
	env.tonemap_exposure=lerpf(.76,1.08,night)
	env.ambient_light_color=Color("b6cee1").lerp(Color("859ec4"),night)
	env.ambient_light_energy=lerpf(.54,.405,night)
	sky_mat.sky_top_color=Color("457895").lerp(Color("18293e"),night)
	sky_mat.sky_horizon_color=Color("ecd8b6").lerp(Color("48607a"),night)
	sky_mat.ground_horizon_color=sky_mat.sky_horizon_color
	sky_mat.ground_bottom_color=Color("273e48")
	env.background_energy_multiplier=lerpf(.48,.46,night)
	env.fog_light_color=Color("a2baca").lerp(Color("405776"),night)
	env.fog_light_energy=lerpf(.86,.56,night)
	env.fog_density=.00065+.001*wet+.00111*snow+.004*mist
	env.volumetric_fog_density=.00018+.00061*wet+.003*mist+.00058*snow
	env.volumetric_fog_anisotropy=.42
	env.volumetric_fog_emission=Color("677c8d").lerp(Color("2c4053"),night)
	env.volumetric_fog_emission_energy=.05
