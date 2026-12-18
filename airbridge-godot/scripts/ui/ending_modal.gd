extends "res://scripts/ui/ui_kit.gd"
## Keep the right side open to the portal and the departing locomotive.
var law_page:=0

func render() -> void:
	var s:S=game.state
	var win:=s.outcome=="win"
	var due:=0
	var served:=0
	var missed:=0
	for dinner in s.history:
		due+=dinner.city.alive
		served+=dinner.city.delivered
		missed+=dinner.city.window_missed
	var rate:=100.*served/maxi(1,due)
	var accent:=GOLD if win else RED
	box(68,56,782,788,Color("102430f5"),EDGE,6,true)
	line(91,56,736,2,accent)
	icon("seal",99,85,60,Color("ffe8b4"))
	txt("河谷纪事",174,76,244,59,36,PAPER,0,true)
	txt("第 %d 日    ·    %s" % [s.day,["标准调度","严苛寒冬","无尽沙盒"][s.difficulty]],177,132,332,31,16,MUTED)
	var heading:="列车驶进河谷" if win else ("灯火渐熄" if s.deaths>120 else "东岭依旧封闭")
	var line2:="胜利   /   东岭隧道已贯通" if win else ("失败   /   病亡超过 120 人" if s.deaths>120 else "失败   /   第 14 日未能贯通")
	txt(heading,428,83,391,46,28,accent,2,true).name="endingHeading"
	txt(line2,478,132,340,31,16,PAPER,2)
	box(99,180,720,101,TILE,EDGE)
	var figures:=[str(D.PEOPLE-s.deaths),str(s.deaths),"%.1f%%" % rate,str(missed)]
	for j in 4:
		var x:=99+j*180
		if j: line(x,201,1,58)
		txt(["存活人数","累计病亡","累计送达率","错窗人次"][j],x+5,192,170,30,16,MUTED,1)
		txt(figures[j],x+5,222,170,48,28,[PAPER,RED if s.deaths else MINT,MINT,GOLD][j],1,true)
	var arrivals:="累计送餐 %d 份    /    应送 %d 份" % [served,due]
	txt(arrivals,99,287,447,34,15,MUTED)
	txt("南钢桥%s    ·    东岭%s" % ["通车" if s.projects[0].complete else "未通","贯通" if s.projects[1].complete else "未通"],544,287,274,34,15,MUTED,2)
	line(99,329,720)
	_law_timeline(s)
	line(99,543,720)
	txt("五户人家",99,551,214,37,20,GOLD,0,true)
	txt("最近回访    /    结局时状态",426,551,393,37,15,MUTED,2)
	for i in 5:
		_family(s,i,592+i*31)
	line(99,760,720)
	btn("endingTitle","返回标题",99,777,156,46,game.to_title)
	btn("endingNew","再开一局",268,777,166,46,game.show_modes,"normal" if win else "gold",17)
	if win:
		btn("endingEndless","继续无尽经营",565,777,254,46,game.endless,"gold",18)
	else:
		txt("下一次，从第一顿晚饭重新开始。",455,777,364,46,17,PAPER,2)

func _law_timeline(s:S) -> void:
	var count:=s.law_log.size()
	var total:=maxi(1,ceili(count/8.))
	law_page=clampi(law_page,0,total-1)
	txt("颁令时间轴",99,340,189,39,20,GOLD,0,true)
	txt("共 %d 道" % count,287,340,150,39,16,MUTED)
	if total>1:
		btn("lawBack","上一页",569,342,83,34,_page.bind(-1),"normal",15).disabled=law_page==0
		txt("%d / %d" % [law_page+1,total],655,340,77,39,15,PAPER,1)
		btn("lawNext","下一页",735,342,84,34,_page.bind(1),"normal",15).disabled=law_page+1>=total
	if not count:
		txt("没有签发新法令。应急法典沿用了开局时的条文。",99,402,720,84,18,MUTED,1)
	for k in mini(8,count-law_page*8):
		var law:Dictionary=s.law_log[law_page*8+k]
		var x:=99+int(k>=4)*369
		var y:=389+35*(k%4)
		if k%4: line(x+5,y-19,1,34)
		box(x+1,y+12,9,9,GOLD,Color.TRANSPARENT,4)
		txt("%02d 日   %02d:%02d" % [law.day,law.hour,law.minute],x+20,y,112,33,15,MUTED)
		txt(D.LAWS[law.category][law.option],x+139,y,210,33,16,PAPER)

func _page(change:int) -> void:
	law_page+=change
	redraw()

func _family(s:S,i:int,y:int) -> void:
	var family:Dictionary=D.FAMILIES[i]
	var title:="暂无回访"
	var hue:=MUTED
	for ev in s.events:
		if ev.household_id==family.household:
			title="第 %d 日   ·   %s" % [ev.day,ev.title]
			hue=MINT if ev.resolved else GOLD
	var present:=0
	var sick:=0
	for j in 4:
		var condition:=s.health[family.household*4+j]
		if condition!=3: present+=1
		if condition in [1,2]: sick+=1
	var status:="存活 %d 人    ·    病中 %d 人" % [present,sick]
	txt(family.name,99,y,61,31,16,PAPER,0,true)
	txt(D.DISTRICTS[s.district[family.person]],161,y,67,31,15,MUTED)
	txt(title,235,y,335,31,16,hue)
	txt(status,572,y,247,31,16,RED if present<4 else PAPER,2)

