extends Node
## Music and environmental stems stay in sample-continuous loops during fades.
const STEMS := ["music_day_valley","music_crisis_storm","music_hope_breakthrough",
	"amb_valley_river","amb_cold_rain","amb_blizzard_wind"]
const FX := ["ui_click","ui_hover","law_stamp","build_start","build_done",
	"airdrop_plane","dinner_bell","shutter_close","spotlight_open","train_horn"]
var tracks: Array[AudioStreamPlayer] = []
var sounds := {}
var blend := [1.0,0.0,0.0,1.0,0.0,0.0]
var previous := {}
var celebration := 0.0
var crisis := false

func _ready() -> void:
	for name_id in STEMS:
		var p := AudioStreamPlayer.new()
		var stream := load("res://assets/audio/"+name_id+".wav") as AudioStreamWAV
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length()*stream.mix_rate)
		p.stream = stream
		p.bus = "Music" if tracks.size()<3 else "Ambience"
		p.volume_db = -70
		tracks.append(p)
		add_child(p)
		p.play()
	for key in FX:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.stream = load("res://assets/audio/sfx_"+key+".wav")
		p.max_polyphony = 3
		add_child(p)
		sounds[key] = p

func play_sfx(key:String) -> void:
	if sounds.has(key):
		sounds[key].play()

func set_volume(bus:StringName, amount:float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index>=0:
		AudioServer.set_bus_volume_db(index,linear_to_db(clampf(amount,0.0001,1.0)))

func set_muted(bus:StringName, disabled:bool) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index>=0:
		AudioServer.set_bus_mute(index,disabled)

func sync_state(s) -> void:
	var storm:bool = s.climate.weather == "大暴雪"
	var rain:bool = s.climate.weather == "冷雨"
	crisis = storm or s.coal<15 or (not s.last_dinner.is_empty() and s.last_dinner.city.delivered<1600)
	blend[3] = 0.16 if storm or rain else 1.0
	blend[4] = float(rain)
	blend[5] = float(storm)
	var done := 0
	var building := 0
	for lot in s.plots:
		if lot.remaining>0: building += 1
		elif lot.kind>0: done += 1
	var now := {"bridge":s.projects[0].complete,"rail":s.projects[1].complete,
		"dinners":s.history.size(),"drops":s.drops.size(),"orders":s.law_log.size(),"done":done,"building":building}
	if not previous.is_empty():
		if now.dinners>previous.dinners:
			play_sfx("dinner_bell")
			if s.laws[1]==1 and s.last_dinner.city.window_missed>0: play_sfx("shutter_close")
		if now.drops>previous.drops: play_sfx("airdrop_plane")
		if now.orders>previous.orders: play_sfx("law_stamp")
		if now.building>previous.building: play_sfx("build_start")
		if now.done>previous.done: play_sfx("build_done")
		if now.bridge and not previous.bridge: celebration = 23
		if now.rail and not previous.rail:
			celebration = 36
			play_sfx("train_horn")
	previous = now

func _process(dt:float) -> void:
	celebration = maxf(0,celebration-dt)
	blend[0]=float(not crisis and celebration==0)
	blend[1]=float(crisis and celebration==0)
	blend[2]=float(celebration>0)
	for i in tracks.size():
		var p := tracks[i]
		p.volume_linear = lerpf(p.volume_linear,blend[i],1-exp(-dt*(0.68 if i<3 else 1.25)))


func stop_all() -> void:
	for track in tracks: track.stop()
	for effect in sounds.values(): effect.stop()

func _exit_tree() -> void:
	stop_all()
