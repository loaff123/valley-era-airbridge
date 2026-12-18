extends RefCounted
## Dinner resolves against the actual 17:00 roster, never the player's last click.
const D = preload("res://scripts/sim/sim_defs.gd")
const S = preload("res://scripts/sim/sim_state.gd")
const P = preload("res://scripts/sim/sim_production.gd")
const U = D.Duty
const L = D.Law
const FIELDS := ["alive", "packed", "returned", "capacity", "delivered", "food_shortage",
	"pack_shortage", "delivery_shortage", "window_missed", "care_child", "care_patient",
	"sick", "admitted", "coal", "coal_need", "cross", "late", "proxy", "station_pickup",
	"ring_pickup", "night_window", "new_cases", "recovered", "deaths", "dust_cases"]

static func freeze_routes(s: S) -> void:
	s.shift_laws = s.laws.duplicate()
	s.shift_duty = s.duty.duplicate()
	s.shift_work = s.work_district.duplicate()
	s.shift_proxy.fill(0)
	var active := s.duty
	var stages := s.stage
	for h in 600:
		var first := h * 4
		var free := false
		for i in range(first, first + 3):
			if active[i] == U.IDLE or (active[i] == U.HOME and stages[first + 3] != D.Stage.PRESCHOOL):
				free = true
				break
		if free:
			for i in range(first, first + 4):
				s.shift_proxy[i] = 1

static func commute(s: S, home: int, destination: int) -> int:
	if home == destination:
		return 10
	var rail := s.laws[L.TRAM] != 1
	var bridge: bool = s.projects[0].complete
	var ride := 15 if rail else 35
	if D.BANK[home] != D.BANK[destination]:
		ride = (18 if bridge else 28) if rail else (40 if bridge else 55)
	return ride - (5 if P.transit(s, home) else 0)

static func _heating(s: S) -> PackedInt32Array:
	var demand := S.zeros(4)
	for d in 4:
		var kitchen := 0
		var discount := 0
		for j in 6:
			var p: Dictionary = s.plots[d * 6 + j]
			if p.staff > 0:
				if p.kind == D.Building.BOILER and j < 2:
					discount = 1
				if p.kind == D.Building.KITCHEN:
					kitchen += 2
		var base := 6 + maxi(0, -s.climate.temp) / 2.0
		if s.heat_minutes[d] == 0:
			base = 2.0
		var factor: int = [130, 70, 100][s.laws[L.MEAL]]
		demand[d] = maxi(1, ceili(base * factor / 100.0) - discount) + kitchen + (2 if s.laws[L.MEAL] == 2 else 0)
	s.coal_today = P.fair(demand, s.coal, s.day)
	for d in 4:
		s.book(1, -s.coal_today[d])
		@warning_ignore("integer_division")
		var coverage := mini(100, s.heat_minutes[d] / 69000)
		@warning_ignore("integer_division")
		s.heat_ratio[d] = coverage * s.coal_today[d] / demand[d]
	return demand

static func settle(s: S) -> void:
	var demand := _heating(s)
	var gate := {"central":s.laws[L.MEAL] == 1, "extended":s.shift_laws[L.SHIFT] == 1,
		"freight":s.laws[L.TRAM] == 1, "broken_bridge":not s.projects[0].complete,
		"release":1120 if s.shift_laws[L.SHIFT] == 1 else 1080, "close":1200 if s.laws[L.MEAL] == 2 else 1140,
		"cross":0, "no_proxy":0, "chen_arrival":0, "chen_pickup":"", "chen_cross":false}
	var rows := []
	var city := {"heat_ratio":0}
	for key in FIELDS:
		city[key] = 0
	var medical_need := S.zeros(4)
	for d in 4:
		@warning_ignore("integer_division")
		medical_need[d] = mini(s.clinic_progress[d] / P.UNIT, s.admitted.slice(d*600, d*600+600).count(1))
	var meds := P.fair(medical_need, s.medicine, s.day)
	for d in 4:
		var r := {"district":d, "heat_ratio":s.heat_ratio[d], "care_child":s.care_child[d],
			"care_patient":s.care_patient[d], "coal_need":demand[d], "coal":s.coal_today[d],
			"packed":s.packed_accum[d], "sick":0, "admitted":0, "new_cases":0, "deaths":0,
			"cross":0, "late":0, "proxy":0, "station_pickup":0, "ring_pickup":0, "night_window":0,
			"dust_cases":0, "recovered":0}
		_meals(s, d, gate, r)
		_health(s, d, r, meds[d])
		rows.append(r)
		for key in FIELDS:
			city[key] += r[key]
		city.heat_ratio += s.heat_ratio[d]
	@warning_ignore("integer_division")
	city.heat_ratio = city.heat_ratio / 4
	s.last_dinner = {"ok":true, "day":s.day, "city":city, "districts":rows,
		"gate":gate, "deaths":s.deaths, "stock":s.stock(), "temperature":s.climate.temp,
		"bridge":s.projects[0].complete, "tunnel":s.projects[1].complete,
		"graduates":s.youth_grad.count(1), "laws":s.laws.duplicate()}
	for buffer in [s.packed_accum, s.delivery_progress, s.pack_progress, s.food_shortage_today,
			s.dust_minutes, s.heat_minutes, s.clinic_progress]:
		buffer.fill(0)

static func _meals(s: S, d: int, gate: Dictionary, r: Dictionary) -> void:
	var alive := 0
	var blocked := 0
	var health := s.health
	var dest := s.shift_work
	var ate := s.ate_last
	var missed := s.missed_meals
	var window := s.missed_window
	var proxy := s.shift_proxy
	var release: int = gate.release
	var first := d * 600
	var times := [commute(s, d, 0), commute(s, d, 1), commute(s, d, 2), commute(s, d, 3)]
	for i in range(first, first + 600):
		ate[i] = 0
		window[i] = 0
		if health[i] == 3:
			continue
		alive += 1
		if dest[i] == d:
			continue
		gate.cross += 1
		r.cross += 1
		var arrival: int = release + times[dest[i]]
		var route := "home"
		if proxy[i] == 0:
			gate.no_proxy += 1
		if arrival > 1140:
			r.late += 1
			# Retain physical commute times. Passenger stops and the restored
			# circular bus collect reserved hot meals before shutters close.
			if s.laws[L.MEAL] == 2:
				r.night_window += 1
				route = "night"
			elif gate.central:
				if proxy[i] == 1:
					r.proxy += 1
					route = "family"
				elif not gate.freight:
					r.station_pickup += 1
					route = "station"
				elif not gate.broken_bridge:
					r.ring_pickup += 1
					route = "ring"
				else:
					window[i] = 1
					blocked += 1
					route = "closed"
		if i == D.CHEN:
			gate.chen_cross = true
			gate.chen_arrival = arrival
			gate.chen_pickup = route
	@warning_ignore("integer_division")
	var capacity := s.delivery_progress[d] / P.UNIT
	var eligible := alive - blocked
	var packed := s.packed_accum[d]
	var ready := mini(eligible, packed)
	var delivered := mini(ready, capacity)
	# Disjoint waterfall: closed window, lost raw inputs, insufficient labour, fleet.
	r.alive = alive
	r.capacity = capacity
	r.delivered = delivered
	r.window_missed = blocked
	r.food_shortage = mini(eligible - ready, s.food_shortage_today[d])
	r.pack_shortage = eligible - ready - r.food_shortage
	r.delivery_shortage = ready - delivered
	r.returned = packed - delivered
	s.book(0, r.returned)
	var left := delivered
	var start := (s.day * 211 + d * 31) % 600
	for j in 600:
		var i := first + (start + j * 137) % 600
		if health[i] == 3:
			continue
		if window[i] == 0 and left > 0:
			ate[i] = 1
			left -= 1
		else:
			missed[i] += 1

## Deterministic per-person exposure. One roll per resident and day, independent of
## loop traversal or previews. Medication is rationed in a rotating queue.
static func _health(s: S, d: int, r: Dictionary, doses: int) -> void:
	var health := s.health
	var rested := s.rested
	var stage := s.stage
	var fed := s.ate_last
	var admitted := s.admitted
	var jobs := s.shift_duty
	var illnesses := 0
	var patients := 0
	var deaths := 0
	var cases := 0
	var dust_cases := 0
	var recovered := 0
	var used := 0
	var cold := maxi(0, 3 - s.climate.temp)
	@warning_ignore("integer_division")
	var exposure := (100 - s.heat_ratio[d]) * cold
	@warning_ignore("integer_division")
	var dust := 400 * s.dust_minutes[d] / 600
	var strain := [0, 3, 6][s.shift_laws[L.SHIFT]] as int
	var protected_tram := s.shift_laws[L.TRAM] == 2
	var work := s.shift_work
	var seed := s.day * 7919
	var start := (s.day * 97) % 600
	for j in 600:
		var i := d * 600 + (start + j * 137) % 600
		var h := health[i]
		if h == 3:
			continue
		var mix := (i * 374761393 + seed) & 0x7fffffff
		mix = ((mix ^ (mix >> 13)) * 1274126177) & 0x7fffffff
		var roll := (mix ^ (mix >> 16)) % 10000
		var hungry := fed[i] == 0
		var weak := stage[i] == D.Stage.PRESCHOOL or stage[i] == D.Stage.SENIOR
		rested[i] = 1
		if h == 0:
			var risk := exposure + (exposure >> 1 if weak else 0) + (650 if hungry else 0)
			if stage[i] == D.Stage.SCHOOL and jobs[i] == U.PACK and s.youth_grad[i] == 0:
				risk += 520
			if roll < risk + dust:
				health[i] = 1
				cases += 1
				if roll >= risk:
					dust_cases += 1
			elif strain > 0 and not (protected_tram and work[i] != d) and mix % 100 < strain \
					and jobs[i] in [U.BRIDGE, U.TUNNEL, U.FACILITY, U.DELIVERY]:
				rested[i] = 0
			continue
		illnesses += 1
		var bed := admitted[i] == 1
		var treated := bed and used < doses
		if bed:
			patients += 1
		if treated:
			used += 1
		var worsen := exposure * 2 + (2500 if hungry else 0)
		if bed:
			worsen >>= 2
		if treated:
			worsen = 0
		if roll < worsen:
			if h == 1:
				health[i] = 2
			elif (cold >= 18 and exposure >= 900) or (hungry and s.missed_meals[i] >= 3):
				health[i] = 3
				deaths += 1
		elif roll >= 10000 - (9000 if treated else (5800 if bed else (3500 if not hungry else 600))):
			health[i] -= 1
			recovered += int(h == 1)
	s.book(3, -used)
	s.deaths += deaths
	r.sick = illnesses
	r.admitted = patients
	r.new_cases = cases
	r.recovered = recovered
	r.deaths = deaths
	r.dust_cases = dust_cases
