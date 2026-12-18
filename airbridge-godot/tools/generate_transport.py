"""Qingyu valley fleet, street furniture and trees. Run in Blender 5.1.

Meshes are built in metres, Z up, advancing along -Y. Applying the GLB Y-up
conversion puts the nose along +Z in Godot. Only the aircraft's props move
relative to their own hull. Every static model uses one material-split mesh.
"""
import json
import random
import struct
from math import sin, cos, pi, tau
from pathlib import Path

import bpy
from mathutils import Vector

PROJ = Path(__file__).resolve().parents[1]
OUTPUT = PROJ / "assets" / "models"
QA = PROJ.parent / "qa" / "airbridge-godot"
OUTPUT.mkdir(parents=True, exist_ok=True)
QA.mkdir(parents=True, exist_ok=True)
REPORT = {}
BOTH = (-1, 1)

# Albedo swatches in display-referred sRGB, followed by roughness and metallic.
COLORS = {
    "MatWindowGlow": ("e9a546", .23, .15, 0.35),
    "MatLampGlow": ("ffe79f", .25, .1, 5.0),
    "RedGlass": ("e44123", .27, .1, 2.0),
    "CoachCrimson": ("ad392a", .39, .27),
    "Coachwine": ("782b23", .50, .17),
    "Enamel": ("f0deb6", .40, .21),
    "Steel": ("57656a", .44, .55),
    "RailBlue": ("334451", .50, .30),
    "Chrome": ("b9c4bc", .30, .78),
    "Bronze": ("ba8841", .35, .57),
    "Coal": ("252831", .56, .34),
    "Rubber": ("1e1e21", .87, .0),
    "ArmyCanvas": ("757354", .90, 0),
    "CanvasPiping": ("a4a07a", .83, 0),
    "Canvas": ("f6e1bc", .85, .0),
    "Signal": ("d04528", .73, .0),
    "Plane": ("849799", .44, .51),
    "Cockpit": ("193b48", .27, .42),
    "FirDeep": ("173c36", .97, .0),
    "FirMid": ("255546", .94, .0),
    "FirTip": ("44715a", .90, .0),
    "AutumnShade": ("4f5b47", .96, .0),
    "AutumnUmber": ("78683e", .93, .0),
    "AutumnGold": ("a58146", .89, .0),
    "AutumnSun": ("c5a564", .95, .0),
    "Bark": ("523c30", .99, .0),
    "Birch": ("c0ab8d", .95, .0),
    "FirWood": ("956237", .82, .0),
    "Oak": ("c58e4d", .78, .0),
    "PineBox": ("d1a46b", .72, .0),
    "Masonry": ("a25540", .91, .0),
    "GrayStone": ("918d80", .94, .0),
    "Macadam": ("59595a", .94, .0),
    "Excavator": ("d79330", .43, .32),
    "Overcoat": ("36516a", .89, .0),
    "Hide": ("442f28", .78, .0),
    "Skin": ("bd8160", .82, .0),
}
R = "CoachCrimson"
W = "Enamel"
K = "Coal"
S = "Steel"
A = "Bronze"
C = "Chrome"
G = "MatWindowGlow"
L = "MatLampGlow"
B = "RailBlue"
V = Vector


def material(name):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    spec = COLORS[name]
    rgb = tuple(((v / 255 + .055) / 1.055) ** 2.4 for v in bytes.fromhex(spec[0])) + (1.,)
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = rgb
    bsdf = mat.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs["Base Color"].default_value = rgb
    bsdf.inputs["Roughness"].default_value = spec[1]
    bsdf.inputs["Metallic"].default_value = spec[2]
    if len(spec) > 3:
        bsdf.inputs["Emission Color"].default_value = rgb
        bsdf.inputs["Emission Strength"].default_value = spec[3]
    return mat


def fresh():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for reg in (bpy.data.meshes, bpy.data.materials):
        for item in list(reg):
            if item.users == 0:
                reg.remove(item)
    global nodes
    nodes = {}
    select("Geometry")


def select(name, pivot=(0, 0, 0)):
    global layer
    layer = nodes.setdefault(name, (V(pivot), [], [], []))


def make(vertices, faces, mat, smooth=False):
    origin, verts, polys, attrs = layer
    offset = len(verts)
    verts.extend(tuple(V(p) - origin) for p in vertices)
    for face in faces:
        polys.append(tuple(offset + j for j in face))
        attrs.append((mat, smooth))


def loft(rings, mat, smooth=False, cap=True, reverse=False):
    """Perimeter order follows the right hand around the sweep direction."""
    n = len(rings[0])
    faces = []
    for j in range(0, (len(rings)-1)*n, n):
        for i in range(n):
            a, b = j+i, j+(i+1) % n
            faces.append((a, b, b+n, a+n))
    if cap:
        faces.extend([tuple(reversed(range(n))), tuple(range((len(rings)-1)*n, len(rings)*n))])
    if reverse:
        faces = [f[::-1] for f in faces]
    make([pt for ring in rings for pt in ring], faces, mat, smooth)


def rect(x, y, z, sx, sy, bevel=0):
    dx, dy = sx*.5, sy*.5
    r = min(bevel, dx*.95, dy*.95)
    points = [(-dx,-dy), (dx,-dy), (dx,dy), (-dx,dy)] if r <= 0 else [
        (-dx+r,-dy), (dx-r,-dy), (dx,-dy+r), (dx,dy-r),
        (dx-r,dy), (-dx+r,dy), (-dx,dy-r), (-dx,-dy+r)]
    return [(x+u, y+v, z) for u, v in points]


def box(p, size, mat, bevel=0, rot=None):
    x, y, z = p
    sx, sy, sz = size
    r = min(min(size)*.32, bevel)
    rings = []
    profile = [(-sz*.5,0), (sz*.5,0)] if r == 0 else [
        (-sz*.5,r*.73), (-sz*.5+r,0), (sz*.5-r,0), (sz*.5,r*.73)]
    for h, inset in profile:
        ring = rect(x, y, z+h, sx-2*inset, sy-2*inset, r-inset)
        rings.append([V(p)+rot@(V(pt)-V(p)) for pt in ring] if rot else ring)
    loft(rings, mat)


def beam(a,b,r,mat,w=None):
    v = V(b)-V(a)
    box((V(a)+V(b))*.5, (r, w or r, v.length), mat, 0, v.to_track_quat('Z','Y').to_matrix())


def rod(a, b, r, mat, n=10, end=None, smooth=True):
    u = (V(b)-V(a)).normalized()
    v = u.orthogonal().normalized()
    w = u.cross(v)
    radii = [v*cos(tau*i/n)+w*sin(tau*i/n) for i in range(n)]
    loft([[V(a)+t*r for t in radii], [V(b)+t*(r if end is None else end) for t in radii]], mat, smooth)


def pipe(pts,r,mat,n=8):
    for a,b in zip(pts, pts[1:]):
        rod(a,b,r,mat,n)


def ring(x,y,z,rx,ry,n):
    return [(x+rx*cos(i*tau/n),y+ry*sin(i*tau/n),z) for i in range(n)]


def oval(p, radius, mat, n=12, steps=7, smooth=True):
    x,y,z = p
    rx,ry,rz = radius
    loft([ring(x,y,z+rz*sin(a),rx*cos(a),ry*cos(a),n)
          for a in [-1.48+2.96*i/steps for i in range(steps+1)]],mat,smooth)


def torus(center, normal, radius, tube, mat, n=20, sides=6):
    axis = V(normal).normalized()
    a = axis.orthogonal().normalized()
    b = axis.cross(a)
    rings = []
    for i in range(n+1):
        t = tau*i/n
        radial = a*cos(t)+b*sin(t)
        rings.append([V(center)+radial*(radius+tube*cos(j*tau/sides))-axis*(tube*sin(j*tau/sides)) for j in range(sides)])
    loft(rings,mat,True,False)


def export(name):
    for label, (origin, verts, faces, attrs) in nodes.items():
        mesh = bpy.data.meshes.new(name+"_"+label)
        mesh.from_pydata(verts, [], faces)
        mesh.update()
        assert not mesh.validate(verbose=True), name
        palette = list(dict.fromkeys(mat for mat,_ in attrs))
        for mat in palette:
            mesh.materials.append(material(mat))
        for poly,(mat,smooth) in zip(mesh.polygons, attrs):
            poly.material_index = palette.index(mat)
            poly.use_smooth = smooth
        obj = bpy.data.objects.new(label,mesh)
        obj.location = origin
        bpy.context.scene.collection.objects.link(obj)
    path = OUTPUT/(name+".glb")
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=True,
                              export_animations=False, export_cameras=False, export_lights=False,
                              export_extras=False, export_texcoords=False)
    raw = path.read_bytes()
    magic,version,size,jsize = struct.unpack_from("<4sIII",raw)
    assert magic == b"glTF" and version == 2 and size == len(raw)
    doc = json.loads(raw[20:20+jsize])
    primitives = [p for m in doc["meshes"] for p in m["primitives"]]
    tris = sum(doc["accessors"][p["indices"]]["count"]//3 for p in primitives)
    positions = [V(v)+origin for origin,vertices,_,_ in nodes.values() for v in vertices]
    def dims(op):
        xyz = [round(op(p[j] for p in positions),3) for j in range(3)]
        return xyz
    lo,hi = dims(min), dims(max)
    sizes = [round(hi[i]-lo[i],3) for i in (0,2,1)]
    REPORT[name] = {"triangles":tris, "bytes":size, "materials":[m["name"] for m in doc["materials"]],
                    "nodes":[n["name"] for n in doc["nodes"]], "size_godot_xyz_m":sizes,
                    "blender_bbox":[lo,hi]}
    print("QINGYU", name, tris, sizes)


def wheel(x,y,z,r,rubber=False):
    sign = 1 if x>0 else -1
    def hub(offset, length, radius, mat, n=20):
        rod((x+sign*offset,y,z),(x+sign*(offset+length),y,z),radius,mat,n)
    if rubber:
        hub(-.13,.26,.88*r,"Rubber")
        torus((x,y,z),(1,0,0),r-.136,.136,"Rubber",24,8)
        hub(.13,.028,.61*r,K)
        hub(.157,.03,.50*r,S)
        hub(.18,.075,.23*r,B)
        for i in range(6):
            t = tau*i/6
            rod((x+sign*.18,y+.33*r*cos(t),z+.33*r*sin(t)),
                (x+sign*.21,y+.33*r*cos(t),z+.33*r*sin(t)),.022,C,6)
    else:
        hub(-.11,.18,r,K)
        hub(.07,.03,.92*r,S)
        hub(.1,.025,.81*r,"Coachwine")
        for i in range(5):
            a = pi*i/5
            u,v = .78*r*cos(a), .78*r*sin(a)
            rod((x+sign*.13,y-u,z-v),(x+sign*.13,y+u,z+v),.026,R,6)
        hub(.12,.07,.27*r,S)


def headlamp(x,y,z,r,sign=-1):
    rod((x,y,z),(x,y+sign*r*.57,z),r*1.15,K,18)
    rod((x,y+sign*r*.56,z),(x,y+sign*r*.74,z),r,C,18)
    oval((x,y+sign*r*.74,z),(r*.91,r*.38,r*.91),L,14,6)


def roof(x,y,z,width,length,height,mat):
    profile = []
    for t in range(13):
        angle = pi*t/12
        profile.append((x+.5*width*cos(angle),z+height*sin(angle)))
    profile.extend([(x-width*.50,z-.07),(x+width*.5,z-.07)])
    loft([[(u,yy,v) for u,v in profile] for yy in [y+length*.5,y-length*.5]],mat)


def coach(y, length, tram=False):
    x = 1.22 if tram else 1.37
    body = R if tram else B
    trim = W if tram else A
    box((0,y,.65),(1.93,length-.3,.29),K,.055)
    box((0,y,.99),(x*2+.03,length,.25),K,.08)
    box((0,y,1.46),(x*2,length,.92),body,.15)
    box((0,y,1.85),(x*2+.05,length+.035,.065),trim,.02)
    box((0,y,2.50),(x*2-.06,length-.03,1.21),W,.14)
    box((0,y,3.05),(x*2+.06,length+.03,.105),body,.03)
    roof(0,y,3.16,2*x+.25,length+.19,.28,S)
    for j in range(-2,3):
        box((0,y+j*1.36,3.43),(.64,.59,.17),B,.06)
    for sign in BOTH:
        for e in BOTH:
            axlepos = y+sign*(length*.5-1.65)+e*.52
            rod((-1.,axlepos,.37),(1.,axlepos,.37),.10,K)
            wheel(.90*e,y+sign*(length*.5-1.65)+.52,.37,.37)
            wheel(.90*e,y+sign*(length*.5-1.65)-.52,.37,.37)
            box((1.055*e,y+sign*(length*.5-1.65),.52),(.14,1.44,.23),S,.045)
        end = y+sign*length*.5
        box((0,end+sign*.095,.72),(2.12,.25,.21),K,.05)
        box((0,end+sign*.18,.71),(.42,.38,.17),S,.04)
        for i in range(-1,2):
            box((i*.71,end,2.43),(.645,.07,.91),K,.022)
            box((i*.71,end+sign*.04,2.43),(.56,.045,.818),G,.014)
            box((i*.71,end+sign*.08,2.63),(.61,.03,.043),W)
        headlamp(0,end,1.48,.21,sign)
        for e in BOTH:
            headlamp(.83*e,end,1.28,.085,sign)
            for j in range(3):
                box((.56*e,end+sign*.032,1.6-j*.075),(.49,.03,.028),A)
            px = sign*x
            dy = y+e*(length*.5-.85)
            box((px,dy,1.92),(.05,1.12,2.04),K,.015)
            for k in BOTH:
                box((px+sign*.03,dy+k*.265,1.94),(.06,.50,1.94),S,.018)
                box((px+sign*.07,dy+k*.265,2.38),(.04,.39,.92),G,.013)
                box((px+sign*.07,dy+k*.265,1.42),(.04,.39,.78),body,.012)
                rod((px+sign*.105,dy+k*.65,1.15),(px+sign*.105,dy+k*.65,2.29),.035,A,8)
            for j in range(2):
                box((px,dy,.65+j*.18),(.4-.1*j,1.14,.08),S,.015)
        count = 6 if tram else 7
        spacing = (length-3.1)/count
        for j in range(count):
            wy = y+(j-(count-1)*.5)*spacing
            box((sign*x,wy,2.45),(.071,spacing-.067,.98),K,.023)
            box((sign*(x+.035),wy,2.45),(.035,spacing-.172,.843),G,.01)
            box((sign*(x+.07),wy,2.66),(.032,spacing-.12,.038),W)
            box((sign*(x+.04),wy,1.42),(.046,spacing-.082,.49),body,.014)
        box((sign*(x+.036),y,1.14),(.048,length-2.92,.04),trim)
        box((sign*(x+.05),y,1.48),(.055,.6,.35),trim,.016)
        for i in range(4):
            box((sign*(x+.09),y-.19+.12*i,1.48),(.02,.055,.17),body)
    if tram:
        for sign in BOTH:
            for j in BOTH:
                rod((sign*.53,j*.93,3.27),(sign*.53,j*.93,3.67),.073,K)
            beam((sign*.53,-1.13,3.62),(sign*.53,1.13,3.62),.079,S)
            for e in BOTH:
                pipe([(sign*.53,0,3.62),(sign*.53,e*1.06,4.31),(sign*.53,0,5)],.043,K)
                rod((-.53,e*1.06,4.31),(.53,e*1.06,4.31),.04,S)
        pipe([(-1.,0,4.87),(-.81,0,5),(.81,0,5),(1.,0,4.87)],.052,K)


def truck():
    box((0,0,.62),(1.12,5.47,.29),K,.065)
    for y in [-1.82,1.83]:
        rod((-1,y,.485),(1,y,.485),.10,K)
        for side in BOTH:
            wheel(side*.96,y,.485,.485,True)
    box((0,-1.05,1.27),(2.04,1.50,.93),"Coachwine",.15)
    box((0,-1.01,2.03),(1.99,1.46,.92),R,.15)
    box((0,-1.02,2.56),(2.10,1.53,.23),R,.07)
    box((0,-2.15,1.31),(1.39,1.59,.91),R,.21)
    box((0,-2.95,1.27),(1.17,.076,.80),S,.02)
    box((0,-3.0,1.27),(1.066,.05,.72),K,.015)
    box((0,-2.97,.72),(2.34,.23,.21),S,.045)
    for i in range(-4,5):
        box((0,-3.045,1.28+i*.072),(1.01,.044,.028),C,.009)
    for sign in BOTH:
        box((sign*.416,-1.74,2.083),(.763,.064,.60),"Cockpit",.019)
        box((sign*.995,-1.02,2.063),(.08,1.01,.60),"Cockpit",.025)
        box((sign*1.036,-1.02,1.455),(.076,1.24,.50),R,.021)
        box((sign*1.096,-.68,1.59),(.05,.215,.043),C)
        box((sign*1.012,-.609,.739),(.45,1.1,.085),S,.025)
        rod((sign*1.,-1.46,1.77),(sign*1.36,-1.60,2.25),.019,S)
        oval((sign*1.36,-1.60,2.25),(.084,.05,.125),K,10,5)
        headlamp(sign*.881,-2.75,1.26,.173)
        for j in range(6):
            box((sign*.698,-2.45+j*.092,1.48),(.041,.037,.238),"Coachwine")
        for i in range(8):
            t,u = pi*i/8,pi*(i+1)/8
            beam((sign*.925,-1.82+.714*cos(t),.49+.714*sin(t)),
                 (sign*.925,-1.82+.714*cos(u),.49+.714*sin(u)),.51,R,.101)
    box((0,1.435,.98),(2.38,3.48,.19),S,.05)
    for i in range(4):
        box((0,1.435,1.10+i*.147),(2.31,3.45,.135),"FirWood",.016)
    for sign in BOTH:
        for j in range(5):
            y = -.18+.838*j
            box((sign*1.17,y,1.304),(.083,.098,.644),S)
        box((sign*.87,3.185,1.056),(.183,.06,.138),"RedGlass",.018)
    # Stretched canvas bows, top ridge and loose side folds.
    ribs=[]
    for j in range(25):
        y = -.24+j*.142
        fall = abs(sin(pi*j/6))
        r = 1.175+.041*fall
        points = [(r,1.531),(r,2.585-.102*fall)]
        points.extend([(1.165*cos(pi*i/14),2.58+.473*sin(pi*i/14)-.083*fall) for i in range(1,14)])
        points.extend([(-r,2.585-.102*fall),(-r,1.531)])
        section = [(x,y,z) for x,z in points]
        if j%6==0:
            pipe(section,.024,"CanvasPiping",6)
        ribs.append(section)
    loft(ribs,"ArmyCanvas",False,True,True)
    for s in BOTH:
        for j in range(4):
            y = -.18+.838*j
            pipe([(s*1.197,y,1.53),(s*1.20,y+.42,1.12),(s*1.197,y+.838,1.53)],.019,"CanvasPiping",6)


def plane():
    # Twenty barrel stations give the nose, pressure cabin and tapered empennage
    # their distinct profiles. The right-handed section is swept aft-to-front.
    profile = [(-9,.27,-.20),(-8.68,.80,-.13),(-8.18,1.13,-.07),(-7.22,1.295,0),
               (-6.5,1.34,.12),(-6,1.35,.14),(-4.7,1.35,.14),(-1,1.35,.14),
               (1.55,1.29,.15),(3.85,1.10,.155),(6.15,.81,.265),(8.4,.49,.415),
               (9.75,.29,.55),(10.6,.125,.58)]
    def section(y,r,z):
        return [(r*cos(i*tau/24),y,z+r*1.05*sin(i*tau/24)) for i in range(24)]
    loft([section(*s) for s in reversed(profile)], "Plane", True)
    loft([section(y,r+.016,z) for y,r,z in reversed(profile[:3])],"RailBlue",True)
    loft([section(6.78,.753,.313),section(5.7,.891,.25)],"Signal",True)
    for face in BOTH:
        for j in range(7):
            x = face*(1.337 - .041*max(0,j-5))
            y = -4.66+j*1.10
            box((x,y,.284),(.125,.64,.57),S,.037)
            box((x*1.02,y,.284),(.14,.515,.443),"Cockpit",.042)
            box((x,y,-.188),(.085,1.14,.143),"Signal",.024)
        for i in range(4):
            a,b = i*pi/8,(i+1)*pi/8
            def pane(t,h):
                return (face*1.22*sin(t), -6.38-1.325*cos(t)+h*.48, .48+.58*h-.18*sin(t))
            pts = [pane(a,0),pane(b,0),pane(b,1),pane(a,1)]
            make(pts,[(0,1,2,3) if face>0 else (3,2,1,0)],"Cockpit")
            pipe(pts+[pts[0]],.037,"Plane")
        # Cambered planform tapers into rounded wing tips with red rescue bands.
        def foil(x, y, front, back, z, h):
            return [(x*face,y+u,z+v*h) for u,v in [
                (front,0),(front*.84,-.58),(0,-.76),(back,-.21),(back*.8,.23),
                (back*.43,.66),(0,1),(front*.65,.86),(front*.92,.51)]]
        wings = [foil(0,0,-3.68,1.99,-.56,.42),foil(3.94,0,-3.68,1.99,-.55,.42),
                 foil(10.,0,-2.04,1.74,.07,.252),foil(12.43,0,-1.45,1.66,.32,.17),
                 foil(12.93,0,-.86,1.16,.39,.12),foil(13.08,0,-.32,.67,.4,.09)]
        loft(wings[:3],"Plane",False,True,face<0)
        loft(wings[2:],"Signal",False,True,face<0)
        for idx in (2,3):
            a,b = wings[idx][5],wings[idx+1][5]
            rod(a,b,.022,S,6)
        rod((face*1.1,1.13,-.145),(face*9.9,1.229,.267),.022,S,6)
        tail = [foil(0,8.89,-1.96,1.47,.68,.18),foil(3.95,9.21,-1.03,1.04,1.02,.097),
                foil(4.36,9.26,-.51,.51,1.09,.081)]
        loft(tail,"Plane",False,True,face<0)
        # Twin radial engine nacelles, cowl flaps and exposed hubs.
        x=face*4.02
        for y1,y2,r1,r2,m in [(1.51,-.61,.146,.875,"Plane"),(-.61,-4.235,.875,.98,S),
                              (-4.235,-4.77,1.,.98,"Signal"),(-4.77,-4.95,.99,.906,C),
                              (-4.95,-5.04,.88,.88,K),(-5.04,-5.47,.38,.305,A)]:
            rod((x,y1,-.323),(x,y2,-.323),r1,m,24,r2)
        oval((x,-5.46,-.323),(.313,.497,.313),S)
        select("PropLeft" if face<0 else "PropRight",(x,-5.35,-.323))
        for k in range(3):
            t=k*tau/3+.18*face
            u=V((cos(t),0,sin(t)))
            v=V((-sin(t),0,cos(t)))
            def blade(h,w,offset):
                c=V((x,-5.35,-.323))+h*u+offset*v
                return [c+v*a*w+V((0,b,0)) for a,b in [(1,.03),(-1,.061),(-1,-.054),(1,-.061)]]
            loft([blade(.21,.077,0),blade(.92,.18,.081),blade(1.79,.121,.178)],K)
            loft([blade(1.79,.121,.178),blade(1.978,.083,.186)],"Excavator")
        select("Geometry")
    # Fin extruded with symmetric side panels, silver leading edge and rudder.
    fin = [(6.415,.55),(8.85,3.78),(9.477,3.946),(9.952,3.83),(10.21,3.44),(10.11,.524)]
    loft([[(x,y,z) for y,z in fin] for x in (.112,-.112)],"Signal")
    for face in BOTH:
        x=face*.122
        box((x,9.031,2.387),(.035,1.379,.372),W)
        box((x,9.031,2.387),(.036,.372,1.379),W)


def crate(p,size=1.38):
    x,y,z=p
    box(p,(size,size,.84*size),"FirWood",.032)
    for s in BOTH:
        for i in range(5):
            loc=(i-2)*size*.195
            box((x+loc,y+s*size*.498,z),(size*.189,.061,.81*size),"Oak" if i%2==0 else "PineBox")
            box((x+s*size*.498,y+loc,z),(.061,size*.189,.81*size),"PineBox")
        e=size*.422
        beam((x-e,y+s*.53*size,z-e*.8),(x+e,y+s*.53*size,z+e*.8),.103,"FirWood")
        beam((x+s*.53*size,y-e,z-e*.8),(x+s*.53*size,y+e,z+e*.8),.103,"FirWood")
        for k in BOTH:
            box((x+s*e,y,z+k*size*.421),(.094,size*1.1,.058),K)
            box((x+s*e,y+k*.531*size,z),(.094,.036,size*.853),K)
            box((x+s*.531*size,y+k*e,z),(.036,.09,size*.853),K)
            box((x+s*.524*size,y,z+k*.343*size),(.078,size*1.101,.103),"FirWood")
            box((x,y+s*.523*size,z+k*.343*size),(size,.078,.103),"FirWood")


def parachute():
    crate((0,0,.619))
    for i in range(20):
        a=tau*i/20
        def panel(j,k):
            t=a+tau*j/80
            fraction=k/8
            angle=fraction*1.421
            r=.15+2.781*sin(angle)+.15*sin(pi*j/4)*sin(angle)
            z=9.43+2.53*cos(angle)+.142*sin(pi*j/4)-.25*fraction
            return (r*cos(t),r*sin(t),z)
        pts=[panel(j,k) for k in range(9) for j in range(5)]
        faces=[]
        for k in range(8):
            for j in range(4):
                n=k*5+j
                faces.append((n,n+5,n+6,n+1))
        make(pts,faces,"Signal" if i%5 in (1,2) else "Canvas")
        pipe([panel(0,k) for k in range(9)],.014,"PineBox",5)
        pipe([panel(j,8) for j in range(5)],.021,"Canvas",5)
        foot=(.6*(1 if cos(a)>0 else -1),.6*(1 if sin(a)>0 else -1),1.151)
        pipe([foot,(.43*cos(a),.43*sin(a),2.36),panel(0,8)],.019,"FirWood",5)
    torus((0,0,11.963),(0,0,1),.161,.032,"Canvas")


def train():
    for carriage in (0,1):
        coach(13.84+10.57*carriage,10.)
    # Coal-fired tank engine. Buffers and coupler start at the track origin.
    box((0,4.74,.97),(2.732,8.41,.472),B,.081)
    box((0,4.59,1.301),(2.87,8.14,.196),R,.042)
    rod((0,.68,2.19),(0,6.904,2.19),1.022,K,32)
    for k in range(7):
        y=.79+.927*k
        rod((0,y,2.19),(0,y+.067,2.19),1.053,S if k!=0 else A,32)
    rod((0,.529,2.19),(0,.689,2.19),.862,B,32)
    torus((0,.503,2.19),(0,1,0),.765,.043,A)
    rod((0,.508,2.19),(0,.402,2.19),.233,A,16)
    for j in range(8):
        a=tau*j/8
        rod((.815*cos(a),.516,2.19+.815*sin(a)),(.815*cos(a),.425,2.19+.815*sin(a)),.056,C,6)
    for y in (1.777,3.971,5.69):
        if y<2:
            rod((0,y,3.121),(0,y,4.424),.269,K,20,.479)
            for h in (3.23,4.323):
                rod((0,y,h),(0,y,h+.119),.537,A,20)
        else:
            rod((0,y,3.121),(0,y,3.61),.346,B,18)
            oval((0,y,3.603),(.347,.347,.22),A)
    box((0,7.27,2.143),(2.712,2.67,1.486),B,.135)
    box((0,7.27,3.35),(2.621,2.723,1.158),R,.073)
    roof(0,7.27,4.035,3.041,3.19,.26,K)
    box((0,.386,.644),(2.731,.316,.31),R,.069)
    headlamp(0,.532,3.245,.353)
    for sign in BOTH:
        headlamp(sign*1.046,.485,1.507,.175)
        rod((sign*.883,.53,.65),(sign*.883,.073,.65),.149,K)
        rod((sign*.883,.083,.65),(sign*.883,.011,.65),.229,B)
        for j,y in enumerate([1.193,2.768,4.35,5.931,7.838]):
            r=.617 if j in (1,2,3) else .412
            wheel(sign*.987,y,r,r)
        rod((sign*1.183,1.19,.768),(sign*1.183,2.387,.768),.319,K,18)
        beam((sign*1.266,1.33,.76),(sign*1.266,5.931,.76),.123,C)
        beam((sign*1.267,2.768,.76),(sign*1.267,4.35,.433),.123,R)
        pipe([(sign*1.103,6.164,2.314),(sign*1.103,2.091,2.314),
              (sign*1.103,1.901,2.161),(sign*1.103,1.901,1.439)],.084,A)
        for j in range(2):
            box((sign*1.311,6.71+1.103*j,3.349),(.086,.917,.828),G,.026)
        box((sign*.923,5.887,3.456),(.51,.076,.667),G,.019)
        box((sign*1.389,7.27,2.318),(.084,1.558,.481),A,.024)
        box((sign*1.421,7.27,2.318),(.056,1.446,.371),R,.017)


def citizen():
    # Shifted walking pose, hands cupped around a blue-rimmed enamel bowl.
    for s in BOTH:
        select("LeftLeg" if s>0 else "RightLeg",(.088*s,0,.89))
        foot=(.103*s,.141*s,.131)
        box((foot[0],foot[1]-.051,.072),(.129,.282,.143),"Hide",.04)
        box((foot[0],foot[1]-.065,.026),(.132,.286,.045),"Rubber",.013)
        rod(foot,(.102*s,.112*s-.058,.48),.073,B,10,.105)
        rod((.102*s,.112*s-.058,.481),(.088*s,0,.89),.114,B,10,.125)
    select("Geometry")
    loft([ring(0,y,z,rx,ry,14) for z,y,rx,ry in [
        (.657,.034,.242,.19),(.742,.011,.235,.184),(1.03,0,.178,.134),
        (1.205,-.009,.197,.158),(1.389,-.018,.243,.147),(1.472,-.029,.198,.11),
        (1.498,-.029,.108,.102)]],"Overcoat",True)
    loft([ring(0,0,z,.186,.145,14) for z in (1.014,1.071)],"Hide")
    for i in range(5):
        oval((.044,-.16,.889+i*.105),(.014,.015,.014),A,6,3)
    for s in BOTH:
        elbow=(s*.274,-.086,1.123+s*.023)
        hand=(s*.117,-.406,1.109+s*.029)
        shoulder=(s*.204,-.026,1.362)
        oval(shoulder,(.103,.108,.12),"Overcoat",10,5)
        rod(shoulder,elbow,.106,"Overcoat",10,.082)
        oval(elbow,(.089,.084,.087),"Overcoat",10,5)
        rod(elbow,hand,.087,"Overcoat",10,.068)
        oval(hand,(.062,.095,.058),"Hide",10,5)
        beam((.078*s,-.13,1.404),(.016,-.182,1.196),.052,B)
    oval((0,-.056,1.605),(.109,.127,.142),"Skin")
    oval((0,-.165,1.584),(.031,.042,.031),"Skin",8,4)
    oval((0,-.029,1.647),(.116,.121,.096),"Hide",10,5)
    torus((0,-.051,1.482),(0,0,1),.119,.042,R,12)
    oval((0,-.052,1.726),(.146,.154,.101),"Excavator")
    oval((0,-.097,1.68),(.147,.181,.021),"Excavator")
    torus((0,-.052,1.691),(0,0,1),.136,.017,"Hide",14)
    for s in BOTH:
        oval((s*.047,-.167,1.624),(.009,.009,.007),K,6,4)
    loft([ring(0,-.443,h,r,r,16) for h,r in [(1.067,.061),(1.088,.084),(1.179,.151),
          (1.188,.143),(1.105,.069)]],W,True)
    torus((0,-.443,1.188),(0,0,1),.147,.008,B)


def lamp():
    # Curved iron arm faces forward. Bulb centre = (0,4.37,1.12) in Godot.
    for h0,h1,r0,r1 in [(0,.153,.255,.23),(.153,.252,.232,.167),(.252,.879,.168,.123),
                        (.879,1.08,.16,.104),(1.08,3.77,.097,.069),(3.77,4.554,.068,.066)]:
        rod((0,0,h0),(0,0,h1),r0,K,12,r1)
    for h,r in [(1.066,.115),(3.672,.101),(4.31,.092),(.21,.203)]:
        rod((0,0,h),(0,0,h+.057),r,A,12)
    pipe([(0,-.56+.56*cos(pi*i/16),4.55+.509*sin(pi*i/16)) for i in range(17)],.058,K)
    pipe([(0,-.052,3.892),(0,-.326,4.494),(0,-.82,4.82)],.032,K)
    torus((0,-.208,4.563),(1,0,0),.171,.025,A,12)
    rod((0,-1.12,4.505),(0,-1.12,4.667),.125,A,10,.097)
    rod((0,-1.12,4.401),(0,-1.12,4.563),.392,K,16,.138)
    rod((0,-1.12,4.393),(0,-1.12,4.421),.4,A,16)
    oval((0,-1.12,4.347),(.179,.179,.175),L,12,6)


def pine():
    rng = random.Random(4281)
    rod((0,0,0),(.092,.051,8.5),.243,"Bark",8,.024,False)
    # Interlocked radial fans. Layers expose offset, drooping silhouettes.
    for level in range(10):
        z=1.64+level*.669
        spread=2.249*(1-level*.092)
        n=9 if level<6 else 6
        for j in range(n):
            angle=j*tau/n+level*2.411+rng.uniform(-.144,.144)
            reach=spread*rng.uniform(.75,1.174)
            tangent=V((-sin(angle),cos(angle),0))
            branch=V((cos(angle),sin(angle),0))
            root=V((0,0,z+rng.uniform(-.209,.209)))
            def b(u,v,h):
                return root+branch*(reach*u)+tangent*(v*spread)+V((0,0,h))
            verts=[b(-.1,0,1.861),b(.376,-.357,.287),b(.843,-.211,-.411),b(.707,-.039,-.088),
                   b(1.,0,-.524),b(.816,.16,-.159),b(.65,.295,-.28),b(.321,.394,.266),
                   b(.511,0,.522),b(0,0,.068)]
            mat=rng.choice(["FirDeep","FirMid","FirMid","FirTip"])
            make(verts,[(0,1,8),(8,7,0),(1,2,8),(2,3,8),(3,4,8),(4,5,8),(5,6,8),(6,7,8)],mat)
            make(verts,[(9,1,0),(9,0,7)]+[(9,i+1,i) for i in range(1,7)],"FirDeep")


def birch():
    rng=random.Random(1941)
    rod((0,0,0),(.33,-.12,7.61),.164,"Birch",8,.049,False)
    for i in range(7):
        h=rng.uniform(.17,2.935)
        p=V((.043*h,-.0158*h,h))
        rod(p,p+V((0,0,rng.uniform(.039,.115))),.167-.015*h,"Bark",5)

    # Pendulous birch sprays: split the twigs, then stagger serrated, cupped
    # whorls along them. Dark inner leaf fans keep the golden tips distinct.
    shades=("AutumnShade","AutumnUmber","AutumnGold","AutumnSun")
    up=V((0,0,1))
    for k in range(16):
        angle=k*2.39996+rng.uniform(-.28,.28)
        h=1.78+k*.355
        radius=(1.62+.56*sin(k*.25)-.056*k)*rng.uniform(.79,1.12)
        radial=V((cos(angle),sin(angle),0))
        side=up.cross(radial)
        base=V((.043*h,-.0158*h,h))
        fork=base+.52*radius*radial+up*rng.uniform(.64,1.22)
        rod(base,fork,.073,"Birch",4,.042,False)
        for limb in (-1,0,1):
            tip=fork+radial*(.47*radius-.284*abs(limb))+side*limb*rng.uniform(.58,.86)
            tip+=up*(rng.uniform(.54,1.16)+.29*(1-abs(limb)))
            rod(fork,tip,.042,"Bark",3,.014,False)
            for j in range(5):
                f=.18+j*.227
                center=fork.lerp(tip,f)+side*rng.uniform(-.28,.28)+radial*rng.uniform(-.21,.26)
                width=(.743 if j<3 else .522)*rng.uniform(.71,1.16)
                tilt=radial*rng.uniform(-.42,.86)+side*rng.uniform(-.61,.68)
                shade=min(3,max(0,int(.145*k+.34*j+rng.uniform(-.97,1.1))))
                pts=[center+up*.192]
                phase=rng.uniform(0,tau)
                for i in range(10):
                    t=phase+i*tau/10
                    length=width*rng.uniform(.90,1.41)*(.55 if i%2 else 1)
                    direction=V((cos(t),sin(t),0))
                    drop=(.56 if i%2==0 else .174)+direction.dot(tilt)
                    pts.append(center+length*(direction-up*drop)+up*rng.uniform(-.144,.144))
                for i in range(10):
                    tone=min(3,max(0,shade+rng.choice((-1,0,0,0,0,1))))
                    make([pts[0],pts[i+1],pts[1+(i+1)%10]],[(0,1,2)],shades[tone])


def construction():
    rng=random.Random(4319)
    box((0,0,.084),(13.89,10.873,.168),"Macadam",.053)
    for s in BOTH:
        for side in (0,1):
            def wall(i,z):
                return (s*6.83,i,z) if side else (i,s*5.295,z)
            half=5.245 if side else 6.679
            run=int(half*5.45)
            for k in range(run):
                t=(k+.5)/run
                if not side and s<0 and .39<t<.695:
                    continue
                h=rng.uniform(1.402,1.625)
                size=(.102,half*1.94/run,h) if side else (half*1.94/run,.102,h)
                box(wall((t*2-1)*half,.128+h/2),size,rng.choice(["FirWood","Oak","FirWood"]))
            for z in (.378,1.23):
                if not side and s<0:
                    beam(wall(-half,z),wall(-1.51,z),.11,"FirWood")
                    beam(wall(2.66,z),wall(half,z),.11,"FirWood")
                else:
                    beam(wall(-half,z),wall(half,z),.11,"FirWood")
    # Partial stretcher-bond wall, timber work platforms, steel scaffold.
    for k in range(8):
        for j in range(9-k//2):
            box((-5.528+j*.617+.294*(k%2),.22,.294+k*.218),(.591,.371,.201),rng.choice(["Masonry","Masonry","Oak"]),.02)
    for x in [-5.778,-3.489,-1.2,1.089]:
        for y in [2.02,3.76]:
            rod((x,y,.17),(x,y,5.919),.061,S,8)
            for h in (2.389,4.719):
                if x<1:
                    rod((x,y,h),(x+2.289,y,h),.058,S)
                    rod((x,y,h-2.282),(x+2.289,y,h),.039,S)
                    rod((x,y,h),(x+2.289,y,h-2.282),.039,S)
                if y<3:
                    rod((x,y,h),(x,y+1.744,h),.057,S)
    for z in (2.403,4.735):
        for j in range(6):
            box((-2.336,2.138+j*.299,z),(7.363,.281,.094),"Oak")
    for k in range(3):
        for j in range(3):
            box((-4.614+j*.727,-2.3,.396+k*.469),(.698,1.631,.422),"GrayStone",.069)
    for j in range(7):
        for k in range(4):
            box((1.732,-2.212+j*.262,.292+k*.234),(3.3,.244,.217),"PineBox" if j%2 else "Oak")
    for x in (3.443,4.72):
        for y in (1.168,2.444):
            box((x,y,3.889),(.162,.162,7.61),"Excavator")
            for j in range(5):
                z=.245+1.487*j
                if x<4:
                    beam((x,y,z),(x+1.277,y,z+1.487),.099,"Excavator")
                    beam((x,y,z+1.486),(x+1.277,y,z+1.486),.112,"Excavator")
                if y<2:
                    beam((x,y,z+1.487),(x,y+1.276,z),.092,"Excavator")
                    beam((x,y,z+1.486),(x,y+1.276,z+1.486),.112,"Excavator")
    box((4.08,1.796,7.819),(2.11,2.347,.241),S,.06)
    beam((4.076,3.24,7.912),(1.611,-1.018,10.41),.253,"Excavator")
    select("Hoist",(1.611,-1.018,10.41))
    rod((1.611,-1.018,10.41),(1.611,-1.018,4.32),.032,K)
    select("Hook",(1.611,-1.018,4.308))
    torus((1.611,-1.018,4.308),(0,1,0),.215,.079,A)
    select("Geometry")
    crate((4.601,-3.03,.801),1.48)
    crate((5.11,-.832,.827),1.496)


def main():
    for name, fn in [
        ("tram_car", lambda: coach(0,8.58,True)),("supply_truck",truck),
        ("cargo_plane",plane),("parachute_crate",parachute),("rescue_train",train),
        ("citizen_figure",citizen),("street_lamp",lamp),("pine_tree",pine),
        ("birch_tree",birch),("construction_site",construction)
    ]:
        fresh()
        fn()
        export(name)
    (QA/"m2_transport.json").write_text(json.dumps(REPORT, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
