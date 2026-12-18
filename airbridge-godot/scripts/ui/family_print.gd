extends Control
## A two-pass linocut on a 672 × 264 plate. The family determines the composition,
## the documented outcome selects a different cut and ink.
var family := 0
var resolved := false
var dye := Color("1c3746")
var dark := Color("102633")
var shade := Color("325766")
var haze := Color("659299")
var light := Color("bad0bd")
const IVORY := Color("f8e1b2")
const OCHRE := Color("f7aa46")
const BRICK := Color("bb4934")
const EMBER := Color("e4793d")
const GLASS := Color("fff2c6")
var grain := RandomNumberGenerator.new()

func _rect(x:float,y:float,w:float,h:float,c:Color) -> void:
	draw_rect(Rect2(x,y,w,h),c)

func _circle(x:float,y:float,r:float,c:Color) -> void:
	draw_circle(Vector2(x,y),r,c,true,-1,true)

func _stroke(x:float,y:float,x2:float,y2:float,c:Color,w:=1.6) -> void:
	draw_line(Vector2(x,y),Vector2(x2,y2),c,w,true)

func _cut(c:Color,p:Array) -> void:
	var vertices:=PackedVector2Array()
	for i in range(0,p.size(),2):
		vertices.append(Vector2(p[i],p[i+1]))
	draw_colored_polygon(vertices,c)

func _draw() -> void:
	grain.seed=229+family
	if resolved:
		dark=Color("132d35")
		dye=Color("214548")
		shade=Color("5d7264")
		haze=Color("c7854d")
		light=Color("f4b955")
	_valley()
	match family:
		0: _yard()
		1: _canteen()
		2: _study()
		3: _clinic()
		4: _railway()
	# Etched diagonal lines and uneven hits of ink, generated only on redraw.
	for i in 1040:
		var x:=grain.randf_range(4,668)
		var y:=grain.randf_range(4,260)
		_rect(x,y,grain.randf_range(.7,3.2),1,Color(IVORY,.19) if i%3 else Color(dark,.32))
	if not resolved:
		for i in 112:
			var x:=grain.randf_range(14,666)
			var y:=grain.randf_range(5,239)
			if family in [3,4]:
				_circle(x,y,grain.randf_range(.8,2.8),Color(GLASS,.86))
			else:
				_stroke(x,y,x-6,y+grain.randf_range(8,20),Color(light,.47),1)
	draw_rect(Rect2(1,1,670,262),dark,false,3)
	draw_rect(Rect2(6,6,660,252),Color(IVORY,.52),false,1)

func _valley() -> void:
	_rect(0,0,672,264,light)
	var sun_x:float=352 if family==1 else 447
	_circle(sun_x,66,61,IVORY if resolved else Color("d3d7bb"))
	for i in range(28):
		var x:=grain.randf_range(0,550)
		_rect(x,grain.randf_range(5,103),grain.randf_range(17,119),1.1,Color(GLASS,.59))
	_cut(haze,[0,60,58,23,112,80,145,54,218,107,255,95,327,127,427,70,454,83,541,15,564,41,599,23,672,66,672,178,0,178])
	_cut(light,[541,15,511,66,528,55,525,74,552,40,564,53,582,40,564,41])
	_cut(light,[58,23,36,62,56,48,97,82])
	for i in 37:
		var x:=grain.randf_range(0,657)
		var y:=68+58*sin(x*PI/672)+grain.randf_range(-15,15)
		_cut(shade,[x,y,x+7,y-26,x+14,y])
	_cut(shade,[0,56,125,88,224,137,373,146,504,90,605,75,672,52,672,200,0,200])
	for i in 16:
		var x:=float(i*43)
		var y:=100.+49.*sin(x*PI/672.)+float(i%3)*7.7
		_rect(x,y,41.,76,dye)
		_cut(dark,[x-2,y,x+9,y-8,x+30,y-8,x+43,y])
		_rect(x+26,y-16,5,10,dark)
		for row in 3:
			for col in 4:
				var glow:=grain.randf() < (.69 if resolved else .36)
				_rect(x+4+9*col,y+6+14*row,4,7,OCHRE if glow else shade)
	_rect(0,198,672,66,dark)
	for i in 88:
		_rect(grain.randf_range(0,622),grain.randf_range(201,261),grain.randf_range(7,48),grain.randf_range(.9,2.7),shade if i%6 else haze)

func _lamp(x:float,y:float) -> void:
	_rect(x-2,y,4,218-y,dark)
	_stroke(x,y+22,x-25,y+2,dark,3)
	_stroke(x,y,x-33,y,dark,5)
	_stroke(x-33,y,x-33,y+15,dark,3)
	_circle(x-33,y+21,18,Color(OCHRE,.23))
	_circle(x-33,y+21,8,GLASS)
	_cut(dark,[x-47,y+20,x-37,y+11,x-29,y+11,x-19,y+20])
	_stroke(x-43,y+20,x-39,y+31,dark,2)
	_stroke(x-23,y+20,x-27,y+31,dark,2)
	_rect(x-40,y+30,14,3,dark)

func _canteen() -> void:
	# Brick oven hall, stamped tin awning, shutters and the one bright gap.
	_cut(dark,[0,0,283,0,283,185,0,232])
	_rect(0,0,267,214,dye)
	for i in 19:
		for j in 8:
			var x:=j*34+(i%2)*16-13
			if x+32<270:
				_rect(x,12*i,32,10,shade if (i*7+j)%5 else haze)
	_rect(0,185,270,35,dark)
	_rect(0,188,268,3,shade)
	_rect(26,60,216,152,dark)
	if resolved:
		_rect(32,66,204,139,OCHRE)
		_rect(44,74,170,125,IVORY)
		for j in 4:
			_rect(42+53*j,81,6,87,EMBER)
		for j in 2:
			for i in 5:
				_circle(60+34*i,117+28*j,10,EMBER)
				_rect(57+34*i,110+28*j,10,5,OCHRE)
			_rect(40,121+28*j,184,5,BRICK)
		_rect(32,161,204,45,BRICK)
		_rect(24,156,216,8,GLASS)
		_cut(Color(OCHRE,.38),[28,205,233,205,349,264,120,264])
	else:
		_rect(33,68,202,137,shade)
		for j in 12:
			var yy:=80+10*j
			_rect(34,yy,201,4,dye)
			_rect(34,yy+4,201,1,haze)
			_stroke(43+j*9,yy+6,68+j*9,yy+6,haze,1)
		_rect(33,201,202,7,dark)
		_rect(33,208,202,3,OCHRE)
		_rect(111,197,35,4,light)
	for j in 13:
		var x:=21+18*j
		var cloth:=BRICK if j%2==0 else IVORY
		_cut(cloth,[x,48,x+18,48,x+9,73,x-9,73])
		_rect(x-9,73,18,10,cloth.darkened(.16))
		_circle(x,81,9,cloth.darkened(.16))
	_rect(19,44,237,5,dark)
	_rect(54,9,123,30,dark)
	_rect(57,12,117,24,BRICK)
	_stroke(75,24,159,24,IVORY,2)
	for i in 6:
		for sign_y in [-1,1]:
			_cut(IVORY,[88+10*i,24,81+10*i,24+7*sign_y,87+10*i,24+7*sign_y,94+10*i,24])
	_circle(216,28,21,dark)
	_circle(216,28,17,IVORY)
	_stroke(216,28,216,14,dark,2)
	_stroke(216,28,209,36,dark,3)
	_circle(216,28,2,BRICK)
	_lamp(646,38)
	# Worker in profile. The enamel bowl is empty when the gate has closed.
	_cut(dark,[464,95,526,108,540,131,585,153,642,264,388,264,411,173,437,147])
	_cut(IVORY,[451,68,507,70,513,115,478,146,449,136,437,130,435,116,438,108,423,101,444,79])
	_cut(haze,[447,75,499,77,485,102,463,115,458,130,445,124,438,110,448,110,440,103])
	_cut(dye,[440,82,462,77,450,87])
	_cut(dark,[467,69,515,65,520,106,489,116,481,90,470,90])
	_circle(479,93,10,IVORY)
	_circle(481,94,6,haze)
	_cut(dark,[397,60,422,52,445,33,497,29,532,43,543,64,528,72,444,81,399,67])
	_cut(shade,[418,54,459,35,495,33,524,43,535,59,477,59])
	_cut(dye,[463,37,508,43,535,59,502,55])
	_cut(haze,[402,61,477,64,506,61,441,71])
	_circle(455,56,5,OCHRE)
	_cut(BRICK,[439,126,469,123,528,101,542,117,521,150,449,157,427,143])
	_cut(EMBER,[441,135,473,132,524,112,485,137,457,143])
	_cut(shade,[429,170,532,126,572,154,607,242,504,258,470,224,488,170,456,203])
	_cut(dye,[518,169,530,145,564,165,588,232,517,246,476,204])
	_cut(dark,[418,164,450,175,490,154,458,190,487,196,423,239])
	for i in 9:
		_stroke(533+i*4,165+i*4,547+i*4,195+i*5,haze,1)
	_cut(dark,[295,204,319,188,345,194,392,212,432,212,421,249,374,241,319,227])
	_cut(IVORY,[282,175,379,175,369,201,352,213,312,213,294,201])
	_rect(284,178,94,5,dye)
	_rect(288,184,86,3,BRICK)
	_cut(haze,[370,187,349,189,331,209,349,211,364,201])
	_rect(281,172,99,5,GLASS)
	_rect(285,174,90,2,dark)
	if resolved:
		_cut(OCHRE,[286,171,304,164,323,166,335,161,365,165,377,171])
		_steam(329,158)
	_cut(dark,[396,215,456,220,539,184,582,208,578,250,518,264,387,264])
	_cut(shade,[398,219,479,228,555,208,527,248,393,250])
	_cut(IVORY,[351,206,373,203,392,217,376,246,345,232,329,217,358,221])
	_cut(BRICK,[371,200,413,208,399,259,355,244])
	for i in 4:
		_stroke(376+i*8,209,365+i*8,244,EMBER,2)

func _steam(x:float,y:float) -> void:
	for i in 3:
		for k in 17:
			var z:=x+19*i-19
			_stroke(z+5*sin(k*.4+i),y-k*3,z+5*sin((k+1)*.4+i),y-k*3-3,Color(IVORY,.89-k*.04),3.3)

func _wheel(x:float,y:float,r:float) -> void:
	_circle(x,y,r,dark)
	_circle(x,y,r*.77,haze)
	_circle(x,y,r*.63,dye)
	for i in 8:
		var phi:=TAU*i/8
		_stroke(x,y,x+r*.69*cos(phi),y+r*.69*sin(phi),light,2)
	_circle(x,y,r*.22,IVORY)

func _yard() -> void:
	# Red-cab truck with canvas lacing and an empty or occupied swing.
	_lamp(406,61)
	_rect(24,100,201,90,dark)
	_cut(shade,[27,93,41,77,204,77,221,97,221,155,27,155])
	_rect(27,155,193,18,haze)
	for i in 6:
		var x:=31+30*i
		_stroke(x,153,x+14,168,light,2)
		_stroke(x+14,168,x+28,153,light,2)
		_stroke(x,94,x+2,153,dye,3)
		_stroke(x,94,x+8,82,light,1.3)
	_cut(BRICK,[225,99,288,99,301,139,343,146,346,196,225,196])
	_rect(222,95,68,7,dark)
	_cut(IVORY if resolved else light,[235,106,282,106,291,138,235,138])
	_rect(260,106,5,34,dark)
	_rect(233,151,17,4,IVORY)
	_rect(31,182,314,13,dark)
	_rect(338,150,8,16,GLASS)
	if resolved: _cut(Color(IVORY,.31),[346,151,420,142,420,209,346,166])
	_wheel(91,195,30)
	_wheel(286,195,30)
	_stroke(429,228,472,46,dark,11)
	_stroke(530,226,472,46,dye,8)
	_stroke(651,224,606,46,dark,11)
	_stroke(446,56,633,56,BRICK,11)
	for x in [512,571]: _stroke(x,61,x+3,170,dark,3)
	_rect(506,168,77,9,EMBER)
	_rect(506,177,77,4,dark)
	if resolved:
		_circle(545,109,18,dark)
		_circle(540,111,13,IVORY)
		_circle(545,88,6,IVORY)
		_rect(526,98,35,7,BRICK)
		_cut(BRICK,[524,128,553,123,567,167,522,167])
		_stroke(527,134,514,128,BRICK,10)
		_stroke(554,134,570,129,BRICK,10)
		_stroke(533,171,514,190,dye,9)
		_stroke(551,171,539,198,dye,9)
	else:
		_circle(551,215,15,BRICK)
		_rect(538,211,26,8,IVORY)

func _study() -> void:
	# Bridge beyond the sill. In the foreground a textbook or a sealed certificate.
	for span in 2:
		draw_set_transform(Vector2(0,0) if span==0 else Vector2(672,0),0.,Vector2(1 if span==0 else -1,1))
		_rect(83,128,32,74,dye)
		_rect(76,128,46,13,dark)
		for i in 4:
			_rect(88,150+i*13,23,2,shade)
		_rect(0,117,105,13,dark)
		var n:=4 if resolved else 3
		for j in n:
			var x:=float(j*84)
			var y:=108.-10.*minf(j,2.)
			var yy:=108.-10.*minf(j+1,2.)
			_stroke(x,y-22,x+84,yy-22,BRICK,9)
			_stroke(x,122,x+84,122,dark,10)
			_stroke(x,122,x+42,(y+yy)*.5-22,BRICK,6)
			_stroke(x+42,(y+yy)*.5-22,x+84,122,BRICK,6)
		if not resolved:
			_stroke(252,123,306,184,dark,12)
			_stroke(252,66,281,132,BRICK,9)
	draw_set_transform(Vector2.ZERO)
	_cut(dark,[0,168,319,187,672,170,672,264,0,264])
	for i in 13:
		_stroke(469,151,469+grain.randf_range(-61,37),151+grain.randf_range(-90,26),OCHRE,2)
	_circle(469,151,9,GLASS)
	_cut(IVORY,[156,139,312,153,312,247,140,226])
	_cut(IVORY,[314,153,448,133,476,235,314,247])
	for i in 9:
		_stroke(173,155+i*7,293,167+i*7,shade,2)
		if i<4 or not resolved: _stroke(337,165+i*7,431,149+i*7,shade,2)
	if resolved:
		_circle(412,205,23,BRICK)
		_circle(412,205,18,IVORY)
		_circle(412,205,15,BRICK)
		for i in 4:
			_stroke(411,214-i*4,403,208-i*4,IVORY,2)
			_stroke(411,214-i*4,419,208-i*4,IVORY,2)
	else:
		for i in 3:
			_rect(473,150+i*30,117,27,EMBER)
			_rect(490,152+i*30,4,25,IVORY)
			_rect(568,152+i*30,4,25,IVORY)
		_stroke(175,225,262,143,BRICK,8)

func _clinic() -> void:
	# The outside bench and the single lit ward contrast the two care settings.
	_rect(261,85,367,135,dye)
	_rect(265,100,351,105,shade)
	_cut(BRICK,[247,87,307,29,584,29,643,87])
	_stroke(248,85,305,29,IVORY,6)
	_stroke(306,29,586,29,IVORY,6)
	_rect(401,100,78,120,dark)
	_rect(411,111,58,101,IVORY if resolved else shade)
	_rect(437,110,6,106,dark)
	for x in [282,515]:
		_rect(x,114,80,64,GLASS if resolved else haze)
		_rect(x+37,114,6,64,dye)
		_rect(x,141,80,6,dye)
		_rect(x-4,174,88,6,IVORY)
	_rect(404,27,72,68,IVORY)
	_rect(430,34,20,54,BRICK)
	_rect(413,51,54,20,BRICK)
	_lamp(233,46)
	_stroke(17,223,298,223,light,8)
	_stroke(74,227,74,250,dark,10)
	_stroke(258,227,258,250,dark,10)
	_stroke(40,182,273,182,dye,22)
	if not resolved:
		_circle(141,142,23,dye)
		_circle(151,145,15,IVORY)
		_cut(BRICK,[117,142,115,118,133,111,160,124,170,137])
		_cut(dye,[119,154,158,162,174,191,197,201,206,255,172,255,157,219,98,219])
		_cut(EMBER,[113,150,161,163,171,174,128,168,106,183])
	else:
		_cut(Color(OCHRE,.44),[414,211,470,211,552,264,407,264])
		_rect(474,199,156,7,IVORY)
		_cut(EMBER,[492,199,510,177,593,174,623,198])
		_circle(604,179,14,IVORY)
		for x in [505,602]:
			_stroke(x,201,x,225,light,4)
			_wheel(x,229,9)

func _railway() -> void:
	# Deep-cut tunnel, dappled pine boughs and a headlight in the dark.
	_circle(454,113,107,dye)
	_circle(454,113,91,haze)
	_rect(347,112,214,89,dye)
	_circle(454,113,78,dark)
	_rect(376,112,156,89,dark)
	for j in 15:
		var a:=PI*j/14.
		_stroke(454+79*cos(a),113-79*sin(a),454+98*cos(a),113-98*sin(a),dye,3)
	for j in 8:
		_stroke(402-j*32,180+j*11,494-j*15,180+j*11,haze,5)
	for edge in [0,1]:
		_stroke(439+edge*36,171,136+edge*175,264,IVORY,5)
	if resolved:
		for j in 2:
			_rect(356+35*j,113,84,66,BRICK)
			for k in 4:
				_rect(360+35*j+k*17,120,12,23,OCHRE)
		_rect(178,120,211,73,dye)
		_rect(272,88,98,74,dye)
		_rect(263,80,112,13,dark)
		_rect(286,97,68,26,OCHRE)
		_rect(313,95,6,32,dark)
		_rect(186,84,23,53,dark)
		_rect(179,81,37,10,dark)
		_steam(197,79)
		for j in 4:
			_wheel(202+j*48,192,21)
		_rect(138,172,244,9,BRICK)
		_circle(175,143,36,dark)
		_circle(165,136,15,OCHRE)
		_circle(165,136,10,GLASS)
		_cut(Color(IVORY,.62),[159,129,0,109,0,220,159,145])
	else:
		for j in range(9):
			var x:=370+j*16
			var y:=158+16*sin(j*2.)
			_cut(shade,[x,y,x+17,y-12,x+39,y+9,x+33,197,x+4,197])
			_stroke(x,y,x+16,y-12,light,3)
		_rect(27,115,247,81,BRICK)
		_rect(21,107,257,11,dark)
		_rect(30,121,238,48,IVORY)
		for i in 8:
			_rect(34+i*29,125,24,33,dye)
		for x in [72,221]: _wheel(x,198,16)
		_stroke(126,108,158,71,dark,4)
		_stroke(158,71,133,51,dark,4)
		_stroke(0,49,296,49,dark,3)

