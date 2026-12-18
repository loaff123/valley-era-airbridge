extends SceneTree
## Replay commands into real simulation snapshots, then photograph the live viewport.
const D=preload("res://scripts/sim/sim_defs.gd")
const Sim=preload("res://scripts/sim/sim_engine.gd")
const S=preload("res://scripts/sim/sim_state.gd")
const Strategy=preload("res://tests/strategy.gd")
const World=preload("res://scripts/world/valley_world.gd")
const Scene=preload("res://scenes/world/valley_world.tscn")
const FILES=["01_morning_overview","02_dusk_rain_overview","03_canteen_closeup_closed",
	"04_broken_bridge_closeup","05_airdrop_arrival","06_all_8_buildings_showcase","07_blizzard_freeze","08_tunnel_breakthrough"]
var world:World
var views:Array=[]
var errors:Array=[]
var exhibition:Node3D
var preview:=false
var qa:=ProjectSettings.globalize_path("res://../qa/airbridge-godot").simplify_path()
var checks:Dictionary={}

func _initialize() -> void:
	root.size=Vector2i(1600,900)
	root.content_scale_size=root.size
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	preview=OS.get_cmdline_user_args().has("--preview")
	if OS.get_cmdline_user_args().has("--m3-check"): qa=qa.path_join("m3_world")
	_run.call_deferred()

func _check(test:bool,why:String) -> void:
	if not test:
		errors.append(why)
		print("CHECK FAILED ",why)

func _apply(s:S,c:Dictionary) -> void:
	var reply:=Sim.apply_command(s,c)
	_check(reply.ok,str(c)+reply.reason)

func _ticks(s:S,count:int) -> void:
	for j in count: Sim.step_tick(s)

func _gates() -> S:
	var s:=Sim.new_game()
	for d in 4: _apply(s,{"type":"build","plot":d*6+2,"kind":3})
	_apply(s,{"type":"law","category":3,"option":1})
	_apply(s,{"type":"manifest","slots":[0,0,0,4,4]})
	_ticks(s,36)
	_apply(s,{"type":"law","category":2,"option":1})
	_ticks(s,36)
	_apply(s,{"type":"law","category":1,"option":1})
	_ticks(s,139)
	return s

func _campaign() -> S:
	var s:=Sim.new_game()
	for i in 144*13:
		if s.minute==0:
			for order in Strategy.orders(s.day,s.hour):
				if order.type=="project" and order.project==1: continue
				_apply(s,order)
			if s.day==12 and s.hour==7:
				_apply(s,{"type":"project","project":1,"target":10})
		Sim.step_tick(s)
	return s

func _showcase() -> void:
	exhibition=Node3D.new()
	world.add_child(exhibition)
	exhibition.position=Vector3(430,0,0)
	var f:=world.fabric
	world._block(exhibition,Vector3(0,-.28,0),Vector3(260,.56,320),f.paving(0))
	world._block(exhibition,Vector3(0,-.18,0),Vector3(132,.38,47),f.street)
	for side in [-1,1]:
		world._block(exhibition,Vector3(0,.052,21.+side*.8),Vector3(112,.072,.13),f.iron)
		world._block(exhibition,Vector3(0,.042,side*3.),Vector3(115,.093,.24),f.cap)
	world.place("tram_car",Vector3(-13,.092,21.),PI*.5,4,exhibition)
	for x in range(-49,50,6):
		world.place("citizen_figure",Vector3(x,.052,18.92+.37*sin(x)),signf(sin(x))*.5*PI,4,exhibition)
		world.place("birch_tree" if x%4==1 else "pine_tree",Vector3(x,0,25.6),x,4,exhibition).scale=Vector3.ONE*(.52+.1*cos(x))
		world._block(exhibition,Vector3(x,.52,23.9),Vector3(5.94,1.04,.46),f.wall_brick)
		world._block(exhibition,Vector3(x,1.07,23.9),Vector3(6.,.16,.54),f.cap)
	for row in 3:
		for i in 24:
			var pos:=Vector3(4.95*i-57,0,-48.-row*4.5+2.7*cos(i))
			var pine:=world.place("pine_tree" if i%5 else "birch_tree",pos,float(i),4,exhibition)
			pine.scale=Vector3.ONE*(2.1+row*.83+.38*sin(i))
	for row in [-1,1]:
		for col in 4:
			var idx:int=col+(4 if row==1 else 0)
			var key:String=["coalpit","kitchen","boiler","salvage","nursery","clinic","greenhouse","depot"][idx]
			var pos:=Vector3(-28.5+19*col,.24,row*11)
			world._block(exhibition,pos-Vector3.UP*.16,Vector3(17.5,.32,15),f.walk)
			var ob:=world.place("bldg_"+key,pos,-.12,4,exhibition)
			if key=="boiler": world._steam(Vector3(-4,15,-2.7),ob)
			if key=="kitchen": world._steam(Vector3(4.6,10,-2.6),ob)
			world.place("street_lamp",pos+Vector3(-8.2,0,6),1.,4,exhibition)
			for side in [-1,1]:
				world.place("birch_tree" if idx%2 else "pine_tree",pos+Vector3(8,0,5.7*side),0.,4,exhibition).scale=Vector3.ONE*.55
	for x in range(-65,66,3):
		world._block(exhibition,Vector3(x,.034,0),Vector3(1.46,.026,.17),f.stripe)
		world.place("pine_tree" if posmod(x,7)>1 else "birch_tree",Vector3(x,0,-24.-sin(x*13)*2.),float(x),4,exhibition)
	for i in 19:
		world.place("pine_tree",Vector3(i*5-44,0,-41.),float(i),4,exhibition).scale=Vector3.ONE*(2.+.55*sin(i))
	for i in 10:
		world.place("tenement_a" if i%2 else "tenement_b",Vector3(i*12-53,0,-36.),0.,4,exhibition)
	exhibition.visible=false

func _stats(intervals:Array) -> Dictionary:
	var samples:=intervals.duplicate()
	samples.sort()
	var total:=0.
	for item in samples: total+=item
	return {"frames":samples.size(),"ms_mean":total/samples.size(),"fps":samples.size()*1000./total,
		"ms_median":samples[samples.size()>>1],"ms_p95":samples[ceili(.95*samples.size())-1],
		"ms_max":samples.back(),"intervals_ms":intervals}

func _wait(count:int) -> void:
	for i in count: await RenderingServer.frame_post_draw

func _shot(i:int,s:S,h:float,target:Vector3,eye:Vector3,timeline:=0.,temp:=999) -> void:
	exhibition.visible=i==5
	world.rig.frame(target,eye)
	world.t=timeline
	world.sync_state(s,true,h,temp)
	if i==2:
		if world.markers.has(D.CHEN):
			var dot:Node3D=world.markers[D.CHEN]
			var hit:=world.pick_at_screen_pos(world.rig.camera.unproject_position(dot.global_position))
			checks["spotlight"]=hit.get("id",-1)
		_check(checks.get("spotlight",-1)==D.CHEN,"Chen spotlight picking")
	# Photograph the scene without the interaction overlay.
	for marker in world.markers.values(): marker.visible=false
	world.drop_clock=6.55 if i==4 else -1.
	world.train_clock=5.15 if i==7 else -1.
	world._motion(0)
	if i==1: _check(world.cargo[0].visible and not world.closed,"Passenger and freight state")
	if i==0: _check(not world.cargo[0].visible and world.bridge_stage==0 and world.tunnel_stage==0,"Initial landmarks")
	# Warm up shadows, particles, shader variants and streaming before measuring.
	await _wait(10 if preview else 34)
	var intervals:=[]
	var last:=Time.get_ticks_usec()
	var start:=last
	var gpu_samples:=[]
	for n in (5 if preview else 72):
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		intervals.append((now-last)/1000.)
		world._motion((now-last)/1000000.)
		last=now
		var gpu_ms:=RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		if gpu_ms>0: gpu_samples.append(gpu_ms)
	var stats:=_stats(intervals)
	_check(not gpu_samples.is_empty(),"No viewport GPU timing "+FILES[i])
	if not gpu_samples.is_empty(): stats["gpu"]=_stats(gpu_samples)
	stats["elapsed_ms"]=(last-start)/1000.
	stats["draw_calls"]=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	stats["primitives"]=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	stats["day"]=s.day
	stats["simulation_time"]="%02d:%02d" % [s.hour,s.minute]
	stats["hour"]=h
	stats["temperature"]=s.climate.temp if temp==999 else temp
	stats["simulation_temperature"]=s.climate.temp
	stats["weather"]=s.climate.weather
	stats["bridge_stage"]=world.bridge_stage
	stats["tunnel_stage"]=world.tunnel_stage
	stats["spotlights"]=s.events.size()
	stats["file"]=FILES[i]+".png"
	world.t=timeline
	world.drop_clock=6.55 if i==4 else -1.
	world.train_clock=5.15 if i==7 else -1.
	world._motion(0.)
	await _wait(2)
	var image:=root.get_texture().get_image()
	_check(image.get_size()==Vector2i(1600,900),"Resolution "+str(image.get_size()))
	var path:=qa.path_join("m2_shots").path_join(stats.file)
	_check(image.save_png(path)==OK,"Screenshot failed "+path)
	print("VIEW ",stats.file," %.1f fps  %.2f ms  p95 %.2f  draws %d" % [stats.fps,stats.ms_mean,stats.ms_p95,stats.draw_calls])
	views.append(stats)

func _audit_picking() -> void:
	var count:=0
	for i in 24:
		var p:Vector2=world.rig.camera.unproject_position(world.plots[i]+Vector3.UP*.8)
		var hit:=world.pick_at_screen_pos(p)
		if hit.get("kind")=="plot" and hit.id==i: count+=1
	checks.lot_centers=count
	_check(count==24,"24 lot centers")
	for pair in [["tunnel",Vector3(55,6,-73)],["bridge",Vector3(0,2,31)],["district",world.hubs[2]+Vector3.UP*3]]:
		var hit:=world.pick_at_screen_pos(world.rig.camera.unproject_position(pair[1]))
		checks[pair[0]]=hit.get("kind","")
		_check(checks[pair[0]]==pair[0],pair[0])

func _run() -> void:
	var renderer:=RenderingServer.get_current_rendering_method()
	var gpu:=RenderingServer.get_video_adapter_name()
	_check(renderer=="forward_plus" and not gpu.is_empty(),"Forward+ hardware required")
	world=Scene.instantiate()
	world.manual=true
	root.add_child(world)
	world.rig.interactive=false
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	DirAccess.make_dir_recursive_absolute(qa.path_join("m2_shots"))
	_showcase()
	var s:=Sim.new_game()
	_ticks(s,9)
	await _shot(0,s,8.5,Vector3(0,2,-3),Vector3(-25,168,161),0.)
	_audit_picking()
	var gate:=_gates()
	await _shot(1,gate,18.25,Vector3(0,3,-4),Vector3(-51,112,150),1.2)
	_ticks(gate,6)
	_check(gate.last_dinner.city.window_missed>0 and gate.missed_window[D.CHEN]==1,"Dinner evidence")
	checks.missed=gate.last_dinner.city.window_missed
	await _shot(2,gate,19.25,Vector3(41.5,3.58,-38.45),Vector3(53.9,9.94,-21.3),3.)
	_check(world.waiters[2].visible and world.shutters[2].position.y==0,"Closed gate")
	var bridge:=Sim.new_game()
	_apply(bridge,{"type":"project","project":0,"target":12})
	_ticks(bridge,30)
	_check(bridge.projects[0].stage==1,"Scaffold")
	await _shot(3,bridge,12.,Vector3(-.8,2.85,31),Vector3(13.7,18.85,-10.5),1.)
	var lift:=world.structures[1].find_child("LiftSpan",true,false) as Node3D
	_check(not lift.visible,"Span not erected")
	for tick in 288:
		if bridge.projects[0].stage>=2: break
		_ticks(bridge,1)
	world.sync_state(bridge,true)
	_check(world.bridge_stage==2 and lift.is_visible_in_tree(),"Span erected")
	_ticks(s,21)
	await _shot(4,s,12.,Vector3(10,26,-22),Vector3(-12,66,60),.2)
	_check(world.plane.visible and world.chutes.all(func(p):return p.visible),"Plane and five drops")
	await _shot(5,s,12.,Vector3(430,2,0),Vector3(436,42,70))
	var finale:=_campaign()
	var freeze:=_winter()
	await _shot(6,freeze,18.+40./60.,Vector3(1,3,-14),Vector3(-30,78,113),1.,-25)
	checks["heat_visual"]=[]
	for d in 4:
		checks.heat_visual.append(world.windows[d].get_shader_parameter("heat_ratio"))
		_check(world.smoke[6*d].visible==(d>=2),"Boiler visibility "+str(d))
		_check((checks.heat_visual[d]>.1)==(d>=2),"Window heating "+str(d))
	checks["tunnel_hours_d14_0700"]=finale.projects[1].hours
	world.sync_state(finale,true)
	_check(world.tunnel_stage==1 and world.rail_sites[2].visible,"Rail works on D14 morning")
	_apply(finale,{"type":"project","project":1,"target":0})
	for tick in 63:
		if tick==36:
			_apply(finale,{"type":"project","project":1,"target":10})
		_ticks(finale,1)
		if finale.projects[1].complete and not checks.has("breakthrough_hour"):
			checks.breakthrough_hour=finale.hour
	print("Rail state ",finale.projects[1])
	_check(finale.projects[0].complete and finale.projects[1].complete,"Breakthrough")
	await _shot(7,finale,17.5,Vector3(29,3,-22),Vector3(137,62,19),1.)
	_check(world.train.visible and world.rail_sites[1].visible,"Railway open")
	world.focus_on_world_pos(world.hubs[2],32.)
	world.rig.update_view(false,1.)
	_check(world.rig.center.distance_to(world.hubs[2])<.02 and absf(world.rig.radius-32.)<.02,"Camera focus")
	world.rig.home()
	world.rig.update_view(true)
	_check(world.rig.radius==248. and world.rig.camera.fov==38.,"Camera Home")
	world.sky.set_weather(8.5,"山雾",-2,true)
	_check(world.sky.mist==1. and world.sky.env.fog_density>.004,"Valley mist")
	var total:=[]
	for view in views: total.append_array(view.intervals_ms)
	var metrics:={"adapter":gpu,"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":renderer,
		"size":[1600,900],"preview":preview,"views":views,"combined":_stats(total),"checks":checks,"errors":errors}
	var out:=FileAccess.open(qa.path_join("m2_render_metrics.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(metrics,"  ",false))
	out.close()
	print("CAPTURE %s | %s | %.1f fps | %s" % [gpu,renderer,metrics.combined.fps,str(errors)])
	world.queue_free()
	await create_timer(.32).timeout
	quit(0 if errors.is_empty() else 1)

func _winter() -> S:
	var s:=Sim.new_game()
	for i in 11*144+70:
		if s.minute==0:
			for order in Strategy.orders(s.day,s.hour): _apply(s,order)
			if s.day==12 and s.hour==7:
				for j in [0,6]: _apply(s,{"type":"enable","plot":j,"enabled":false})
		Sim.step_tick(s)
	return s
