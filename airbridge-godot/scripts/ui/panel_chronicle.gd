extends "res://scripts/ui/ui_kit.gd"
## Paged daybook stays bounded even after the campaign has gone endless.
const PER_PAGE := 4
const TOPICS := ["配送与育儿","返程与领餐","复课与工程","陪护与诊疗","电车与救援"]
var families := false
var page := 0

func snapshot() -> Dictionary:
	return {"families":families, "page":page}

func restore(data: Dictionary) -> void:
	families = bool(data.get("families",false))
	page = maxi(0,int(data.get("page",0)))

func _switch(section: bool) -> void:
	families = section
	game.redraw()

func _turn(direction: int) -> void:
	page += direction
	game.redraw()

func render() -> void:
	btn("chron_days","每日调度纪要",16,4,193,36,_switch.bind(false),"normal" if families else "selected")
	btn("chron_families","重点家庭回访录",217,4,193,36,_switch.bind(true),"selected" if families else "normal")
	if families:
		_families(game.state)
	else:
		_days(game.state)

func _days(s: S) -> void:
	var pages := ceili(s.day/float(PER_PAGE))
	page = clampi(page,0,pages-1)
	icon("chronicle",16,57,23,GOLD)
	txt("已结算 %d 晚" % s.history.size(),48,52,189,32,17,GOLD,0,true)
	txt("全城共签署 %d 道法令" % s.law_log.size(),237,52,173,32,15,MUTED,2)
	var latest := s.day-page*PER_PAGE
	# Each row may have zero to four orders, including changes after dinner.
	var entries := {}
	for order in s.law_log:
		if order.day > latest or order.day <= latest-PER_PAGE:
			continue
		if not entries.has(order.day):
			entries[order.day] = []
		entries[order.day].append(order)
	for i in PER_PAGE:
		var day := latest-i
		if day < 1:
			break
		var settled := day <= s.history.size()
		var ledger: Dictionary = s.history[day-1] if settled else game.forecast
		_day_row(day,ledger,settled,entries.get(day,[]),96+132*i)
	if s.day == 1 and s.history.is_empty():
		line(34,279,2,120,EDGE)
		for i in 3:
			var when: String = ["07:00","12:00","19:00"][i]
			var note: String = ["白班开工，安排照护与送餐","首班空投抵达，提前调整舱单","清点送达、供暖与病亡，写入首份纪要"][i]
			var past: bool = s.hour >= [7,12,19][i]
			box(29,273+i*56,12,12,GOLD if past else INK,GOLD if past else MUTED,6)
			txt(when,57,264+i*56,59,30,16,GOLD if past else MUTED,0,true)
			txt(note,116,264+i*56,294,30,15,PAPER)
	txt("每天 19:00 入账，法令按实际签署时刻列出。",16,622,394,24,14,MUTED,1)
	btn("chron_newer","较新日期",16,654,112,37,_turn.bind(-1)).disabled = page == 0
	txt("%d / %d" % [page+1,pages],128,654,170,37,16,PAPER,1,true)
	btn("chron_older","较早日期",298,654,112,37,_turn.bind(1)).disabled = page+1 >= pages

func _day_row(day: int, ledger: Dictionary, settled: bool, orders: Array, y: int) -> void:
	var climate := D.climate(day,game.state.difficulty)
	var city: Dictionary = ledger.city
	var pct: float = 100.0*city.delivered/maxi(1,city.alive)
	var rate := "%.1f%%" % pct if city.alive else "—"
	var heading := "第 %d 日" % day
	var tone := MINT if settled else GOLD
	box(16,y,394,123,TILE,EDGE)
	line(17,y+6,3,111,tone)
	txt(heading,30,y+5,118,28,18,PAPER,0,true)
	txt("%s  %d°C" % [climate.weather,climate.temp],157,y+5,116,28,16,MUTED)
	txt("已结算" if settled else "预计",289,y+5,106,28,15,tone,2,true)
	txt("送达 %d / %d   ·   %s" % [city.delivered,city.alive,rate],30,y+35,256,27,16,PAPER)
	txt("病亡 %d 人" % city.deaths,286,y+35,109,27,15,RED if city.deaths else MUTED,2)
	line(30,y+65,366,1)
	if orders.is_empty():
		txt("当日未签署新法令",30,y+73,366,34,15,MUTED)
	for i in orders.size():
		var order: Dictionary = orders[i]
		txt("%02d:%02d  %s" % [order.hour,order.minute,D.LAWS[order.category][order.option]],
			27+(i%2)*187,y+70+(i>>1)*24,184,23,15,GOLD)

func _families(s: S) -> void:
	icon("bell",16,58,21,GOLD)
	txt("%d 份回访记录  ·  点击标题重读" % s.events.size(),46,52,355,32,16,MUTED)
	for i in D.FAMILIES.size():
		var family: Dictionary = D.FAMILIES[i]
		var person: int = family.person
		var district: int = s.district[person]
		var y := 94+120*i
		box(16,y,394,112,TILE,EDGE)
		txt(family.name+"  ·  "+D.DISTRICTS[district],29,y+5,148,30,18,PAPER,0,true)
		txt("、".join(family.names),180,y+6,216,29,15,MUTED,2)
		var count := 0
		for index in s.events.size():
			var event: Dictionary = s.events[index]
			if event.household_id != family.household:
				continue
			var top := y+39+count*35
			var tone := MINT if event.resolved else GOLD
			btn("chron_event_%d" % index,"",27,top,372,31,game.show_event.bind(index),"quiet")
			line(29,top+5,3,21,tone)
			txt("第 %d 日" % event.day,40,top,74,31,14,MUTED)
			txt(event.title,114,top,207,31,16,PAPER,0,true)
			txt("化解  →" if event.resolved else "困境  →",321,top,69,31,15,tone,2)
			count += 1
		if count == 0:
			line(29,y+42,365,1)
			txt(TOPICS[i],30,y+52,195,43,15,MUTED)
			txt("暂无回访",236,y+52,158,43,15,MUTED,2)
		elif count == 1:
			txt(TOPICS[i],39,y+74,351,30,14,MUTED)
