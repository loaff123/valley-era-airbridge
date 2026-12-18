extends RefCounted
## v1 同一槽位按单写者使用。存档只含 JSON 数据，不反序列化脚本或对象。

const S = preload("res://scripts/sim/sim_state.gd")
const VERSION := 1
const I32_TAG := "@i32"
const SLOT_CHARS := "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-"


static func _cli_directory() -> String:
	# 支持 Godot 的 -- 分隔符以及直接传参。显式空参数应报错，避免写入默认档。
	for args: PackedStringArray in [OS.get_cmdline_user_args(), OS.get_cmdline_args()]:
		for i in args.size():
			if args[i] == "--data-dir":
				if i + 1 >= args.size() or args[i + 1].begins_with("--"):
					return ""
				return args[i + 1].strip_edges()
			if args[i].begins_with("--data-dir="):
				return args[i].trim_prefix("--data-dir=").strip_edges()
	return "user://saves"


static func slot_path(slot: String = "auto", data_dir: String = "") -> String:
	if slot.is_empty() or slot.length() > 64:
		return ""
	for i in slot.length():
		if not SLOT_CHARS.contains(slot[i]):
			return ""
	var stem := slot.to_upper()
	if stem in ["CON", "PRN", "AUX", "NUL"]:
		return ""
	if stem.length() == 4 and stem.left(3) in ["COM", "LPT"] and stem[3].is_valid_int():
		return ""
	var root := _cli_directory() if data_dir.is_empty() else data_dir.strip_edges()
	if root.is_empty():
		return ""
	root = root.replace("\\", "/")
	if root.is_relative_path():
		root = "res://".path_join(root)
	return ProjectSettings.globalize_path(root).simplify_path().path_join(slot + ".json")


# 显式标记紧凑数组，连同日报里的嵌套数组一起恢复。v1 字段名保留 @i32。
static func _encode(value: Variant) -> Variant:
	match typeof(value):
		TYPE_PACKED_INT32_ARRAY:
			return {I32_TAG: Array(value)}
		TYPE_DICTIONARY:
			var result := {}
			for key in value:
				result[key] = _encode(value[key])
			return result
		TYPE_ARRAY:
			var result := []
			for item in value:
				result.append(_encode(item))
			return result
	return value


static func _integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and value >= low and value <= high and int(value) == value


# Godot JSON 数值可能为 double。拒绝小数和可能丢失精度的整数，避免静默截断。
static func _decode(value: Variant) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			if value.has(I32_TAG):
				if value.size() != 1 or not value[I32_TAG] is Array:
					return null
				var numbers: Array = value[I32_TAG]
				for n in numbers:
					if not _integer(n, -2147483648, 2147483647):
						return null
				return PackedInt32Array(numbers)
			for key in value:
				value[key] = _decode(value[key])
				if value[key] == null:
					return null
		TYPE_ARRAY:
			for i in value.size():
				value[i] = _decode(value[i])
				if value[i] == null:
					return null
		TYPE_FLOAT, TYPE_INT:
			return int(value) if _integer(value, -9007199254740991, 9007199254740991) else null
		TYPE_BOOL, TYPE_STRING:
			return value
		_:
			return null
	return value


static func _verified(path: String, expected_sha: String = "") -> S:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return null
	var envelope: Dictionary = json.data
	if not _integer(envelope.get("version"), VERSION, VERSION):
		return null
	if not envelope.get("payload") is String or not envelope.get("sha256") is String:
		return null
	# 对原始正文校验，避免 JSON 转换后的浮点格式、键顺序改变摘要。
	var payload: String = envelope.payload
	if payload.sha256_text() != envelope.sha256:
		return null
	if not expected_sha.is_empty() and envelope.sha256 != expected_sha:
		return null
	if json.parse(payload) != OK:
		return null
	var fields: Variant = _decode(json.data)
	if not fields is Dictionary:
		return null
	# Original M1 v1 saves recorded the active laws in every dinner ledger.
	if not fields.has("school_days") and fields.get("history") is Array:
		fields.school_days = S.count_school_days(fields.history)
	return S.from_dict(fields)


static func _failure(path: String, reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "path": path, "state": null, "used_backup": false}


static func load_slot(slot: String = "auto", data_dir: String = "") -> Dictionary:
	var path := slot_path(slot, data_dir)
	if path.is_empty():
		return _failure(path, "存档槽名或目录无效")
	var state := _verified(path)
	if state != null:
		return {"ok": true, "reason": "", "path": path, "state": state, "used_backup": false}
	state = _verified(path + ".bak")
	if state == null:
		return _failure(path, "主档和备份均不存在、已损坏或版本不兼容")
	return {"ok": true, "reason": "主档不可用，已读取上次备份", "path": path + ".bak",
			"state": state, "used_backup": true}


static func _rotate(path: String, tmp: String) -> bool:
	# 主档已经损坏时保留上一次有效备份。始终先复制再替换，主档全程留在原位。
	if _verified(path) == null:
		return true
	if DirAccess.copy_absolute(path, tmp) == OK and _verified(tmp) != null:
		if DirAccess.rename_absolute(tmp, path + ".bak") == OK:
			return true
	if FileAccess.file_exists(tmp):
		DirAccess.remove_absolute(tmp)
	return false


static func save(s: S, slot: String = "auto", data_dir: String = "") -> Dictionary:
	var path := slot_path(slot, data_dir)
	if path.is_empty() or s == null:
		return _failure(path, "存档槽名、目录或模拟状态无效")
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK:
		return _failure(path, "无法创建存档目录")
	var fields := s.to_dict()
	var payload := JSON.stringify(_encode(fields))
	var sha := payload.sha256_text()
	var tmp := path + ".%d.%d.tmp" % [OS.get_process_id(), Time.get_ticks_usec()]
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return _failure(path, "无法创建临时存档")
	file.store_string(JSON.stringify({"version": VERSION, "sha256": sha, "payload": payload}))
	file.flush()
	file.close()
	var restored := _verified(tmp, sha)
	if restored == null or restored.to_dict() != fields:
		DirAccess.remove_absolute(tmp)
		return _failure(path, "临时存档回读校验失败，原档未替换")
	if not _rotate(path, tmp + ".bak"):
		DirAccess.remove_absolute(tmp)
		return _failure(path, "备份更新失败，原档未替换")
	if DirAccess.rename_absolute(tmp, path) != OK:
		DirAccess.remove_absolute(tmp)
		return _failure(path, "无法替换存档，请检查目录权限和文件占用")
	return {"ok": true, "reason": "", "path": path}
