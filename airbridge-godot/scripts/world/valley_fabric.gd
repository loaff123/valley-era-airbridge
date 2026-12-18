extends Node3D
## Basin, stepped quays, street grid, hillside housing, poles and wires.
const Ground = preload("res://assets/shaders/ground_weather.gdshader")
const Stone = preload("res://assets/shaders/masonry.gdshader")
const Water = preload("res://assets/shaders/river_water.gdshader")
var rng:=RandomNumberGenerator.new()
var terrain:=FastNoiseLite.new()
var batches:Dictionary={}
var cubes:Dictionary={}
var materials:Dictionary={}
var world
var street:ShaderMaterial
var walk:ShaderMaterial
var wall_brick:ShaderMaterial
var rock:ShaderMaterial
var cap:ShaderMaterial
var iron:StandardMaterial3D
var wood:StandardMaterial3D
var stripe:StandardMaterial3D

func paint(hex:String,metal:=0.,rough:=.83) -> StandardMaterial3D:
	if not materials.has(hex):
		var m:=StandardMaterial3D.new()
		m.albedo_color=Color(hex)
		m.metallic=metal
		m.roughness=rough
		materials[hex]=m
	return materials[hex]

func wall(hex:String,kind:=2) -> ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=Stone
	m.set_shader_parameter("color",Color(hex))
	m.set_shader_parameter("kind",kind)
	return m

func paving(k:int) -> ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=Ground
	m.set_shader_parameter("paving",k)
	return m

func batch(mesh:Mesh, tr:Transform3D) -> void:
	if not batches.has(mesh):
		batches[mesh]=[]
	batches[mesh].append(tr)

func box(pos:Vector3,size:Vector3,mat:Material,rotation:=0.) -> void:
	if not cubes.has(mat):
		var mesh:=BoxMesh.new()
		mesh.material=mat
		cubes[mat]=mesh
	batch(cubes[mat],Transform3D(Basis(Vector3.UP,rotation).scaled_local(size),pos))

func wire(p:Vector3,q:Vector3,thick:=.032) -> void:
	if not cubes.has(iron): box(Vector3(0,-6,0),Vector3.ONE,iron)
	var basis:=Basis.looking_at(q-p).scaled_local(Vector3(thick,thick,p.distance_to(q)))
	batch(cubes[iron],Transform3D(basis,(p+q)*.5))

func flush() -> void:
	for mesh:Mesh in batches:
		var list:Array=batches[mesh]
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=mesh
		mm.instance_count=list.size()
		for i in list.size():
			mm.set_instance_transform(i,list[i])
		var node:=MultiMeshInstance3D.new()
		node.multimesh=mm
		add_child(node)
	batches.clear()

func height(x:float,z:float) -> float:
	var a:=absf(x)
	var b:=absf(z)
	var f:=terrain.get_noise_2d(x,z)
	var g:=terrain.get_noise_2d(x*.47+235.,z*.42)
	var side:=smoothstep(94.,184.,a+f*12)
	var end:=smoothstep(96.,154.,b+f*11)*smoothstep(14.,85.,a)
	var mass:=maxf(side,end)
	var peaks:=maxf(0.,mass*(58.+42.*g+23.*f+15.*terrain.get_noise_2d(x*3,z*3)))
	var rim:=smoothstep(155.,248.,maxf(a,b))*smoothstep(0.,54.,a)*(42.+52.*g)
	var portal:=smoothstep(74.,86.,-z)*(1.-smoothstep(6.,26.,absf(x-55.)))
	var terrace:=smoothstep(91.,122.,a)*6.
	var h:=peaks+rim+portal*(21.+10.*f)+terrace+.03
	# A lined cutting continues beneath the portal; keep the track clear.
	if z< -71. and z> -99. and absf(x-55.)<5.2:
		h=-1.
	return h

func land(side:int) -> void:
	var builder:=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx:=132
	var nz:=258
	for j in nz:
		for i in nx:
			var x:float=side*(21.+i*2.15)
			var z:float=(j-129)*2.15
			builder.add_vertex(Vector3(x,height(x,z)-.12,z))
	for j in nz-1:
		for i in nx-1:
			var a:=j*nx+i
			for k in ([0,1,nx,1,nx+1,nx] if side>0 else [0,nx,1,1,nx,nx+1]):
				builder.add_index(a+k)
	builder.generate_normals()
	var mi:=MeshInstance3D.new()
	mi.mesh=builder.commit()
	mi.material_override=paving(0)
	add_child(mi)

func _banks(side:int) -> void:
	box(Vector3(side*23,-3.,0),Vector3(4,6,528),rock)
	box(Vector3(side*21,-3.98,0),Vector3(1.3,1.1,528),rock)
	box(Vector3(side*21.23,-1.48,0),Vector3(.8,.29,510),cap)
	box(Vector3(side*23,.035,0),Vector3(4.6,.18,440),walk)
	box(Vector3(side*29.4,-.12,0),Vector3(8.5,.24,380),street)
	box(Vector3(side*34.,.047,0),Vector3(1.1,.21,360),walk)
	var rail:=paint("76787b",.75,.27)
	for i in range(-51,52):
		var z:=i*3.
		if absf(absf(z)-31.)<6.: continue
		box(Vector3(side*21.22,.62,z),Vector3(.45,1.18,.45),rock)
		box(Vector3(side*21.22,1.2,z),Vector3(.58,.18,.58),cap)
		if absf(absf(z+1.5)-31.)>6.5:
			for h in [.53,1.]:
				box(Vector3(side*21.22,h,z+1.5),Vector3(.074,.074,3.),iron)
	for z in [-31.,31.]:
		box(Vector3(side*60,-.07,z),Vector3(78,.24,10.),street)
		for edge in [-5.36,5.36]:
			box(Vector3(side*64,.094,z+edge),Vector3(60,.19,1.1),walk)
		for offset in [-.8,.8]:
			box(Vector3(side*60,.081,z-1.8+offset),Vector3(78,.064,.14),rail)
		for i in range(22,98,3):
			box(Vector3(side*i,.058,z+.55),Vector3(1.64,.012,.128),stripe)
		for j in range(6):
			var x:=side*(24.+j*13.)
			var pole:=Vector3(x,0,z-5.25)
			box(pole+Vector3.UP*3.42,Vector3(.146,6.84,.146),wood)
			box(pole+Vector3(0,6.,1.9),Vector3(.1,.107,4.28),iron)
			wire(pole+Vector3.UP*5.12,pole+Vector3(0,6,2.6),.065)
			var end:=x+side*13. if j<5 else x+side*9.
			wire(Vector3(x,5.21,z-1.8),Vector3(end,5.21,z-1.8))
			if j==0: wire(Vector3(x,5.21,z-1.8),Vector3(0,5.21,z-1.8))
	for lane in [54.7,74.,94.]:
		box(Vector3(side*lane,-.16,0),Vector3(5.4,.345,166.),street)
	for i in [-1,1]:
		for z in [11.6,51.,69.,85.]:
			box(Vector3(side*66.,-.14,z*i),Vector3(65,.31,4.8),street)
	for j in range(-85,88,3):
		box(Vector3(side*29.35,.029,j),Vector3(.125,.06,1.45),stripe)
	for z in range(-95,96,13):
		if absf(absf(z)-31.)<7: continue
		world.place("street_lamp",Vector3(side*24.4,.124,z),side*PI/2.)
	for z in [-31.,31.]:
		for k in [37.,52.,74.,93.]:
			world.place("street_lamp",Vector3(side*k,.192,z+5.43),PI)
	for sign_z in [-1,1]:
		var d:=(0 if side<0 else 2)+(0 if sign_z<0 else 1)
		for i in range(5):
			_house(Vector3(side*(40.7+i*11.7),.0,sign_z*5.15),d,.82,0 if sign_z>0 else PI)
		for row in [60.,77.,92.]:
			for idx in 5:
				var x:=40.+idx*12.
				if row==60 and idx==0: continue
				if side>0 and sign_z<0 and (idx==1 or (idx<=2 and row==77) or (idx==2 and row==60)): continue
				if row==92 and (rng.randf()<.31 or side>0 and sign_z<0): continue
				if row==77 and idx==3: continue
				var v:=Vector3(side*x,0,sign_z*(row+rng.randf_range(-1.,1.)))
				v.y=height(v.x,v.z)-.21
				_house(v,d,rng.randf_range(.76,1.),PI if sign_z>0 else 0.)
		for row in 2:
			for j in 7:
				if (j+row+d)%5==0: continue
				var x:=side*(103.+row*14.+rng.randf_range(-1.45,1.45))
				var z:float=sign_z*(7.+j*12.6)
				var y:=roundf(height(x,z)*.4)*2.5
				box(Vector3(x,y-9,z),Vector3(12.3,18,12.5),rock)
				box(Vector3(x,y-.16,z),Vector3(12.72,.32,12.66),cap)
				_house(Vector3(x,y,z),d,rng.randf_range(.68,.98),-side*PI/2.)
		for x in [42.,66.,84.]:
			for z in [18.,43.]:
				if z==43. and x==42.: continue
				box(Vector3(side*x,-.09,sign_z*z),Vector3(17,.21,14),walk)

func _house(v:Vector3,d:int,sz:float,angle:float) -> void:
	var key:="tenement_a" if rng.randf()>.48 else "tenement_b"
	var node:Node3D=world.place(key,v,angle+rng.randf_range(-.049,.049),d)
	node.scale=Vector3(sz,sz*rng.randf_range(.81,1.19),sz)

func _forest() -> void:
	var trees:Array[Mesh]=[]
	for item in ["pine_tree","birch_tree"]:
		var obj:Node3D=world.asset(item)
		var part:MeshInstance3D=obj.find_children("*","MeshInstance3D",true,false)[0]
		trees.append(part.mesh)
		obj.free()
	for i in 4050:
		var side:=1 if i%2 else -1
		var z:=rng.randf_range(-176.,162.)
		var x:=rng.randf_range(25.,177.)*side
		if absf(x)<99. and absf(z)<91.:
			if absf(x)<96. or absf(x)>98. or absf(absf(z)-31.)<8: continue
		if side>0 and absf(x-55.)<9. and z<0 and z> -91.: continue
		if absf(x)>95 and absf(x)<123 and absf(z)<89.: continue
		var y:=height(x,z)
		var sz:=rng.randf_range(.46,1.5)
		var tr:=Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*sz),Vector3(x,y-.62,z))
		batch(trees[0 if rng.randf()<.8 else 1],tr)
	# Break up the far bank where the valley turns away, with pines at several depths.
	for i in 520:
		var side:=1. if i%2==0 else -1.
		var x:=rng.randf_range(-43.,43.)
		var j:=rng.randf_range(4.,20.)
		var z:=side*(153.+j*3.3-.16*x)
		var noise:=terrain.get_noise_2d(x*.54,z*.55)
		var y:=smoothstep(0.,24.,j)*(41.*(1.12+noise*.93)+17.*terrain.get_noise_2d(x*1.6,z))-8.
		var tr:=Transform3D(Basis(Vector3.UP,x).scaled(Vector3.ONE*rng.randf_range(.69,1.52)),Vector3(x,y-1.6,z))
		batch(trees[0 if i%7 else 1],tr)
	for i in 340:
		var x:=rng.randf_range(-38.,38.)
		var z:=rng.randf_range(113.,169.)*(1 if i%2 else -1)
		if absf(x-9.*sin(z*.038))<16.+.18*(126.-absf(z)): continue
		var y:=maxf(height(x,z),(absf(z)-103.)*.13+1.1)
		batch(trees[0 if rng.randf()<.86 else 1],Transform3D(Basis(Vector3.UP,z).scaled(Vector3.ONE*rng.randf_range(.8,1.7)),Vector3(x,y-1,z)))
	for side in [-1,1]:
		for sz in [-1,1]:
			for i in 65:
				var x:float=side*[35.6,51.8,58.1,71.2,76.8,92.,97.][rng.randi_range(0,6)]
				var z:float=sz*rng.randf_range(3,90)
				if absf(absf(z)-31)<7 or (absf(x-55)<4 and z<0) or (absf(x-43)<11 and absf(z+42)<8): continue
				var base:=Vector3(x,.02,z)
				var tr:=Transform3D(Basis(Vector3.UP,z).scaled(Vector3.ONE*rng.randf_range(.41,.96)),base)
				batch(trees[1 if rng.randf()<.62 else 0],tr)
				box(base,Vector3(1.55,.39,1.55),rock)

func build(owner_world) -> void:
	world=owner_world
	rng.seed=627
	terrain.seed=1865
	terrain.frequency=.037
	terrain.fractal_octaves=5
	terrain.fractal_gain=.53
	street=paving(1)
	walk=paving(2)
	rock=wall("756e64")
	wall_brick=wall("954936",1)
	cap=wall("b9afa0",0)
	iron=paint("343f43",.57)
	wood=paint("68442f")
	stripe=paint("e2b25b")
	for side in [-1,1]:
		land(side)
		_banks(side)
	_ridges()
	var river:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(44,570)
	plane.subdivide_width=67
	plane.subdivide_depth=350
	river.mesh=plane
	river.position.y=-4.5
	var m:=ShaderMaterial.new()
	m.shader=Water
	river.material_override=m
	add_child(river)
	box(Vector3(0,-10,0),Vector3(44,.3,570),paint("173741"))
	for z in range(-72,-4):
		box(Vector3(55,.058,z),Vector3(3.14,.137,.31),wood)
	for x in [54.1,55.9]:
		box(Vector3(x,.151,-37.6),Vector3(.14,.175,68.),paint("707475",.67,.32))
	_forest()
	_details()
	flush()

func _ridges() -> void:
	# Close the sightline beyond both bends with three overlapping ranges.
	for side in [-1,1]:
		for ridge in 3:
			var st:=SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for j in 29:
				for i in 163:
					var x:float=(i-81)*3.6
					var z:float=side*(153.+j*3.3+ridge*72.+.16*x*(1 if ridge%2 else -1))
					var noise:=terrain.get_noise_2d(x*.54,z*.55)
					var y:=smoothstep(0.,24.,j)*((41.+ridge*28.)*(1.12+noise*.93)+17.*terrain.get_noise_2d(x*1.6,z)) -8.
					st.add_vertex(Vector3(x,y,z))
			for j in 28:
				for i in 162:
					for k in ([0,1,163,1,164,163] if side>0 else [0,163,1,1,163,164]):
						st.add_index(j*163+i+k)
			st.generate_normals()
			var mi:=MeshInstance3D.new()
			mi.mesh=st.commit()
			mi.material_override=paving(0) if ridge==0 else wall(["344e54","486471","637e88"][ridge],0)
			add_child(mi)


func _outcrop(seed_id:int,soft:=false) -> Mesh:
	var r:=RandomNumberGenerator.new()
	r.seed=4082+seed_id
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0 if soft else -1)
	for j in 5:
		for k in 9:
			var a:float=TAU*k/9.+.28*j
			var scale:float=[.81,1.,.91,.6,.14][j]*r.randf_range(.69,1.19)
			var v:=Vector3(cos(a)*scale,.5*j-1.+r.randf_range(-.13,.13),sin(a)*scale)
			st.add_vertex(v)
	for j in 4:
		for k in 9:
			var a:=9*j+k
			var b:=9*j+(k+1)%9
			for idx in [a,b,a+9,a+9,b,b+9]:
				st.add_index(idx)
	for i in range(1,8):
		st.add_index(36)
		st.add_index(36+i)
		st.add_index(37+i)
	st.generate_normals()
	var result:=st.commit()
	result.surface_set_material(0,wall(["515856","676559","424d4a","6a645a"][seed_id],0))
	return result

func _rock(group:Array, pos:Vector3, size:Vector3) -> void:
	var b:=Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled_local(size)
	batch(group[rng.randi_range(0,group.size()-1)],Transform3D(b,pos))

func _details() -> void:
	# Rubble ridges round the portal, rock aprons, and overgrown upstream meanders.
	var group:=[]
	for i in 4: group.append(_outcrop(i))
	var scree:=[]
	for i in 4: scree.append(_outcrop(i,true))
	for i in 73:
		var x:=rng.randf_range(-12,12)
		var z:=rng.randf_range(-96.,-78.3)
		var y:=10.8+(-z-78.)*.53
		_rock(scree,Vector3(55+x,y,z),Vector3(5,3.6,4.8)*rng.randf_range(.7,1.22))
	for side in [-1,1]:
		for j in 22:
			var z:=rng.randf_range(-85.,-74.8)
			_rock(scree,Vector3(55.+side*rng.randf_range(10.2,16.),rng.randf_range(0.,8.),z),Vector3(4.4,5.9,4.1))
		for i in 430:
			var x:float=side*rng.randf_range(113,177)
			var z:=rng.randf_range(-150.,150.)
			_rock(group,Vector3(x,height(x,z)-1.,z),Vector3(5.,6.,5.)*rng.randf_range(.27,1.5))
		for i in 115:
			var z:=rng.randf_range(-116.,123.)
			var x:float=side*rng.randf_range(19.2,20.9)
			if absf(z)>78. or sin(z*.22)>.76:
				_rock(group,Vector3(x,-4.5,z),Vector3(1.3,.76,1.23)*rng.randf_range(.52,1.41))
		for d in [-1,1]:
			for i in 110:
				var z:float=d*rng.randf_range(103,167)
				var x:float=side*(24.+rng.randf_range(-8.,10.)+.21*(124.-absf(z)))+9.*sin(.038*z)
				var y:float=(absf(z)-104.)*.13
				_rock(group,Vector3(x,y-1.,z),Vector3(5.8,7.3,5.3)*rng.randf_range(.69,1.33))
			# Layered landing stage, handrail and steep stone stairs into the basin.
			var z:float=d*(57 if side==1 else 10)
			box(Vector3(18.62*side,-2.92,z),Vector3(4.3,.31,12.1),wood)
			for k in 24:
				box(Vector3(18.56*side,-2.718,z+k*.5-5.75),Vector3(4.4,.12,.467),paint("92663e"))
			for k in 5:
				for edge in [16.48,20.43]:
					var point:=Vector3(edge*side,-3.61,z+k*2.9-5.8)
					box(point,Vector3(.31,3.62,.31),wood)
					box(point+Vector3.UP*1.63,Vector3(.36,.28,.36),iron)
			for k in 15:
				box(Vector3(side*19.88,-.05-.19*k,z+8.45-k*.46),Vector3(1.65,.38,.52),cap)
			for k in 6:
				var base:=Vector3(side*(17.5+.95*(k%2)),-2.22,z-2.1+floorf(k/2.)*.96)
				box(base,Vector3(.87,.85,.87),paint("ad7843"))
				for offset in [-.28,.28]:
					box(base+Vector3(offset,0,0),Vector3(.06,.88,.9),iron)
			for x in [43.,64.,85.]:
				var where:=Vector3(side*x,0.,d*50.2)
				box(where+Vector3(0,.47,0),Vector3(12,.93,.42),wall_brick)
				box(where+Vector3(0,.95,0),Vector3(12.1,.14,.51),cap)
				for post in [-6,6]:
					box(where+Vector3(post,.58,0),Vector3(.56,1.16,.56),wall_brick)
			# Raised stone curbs delineate dry loading strips from paved streets.
			for i in 10:
				var x:float=side*(38.+5.65*i)
				for offset in [-.35,.35]:
					box(Vector3(x,.185,d*11.64+offset),Vector3(.82,.015,.18),stripe)

