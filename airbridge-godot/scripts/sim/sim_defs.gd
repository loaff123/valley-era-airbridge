extends RefCounted
## Immutable balancing data. Time is measured in minutes, yields in integer units.

enum Difficulty { STANDARD, HARD, SANDBOX }
enum Stage { ADULT, SENIOR, PRESCHOOL, SCHOOL }
enum Duty { IDLE, SERVICES, CARE_PATIENT, CARE_CHILD, BRIDGE, TUNNEL, FACILITY, PACK,
	DELIVERY, SICK, DEAD, REST, SCHOOL, HOME, NIGHT_KITCHEN }
enum Building { EMPTY, NURSERY, KITCHEN, DEPOT, BOILER, CLINIC, GREENHOUSE, SALVAGE, COALPIT }
enum Zone { CENTRAL, TRANSIT, HILLSIDE }
enum Law { SENIOR, MEAL, SHIFT, TRAM, CARE, EDUCATION }
enum Stock { FOOD, COAL, MATERIALS, MEDICINE, PARTS }
enum Project { BRIDGE, TUNNEL }

const PEOPLE := 2400
const HOUSEHOLDS := 600
const DISTRICTS := ["松岭", "河湾", "东站", "南埠"]
const BANK := [0, 0, 1, 1]
const ZONES := [Zone.CENTRAL, Zone.CENTRAL, Zone.TRANSIT, Zone.TRANSIT, Zone.HILLSIDE, Zone.HILLSIDE]
const ZONE_NAMES := ["街心", "通途", "坡麓"]
const INITIAL := [
	[4, 0, 0, 0, 0, 0], [4, 0, 0, 0, 0, 0],
	[4, 0, 0, 0, 0, 0], [4, 0, 0, 0, 0, 7]
]
const BUILDINGS := ["空地", "托育所", "蒸汽公灶", "车队工棚", "锅炉供暖站", "应急诊所", "保温温室", "建材回收厂", "浅层煤窖"]
const COST := [0, 30, 35, 40, 45, 45, 40, 30, 35]
const HOURS := [0, 4, 4, 5, 5, 5, 5, 4, 4]
const STAFF := [0, 5, 6, 6, 6, 6, 10, 8, 10]
const OUTPUT := [0, 30, 260, 240, 100, 24, 240, 22, 26]
const LAWS := [
	["居家休养", "照护豁免复工", "全员动员复工"],
	["分户自炊领粮", "街区集中公灶", "随班转餐与夜窗"],
	["常规白班", "雨雪延班抢运", "双班轮换制"],
	["客货常规班", "货运电车优先", "全线通勤保底"],
	["家庭自行照护", "邻里互助拼托", "弱势优先收治"],
	["停课居家避险", "保障复课与青年技训", "少年轻劳分拣"]
]
const COOLDOWN := 360
const TEMP := [4, 1, -2, -4, -6, -8, -10, -12, -15, -18, -21, -23, -25, -22]
const WEATHER := ["晴朗", "冷雨", "山雾", "冷雨", "霜冻", "山雾", "霜冻", "冷雨", "霜冻", "霜冻", "大暴雪", "大暴雪", "大暴雪", "霜冻"]
const SLOW := [0, 12, 6, 12, 8, 6, 8, 12, 8, 8, 25, 25, 25, 8]
const CARGO := ["口粮包", "优质烟煤", "工程建材", "急救医药", "钢桁与掘进组件"]
const SLOT_TONS := 4
const SLOTS := 5
const DROP := [700, 28, 45, 18, 1]
const STOCK := [[5600, 170, 395, 42, 0], [3950, 106, 305, 20, 0], [12000, 420, 900, 120, 6]]
const PROJECTS := [
	{"name":"南钢桥", "hours":160, "materials":80, "parts":2, "district":3},
	{"name":"东岭隧道", "hours":380, "materials":180, "parts":4, "district":2}
]
const PART_COST := 36
const PART_HOURS := 16
const LIN := 1
const CHEN := 400 * 4 + 1
const ZHAO := 250 * 4 + 1
const MINGZHU := 250 * 4 + 3
const ZHOU := 450 * 4 + 1
const SUN := 345 * 4 + 2
const FAMILIES := [
	{"name":"林家", "household":0, "person":LIN, "names":["林致远", "林阿婆", "小安"], "ids":[LIN, 2, 3]},
	{"name":"陈家", "household":400, "person":CHEN, "names":["陈铁生"], "ids":[CHEN]},
	{"name":"赵家", "household":250, "person":ZHAO, "names":["赵建国", "赵明珠"], "ids":[ZHAO, MINGZHU]},
	{"name":"周家", "household":450, "person":ZHOU, "names":["周婉清"], "ids":[ZHOU]},
	{"name":"孙家", "household":345, "person":SUN, "names":["孙师傅"], "ids":[SUN]}
]

static func zone_bonus(plot_id: int, kind: int) -> int:
	match ZONES[plot_id % 6]:
		Zone.CENTRAL:
			if kind in [1, 2, 4, 5]:
				return 115
		Zone.TRANSIT:
			if kind in [2, 3, 5]:
				return 120
		Zone.HILLSIDE:
			if kind in [6, 7, 8]:
				return 115
			if kind in [1, 5]:
				return 90
	return 100

static func climate(day: int, difficulty: int) -> Dictionary:
	var i := (day - 1) % 14
	return {"act":1 if i < 4 else (2 if i < 9 else 3), "weather":WEATHER[i],
		"temp":TEMP[i] - (3 if difficulty == Difficulty.HARD else 0), "slow":SLOW[i]}

static func flight(day: int) -> bool:
	return day % 2 == 1 and (day - 1) % 14 < 10

static func plot(kind: int, remaining := 0) -> Dictionary:
	return {"kind":kind, "remaining":remaining, "enabled":kind != 0, "target":STAFF[kind],
		"staff":0, "parts_mode":false, "progress":0, "build_minutes":0}

static func project() -> Dictionary:
	return {"target":0, "staff":0, "graduates":0, "hours":0, "progress":0,
		"materials":0, "parts":0, "stage":0, "complete":false}
