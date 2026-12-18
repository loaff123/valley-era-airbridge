"""Airbridge landmarks. Run in an isolated Blender background session.
Bridge deck at z=0, water z=-4.5 m. Tunnel faces -Y (+Z after Godot import).
"""
from pathlib import Path
from math import pi, sin, cos, sqrt
import json
import random
import struct

import bpy
import bmesh
from mathutils import Vector

PROJECT = Path(__file__).resolve().parents[1]
MODELS = PROJECT / "assets" / "models"
QA = PROJECT.parent / "qa" / PROJECT.name
V = Vector
Z = V((0, 0, 1))
X = V((1, 0, 0))
Y = V((0, 1, 0))
R = random.Random()
MATERIALS = {}
STONE = ("Gneiss", "Ash", "Stone", "WarmStone", "DarkStone")
IRON = ("Oxide", "Firebrick", "Vermilion")
WOOD = ("Oak", "Pine", "Timber")
PALETTE = {
    # sRGB, metallic, roughness, emissive strength
    "Oxide": ("8E352D", .57, .52), "Firebrick": ("AE4535", .45, .51),
    "Vermilion": ("CA513A", .45, .4), "Weld": ("E46B42", .48, .36),
    "Claret": ("612B29", .56, .64), "Cast": ("273838", .68, .54),
    "Girder": ("3A4D52", .68, .47), "Iron": ("49595A", .65, .48),
    "Rail": ("A0A6A0", .82, .23), "Rivet": ("CB7957", .6, .42),
    "Cable": ("212C30", .6, .67), "Tar": ("40494B", .11, .68),
    "Stone": ("9A9388", .0, .88), "Ash": ("837F78", .0, .87),
    "WarmStone": ("ABA18E", .0, .73), "Gneiss": ("797970", .0, .84),
    "DarkStone": ("6E6F6B", .0, .86), "Mortar": ("4C5452", .0, .92),
    "Cream": ("D6C59E", .03, .69), "Brass": ("D5A85D", .42, .49),
    "Saffron": ("E6A435", .44, .45), "Mustard": ("AD631F", .52, .57),
    "Oak": ("A57144", .0, .85), "Pine": ("C3945E", .0, .82),
    "Timber": ("8F6141", .0, .87), "Sleeper": ("553A2B", .0, .86),
    "Glass": ("306160", .35, .19), "Void": ("0B1014", .0, 1),
    "Soot": ("2A2C2D", .1, .89), "Basalt": ("3A4043", .0, .89),
    "Rust": ("85513C", .42, .77), "MatLampGlow": ("FFD396", .0, .26, 4.8),
    "MatWindowGlow": ("9C8065", .1, .28, .35), "RedSignal": ("FF421E", .1, .3, 3.2)
}


def material(key):
    if key not in MATERIALS:
        rgb, metal, rough, *glow = PALETTE[key]
        def linear(x):
            return x / 12.92 if x < .04045 else ((x + .055) / 1.055) ** 2.4
        rgba = [linear(int(rgb[i:i+2], 16) / 255.) for i in (0,2,4)] + [1.]
        m = bpy.data.materials.new(key)
        shader = m.node_tree.nodes.get("Principled BSDF")
        shader.inputs['Base Color'].default_value = rgba
        shader.inputs['Metallic'].default_value = metal
        shader.inputs['Roughness'].default_value = rough
        if glow:
            shader.inputs["Emission Color"].default_value = rgba
            shader.inputs["Emission Strength"].default_value = glow[0]
        m.diffuse_color = rgba
        MATERIALS[key] = m
    return MATERIALS[key]


class Batch:
    """Build disjoint solid parts directly into one mesh with shared material slots."""
    def __init__(self):
        self.verts, self.faces, self.ids, self.slots = [], [], [], {}

    def add(self, verts, faces, mat):
        first = len(self.verts)
        self.verts.extend(verts)
        self.faces.extend(tuple(first+i for i in face) for face in faces)
        self.ids.extend([self.slots.setdefault(mat, len(self.slots))]*len(faces))

    def make(self, name):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.verts, [], self.faces)
        for key in self.slots:
            mesh.materials.append(material(key))
        mesh.polygons.foreach_set("material_index", self.ids)
        assert not mesh.validate(), name
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        return obj


def extrusion(a, b, u, v, profile, mat, taper=1.0):
    # profile wound CCW, u cross v points from a to b
    verts = [end + (x*u + y*v)*size for end, size in ((a,1), (b,taper)) for x,y in profile]
    n = len(profile)
    faces = [tuple(reversed(range(n))), tuple(range(n,2*n))]
    for i in range(n):
        j = (i+1) % n
        faces.append((i,j,j+n,i+n))
    batch.add(verts, faces, mat)


def beam(a, b, width, height, mat, bevel=0, up=Z):
    a,b = V(a),V(b)
    axis = (b-a).normalized()
    if abs(up.dot(axis)) > .999:
        up = X
    u = up.cross(axis).normalized()
    v = axis.cross(u)
    x,y = width*.5, height*.5
    r = min(x*.7, y*.7, bevel)
    contour = [(-x,-y),(x,-y),(x,y),(-x,y)]
    if r > 0:
        contour = [(-x+r,-y),(x-r,-y),(x,-y+r),(x,y-r),
                   (x-r,y),(-x+r,y),(-x,y-r),(-x,-y+r)]
    extrusion(a,b,u,v,contour,mat)


def block(center, size, mat, bevel=0):
    h = X * (size[0]*.5)
    beam(V(center)-h, V(center)+h, size[1],size[2],mat,bevel)


def tube(a, b, radius, mat, n=8, taper=1):
    a,b = V(a), V(b)
    axis = (b-a).normalized()
    u = (X if abs(Z.dot(axis)) > .99 else Z).cross(axis).normalized()
    v = axis.cross(u)
    circle = [(radius*cos(2*pi*i/n),radius*sin(2*pi*i/n)) for i in range(n)]
    extrusion(a,b,u,v,circle,mat,taper)


def chain(pts, radius, mat, n=6):
    for a,b in zip(pts,pts[1:]):
        tube(a,b,radius,mat,n)


def slab(outline, y, d, mat):
    # x,z silhouette ordered counterclockwise as seen from the portal entrance.
    if sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(outline,outline[1:]+outline[:1])) < 0:
        outline = list(reversed(outline))
    extrusion(V((0,y+d/2,0)),V((0,y-d/2,0)),X,Z,outline,mat)


ROCKS = {}
def rubble(c, size, mat=None, subdiv=1):
    if subdiv not in ROCKS:
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.)
        bm.verts.index_update()
        ROCKS[subdiv] = ([v.co.copy() for v in bm.verts],
                         [tuple(v.index for v in f.verts) for f in bm.faces])
        bm.free()
    base, faces = ROCKS[subdiv]
    pts = [V(c)+v*V(size)*R.uniform(.78,1.19) for v in base]
    batch.add(pts,faces,mat or R.choice(STONE))


def lantern(x, y, z, height=4.5):
    # Enamel cast pedestal, swan neck, acorn lamp and stepped reflector.
    direction = -1 if y>0 else 1
    p = lambda oy,h:(x,y+direction*oy,z+h)
    for lo,hi,r,t in [(0,.15,.24,1),(.15,.86,.16,.76),(.86,.95,.19,.63),
                      (.95,height-.35,.09,.72),(height-.42,height-.31,.11,.83)]:
        tube(p(0,lo),p(0,hi),r,"Cast",10,t)
    chain([p(0,height-.36),p(.12,height-.1),p(.32,height),p(.7,height),
           p(.9,height-.12),p(.93,height-.29)],.055,"Cast")
    chain([p(0,height-1.08),p(.48,height-.43),p(.72,height)],.036,"Girder")
    tube(p(.93,height-.57),p(.93,height-.26),.42,"Cast",12,.31)
    tube(p(.93,height-.64),p(.93,height-.57),.44,"Brass",12)
    tube(p(.93,height-.91),p(.93,height-.63),.11,"MatLampGlow",12,2.55)


def pier(x, width=2.5):
    # Chamfered masonry plinth and darker high-water course.
    block((x,0,-3.48),(width-.12,9.2,5.5),"Mortar",.28)
    block((x,0,-5.19),(width+.66,10.0,1.1),"DarkStone",.18)
    for i in range(8):
        level = -4.46+i*.47
        taper = (7-i)*.055
        for s in [-1,1]:
            y = -4.49
            for k in range(10):
                dy = min(4.49-y,R.uniform(1.05,1.83))
                if dy < .06:
                    break
                block((x+s*(width*.5-.18+taper*.5),y+dy/2,level),(.4,dy-.03,.45),
                      "DarkStone" if i==0 else R.choice(STONE),.036)
                y += dy
            for k in range(3):
                w = (width+taper+.08)/3
                block((x+(k-1)*w,s*4.63,level),(w-.025,.36,.446),R.choice(STONE),.044)
    block((x,0,-.93),(width+.42,9.95,.49),"WarmStone",.1)
    for y in [-4.23,4.23]:
        block((x,y,-.654),(1.4,1.16,.19),"Cast",.05)


def roadway(x0, x1, z0, z1):
    # All local offsets in metres so the rail gauge survives broken span rotations.
    def band(y,z,w,h,m,b=0):
        beam((x0,y,z0+z),(x1,y,z1+z),w,h,m,b)
    band(0,-.31,9.87,.46,"Girder",.055)
    band(0,-.08,7.42,.16,"Tar")
    for s in (-1,1):
        band(4.19*s,.014,.98,.23,"Stone",.045)
        band(3.68*s,.076,.17,.27,"WarmStone",.035)
        band(4.78*s,-.22,.32,.69,"Claret",.045)
        band(4.78*s,.077,.52,.097,"Firebrick")
        band(4.78*s,-.51,.49,.08,"Oxide")
        band(3.74*s,-.48,.32,.32,"Cast")
        for z in (.59,1.06):
            band(s*4.54,z,.055,.074,"Cast")
    for y in [1.,2.6]:
        band(y,.018,.18,.052,"Cable")
        band(y,.053,.103,.055,"Rail",.012)
    count = max(1,round(abs(x1-x0)/.82))
    for i in range(count):
        t = (i+.5)/count
        x,z = x0+(x1-x0)*t,z0+(z1-z0)*t
        for s in (-1,1):
            block((x,s*4.54,z+.57),(.062,.069,1.),"Cast")
        if i%2==0:
            block((x,0,z-.462),(.21,10.13,.34),"Cast",.025)
            block((x,0,z+.009),(.62,.089,.016),"Cream")
        block((x,1.8,z+.017),(.18,2.44,.029),"Sleeper")



def riveted_web(a, b, w, mat):
    # A thin central web and raised flange on both sides.
    a,b = V(a),V(b)
    perp = (b-a).normalized().cross(Y)
    beam(a,b,w*.53,w,mat,.028)
    for s in (-1,1):
        d = perp*s*w*.44
        beam(a+d,b+d,w*1.12,w*.17,mat)


def gusset(p, s, color, size):
    x,y,z = p
    h = size*.5
    slab([(x-h,z-.68*h),(x+.66*h,z-h),(x+h,z-.63*h),(x+h,z+.71*h),
          (x+.62*h,z+h),(x-.7*h,z+h),(x-h,z+.57*h)],y+s*.217,.098,color)
    for i in (-1,1):
        for j in (-1,1):
            tube((x+i*h*.62,y+s*.254,z+j*h*.54),
                 (x+i*h*.62,y+s*.302,z+j*h*.54),.046,"Rivet",6)


def chord(a,b,s,mat,repair):
    x0,z0,h0 = a
    x1,z1,h1 = b
    y = s*4.785
    top0,top1 = (x0,y,h0),(x1,y,h1)
    low0,low1 = (x0,y,z0),(x1,y,z1)
    riveted_web(top0,top1,.392,mat)
    riveted_web(low0,top0,.305,mat)
    if x0+x1>0:
        low0,low1,top0,top1 = low1,low0,top1,top0
    riveted_web(low0,top1,.248,mat)
    if repair:
        riveted_web(low1,top0,.175,"Weld")
        for p in (top1, low0):
            block(p,(.85,.498,.63),"Weld",.055)
    gusset((x0,y,h0),s,mat,.752)
    gusset((x0,y,z0),s,"Oxide",.611)


def truss(points, repaired=False):
    for a,b in zip(points,points[1:]):
        roadway(a[0],b[0],a[1],b[1])
        repair = repaired and abs(a[0]+b[0]) < 12
        for s in (-1,1):
            chord(a,b,s,"Vermilion" if repair else R.choice(IRON),repair)
    x,z,h = points[-1]
    for s in (-1,1):
        riveted_web((x,s*4.785,z),(x,s*4.785,h),.305,"Firebrick")
        gusset((x,s*4.785,h),s,"Firebrick",.742)


def broken_end(s):
    # Sheared girders and exposed rebar below a buckled, unsupported deck.
    x0 = s*(4.25 if s==1 else 3.21)
    z = -3.21 if s==1 else -4.16
    points = [(s*14,0,3.02),(s*10.57,-.16,4.07),
              (s*7.24,-1.14,3.22 if s>0 else 2.68),(x0,z,.86 if s>0 else -.97)]
    truss(points)
    for k in (-1,1):
        h = points[-1][2]
        y = k*4.785
        riveted_web((x0,y,h),(x0-s*1.84,y+k*.79,h-1.56),.385,"Oxide")
        riveted_web((x0-s*1.84,y+k*.79,h-1.56),(x0-s*2.01,y+k*.91,h-3.59),.21,"Firebrick")
        riveted_web((x0+s*.14,y,z),(x0-s*1.3,y+.75,z-1.94),.31,"Claret")
        riveted_web((x0+s*3,y,-.91),(x0-.5*s,y+k*.8,z-2.4),.219,"Rust")
        for j in range(3):
            pos = (x0+.2*s,y+.03*j,h-.02*j)
            chain([pos,(x0-2*s,y+.7*k,h-1.7),(x0-2.3*s,y+.7*k-.1*j,h-3.35-j*.45)],.036,"Cable")
    for k in range(26):
        y = R.uniform(-4.4,4.4)
        a = R.uniform(.46,2.34)
        drop = R.uniform(.02,2.83)
        beam((x0+s*.48,y,z-.17),(x0-s*a,y+R.uniform(-.26,.26),z-drop),
             R.uniform(.15,.36),R.uniform(.08,.22),R.choice(["Timber","Cast","Girder","Rust"]))
    for j in (1,2.6):
        chain([(x0,j,z),(x0-1.24*s,j-.08,z-.38),(x0-2.24*s,j-.18,z+.28)],.07,"Rail")


def abutment(s):
    roadway(14*s,21*s,0,0)
    for y in [-4.785,4.785]:
        for i in range(2):
            x = s*(21-i*3.5)
            ax = s*(17.5-i*3.5)
            z0,z1 = 1.09+ .95*i,2.04+.95*i
            riveted_web((x,y,z0),(ax,y,z1),.36,"Oxide")
            riveted_web((x,y,.02),(ax,y,z1),.229,"Firebrick")
            riveted_web((x,y,.02),(x,y,z0),.245,"Oxide")
            gusset((x,y,z0),1 if y>0 else -1,"Oxide",.565)
        lantern(19.97*s,y*.907,.15,4.16)
    pier(14*s)
    block((20.42*s,0,-2.8),(1.17,9.87,4.48),"DarkStone",.15)
    block((20.36*s,0,-.79),(1.28,10.2,.41),"Stone",.081)


def crane():
    global batch
    # Temporary timber trestle and steel-pipe staging below the fractured chords.
    for i in range(11):
        x = -14+2.8*i
        for y in (-7.11,-5.5):
            tube((x,y,-5.44),(x,y,.34),.128,"Timber",8)
            tube((x,y,.42),(x,y,1.5),.048,"Saffron",7)
            for z in [-3.26,-.36,.05]:
                tube((x,y,z),(x,y,z+.17),.154,"Iron",8)
            if i != 10:
                for z in [-2.81,.19,.94,1.52]:
                    beam((x,y,z),(x+2.8,y,z),.097,.1,"Saffron" if z>.42 else "Timber")
                for j in [0,1]:
                    beam((x,y,-3.4+j*3.57),(x+2.8,y,.17-j*3.57),.088,.12,"Pine")
        beam((x,-7.43,.19),(x,-5.15,.19),.23,.19,"Oak")
    for i in range(89):
        block((-14.08+i*.32,-6.32,.343),(.301,R.uniform(1.8,2.1),.145),R.choice(WOOD),.024)
    for x in (-13.72,13.72):
        block((x,-5.46,.218),(2.0,3.4,.242),"Timber",.02)
    for x in [-8.7,7.8]:
        for i in range(4):
            for j in [0,1]:
                a = (x+i*1.4,-7.29-j,0)
                tube(a,(a[0],a[1],4.94),.045,"Iron",6)
            if i < 3:
                for k in range(3):
                    z = .29+k*1.42
                    block((x+i*1.4+.7,-7.8,z),(1.42,1.06,.091),"Pine")
                    tube((x+i*1.4,-8.29,z),(x+(i+1)*1.4,-8.29,z+1.42),.046,"Iron",6)
    # Tower crane rotating head with counterweights, tension stays and cable drum.
    def p(x,y,z):
        return (-13+x*.919-y*.394,-5.7+x*.394+y*.919,z)
    block(p(0,0,-2.34),(2.61,2.55,5.78),"DarkStone",.2)
    for u in (-1,1):
        for v in (-1,1):
            beam(p(u*.8,v*.8,.31),p(u*.8,v*.8,10.21),.173,.166,"Saffron",.027)
        for i in range(6):
            z = .52+i*1.59
            for a,b in [(p(-.8,u*.8,z),p(.8,u*.8,z)),(p(u*.8,-.8,z),p(u*.8,.8,z))]:
                beam(a,b,.115,.124,"Saffron")
                if i%2:
                    a,b = b,a
                beam(a,V(b)+Z*1.59,.102,.106,"Saffron")
    tube(p(0,0,10.1),p(0,0,10.66),1.37,"Mustard",14)
    tube(p(0,0,10.42),p(0,0,10.61),1.45,"Cast",14)
    tower = batch
    batch = Batch()
    beam(p(-5.28,0,10.72),p(2.35,0,10.72),2.08,.3,"Mustard",.048)
    for i in range(3):
        beam(p(-5+i*.58,-1,10.1),p(-5+i*.58,1,10.1),.55,1.7,"Ash",.14)
    beam(p(.46,-1.21,11.6),p(2.26,-1.21,11.6),1.07,1.72,"Saffron",.054)
    beam(p(.54,-1.22,11.83),p(2.32,-1.22,11.83),1.16,.89,"MatWindowGlow",.03)
    beam(p(.33,-1.22,12.54),p(2.44,-1.22,12.54),1.3,.14,"Cast")
    for x in [.55,1.33,2.26]:
        block(p(x,-1.79,11.89),(.097,.11,1.12),"Mustard")
    for v in (-1,1):
        for i in range(3):
            beam(p(-.88+i*.88,.57*v,10.85),p(0,.06*v,15.5),.12,.13,"Saffron")
        beam(p(-.16,.64*v,10.95),p(17.91,.64*v,10.95),.16,.17,"Saffron")
        for i in range(14):
            x = i*1.28
            beam(p(x,.64*v,10.95),p(x+.64,0,12.17),.09,.118,"Saffron")
            beam(p(x+.64,0,12.17),p(x+1.28,.64*v,10.95),.09,.118,"Saffron")
        for x,z in [(-5.1,11.05),(8.4,12.14),(17.46,12.14)]:
            tube(p(x,0,z),p(0,v*.24,15.39),.046,"Cable",6)
    beam(p(0,0,12.14),p(18,0,12.14),.178,.168,"Saffron")
    tube(p(0,0,15.47),p(0,0,15.84),.16,"RedSignal",10)
    beam(p(13.36,0,10.85),p(14.82,0,10.85),1.46,.45,"Mustard")
    for y in [-.3,.3]:
        tube(p(14.1,y,10.86),p(14.1,y,8.54),.04,"Cable")
    tube(p(14.1,-.4,8.34),p(14.1,.4,8.34),.31,"Saffron",10)
    chain([p(14.1,0,8.23),p(14.1,0,7.67),p(14.46,0,7.78),p(14.46,0,7.97)],.081,"Cast")
    batch.make("CraneJib")
    batch = tower


def suspended_span():
    # Distinct node. Visible only during the final lifting operation.
    for s in (-1,1):
        y = 4.56*s
        riveted_web((-4.21,y,2.46),(4.21,y,2.46),.33,"Firebrick")
        riveted_web((-4.21,y,5.12),(4.21,y,5.12),.32,"Weld")
        for i in range(4):
            x = -4.16+i*2.08
            riveted_web((x,y,2.46+i%2*2.66),(x+2.08,y,5.12-i%2*2.66),.234,"Vermilion")
            riveted_web((x,y,2.46),(x,y,5.12),.172,"Weld")
        riveted_web((4.16,y,2.46),(4.16,y,5.12),.16,"Weld")
        for u in [-1,1]:
            tube((.09,-.16,7.75),(u*3.61,y,5.12),.061,"Cable",6)
    for i in range(7):
        beam((-4.2+i*1.4,-4.73,2.34),(-4.2+i*1.4,4.73,2.34),.23,.36,"Girder",.05)
    for y in (-2.44,2.44):
        beam((-4.21,y,2.43),(4.21,y,2.43),.31,.44,"Weld",.04)


def bridge(mode):
    for s in [-1,1]:
        abutment(s)
    if mode in ("broken","scaffold"):
        for s in [-1,1]:
            broken_end(s)
        for i in range(48):
            y = R.uniform(-5.3,5.3)
            x = R.uniform(-1.83,1.67)
            rubble((x,y,-4.16-.2*abs(x)),(R.uniform(.36,1.14),.79,R.uniform(.48,1.42)))
        for i in range(11):
            x = R.uniform(-2.66,2.21)
            y = R.uniform(-5.6,5.6)
            beam((x,y,-4.88),(x+R.uniform(-1,1),y+R.uniform(-1.22,1.41),R.uniform(-3.8,-2.14)),
                 .16,.29,R.choice(IRON),.032)
        if mode=="scaffold":
            crane()
    else:
        points = [(-14+3.5*i,0,3.02+2.18*(1-((i-4)/4)**2)) for i in range(9)]
        truss(points,mode=="fixed")
        # Open overhead. Low trusses must not obstruct the tram pantograph.
        for y in (1.8,):
            for x in (-14,14):
                beam((x,4.78,2.42),(x,4.78,5.36),.14,.14,"Cast")
                beam((x,4.78,5.32),(x,y-.4,5.32),.1,.12,"Girder")
                beam((x,4.78,4.34),(x,y+.48,5.32),.08,.078,"Cast")
                tube((x,y,5.32),(x,y,5.08),.076,"Cream",8)
            chain([(-14+i*1.75,y,5.09-.19*sin(i*pi/16)) for i in range(17)],.029,"Cable",5)



def tunnel(opened):
    r = 3.63
    spring = 4.68
    def polar(a, rr):
        return (rr*cos(a), spring+rr*sin(a))
    # Deep lined passage. Portal opening is geometric, unobstructed after clearance.
    block((0,11,-.31),(15.2,23,.55),"Basalt")
    block((0,21,4.87),(8.1,.35,10.5),"Void")
    for s in (-1,1):
        block((s*(r+.25),10,2.24),(.5,20,4.96),"Basalt")
    for i in range(21):
        t = pi*i/21
        u = pi*(i+1)/21
        slab([polar(t,r),polar(t,r+.48),polar(u,r+.48),polar(u,r)],10,20,"Soot")
        for y in [1.8,5.66,9.5]:
            slab([polar(t,r-.14),polar(t,r+.03),polar(u,r+.03),polar(u,r-.14)],y,.28,"Cast")
        slab([polar(t,r),polar(t,r+1.43),polar(u,r+1.43),polar(u,r)],.05,1.9,"Mortar")
        # Two concentric rings of individually fitted voussoirs and keystone.
        for lo,hi,m in [(r,r+.24,"WarmStone"),(r+.253,r+1.16,R.choice(STONE[:4])),(r+1.19,r+1.46,"WarmStone")]:
            if i==10 and hi>r+.3:
                m="Cream"
                hi+=.28
            slab([polar(t+.002,lo),polar(t+.002,hi),polar(u-.002,hi),polar(u-.002,lo)],
                 -.61-(.18 if i==10 else 0),1.09+R.uniform(-.027,.023),m)
    def start_x(z):
        return sqrt(max(0,(r+1.38)**2 - max(0,z-spring)**2))
    # Stone spandrels and coursed wing walls. No full box behind the opening.
    for s in (-1,1):
        for j in range(21):
            z0,z1 = j*.514-.1,j*.514+.402
            a,b = start_x(z0),start_x(z1)
            if j==19:
                b=0
            if max(a,b) < .035:
                a=b=0
            end = max(a,b) + R.uniform(.77,1.26)
            slab([(s*a,z0),(s*end,z0),(s*end,z1),(s*b,z1)],.94,3.64,R.choice(STONE))
            while end<7.51:
                dx = min(7.6-end,R.uniform(.73,1.74))
                block((s*(end+dx/2),.92,(z0+z1)/2),(dx-.02,3.6+R.uniform(-.064,.064),.499),R.choice(STONE),.034)
                end += dx
        for j in range(9):
            h = (j+.5)*spring/9
            block((s*(r+.73),-.361,h),(1.465,1.483,spring/9-.02),R.choice(STONE[:3]),.042)
            block((s*(r+.085),-.57,h),(.188,1.25,spring/9-.026),"WarmStone",.022)
        block((s*(r+.714),-.48,spring-.069),(1.79,1.68,.29),"Cream",.059)
        block((s*(r+.747),-.62,.38),(1.76,1.45,.83),"Ash",.084)
        for j in range(16):
            length = 3.35-j*.126
            block((s*6.75,-length/2+.186,.33+j*.673),(1.54,length,.65),R.choice(STONE),.053)
        block((s*6.75,-1.148,.52),(2.05,4.55,1.21),"Gneiss",.136)
        block((s*6.75,-1.158,1.19),(2.15,4.57,.24),"WarmStone",.053)
        block((s*6.75,-.43,11.31),(2.16,2.03,1.35),"Stone",.084)
        block((s*6.75,-.43,12.03),(2.38,2.37,.33),"WarmStone",.06)
        # Riveted hazard marker and caged lamps.
        block((s*5.47,-1.04,2.14),(.57,.22,3.69),"Cast",.02)
        for j in range(6):
            x,z = s*5.47,.48+j*.553
            slab([(x-.28,z),(x+.28,z+.25),(x+.28,z+.52),(x-.28,z+.27)],-1.168,.045,"Saffron")
        block((s*4.43,-1.17,3.47),(.68,.38,1.69),"Cast",.082)
        for j in range(2):
            z = 3.14+j*.69
            m = ("MatLampGlow" if j==0 else "Soot") if opened else ("RedSignal" if j else "Soot")
            tube((s*4.43,-1.31,z),(s*4.43,-1.59,z),.224,m,12)
            block((s*4.43,-1.49,z+.235),(.58,.42,.061),"Cast",.014)
        chain([(s*4.43,-1.14,4.29),(s*4.43,-1.16,4.92),(s*4.94,-1.23,5.94),
               (s*5.61,-1.25,5.93),(s*6.75,-2.16,5.98)],.054,"Cable")
        if opened:
            for y in (-1.48,2.13,6.,10.12):
                x=s*(4.15 if y<0 else 3.17)
                block((x,y,5.33),(.78,.75,.28),"Cast",.06)
                block((x,y-.19,5.07),(.541,.53,.38),"MatLampGlow",.091)
                block((x,y-.15,4.85),(.62,.61,.12),"Cast",.033)
    block((0,.8,10.78),(15.85,4.25,.44),"WarmStone",.069)
    block((0,.8,11.14),(15.26,3.73,.47),"Ash",.059)
    block((0,.8,11.5),(15.58,3.88,.22),"Stone",.058)
    # Cast enamel crest, downswept wings and wheat motif.
    block((0,-1.21,10.35),(5.91,.43,1.43),"Cast",.04)
    block((0,-1.47,10.35),(5.64,.18,1.24),"Oxide",.04)
    for s in [-1,1]:
        for j in range(3):
            end = 2.7-.24*j
            beam((s*.88,-1.597,10.69-j*.29),(s*end,-1.597,10.69-j*.29),.08,.136,"Brass",.022)
    tube((0,-1.58,10.34),(0,-1.68,10.34),.78,"Cream",24)
    beam((-.42,-1.718,9.94),(.43,-1.718,10.74),.046,.074,"Firebrick")
    for j in range(4):
        x=-.29+j*.146
        for dx,dz in ((-.06,.25),(.25,-.06)):
            beam((x,-1.74,10.34+x),(x+dx,-1.74,10.34+x+dz),.06,.115,"Firebrick",.026)
    for j in range(30):
        block((0,-4.1+j*.824,.027),(3.28,.31,.148),"Sleeper",.027)
    for s in [-1,1]:
        beam((s*.9,-4.5,.14),(s*.9,20,.14),.132,.156,"Rail",.025)
    if not opened:
        for i in range(49):
            x=R.uniform(-3.48,3.48)
            z=R.uniform(.7,7.64-.159*x*x)
            size=R.uniform(1.09,1.96)
            rubble((x,1.23+.24*z,z),(size,size*.83,size),R.choice(["Gneiss","Basalt","DarkStone"]),2)
        for i in range(89):
            y=R.uniform(-4.35,1.56)
            size=(.54+(y+4.35)*.097)*R.uniform(.25,1.42)
            rubble((R.uniform(-3.86,3.87),y,.24+size*.5),(size,size,size*1.33),None,1)
        for i in range(12):
            x=R.uniform(-3.7,3.7)
            beam((x,-3.15,.3),(x+R.uniform(-1.2,1.2),R.uniform(-3.03,-.22),R.uniform(1.38,3.49)),
                 .238,.289,R.choice(["Timber","Iron","Sleeper"]),.023)
        for s in (-1,1):
            chain([(s*3.22,-.31,5.53),(s*2,-.33,4.68),(s*.76,-.45,4.12),(s*.63,-.48,3)],.071,"Cable")


def export_model(name, mode):
    global batch
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)
    batch = Batch()
    R.seed(180518 if mode in ("broken","scaffold") else 581208)
    if name.startswith("bridge_"):
        bridge(mode)
    else:
        tunnel(mode == "open")
    batch.make("Structure")
    if mode == "scaffold":
        batch = Batch()
        suspended_span()
        batch.make("LiftSpan")
    path = MODELS / (name+".glb")
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=True,
        export_animations=False, export_cameras=False, export_lights=False,
        export_texcoords=False, export_normals=True, export_materials="EXPORT")
    raw = path.read_bytes()
    assert raw[:4]==b"glTF" and struct.unpack_from("<I",raw,8)[0]==len(raw)
    doc = json.loads(raw[20:20+struct.unpack_from("<I",raw,12)[0]])
    groups=[p for mesh in doc["meshes"] for p in mesh["primitives"]]
    triangulation=[doc["accessors"][p["indices"]]["count"] for p in groups]
    assert all(n>0 and n%3==0 for n in triangulation)
    slots=[m["name"] for m in doc["materials"]]
    nodes=[n["name"] for n in doc["nodes"]]
    assert mode != "scaffold" or {"LiftSpan","CraneJib"}.issubset(nodes)
    bounds=[doc["accessors"][p["attributes"]["POSITION"]] for p in groups]
    size=[round(max(a["max"][i] for a in bounds)-min(a["min"][i] for a in bounds),3) for i in range(3)]
    rows = {"triangles":sum(triangulation)//3, "vertices":sum(a["count"] for a in bounds),
            "size_xyz":size, "materials":slots, "nodes":nodes, "bytes":len(raw)}
    print("LANDMARK",name,rows["triangles"],size,nodes,flush=True)
    return rows


def main():
    if not bpy.app.background:
        raise RuntimeError("Use a separate Blender --background process")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATERIALS.clear()
    MODELS.mkdir(exist_ok=True, parents=True)
    QA.mkdir(exist_ok=True, parents=True)
    names = ["bridge_north","bridge_south_broken","bridge_south_scaffold",
             "bridge_south_fixed","tunnel_portal_blocked","tunnel_portal_open"]
    results = {name:export_model(name, name.rsplit("_",1)[-1]) for name in names}
    (QA / "m2_landmarks.json").write_text(json.dumps(results,indent=2),encoding="utf-8")


if __name__ == "__main__":
    main()

