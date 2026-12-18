extends RefCounted
## One workday = 600 minutes. One output unit = 60,000 hundredth-unit minutes.
const D = preload("res://scripts/sim/sim_defs.gd")
const S = preload("res://scripts/sim/sim_state.gd")
const B = D.Building
const UNIT := 60000

## Integer max-min allocation. A rotating cursor breaks ties for indivisible units.
static func fair(need: PackedInt32Array, available: int, cursor: int) -> PackedInt32Array:
	var granted := S.zeros(4)
	var left := available
	while left > 0:
		var active := 0
		for d in 4:
			active += int(granted[d] < need[d])
		if active == 0:
			break
		@warning_ignore("integer_division")
		var share := maxi(1, left / active)
		for i in 4:
			var d := (cursor + i) % 4
			var amount := mini(need[d] - granted[d], mini(share, left))
			granted[d] += amount
			left -= amount
	return granted

static func transit(s: S, d: int) -> bool:
	for i in [2, 3]:
		var site: Dictionary = s.plots[d * 6 + i]
		if site.staff > 0 and site.kind in [B.KITCHEN, B.DEPOT, B.CLINIC]:
			return true
	return false

static func work_minutes(s: S, minutes: int) -> int:
	if s.hour >= 7 and s.hour < 17:
		return minutes
	if s.laws[D.Law.SHIFT] == 2 and (s.hour >= 20 or s.hour < 6):
		return minutes >> 1
	return 0

static func accrue(s: S, through: int) -> void:
	var minutes := through - s.segment_minute
	if minutes <= 0:
		return
	s.segment_minute = through
	var daytime := s.hour >= 7 and s.hour < 17
	# Night substitutes rotate at half strength. Never credit night meals to a closed day.
	var worked := work_minutes(s, minutes)
	if worked == 0:
		return
	for d in 4:
		_district(s, d, minutes, worked, daytime)
	for j in 2:
		var project: Dictionary = s.projects[j]
		if project.complete or project.staff == 0:
			continue
		var efficiency := 75 if j == 1 and not s.projects[0].complete else 100
		project.progress += (project.staff + project.graduates) * worked * efficiency

static func _district(s: S, d: int, minutes: int, worked: int, daytime: bool) -> void:
	var boiler := 0
	var kitchen := 0
	var depot := 0
	var greenhouse := 0
	var dust := false
	var clinic := 0
	for i in 6:
		var idx := d * 6 + i
		var site: Dictionary = s.plots[idx]
		if site.remaining > 0:
			site.build_minutes += worked
			continue
		var staff: int = site.staff
		if staff == 0:
			continue
		var kind: int = site.kind
		var rate: int = D.OUTPUT[kind] * D.zone_bonus(idx, kind) * staff / D.STAFF[kind]
		match kind:
			B.BOILER: boiler += rate
			B.KITCHEN: kitchen += rate
			B.DEPOT: depot += rate
			B.CLINIC: clinic += rate
			B.GREENHOUSE: greenhouse += rate
			B.SALVAGE:
				if site.parts_mode:
					site.progress += worked * staff * D.zone_bonus(idx, kind)
				else:
					s.local_mat_progress[d] += rate * worked
			B.COALPIT: s.local_coal_progress[d] += rate * worked
		if i < 2 and (kind == B.SALVAGE or kind == B.COALPIT):
			dust = true
	var heated := boiler >= 6000 and s.coal > 0
	if s.climate.temp < 0 and not heated:
		@warning_ignore("integer_division")
		greenhouse = greenhouse * 3 / 5
	s.local_food_progress[d] += greenhouse * worked
	s.clinic_progress[d] += clinic * worked
	if not daytime:
		return
	s.heat_minutes[d] += boiler * minutes
	if dust:
		s.dust_minutes[d] += minutes
	# Rates are hundredths of a meal per full shift. Only worked minutes count.
	var workers := s.pack_staff[d] * 10 - 2 * s.elder_pack[d] - 4 * s.youth_pack[d]
	var meal_rate: int = [85, 120, 100][s.laws[D.Law.MEAL]]
	var pace := 90 if s.climate.temp <= -10 and not heated else 100
	@warning_ignore("integer_division")
	var packing := (workers * 575 + kitchen * 10) * meal_rate * pace / 100000
	s.pack_progress[d] += packing * minutes
	var weather: int = s.climate.slow
	if depot > 0:
		weather >>= 1
	var bridge_factor := 100 if s.projects[0].complete else 88
	var tram: int = [100, 115, 93][s.laws[D.Law.TRAM]]
	var extended := 110 if s.laws[D.Law.SHIFT] == 1 else 100
	@warning_ignore("integer_division")
	var capacity := (s.delivery_staff[d] * 620 + depot) * (100 - weather) * bridge_factor * tram * extended / 100000000
	s.delivery_progress[d] += capacity * minutes

static func settle_hour(s: S) -> bool:
	var changed := false
	var need := S.zeros(4)
	for d in 4:
		@warning_ignore("integer_division")
		s.book(0, s.local_food_progress[d] / UNIT)
		@warning_ignore("integer_division")
		s.book(1, s.local_coal_progress[d] / UNIT)
		@warning_ignore("integer_division")
		s.book(2, s.local_mat_progress[d] / UNIT)
		s.local_food_progress[d] %= UNIT
		s.local_coal_progress[d] %= UNIT
		s.local_mat_progress[d] %= UNIT
		@warning_ignore("integer_division")
		need[d] = mini(600 - s.packed_accum[d], s.pack_progress[d] / UNIT)
		s.pack_progress[d] %= UNIT
	var accepted := fair(need, s.food, s.day + s.hour)
	for d in 4:
		s.packed_accum[d] += accepted[d]
		s.food_shortage_today[d] += need[d] - accepted[d]
		s.book(0, -accepted[d])
	for k in 24:
		var site: Dictionary = s.plots[(s.day + s.hour + k) % 24]
		if site.remaining > 0 and site.build_minutes >= 60:
			site.build_minutes -= 60
			site.remaining -= 1
			if site.remaining == 0:
				changed = true
		if site.parts_mode and site.progress >= D.PART_HOURS * 60 * 8 * 100:
			if s.materials >= D.PART_COST:
				site.progress -= D.PART_HOURS * 60 * 8 * 100
				s.book(2, -D.PART_COST)
				s.book(4, 1)
			else:
				site.progress = D.PART_HOURS * 60 * 8 * 100
	for k in 2:
		if _project(s, (s.day + s.hour + k) % 2):
			changed = true
	return changed

## Three milestones. Work stops at the funded boundary, no stockpiled phantom hours.
static func _project(s: S, i: int) -> bool:
	var p: Dictionary = s.projects[i]
	if p.complete or p.progress <= 0:
		return false
	var goal: Dictionary = D.PROJECTS[i]
	while p.stage < 3:
		var stage: int = p.stage + 1
		var limit: int = goal.hours * stage / 3
		var materials: int = (goal.materials * stage + 2) / 3 - p.materials
		var parts: int = goal.parts * stage / 3 - p.parts
		if s.materials < materials or s.parts < parts:
			p.progress = 0
			break
		s.book(2, -materials)
		s.book(4, -parts)
		p.materials += materials
		p.parts += parts
		var hours: int = mini(p.progress / 6000, limit - p.hours)
		p.hours += hours
		p.progress -= hours * 6000
		if p.hours < limit:
			break
		p.stage += 1
		if p.stage == 3:
			p.complete = true
			p.progress = 0
			p.target = 0
			return true
		if p.progress == 0:
			break
	return false
