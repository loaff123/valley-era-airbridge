extends RefCounted
## The roster is derived entirely from the current state. Re-solving a day cannot
## reroll its queues. A person's only ticket to a second-stage job is a single
## entry in one (and only one) of the local pools below.

const D = preload("res://scripts/sim/sim_defs.gd")
const S = preload("res://scripts/sim/sim_state.gd")
const Duty = D.Duty
const Stage = D.Stage
const Building = D.Building
const Law = D.Law
const HOMES := 150
const RESIDENTS := HOMES * 4
const LOTS := 6


class Pool extends RefCounted:
	var adults: Array[int] = []
	var technicians: Array[int] = []
	var elders: Array[int] = []
	var students: Array[int] = []

	func count() -> int:
		return adults.size() + technicians.size()

	func take(skilled := false) -> int:
		if skilled and not technicians.is_empty():
			return technicians.pop_back()
		if not adults.is_empty():
			return adults.pop_back()
		if not technicians.is_empty():
			return technicians.pop_back()
		return -1

	func request(person: int) -> bool:
		var index := adults.find(person)
		if index < 0:
			return false
		adults.remove_at(index)
		return true


static func solve(s: S) -> void:
	s.cross_work.fill(0)
	s.work_district = s.district.duplicate()
	s.plot_job.fill(-1)
	var pools: Array[Pool] = []
	for d in 4:
		var pool := _local_pool(s, d)
		pools.append(pool)
		# Hold the extra four kitchen posts before ordering off-site workers.
		var cooks := 0
		if s.laws[Law.MEAL] == 2:
			for i in 4:
				var p: int = pool.elders.pop_back() if not pool.elders.is_empty() else pool.take()
				if p < 0:
					break
				s.duty[p] = Duty.NIGHT_KITCHEN
				cooks += 1
		s.night_cooks[d] = cooks
	_projects(s, pools)
	for d in 4:
		_facilities(s, d, pools[d])
		_food_jobs(s, d, pools[d])


static func _local_pool(s: S, d: int) -> Pool:
	# A staffed clinic or nursery may free the very adults it employs. Start at
	# requested staffing, then shrink until every seat/bed is backed by a worker.
	# Each failed pass lowers this integer bound, even under total collapse.
	var limit := RESIDENTS
	var pool: Pool
	while true:
		var needed := _support_capacity(s, d, limit)
		_triage(s, d)
		pool = _households(s, d)
		limit = pool.count()
		if limit >= needed:
			break
	for i in LOTS:
		var lot := d * LOTS + (s.day + d + i) % LOTS
		var site: Dictionary = s.plots[lot]
		for j in int(site.staff):
			var clinic: bool = site.kind == Building.CLINIC
			var nurse := clinic and d == 3 and j == 0 and pool.request(D.ZHOU)
			var p := D.ZHOU if nurse else pool.take(clinic)
			s.duty[p] = Duty.FACILITY
			s.plot_job[p] = lot
	return pool


static func _support_capacity(s: S, d: int, limit: int) -> int:
	var used := 0
	var beds := 0
	var places := 0
	for i in LOTS:
		var lot := d * LOTS + (s.day + d + i) % LOTS
		var site: Dictionary = s.plots[lot]
		site.staff = 0
		var kind: int = site.kind
		if kind != Building.CLINIC and kind != Building.NURSERY:
			continue
		if not site.enabled or site.remaining > 0:
			continue
		var staff := mini(limit - used, site.target)
		site.staff = staff
		used += staff
		var scale := staff * D.zone_bonus(lot, kind) / 100.0
		if kind == Building.CLINIC:
			beds += roundi(scale * 4)
		else:
			places += roundi(scale * 6)
	s.clinic_beds[d] = beds
	# The household pass replaces this temporary capacity with actual usage.
	s.nursery_used[d] = places
	return used


static func _triage(s: S, d: int) -> void:
	var beds := s.clinic_beds[d]
	var vulnerable_first := s.laws[Law.CARE] == 2
	var health := s.health
	var stage := s.stage
	var duty := s.duty
	var admitted := s.admitted
	var rested := s.rested
	# Priority cohort first, severe before mild within a cohort. 137 and 600
	# are coprime, so all IDs appear exactly once, with a new start each day.
	var queue := [[], [], [], []]
	var start := (s.day * 31 + d * 13) % RESIDENTS
	for i in RESIDENTS:
		var p := d * RESIDENTS + (start + i * 137) % RESIDENTS
		admitted[p] = 0
		if health[p] == 0:
			duty[p] = Duty.IDLE if rested[p] != 0 else Duty.REST
		elif health[p] == 3:
			duty[p] = Duty.DEAD
		else:
			duty[p] = Duty.SICK
			if beds > 0:
				var vulnerable := stage[p] == Stage.PRESCHOOL or stage[p] == Stage.SENIOR
				var rank := (0 if vulnerable == vulnerable_first else 2) + 2 - health[p]
				queue[rank].append(p)
	for cohort: Array in queue:
		for p: int in cohort:
			if beds == 0:
				return
			admitted[p] = 1
			beds -= 1


static func _households(s: S, d: int) -> Pool:
	var pool := Pool.new()
	var stage := s.stage
	var duty := s.duty
	var health := s.health
	var admitted := s.admitted
	var trained := s.youth_grad
	var senior_rule := s.laws[Law.SENIOR]
	var share := s.laws[Law.CARE] == 1
	var sorting := s.laws[Law.EDUCATION] == 2
	var capacity := s.nursery_used[d]
	var shared_place := false
	var waiting := 0
	var used := 0
	var services := 0
	var patient_carers := 0
	var child_carers := 0
	# Household layout is fixed by SimState: two adults, adult/senior, child.
	# Rotate the household queue and the adult taking the compulsory post.
	var start := ((s.day - 1) * 17 + d * 23) % HOMES
	for i in HOMES:
		var h := (start + i * 47) % HOMES
		var first := d * RESIDENTS + h * 4
		var elder := first + 2
		var child := first + 3
		var senior := stage[elder] == Stage.SENIOR
		var preschool := stage[child] == Stage.PRESCHOOL
		var sick_child := duty[child] == Duty.SICK and admitted[child] == 0
		var patient := (preschool and sick_child) or (
			senior and duty[elder] == Duty.SICK and admitted[elder] == 0)
		var needs_child := preschool and health[child] == 0
		if duty[child] == Duty.IDLE:
			if preschool:
				duty[child] = Duty.HOME
			elif trained[child] != 0:
				pool.technicians.append(child)
			else:
				duty[child] = Duty.SCHOOL
				if sorting:
					pool.students.append(child)
		if senior and duty[elder] == Duty.IDLE:
			var exempt := (preschool and health[child] != 3) or sick_child or (
				duty[first] == Duty.SICK and admitted[first] == 0) or (
				duty[first + 1] == Duty.SICK and admitted[first + 1] == 0)
			if senior_rule == 2 or (senior_rule == 1 and not exempt):
				pool.elders.append(elder)
			else:
				duty[elder] = Duty.HOME
				needs_child = false
		if needs_child:
			if used < capacity:
				used += 1
				needs_child = false
			elif share and shared_place:
				shared_place = false
				needs_child = false
		var service_needed := true
		var n := 2 if senior else 3
		var lead := (s.day + h) % n
		# Registered occupations prefer their own trade, never overriding care.
		var skilled := first + 1
		if skilled == D.LIN or skilled == D.ZHAO or skilled == D.CHEN or skilled == D.ZHOU:
			lead = 1 if skilled == D.LIN and (patient or needs_child) else 0
		for j in n:
			var p := first + (lead + j) % n
			if duty[p] != Duty.IDLE:
				continue
			if patient:
				duty[p] = Duty.CARE_PATIENT
				patient_carers += 1
				patient = false
			elif needs_child:
				duty[p] = Duty.CARE_CHILD
				child_carers += 1
				needs_child = false
				if share:
					if waiting > 0:
						waiting -= 1
					else:
						shared_place = true
			elif service_needed:
				duty[p] = Duty.SERVICES
				services += 1
				service_needed = false
			elif p == D.CHEN or p == D.LIN or p == D.ZHAO or p == D.ZHOU:
				pool.adults.push_front(p)
			else:
				pool.adults.append(p)
		if share and needs_child:
			waiting += 1
	# A sick household can lose every available adult. Cover its utility
	# shift from another household in this district before discretionary jobs.
	while services < HOMES and not pool.adults.is_empty():
		duty[pool.adults.pop_back()] = Duty.SERVICES
		services += 1
	s.care_patient[d] = patient_carers
	s.care_child[d] = child_carers
	s.nursery_used[d] = used
	return pool


static func _projects(s: S, pools: Array[Pool]) -> void:
	# Share both worksites across districts one post per district per round.
	# The first worksite and first district rotate on successive days.
	for turn in 2:
		var index := (turn + s.day - 1) % 2
		var project: Dictionary = s.projects[index]
		project.staff = 0
		project.graduates = 0
		if project.complete:
			continue
		var target: int = project.target
		var bridge := index == D.Project.BRIDGE
		var site_district: int = D.PROJECTS[index].district
		var start := (s.day + index) % 4
		var assigned := 0
		while assigned < target:
			var before := assigned
			for step in 4:
				var d := (start + step) % 4
				var pool := pools[d]
				var p := D.ZHAO if bridge and d == 1 and before == 0 and pool.request(D.ZHAO) else pool.take(true)
				if p < 0:
					continue
				s.duty[p] = Duty.BRIDGE if bridge else Duty.TUNNEL
				s.work_district[p] = site_district
				s.cross_work[p] = int(site_district != d)
				project.graduates += s.youth_grad[p]
				assigned += 1
				if assigned == target:
					break
			if assigned == before:
				break
		project.staff = assigned


static func _facilities(s: S, d: int, pool: Pool) -> void:
	for i in LOTS:
		var lot := d * LOTS + (s.day + d + i) % LOTS
		var site: Dictionary = s.plots[lot]
		var kind: int = site.kind
		if not site.enabled or site.remaining > 0 or kind == Building.EMPTY:
			continue
		if kind == Building.CLINIC or kind == Building.NURSERY:
			continue
		for j in int(site.target):
			var p: int
			if kind == Building.KITCHEN and not pool.elders.is_empty():
				p = pool.elders.pop_back()
			else:
				p = pool.take()
			if p < 0:
				break
			s.duty[p] = Duty.FACILITY
			s.plot_job[p] = lot
			site.staff += 1


static func _food_jobs(s: S, d: int, pool: Pool) -> void:
	var duty := s.duty
	var target := s.pack_target[d]
	var elders := mini(target, pool.elders.size())
	var students := mini(target - elders, pool.students.size())
	for i in elders:
		duty[pool.elders.pop_back()] = Duty.PACK
	for i in students:
		duty[pool.students.pop_back()] = Duty.PACK
	var general := mini(pool.count(), target - elders - students)
	for i in general:
		duty[pool.take()] = Duty.PACK
	s.elder_pack[d] = elders
	s.youth_pack[d] = students
	s.pack_staff[d] = general + elders + students

	var deliveries := mini(s.delivery_target[d], pool.count())
	var preferred := D.CHEN if d == 2 else (D.LIN if d == 0 else -1)
	var destination := 1 if d == 2 else 2
	for i in deliveries:
		var p := preferred if i == 0 and preferred >= 0 and pool.request(preferred) else pool.take()
		duty[p] = Duty.DELIVERY
		if i % 3 == 0:
			s.cross_work[p] = 1
			s.work_district[p] = destination
	s.delivery_staff[d] = deliveries
