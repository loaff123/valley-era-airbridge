extends Control
## 24-unit enamel pictograms. The roundel is drawn from the same geometry at all sizes.
var key:String
var ink:Color
func stroke(coords:Array,weight:=1.65) -> void:
	var points:=PackedVector2Array()
	for i in range(0,coords.size(),2): points.append(Vector2(coords[i],coords[i+1]))
	draw_polyline(points,ink,weight,true)
func ring(x:float,y:float,r:float,w:=1.6) -> void:
	draw_arc(Vector2(x,y),r,0.,TAU,48,ink,w,true)
func wheat(x:float,y:float,flip:float) -> void:
	draw_line(Vector2(x,y),Vector2(x+3*flip,y-13),ink,1.3,true)
	for i in 4:
		var p:=Vector2(x+flip*.68*i,y-3*i)
		for a in [-1,1]:
			var d:=Vector2(a*2.8,-3.5)
			draw_colored_polygon(PackedVector2Array([p,p+d*.25+Vector2(a*1.2,0),p+d,p+d*.4+Vector2(0,-.86)]),ink)
func seal() -> void:
	draw_circle(Vector2(12,12),11.9,Color("ad392b"),true,-1,true)
	draw_circle(Vector2(12,12),10.8,Color("ca4834"),true,-1,true)
	ring(12,12,11.46,.42)
	ring(12,12,10.52,.17)
	draw_circle(Vector2(12,7.7),2.33,ink,true,-1,true)
	stroke([4.5,11,8.4,7.1,11,10.3,15.5,7.6,19.6,11],.55)
	stroke([5,13.9,19,13.9,16.8,11.2,7.2,11.2,5,13.9],.55)
	stroke([6.7,13.8,9,11.3,11.8,13.8,14.5,11.3,17.3,13.8],.42)
	for side in [-1,1]:
		stroke([12+side*3.8,13.9,12+side*3.8,15.8],.8)
		for i in 7:
			var angle:=i*.224+.18
			var p:=Vector2(12+side*8.35*sin(angle),12+8.35*cos(angle))
			var axis:=Vector2(side*cos(angle),-sin(angle))
			var n:=Vector2(side*sin(angle),cos(angle))
			for j in [-1,1]:
				var d:Vector2=axis*1.82+n*j*1.03
				draw_colored_polygon(PackedVector2Array([p,p+d*.49+n*.38,p+d,p+d*.49-n*.38]),ink)
	for k in 3: stroke([8.5+k,15.6+k*1.18,15.5-k,15.6+k*1.18],.4)
func _draw() -> void:
	draw_set_transform(Vector2.ZERO,0.,size/24.)
	match key:
		"seal": seal()
		"food":
			wheat(7,20,1)
			wheat(16,20,-1)
		"coal":
			stroke([2,15,6,6,15,3,22,12,18,19,8,21,2,15,11,13,15,3])
			stroke([11,13,18,19])
		"materials":
			stroke([2,9,16,3,22,6,22,15,8,21,2,18,2,9,8,12,22,6])
			stroke([8,12,8,21])
			stroke([2,13,8,16,22,10])
		"medicine":
			stroke([9,3,15,3,15,9,21,9,21,15,15,15,15,21,9,21,9,15,3,15,3,9,9,9,9,3])
		"parts","settings":
			ring(12,12,7.7)
			ring(12,12,3.)
			for i in 8:
				var arm:=Vector2.from_angle(i*PI/4)
				draw_line(Vector2(12,12)+arm*7.6,Vector2(12,12)+arm*10.8,ink,2.7,true)
		"people","roster":
			ring(10,7,3.7)
			stroke([2,21,3,16,7,13,13,13,17,16,18,21])
			stroke([16,4,19,5,20,8,17,11])
			stroke([18,13,21,15,22,20])
		"clock","help","reset":
			ring(12,12,9.5)
			if key=="help":
				stroke([8,9,9,6,13,6,15,8,15,10,12,13,12,14])
				draw_circle(Vector2(12,17),1.,ink)
			elif key=="reset":
				ring(12,12,4)
				stroke([12,1,12,6])
				stroke([12,18,12,23])
				stroke([1,12,6,12])
				stroke([18,12,23,12])
			else: stroke([12,5,12,12,17,15])
		"build":
			stroke([3,7,9,2,14,3,22,11,18,15,11,8,6,7,3,7])
			stroke([12,9,2,19,5,22,15,12])
		"law":
			stroke([6,16,6,14,10,12,9,6,10,3,14,3,15,6,14,12,18,14,18,16])
			stroke([3,20,3,16,21,16,21,20,3,20])
		"manifest":
			stroke([2,10,3,7,7,3,12,2,17,3,21,7,22,10,2,10,9,17,15,17,22,10])
			stroke([8,10,10,17,10,22,15,22,15,17,17,10])
			stroke([7,10,8,6,12,2,16,6,17,10])
		"projects":
			stroke([1,16,23,16])
			stroke([2,15,7,7,17,7,22,15])
			stroke([6,21,6,9,12,16,18,9,18,21])
		"diagnose":
			ring(10,10,7.8)
			stroke([16,16,22,22],2.6)
			stroke([4,11,7,11,9,7,11,13,13,10,16,10],1.3)
		"chronicle":
			stroke([2,4,8,4,12,6,16,4,22,4,22,19,16,19,12,21,8,19,2,19,2,4])
			stroke([12,6,12,21])
		"bell":
			stroke([3,18,6,14,6,9,8,5,12,3,16,5,18,9,18,14,21,18,3,18])
			stroke([10,20,12,22,14,20])
		"heat":
			for i in [5,12,19]: stroke([i,21,i-2,17,i-2,14,i+2,10,i+2,7,i,3])
		"sun":
			ring(12,12,5.)
			for i in 8:
				var d:=Vector2.from_angle(i*PI/4)
				draw_line(Vector2(12,12)+d*7.5,Vector2(12,12)+d*11,ink,1.7,true)
		"rain","fog","snow":
			stroke([6,14,3,13,2,10,4,7,7,7,9,4,13,3,16,5,17,8,20,8,22,11,20,14,6,14])
			if key=="fog":
				stroke([3,18,21,18])
				stroke([6,21,18,21])
			else:
				for x in [7,13,19]:
					stroke([x,17,x-2,21])
					if key=="snow": stroke([x-3,18,x+1,20])
		"close":
			stroke([5,5,19,19])
			stroke([5,19,19,5])
		"arrow": stroke([4,12,20,12,14,6,20,12,14,18])
		"fast":
			for x in [3,12]: draw_colored_polygon(PackedVector2Array([Vector2(x,5),Vector2(x+9,12),Vector2(x,19)]),ink)
		"pause":
			for x in [5,14]: draw_rect(Rect2(x,4,5,16),ink)
		"play": draw_colored_polygon(PackedVector2Array([Vector2(6,3),Vector2(20,12),Vector2(6,21)]),ink)
		"menu":
			for y in [5,12,19]: stroke([3,y,21,y])
		"meal":
			stroke([2,11,22,11,20,16,16,19,8,19,4,16,2,11])
			stroke([7,21,17,21])
			for x in [7,12,17]: stroke([x,8,x+1,6,x-1,4,x,2],1.3)
		_: ring(12,12,8)
