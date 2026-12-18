extends "res://scripts/ui/ui_kit.gd"
var weather_open:=false
var pop:Panel
func render() -> void:
	var s:S=game.state
	var c:Dictionary=game.forecast.city
	box(10,8,1580,64,GLASS,EDGE,6,true).mouse_filter=MOUSE_FILTER_STOP
	icon("seal",23,17,46,Color("fff1be"))
	btn("weather","",74,12,163,56,_weather,"quiet")
	var heading:="第 %d 日  ·  第%s幕" if s.day<10 else "第%d日  ·  第%s幕"
	txt(heading%[s.day,["一","二","三"][s.climate.act-1]],83,12,151,28,17 if s.day<100 else 15,PAPER,0,true)
	icon({"晴朗":"sun","冷雨":"rain","山雾":"fog","霜冻":"snow","大暴雪":"snow"}[s.climate.weather],83,42,20,GOLD)
	txt("%s   %d°C   ▾"%[s.climate.weather,s.climate.temp],110,37,124,29,16,GOLD)
	line(242,20,1,40)
	var ill:=s.health.count(1)+s.health.count(2)
	icon("people",257,26,27,PAPER)
	txt("居民" if ill==0 else "病 %d"%ill,292,14,84,23,15,RED if ill else MUTED)
	txt(str(2400-s.deaths),292,34,78,33,21,PAPER,0,true)
	var stock:=s.stock()
	var last:Array=game.stock_delta(s.day-1)
	for i in 5:
		var x:=363+i*107
		var amount:=stock[i]
		var shade:=RED if amount<[1500,25,30,6,1][i] else (GOLD if amount<[3000,65,80,15,2][i] else PAPER)
		box(x,15,101,50,Color("19313e"),Color("294755"))
		icon(["food","coal","materials","medicine","parts"][i],x+8,27,25,GOLD if shade==PAPER else shade)
		txt(["口粮","烟煤","建材","医药","组件"][i],x+40,16,60,23,15,MUTED)
		txt(str(amount),x+39,34,61,27,18 if amount<100000 else 14,shade,0,true)
		var stock_tip:=btn("stock_"+str(i),"",x,15,101,50,game.open_panel.bind("manifest"),"quiet")
		stock_tip.add_theme_stylebox_override("hover",style(Color("f4b95010"),GOLD))
		stock_tip.tooltip_text=("昨日净变动  %+d\n"%last[i] if s.day>1 else "")+"下一班空投  +%d · 点击编辑舱单"%(s.manifest.count(i)*D.DROP[i])
	var caption:="今晚" if game.forecast.day==s.day else "明晚"
	var missed:int=c.window_missed
	var meal:=btn("forecast","",907,14,294,52,game.open_forecast,"normal")
	meal.add_theme_stylebox_override("normal",style(Color("342e26") if c.alive>c.delivered else Color("183a39"),Color("886a43") if c.alive>c.delivered else MINT))
	icon("meal",920,25,29,GOLD)
	txt(caption+" 19:00  ·  预计送达",959,15,220,23,15,GOLD)
	txt("%s / %s"%[game.number(c.delivered),game.number(c.alive)],959,34,165,32,21,PAPER,0,true)
	txt("错窗 %d"%missed if missed else "诊断 ›",1094,28,98,30,16,RED if missed else GOLD,2,true)
	txt("%02d:%02d"%[s.hour,s.minute],1209,9,97,34,23,PAPER,1,true)
	txt("快进中" if game.fast else ("运行中" if s.speed else "已暂停"),1209,40,97,23,14,MINT if s.speed or game.fast else GOLD,1)
	btn("pause","",1306,20,41,40,game.toggle_pause)
	icon("pause" if s.speed or game.fast else "play",1316,29,22,PAPER)
	for i in 3:
		var n:int=[1,3,8][i]
		btn("speed_"+str(n),str(n)+"×",1352+i*49,20,45,40,game.set_speed.bind(n),"selected" if n==s.speed and not game.fast else "quiet",17)
	line(1508,20,1,40)
	btn("menu","",1522,18,52,44,game.system.bind(0),"quiet")
	icon("menu",1534,26,28,PAPER)
	if weather_open:
		pop=box(68,78,406,158,GLASS,EDGE,6,true)
		pop.mouse_filter=MOUSE_FILTER_STOP
		txt("未来三日  /  航线预报",89,88,332,27,17,GOLD,0,true)
		btn("weather_close","×",424,84,34,34,_weather,"quiet",22)
		for i in 3:
			var n:int=s.day+1+i
			var climate:=D.climate(n,s.difficulty)
			var label:="12:00 空投" if D.flight(n) else ("暴雪停飞" if n%2 else "无航班")
			txt("第 %d 日     %s    %d°C"%[n,climate.weather,climate.temp],89,118+i*34,224,31,16)
			txt(label,317,118+i*34,132,31,16,RED if label=="暴雪停飞" else MINT,2)
func _weather() -> void:
	weather_open=not weather_open
	redraw()
	game.dock.redraw()

