extends RefCounted
## The simulation archive owns the transaction and checksum. The optional UI
## snapshot is accepted only when it matches the exact archive that was read.
const A=preload("res://scripts/sim/sim_archive.gd")
const NAMES=["autosave","manual_1","manual_2","manual_3"]
var folder:=A.slot_path("autosave").get_base_dir()
var cfg:=ConfigFile.new()

func _init() -> void:
	if not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)
		cfg.load(folder.path_join("settings.cfg"))

func settings(host,write:bool) -> void:
	for key in ["volume","muted","high_quality","auto_pause","fullscreen"]:
		if write:
			cfg.set_value("settings",key,host.get(key))
		else:
			var v:Variant=cfg.get_value("settings",key,host.get(key))
			if typeof(v)==typeof(host.get(key)) and (not v is Array or v.size()==4):
				host.set(key,v)
	if write and cfg.save(folder.path_join("settings.cfg"))!=OK: host.toast("无法保存设置，请检查存档目录。")

func _meta(path:String) -> Dictionary:
	var key:=FileAccess.get_sha256(path)
	var extras:=ConfigFile.new()
	var base:=path.trim_suffix(".bak")
	if extras.load(base+".cfg")==OK:
		var data:Variant=extras.get_value("ui",key,{})
		if data is Dictionary and not data.is_empty(): return data
	return {"utc":float(FileAccess.get_modified_time(path))}

func save(host,index:int) -> bool:
	var saved:=A.save(host.state,NAMES[index])
	if not saved.ok:
		host.toast(saved.reason)
		return false
	var path:String=saved.path
	var extra:=ConfigFile.new()
	if FileAccess.file_exists(path+".bak"):
		extra.set_value("ui",FileAccess.get_sha256(path+".bak"),_meta(path+".bak"))
	var ui:Dictionary=host.view_state()
	ui.utc=Time.get_unix_time_from_system()
	extra.set_value("ui",FileAccess.get_sha256(path),ui)
	if extra.save(path+".cfg")!=OK: host.toast("模拟已保存，镜头与面板记录写入失败")
	return true

func inspect(host) -> void:
	host.slots.clear()
	host.recent={}
	for i in 4:
		var path:=A.slot_path(NAMES[i])
		var result:=A.load_slot(NAMES[i])
		var info:={"index":i,"valid":result.ok,"exists":FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak"),
			"backup":result.used_backup,"date":"","mode":"","alive":0,"served":-1,"saved":""}
		host.slots.append(info)
		if result.ok:
			var s=result.state
			info.date="第 %d 日  %02d:%02d"%[s.day,s.hour,s.minute]
			info.mode=["标准调度","严苛寒冬","无尽沙盒"][s.difficulty]
			info.alive=2400-s.deaths
			if s.last_dinner: info.served=s.last_dinner.city.delivered
			info.utc=_meta(result.path).utc
			info.saved=Time.get_datetime_string_from_unix_time(int(info.utc)+Time.get_time_zone_from_system().bias*60,true)
			if host.recent.is_empty() or info.utc>host.recent.utc: host.recent=info

func restore(host,index:int) -> void:
	var read:=A.load_slot(NAMES[index])
	if not read.ok:
		host.toast(read.reason)
		return
	host.start_state(read.state,_meta(read.path))
	host.toast("主档损坏，已从备份恢复" if read.used_backup else "已恢复调度记录",false)

func erase(host,index:int) -> void:
	var path:=A.slot_path(NAMES[index])
	if path.is_empty(): return
	for tail in [".bak","",".cfg"]:
		if FileAccess.file_exists(path+tail) and DirAccess.remove_absolute(path+tail)!=OK:
			host.toast("无法删除存档，请检查文件占用")
			break
	inspect(host)

