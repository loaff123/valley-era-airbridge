extends SceneTree
## Godot console --headless --path airbridge-godot --script res://tests/verify_m2.gd
## Run after --import. The test inspects the imported scenes, not Blender's in-memory meshes.
const AudioManager = preload("res://scripts/audio/audio_manager.gd")
const MODELS := [
	"bridge_north", "bridge_south_broken", "bridge_south_scaffold", "bridge_south_fixed",
	"tunnel_portal_blocked", "tunnel_portal_open", "canteen_hub", "tenement_a", "tenement_b",
	"airdrop_yard", "bldg_nursery", "bldg_kitchen", "bldg_depot", "bldg_boiler", "bldg_clinic",
	"bldg_greenhouse", "bldg_salvage", "bldg_coalpit", "tram_car", "supply_truck", "cargo_plane",
	"parachute_crate", "rescue_train", "citizen_figure", "street_lamp", "pine_tree",
	"birch_tree", "construction_site"
]
const TRACKS := ["music_day_valley", "music_crisis_storm", "music_hope_breakthrough",
	"amb_valley_river", "amb_cold_rain", "amb_blizzard_wind"]
const SOUND_KEYS := ["ui_click", "ui_hover", "law_stamp", "build_start", "build_done",
	"airdrop_plane", "dinner_bell", "shutter_close", "spotlight_open", "train_horn"]
const BUSES := ["Master", "Music", "Ambience", "SFX"]

var errors: Array[String] = []
var result := {"version":Engine.get_version_info().string, "models":{}, "audio":{},
	"buses":{}, "mix_transitions":{}, "triangles":0, "loops":0, "assertions":0}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	result.assertions += 1
	if not ok:
		print("M2 FAIL ", reason)
		errors.append(reason)


func _run() -> void:
	for key in MODELS:
		_model(key)
	_check(result.models.size() == 28, "Missing completed model checks")
	_audio()
	_check(result.audio.size() == 16 and result.loops == 6, "Expected sixteen playable streams and six loops")
	_check(result.buses.size() == 4 and result.mix_transitions.size() == 6, "Bus or transition tests incomplete")
	result.ok = errors.is_empty()
	result.errors = errors
	var output := ProjectSettings.globalize_path("res://../qa/airbridge-godot/m2_import_checks.json").simplify_path()
	if OS.get_cmdline_user_args().has("--m3-check"):
		output = output.get_base_dir().path_join("m3_import_checks.json")
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write "+output)
		quit(2)
		return
	file.store_string(JSON.stringify(result, "  ", false))
	file.close()
	print("M2 IMPORT models=%d triangles=%d buses=%d streams=%d loops=%d assertions=%d failures=%d" % [
		result.models.size(), result.triangles, result.buses.size(), result.audio.size(),
		result.loops, result.assertions, errors.size()])
	await create_timer(.3).timeout
	quit(0 if result.ok else 1)


func _glb(path: String) -> Dictionary:
	# Read the source material references to distinguish a deliberately solid
	# material from an albedo texture that did not survive import.
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_32() != 0x46546c67 or f.get_32() != 2 or f.get_32() != f.get_length():
		return {}
	var length := f.get_32()
	if f.get_32() != 0x4e4f534a or length > f.get_length()-20:
		return {}
	var doc: Variant = JSON.parse_string(f.get_buffer(length).get_string_from_utf8())
	f.close()
	return doc if doc is Dictionary else {}


func _model(key: String) -> void:
	var start := errors.size()
	var path := "res://assets/models/"+key+".glb"
	var source := _glb(path)
	var packed := load(path) as PackedScene if ResourceLoader.exists(path) else null
	_check(packed != null and not source.is_empty(), key+" GLB source/import")
	if packed == null or source.is_empty():
		return
	var scene := packed.instantiate()
	_check(scene is Node3D, key+" root")
	if scene == null:
		return
	var expected: Array[String] = []
	for raw in source.get("materials", []):
		if raw.get("pbrMetallicRoughness", {}).has("baseColorTexture"):
			expected.append(raw.name)
	var names := [str(scene.name)]
	var materials: Array[String] = []
	var textures: Array[String] = []
	var meshes := 0
	var triangles := 0
	var surfaces := 0
	var all_nodes: Array[Node] = [scene]
	all_nodes.append_array(scene.find_children("*", "", true, false))
	for node in all_nodes:
		if node != scene:
			names.append(str(node.name))
		if not node is MeshInstance3D:
			continue
		var instance := node as MeshInstance3D
		var mesh := instance.mesh as ArrayMesh
		_check(mesh != null and mesh.get_surface_count() > 0, key+" mesh "+node.name)
		if not mesh:
			continue
		meshes += 1
		for index in mesh.get_surface_count():
			surfaces += 1
			var count := mesh.surface_get_array_index_len(index)
			if count == 0:
				count = mesh.surface_get_array_len(index)
			_check(mesh.surface_get_primitive_type(index) == Mesh.PRIMITIVE_TRIANGLES
				and count >= 3 and count % 3 == 0, key+" invalid triangle surface "+str(index))
			triangles += roundi(count/3.0)
			var mat := instance.get_active_material(index) as BaseMaterial3D
			_check(mat != null, key+" missing surface material "+str(index))
			if not mat:
				continue
			if not materials.has(mat.resource_name):
				materials.append(mat.resource_name)
			var tex := mat.albedo_texture
			if expected.has(mat.resource_name):
				_check(tex != null and tex.get_width() > 0 and tex.get_height() > 0
					and (mesh.surface_get_format(index) & Mesh.ARRAY_FORMAT_TEX_UV) != 0,
					key+" invalid albedo or UV "+mat.resource_name)
			if tex and not textures.has(mat.resource_name):
				textures.append(mat.resource_name)
	for name_id in expected:
		_check(textures.has(name_id), key+" missing texture binding "+name_id)
	_check(meshes > 0 and triangles > 0 and materials.size() > 1, key+" geometry and material slots")
	if key in ["canteen_hub","tenement_a","tenement_b","tram_car","rescue_train"]:
		_check(materials.has("MatWindowGlow"), key+" missing MatWindowGlow")
	var moving := {"canteen_hub":["Shutter","HourHand","MinuteHand"],
		"citizen_figure":["LeftLeg","RightLeg"], "bridge_south_scaffold":["LiftSpan","CraneJib"],
		"construction_site":["Hoist","Hook"]}
	for part in moving.get(key, []):
		_check(scene.find_child(part, true, false) is Node3D, key+" missing animated part "+part)
	if key == "cargo_plane":
		for prop in ["PropLeft","PropRight"]:
			_check(scene.find_child(prop, true, false) is Node3D, key+" missing prop "+prop)
	result.models[key] = {"ok":errors.size() == start, "triangles":triangles, "meshes":meshes,
		"surfaces":surfaces, "material_count":materials.size(), "materials":materials, "nodes":names,
		"source_albedo_materials":expected, "imported_albedo_materials":textures}
	result.triangles += triangles
	scene.free()


func _sound(key: String, player: AudioStreamPlayer, bus: String, loop: bool) -> void:
	var start := errors.size()
	var wav := player.stream as AudioStreamWAV
	_check(wav != null and wav.resource_path == "res://assets/audio/"+key+".wav", key+" WAV source")
	if not wav:
		return
	_check(player.playing and player.bus == bus, key+" playback/bus")
	_check(wav.mix_rate == 44100 and wav.stereo and wav.format == AudioStreamWAV.FORMAT_16_BITS
		and wav.get_length() > 0.0, key+" sample format")
	if loop:
		_check(wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav.loop_begin == 0
			and abs(wav.loop_end-roundi(wav.get_length()*wav.mix_rate)) <= 1, key+" loop points")
		result.loops += 1
	else:
		_check(wav.loop_mode == AudioStreamWAV.LOOP_DISABLED, key+" unexpected looping effect")
	result.audio[key] = {"ok":start == errors.size(), "bus":player.bus, "playing":player.playing,
		"seconds":wav.get_length(), "stereo":wav.stereo, "mix_rate":wav.mix_rate,
		"format":wav.format, "loop_mode":wav.loop_mode, "loop_begin":wav.loop_begin, "loop_end":wav.loop_end}


func _audio() -> void:
	var mixer := AudioManager.new()
	root.add_child(mixer)
	_check(AudioServer.bus_count == BUSES.size(), "Bus count")
	for bus in BUSES:
		var id := AudioServer.get_bus_index(bus)
		_check(id >= 0, "Missing bus "+bus)
		if id < 0:
			continue
		var original_db := AudioServer.get_bus_volume_db(id)
		var original_mute := AudioServer.is_bus_mute(id)
		mixer.set_volume(bus, 0.35)
		mixer.set_muted(bus, true)
		var quiet := is_equal_approx(AudioServer.get_bus_volume_db(id), linear_to_db(0.35))
		var toggled := AudioServer.is_bus_mute(id)
		mixer.set_muted(bus, false)
		var restored := not AudioServer.is_bus_mute(id)
		AudioServer.set_bus_volume_db(id, original_db)
		AudioServer.set_bus_mute(id, original_mute)
		_check(quiet and toggled and restored, "Volume and mute "+bus)
		result.buses[bus] = {"index":id, "original_db":original_db, "gain":quiet, "mute":toggled, "unmute":restored}
	_check(mixer.tracks.size() == 6 and mixer.sounds.size() == 10, "Stem and FX count")
	for i in mini(TRACKS.size(),mixer.tracks.size()):
		_sound(TRACKS[i],mixer.tracks[i],"Music" if i < 3 else "Ambience",true)
	for key in SOUND_KEYS:
		_check(mixer.sounds.has(key), "Missing effect "+key)
		if mixer.sounds.has(key):
			mixer.play_sfx(key)
			_sound("sfx_"+key,mixer.sounds[key],"SFX",false)
			mixer.sounds[key].stop()
	if mixer.tracks.size() == 6:
		_mix(mixer)
	for p in mixer.get_children():
		p.stop()
	mixer.queue_free()


func _mix(mixer: AudioManager) -> void:
	var sim := {"climate":{"weather":"晴朗"}, "coal":60, "last_dinner":{}, "plots":[],
		"projects":[{"complete":false},{"complete":false}], "history":[], "drops":[], "law_log":[], "laws":[0,0]}
	for key in ["day","rain","storm","bridge","tunnel","recovery"]:
		var music := 0
		var ambience := 3
		match key:
			"rain":
				sim.climate.weather = "冷雨"
				ambience = 4
			"storm":
				sim.climate.weather = "大暴雪"
				music = 1
				ambience = 5
			"bridge":
				sim.climate.weather = "晴朗"
				sim.projects[0].complete = true
				music = 2
			"tunnel":
				sim.projects[1].complete = true
				music = 2
			"recovery":
				mixer._process(37.0)
		mixer.sync_state(sim)
		mixer._process(4.0)
		var gain := mixer.tracks[music].volume_linear
		var bed := mixer.tracks[ambience].volume_linear
		_check(gain > 0.9 and bed > 0.9, "Adaptive mix "+key)
		if key == "tunnel":
			_check(mixer.sounds.train_horn.playing, "Rail opening horn")
		result.mix_transitions[key] = {"music":TRACKS[music], "music_linear":gain,
			"ambience":TRACKS[ambience], "ambience_linear":bed}

