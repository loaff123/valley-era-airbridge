extends RefCounted
## 仅在调用者给出的隔离目录操作本次新建的槽，保留最后一组有效主档与备份。

const Archive = preload("res://scripts/sim/sim_archive.gd")
const S = preload("res://scripts/sim/sim_state.gd")


static func _matches(read: Dictionary, expected: S, backup: bool) -> bool:
	return read.ok and read.used_backup == backup and read.state != null \
			and read.state.to_dict() == expected.to_dict()


static func _overwrite(path: String, text: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return FileAccess.get_file_as_string(path) == text


static func _cli_check(checks: Dictionary) -> void:
	# 路径解析不写盘。即使调用者另指定命令行目录，测试写入仍只走显式 folder。
	for args: PackedStringArray in [OS.get_cmdline_user_args(), OS.get_cmdline_args()]:
		for i in args.size():
			if args[i] == "--data-dir" and i + 1 < args.size():
				checks.cli_separate = Archive.slot_path() == Archive.slot_path("auto", args[i + 1])
				return
			if args[i].begins_with("--data-dir="):
				var directory := args[i].substr("--data-dir=".length())
				checks.cli_equals = Archive.slot_path() == Archive.slot_path("auto", directory)
				return
	checks.default_path = Archive.slot_path() == ProjectSettings.globalize_path("user://saves/auto.json").simplify_path()


static func run(s: S, folder: String) -> Dictionary:
	var checks := {}
	var result := {"ok": false, "checks": checks, "restored": null}
	_cli_check(checks)
	var root := folder.replace("\\", "/").simplify_path()
	var slot := "m1_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var path := Archive.slot_path(slot, folder)
	var backup := path + ".bak"
	checks.isolated = root.is_absolute_path() and path == root.path_join(slot + ".json") \
			and not FileAccess.file_exists(path) and not FileAccess.file_exists(backup)
	if not checks.isolated:
		return result
	result.path = path
	checks.reject_unsafe_slot = Archive.slot_path("../bad", folder).is_empty() \
			and Archive.slot_path("..\\bad", folder).is_empty() \
			and Archive.slot_path("CON", folder).is_empty() and Archive.slot_path("", folder).is_empty()
	checks.empty_slot = not Archive.load_slot(slot, folder).ok
	var original := s.to_dict()
	var prior_health := s.health[0]
	var probe := s.clone()
	checks.clone_equal = probe.to_dict() == original
	probe.health[0] = (probe.health[0] + 1) % 4
	probe.plots[0].target += 1
	probe.projects[0].target += 1
	probe.last_dinner["probe"] = true
	if not probe.history.is_empty():
		probe.history[0].stock[0] += 1
	if not probe.drops.is_empty():
		probe.drops[0].slots[0] = (probe.drops[0].slots[0] + 1) % 5
	checks.clone_isolated = s.health[0] == prior_health and s.to_dict() == original and probe.to_dict() != original
	if not checks.clone_isolated:
		return result

	var first := Archive.save(s, slot, folder)
	checks.first_save = first.ok and first.path == path and not FileAccess.file_exists(backup)
	if not checks.first_save:
		result.reason = first.reason
		return result
	var raw := FileAccess.get_file_as_string(path)
	var doc: Dictionary = JSON.parse_string(raw)
	checks.envelope = int(doc.version) == 1 and doc.sha256 == doc.payload.sha256_text()
	checks.round_trip = _matches(Archive.load_slot(slot, folder), s, false)
	result.bytes = raw.to_utf8_buffer().size()
	var old_fields: Dictionary = JSON.parse_string(doc.payload)
	checks.school_days_persisted = old_fields.get("school_days") == s.school_days
	old_fields.erase("school_days")
	var legacy := JSON.stringify(old_fields)
	var envelope := {"version":1, "payload":legacy, "sha256":legacy.sha256_text()}
	checks.school_days_migration = _overwrite(path,JSON.stringify(envelope)) and _matches(Archive.load_slot(slot,folder),s,false)
	checks.no_valid_copy = _overwrite(path, "{") and not Archive.load_slot(slot, folder).ok
	checks.restore_fixture = _overwrite(path, raw)
	if not checks.restore_fixture:
		return result

	var second := s.clone()
	second.speed = 3 if s.speed != 3 else 1
	var third := s.clone()
	third.speed = 8 if s.speed != 8 else 1
	checks.backup_created = Archive.save(second, slot, folder).ok \
			and FileAccess.get_sha256(backup) == raw.sha256_text() \
			and _matches(Archive.load_slot(slot, folder), second, false)
	if not checks.backup_created:
		return result
	var second_hash := FileAccess.get_sha256(path)
	checks.backup_rotated = Archive.save(third, slot, folder).ok \
			and FileAccess.get_sha256(backup) == second_hash \
			and _matches(Archive.load_slot(slot, folder), third, false)
	if not checks.backup_rotated:
		return result

	# 资源账本不闭合时应在临时档回读阶段失败，不能污染任一已有拷贝。
	var third_hash := FileAccess.get_sha256(path)
	var invalid := third.clone()
	invalid.food += 1
	checks.invalid_state_rejected = not Archive.save(invalid, slot, folder).ok \
			and FileAccess.get_sha256(path) == third_hash and FileAccess.get_sha256(backup) == second_hash
	var bad_attendance := s.clone()
	bad_attendance.school_days += 1
	checks.school_days_verified = not Archive.save(bad_attendance,slot,folder).ok and Archive.load_slot(slot,folder).state.school_days == s.school_days
	var bad_route := s.clone()
	bad_route.shift_work[0] = 4
	checks.bad_route_rejected = not Archive.save(bad_route, slot, folder).ok \
			and FileAccess.get_sha256(path) == third_hash and FileAccess.get_sha256(backup) == second_hash
	var edited: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	edited.version = 2
	checks.unsupported_version = _overwrite(path, JSON.stringify(edited)) \
			and _matches(Archive.load_slot(slot, folder), second, true)
	# 将第三份的正文换成另一份完全合法的第一份正文，保留第三份摘要，单独验证 SHA。
	edited.version = 1
	edited.payload = doc.payload
	checks.checksum_fallback = edited.sha256 != doc.sha256 and _overwrite(path, JSON.stringify(edited)) \
			and _matches(Archive.load_slot(slot, folder), second, true)
	checks.truncated_fallback = _overwrite(path, raw.left(100)) \
			and _matches(Archive.load_slot(slot, folder), second, true)
	checks.repair_keeps_backup = Archive.save(s, slot, folder).ok and FileAccess.get_sha256(backup) == second_hash
	var read := Archive.load_slot(slot, folder)
	checks.repaired = _matches(read, s, false) and s.to_dict() == original
	checks.no_temp_files = true
	for name in DirAccess.get_files_at(root):
		if name.begins_with(path.get_file() + ".") and name != backup.get_file():
			checks.no_temp_files = false
	result.restored = read.state
	result.ok = not checks.values().has(false)
	return result
