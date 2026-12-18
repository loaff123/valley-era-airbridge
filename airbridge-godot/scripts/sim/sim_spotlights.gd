extends RefCounted
## Emit each branch once. Evidence is a snapshot of named residents only.
const D = preload("res://scripts/sim/sim_defs.gd")
const S = preload("res://scripts/sim/sim_state.gd")
const U = D.Duty

static func _emit(s: S, family: int, pid: int, positive: bool, title: String, evidence: Dictionary) -> void:
	var seen := s.resolved if positive else s.triggered
	if seen[family] != 0:
		return
	seen[family] = s.day
	s.events.append({"title":title, "family":D.FAMILIES[family].name, "resolved":positive,
		"person_id":pid, "household_id":s.household_id[pid], "district":s.district[pid],
		"day":s.day, "hour":s.hour, "minute":s.minute, "health":s.health[pid],
		"duty":s.duty[pid], "ate":s.ate_last[pid], "evidence":evidence})

static func observe_care(s: S) -> void:
	var lin := D.LIN
	if s.duty[lin] == U.CARE_CHILD and s.health[3] == 0:
		_emit(s, 0, lin, false, "放下车把的林致远", {"child":3, "grandmother":s.duty[2]})
	elif s.duty[lin] == U.DELIVERY and s.health[3] == 0 and (s.triggered[0] > 0 or s.laws[0] != 0):
		_emit(s, 0, lin, true, "小安有人照看", {"child":3, "grandmother":s.duty[2]})
	var first := D.ZHOU - 1
	for patient in [first + 2, first + 3]:
		if s.health[patient] not in [1, 2]:
			continue
		var details := {"patient":patient, "admitted":s.admitted[patient], "carer":s.duty[first]}
		if s.admitted[patient] == 0 and (s.duty[first] == U.CARE_PATIENT or s.duty[D.ZHOU] == U.CARE_PATIENT):
			_emit(s, 3, D.ZHOU, false, "周家的冷夜", details)
		elif s.admitted[patient] == 1 and s.duty[first] != U.CARE_PATIENT and s.duty[D.ZHOU] != U.CARE_PATIENT:
			_emit(s, 3, D.ZHOU, true, "病床旁的交班", details)

static func observe_dinner(s: S) -> void:
	var g: Dictionary = s.last_dinner.gate
	var chen := D.CHEN
	if g.chen_cross:
		var facts := {"arrival":g.chen_arrival, "pickup":g.chen_pickup, "shift_duty":s.shift_duty[chen],
			"missed_window":s.missed_window[chen], "work_district":s.shift_work[chen]}
		if s.missed_window[chen] == 1:
			_emit(s, 1, chen, false, "铁闸落下以后", facts)
		elif s.ate_last[chen] == 1 and (s.triggered[1] > 0 or (g.extended and (g.central or s.laws[1] == 2))):
			_emit(s, 1, chen, true, "热碗留灯", facts)
	if s.day == 10 and s.health[D.MINGZHU] != 3:
		var student := {"graduate":s.youth_grad[D.MINGZHU], "father":D.ZHAO, "bridge":s.projects[0].complete}
		if s.youth_grad[D.MINGZHU] != 0:
			_emit(s, 2, D.MINGZHU, true, "赵明珠的结业证", student)
		elif s.shift_duty[D.MINGZHU] == U.PACK:
			_emit(s, 2, D.MINGZHU, false, "分拣台旁的课本", student)
	if s.health[D.SUN] == 3:
		return
	var driver := {"freight":g.freight, "tunnel":s.projects[1].complete, "temperature":s.climate.temp}
	if g.freight and s.ate_last[D.SUN] == 0:
		_emit(s, 4, D.SUN, false, "孙师傅的末班车", driver)
	elif s.day >= 10 and s.projects[1].complete and s.ate_last[D.SUN] == 1:
		_emit(s, 4, D.SUN, true, "孙师傅等到的汽笛", driver)
