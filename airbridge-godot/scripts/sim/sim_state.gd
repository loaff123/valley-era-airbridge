class_name SimState
extends RefCounted
## All mutable simulation data. Numeric PersonId is the array index, never recycled.
const D = preload("res://scripts/sim/sim_defs.gd")
const PERSON_FIELDS := ["stage","household_id","district","health","admitted","duty","rested","ate_last","missed_meals","missed_window","cross_work","youth_grad","work_district","plot_job","shift_duty","shift_work","shift_proxy"]
const DISTRICT_FIELDS := ["pack_target","delivery_target","pack_staff","delivery_staff","care_child","care_patient","night_cooks","clinic_beds","nursery_used","elder_pack","youth_pack","packed_accum","pack_progress","delivery_progress","local_food_progress","local_coal_progress","local_mat_progress","clinic_progress","heat_minutes","heat_ratio","dust_minutes","food_shortage_today","coal_today"]
const KEYS := ["difficulty", "day", "hour", "minute", "speed", "clock", "segment_minute",
	"cooldown", "food", "coal", "materials", "medicine", "parts", "initial", "inflow", "outflow",
	"manifest", "laws", "shift_laws", "plots", "projects", "climate", "school_days", "graduated", "endless_mode",
	"outcome", "deaths", "last_dinner", "history", "law_log", "drops", "events", "triggered",
	"resolved"] + PERSON_FIELDS + DISTRICT_FIELDS

var difficulty: int = 0
var day: int = 1
var hour: int = 7
var minute: int = 0
var speed: int = 1
var clock: int = 0
var segment_minute: int = 0
var cooldown: int = 0
var food: int = 0
var coal: int = 0
var materials: int = 0
var medicine: int = 0
var parts: int = 0
var initial: PackedInt32Array
var inflow: PackedInt32Array = zeros(5)
var outflow: PackedInt32Array = zeros(5)
var manifest: PackedInt32Array = PackedInt32Array([0, 0, 1, 2, 4])
var laws: PackedInt32Array = zeros(6)
var shift_laws: PackedInt32Array = zeros(6)
var plots: Array = []
var projects: Array = [D.project(), D.project()]
var climate: Dictionary = {}
var school_days: int = 0
var graduated: bool = false
var endless_mode: bool = false
var outcome: String = ""
var deaths: int = 0
var last_dinner: Dictionary = {}
var history: Array = []
var law_log: Array = []
var drops: Array = []
var events: Array = []
var triggered: PackedInt32Array = zeros(5)
var resolved: PackedInt32Array = zeros(5)
var stage: PackedInt32Array
var household_id: PackedInt32Array
var district: PackedInt32Array
var health: PackedInt32Array
var admitted: PackedInt32Array
var duty: PackedInt32Array
var rested: PackedInt32Array
var ate_last: PackedInt32Array
var missed_meals: PackedInt32Array
var missed_window: PackedInt32Array
var cross_work: PackedInt32Array
var youth_grad: PackedInt32Array
var work_district: PackedInt32Array
var plot_job: PackedInt32Array
var shift_duty: PackedInt32Array
var shift_work: PackedInt32Array
var shift_proxy: PackedInt32Array
var pack_target: PackedInt32Array
var delivery_target: PackedInt32Array
var pack_staff: PackedInt32Array
var delivery_staff: PackedInt32Array
var care_child: PackedInt32Array
var care_patient: PackedInt32Array
var night_cooks: PackedInt32Array
var clinic_beds: PackedInt32Array
var nursery_used: PackedInt32Array
var elder_pack: PackedInt32Array
var youth_pack: PackedInt32Array
var packed_accum: PackedInt32Array
var pack_progress: PackedInt32Array
var delivery_progress: PackedInt32Array
var local_food_progress: PackedInt32Array
var local_coal_progress: PackedInt32Array
var local_mat_progress: PackedInt32Array
var clinic_progress: PackedInt32Array
var heat_minutes: PackedInt32Array
var heat_ratio: PackedInt32Array
var dust_minutes: PackedInt32Array
var food_shortage_today: PackedInt32Array
var coal_today: PackedInt32Array

static func zeros(count: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	result.resize(count)
	return result

func _init(mode := D.Difficulty.STANDARD, blank := false) -> void:
	if blank:
		return
	difficulty = mode
	endless_mode = mode == D.Difficulty.SANDBOX
	climate = D.climate(day, difficulty)
	initial = PackedInt32Array(D.STOCK[mode])
	food = initial[0]
	coal = initial[1]
	materials = initial[2]
	medicine = initial[3]
	parts = initial[4]
	for key in PERSON_FIELDS:
		set(key, zeros(D.PEOPLE))
	for key in DISTRICT_FIELDS:
		set(key, zeros(4))
	rested.fill(1)
	ate_last.fill(1)
	plot_job.fill(-1)
	pack_target.fill(120)
	delivery_target.fill(115)
	for d in 4:
		for kind in D.INITIAL[d]:
			plots.append(D.plot(kind))
		for h in 150:
			var base := (150 * d + h) * 4
			for j in 4:
				district[base + j] = d
				work_district[base + j] = d
				household_id[base + j] = 150 * d + h
			if h < 60:
				stage[base + 2] = D.Stage.SENIOR
			stage[base + 3] = D.Stage.PRESCHOOL if h < 40 or (h >= 60 and h < 95) else D.Stage.SCHOOL

func stock() -> PackedInt32Array:
	return PackedInt32Array([food, coal, materials, medicine, parts])

## Transfers are posted once, including food locked in meals and later returned.
func book(resource: int, delta: int) -> void:
	if delta == 0:
		return
	if delta > 0:
		inflow[resource] += delta
	else:
		outflow[resource] -= delta
	match resource:
		0: food += delta
		1: coal += delta
		2: materials += delta
		3: medicine += delta
		4: parts += delta

func to_dict() -> Dictionary:
	var data := {}
	for key in KEYS:
		data[key] = get(key)
	return data.duplicate(true)

func clone() -> SimState:
	var copy: SimState = get_script().new(D.Difficulty.STANDARD, true)
	for key in KEYS:
		var value: Variant = get(key)
		match typeof(value):
			TYPE_PACKED_INT32_ARRAY: copy.set(key, value.duplicate())
			TYPE_ARRAY, TYPE_DICTIONARY: copy.set(key, value.duplicate(true))
			_: copy.set(key, value)
	return copy

static func from_dict(data: Dictionary) -> SimState:
	var s: SimState = load("res://scripts/sim/sim_state.gd").new()
	if data.size() != KEYS.size():
		return null
	for key in KEYS:
		if not data.has(key) or typeof(data[key]) != typeof(s.get(key)):
			return null
		if typeof(data[key]) == TYPE_PACKED_INT32_ARRAY and data[key].size() != s.get(key).size():
			return null
		s.set(key, data[key])
	return s if s.valid() else null

static func _row_matches(row: Variant, sample: Dictionary) -> bool:
	if not row is Dictionary:
		return false
	for key in sample:
		if not row.has(key) or typeof(row[key]) != typeof(sample[key]):
			return false
	return true

static func count_school_days(entries: Array) -> int:
	var total := 0
	for entry in entries:
		if not entry is Dictionary or not entry.get("laws") is PackedInt32Array or entry.laws.size() != 6:
			return -1
		total += int(entry.laws[D.Law.EDUCATION] == 1)
	return total

func valid() -> bool:
	if school_days < 0 or school_days != count_school_days(history):
		return false
	if difficulty not in [0, 1, 2] or day < 1 or hour < 0 or hour >= 24 or minute < 0 or minute >= 60 or minute % 10 != 0:
		return false
	if segment_minute < 0 or segment_minute > minute or cooldown < 0 or cooldown > 360 or clock != (day - 1) * 1440 + hour * 60 + minute - 420:
		return false
	if plots.size() != 24 or projects.size() != 2 or climate != D.climate(day, difficulty):
		return false
	for cargo in manifest:
		if cargo < 0 or cargo > 4:
			return false
	if speed not in [0,1,3,8] or outcome not in ["","win","loss"] or (outcome == "loss" and endless_mode):
		return false
	for law in laws + shift_laws:
		if law < 0 or law > 2:
			return false
	for field in DISTRICT_FIELDS:
		for value in get(field):
			if value < 0:
				return false
	for d in 4:
		if pack_target[d] > 600 or delivery_target[d] > 600 or packed_accum[d] > 600 or heat_ratio[d] > 100:
			return false
	if initial != PackedInt32Array(D.STOCK[difficulty]):
		return false
	var resources := stock()
	for k in 5:
		if resources[k] < 0 or inflow[k] < 0 or outflow[k] < 0 or resources[k] != initial[k] + inflow[k] - outflow[k]:
			return false
	for p in plots:
		if not _row_matches(p, D.plot(0)) or p.kind < 0 or p.kind > 8 or p.target < 0 or p.target > D.STAFF[p.kind] or p.staff < 0 or p.staff > p.target or p.remaining < 0 or p.remaining > D.HOURS[p.kind]:
			return false
	for i in 2:
		var p: Variant = projects[i]
		if not _row_matches(p, D.project()) or p.hours < 0 or p.hours > D.PROJECTS[i].hours or p.stage < 0 or p.stage > 3 or p.target < 0 or p.target > 600:
			return false
		if p.staff < 0 or p.staff > p.target or p.graduates < 0 or p.graduates > p.staff or p.progress < 0:
			return false
		if p.materials < 0 or p.parts < 0 or p.materials > D.PROJECTS[i].materials or p.parts > D.PROJECTS[i].parts:
			return false
		if p.complete != (p.stage == 3) or p.complete != (p.hours == D.PROJECTS[i].hours):
			return false
	for flags in [admitted, rested, ate_last, missed_window, cross_work, youth_grad, shift_proxy]:
		if flags.count(0) + flags.count(1) != D.PEOPLE:
			return false
	for i in D.PEOPLE:
		if work_district[i] < 0 or work_district[i] >= 4 or shift_work[i] < 0 or shift_work[i] >= 4:
			return false
		if shift_duty[i] < 0 or shift_duty[i] >= D.Duty.size() or plot_job[i] < -1 or plot_job[i] >= 24 or missed_meals[i] < 0:
			return false
		@warning_ignore("integer_division")
		if district[i] != i / 600 or household_id[i] != i / 4 or duty[i] < 0 or duty[i] >= D.Duty.size() or health[i] < 0 or health[i] > 3 or stage[i] < 0 or stage[i] > 3:
			return false
	return deaths == health.count(3)
