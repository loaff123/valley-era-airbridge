extends "res://scripts/ui/ui_kit.gd"

const STOCK_KEYS=["food","coal","materials","medicine","parts"]
const STOCK_NAMES=["粮食","烟煤","建材","医药","组件"]

func render() -> void:
	var ledger:Dictionary=game.state.last_dinner
	var city:Dictionary=ledger.city
	var fraction:=float(city.delivered)/maxi(1,city.alive)
	var autosaved:bool=game.autosave_ok
	box(432,105,736,690,GLASS,EDGE,6,true)
	line(456,105,688,2,GOLD)
	icon("bell",459,128,36,GOLD)
	txt("第 %d 日晚间结算" % ledger.day,509,120,385,50,27,PAPER,0,true)
	txt("19:00   /   %s   %d°C" % [D.climate(ledger.day,game.state.difficulty).weather,ledger.temperature],899,128,240,34,17,MUTED,2)
	box(460,186,680,109,TILE,EDGE)
	txt("全城实收",480,198,238,28,16,MUTED)
	txt("%d / %d" % [city.delivered,city.alive],478,224,239,56,34,PAPER,0,true).name="dinnerDelivered"
	txt("送达率",736,198,105,28,16,MUTED,1)
	txt("%.1f%%" % (100.*fraction),727,230,123,44,24,MINT if fraction>=.95 else GOLD,1,true)
	txt("错窗",874,198,94,28,16,MUTED,1)
	txt("%d 人" % city.window_missed,867,230,108,44,23,RED if city.window_missed else MINT,1,true)
	txt("新发病",1001,198,110,28,16,MUTED,1)
	txt("%d 人" % city.new_cases,990,230,132,44,23,RED if city.new_cases else MINT,1,true)
	for i in [709,856,982]:
		line(i,209,1,64)
	txt("街区实收",460,305,214,38,17,GOLD,0,true)
	txt("送达 / 应送",720,305,114,38,15,MUTED,2)
	txt("错窗",843,305,77,38,15,MUTED,2)
	txt("供暖",931,305,92,38,15,MUTED,2)
	txt("新发病",1039,305,95,38,15,MUTED,2)
	for i in 4:
		var row:Dictionary=ledger.districts[i]
		var y:=345+39*i
		var rate:=float(row.delivered)/maxi(1,row.alive)
		line(460,y,680)
		txt(D.DISTRICTS[i],467,y+1,71,37,17,PAPER,0,true)
		bar(531,y+16,181,7,rate,MINT if rate>=.95 else GOLD)
		txt("%d / %d" % [row.delivered,row.alive],721,y+1,113,37,17,PAPER,2)
		txt(str(row.window_missed),843,y+1,77,37,17,RED if row.window_missed else MUTED,2)
		txt("%d%%" % row.heat_ratio,931,y+1,92,37,17,MINT if row.heat_ratio>=85 else RED,2)
		txt(str(row.new_cases),1039,y+1,95,37,17,RED if row.new_cases else MUTED,2)
	line(460,501,680)
	txt("库存净变动",460,509,187,36,17,GOLD,0,true)
	txt("平均供暖 %d%%     ·     今晚病亡 %d 人" % [city.heat_ratio,city.deaths],692,509,444,36,16,RED if city.deaths else MUTED,2)
	var net:Array=game.stock_delta(ledger.day)
	for i in 5:
		var x:=460+i*138
		box(x,550,128,61,TILE,Color.TRANSPARENT)
		icon(STOCK_KEYS[i],x+12,568,24,GOLD)
		txt(STOCK_NAMES[i],x+46,553,76,25,14,MUTED)
		txt("%+d" % net[i] if net[i] else "0",x+45,576,80,31,19,MINT if net[i]>0 else (RED if net[i]<0 else PAPER),0,true)
	var reports:PackedStringArray=[]
	for ev in game.state.events:
		if ev.day==ledger.day and ev.hour==19 and ev.minute==0 and not reports.has(ev.family):
			reports.append(ev.family)
	var news:="本次结算暂无新回访" if reports.is_empty() else "新回访    " + "、".join(reports)
	box(460,626,680,51,Color("293536"),Color("534d36"))
	icon("people",477,639,25,GOLD)
	txt(news,515,633,439,35,16,GOLD if reports.size() else MUTED)
	txt("已自动存档" if autosaved else "自动存档失败",967,633,153,35,16,MINT if autosaved else RED,2,true)
	line(460,701,680)
	btn("dinnerDetail","查看详细诊断",460,720,211,50,_detail)
	btn("dinnerContinue","继续下一日    [Space]",853,720,287,50,game.resume,"gold",18)

func _detail() -> void:
	game.close_modal()
	game.review=true
	game.open_panel("diagnose")

