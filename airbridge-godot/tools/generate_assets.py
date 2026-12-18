"""Qingyu Valley assets. Run in Blender 5.1 background mode, factory startup.
  blender -b --factory-startup --python-exit-code 1 -P generate_assets.py
  Optional -- buildings / transport / landmarks to export a single family.
All measurements in metres. Blender -Y maps to Godot +Z.
"""
import bpy
from pathlib import Path
from mathutils import Vector, Euler
from math import pi, tau, sin, cos, atan2, hypot
import numpy as np
import json, runpy, sys, random, struct

HERE = Path(__file__).resolve().parent
DEST = HERE.parent / "assets" / "models"
QA = HERE.parents[1] / "qa" / "airbridge-godot"
DEST.mkdir(exist_ok=True,parents=True)
QA.mkdir(exist_ok=True,parents=True)
palette = {
    "Brick":"b76048", "Plaster":"e0d2b6", "Stone":"958979",
    "RoofSlate":"445663","RoofRed":"a84632", "Oak":"ab7041", "Pine":"d69f5b",
    "Iron":"2a3436","Steel":"64757a","Brass":"cda65e","Soot":"211f22","Coal":"35373a",
    "Cream":"f3e1b8","Red":"bd3728","Teal":"286163","Yellow":"ea9c25",
    "WindowGlow":"f4b253","Glass":"69ccc4","Firelight":"ffac34","Plant":"54752f","Lime":"87a83f",
    "Bag":"d1b68a","Canvas":"686943","Crust":"eb9541","Rust":"8a422b","White":"fff7db"
}
scales = {"Brick":(3.6,3.52),"Stone":(5.0,3.2),"RoofSlate":(3.8,3.8),
          "RoofRed":(3.8,3.8),"Oak":(2.5,2.5),"Plaster":(4.8,4.8)}
mats = {}
def srgb(c):
    return np.array([int(c[i:i+2],16)/255 for i in (0,2,4)],dtype=np.float32)

def texture(key,base):
    """A tileable running bond, natural variations in each course, ash and mortar."""
    rng = np.random.default_rng(list(palette).index(key)+68)
    n = 512
    y,x=np.indices((n,n),dtype=np.float32)/n
    def noise(s):
        grid=rng.uniform(-1,1,(s,s))
        a=(s*x).astype(int)
        b=(s*y).astype(int)
        fx,fy=s*x-a,s*y-b
        return sum(grid[(b+j)%s,(a+i)%s]*(fx if i else 1-fx)*(fy if j else 1-fy)
                   for i in (0,1) for j in (0,1))
    grain=noise(7)*.08+noise(37)*.09+rng.normal(0,.044,x.shape)
    if key=="Oak":
        grain+=.11*np.sin(x*100*tau+noise(6)*2)+.1*noise(15)
    if key in ["Plaster","Oak"]:
        rgb=base*(1+grain[...,None])
    else:
        nx,ny={"Stone":(5,7),"Brick":(8,16)}.get(key,(11,12))
        u=x*nx+.013*noise(19)
        v=y*ny+.023*noise(18)
        u+=.5*(np.floor(v)%2)
        fx,fy=u%1,v%1
        grain+=rng.uniform(-.17,.11,(ny,nx))[np.floor(v).astype(int)%ny,np.floor(u).astype(int)%nx]
        edge=np.minimum(np.minimum(fx,1-fx),np.minimum(fy,1-fy)*(.52 if key=="Brick" else 1))
        if key.startswith("Roof"):
            grain += .14*fy-.21*(fy>.93)+.09*np.cos(tau*fx)
            grout=base*.4
        else:
            grout=srgb("957967" if key=="Brick" else "665f56")
            grain+=.13*(fy>.93)-.10*(fy<.09)
        weight=np.clip((edge-.011)*62,0,1)[...,None]
        rgb=base*(1+grain[...,None])*weight+grout*(.97+grain[...,None]*.6)*(1-weight)
    rgb=np.clip(rgb,0,1)
    rgba=np.ones((n,n,4),dtype=np.float32)
    rgba[:,:,:3]=rgb
    image=bpy.data.images.new("QY_"+key,n,n,alpha=False)
    image.pixels.foreach_set(rgba.ravel())
    image.file_format="PNG"
    image.update()
    image.pack()
    return image

def material(key):
    if key in mats:
        return mats[key]
    m=bpy.data.materials.new("Mat"+key)
    p=m.node_tree.nodes.get("Principled BSDF")
    color=srgb(palette[key])
    c=tuple(color**2.2)+(1.,)
    m.diffuse_color=c
    p.inputs["Base Color"].default_value=c
    p.inputs["Roughness"].default_value=.72
    if key in scales:
        node=m.node_tree.nodes.new("ShaderNodeTexImage")
        node.image=texture(key,color)
        m.node_tree.links.new(node.outputs["Color"],p.inputs["Base Color"])
    if key in ("Iron","Steel","Brass","Teal","RoofSlate"):
        p.inputs["Metallic"].default_value=.34
        p.inputs["Roughness"].default_value=.44
    if key=="Glass":
        p.inputs["Alpha"].default_value=.46
        p.inputs["Roughness"].default_value=.22
        m.surface_render_method="BLENDED"
    if key in ("WindowGlow","Firelight"):
        p.inputs["Emission Color"].default_value=c
        p.inputs["Emission Strength"].default_value=3.0 if key=="Firelight" else .5
    mats[key]=m
    return m

class Parts:
    """Build static parts in one indexed mesh. Only movable components become nodes."""
    def __init__(self,name):
        self.name=name
        self.vertices=[]
        self.faces=[]
        self.keys=[]
    def add(self,v,faces,key):
        base=len(self.vertices)
        self.vertices.extend(v)
        for f in faces:
            self.faces.append(tuple(base+i for i in f))
            self.keys.append(key)
    def mesh(self):
        mesh=bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.vertices,[],self.faces)
        mesh.update()
        if mesh.validate(verbose=True):
            raise ValueError("invalid geometry: "+self.name)
        idx={}
        for key in dict.fromkeys(self.keys):
            idx[key]=len(idx)
            mesh.materials.append(material(key))
        mesh.polygons.foreach_set("material_index",np.array([idx[k] for k in self.keys],dtype=np.int32))
        uv=mesh.uv_layers.new(name="Masonry")
        # Box-projection UVs for walls, gables, flashing, dressed stones and slates.
        coords=np.empty((len(mesh.loops),2),np.float32)
        points=np.asarray(self.vertices,dtype=np.float32)
        for face,key in zip(mesh.polygons,self.keys):
            a,b,c=map(abs,face.normal)
            w,h=scales.get(key,(2,2))
            i,j=(1,2) if a>max(b,c) else (0,2) if b>c else (0,1)
            for l,v in zip(face.loop_indices,face.vertices):
                coords[l]=(points[v,i]/w,points[v,j]/h)
        uv.data.foreach_set("uv",coords.ravel())
        obj=bpy.data.objects.new(self.name,mesh)
        bpy.context.collection.objects.link(obj)
        obj.select_set(True)
        bpy.context.view_layer.objects.active=obj
        return obj

def stack(rings,mat,closed=True):
    n=len(rings[0])
    last=n*(len(rings)-1)
    faces=[(k+i,k+(i+1)%n,k+n+(i+1)%n,k+n+i)
           for k in range(0,last,n) for i in range(n)]
    if closed:
        faces.extend([tuple(reversed(range(n))),tuple(range(last,last+n))])
    part.add([p for r in rings for p in r],faces,mat)

def box(m,x,y,z,w,d,h,b=0,rot=None):
    a,c,f=w/2,d/2,h/2
    def p(i,j,k):
        if rot:
            i,j,k=rot@Vector((i,j,k))
        return (x+i,y+j,z+k)
    if b:
        b=min(b,a*.75,c*.75,f*.75)
        rings=[]
        for k,off in [(-f,b*.65),(-f+b,0),(f-b,0),(f,b*.65)]:
            u,v=a-off,c-off
            rings.append([p(i,j,k) for i,j in [(-a+b,-v),(a-b,-v),(u,-c+b),(u,c-b),
                                                 (a-b,v),(-a+b,v),(-u,c-b),(-u,-c+b)]])
    else:
        rings=[[p(-a,-c,k),p(a,-c,k),p(a,c,k),p(-a,c,k)] for k in (-f,f)]
    stack(rings,m)

def rod(m,a,b,r,t=None,n=10):
    d=Vector(b)-Vector(a)
    q=d.to_track_quat("Z","Y")
    rings=[]
    for p,s in ((a,r),(b,r if t is None else t)):
        rings.append([Vector(p)+q@Vector((s*cos(i*tau/n),s*sin(i*tau/n),0)) for i in range(n)])
    stack(rings,m)

def cyl(m,x,y,z,r,h,t=None,n=12):
    rod(m,(x,y,z-h/2),(x,y,z+h/2),r,t,n)

def beam(m,a,b,w,d=None):
    delta=Vector(b)-Vector(a)
    c=(Vector(a)+Vector(b))*.5
    box(m,*c,w,d or w,delta.length,rot=delta.to_track_quat("Z","Y"))

def ball(m,x,y,z,w,d,h,n=9,tumble=0):
    rings=[]
    for angle in (-1.29,-.59,0,.59,1.29):
        row=[]
        for i in range(n):
            a=i*tau/n
            k=cos(angle)*(1+random.uniform(-tumble,tumble))*.5
            row.append((x+w*cos(a)*k,y+d*sin(a)*k,z+sin(angle)*h/2))
        rings.append(row)
    stack(rings,m)
    
def gable(x,y,z,w,d,lift,mat="Brick",roof="RoofSlate"):
    a,b=w/2,d/2
    part.add([(x+i,y+j,z+k) for i in (-a,a) for j,k in [(-b,0),(b,0),(0,lift)]],
             [(2,1,0),(3,4,5),(0,1,4,3),(0,3,5,2),(1,2,5,4)],mat)
    for s in (-1,1):
        rot=Euler((-s*atan2(lift,b),0,0)).to_matrix()
        length=hypot(b,lift)
        box(roof,x,y+s*b/2,z+lift/2+.045,w+.48,length+.38,.18,.03,rot)
        # Proud tile courses catch the sun even at overview distance.
        for j in range(round(length/.57)):
            u=j/round(length/.57)
            box(roof,x,y+s*(b*u+.035),z+lift*(1-u)+.15,w+.49,.086,.055,rot=rot)
        box("Iron",x,y+s*(b+.2),z-.09,w+.59,.12,.19)
        for t in (-1,1):
            beam("Steel",(x+t*(a+.25),y,z+lift+.11),(x+t*(a+.25),y+s*(b+.19),z),.13,.2)
    rod(roof,(x-a-.28,y,z+lift+.17),(x+a+.28,y,z+lift+.17),.14)

def body(x,y,w,d,h,mat="Brick",lift=1.9,roof="RoofSlate"):
    box("Stone",x,y,.43,w+.22,d+.22,.86,.07)
    box(mat,x,y,(h+.72)/2,w,d,h-.72,.055)
    box("Cream" if mat=="Plaster" else "Stone",x,y,.89,w+.32,d+.32,.17,.038)
    box("Oak",x,y,h-.1,w+.24,d+.24,.2,.025)
    if lift:
        gable(x,y,h,w,d,lift,mat,roof)

def window(x,y,z,w,h,side=0,back=False,lit=True,cross=2):
    """Window projected on XZ or YZ; local positive depth goes out of the wall."""
    def panel(m,u,v,k,a,b,c,bevel=0):
        if side:
            box(m,x+v*side,y+u,z+k,b,a,c,bevel)
        else:
            box(m,x+u,y+(v if back else -v),z+k,a,b,c,bevel)
    panel("Iron",0,.038,0,w+.2,.145,h+.18)
    panel("WindowGlow" if lit else "Teal",0,.121,0,w,.034,h)
    for i in range(1,cross):
        panel("Oak" if cross==2 else "Iron",w*(i/cross-.5),.16,0,.06,.08,h)
    for t in ([.1] if h<2 else [-.16,.18]):
        panel("Iron",0,.16,h*t,w,.085,.06)
    panel("Stone",0,.125,-h/2-.11,w+.41,.39,.155)
    panel("Stone",0,.1,h/2+.12,w+.33,.28,.16)

def door(x,y,z=0,w=1.5,h=2.6):
    box("Stone",x,y-.08,z+h/2,w+.42,.21,h+.31,.035)
    box("Teal",x,y-.202,z+h/2,w,.09,h,.018)
    for s in (-1,1):
        box("WindowGlow",x+s*w*.224,y-.26,z+h*.72,w*.38,.04,h*.32)
        box("Iron",x+s*w*.224,y-.29,z+h*.72,w*.38,.04,.053)
        box("Iron",x+s*w*.224,y-.29,z+h*.29,w*.39,.04,h*.32)
        box("Teal",x+s*w*.224,y-.315,z+h*.29,w*.34,.027,h*.288)
        box("Brass",x+s*.12,y-.37,z+h*.47,.06,.12,.24)
    for i in range(2):
        box("Stone",x,y-.46+.16*i,z+.07+i*.15,w+.62-.16*i,.84-.32*i,.15,.025)

def stack_brick(x,y,h,r=.94):
    cyl("Stone",x,y,.65,r*1.5,1.3,n=16)
    cyl("Brick",x,y,h/2+.3,r,h-.6,.68*r,24)
    for k in (.15,.33,.55,.71,.87,.97):
        cyl("Iron",x,y,k*h,r*(1-k*.32)+.058,.1,n=24)
    cyl("Cream",x,y,h-.34,r*.73,.32,n=24)
    cyl("Brick",x,y,h-.11,r*.88,.26,n=24)
    cyl("Soot",x,y,h+.03,r*.56,.03,n=24)
    for z in np.arange(.5,h-.3,.48):
        a=y+r*(1-z/h*.32)
        rod("Iron",(x-.19,a+.085,z),(x+.19,a+.085,z),.03,n=6)

def lamp(x,y,z):
    rod("Iron",(x,y,z+.25),(x,y-.66,z+.38),.054)
    cyl("Iron",x,y-.66,z+.2,.06,.37)
    cyl("Teal",x,y-.66,z,.37,.24,.1)
    ball("Firelight",x,y-.66,z-.16,.35,.35,.31)


def housing(variant):
    plaster=variant=="b"
    w,d,h=(10.2,6.46,9.62) if plaster else (10.2,6.46,8.3)
    material="Plaster" if plaster else "Brick"
    body(0,.22,w,d,h,material,lift=2.15)
    for i in range(3 if plaster else 2):
        level=i*(3.02 if plaster else 3.48)+2.31
        for a in (-1,1):
            fy=.22+a*d/2
            for j in range(5):
                x=(j-2)*2.04
                if i==0 and j==2 and a<0:
                    door(x,fy,0,1.48,2.96)
                    box("RoofSlate",x,fy-.54,3.33,2.55,1.28,.17,.04,Euler((.14,0,0)).to_matrix())
                else:
                    window(x,fy,level,1.15,1.76,back=a>0,lit=random.random()>.18)
            for j in range(3):
                window(a*w/2,.22+(j-1)*2.26,level,1.16,1.74,a,lit=random.random()>.18)
            if not i:
                box("Stone",0,fy-.022*a,h-.33,w+.15,.28,.23)
        if i>0:
            for bx in ([-2.04,2.04] if plaster else [0]):
                bw=2.34 if plaster else 5.9
                fy=.22-d/2
                floor=level-1.01
                box("Stone",bx,fy-.52,floor,bw,1.18,.16,.037)
                for a in (-1,1):
                    box("Iron",bx+a*(bw/2-.03),fy-.57,floor+.88,.07,1.11,.067)
                    beam("Iron",(bx+a*bw*.39,fy,floor-.7),(bx+a*bw*.39,fy-.92,floor-.06),.12)
                box("Iron",bx,fy-1.09,floor+.88,bw,.082,.082)
                for px in np.linspace(-bw/2,bw/2,int(bw*5)):
                    box("Iron",bx+px,fy-1.09,floor+.46,.042,.05,.85)
    for a in (-1,1):
        window(a*w/2,.22,h+.58,.91,.72,a,lit=False)
        px=a*(w/2-.21)
        cyl("Steel",px,.22+d/2+.14,h*.5,.075,h, n=7)
        cyl("Steel",px,.22-d/2-.14,h*.5,.075,h,n=7)
        for z in (1.06,4.01,7.14):
            cyl("Iron",px,.22-d/2-.14,z,.11,.078,n=7)
        if plaster and a>0:
            for u,v in ((-4.45,1.16),(3.77,4.12),(1.6,7.21)):
                for row in range(3):
                    box("Brick",u+.096*row,.22-d/2-.014,v+.221*row,1.18-.32*row,.036,.23)
        x,y=a*3.31,-.88*a
        box("Brick",x,y,h+1.7,.82,.85,2.48,.045)
        box("Stone",x,y,h+2.91,1.0,.98,.28,.036)
        cyl("Rust",x,y,h+3.24,.26,.35)
        cyl("Soot",x,y,h+3.42,.23,.03)
        if not plaster:
            for b in (-1,1):
                dx=a*2.17
                dy=b*1.91
                box("Plaster",dx,dy,h+1.11,1.42,1.65,1.5)
                window(dx,dy+b*.825,h+1.33,.81,.7,back=b>0)
                box("RoofSlate",dx,dy,h+1.92,1.74,2,.17,.03)

def dial_number(x,y,z,label):
    """Convert the local Blender font to a mesh so the clock needs no font at runtime."""
    curve=bpy.data.curves.new("Dial","FONT")
    curve.body=label
    curve.size=.236
    curve.align_x="CENTER"
    curve.align_y="CENTER"
    curve.resolution_u=3
    curve.extrude=.003
    obj=bpy.data.objects.new("Ink",curve)
    bpy.context.collection.objects.link(obj)
    geo=bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    part.add([(x+v.co.x,y-v.co.z,z+v.co.y) for v in geo.vertices],
             [tuple(f.vertices) for f in geo.polygons],"Iron")
    bpy.data.meshes.remove(geo)
    bpy.data.objects.remove(obj,do_unlink=True)
    bpy.data.curves.remove(curve)

def clock(x,y,z):
    global part
    def disc(m,r,d):
        rod(m,(x,y,z),(x,y-d,z),r,n=48)
    disc("Iron",1.045,.27)
    disc("Brass",.98,.292)
    disc("Cream",.92,.308)
    for i in range(60):
        a=i*tau/60
        q=.766 if i%5==0 else .83
        beam("Iron",(x+sin(a)*q,y-.331,z+cos(a)*q),
             (x+sin(a)*.88,y-.331,z+cos(a)*.88),.061 if q<.8 else .028)
        if i%5==0:
            dial_number(x+sin(a)*.655,y-.332,z+cos(a)*.655,str(i//5 or 12))
    # Both hands turn about the same spindle. The dial reads 12:00 in the bind pose.
    body_part=part
    for name,length,width,depth in (("HourHand",.55,.105,-.014),("MinuteHand",.76,.065,-.057)):
        part=Parts(name)
        box("Soot",0,depth,length*.39,width,.028,length*.96,.011)
        box("Soot",0,depth,length*.91,width*.56,.027,.18*length,.009)
        hand=part.mesh()
        hand.location=(x,y-.37,z)
    part=body_part
    rod("Red",(x,y-.354,z),(x,y-.486,z),.099)

def serving_line():
    # Eaves protect the bread without obscuring the open frontage or flue.
    slope=Euler((.135,0,0)).to_matrix()
    box("RoofSlate",-2.02,-2.04,9.035,10.71,3.76,.144,.029,slope)
    for x in np.linspace(-7.28,3.24,15):
        box("Steel",x,-2.04,9.126,.044,3.77,.056,rot=slope)
    box("Brass",-2.02,-3.91,8.776,10.8,.126,.129,.026)
    box("Oak",-2.02,-3.76,8.637,10.72,.185,.158,.037)
    for x in (-7.16,-2.88,3.11):
        box("Iron",x,-3.49,7.53,.108,.119,2.23)
        beam("Iron",(x,-3.49,8.18),(x,-2.61,8.89),.088)
        box("Oak",x,-2.01,8.872,.138,3.52,.137,rot=slope)
    box("Brick",-2.03,-.845,8.607,10.46,.198,.889)
    box("Firelight",-2.03,-3.07,8.755,9.78,.084,.045)
    # Enamel stock pots on separate hotplates, two open and one lidded.
    box("Steel",2.02,-2.25,6.342,2.13,1.72,.842,.047)
    box("Oak",2.02,-2.25,6.79,2.19,1.78,.159,.035)
    for i,x in enumerate((1.31,2.02,2.73)):
        h=(.42,.65,.52)[i]
        lip=6.97+h
        cyl("Iron",x,-2.73,6.898,.317,.067,n=16)
        cyl("Firelight",x,-2.73,6.951,.239,.056,n=16)
        cyl("Cream" if i!=1 else "Rust",x,-2.73,6.97+h*.5,.231,h,.279,18)
        cyl("Iron",x,-2.73,lip,.29,.061,n=18)
        for sign in (-1,1):
            box("Soot",x+sign*.288,-2.73,lip-.103,.109,.158,.063,.016)
        if i==1:
            cyl("Steel",x,-2.73,lip+.068,.295,.093,.141,18)
            cyl("Iron",x,-2.73,lip+.146,.071,.084)
        else:
            cyl("Crust",x,-2.73,lip+.031,.245,.016,n=16)
            rod("Oak",(x,-2.73,lip+.04),(x+.156,-2.672,lip+.426),.031)
    # Utensils: hanging copper pans and ladles on a service rail.
    rod("Steel",(1.02,-1.87,8.25),(3.07,-1.87,8.25),.042)
    for i,x in enumerate((1.22,1.64,2.04,2.42,2.84)):
        h=7.74+.117*(i%2)
        rod("Iron",(x,-1.87,h),(x,-1.87,8.29),.038)
        size=.181 if not i%2 else .114
        rod("Brass",(x,-1.84,h),(x,-1.94,h),size,n=16)
        rod("Rust",(x,-1.94,h),(x,-1.967,h),size*.77,n=16)

def wheat(x,y,z):
    # Enamel badge: a stamped red ear of grain with relief rivets.
    box("Iron",x,y,z,6.97,.22,1.48,.044)
    box("Cream",x,y-.12,z,6.72,.15,1.31,.045)
    for dx in (-3.18,3.18):
        for dz in (-.51,.51):
            rod("Brass",(x+dx,y-.19,z+dz),(x+dx,y-.224,z+dz),.044)
    beam("Red",(x-2.16,y-.24,z-.22),(x+1.84,y-.24,z+.16),.065)
    for i in range(6):
        for a in (-1,1):
            x0=x-1.48+i*.47
            z0=z+(x0-x)*.08
            verts=[(x0,y-.24,z0),(x0+.30,y-.24,z0+.26*a),(x0+.66,y-.24,z0+.35*a),
                   (x0+.36,y-.24,z0+.093*a)]
            part.add(verts,[(3,2,1,0) if a>0 else (0,1,2,3)],"Red")
    for dx in (-2.56,2.46):
        box("Red",x+dx,y-.226,z,.66,.037,.085)

def bake_rack(x,y,z):
    for a in (-1,1):
        for b in (-1,1):
            box("Iron",x+a*1.74,y+b*.43,z+1.19,.074,.072,2.36)
    for j in range(4):
        box("Oak",x,y,z+.39+j*.52,3.55,.91,.084)
        box("Brass",x,y-.47,z+.39+j*.52,3.6,.07,.135)
        for i in range(6):
            ball("Crust",x-1.39+i*.56,y,z+.59+j*.52,.5,.84,.33,7,.06)

def canteen():
    global part
    # Full-depth bakery, front serving wing with inset counter.
    body(0,1.79,14.84,5.51,6.0,"Brick",2.19)
    for i in range(6):
        window(-5.92+i*2.36,4.545,3.0,1.47,2.81,back=True,cross=3)
    for a in (-1,1):
        for i in range(2):
            window(a*7.42,.52+2.6*i,2.97,1.73,2.84,a,cross=3)
        window(a*7.42,1.79,6.68,1.11,.86,a)
    for x,w in [(-6.5,2),(4.5,6)]:
        box("Brick",x,-2.17,2.9,w,2.66,5.8,.048)
        box("Stone",x,-2.17,.48,w+.17,2.84,.96,.025)
    box("Brick",0,-2.17,4.72,15.064,2.738,2.24)
    box("Stone",-2,-2.17,.56,7.01,2.66,1.12,.04)
    box("Oak",-2,-3.55,1.19,7.4,.81,.19,.03)
    box("Firelight",-2,-3.82,1.298,6.96,.055,.042)
    for x in (-7.29,-5.68,1.68,7.29):
        box("Brick",x,-3.56,3.14,.39,.28,5.48,.026)
        box("Stone",x,-3.61,.59,.58,.49,1.19,.037)
        box("Stone",x,-3.55,5.67,.53,.47,.2,.028)
    window(4.62,-3.50,2.29,4.03,2.02,cross=6)
    for a in (-1,1):
        window(a*7.5,-2.23,2.68,1.59,3.06,a,cross=3)
    # Open service window and illuminated bread rack.
    box("Firelight",-2,-1.04,2.36,6.92,.09,2.46)
    for x in (-3.75,-.24):
        bake_rack(x,-2.54,1.17)
    for x in (-5.54,1.54):
        box("Steel",x,-3.78,2.44,.184,.209,2.51,.043)
    box("Iron",-2,-3.71,3.61,7.46,.58,.33,.05)
    # Upper cutaway, as in the evening reference.
    box("Oak",0,-2.2,5.84,15.36,3.04,.17,.024)
    box("Brick",0,-3.57,6.10,15.19,.28,.66)
    box("Stone",0,-3.57,6.43,15.42,.48,.15,.032)
    for a in (-1,1):
        box("Brick",a*7.45,-2.15,6.33,.36,2.86,1.09)
        box("Stone",a*7.45,-2.15,6.92,.44,2.96,.13)
    # Rear wall clerestories, glazed bakehouse and shelves.
    box("Brick",0,-.94,7.02,14.97,.32,2.41)
    for i in range(6):
        window(-5.99+i*2.4,-1.11,7.06,1.68,1.58,cross=3)
    box("RoofSlate",0,-.95,8.25,15.41,.75,.22,.034)
    for x in (-4.87,-.91):
        bake_rack(x,-2.17,5.94)
    box("Stone",4.78,-2,6.7,3.0,1.81,1.49,.16)
    box("Soot",4.78,-2.94,6.81,2.35,.22,.97,.14)
    box("Firelight",4.78,-3.052,6.75,1.97,.08,.69,.03)
    for i in range(9):
        box("Iron",3.82+i*.24,-3.13,6.75,.069,.093,.72)
    cyl("Steel",4.91,-1.89,7.98,.39,1.12)
    cyl("Iron",4.91,-1.89,8.56,.52,.19)
    serving_line()
    for x in (-4.89,.06,3.24):
        lamp(x,-1.1,7.89)
    stack_brick(5,2.8,10,.72)
    # Striped canvas awning, tilted edge, hanging valance and angle braces.
    for j in range(17):
        x=-2+(j-8)*.45
        m="Red" if j%2==0 else "Cream"
        box(m,x,-4.19,3.61,.451,1.56,.095,.018,Euler((.36,0,0)).to_matrix())
        box(m,x,-4.91,3.23,.45,.08,.25,.034)
    for x in (-5.7,1.7):
        beam("Iron",(x,-3.6,2.75),(x,-4.88,3.36),.085)
    wheat(-2,-3.62,4.79)
    clock(2.96,-3.63,4.65)
    for x in (-6.62,6.52):
        lamp(x,-3.69,4.97)
    cyl("Steel",-7.49,-3.78,2.97,.089,5.94)
    part.mesh()
    part=Parts("Shutter")
    box("Soot",-2,-3.694,2.438,7.01,.09,2.324)
    for i in range(19):
        z=1.34+.121*i
        box("Teal",-2,-3.764,z,6.996,.089,.101,.017)
        box("Steel",-2,-3.812,z+.039,6.996,.018,.013)
    box("Iron",-2,-3.79,1.34,6.99,.14,.098)
    box("Brass",-2,-3.9,1.42,.58,.11,.15,.031)
    for i in range(12):
        box("Firelight",-4.89+i*.52,-3.818,1.475,.275,.021,.026)

def ground(w=13.84,d=10.86):
    box("Stone",0,0,.075,w,d,.15,.038)

def shed(x,y,w,d,h,lift=1.65,wall="Brick",roof="RoofSlate",nx=3):
    body(x,y,w,d,h,wall,lift,roof)
    for i in range(nx):
        dx=x+(i-(nx-1)/2)*w/nx
        for a in (-1,1):
            window(dx,y+a*d/2,h*.55,w/nx*.67,h*.49,back=a>0,cross=3)
    for a in (-1,1):
        for b in (-1,1):
            window(x+a*w/2,y+b*d*.24,h*.56,d*.32,h*.49,a,cross=3)

def fence(x1,x2,y,z=0):
    for x in np.linspace(x1,x2,int(abs(x2-x1)*2.6)+1):
        box("Pine",x,y,z+.64,.28,.13,1.26)
    for k in (.36,1.06):
        box("Oak",(x1+x2)/2,y+.087,z+k,abs(x2-x1),.11,.13)

def drum(x,y):
    cyl("Rust",x,y,.79,.46,1.27)
    for z in [.24,.65,1.1,1.42]:
        cyl("Steel",x,y,z,.49,.06)

def cradle(x,y,z=0):
    for dx in (-1.43,1.43):
        for a in (-1,1):
            beam("Oak",(x+dx,y+a*1.04,z),(x+dx,y,z+2.84),.14)
        box("Red",x+dx,y,z+1.16,.13,1.29,.13)
    box("Red",x,y,z+2.86,3.34,.21,.21)
    for dx in (-.68,.68):
        for a in (-1,1):
            rod("Iron",(x+dx+a*.43,y,z+2.84),(x+dx+a*.43,y+.27,z+.57),.025,n=6)
        box("Pine",x+dx,y+.27,z+.59,1.08,.47,.12,.04)

def nursery():
    ground()
    shed(-1.58,1.83,9.69,5.17,3.71,2.51,"Pine","Oak",4)
    for i in range(15):
        box("Oak",-1.58,-.805,.94+i*.186,9.68,.07,.027)
    door(-1.58,-.88,0,1.69,2.52)
    for a in (-1,1):
        cyl("Cream",-1.58+a*1.23,-2.02,1.64,.095,3.02)
    gable(-1.58,-1.58,3.05,2.74,1.72,1.03,"Cream","RoofRed")
    lamp(-1.58,-.9,2.99)
    fence(-6.47,-2.63,-5)
    fence(-.51,6.45,-5)
    for x in (-6.53,6.53):
        box("Brick",x,0,.52,.44,10.13,.95,.05)
        box("Stone",x,0,1.03,.53,10.29,.19)
    cradle(3.73,-2.89,.15)
    beam("Red",(-5.96,-3.09,.32),(-3.09,-3.09,1.26),.24,.44)
    box("Oak",-4.53,-3.09,.47,.38,.72,.74)
    for x in (3.99,5.86):
        for y in (1.88,3.98):
            cyl("Oak",x,y,1.61,.13,3.17)
    cyl("Red",4.95,2.92,3.97,2,1.73,.11,6)
    cyl("Firelight",4.95,2.92,2.81,.34,.6)
    ball("Brass",4.95,2.92,4.99,.47,.47,.51)
    box("Brick",-5,2.33,5.89,.74,.75,2.36)

def clinic():
    ground()
    body(-1.48,1.03,9.94,7.1,6.76,"Plaster",2.07,"RoofRed")
    for a in (-1,1):
        for j in range(2):
            for z in [2.01,5.05]:
                window(-1.48+a*4.97,1.03+(j-.5)*3.3,z,1.66,1.95,a)
        for x in [-5.17,-3.32,-1.48,.36,2.21]:
            for z in [2.01,5.05]:
                if a==-1 and x==-1.48:
                    continue
                window(x,1.03+a*3.55,z,1.08,1.88,back=a>0)
    door(-1.48,-2.55,0,2.28,3.14)
    for x in [-2.96,-.04]:
        cyl("Cream",x,-4.5,1.76,.135,3.29)
    box("Teal",-1.48,-3.53,3.37,3.65,2.57,.26,.067)
    for x,y,z,k in [(-1.48,-2.78,5.37,1),(-1.48,.19,9.66,.79)]:
        box("Red",x,y,z,2.73*k,.42,2.73*k,.13)
        box("White",x,y-.206,z,2.45*k,.095,2.45*k)
        box("Red",x,y-.279,z,2.13*k,.105,.68*k)
        box("Red",x,y-.287,z,.69*k,.11,2.14*k)
    for x in [3.95,6.36]:
        for y in [-2.86,3.24]:
            cyl("Teal",x,y,1.84,.09,3.44)
    box("RoofRed",5.11,.23,3.53,3.17,7.09,.22,.039)
    box("White",5.09,-1.68,1.03,1.18,2.86,.25,.093)
    for x in [4.56,5.62]:
        for y in [-2.8,-.56]:
            cyl("Steel",x,y,.67,.087,.91)
            rod("Soot",(x-.11,y,.36),(x+.11,y,.36),.21)


def export(name,fn):
    global part
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj,do_unlink=True)
    random.seed(157+len(name))
    part=Parts(name+"_body")
    fn()
    if name=="bldg_greenhouse":
        part.vertices=[(x,y*.926,z) for x,y,z in part.vertices]
    if name=="bldg_depot":
        part.vertices=[(x*.978,y,z) for x,y,z in part.vertices]
    part.mesh()
    filepath=DEST/(name+".glb")
    bpy.ops.export_scene.gltf(filepath=str(filepath), export_format="GLB", use_selection=True,
                              export_yup=True, export_animations=False, export_cameras=False,
                              export_lights=False, export_image_format="AUTO", export_extras=False,
                              export_texcoords=True, export_normals=True, export_materials="EXPORT")
    raw=filepath.read_bytes()
    data=json.loads(raw[20:20+struct.unpack_from("<I",raw,12)[0]])
    prim=[p for mesh in data["meshes"] for p in mesh["primitives"]]
    triangles=sum(data["accessors"][p["indices"]]["count"]//3 for p in prim)
    vertices=sum(data["accessors"][p["attributes"]["POSITION"]]["count"] for p in prim)
    # Moving meshes such as the clock hands are authored about local pivots.
    # Include those transforms, then convert Blender XYZ to glTF X/Z/-Y extents.
    bounds=[obj.matrix_world @ Vector(corner)
            for obj in bpy.context.selected_objects for corner in obj.bound_box]
    extent=[round(max(p[i] for p in bounds)-min(p[i] for p in bounds),3) for i in (0,2,1)]
    stats[name]={"triangles":triangles,"vertices":vertices,"size_xyz":extent,
                 "materials":[m["name"] for m in data["materials"]],
                 "nodes":[n["name"] for n in data["nodes"]],"bytes":len(raw)}
    print("MODEL",name,triangles,extent,stats[name]["nodes"],flush=True)

def build_all(models):
    global stats
    stats={}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name,fn in models.items():
        export(name,fn)
    (QA/"m2_buildings.json").write_text(json.dumps(stats,indent=2),encoding="utf8")


def coal_heap(x,y,r,h):
    cyl("Soot",x,y,.13+h*.43,r,h*.86,.31*r)
    for _ in range(82):
        a=random.random()*tau
        d=random.random()*.88
        k=.13+r*random.uniform(.115,.35)
        ball(random.choice(("Iron","Coal","Soot")),x+d*r*cos(a),y+d*r*sin(a),
             .12+h*min(.86,1-d),k,k,k*1.11,5,.26)

def boiler():
    ground()
    shed(1.76,2.26,8.52,5,4.64,1.62)
    stack_brick(-4,2.7,15,1.18)
    for x in [-1.64,3.29]:
        box("Stone",x,-2.43,.69,.79,2.65,1.28,.12)
    rod("Iron",(-2.59,-2.43,2.25),(4.08,-2.43,2.25),1.5,n=24)
    for x in [-2.58,-1.52,1.07,3.26,4.12]:
        rod("Steel",(x-.097,-2.43,2.25),(x+.097,-2.43,2.25),1.58,n=24)
    for i in [-1,1]:
        x=-2.64 if i<0 else 4.24
        rod("Rust",(x,-2.43,2.25),(x+.24*i,-2.43,2.25),1.41,1.13,24)
        rod("Soot",(x+.23*i,-2.43,2.25),(x+.34*i,-2.43,2.25),.73,n=18)
    for x in (-1.3,1.6,3.15):
        cyl("Rust",x,-2.33,4.33,.21,1.74)
        cyl("Brass",x,-2.33,4.25,.32,.13)
        rod("Steel",(x,-2.33,5.13),(x,1.69,5.13),.21)
        ball("Rust",x,-2.33,5.13,.49,.49,.49)
    for h in [1.42,1.98,2.55]:
        rod("Rust",(-1.98,-4.08,h),(5.57,-4.08,h),.143)
        for x in [-1.86,2,5.09]:
            rod("Brass",(x,-4.08,h),(x+.098,-4.08,h),.208)
        rod("Rust",(5.57,-4.08,h),(5.57,1,h),.143)
    coal_heap(-4.9,-2.69,1.69,2.05)

def kitchen():
    ground()
    shed(-.99,1.43,10.33,6.42,4.81,1.82,nx=4)
    stack_brick(4.6,2.6,10,.87)
    for y in (-.07,2.61):
        for x in (-4.63,-2.16,.36,2.84):
            cyl("Steel",x,y,6.52,.39,1.96)
            cyl("Iron",x,y,7.37,.54,.22)
            cyl("Steel",x,y,7.81,.75,.55,.13,16)
    door(-1,-2.01,0,1.87)
    box("Red",-1,-2.89,3.39,3.96,1.89,.19,.049,Euler((.14,0,0)).to_matrix())
    for x in [-2.84,.79]:
        cyl("Iron",x,-3.59,1.69,.078,3.17)
    for x in [-5.29,-3.85]:
        cyl("Iron",x,-3.21,1.39,.71,2.59)
        cyl("Steel",x,-3.21,2.79,.74,.3,.39)
        cyl("Steel",x,-3.21,3.02,.18,.34)
        for h in [.59,1.59,2.45]:
            cyl("Brass",x,-3.21,h,.735,.1)
    # Ribbed hopper on a riveted A-frame.
    for x in [3.48,5.77]:
        for y in [-3.64,-1.04]:
            box("Iron",x,y,1.84,.18,.18,3.35)
    cyl("Steel",4.6,-2.33,2.86,.45,2.59,1.96,8)
    cyl("Soot",4.6,-2.33,4.19,1.9,.13,.95,8)
    cyl("Rust",4.6,-2.33,4.09,2,.21,n=8)

def arch(x,y,z,r,l,skin="RoofSlate",rise=1.76,ribs=12):
    q=[(x+r*cos(i*pi/16),z+rise*sin(i*pi/16)) for i in range(17)]
    for (u,a),(v,b) in zip(q,q[1:]):
        tilt=-atan2(a-b,u-v)
        box(skin,(u+v)/2,y,(a+b)/2,hypot(u-v,a-b)+.036,l,.074,rot=Euler((0,tilt,0)).to_matrix())
        for t in np.linspace(y-l*.5,y+l*.5,ribs):
            rod("Steel",(u,t,a),(v,t,b),.069,n=6)
    for i in range(1,16,3):
        u,h=q[i]
        rod("Iron",(u,y-l*.5,h),(u,y+l*.5,h),.048,n=5)
    for sign in [-1,1]:
        ty=y+sign*(l*.5-.11)
        v=[(u,ty,h) for u,h in q]
        if sign>0:
            v.reverse()
        part.add(v,[tuple(range(len(v)))],"Glass" if skin=="Glass" else "Oak")
        beam("Iron",(x-r,ty,z),(x+r,ty,z),.16)
        for i in range(2,16,2):
            u,h=q[i]
            beam("Steel",(u,ty+sign*.04,z),(u,ty+sign*.04,h),.079)

def depot():
    ground()
    for i in [-1,0,1]:
        x=i*4.37
        arch(x,1.31,3.54,2.16,7.06,rise=1.61,ribs=4)
        box("Iron",x,1.67,1.83,4.28,5.49,3.46)
        box("Brick",x,4.69,1.82,4.36,.57,3.61)
        window(x,5,2.01,2.69,1.53,back=True)
        if i!=0:
            box("Oak",x,-2.12,1.75,3.86,.16,3.47)
            for j in range(10):
                box("Pine",x-1.73+.383*j,-2.23,1.84,.06,.11,3.39)
            for a in [-1,1]:
                window(x+a*.97,-2.24,2.54,1.39,.61)
                beam("Iron",(x+a*1.83,-2.36,.26),(x,-2.36,2),.092)
                box("Steel",x-.04*a,-2.34,1.65,.073,.079,2.99)
    for x in [-6.52,-2.19,2.19,6.52]:
        box("Brick",x,1.38,1.88,.49,7.25,3.64,.045)
        box("Stone",x,-2.22,.75,.61,.49,1.3,.051)
        beam("Yellow",(x,-2.39,2.43),(x,-3.38,3.16),.11)
    box("Teal",0,-2.99,3.53,13.63,1.9,.19,.045,Euler((.21,0,0)).to_matrix())
    box("Cream",0,-3.93,3.35,13.61,.083,.167)
    for x in [-5.98,-4.87,-3.81,5.82]:
        drum(x,-3.39)
    # Parked lorry, rounded hood with grille.
    box("Red",0,-2.2,1.49,2.72,1.89,1.98,.24)
    box("Iron",0,-2.23,2.04,2.79,1.82,.82,.08)
    box("Red",0,-3.22,2.11,.091,.11,.83)
    box("Red",0,-2.23,2.54,2.84,1.98,.22,.091)
    box("Red",0,-3.46,1.11,2.34,1.82,1.11,.19)
    box("Soot",0,-4.39,1.1,1.11,.069,.73,.026)
    for i in range(6):
        box("Steel",0,-4.43,.83+i*.12,1.11,.038,.041)
    box("Steel",0,-4.48,.59,2.62,.21,.21,.051)
    for a in [-1,1]:
        rod("Soot",(a*1.03,-3.52,.67),(a*1.44,-3.52,.67),.537)
        rod("Firelight",(a*.89,-4.28,1.26),(a*.89,-4.45,1.26),.19)
        window(6.79*a,1.12,2.15,4.4,1.62,a,cross=6)

def greenhouse():
    ground()
    for x in [-3.83,1.49]:
        arch(x,0,2.71,2.56,9.97,"Glass",2.57,8)
        for a in [-1,1]:
            box("Brick",x+2.54*a,0,.52,.24,10,.83,.04)
            box("Glass",x+2.54*a,0,1.79,.073,9.93,1.84)
            for y in np.linspace(-4.99,4.99,8):
                box("Steel",x+2.54*a,y,1.69,.113,.113,2.58)
            box("Glass",x,4.91*a,1.74,5.03,.055,1.95)
            box("Brick",x,4.91*a,.49,5.19,.24,.79)
            for dx in np.linspace(-2.4,2.4,5):
                box("Teal",x+dx,4.91*a,1.58,.096,.17,2.31)
            box("Oak",x+1.31*a,0,.51,1.42,9.17,.71)
            for k in range(11):
                ball("Lime" if k%3==1 else "Plant",x+1.31*a,-4.12+k*.82,1.17,1.36,1.07,1.19,6,.18)
        door(x,-5.01,0,1.27,2.17)
    for x in (4.71,6.32):
        for y in (1.51,3.03):
            box("Iron",x,y,2.31,.16,.16,4.51)
        beam("Iron",(x,1.51,.46),(x,3.03,4.43),.11)
        beam("Iron",(x,3.03,.46),(x,1.51,4.43),.11)
    cyl("Oak",5.48,2.26,5.82,1.29,2.71,n=16)
    cyl("Teal",5.48,2.26,7.48,1.47,.74,.07,16)
    for z in [4.54,5.13,6.41,7.05]:
        cyl("Iron",5.48,2.26,z,1.33,.12,n=16)

def salvage():
    ground()
    box("Brick",-1.1,2.59,2.66,10.58,4.62,5.32,.06)
    for i in range(3):
        x=-4.62+3.52*i
        box("WindowGlow",x-1.66,2.61,6.16,.17,4.61,1.84)
        box("RoofSlate",x,2.58,6.29,4.19,4.99,.21,.041,Euler((0,.502,0)).to_matrix())
        for y,a in ((.25,-1),(4.92,1)):
            v=[(x-1.74,y,5.31),(x+1.76,y,5.31),(x-1.74,y,7.23)]
            part.add(v,[(0,1,2) if a<0 else (0,2,1)],"Brick")
            window(x,y,2.81,2.57,2.44,back=a>0,cross=4)
    for x in (-5.65,5.65):
        for y in [-4.7,-.33]:
            beam("Yellow",(x,y,.2),(x,-2.51,6.49),.37,.31)
            box("Iron",x,y,.45,.85,.87,.67,.07)
        box("Yellow",x,-2.51,3.55,.26,2.77,.29)
        box("Iron",x,-2.51,6.48,1.32,1.55,.47,.056)
        box("Iron",x,0,.18,.26,10.22,.13)
    for y in [-3.08,-1.89]:
        for z in [6.77,8.11]:
            box("Yellow",0,y,z,12.91,.24,.28,.033)
        for i in range(12):
            beam("Yellow",(-6.26+i*1.05,y,6.77+(i%2)*1.34),(-5.21+i*1.05,y,8.11-(i%2)*1.34),.15)
    box("Iron",2.44,-2.51,6.57,1.76,1.71,.65)
    for dx in [-.62,.62]:
        rod("Iron",(2.44+dx,-2.51,6.51),(2.44+dx*.5,-2.51,3.88),.056)
    box("Yellow",2.44,-2.51,3.78,.91,.45,.48,.076)
    for a in [-1,1]:
        for j in range(5):
            for i in range(3):
                box("Oak" if a<0 else "Steel",2.61*a,-4.44+i*.57,.39+j*.38,4.47,.51,.32,.027)

def coalpit():
    ground()
    shed(-3.91,2.93,4.93,3.67,3.64,1.26,nx=2)
    coal_heap(-4.03,-2.27,2.42,2.61)
    for a in [-1,1]:
        for b in [-1,1]:
            beam("Oak",(2.06+2.43*a,2.34+2.46*b,.15),(2.06+1.46*a,2.34+1.31*b,9.58),.35)
        for k in range(3):
            z=.56+k*2.89
            for t in [-1,1]:
                beam("Rust",(2.06+2.29*t,2.34+2.3*a,z),(2.06-1.94*t,2.34+1.94*a,z+2.83),.165)
        for z,w in [(3.28,4.61),(6.19,4.13),(9.25,3.65)]:
            box("Oak",2.06,2.34+a*w*.47,z,w,.24,.27)
            box("Iron",2.06+a*w*.47,2.34,z,.24,w,.24)
    box("Iron",2.06,2.34,9.41,4.47,4.35,.29,.05)
    gable(2.06,2.34,11.43,4.18,3.44,1.09,"Oak")
    for a in [-1,1]:
        for b in [-1,1]:
            box("Oak",2.06+a*1.93,2.34+b*1.53,10.49,.21,.21,2.23)
        x=2.06+a*.87
        rod("Rust",(x-.17,2.34,10.51),(x+.17,2.34,10.51),.93,n=16)
        rod("Iron",(x,1.42,10.57),(x,-4.26,.57),.048)
        beam("Steel",(2.06+a*.63,-5,.43),(2.06+a*.63,2.57,4.17),.135)
    box("Soot",2.06,1.65,1.79,4.25,3.07,3.41)
    for j in range(14):
        box("Oak",2.06,-4.91+j*.55,.31+j*.27,2.55,.33,.16,rot=Euler((.451,0,0)).to_matrix())
    box("Iron",2.06,-3.18,2.06,1.86,1.64,1.12,.19,Euler((.451,0,0)).to_matrix())
    for a in [-1,1]:
        for b in [-1,1]:
            x=2.06+a*.74
            rod("Steel",(x-.12,-3.18+b*.59,1.46+b*.29),(x+.12,-3.18+b*.59,1.46+b*.29),.32)
    drum(5.49,-2.53)
    drum(5.45,-3.73)


def crate(x,y,z):
    box("Oak",x,y,z,1.67,1.55,1.52,.04)
    for a in [-1,1]:
        for b in [-1,1]:
            box("Pine",x+a*.79,y+b*.75,z,.13,.16,1.67)
            box("Pine",x,y+a*.76,z+b*.72,1.69,.14,.13)
            box("Pine",x+a*.79,y,z+b*.72,.13,1.61,.13)
        beam("Pine",(x-.74,y+a*.81,z-.68),(x+.74,y+a*.81,z+.68),.12)

def yard():
    ground()
    box("Stone",-.36,1.97,.59,10.87,5.32,.94,.074)
    box("Oak",-.35,1.99,1.11,10.93,5.46,.22,.036)
    for j in range(5):
        k=5-j
        box("Oak",-.35,-3.21+j*.55,.15+.09*(j+1),2.64,.57,.18*(j+1))
    for side in [-1,1]:
        x=6.48*side
        for y in np.linspace(-4.62,4.86,6):
            cyl("Iron",x,y,1.48,.082,2.88)
        for z in [.32,2.47,2.86]:
            rod("Steel",(x,-4.62,z),(x,4.86,z),.038)
        for y in np.arange(-4.62,3,.45):
            for s in [-1,1]:
                rod("Steel",(x,y,1.39+s*1.09),(x,y+1.83,1.39-s*1.09),.015,n=4)
    for i in range(5):
        for j in range(4):
            for k in range(2):
                ball("Bag",-4.72+j*1.26,1.3+k*1.61,1.43+i*.47,1.39,1.78,.62,7,.076)
    box("Canvas",-2.92,2.33,3.69,5.39,3.54,.46,.21)
    box("Canvas",-2.94,4.01,2.77,5.29,.21,2.14,.08)
    for i in [-4.88,-3.61,-2.37,-.97]:
        rod("Pine",(i,.18,1.27),(i,.5,3.92),.037)
        rod("Pine",(i,.5,3.92),(i,4.09,3.92),.037)
    for i in range(2):
        for j in range(2):
            crate(1.45+j*1.89,1.43+1.84*i,2.03)
        crate(-5.37+i*1.87,-2.76,.97)
    crate(2.52,2.58,3.62)
    # Draped parachute canvas over a recovered cargo stack.
    for i in range(16):
        a=i*tau/16
        b=(i+1)*tau/16
        for j in range(8):
            v=[]
            for k,t in ((j,a),(j+1,a),(j+1,b),(j,b)):
                c=k*.191+.01
                r=2.06*sin(c)*(1+.075*sin(5*t))
                v.append((2.51+r*cos(t),2.35+r*sin(t),2.22+2.72*cos(c)+.22*sin(3*t)))
            part.add(v,[(0,1,2,3)],"Red" if i%4==0 else "Cream")
    for s in [-1,1]:
        for t in [-1,1]:
            x,y=5.32+.72*s,-2.79+.79*t
            box("Iron",x,y,3.57,.17,.17,6.92)
            for j in range(3):
                beam("Steel",(x,y,.19+j*2.19),(x,-2.79-.79*t,2.39+j*2.19),.087)
    box("Steel",5.32,-2.79,7,2.47,2.49,.31,.061)
    for x in (4.78,5.86):
        cyl("Iron",x,-2.79,7.71,.106,1.14)
        rod("Iron",(x,-2.09,8.21),(x,-3.26,7.94),.31,.56)
        rod("Firelight",(x,-3.26,7.94),(x,-3.34,7.91),.47)

if __name__=="__main__":
    if not bpy.app.background:
        raise RuntimeError("Use Blender in a separate --background process")
    args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    if not args or "buildings" in args:
        build_all({
            "canteen_hub":canteen, "tenement_a":lambda:housing("a"),
            "tenement_b":lambda:housing("b"), "airdrop_yard":yard,
            "bldg_nursery":nursery,"bldg_kitchen":kitchen,
            "bldg_depot":depot,"bldg_boiler":boiler,
            "bldg_clinic":clinic,"bldg_greenhouse":greenhouse,
            "bldg_salvage":salvage,"bldg_coalpit":coalpit
        })
    for group in ["transport","landmarks"]:
        if not args or group in args:
            bpy.ops.wm.read_factory_settings(use_empty=True)
            runpy.run_path(str(HERE/("generate_"+group+".py")),run_name="__main__")

