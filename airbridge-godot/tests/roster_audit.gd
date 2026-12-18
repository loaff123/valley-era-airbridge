extends RefCounted
## Independent census. Read the person columns and reconcile them against the
## public counters, without calling the scheduler or changing the tested state.

const S = preload("res://scripts/sim/sim_state.gd")
const D = preload("res://scripts/sim/sim_defs.gd")
const Job = D.Duty
const Stage = D.Stage
const Building = D.Building


static func check(s: S) -> String:
	var error := _census(s)
	if error.is_empty():
		return ""
	return "第%d日 %02d:%02d %s" % [s.day, s.hour, s.minute, error]


static func _census(s: S) -> String:
	for key in S.PERSON_FIELDS:
		if s.get(key).size() != 2400:
			return "居民字段 %s 长度不为 2400" % key
	for key in S.DISTRICT_FIELDS:
		if s.get(key).size() != 4:
			return "街区字段 %s 长度不为 4" % key
	if s.projects.size() != 2 or s.plots.size() != 24 or s.laws.size() != 6:
		return "工程、地块或法令栏缺失"
	var roles := s.duty
	var residents := s.district
	var household := s.household_id
	var stage := s.stage
	var health := s.health
	var admitted := s.admitted
	var rested := s.rested
	var trained := s.youth_grad
	var workplace := s.work_district
	var crosses := s.cross_work
	var plot_job := s.plot_job
	var plots := S.zeros(24)
	var engineers := S.zeros(2)
	var technicians := S.zeros(2)
	var vulnerable_first := s.laws[D.Law.CARE] == 2
	var shared := s.laws[D.Law.CARE] == 1
	var sorting := s.laws[D.Law.EDUCATION] == 2
	var total := 0
	var deaths := 0
	for d in 4:
		var counts := S.zeros(Job.size())
		var stages := S.zeros(4)
		var available := 0
		var occupied := 0
		var last_treated := -1
		var first_waiting := 4
		var senior_pack := 0
		var school_pack := 0
		var across := 0
		var child_need := 0
		var no_adult := 0
		var route := 1 if d == 2 else 2
		for h in range(d * 150, d * 150 + 150):
			var adults := 0
			var companions := 0
			var carers := 0
			var service := false
			var patient := false
			var preschool := false
			var home_senior := false
			for p in range(h * 4, h * 4 + 4):
				var role := roles[p]
				var age := stage[p]
				var condition := health[p]
				var bed := admitted[p]
				var lot := plot_job[p]
				if residents[p] != d or household[p] != h or age < 0 or age > 3:
					return "居民%d 户籍或阶段错误，期望区%d户%d" % [p, d, h]
				if role < 0 or role >= counts.size():
					return "居民%d 职责越界 %d" % [p, role]
				counts[role] += 1
				stages[age] += 1
				if condition < 0 or condition > 3 or bed < 0 or bed > 1 or rested[p] < 0 or rested[p] > 1:
					return "居民%d 健康、入院或轮休标记越界" % p
				if trained[p] != 0 and (trained[p] != 1 or age != Stage.SCHOOL or not s.graduated):
					return "居民%d 结业资格不符" % p
				if (condition == 3) != (role == Job.DEAD) or (condition == 1 or condition == 2) != (role == Job.SICK):
					return "居民%d 健康%d与职责%d冲突" % [p, condition, role]
				if (condition == 0 and rested[p] == 0) != (role == Job.REST):
					return "居民%d 轮休仍在岗或缺少轮休标记" % p
				if bed != 0 and role != Job.SICK:
					return "居民%d 非病患占床" % p
				if role == Job.SICK:
					var vulnerable := age == Stage.PRESCHOOL or age == Stage.SENIOR
					var priority := (0 if vulnerable == vulnerable_first else 2) + 2 - condition
					if bed == 1:
						occupied += 1
						last_treated = maxi(last_treated, priority)
					else:
						patient = patient or vulnerable
						first_waiting = mini(first_waiting, priority)
				if condition == 0:
					if age == Stage.PRESCHOOL:
						preschool = true
					if rested[p] == 1:
						if age == Stage.ADULT:
							adults += 1
							if role == Job.SCHOOL or role == Job.HOME:
								return "成人%d 被排作在校或幼老居家" % p
						elif age == Stage.SENIOR:
							home_senior = role == Job.HOME
							if not home_senior and role != Job.IDLE and role != Job.PACK and role != Job.NIGHT_KITCHEN and role != Job.FACILITY:
								return "老人%d 错派职责%d" % [p, role]
						elif age == Stage.PRESCHOOL and role != Job.HOME:
							return "幼儿%d 被派工" % p
						elif age == Stage.SCHOOL and trained[p] == 0 and role != Job.SCHOOL and not (sorting and role == Job.PACK):
							return "未结业学生%d 错派职责%d" % [p, role]
				var assigned := workplace[p]
				if assigned < 0 or assigned > 3 or crosses[p] != int(assigned != d):
					return "居民%d 跨区标记与作业地%d不符" % [p, assigned]
				if role == Job.BRIDGE or role == Job.TUNNEL:
					var index := 0 if role == Job.BRIDGE else 1
					if assigned != D.PROJECTS[index].district:
						return "工程人员%d 作业地%d错误" % [p, assigned]
					engineers[index] += 1
					technicians[index] += trained[p]
				elif role == Job.DELIVERY and assigned == route:
					across += 1
				elif assigned != d:
					return "居民%d 无对应跨区岗位，职责%d" % [p, role]
				if role == Job.FACILITY:
					if lot < d * 6 or lot >= d * 6 + 6:
						return "居民%d 设施地块%d不属本区" % [p, lot]
					if age == Stage.SENIOR and s.plots[lot].kind != Building.KITCHEN:
						return "老人%d 被派入非灶厨设施%d" % [p, lot]
					plots[lot] += 1
				elif lot != -1:
					return "居民%d 职责%d还占地块%d岗位" % [p, role, lot]
				if role == Job.PACK:
					if age == Stage.SENIOR:
						senior_pack += 1
					elif age == Stage.SCHOOL and trained[p] == 0:
						school_pack += 1
				elif role == Job.SERVICES or role == Job.CARE_CHILD or role == Job.CARE_PATIENT:
					if age != Stage.ADULT:
						return "居民%d 非成人承担维生或照护" % p
					if role == Job.SERVICES:
						service = true
					elif role == Job.CARE_CHILD:
						carers += 1
					else:
						companions += 1
			available += adults
			if companions != int(patient and adults > 0):
				return "户%d 居家病患与陪护人数%d不符" % [h, companions]
			if preschool and not home_senior:
				child_need += 1
				if adults == companions:
					no_adult += 1
			elif carers > 0:
				return "户%d 无额外幼儿照护需求却留人" % h
			if carers > 1 or (adults > companions + carers and not service):
				return "户%d 重复照护或漏排基础维生岗" % h

		var name: String = D.DISTRICTS[d]
		if stages != PackedInt32Array([390, 60, 75, 75]):
			return "%s 人口阶段失衡 %s" % [name, stages]
		for count in counts:
			total += count
		deaths += counts[Job.DEAD]
		var spare := available - counts[Job.CARE_CHILD] - counts[Job.CARE_PATIENT]
		if counts[Job.SERVICES] != mini(150, spare):
			return "%s 维生岗%d，可用成人%d" % [name, counts[Job.SERVICES], spare]
		if counts[Job.CARE_CHILD] != s.care_child[d] or counts[Job.CARE_PATIENT] != s.care_patient[d]:
			return "%s 照护实数幼儿%d、病患%d与台账不符" % [name, counts[Job.CARE_CHILD], counts[Job.CARE_PATIENT]]
		if counts[Job.PACK] != s.pack_staff[d] or counts[Job.PACK] > s.pack_target[d] or senior_pack != s.elder_pack[d] or school_pack != s.youth_pack[d]:
			return "%s 分装实数%d、老人%d、轻劳%d与目标或台账不符" % [name, counts[Job.PACK], senior_pack, school_pack]
		if counts[Job.DELIVERY] != s.delivery_staff[d] or counts[Job.DELIVERY] > s.delivery_target[d] or across != ceili(counts[Job.DELIVERY] / 3.0):
			return "%s 配送实数%d、跨区%d与目标或台账不符" % [name, counts[Job.DELIVERY], across]
		if counts[Job.NIGHT_KITCHEN] != s.night_cooks[d] or s.night_cooks[d] > (4 if s.laws[D.Law.MEAL] == 2 else 0):
			return "%s 夜窗实际在岗%d与法令或台账不符" % [name, counts[Job.NIGHT_KITCHEN]]
		var beds := 0
		var places := 0
		for lot in range(d * 6, d * 6 + 6):
			var site: Dictionary = s.plots[lot]
			var kind: int = site.kind
			if kind < 0 or kind >= D.STAFF.size() or site.target < 0 or site.target > D.STAFF[kind]:
				return "地块%d 设施或目标超编" % lot
			if plots[lot] != site.staff or plots[lot] > site.target or (plots[lot] > 0 and (not site.enabled or site.remaining != 0)):
				return "地块%d 实数%d与台账%d或可用性不符" % [lot, plots[lot], site.staff]
			if kind == Building.CLINIC or kind == Building.NURSERY:
				var seats := roundi(plots[lot] * D.OUTPUT[kind] * D.zone_bonus(lot, kind) / (100.0 * D.STAFF[kind]))
				if kind == Building.CLINIC:
					beds += seats
				else:
					places += seats
		if beds != s.clinic_beds[d] or occupied != mini(beds, counts[Job.SICK]) or last_treated > first_waiting:
			return "%s 病患%d、实床%d、入院%d或收治次序不符" % [name, counts[Job.SICK], beds, occupied]
		var remaining := child_need - s.nursery_used[d]
		var per_carer := 2 if shared else 1
		var coverage := counts[Job.CARE_CHILD] * per_carer
		if s.nursery_used[d] != mini(child_need, places) or coverage + no_adult < remaining or coverage >= remaining + per_carer:
			return "%s 幼儿需托%d、容量%d、入托%d、成人照护%d不符" % [name, child_need, places, s.nursery_used[d], counts[Job.CARE_CHILD]]
	for index in 2:
		var project: Dictionary = s.projects[index]
		if engineers[index] != project.staff or technicians[index] != project.graduates or project.staff > project.target or (project.complete and project.staff > 0):
			return "%s 工程队实数%d、技工%d与台账或进度不符" % [D.PROJECTS[index].name, engineers[index], technicians[index]]
	if total != 2400 or deaths != s.deaths:
		return "全城职责合计%d，病亡实数%d，台账%d" % [total, deaths, s.deaths]
	return ""
