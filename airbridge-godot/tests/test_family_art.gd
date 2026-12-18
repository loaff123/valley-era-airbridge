extends SceneTree
## Recreate ten testimony cards using only legal player commands.
## This headless check validates the drawing callbacks, measured layouts and captions.
## The main E2E scene is responsible for GPU capture.
const Card=preload("res://scripts/ui/spotlight_card.gd")
const Plate=preload("res://scripts/ui/family_print.gd")
const D=preload("res://scripts/sim/sim_defs.gd")
const E=preload("res://scripts/sim/sim_engine.gd")
const S=preload("res://scripts/sim/sim_state.gd")
const Plan=preload("res://tests/strategy.gd")
var state:S
var event_index:=0
var errors:Array[String]=[]
var assertions:=0
var cards:Dictionary={}
var draws:=0

func _initialize() -> void:
	root.size=Vector2i(1600,900)
	root.content_scale_size=Vector2i(1600,900)
	_run.call_deferred()

func close_modal() -> void:
	pass

func hover_sound() -> void:
	pass

func _check(ok:bool,what:String) -> void:
	assertions+=1
	if not ok:
		errors.append(what)
		print("STORY FAIL ",what)

func _order(order:Dictionary) -> void:
	var result:=E.apply_command(state,order)
	_check(result.ok,str(order)+" "+result.reason)

func _law(category:int,option:int) -> void:
	_order({"type":"law","category":category,"option":option})

func _advance(n:int) -> void:
	for i in n: E.step_tick(state)

func _run() -> void:
	state=E.new_game()
	_law(D.Law.SENIOR,2)
	for d in 4:
		_order({"type":"build","plot":6*d+1,"kind":D.Building.NURSERY})
	_advance(60)
	await _inspect([D.LIN])

	state=E.new_game()
	for d in 4:
		_order({"type":"build","plot":6*d+2,"kind":D.Building.DEPOT})
	_law(D.Law.TRAM,1)
	_order({"type":"manifest","slots":[0,0,0,4,4]})
	_advance(36)
	_law(D.Law.SHIFT,1)
	_advance(36)
	_law(D.Law.MEAL,1)
	_advance(144)
	_law(D.Law.MEAL,2)
	_advance(144)
	await _inspect([D.CHEN])

	state=E.new_game(D.Difficulty.SANDBOX)
	_law(D.Law.TRAM,1)
	for d in 4:
		_order({"type":"enable","plot":d*6,"enabled":false})
	_advance(3*144+72)
	_law(D.Law.CARE,2)
	for i in [19,20,21]:
		_order({"type":"build","plot":i,"kind":D.Building.CLINIC})
	_advance(102)
	await _inspect([D.ZHOU,D.SUN])

	for education in [1,2]:
		state=E.new_game()
		for j in 13*144+72:
			if E.finished(state): break
			if state.minute==0:
				for order in Plan.orders(state.day,state.hour,education):
					_order(order)
			E.step_tick(state)
		await _inspect([D.MINGZHU,D.SUN])
	_check(cards.size()==10,"Expected every household outcome")
	var out:=FileAccess.open(ProjectSettings.globalize_path("res://../qa/airbridge-godot/m3_story.json").simplify_path(),FileAccess.WRITE)
	out.store_string(JSON.stringify({"ok":errors.is_empty(),"assertions":assertions,"errors":errors,"cards":cards,"draws":draws},"  ",false))
	out.close()
	print("M3 STORY branches=%d draws=%d assertions=%d failures=%d" % [cards.size(),draws,assertions,errors.size()])
	quit(int(not errors.is_empty()))

func _inspect(people:Array) -> void:
	for index in state.events.size():
		var ev:Dictionary=state.events[index]
		if ev.person_id not in people: continue
		var key:="%s_%d" % [ev.family,int(ev.resolved)]
		if cards.has(key): continue
		event_index=index
		var panel:=Card.new()
		panel.mount(self,root,Vector2.ZERO,Vector2(1600,900))
		panel.render()
		var plate:Plate
		var seal:=false
		for c in panel.get_children():
			if c is Plate: plate=c
			if c is Card.Art: seal=true
		_check(seal,key+" missing seal")
		_check(plate!=null,key+" missing plate")
		if not plate:
			panel.queue_free()
			continue
		var last:=draws
		plate.draw.connect(func():draws+=1)
		await process_frame
		await process_frame
		_check(draws>last,key+" missing draw")
		_check(D.FAMILIES[plate.family].household==ev.household_id and plate.resolved==ev.resolved,key+" wrong plate")
		_check(plate.size==Vector2(672,264),key+" plate dimensions")
		_check(panel.get_node("evtTitle").text==ev.title,key+" title")
		var caption:String=panel.get_node("evtEvidence").text
		_evidence(ev,caption)
		var check_area:=Rect2(440,94,720,712)
		var occupied:Array[Rect2]=[]
		for c:Control in panel.get_children():
			if not c.has_meta("allocation"): continue
			var offered:Vector2=c.get_meta("allocation")
			var need:=c.get_combined_minimum_size()
			_check(need.x<=offered.x+1 and need.y<=offered.y+1, "%s %s min %s > %s" % [key,c.text,need,offered])
			var area:=c.get_rect()
			_check(check_area.encloses(area),key+" bounds "+c.text)
			for prior in occupied:
				_check(not prior.intersects(area),key+" overlap "+c.text)
			occupied.append(area)
		cards[key]={"title":ev.title,"evidence":ev.evidence,"caption":caption,"day":ev.day,"resident":ev.person_id}
		print("STORY ",key," ",ev.title," ",caption)
		panel.queue_free()
		await process_frame

func _evidence(ev:Dictionary,caption:String) -> void:
	var f:Dictionary=ev.evidence
	match ev.person_id:
		D.LIN:
			_check(caption.contains("配送岗" if ev.resolved else "照看幼儿") and caption.contains("%04d" % f.child),ev.title)
		D.CHEN:
			var at:="%02d:%02d" % [floori(f.arrival/60.),int(f.arrival)%60]
			_check(caption.contains(at) and caption.contains("随班夜窗" if ev.resolved else "铁闸关闭"),ev.title)
			_check(f.missed_window==int(not ev.resolved) and ev.ate==int(ev.resolved),ev.title+" ledger")
		D.MINGZHU:
			_check(caption.contains("已结业" if f.graduate else "未结业") and caption.contains("%04d" % f.father),ev.title)
		D.ZHOU:
			_check(caption.contains("已入院" if f.admitted else "在家照护") and caption.contains("%04d" % f.patient),ev.title)
		D.SUN:
			_check(caption.contains("%d°C" % f.temperature) and caption.contains("贯通" if f.tunnel else "未通"),ev.title)

