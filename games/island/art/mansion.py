"""Build the mansion from masonry, timber and ironwork parts in metres."""
import math
import random
from pathlib import Path
from collections import defaultdict
import bpy
from mathutils import Vector

random.seed(1890)
OUT = Path(__file__).resolve().parents[1] / 'zones/mansion'
MODELS = OUT / 'models'
PI = math.pi
bpy.ops.wm.read_factory_settings(use_empty=True)

# Each part is collected by material and visibility range.
MATERIALS = {
    'lime': ('concrete_wall_007', (0.82, 0.72, 0.52)),
    'trim': ('concrete_wall_007', (1.05, 0.97, 0.78)),
    'damp': ('concrete_wall_007', (0.43, 0.49, 0.30)),
    'brick': ('concrete_wall_007', (0.72, 0.29, 0.17)),
    'mortar': ('concrete_wall_007', (0.37, 0.30, 0.23)),
    'stone': ('concrete_floor_worn_001', (0.63, 0.60, 0.48)),
    'tile': ('cobblestone_floor_08', (0.65, 0.56, 0.40)),
    'floor': ('concrete_floor_worn_001', (0.82, 0.61, 0.46)),
    'wood': ('concrete_wall_007', (0.38, 0.22, 0.12)),
    'green': ('concrete_wall_007', (0.32, 0.68, 0.38)),
    'iron': ('rusty_metal_02', (0.38, 0.32, 0.27)),
    'gold': ('rusty_metal_02', (0.95, 0.65, 0.25)),
    'cloth': ('concrete_wall_007', (0.77, 0.69, 0.55)),
    'red': ('concrete_wall_007', (0.54, 0.19, 0.14)),
    'book': ('concrete_wall_007', (0.23, 0.32, 0.28)),
    'root': ('concrete_wall_007', (0.26, 0.24, 0.14)),
    'mirror': ('concrete_floor_worn_001', (0.42, 0.52, 0.55)),
    'earth': ('concrete_floor_worn_001', (0.37, 0.35, 0.22)),
    'weed': ('concrete_wall_007', (0.38, 0.54, 0.20)),
    'painting_1': ('art/painting_1', (1, 1, 1)),
    'painting_2': ('art/painting_2', (1, 1, 1)),
    'kantha_1': ('art/kantha_1', (1, 1, 1)),
    'sheet': ('concrete_wall_007', (1.02, 0.98, 0.88)),
    'paper': ('concrete_wall_007', (0.92, 0.82, 0.60)),
    'sepia': ('concrete_wall_007', (0.30, 0.22, 0.13)),
    'web': (None, (0.62, 0.63, 0.66)),
}
# The main house stands on a plinth, so the cellar under it is at ground level and nothing is buried.
LIFT = 3.15
meshes = defaultdict(lambda: ([], [], [], []))
colliders = []
occluders = []
markers = []
doors = []
part = 'Exterior'


def raise_start():
    return ({key: len(mesh[0]) for key, mesh in meshes.items()}, len(colliders), len(occluders), len(markers), len(doors))


def raise_end(start):
    """Lifts everything built since raise_start() onto the plinth."""
    sizes, solid, occ, mark_count, door_count = start
    def up(p):
        return (p[0], p[1] + LIFT, p[2])
    for key, (vs, _, _, _) in meshes.items():
        for i in range(sizes.get(key, 0), len(vs)):
            vs[i] = (vs[i][0], vs[i][1], vs[i][2] + LIFT)
    for i in range(solid, len(colliders)):
        c = colliders[i]
        colliders[i] = ('ramp', up(c[1]), up(c[2]), c[3]) if c[0] == 'ramp' else (up(c[0]), c[1], c[2])
    occluders[occ:] = [(up(p), size, a) for p, size, a in occluders[occ:]]
    markers[mark_count:] = [(n, up(p), a) for n, p, a in markers[mark_count:]]
    doors[door_count:] = [(up(p), a) for p, a in doors[door_count:]]


def add(mat, vertices, faces, mapped=False):
    vs, fs, colors, uvs = meshes[part, mat]
    n = len(vs)
    vs.extend((x, -z, y) for x, y, z in vertices)
    for face in faces:
        fs.append(tuple(n + i for i in face))
        points = [Vector(vertices[i]) for i in face]
        normal = (points[1] - points[0]).cross(points[2] - points[0])
        axis = max(range(3), key=lambda i: abs(normal[i]))
        for j, p in enumerate(points):
            grime = 0.26 + 0.38 * math.exp(-max(0, p.y % 4.4) * 1.5)
            moss = max(0, 0.68 - max(0, p.y) * 0.15) * random.uniform(.6, 1.15)
            colors.append((random.uniform(.75, .99), grime, moss, 1))
            if mapped:
                uvs.append(((0, 0), (1, 0), (1, 1), (0, 1))[j])
            else:
                u, v = ((p.z, p.y), (p.x, p.z), (p.x, p.y))[axis]
                uvs.append((u * .75, v * .75))


def rotated(p, center, angle):
    x, y, z = p
    c, s = math.cos(angle), math.sin(angle)
    return (center[0] + x*c + z*s, center[1] + y, center[2] - x*s + z*c)


def box(center, size, mat, angle=0, solid=False, occ=False):
    x, y, z = [s/2 for s in size]
    points = [rotated((a*x,b*y,c*z), center, angle) for a,b,c in
              [(-1,-1,-1),(-1,-1,1),(-1,1,-1),(-1,1,1),(1,-1,-1),(1,-1,1),(1,1,-1),(1,1,1)]]
    add(mat, points, [(1,3,2,0),(6,7,5,4),(4,5,1,0),(3,7,6,2),(2,6,4,0),(5,7,3,1)])
    if solid:
        colliders.append((center, size, angle))
    if occ:
        occluders.append((center, size, angle))


def slab(x1,x2,z1,z2,y,mat='stone',thick=.22):
    box(((x1+x2)/2,y-thick/2,(z1+z2)/2),(x2-x1,thick,z2-z1),'stone' if mat in ('tile','floor') else mat,solid=True)
    if mat in ('tile','floor'):
        add(mat,[(x1,y+.002,z1),(x1,y+.002,z2),(x2,y+.002,z2),(x2,y+.002,z1)],[(0,1,2,3)])


def profile(center, rings, mat, sides=12, flute=False, caps=True):
    verts = []
    for y,r in rings:
        for i in range(sides):
            a = i*2*PI/sides
            rr = r*(.9 if flute and i%2 else 1)
            verts.append((center[0]+rr*math.cos(a),center[1]+y,center[2]+rr*math.sin(a)))
    faces = [tuple(range(sides-1,-1,-1)),tuple(range(len(verts)-sides,len(verts)))] if caps else []
    for j in range(len(rings)-1):
        for i in range(sides):
            a = j*sides+i
            b = j*sides+(i+1)%sides
            faces.append((a,b,b+sides,a+sides))
    add(mat,verts,[tuple(reversed(f)) for f in faces])


def rod(a,b,r,mat,sides=8):
    a,b = Vector(a),Vector(b)
    d = (b-a).normalized()
    u = d.cross(Vector((0,1,0)))
    if u.length < .01:
        u = d.cross(Vector((1,0,0)))
    u.normalize()
    v = d.cross(u)
    points = [tuple(p+r*(u*math.cos(i*2*PI/sides)+v*math.sin(i*2*PI/sides))) for p in (a,b) for i in range(sides)]
    add(mat,points,[(i,(i+1)%sides,(i+1)%sides+sides,i+sides) for i in range(sides)])


def column(x,z,y,h,r=.27):
    box((x,y+.13,z),(r*3,.26,r*3),'trim',solid=True)
    profile((x,y,z),[(.25,r*1.30),(.36,r*1.30),(.43,r), (h-.56,r*.83),(h-.48,r*1.12)],'trim',24,True)
    profile((x,y,z),[(h-.48,r*1.12),(h-.34,r*1.26),(h-.22,r*1.45)],'trim')
    box((x,y+h-.11,z),(r*3.3,.22,r*3.3),'trim')
    colliders.append(((x,y+h/2,z),(r*2,h,r*2),0))


def prism(center,poly,depth,mat,angle=0):
    n=len(poly)
    verts=[rotated((x,y,z),center,angle) for z in (-depth/2,depth/2) for x,y in poly]
    add(mat,verts,[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)])


def face(center,x,y,w,h,angle,mat):
    points=[rotated((x+dx*w/2,y+dy*h/2,0),center,angle) for dx,dy in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    add(mat,points,[(0,1,2,3)])


def patch(center,w,h,angle):
    # Lime has broken away along the mortar joints of the narrow bricks.
    rows = int(h/.105)
    widths = [w*random.uniform(.45,1) * math.sin(PI*(i+.5)/rows)**.35 for i in range(rows)]
    for j,ww in enumerate(widths):
        yy = j*.105
        face(center,0,yy,ww,.105,angle,'mortar')
        n=max(1,int(ww/.28))
        for i in range(n):
            xx=(i+.5)*ww/n-ww/2
            face(rotated((0,0,.012),center,angle),xx,yy,ww/n-.012,.083,angle,'brick')


def panel(center,w,h,depth,mat,angle):
    for side in (-1,1):
        p=rotated((0,0,side*depth/2),center,angle)
        face(p,0,0,w,h,angle if side==1 else angle+PI,mat)


def shutter(center,width,height,angle,opened=False):
    for side in (-1,1):
        hinge=rotated((side*width/2,0,0),center,angle)
        a=angle + (side*1.12 if opened else 0)
        drop=-.23 if opened and int(abs(center[0]*11+center[2]*7)+side)%7==0 else 0.0
        leaf=rotated((-side*width/4,drop,0),hinge,a)
        for xx in (-width/4+.035,width/4-.035):
            panel(rotated((xx,0,0),leaf,a),.07,height,.065,'green',a)
        for yy in (-height/2+.04,height/2-.04):
            panel(rotated((0,yy,0),leaf,a),width/2,.08,.065,'green',a)
        for j in range(int(height/.15)-1):
            yy=-height/2+.15*(j+1)
            points=[rotated((xx,yy+dy,dz),leaf,a) for xx,dy,dz in [(-width/4+.07,-.055,.045),(width/4-.07,-.055,.045),(width/4-.07,.055,-.045),(-width/4+.07,.055,-.045)]]
            add('green',points,[(0,1,2,3)])
            add('green',[tuple(Vector(p)+Vector((0,0,.001))) for p in points],[(3,2,1,0)])


def bay(center,w,h,angle=0,opening='window',decor=True,thick=.42):
    """Masonry around a true rectangular or semicircular opening."""
    ow = min(w-.7, 1.6 if opening=='window' else 2.25)
    sill=1.03 if opening=='window' else 0
    spring=min(h-ow/2-.15, 2.54 if opening=='window' else 2.5)
    r=ow/2
    if opening=='solid':
        box(rotated((0,h/2,0),center,angle),(w,h,thick),'lime',angle,True,True)
    else:
        for side in (-1,1):
            p=rotated((side*(ow+w)/4,h/2,0),center,angle)
            box(p,((w-ow)/2,h,thick),'lime',angle,True,True)
        if sill:
            box(rotated((0,sill/2,0),center,angle),(ow,sill,thick),'lime',angle,True,True)
        # The spandrel follows the arch, with voussoirs on the visible face.
        steps=9
        arc=[(r*math.cos(PI*i/steps),spring+r*math.sin(PI*i/steps)) for i in range(steps,-1,-1)]
        prism(center,arc+[(r,h),(-r,h)],thick,'lime',angle)
        if decor:
            ro=r+.16
            outer=[(ro*math.cos(PI*i/steps),spring+ro*math.sin(PI*i/steps)) for i in range(steps,-1,-1)]
            for side in (-1,1):
                points=[rotated((x,y,side*(thick/2+.058)),center,angle) for x,y in arc+outer]
                faces=[(i,i+1,i+steps+2,i+steps+1) for i in range(steps)]
                add('trim',points,faces if side==1 else [tuple(reversed(f)) for f in faces])
                face(rotated((0,spring+r+.04,side*(thick/2+.11)),center,angle),0,0,.22,.25,angle if side==1 else angle+PI,'trim')
        colliders.append((rotated((0,(spring+r+h)/2,0),center,angle),(ow,h-spring-r,thick),angle))
        if decor:
            for side in (-1,1):
                for s in (-1,1):
                    face(rotated((s*(r+.075),(sill+spring)/2,side*(thick/2+.058)),center,angle),0,0,.15,spring-sill,angle if side==1 else angle+PI,'trim')
                if sill:
                    box(rotated((0,sill-.04,side*(thick/2+.07)),center,angle),(ow+.4,.15,.22),'trim',angle)
            if opening=='window':
                shutter(rotated((0,(sill+spring)/2,thick/2+.07),center,angle),ow,spring-sill,angle,random.random()<.56)
                box(rotated((0,sill-.07,0),center,angle),(ow+.24,.13,thick+.23),'trim',angle)
    if decor:
        if part!='Exterior':
            for yy in (.23,h-.12):
                box(rotated((0,yy,0),center,angle),(w,.13,thick+.16),'trim',angle)
        if random.random()<.72:
            patch(rotated((random.choice((-1,1))*w*.31,.32,thick/2+.02),center,angle),random.uniform(.65,1.45),random.uniform(.6,1.5),angle)


def wall_line(x1,z1,x2,z2,y,h,n,opening='window',decor=True):
    dx,dz=x2-x1,z2-z1
    w=math.hypot(dx,dz)/n
    a=math.atan2(-dz,dx)
    for i in range(n):
        t=(i+.5)/n
        typ=opening[i] if isinstance(opening,list) else opening
        bay((x1+dx*t,y,z1+dz*t),w,h,a,typ,decor)


def balustrade(a,b,y):
    dx,dz=b[0]-a[0],b[1]-a[1]
    length=math.hypot(dx,dz)
    angle=math.atan2(-dz,dx)
    center=((a[0]+b[0])/2,y,(a[1]+b[1])/2)
    box(rotated((0,.12,0),center,angle),(length,.24,.35),'trim',angle)
    box(rotated((0,.91,0),center,angle),(length,.15,.37),'trim',angle,True)
    for i in range(max(2,int(length/.79))):
        p=rotated(((i+.5)*length/max(2,int(length/.79))-length/2,.22,0),center,angle)
        if y>8:
            profile(p,[(0,.12),(.24,.15),(.59,.09)],'trim',4,False,False)
        else:
            profile(p,[(0,.12),(.24,.15),(.42,.075),(.59,.10)],'trim',6,False,False)


def stairs(a,b,width,mat='stone',rails=True):
    # Separate smooth collision from the visible treads.
    dx,dy,dz=[b[i]-a[i] for i in range(3)]
    run=math.hypot(dx,dz)
    ang=math.atan2(-dz,dx)
    count=math.ceil(abs(dy)/.18)
    for i in range(count):
        t=(i+.5)/count
        y=a[1]+dy*((i+1)/count if dy>0 else i/count)
        p=(a[0]+dx*t,y-.12,a[2]+dz*t)
        box(p,(run/count+.017,.24,width),mat,ang)
    colliders.append(('ramp',a,b,width))
    if rails:
        for sign in (-1,1):
            side=(math.sin(ang)*width/2*sign,0,math.cos(ang)*width/2*sign)
            aa=tuple(a[i]+side[i] for i in range(3)); bb=tuple(b[i]+side[i] for i in range(3))
            rod((aa[0],aa[1]+.92,aa[2]),(bb[0],bb[1]+.92,bb[2]),.055,'wood')
            for j in range(0,count+1,3):
                t=j/count
                p=tuple(aa[i]+(bb[i]-aa[i])*t for i in range(3))
                rod(p,(p[0],p[1]+.92,p[2]),.035,'iron',6)


def mark(name,x,y,z,angle=0):
    markers.append((name,(x,y,z),angle))


# Main house, symmetrical street frontage and shaded quadrangle.
Y0,Y1,TOP=.12,4.52,9.03
house=raise_start()
for y in (Y0,Y1):
    wall_line(-17,12,17,12,y,4.4,9,['window']*4+['door' if y==Y0 else 'window']+['window']*4)
    wall_line(17,12,17,-12,y,4.4,6,['window']*6)
    wall_line(17,-12,-17,-12,y,4.4,9,['window']*9)
    wall_line(-17,-12,-17,12,y,4.4,6,['window','door','window','window','window','window'])
    # The upper courtyard arcade is open above its balustrade.
    part='Interior'
    for a,b,n in [((-6,4),(6,4),4),((6,4),(6,-4),2),((6,-4),(-6,-4),4),((-6,-4),(-6,4),2)]:
        wall_line(*a,*b,y,4.4,n,'door',True)
        if y==Y1:
            balustrade(a,b,y)
    part='Exterior'
    for z in (-12,12):
        box((0,y+.15,z),(34,.25,.68),'trim')
    for x in (-17,17):
        box((x,y+.15,0),(.68,.25,24),'trim')
# Facade pilasters, cornices and portico.
for x in (-16.7,-10.2,-6.4,6.4,10.2,16.7):
    for y in (Y0,Y1):
        box((x,y+2.18,12.29),(.34,4.32,.27),'trim')
        box((x,y+.32,12.38),(.55,.32,.38),'trim')
for y in (4.47,8.83,9.07):
    box((0,y,12.15),(34.6,.24,.76),'trim')
    box((0,y,-12.15),(34.6,.24,.76),'trim')
    for x in (-17.15,17.15):
        box((x,y,0),(.76,.24,24),'trim')
for x in (-6.5,-3.9,-1.3,1.3,3.9,6.5):
    column(x,15.1,Y0,8.65,.31)
slab(-7.5,7.5,11.8,16.1,Y0,'stone')
box((0,8.93,14),(15,.46,4.6),'trim',solid=True)
for side in (-1,1):
    poly=[(side*.75,1.9),(side*7.5,0),(side*7.5,.46),(side*1.03,2.49)]
    if side==-1: poly.reverse()
    prism((0,9.05,15.9),poly,.65,'trim')
    poly=[(side*1.7,.1),(side*7.1,.1),(side*1.7,1.76)]
    if side==-1: poly.reverse()
    prism((0,9.35,15.65),poly,.35,'lime')
# Broken parapet and roof corner.
for x1,x2,z1,z2 in [(-17,17,-12,-6.5),(-17,-8.5,-6.5,12),(8.5,17,-6.5,5),(8.5,13,5,12),(-8.5,8.5,6.5,12),(-8.5,8.5,-6.5,-4),(-8.5,-6,-4,6.5),(6,8.5,-4,6.5),(-6,6,4,6.5)]:
    slab(x1,x2,z1,z2,TOP,'stone',.28)
for x in range(13,18):
    box((x,8.85,8.9),(0.17,.24,6.5),'wood',.12*(x-15))
for a,b in [((-17,12),(12.5,12)),((-17,-12),(17,-12)),((-17,-12),(-17,12)),((17,-12),(17,5))]:
    balustrade(a,b,TOP)
# Interior slab and room partitions, leaving genuine links between rooms.
part='Interior'
for x1,x2,z1,z2 in [(-17,-6,-12,12),(6,17,-12,12),(-6,6,-12,-4),(-6,6,4,12)]:
    slab(x1,x2,z1,z2,Y0,'floor')
for x1,x2,z1,z2 in [(-17,-6,-12,12),(6,17,-12,12),(-6,6,-12,-4),(-6,6,4,6.5)]:
    slab(x1,x2,z1,z2,Y1,'floor')
for y in (Y0,Y1):
    for x in (-8.6,8.6):
        wall_line(x,-12,x,-6.5,y,4.4,2,'door',False)
        wall_line(x,-6.5,x,6.5,y,4.4,4,'door',False)
        wall_line(x,6.5,x,12,y,4.4,2,'door',False)
    for z in (-6.5,6.5):
        wall_line(-17,z,-8.6,z,y,4.4,2,'door',False)
        wall_line(8.6,z,17,z,y,4.4,2,'door',False)
    wall_line(-6,-6.5,6,-6.5,y,4.4,3,'door',False)
    for x in (-3,3):
        wall_line(x,-12,x,-6.5,y,4.4,2,'door',False)
    # A cross-wall separates the west and east middle rooms from the service passage.
    for x1,x2 in [(-17,-8.6),(8.6,17)]:
        wall_line(x1,0,x2,0,y,4.4,2,'door',False)
# Hall steps and split flight, open space beneath.
stairs((0,Y0,11.25),(0,2.27,8.10),2.65)
slab(-1.65,1.65,6.48,8.25,2.27,'stone')
slab(-6.65,-5.80,6.48,8.25,Y1,'stone')
slab(5.80,6.65,6.48,8.25,Y1,'stone')
stairs((-1.50,2.27,7.35),(-6.05,Y1,7.35),1.8)
stairs((1.50,2.27,7.35),(6.05,Y1,7.35),1.8)
for a,b in [((-6,6.5),(-1.5,6.5)),((1.5,6.5),(6,6.5)),((-6,8.3),(-6,12)),((6,8.3),(6,12))]:
    balustrade(a,b,Y1)
# Service stair in the west wing uses a dedicated external return gallery.
part='Exterior'
slab(-21,-17,-8,7,Y0,'stone')
slab(-21,-17,-8,-4,Y1,'stone')
stairs((-20,Y0,5.6),(-20,Y1,-4),1.6,rails=True)
for x,z in [(-20.8,6.8),(-20.8,-1),(-20.8,-7.8),(-17.4,6.8)]:
    box((x,(Y0-LIFT)/2-.1,z),(.3,LIFT,.3),'trim')
# The courtyard floor is at the height of the rooms, with its paving and dry cistern.
slab(-6,6,-4,4,Y0,'stone')
for i in range(6):
    for j in range(4):
        box((-5+i*2,.175,-3+j*2),(1.94,.07,1.94),'tile',random.uniform(-.013,.013))
profile((0,.15,0),[(0,1.5),(.18,1.5),(.24,1.25),(.65,1.25),(.75,1.35)],'stone',20,False,False)
profile((0,.15,0),[(.75,1.35),(.75,1.05),(.38,1.01),(.33,.02)],'trim',20,False,False)
profile((0,.15,0),[(.35,.48),(.58,.48),(.67,.26),(1.35,.22),(1.42,.49),(1.55,.52)],'trim',12)
colliders.append(((0,.54,0),(2.0,.84,2.0),0))
raise_end(house)
# The ground stair to the gallery, and the broad front steps up the plinth.
stairs((-18.5,0.0,13.4),(-18.5,Y0+LIFT,6.9),1.8,rails=True)
stairs((0,0.0,22.5),(0,Y0+LIFT,16.0),6.0,'stone',False)
for x in (-3.3,3.3):
    for i in range(7):
        t=i/6
        box((x,(1-t)*(Y0+LIFT)/2,16.2+t*6.0),(.5,(1-t)*(Y0+LIFT)+.35,1.05),'trim',solid=True)
        profile((x,(1-t)*(Y0+LIFT)+.17,16.2+t*6.0),[(0,.2),(.25,.26),(.42,.12),(.55,.14)],'trim',10)


def plinth(x1,z1,x2,z2,height=LIFT+.1,thick=.5):
    """A brick base wall with a stone cap and dark vents."""
    dx,dz=x2-x1,z2-z1
    w=math.hypot(dx,dz)
    a=math.atan2(-dz,dx)
    centre=((x1+x2)/2,0,(z1+z2)/2)
    box(rotated((0,height/2,0),centre,a),(w,height,thick),'damp',a,True,True)
    box(rotated((0,.22,0),centre,a),(w+.05,.44,thick+.14),'stone',a)
    box(rotated((0,height-.09,0),centre,a),(w+.05,.18,thick+.2),'trim',a)
    n=int(w/3.4)
    for i in range(n):
        x=-w/2+w*(i+.5)/n
        for side in (-1,1):
            p=rotated((x,1.55,side*(thick/2+.012)),centre,a)
            face(p,0,0,.62,.9,a if side==1 else a+PI,'book')
            for k in (-.2,0,.2):
                box(rotated((x+k,1.55,side*(thick/2+.03)),centre,a),(.035,.9,.03),'iron',a)
            box(rotated((x,2.08,side*(thick/2+.04)),centre,a),(.9,.14,.1),'trim',a)
        patch(rotated((x+1.3,.5,thick/2+.02),centre,a),random.uniform(.7,1.4),random.uniform(.7,1.6),a)


plinth(-17,12,-7.5,12)
plinth(7.5,12,17,12)
plinth(-7.5,15.9,-3,15.9)
plinth(3,15.9,7.5,15.9)
plinth(-7.5,12,-7.5,15.9)
plinth(7.5,15.9,7.5,12)
plinth(-17,-12,-1.6,-12)
plinth(1.6,-12,17,-12)
plinth(-17,-12,-17,12)
plinth(17,12,17,1.8)
plinth(17,-1.8,17,-12)
box((0,2.95,-12),(3.3,.55,.6),'trim',solid=True)
# Garden plane, divided around the descending cellar access and well.
# A ground cut is needed in the island terrain where the tunnel entrance descends.
part='Ground'
for x1,x2,z1,z2 in [(-65,-22,-65,65),(22,39,-65,65),(39,45,-65,-1.65),(39,45,1.65,65),(45,65,-65,65),(-22,22,-65,-19),(-22,-1.65,-19,-12),(1.65,22,-19,-12),(-22,22,12,65),(-22,-17,-12,12),(17,22,-12,12),(-6,6,-4,4)]:
    slab(x1,x2,z1,z2,-.04 if x2-x1>12 or z2-z1>12 else .02,'earth',.12)
# Front path and the low fountain in the front court with a dry cracked basin.
for i in range(14):
    box((0,.06,23+i*1.1),(4.5,.08,1.05),'tile',random.uniform(-.02,.02))
part='Garden'
for x,z,r in [(0,27.5,2.4)]:
    profile((x,.03,z),[(0,r+.25),(.18,r+.25),(.24,r),(.65,r),(.75,r+.10)],'stone',20,False,False)
    profile((x,.03,z),[(.75,r+.1),(.75,r-.2),(.38,r-.24),(.33,.02)],'trim',20,False,False)
    profile((x,.03,z),[(.35,.48),(.58,.48),(.67,.26),(1.35,.22),(1.42,.49),(1.55,.52)],'trim',12)
    colliders.append(((x,.42,z),(r*1.6,.84,r*1.6),0))

# Underground chamber and tunnel, ending in a stair beside the well.
part='Interior'
B=.1
slab(-8,8,-9,9,B,'stone')
for a,b,n in [((-8,9),(-8,-9),4)]:
    wall_line(*a,*b,B,3.15,n,'solid',False)
box((8,B+1.5,-5.3),(.42,3.0,7.4),'brick',solid=True)
box((8,B+1.5,5.3),(.42,3.0,7.4),'brick',solid=True)
box((-4.85,B+1.5,-9),(6.3,3.0,.42),'brick',solid=True)
box((4.85,B+1.5,-9),(6.3,3.0,.42),'brick',solid=True)
box((0,B+1.5,9),(16,3,.42),'brick',solid=True)
slab(8,39,-1.65,1.65,B,'stone')
for z in (-1.65,1.65):
    box((26,B+1.49,z),(36,2.98,.32),'brick',solid=True)
slab(8,39,-1.65,1.65,B+3.15,'stone',.25)
slab(39,45,-1.1,1.1,B,'stone',.1)
for x in range(10,39,4):
    for z in (-1.9,1.9):
        box((x,1.65,z),(.45,3.3,.25),'trim')
for z in (-1.75,1.75):
    box((28,3.33,z),(22,.2,.3),'trim')
# The rear passage gives the cellar a second route out.
slab(-2,2,-19,-9,B,'stone',.1)
for x in (-2,2):
    box((x,B+1.5,-10.5),(.32,3.0,3.0),'brick',solid=True)
part='Garden'
# Well surround with a gap for the underground stair exit.
for i in range(14):
    a=2*PI*i/16
    x,z=45+1.75*math.cos(a),1.75*math.sin(a)
    if x<44 and abs(z)<1.3: continue
    box((x,.55,z),(.70,1.1,.38),'stone',-a-PI/2,True)
for x in (43.3,46.7):
    box((x,1.75,1.5),(.19,3.5,.19),'wood',solid=True)
rod((43.3,3.25,1.5),(46.7,3.25,1.5),.13,'wood')
rod((45,3.25,1.5),(45,.66,1.5),.025,'root',6)
# Garden gate and broken iron fence, with a second gap toward the forest road.
for x in (-4.2,4.2):
    box((x,1.85,38),(1.1,3.7,1.1),'lime',solid=True)
    for y,s in [(.25,1.45),(3.65,1.5),(3.88,1.15)]: box((x,y,38),(s,.23,s),'trim')
    profile((x,3.99,38),[(0,.42),(.3,.40),(.57,.17),(.75,.06)],'trim')
for side in (-1,1):
    for i in range(9):
        x=side*(4.45+i*.32)
        z=38+side*i*.12
        rod((x,.1,z),(x,2.5+.12*math.sin(i*.5),z),.028,'iron')
        profile((x,2.5,z),[(0,.085),(.23,0)],'iron',4)
    rod((side*4.45,.5,38),(side*7.0,.5,38+side*.96),.04,'iron')
    rod((side*4.45,2.12,38),(side*7,2.12,38+side*.96),.04,'iron')
for side in (-1,1):
    for x in range(9,33,4):
        if x in (17,29): continue
        xx=side*x
        box((xx,.42,38),(3.9,.82,.45),'lime',solid=True)
        colliders.append(((xx,1.6,38),(3.9,1.6,.12),0))
        for i in range(9):
            px=xx-1.7+i*.40
            rod((px,.83,38),(px,2.38,38),.022,'iron',6)
            profile((px,2.38,38),[(0,.06),(.16,0)],'iron',4)
        rod((xx-1.95,1.87,38),(xx+1.95,1.87,38),.04,'iron')
# A small brick temple with a broken curved tower and a raised altar.
for z in (-18,-24):
    wall_line(-30,z,-24,z,.15,3.8,2,'door' if z==-18 else 'solid',True)
for x in (-30,-24):
    wall_line(x,-24,x,-18,.15,3.8,2,'solid',True)
slab(-30.5,-23.5,-24.5,-17.5,.15,'stone')
profile((-27,3.95,-21),[(0,3.2),(.45,2.7),(1.05,2.25),(1.7,1.65),(2.3,.95),(2.65,.52)],'brick',8)
profile((-27,6.55,-21),[(0,.57),(.22,.52),(.6,.12)],'trim',8)
box((-27,.55,-22.5),(1.7,.8,1.1),'stone',solid=True)
# Servants' hut and sloping tiled roof.
for z in (-17,-23): wall_line(24,z,32,z,.10,2.9,2,'door' if z==-17 else 'solid',False)
for x in (24,32): wall_line(x,-23,x,-17,.10,2.9,2,'solid',False)
slab(23.5,32.5,-23.5,-16.5,.10,'stone')
for side in (-1,1):
    prism((28,3.0,-20+side*3.4),[(-4.6,0),(0,1.5),(4.6,0)],.22,'brick')
    for i in range(8):
        z=-23.5+i
        rod((28,4.48,z),(28+side*4.7,3.0,z),.095,'wood')
    add('brick',[(28,4.5,-24),(28+side*4.8,3,-24),(28+side*4.8,3,-16),(28,4.5,-16)],[(3,2,1,0) if side>0 else (0,1,2,3)])
# Memorial stones, uneven and damaged, and swing ropes hung from a future tree.
for i in range(9):
    x=-36+(i%3)*2.4+random.uniform(-.35,.35); z=10+(i//3)*3.0
    box((x,.12,z),(1.45,.24,2.1),'stone',random.uniform(-.12,.12),True)
    box((x,.66,z-.75),(.8,1.1,.25),'damp',random.uniform(-.17,.17),True)
    profile((x,1.18,z-.75),[(0,.43),(.23,.26),(.44,.04)],'stone',8)
mark('Tree_dead_a',-27,0,23)
mark('Tree_dead_b',23,0,19)
mark('Tree_dead_c',-20,0,-25)
for x in (-28.8,-27.9): rod((x,4.6,23),(x,.98,23),.025,'root',6)
box((-28.35,.95,23),(1.13,.1,.38),'wood')
# Climbing roots on columns and exposed brickwork.
part='Exterior'
for x in (-16,-10,7,15):
    p=(x,.12,12.52)
    for i in range(8):
        q=(p[0]+random.uniform(-.35,.35),p[1]+random.uniform(.30,.57),12.51)
        rod(p,q,max(.025,.09-i*.007),'root',6)
        if i%2==0: rod(p,(p[0]+random.uniform(-.6,.6),p[1]+.5,12.5),.035,'root',5)
        p=q
for i in range(70):
    x=random.uniform(-17,17); z=random.choice((-12.4,12.4))+random.uniform(-.3,.7)
    box((x,.12,z),(random.uniform(.15,.45),random.uniform(.09,.22),.22),'brick',random.uniform(0,PI))
# Furnish rooms around the clear central routes. Furniture is movable-looking but fixed.
part='Interior'


def table(x,y,z,w=2.0,d=1.0,h=.85):
    box((x,y+h,z),(w,.13,d),'wood',solid=True)
    for a in (-1,1):
        for b in (-1,1):
            xx=x+a*(w/2-.18); zz=z+b*(d/2-.15)
            profile((xx,y,zz),[(0,.07),(.15,.09),(.48,.065),(h-.1,.1)],'wood',8)


def chair(x,y,z,a=0):
    box((x,y+.48,z),(.52,.12,.56),'wood',a)
    for xx in (-.19,.19):
        for zz in (-.2,.2):
            box(rotated((xx,.22,zz),(x,y,z),a),(.06,.46,.06),'wood',a)
        box(rotated((xx,.85,.22),(x,y,z),a),(.07,.75,.07),'wood',a)
    box(rotated((0,1.12,.22),(x,y,z),a),(.49,.12,.08),'wood',a)
    box(rotated((0,.78,.22),(x,y,z),a),(.4,.26,.045),'wood',a)


def cabinet(x,y,z,w=1.65,angle=0,books=False):
    center=(x,y,z)
    box(rotated((0,1.18,-.34),center,angle),(w,2.32,.16),'wood',angle)
    for xx in (-w/2,w/2): box(rotated((xx,1.18,0),center,angle),(.12,2.38,.78),'wood',angle)
    for yy in (.10,2.30): box(rotated((0,yy,0),center,angle),(w+.22,.19,.87),'wood',angle)
    box(rotated((0,.06,0),center,angle),(w,.12,.82),'wood',angle,True)
    if books:
        colliders.append(((x,y+1.15,z),(w,2.3,.82),angle))
        for yy in (.43,.92,1.41,1.9):
            box(rotated((0,yy,0),center,angle),(w,.08,.76),'wood',angle)
            xx=-w/2+.14
            while xx<w/2-.12:
                ww=random.uniform(.065,.15); hh=random.uniform(.22,.38)
                box(rotated((xx,yy+.05+hh/2,.08),center,angle),(ww,hh,.31),random.choice(['red','book','cloth','wood']),angle)
                xx+=ww+.025
    else:
        # A leaf sits open, giving a standing hiding pocket.
        hinge=rotated((-w/2,0,.36),center,angle)
        a=angle-1.33
        box(rotated((w/4,1.19,0),hinge,a),(w/2,2.15,.09),'wood',a)
        box(rotated((w/4,1.19,.05),center,angle),(w/2,2.15,.1),'wood',angle)
        box(rotated((w/4,1.19,.12),center,angle),(w/2-.18,1.84,.07),'green',angle)
        profile(rotated((.07,1.13,.2),center,angle),[(0,.045),(.09,.035)],'gold',8)


def trunk(x,y,z):
    box((x,y+.35,z),(1.05,.7,.62),'wood',solid=True)
    box((x,y+.74,z),(1.12,.13,.67),'green')
    for xx in (-.37,.37): box((x+xx,y+.38,z),(.085,.77,.7),'iron')
    box((x,y+.53,z+.34),(.15,.17,.045),'gold')


def drape(x,y,z,w,h,angle=0,mat='cloth'):
    # A sagging, folded sheet with an uneven lower edge.
    points=[]
    for j in range(5):
        for i in range(15):
            t=i/14; s=j/4
            xx=(t-.5)*w
            yy=h*(1-s)+(.1*math.sin(i*1.7))*s
            zz=.10*math.sin(i*2.6)+.12*math.sin(s*PI)
            points.append(rotated((xx,yy,zz),(x,y,z),angle))
    faces=[(j*15+i,j*15+i+1,(j+1)*15+i+1,(j+1)*15+i) for j in range(4) for i in range(14)]
    add(mat,points,faces)
    add(mat,[tuple(Vector(p)+Vector((0,0,.002))) for p in points],[tuple(reversed(f)) for f in faces])


def bed(x,y,z,canopy=True):
    box((x,y+.76,z),(2.1,.21,2.45),'wood',solid=True)
    box((x,y+.94,z),(1.95,.18,2.25),'cloth')
    add('kantha_1',[(x-.94,y+1.08,z-.75),(x-.94,y+1.08,z+1),(x+.94,y+1.08,z+1),(x+.94,y+1.08,z-.75)],[(0,1,2,3)],True)
    for xx in (-.94,.94):
        for zz in (-1.11,1.11):
            profile((x+xx,y,z+zz),[(0,.08),(.17,.13),(.6,.09),(2.65 if canopy else 1.2,.06)],'wood',8)
    box((x,y+1.3,z-1.15),(2.1,1.04,.11),'wood')
    if canopy:
        box((x,y+2.67,z),(2.2,.14,2.52),'wood')
        drape(x-.91,y+1.1,z,2.35,1.48,PI/2)
        drape(x,y+1.45,z-1.1,2.0,1.13)


def picture(x,y,z,w,h,angle=0,mat='painting_1'):
    center=(x,y,z)
    box(center,(w+.16,h+.16,.10),'gold',angle)
    verts=[rotated((xx,yy,.061),center,angle) for xx,yy in [(-w/2,-h/2),(w/2,-h/2),(w/2,h/2),(-w/2,h/2)]]
    add(mat,verts,[(0,1,2,3)],True)


def lamp(x,y,z):
    profile((x,y,z),[(0,.17),(.05,.17),(.13,.10),(.16,.10),(.20,.06)],'gold',10)
    profile((x,y,z),[(.2,.085),(.34,.095),(.44,.055)],'cloth',10)
    profile((x,y,z),[(.44,.065),(.49,.065)],'iron',10)


def clock(x,y,z):
    box((x,y+1.10,z),(.65,2.2,.45),'wood',solid=True)
    profile((x,y+2.18,z),[(0,.35),(.23,.30),(.37,.04)],'wood')
    box((x,y+1.55,z+.24),(.42,.94,.05),'gold')
    box((x,y+1.53,z+.275),(.34,.86,.025),'green')
    center=(x,y+1.97,z+.28)
    verts=[rotated((.24*math.cos(i*2*PI/20),.24*math.sin(i*2*PI/20),0),center,0) for i in range(20)]
    add('cloth',verts,[tuple(range(20))])
    rod(center,(x+.12,y+2.08,z+.29),.012,'iron',5)
    rod(center,(x-.02,y+2.15,z+.29),.012,'iron',5)

rooms=raise_start()
# Dining room, dance hall and music platform.
table(-13.0,Y0,9.5,5.3,1.2)
for i in range(5):
    chair(-15.0+i, Y0,8.35,PI)
    chair(-15.0+i, Y0,10.65)
for x in (-14.6,-11.4): lamp(x,Y0+.92,9.5)
cabinet(-16.2,Y0,10.7,1.7,PI/2)
clock(-5.1,Y0,11.1)
for x in (9.45,13.22): picture(x,2.65,11.71,1.22,2.15,PI,'mirror')
picture(16.7,2.65,8,1.5,2.15,-PI/2,'mirror')
for x in (10.5,15.5):
    chair(x,Y0,9.9,.35)
    drape(x,Y0+.35,10.2,.72,1.0,0)
# The fallen chandelier has curved branching arms and broken glass pendants.
for i in range(8):
    a=i*2*PI/8
    p=(13.1+.34*math.cos(a),Y0+.39,8.8+.34*math.sin(a))
    q=(13.1+1.15*math.cos(a),Y0+.12,8.8+1.15*math.sin(a))
    rod((13.1,Y0+.45,8.8),p,.045,'gold')
    rod(p,q,.036,'gold')
    profile(q,[(0,.16),(.1,.11),(.29,.035)],'cloth',6)
    rod(p,(p[0],Y0+.04,p[2]),.018,'gold',6)
rod((13.1,Y0+.45,8.8),(13.5,Y0+.94,9.0),.085,'gold')
box((15.6,Y0+.2,7.0),(1.75,.4,.65),'wood')
box((15.6,Y0+.43,7.0),(1.6,.12,.6),'green')
for i in range(16): box((14.93+i*.085,Y0+.51,7.16),(.064,.035,.24),'cloth')
# Library and storage.
for z in (-4.7,-2.0,4.5): cabinet(-16.25,Y0,z,1.85,PI/2,True)
cabinet(-16.15,Y0,1.8,1.75,PI/2)
table(-12.3,Y0,-3.1,1.6,1.1)
chair(-12.2,Y0,-4.2,PI)
trunk(-12.8,Y0,3.7)
picture(-16.7,Y0+2.8,2.2,1.0,1.3,PI/2,'painting_2')
# Kitchen and prayer room.
for x in (10.0,13.0,15.6):
    table(x,Y0,-10.1,1.5,.75,.78)
    profile((x,Y0+.88,-10.1),[(0,.28),(.17,.32),(.36,.22),(.4,.25)],'iron',10)
for x in (-1.8,1.8):
    box((x,Y0+.45,-10.65),(1.3,.9,1.15),'stone',solid=True)
    lamp(x,Y0+.91,-10.65)
picture(0,2.65,-11.70,1.4,1.6,0,'painting_2')
# Upper rooms, nursery and master bedroom.
bed(13.2,Y1,9.5)
cabinet(16.1,Y1,10.0,1.7,-PI/2)
trunk(10,Y1,10.8)
picture(13.22,Y1+2.65,11.71,1.4,1.45,PI)
bed(-13.6,Y1,9.5,False)
cabinet(-16.1,Y1,10.5,1.65,PI/2)
chair(-10.9,Y1,9.4,-.5)
trunk(-10.4,Y1,10.8)
for z in (-4.4,3.0):
    cabinet(16.1,Y1,z,1.8,-PI/2)
    cabinet(-16.1,Y1,z,1.8,PI/2)
    table(12.2,Y1,z,1.5,.8)
    table(-12.2,Y1,z,1.4,.8)
    drape(15.9,Y1+.1,z+1.15,1.5,2.7,PI/2)
    drape(-15.9,Y1+.1,z+1.15,1.5,2.7,PI/2)
for x in (-5,0,5):
    trunk(x,Y1,-10.8)
    lamp(x,Y1+.82,-10.8)
    picture(x,Y1+2.65,-11.7,1.15,1.4,0,'painting_2' if x else 'painting_1')
for y in (Y0,Y1):
    for x in (-10,10):
        for z in (-5.4,5.4):
            table(x,y,z,.6,.5,.72)
            lamp(x,y+.80,z)
    for x in (-5.2,5.2): picture(x,y+2.75,-6.24,.9,1.3,0)
raise_end(rooms)
# Cellar clutter, keeping the through-route clear.
for x,z in [(-5,-6),(-5,5),(5,-5),(5,5)]:
    trunk(x,B,z)
    profile((x+1,B,z),[(0,.38),(.18,.43),(.7,.45),(1.05,.36)],'wood',10)

U0,U1=Y0+LIFT,Y1+LIFT
# Generous marker offsets keep AI and player routes clear of furniture and walls.
item_positions=[(-11,U0,7.5),(-15,U0,7.4),(12,U0,9.6),(15,U0,7.8),(-14,U0,-3.5),(-12,U0,3.5),
 (12,U0,-9),(0,U0,-9.3),(-5,U0,-10),(5,U0,-10),(10,U0,3.1),(-5,U0,5.3),
 (10,U1,9),(-11,U1,8.3),(13,U1,-2),(-13,U1,1),(0,U1,-9),(-5,U1,-9),(5,U1,-9),
 (-4,B,4),(33,B,0),(-27,.16,-19),(28,.12,-19),(-29,.06,17)]
for i,p in enumerate(item_positions,1): mark('Item_'+str(i),*p)
for i,(x,y,z,a) in enumerate([(-15.9,U0,10.3,PI/2),(-15.5,U0,1.65,PI/2),(13.1,U1,7.9,PI),(-15.85,U1,10.1,PI/2),
 (15.75,U1,-4.7,-PI/2),(-15.75,U1,-4.7,PI/2),(15.75,U1,3.0,-PI/2),(-15.75,U1,3.0,PI/2),(6.8,B,3.8,PI),(29,.12,-21,0)],1):
    mark('Hide_'+str(i),x,y,z,a)
for i,p in enumerate([(0,U0,5.45),(14,U0,9.2),(-13,U0,-5),(0,U1,-5.2),(0,B,-5),(-25,.04,18)],1): mark('GhostSpawn_'+str(i),*p)
for i,p in enumerate([(0,.02,33),(-7,.02,17),(7,.02,17),(2.5,U0,1),(-7.2,U0,4.9),(7.2,U0,4.9),(-7.2,U0,-3.7),(7.2,U0,-3.7),
 (0,U0,-8.3),(-13,U0,-1),(13,U0,-1),(-7.2,U1,4.8),(7.2,U1,4.8),(0,U1,-5.2),(0,B,0),(41,.12,0)],1): mark('Patrol_'+str(i),*p)
for i in range(8): mark('Start_'+str(i+1),-2.4+(i%4)*1.6,.02,39+(i//4)*1.6,0)
for i,p in enumerate([(0,.02,44),(58,.02,0),(-29,.02,45)],1): mark('Exit_'+str(i),*p)
for i,p in enumerate([(-13,U0+2.4,9),(13,U0+2.6,9),(-13,U0+2.1,-3),(13,U0+2.1,-9),(0,U0+2.4,-9),(0,U0+2.5,5.3),
 (-13,U1+2.2,9),(13,U1+2.2,9),(13,U1+2.2,-3),(-13,U1+2.2,-3),(0,U1+2.2,-9),(0,B+2.2,0),(27,B+2.2,0),(0,2.8,15)],1): mark('Lamp_'+str(i),*p)
for i,p in enumerate(item_positions[:18]+[(0,2.27+LIFT,7.35),(0,.05,25)],1): mark('Noise_'+str(i),*p)
# Openable leaves supplement open arches so the chase routes stay connected.
for x,y,z,a in [(-8.6,Y0,8,PI/2),(8.6,Y0,8,PI/2),(-8.6,Y0,-4.9,PI/2),(8.6,Y0,-4.9,PI/2),
 (-8.6,Y1,8,PI/2),(8.6,Y1,8,PI/2),(-8.6,Y1,-4.9,PI/2),(8.6,Y1,-4.9,PI/2),(0,Y0,-6.5,0),(0,Y1,-6.5,0)]:
    doors.append(((x,y,z),a))
doors[:]=[((p[0],p[1]+LIFT,p[2]),a) for p,a in doors]
part='Door'
box((.56,1.12,0),(1.12,2.24,.12),'wood')
for yy in (.45,1.5):
    box((.56,yy,.065),(.85,.68,.04),'green')
    box((.56,yy,-.065),(.85,.68,.04),'green')
for z in (-.10,.10): rod((.91,1.05,z),(.91,1.05,z+(.08 if z>0 else -.08)),.045,'gold')


# Additional stepped molding, water stains, weeds and broken paving edges.
def track(points, width):
    for a,b in zip(points,points[1:]):
        dx,dz=b[0]-a[0],b[1]-a[1]
        length=math.hypot(dx,dz)
        ux,uz=-dz/length*width/2,dx/length*width/2
        verts=[(a[0]+ux,.025,a[1]+uz),(a[0]-ux,.025,a[1]-uz),(b[0]-ux,.025,b[1]-uz),(b[0]+ux,.025,b[1]+uz)]
        add('earth',verts,[(3,2,1,0)])


part='Ground'
track([(75,0),(55,8),(38,17),(23,29),(5,39)],4.0)
track([(5,75),(4,58),(0,40)],4.0)
part='Exterior'

facade=raise_start()
for x in (-16.8,-13.25,-9.47,-5.7,-1.9,1.9,5.7,9.47,13.25,16.8):
    for y in (4.35,8.72):
        box((x,y,12.52),(.34,.29,.3),'trim')
    for yy in (.65,5.16):
        patch((x+random.uniform(-.21,.21),yy,12.24),.62,random.uniform(.5,1.1),0)
raise_end(facade)
part='Garden'
for x,z in [(-26,23),(21,18),(-25,-26),(-35,1),(33,15),(39,-4),(-30,32),(28,32),(17,-23)]:
    for j in range(17):
        xx=x+random.uniform(-1.7,1.7); zz=z+random.uniform(-1.7,1.7)
        for i in range(5):
            a=random.uniform(0,2*PI); h=random.uniform(.16,.65); w=random.uniform(.025,.06)
            points=[(xx-w*math.cos(a),.02,zz-w*math.sin(a)),(xx+w*math.cos(a),.02,zz+w*math.sin(a)),(xx+.18*math.sin(a),h,zz-.18*math.cos(a))]
            add('weed',points,[(0,1,2)])
for x,z in [(-22,9),(22,8),(-17,-17),(17,-17),(-18,31),(18,32),(28,-31),(-35,-27),(-29,31),(26,26)]:
    mark('Tree_dead_'+chr(97+len([m for m in markers if m[0].startswith('Tree_dead_')])),x,0,z)
for j in range(32):
    x=random.choice((-1,1))*random.uniform(2.6,7.2); z=random.uniform(17,35)
    box((x,.055,z),(random.uniform(.16,.5),.09,random.uniform(.2,.45)),'stone',random.uniform(0,PI))
part='Interior'
inside=raise_start()
for y in (Y0,Y1):
    for x in (-16.73,16.73):
        for z in (-8,0,8):
            box((x,y+.42,z),(.07,.76,1.45),'wood')
    for x in (-13.22,9.45):
        box((x,y+1.08,11.74),(1.15,.08,.12),'wood')
for x,z,w,d in [(-13,9.5,6.25,2.8),(13,9.4,4.2,2.8)]:
    y=Y0+.006
    add('red',[(x-w/2,y,z-d/2),(x-w/2,y,z+d/2),(x+w/2,y,z+d/2),(x+w/2,y,z-d/2)],[(0,1,2,3)])
    for side in (-1,1):
        box((x+side*(w/2-.07),y+.004,z),(.06,.008,d),'gold')

raise_end(inside)
# Forty years of neglect: sheets, frames, webs, papers, toys, photographs and the prayer room.
def dust_sheet(x,y,z,w,d,h):
    """A sheet thrown over something of this size; it hangs in folds nearly to the floor."""
    n=12
    points=[]
    for j in range(n+1):
        for i in range(n+1):
            u,v=i/n*2-1,j/n*2-1
            edge=max(abs(u),abs(v))
            fall=max(0,(edge-.62)/.38)
            fold=.05*math.sin(u*11+v*3)*fall+.05*math.sin(v*13)*fall
            points.append((x+u*w/2*(1+.22*fall)+fold, y+h+.04-(h-.08)*fall**.8+random.uniform(-.018,.018), z+v*d/2*(1+.22*fall)+fold))
    faces=[(j*(n+1)+i,(j+1)*(n+1)+i,(j+1)*(n+1)+i+1,j*(n+1)+i+1) for j in range(n) for i in range(n)]
    add('sheet',points,faces)


def cobweb(x,y,z,sx,sz,size=.9):
    c=Vector((x,y,z))
    spokes=[Vector((sx,-.05,.02*sz)),Vector((sx*.8,-.45,sz*.45)),Vector((sx*.55,-.7,sz*.6)),Vector((sx*.3,-.45,sz*.85)),Vector((.02*sx,-.05,sz))]
    spokes=[v.normalized()*size*random.uniform(.75,1.1) for v in spokes]
    def thread(a,b):
        side=(b-a).cross(Vector((.3,.5,.8))).normalized()*.002
        add('web',[tuple(a-side),tuple(b-side),tuple(b+side),tuple(a+side)],[(0,1,2,3),(3,2,1,0)])
    for v in spokes:
        thread(c,c+v)
    for ring in (.3,.47,.64,.81,.96):
        for a,b in zip(spokes,spokes[1:]):
            mid=(a+b)*.45*ring
            thread(c+a*ring,c+mid)
            thread(c+mid,c+b*ring)


def papers(x1,x2,z1,z2,y,count):
    for i in range(count):
        x,z,a=random.uniform(x1,x2),random.uniform(z1,z2),random.uniform(0,2*PI)
        pts=[rotated((dx,random.uniform(.004,.02),dz),(x,y,z),a) for dx,dz in [(-.1,-.14),(-.1,.14),(.1,.14),(.1,-.14)]]
        add('paper',pts,[(0,1,2,3)])


def portrait(x,y,z,w,h,angle=0,tilt=0.0):
    """An old photograph of a person who never lived: a pale oval and shoulders, no face."""
    c=(x,y,z)
    for dx,dy,fw,fh in [(0,h/2,w+.1,.06),(0,-h/2,w+.1,.06),(-w/2,0,.06,h),(w/2,0,.06,h)]:
        box(rotated((dx+dy*tilt,dy-dx*tilt,.02),c,angle),(fw,fh,.05),'wood',angle)
    face(rotated((0,0,.012),c,angle),0,0,w,h,angle,'paper')
    head=[rotated((w*.17*math.cos(i*PI/8)-tilt*h*.1,h*.1+h*.19*math.sin(i*PI/8),.02),c,angle) for i in range(16)]
    add('sepia',head,[tuple(range(16))])
    body=[rotated((dx*w,dy*h,.019),c,angle) for dx,dy in [(-.36,-.47),(.36,-.47),(.3,-.22),(.1,-.08),(-.1,-.08),(-.3,-.22)]]
    add('sepia',body,[tuple(range(6))])


def broken_frame(x,y,z,a):
    """A frame that fell: it lies in pieces with its picture torn out."""
    for dx,dz,length,turn in [(0,-.3,.8,0),(-.42,.02,.62,PI/2+.12),(.38,.1,.4,PI/2-.35),(.1,.36,.55,.3)]:
        box(rotated((dx,.04,dz),(x,y,z),a),(length,.05,.07),'gold',a+turn)
    add('painting_2',[rotated(p,(x,y,z),a) for p in [(-.3,.012,-.22),(-.34,.014,.2),(.12,.05,.26),(.26,.013,-.2)]],[(0,1,2,3)],True)
    for i in range(6):
        add('mirror',[rotated((random.uniform(-.5,.5),.012,random.uniform(-.4,.5)),(x,y,z),a) for _ in range(3)],[(0,1,2),(2,1,0)])


def toys(x,y,z):
    # A wooden horse on rockers, blocks, a top and a little cart.
    for s in (-.14,.14):
        for i in range(6):
            t0,t1=i/6-.5,(i+1)/6-.5
            rod((x+t0*.8,y+.03+t0*t0*.3,z+s),(x+t1*.8,y+.03+t1*t1*.3,z+s),.022,'red',6)
        for xx in (-.18,.18):
            rod((x+xx,y+.05,z+s),(x+xx*.8,y+.34,z+s*.5),.028,'wood',6)
    box((x,y+.4,z),(.5,.17,.18),'wood')
    box((x+.26,y+.55,z),(.13,.3,.12),'wood')
    box((x+.34,y+.69,z),(.22,.11,.11),'wood')
    rod((x-.25,y+.44,z),(x-.38,y+.25,z),.03,'root',6)
    for i in range(5):
        xx,zz=x+random.uniform(-.9,.9),z+random.uniform(.35,.9)
        box((xx,y+.06,zz),(.11,.11,.11),random.choice(['red','green','cloth','book']),random.uniform(0,PI))
    profile((x-.6,y+.01,z+.5),[(0,.005),(.08,.075),(.11,.03),(.16,.012)],'red',10)
    box((x+.7,y+.12,z-.3),(.34,.1,.22),'green',.6)
    for dx in (-.14,.14):
        for dz in (-.13,.13):
            rod((x+.7+dx,y+.07,z-.3+dz-.015),(x+.7+dx,y+.07,z-.3+dz+.015),.06,'wood',10)


def prayer_room(y):
    """The family shrine in the back room: steps of stone, brass, lamps and dry flowers."""
    box((0,y+.3,-11.0),(2.6,.6,1.3),'stone',solid=True)
    box((0,y+.75,-11.25),(1.9,.3,.8),'trim',solid=True)
    for x in (-.85,.85):
        column(x,-11.3,y+.6,1.9,.08)
    prism((0,y+2.5,-11.3),[(-1.1,0),(1.1,0),(.6,.28),(0,.75),(-.6,.28)],.18,'trim')
    face((0,y+1.55,-11.55),0,0,1.2,1.3,0,'red')
    profile((0,y+.9,-11.2),[(0,.22),(.08,.24),(.16,.12),(.5,.09),(.62,.16),(.66,.02)],'gold',12)
    for x in (-1.0,-.55,.55,1.0):
        profile((x,y+.6,-10.55),[(0,.08),(.03,.09),(.06,.035),(.2,.03),(.23,.085),(.26,.07)],'gold',10)
    for x in (-.3,.3):
        profile((x,y+.6,-10.5),[(0,.11),(.1,.15),(.2,.1),(.25,.06),(.28,.08)],'gold',12)
    for i in range(22):
        t=i/21
        xx=-1.05+2.1*t
        sag=math.sin(t*PI)
        profile((xx,y+2.35-.35*sag,-11.18),[(0,.015),(.035,.045),(.07,.012)],'root' if i%3 else 'red',7)
    for i in range(7):
        rod((-.12+i*.04,y+.62,-10.48),(-.16+i*.055,y+.88,-10.48),.004,'root',4)
    for i in range(14):
        a=i*2.4
        box((math.cos(a)*(.3+i*.06),y+.012,-9.9+math.sin(a)*.45),(.07,.012,.05),'root',a)
    drape(-2.55,y+.1,-11.4,.9,2.4,.25,'red')
    mark('Altar_1',0,y+.62,-10.45)


clutter=raise_start()
part='Interior'
prayer_room(Y0)
for x,y,z,w,d,h in [(-10.4,Y0,3.6,1.5,.9,1.0),(-15.4,Y0,-10.6,1.8,1.1,.9),(11.6,Y0,4.3,1.3,1.3,1.1),(14.8,Y0,-3.6,2.0,1.0,.8),
                    (-9.9,Y1,-3.2,1.1,1.1,.9),(11.0,Y1,9.0,1.0,1.4,.8),(-3.6,Y1,-10.4,1.6,.9,1.2),(14.6,Y1,1.6,1.2,1.2,1.0),
                    (-12.8,Y1,-9.6,2.2,1.2,.85),(4.4,Y0,10.3,1.9,.9,.95)]:
    dust_sheet(x,y,z,w,d,h)
    colliders.append(((x,y+h/2,z),(w*.85,h,d*.85),0))
for y in (Y0,Y1):
    for x1,x2,z1,z2 in [(-16.6,-9,-11.6,-7),(-16.6,-9,-6,-.5),(-16.6,-9,.5,6),(-16.6,-9,7,11.6),(9,16.6,-11.6,-7),(9,16.6,-6,-.5),(9,16.6,.5,6),(9,16.6,7,11.6)]:
        papers(x1,x2,z1,z2,y,9)
        for cx,cz,sx,sz in [(x1-.35,z1-.35,1,1),(x2+.35,z2+.35,-1,-1)]:
            if random.random()<.75:
                cobweb(cx+.22*sx,y+3.95,cz+.22*sz,sx,sz,random.uniform(.8,1.4))
    papers(-5.6,5.6,4.4,11.2,y,14)
    papers(-5.6,5.6,-11.2,-6.9,y,8)
for x,y,z,a in [(-11.5,Y0,5.3,.4),(13.6,Y0,-5.2,2.1),(-2.2,Y1,10.4,1.1),(10.4,Y1,-9.8,3.6),(-15.0,Y1,-2.2,.9),(3.2,Y0,9.9,4.4)]:
    broken_frame(x,y,z,a)
for i,(x,y,z,a) in enumerate([(-16.72,Y0,-9.6,PI/2),(-16.72,Y0,-8.6,PI/2),(-16.72,Y0,-7.7,PI/2),(16.72,Y0,4.6,-PI/2),(16.72,Y0,5.5,-PI/2),
                    (-4.6,Y1,-11.72,0),(-3.7,Y1,-11.72,0),(2.6,Y1,-11.72,0),(16.72,Y1,-9.4,-PI/2),(-16.72,Y1,6.0,PI/2),(-2.2,Y0,-11.72,0),(2.2,Y0,-11.72,0)]):
    portrait(x,y+1.95+random.uniform(-.12,.12),z,random.uniform(.45,.62),random.uniform(.62,.8),a,random.uniform(-.09,.09))
toys(12.0,Y1,7.2)
toys(-12.6,Y1,-4.0)
for x,z in [(-15.2,3.0),(13.0,-2.0),(3.5,-10.4)]:
    cobweb(x,Y0+3.95,z,1,1,.7)
# Noisy boards along the ways people take.
for x,y,z in [(-3,Y0,5.6),(3,Y0,9.0),(-10,Y0,-3.6),(10.4,Y0,3.6),(-12.6,Y0,7.0),(12.4,Y0,-7.8),(0,Y0,-7.4),
              (-3,Y1,5.6),(4,Y1,-5.4),(-11,Y1,3.6),(11,Y1,-3.6),(-13,Y1,-8.0),(13,Y1,7.0)]:
    mark('Board_'+str(len([m for m in markers if m[0].startswith('Board_')])+1),x,y,z)
raise_end(clutter)
part='Interior'
papers(-7,7,-8,8,B,26)
for x,z,sx,sz in [(-7.7,-8.7,1,1),(7.7,8.7,-1,-1),(-7.7,8.7,1,-1),(7.7,-8.7,-1,1)]:
    cobweb(x,B+2.75,z,sx,sz,1.3)
for x in (12,19,26,34):
    cobweb(x,B+2.7,-1.45,1,1,.8)


def export_models():
    for section in ('Exterior','Interior','Ground','Garden','Door'):
        bpy.ops.object.select_all(action='DESELECT')
        triangles=0
        for (group,mat),(vs,fs,colors,uvs) in meshes.items():
            if group!=section: continue
            mesh=bpy.data.meshes.new(mat)
            mesh.from_pydata(vs,[],fs)
            mesh.update()
            uv=mesh.uv_layers.new(name='UVMap')
            color=mesh.color_attributes.new(name='Color',type='FLOAT_COLOR',domain='CORNER')
            for i,v in enumerate(uvs): uv.data[i].uv=v
            for i,v in enumerate(colors): color.data[i].color=v
            material=bpy.data.materials.get(mat) or bpy.data.materials.new(mat)
            material.diffuse_color=(*[min(1,c) for c in MATERIALS[mat][1]],1)
            mesh.materials.append(material)
            obj=bpy.data.objects.new(mat,mesh)
            bpy.context.collection.objects.link(obj)
            obj.select_set(True)
            triangles+=sum(len(f)-2 for f in fs)
        bpy.ops.export_scene.gltf(filepath=str(MODELS/(section.lower()+'.glb')),export_format='GLB',use_selection=True,export_yup=True,export_materials='EXPORT',export_vertex_color='ACTIVE')
        print(section,triangles,'triangles')


def v(p): return 'Vector3(%s)' % ', '.join(f'{n:.5f}' for n in p)


def save_scene():
    # The scene contains independent collision ramps, marker poses and reusable door instances.
    resources=['[ext_resource type="Script" path="res://zones/mansion/mansion.gd" id="1"]',
               '[ext_resource type="PackedScene" path="res://zones/mansion/models/exterior.glb" id="2"]',
               '[ext_resource type="PackedScene" path="res://zones/mansion/models/interior.glb" id="3"]',
               '[ext_resource type="PackedScene" path="res://zones/mansion/models/ground.glb" id="4"]',
               '[ext_resource type="PackedScene" path="res://zones/mansion/door.tscn" id="5"]',
               '[ext_resource type="PackedScene" path="res://zones/mansion/models/garden.glb" id="7"]']
    nav=OUT/'navigation.tres'
    if nav.exists(): resources.append('[ext_resource type="NavigationMesh" path="res://zones/mansion/navigation.tres" id="6"]')
    subs=[]; nodes=[]
    def node(name,typ,parent,props=''):
        nodes.append(f'[node name="{name}" type="{typ}" parent="{parent}"]\n{props}')
    nodes.append('[node name="Mansion" type="Node3D"]\nscript = ExtResource("1")\ntitle = "Abandoned zamindar mansion"\nnear_distance = 110.0')
    node('Near','Node3D','.')
    for name,res,parent in [('Exterior',2,'.'),('Interior',3,'Near'),('Ground',4,'.'),('Garden',7,'.')]:
        nodes.append(f'[node name="{name}" parent="{parent}" instance=ExtResource("{res}")]')
    node('Collision','StaticBody3D','.', 'collision_layer = 1\ncollision_mask = 0')
    for i,col in enumerate(colliders):
        if col[0]=='ramp':
            _,a,b,w=col
            dx,dy,dz=[b[j]-a[j] for j in range(3)]
            run=math.hypot(dx,dz); angle=math.atan2(-dz,dx)
            c=math.cos(angle); s=math.sin(angle)
            verts=[(x*c+z*s,y,-x*s+z*c) for x,y,z in [(0,-.25,-w/2),(0,-.25,w/2),(0,0,-w/2),(0,0,w/2),(run,dy-.25,-w/2),(run,dy-.25,w/2),(run,dy,-w/2),(run,dy,w/2)]]
            flat=', '.join(f'{f:.5f}' for p in verts for f in p)
            subs.append(f'[sub_resource type="ConvexPolygonShape3D" id="C{i}"]\npoints = PackedVector3Array({flat})')
            node(f'Ramp{i}','CollisionShape3D','Collision',f'position = {v(a)}\nshape = SubResource("C{i}")')
        else:
            p,size,angle=col
            subs.append(f'[sub_resource type="BoxShape3D" id="C{i}"]\nsize = {v(size)}')
            node(f'Box{i}','CollisionShape3D','Collision',f'position = {v(p)}\nrotation = {v((0,angle,0))}\nshape = SubResource("C{i}")')
    node('Occluders','Node3D','.')
    for i,(p,size,a) in enumerate(occluders):
        subs.append(f'[sub_resource type="BoxOccluder3D" id="O{i}"]\nsize = {v(size)}')
        node(f'Wall{i}','OccluderInstance3D','Occluders',f'position = {v(p)}\nrotation = {v((0,a,0))}\noccluder = SubResource("O{i}")')
    node('Markers','Node3D','.')
    for name,p,a in markers:
        node(name,'Marker3D','Markers',f'position = {v(p)}\nrotation = {v((0,a,0))}')
    node('Lamps','Node3D','Near')
    for i,p in enumerate([(0,2.65+LIFT,5.3),(13,2.4+LIFT,9),(-13,2.1+LIFT,-3),(0,B+2.1,0)]):
        node(f'Wick{i+1}','OmniLight3D','Near/Lamps',f'position = {v(p)}\nlight_color = Color(1, 0.71, 0.37, 1)\nlight_energy = 0.38\nomni_range = 5.5\ndistance_fade_enabled = true\ndistance_fade_begin = 16.0\ndistance_fade_length = 12.0')
    node('Doors','Node3D','Near')
    for i,(p,a) in enumerate(doors):
        hinge=rotated((-.55,0,0),p,a)
        nodes.append(f'[node name="Door{i+1}" parent="Near/Doors" instance=ExtResource("5")]\nposition = {v(hinge)}\nrotation = {v((0,a,0))}')
    if nav.exists(): node('NavigationRegion3D','NavigationRegion3D','.', 'navigation_mesh = ExtResource("6")')
    (OUT/'mansion.tscn').write_text('[gd_scene format=3]\n\n'+'\n'.join(resources)+'\n\n'+'\n\n'.join(subs)+'\n\n'+'\n\n'.join(nodes)+'\n',encoding='utf8')


def save_materials():
    for name,(tex,tint) in MATERIALS.items():
        path=OUT/'materials'/f'{name}.tres'
        if tex is None:
            path.write_text(f'[gd_resource type="StandardMaterial3D" format=3]\n[resource]\nresource_name = "{name}"\ntransparency = 1\ncull_mode = 2\nalbedo_color = Color({tint[0]}, {tint[1]}, {tint[2]}, 0.4)\nroughness = 1.0\n',encoding='utf8')
            continue
        if tex.startswith('art/'):
            path.write_text(f'[gd_resource type="StandardMaterial3D" format=3]\n[ext_resource type="Texture2D" path="res://textures/{tex}.jpg" id="1"]\n[resource]\nalbedo_texture = ExtResource("1")\nroughness = 0.94\n',encoding='utf8')
            continue
        suffixes=('_diff_2k','_nor_gl_2k','_arm_2k') if tex=='wooden_military_crate' else ('_diffuse','_nor_gl','_arm')
        lines=['[gd_resource type="ShaderMaterial" format=3]','[ext_resource type="Shader" path="res://shaders/building.gdshader" id="1"]']
        for i,s in enumerate(suffixes,2): lines.append(f'[ext_resource type="Texture2D" path="res://textures/{tex}{s}.jpg" id="{i}"]')
        lines.extend(['[ext_resource type="Texture2D" path="res://textures/fx/noise.png" id="5"]','[resource]',f'resource_name = "{name}"','shader = ExtResource("1")'])
        for i,key in enumerate(('albedo_tex','normal_tex','orm_tex','noise_tex'),2): lines.append(f'shader_parameter/{key} = ExtResource("{i}")')
        lines.append(f'shader_parameter/tint = Color({tint[0]}, {tint[1]}, {tint[2]}, 1)')
        lines.append('shader_parameter/metallic_scale = 0.0')
        if name=='mirror': lines.append('shader_parameter/roughness_scale = 0.21')
        path.write_text('\n'.join(lines)+'\n',encoding='utf8')


export_models()
save_materials()
save_scene()

