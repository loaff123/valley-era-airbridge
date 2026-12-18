extends RefCounted
## Reproducible standard route. This helper only generates ordinary player inputs.
const D = preload("res://scripts/sim/sim_defs.gd")
const B = D.Building

static func orders(day: int, hour: int, education := 1) -> Array:
	if hour == 13:
		if day == 1:
			return [{"type":"law","category":0,"option":1}]
		if day == 2:
			return [{"type":"law","category":5,"option":education}]
		return []
	if hour != 7:
		return []
	match day:
		1:
			var list := [{"type":"law","category":1,"option":1},
				{"type":"manifest","slots":[4,4,0,0,2]},
				{"type":"project","project":0,"target":12}]
			for i in [2, 14, 20]:
				list.append({"type":"build","plot":i,"kind":B.DEPOT})
			for i in [4, 10, 16]:
				list.append({"type":"build","plot":i,"kind":B.GREENHOUSE})
			for i in [11, 21]:
				list.append({"type":"build","plot":i,"kind":B.COALPIT})
			return list
		2: return [{"type":"law","category":4,"option":1},
			{"type":"build","plot":8,"kind":B.DEPOT}]
		3: return [{"type":"manifest","slots":[4,4,4,4,2]}]
		4: return [{"type":"build","plot":5,"kind":B.GREENHOUSE},
			{"type":"build","plot":17,"kind":B.GREENHOUSE}]
		5: return [{"type":"manifest","slots":[0,0,0,0,2]},
			{"type":"build","plot":22,"kind":B.GREENHOUSE}]
		7: return [{"type":"project","project":1,"target":10}]
		9: return [{"type":"manifest","slots":[0,0,0,0,0]}]
		11: return [{"type":"build","plot":1,"kind":B.CLINIC},
				{"type":"build","plot":19,"kind":B.CLINIC}]
	return []
