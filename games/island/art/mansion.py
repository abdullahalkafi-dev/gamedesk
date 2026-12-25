"""Build the mansion from masonry, timber and ironwork parts in metres."""
import math
import random
from pathlib import Path
from collections import defaultdict
import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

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
    'gravel': ('gravel_road', (1.05, 0.93, 0.76)),
    'brass': ('rusty_metal_02', (1.25, 0.95, 0.42)),
    'clay': ('brown_mud_dry', (1.0, 0.68, 0.45)),
    'black': ('concrete_wall_007', (0.035, 0.03, 0.028)),
    'flame': (None, (1.0, 0.55, 0.14)),
    'curtain': (None, (0.32, 0.27, 0.2)),
    'shaft': (None, (0.34, 0.47, 0.75)),
    'writing': (None, (1.0, 1.0, 1.0)),
    'net': (None, (0.62, 0.6, 0.52)),
    'glass': (None, (0.45, 0.62, 0.55)),
    'glaze': (None, (0.12, 0.2, 0.16)),
    'marble_white': ('concrete_floor_worn_001', (1.25, 1.2, 1.05)),
    'marble_black': ('concrete_floor_worn_001', (0.13, 0.12, 0.11)),
    'red_cement': ('concrete_floor_worn_001', (0.62, 0.17, 0.1)),
    'teak': ('concrete_wall_007', (0.26, 0.11, 0.05)),
    'leaf': (None, (0.09, 0.17, 0.05)),
    'marigold': (None, (0.85, 0.36, 0.03)),
}
# Faces longer than this are cut up, so that the baked occlusion can change across them.
CELL = 1.1
# Never cut, never darken and never hide light.
THIN = {'web', 'weed', 'flame', 'curtain', 'shaft', 'writing', 'net', 'leaf'}
# Turned and cast things: their rings are curved through more points.
TURNED = {'brass', 'gold', 'clay', 'black', 'glaze', 'glass', 'teak'}
# The main house stands on a plinth, so the cellar under it is at ground level and nothing is buried.
LIFT = 3.15
GATE_W, GATE_H = 1.18, 2.28      # an opening with a door in it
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


def add(mat, vertices, faces, mapped=False, coords=None, shade=None):
    vs, fs, colors, uvs = meshes[part, mat]
    for face in faces:
        points = [Vector(vertices[i]) for i in face]
        normal = (points[1] - points[0]).cross(points[2] - points[0])
        axis = max(range(3), key=lambda i: abs(normal[i]))
        for cell in cut(points) if len(points) == 4 and not mapped and coords is None and shade is None and mat not in THIN else [points]:
            n = len(vs)
            vs.extend((p.x, -p.z, p.y) for p in cell)
            fs.append(tuple(range(n, len(vs))))
            for j, p in enumerate(cell):
                grime = 0.26 + 0.38 * math.exp(-max(0, p.y % 4.4) * 1.5)
                moss = max(0, 0.68 - max(0, p.y) * 0.15) * random.uniform(.6, 1.15)
                if part == 'Ground':                  # laid ground is neither grimy nor mossy like a wall
                    grime, moss = random.uniform(.0, .16), random.uniform(.0, .2)
                    if shade is not None:
                        grime, moss = shade[face[j]]
                elif part in ('Interior', 'Rocker', 'Door'):
                    moss *= .25
                colors.append((1.0, grime, moss, 1))
                if coords is not None:
                    uvs.append(coords[face[j]])
                elif mapped:
                    uvs.append(((0, 0), (1, 0), (1, 1), (0, 1))[j])
                else:
                    u, v = ((p.z, p.y), (p.x, p.z), (p.x, p.y))[axis]
                    uvs.append((u * .75, v * .75))


def cut(q):
    """A large four-cornered face as a grid of small ones."""
    nu = max(1, math.ceil(max((q[1] - q[0]).length, (q[2] - q[3]).length) / CELL))
    nv = max(1, math.ceil(max((q[3] - q[0]).length, (q[2] - q[1]).length) / CELL))
    def at(u, v):
        return q[0].lerp(q[1], u).lerp(q[3].lerp(q[2], u), v)
    return [[at(i / nu, j / nv), at((i + 1) / nu, j / nv), at((i + 1) / nu, (j + 1) / nv), at(i / nu, (j + 1) / nv)]
            for i in range(nu) for j in range(nv)]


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


def curved(rings, steps=3):
    """The same outline through more rings, bent smoothly between the given ones."""
    out = []
    for i in range(len(rings)-1):
        p = [rings[max(i-1,0)], rings[i], rings[i+1], rings[min(i+2,len(rings)-1)]]
        for k in range(steps):
            t = k/steps
            out.append(tuple(.5*(2*p[1][a]+(p[2][a]-p[0][a])*t+(2*p[0][a]-5*p[1][a]+4*p[2][a]-p[3][a])*t*t+(3*p[1][a]-p[0][a]-3*p[2][a]+p[3][a])*t**3) for a in (0,1)))
    out.append(rings[-1])
    return [(y, max(r, .0005)) for y,r in out]


def profile(center, rings, mat, sides=12, flute=False, caps=True):
    if sides >= 8 and not flute:
        wide = max(r for _,r in rings)
        sides = max(sides, 24 if wide > .12 else 16 if wide > .06 else 10)
        if mat in TURNED and len(rings) > 2 and .08 < wide < .6:
            rings = curved(rings, 2)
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


def rod(a,b,r,mat,sides=12):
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
    if opening=='gate':
        doorway(center,w,h,angle,thick)
    elif opening=='solid':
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


def doorway(center,w,h,angle,thick):
    """A flat headed opening that a door leaf fills, with a wooden frame."""
    for side in (-1,1):
        box(rotated((side*(w+GATE_W)/4,h/2,0),center,angle),((w-GATE_W)/2,h,thick),'lime',angle,True,True)
        box(rotated((side*(GATE_W/2+.06),GATE_H/2,0),center,angle),(.13,GATE_H,thick+.06),'wood',angle)
    box(rotated((0,(GATE_H+h)/2,0),center,angle),(GATE_W,h-GATE_H,thick),'lime',angle,True,True)
    box(rotated((0,GATE_H+.07,0),center,angle),(GATE_W+.38,.15,thick+.08),'wood',angle)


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
        wall_line(x,-6.5,x,6.5,y,4.4,4,['gate','door','door','door'],False)
        wall_line(x,6.5,x,9.5,y,4.4,1,'gate',False)
        wall_line(x,9.5,x,12,y,4.4,1,'solid',False)
    for x1,x2 in [(-17,-8.6),(8.6,17)]:
        wall_line(x1,-6.5,x2,-6.5,y,4.4,2,'door',False)
        wall_line(x1,6.5,x2,6.5,y,4.4,2,'solid',False)
    wall_line(-6,-6.5,6,-6.5,y,4.4,3,['door','gate','door'],False)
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
def patch_of_ground(cx,cz,rx,rz,mat,y=.02,sides=28):
    """An uneven patch of laid ground with a ragged edge."""
    ring=[]
    for i in range(sides):
        a=2*PI*i/sides
        k=random.uniform(.84,1.08)
        ring.append((cx+rx*k*math.copysign(abs(math.cos(a))**.6,math.cos(a)),y,cz+rz*k*math.copysign(abs(math.sin(a))**.6,math.sin(a))))
    for i in range(sides):
        add(mat,[(cx,y,cz),ring[(i+1)%sides],ring[i]],[(0,1,2)])


part='Ground'
patch_of_ground(0,1,19,14,'gravel',.02,40)
patch_of_ground(0,21,7.5,9,'gravel',.028)
patch_of_ground(28,0,13,2.6,'earth',.034,20)
patch_of_ground(-27,-20,5.5,5.5,'earth',.034,16)
patch_of_ground(28,-20,6,5,'earth',.034,16)
patch_of_ground(-33,13,5,6,'earth',.034,16)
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
# The gate with its two brick piers, and one old wall round the whole compound.
for x in (-4.2,4.2):
    box((x,1.85,38),(1.1,3.7,1.1),'lime',solid=True)
    for y,s in [(.25,1.45),(3.65,1.5),(3.88,1.15)]: box((x,y,38),(s,.23,s),'trim')
    profile((x,3.99,38),[(0,.42),(.3,.40),(.57,.17),(.75,.06)],'trim')
    patch((x,.4,38.57),.8,1.3,0)
for side in (-1,1):                              # both leaves stand open into the garden, rusted in place
    hinge=(side*3.65,0,38.0)
    a=-side*1.95
    def leaf(x,y,side=side,hinge=hinge,a=a):
        return rotated((-side*x,y,0),hinge,a)
    for i in range(13):
        x=.14+i*.265
        top=2.35+.55*math.sin(i/12*PI/2)
        rod(leaf(x,.18),leaf(x,top),.022,'iron',6)
        profile(leaf(x,top),[(0,.055),(.17,0)],'iron',4,False,False)
    for y in (.3,1.2,2.25):
        rod(leaf(.05,y),leaf(3.4,y),.035,'iron')
    colliders.append((leaf(1.75,1.2),(3.4,2.4,.1),a))


def old_wall(a,b,h=2.6):
    """A run of brick wall with a coping, piers, fallen plaster and places where the top has come down."""
    dx,dz=b[0]-a[0],b[1]-a[1]
    length=math.hypot(dx,dz)
    angle=math.atan2(-dz,dx)
    n=max(1,round(length/2.6))
    step=length/n
    for i in range(n):
        t=(i+.5)/n
        c=(a[0]+dx*t,0,a[1]+dz*t)
        broken=random.random()<.16
        height=h*random.uniform(.55,.68) if broken else h+random.uniform(-.06,.06)
        box((c[0],height/2,c[2]),(step+.02,height,.42),'damp' if random.random()<.45 else 'lime',angle)
        colliders.append(((c[0],h/2,c[2]),(step,h,.42),angle))
        if broken:
            for k in range(int(step/.24)):
                xx=-step/2+.12+k*.24
                for row in range(random.randrange(0,5)):
                    box(rotated((xx+random.uniform(-.03,.03),height+.045+row*.09,0),c,angle),(.22,.085,.4),'brick',angle+random.uniform(-.08,.08))
            for k in range(12):
                box(rotated((random.uniform(-step/2,step/2),.07,random.choice((-1,1))*random.uniform(.3,1.1)),c,angle),(.24,.12,.13),'brick',random.uniform(0,PI))
        else:
            box((c[0],height+.07,c[2]),(step+.04,.14,.56),'trim',angle)
        for side in (-1,1):
            if random.random()<.5:
                patch(rotated((random.uniform(-.5,.5),random.uniform(.2,.9),side*.222),c,angle),random.uniform(.6,1.4),random.uniform(.5,1.1),angle+(0 if side==1 else PI))
        if i%2==0:
            p=(a[0]+dx*i/n,0,a[1]+dz*i/n)
            box((p[0],(h+.2)/2,p[2]),(.58,h+.2,.58),'lime',angle)
            box((p[0],h+.3,p[2]),(.72,.16,.72),'trim',angle)


for a,b in [((-41,38),(-31.2,38)),((-26.8,38),(-4.7,38)),((4.7,38),(52,38)),((52,38),(52,14.5)),((52,4.5),(52,-34)),((52,-34),(-41,-34)),((-41,-34),(-41,38))]:
    old_wall(a,b)
for z in (4.5,14.5):
    box((52,1.6,z),(.8,3.2,.8),'lime',solid=True)
    profile((52,3.2,z),[(0,.55),(.25,.45),(.5,.1)],'trim',8)
for k in range(40):                              # what is left of the fallen part by the path to the forest
    x=random.choice((random.uniform(-32.2,-30.6),random.uniform(-27.4,-25.8)))
    box((x,.07,38+random.uniform(-1.3,1.3)),(.24,.12,.13),'brick',random.uniform(0,PI))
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
# A leaf opens away from the gallery, into the room: on the west side the door is turned about.
doors[:]=[((p[0],p[1]+LIFT,p[2]),-a if p[0]<0 else a) for p,a in doors]
part='Door'
box((.56,1.12,0),(1.12,2.24,.12),'wood')
for yy in (.45,1.5):
    box((.56,yy,.065),(.85,.68,.04),'green')
    box((.56,yy,-.065),(.85,.68,.04),'green')
for z in (-.10,.10): rod((.91,1.05,z),(.91,1.05,z+(.08 if z>0 else -.08)),.045,'gold')


# Additional stepped molding, water stains, weeds and broken paving edges.
def tuft(x,z,height,blades=6,y=.0):
    for i in range(blades):
        a=random.uniform(0,2*PI)
        h=height*random.uniform(.5,1.1)
        cx,cz=x+random.uniform(-.1,.1),z+random.uniform(-.1,.1)
        wx,wz=.02*math.cos(a),.02*math.sin(a)
        add('weed',[(cx-wx,y,cz-wz),(cx+wx,y,cz+wz),(cx+h*.4*math.sin(a),y+h,cz-h*.4*math.cos(a))],[(0,1,2),(2,1,0)])


# Across the drive: distance from the middle, height, dirt, green.
DRIVE = [(-2.25,.008,.05,.95),(-1.85,.022,.02,.5),(-1.45,.026,.08,.1),(-1.05,.009,.34,0),(-.65,.028,.08,.15),
         (-.25,.038,0,.7),(.25,.038,0,.7),(.65,.028,.08,.15),(1.05,.009,.34,0),(1.45,.026,.08,.1),(1.85,.022,.02,.5),(2.25,.008,.05,.95)]


def drive(points):
    """An old drive of gravel: two soft worn tracks, grass in the middle and along the ragged edges."""
    line=[]
    for a,b in zip(points,points[1:]):
        n=max(1,int(math.dist(a,b)/1.0))
        line+=[(a[0]+(b[0]-a[0])*i/n,a[1]+(b[1]-a[1])*i/n) for i in range(n)]
    line.append(points[-1])
    rows,shade=[],[]
    for i,p in enumerate(line):
        a,b=line[max(i-1,0)],line[min(i+1,len(line)-1)]
        length=math.hypot(b[0]-a[0],b[1]-a[1])
        nx,nz=-(b[1]-a[1])/length,(b[0]-a[0])/length
        for k,(off,y,dirt,green) in enumerate(DRIVE):
            edge=k in (0,len(DRIVE)-1)
            off2=off+random.uniform(-.3,.3) if edge else off+random.uniform(-.07,.07)
            rows.append((p[0]+nx*off2,y,p[1]+nz*off2))
            shade.append((dirt*random.uniform(.7,1.2),green*random.uniform(.5,1.2)))
        for _ in range(3):
            off=random.choice((0,0,-1.9,1.9))+random.uniform(-.3,.3)
            tuft(p[0]+nx*off+random.uniform(-.4,.4),p[1]+nz*off+random.uniform(-.4,.4),.2 if abs(off)<1 else .34,6,.02)
    n=len(DRIVE)
    faces=[(j*n+k,j*n+k+1,(j+1)*n+k+1,(j+1)*n+k) for j in range(len(line)-1) for k in range(n-1)]
    a,b,c=(Vector(rows[i]) for i in faces[0][:3])
    if (b-a).cross(c-a).y<0:
        faces=[tuple(reversed(f)) for f in faces]
    add('gravel',rows,faces,shade=shade)


part='Ground'
drive([(72,2),(55,8.5),(52,9.5),(38,17),(23,27),(8,31),(2,31)])
drive([(4,70),(3,56),(0,44),(0,30)])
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


clutter=raise_start()
part='Interior'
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


# What each room was used for, the writing on the walls, the light from the windows and the living things.
def decal(x,y,z,w,h,angle,u0,v0,u1,v1):
    """A piece of the writing atlas on a wall; u and v count pixels from the top left of the 1024 picture."""
    points=[rotated((dx*w/2,dy*h/2,0),(x,y,z),angle) for dx,dy in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    add('writing',points,[(0,1,2,3)],coords=[(u0/1024,1-v1/1024),(u1/1024,1-v1/1024),(u1/1024,1-v0/1024),(u0/1024,1-v0/1024)])


def writing(row,x,y,z,w,angle):
    decal(x,y,z,w,w*192/1024,angle,0,row*192,1024,(row+1)*192)


def damp(x,y,z,w,h,angle):
    k=random.randrange(4)
    decal(x,y,z,w,h,angle,k*256,768,(k+1)*256,1024)


def flame(x,y,z):
    profile((x,y,z),[(0,.016),(.025,.024),(.07,.008),(.09,.001)],'flame',6,False,False)
    mark('Flame_'+str(len([m for m in markers if m[0].startswith('Flame_')])+1),x,y+.14,z)


def candle(x,y,z,height=.18):
    profile((x,y,z),[(0,.075),(.02,.08),(.03,.03)],'brass',10)
    profile((x,y+.02,z),[(0,.024),(height,.022)],'sheet',8)
    profile((x,y+.02,z),[(0,.038),(.02,.03),(.04,.026)],'sheet',8,False,False)
    flame(x,y+height+.04,z)


def note(kind,x,y,z,angle=0):
    mark(kind+'_'+str(len([m for m in markers if m[0].startswith(kind+'_')])+1),x,y,z,angle)


def pot(x,y,z,r,mat='clay'):
    profile((x,y,z),[(0,r*.55),(r*.35,r*.95),(r*.8,r),(r*1.25,r*.7),(r*1.45,r*.42),(r*1.65,r*.52)],mat,12,False,False)
    profile((x,y+r*1.6,z),[(0,r*.45),(.005,.001)],'black',12,False,False)


def plate(x,y,z):
    profile((x,y,z),[(0,.10),(.012,.14),(.022,.15)],'brass',12,False,False)
    profile((x,y+.012,z),[(0,.10),(.001,.001)],'brass',12,False,False)


def stove(x,y,z):
    """The clay stove of a Bengal kitchen: three mouths under three holes, pots on two of them."""
    box((x,y+.09,z),(1.0,.18,2.3),'clay',solid=True)
    for i in range(3):
        zz=z-.72+i*.72
        for side in (-.29,.29):
            box((x,y+.34,zz+side),(.9,.34,.13),'clay')
        box((x+.3,y+.34,zz),(.3,.34,.46),'clay')
        box((x-.02,y+.195,zz),(.5,.02,.44),'black')
        profile((x,y+.5,zz),[(0,.4),(.05,.37),(.07,.2)],'clay',12,False,False)
        profile((x,y+.57,zz),[(0,.2),(.002,.001)],'black',12,False,False)
        if i<2:
            pot(x,y+.55,zz,.22,'black' if i else 'brass')
        for k in range(3):
            a=(x-.85,y+.21,zz+(k-1)*.08); b=(x-.1,y+.23,zz+(k-1)*.03)
            rod(a,b,.028,'root',5)
    colliders.append(((x,y+.4,z),(1.0,.8,2.3),0))


def sack(x,y,z,s=1.0):
    profile((x,y,z),[(0,.26*s),(.12*s,.34*s),(.42*s,.3*s),(.62*s,.16*s),(.72*s,.07*s),(.8*s,.12*s)],'paper',10)


def tanpura(x,y,z,a):
    """A long necked string instrument leaning against a wall."""
    profile((x,y,z),[(0,.05),(.07,.2),(.2,.25),(.33,.2),(.42,.07)],'wood',14)
    end=rotated((0,1.45,-.3),(x,y,z),a)
    rod((x,y+.4,z),end,.038,'wood')
    for k in (-.02,0,.02):
        rod(rotated((k,.08,.2),(x,y,z),a),(end[0]+k,end[1],end[2]+.04),.0025,'brass',3)
    for k in (-1,1):
        rod(end,(end[0]+k*.09,end[1]-.02,end[2]),.014,'wood',6)


def tabla(x,y,z):
    for dx,r,mat in [(-.2,.12,'wood'),(.2,.15,'brass')]:
        profile((x+dx,y,z),[(0,r*.8),(.1,r*1.08),(.26,r)],mat,14)
        profile((x+dx,y+.261,z),[(0,r*.98),(.002,.001)],'paper',14,False,False)
        profile((x+dx,y+.264,z),[(0,r*.4),(.002,.001)],'black',12,False,False)


def gramophone(x,y,z):
    box((x,y+.33,z),(.62,.66,.55),'wood',solid=True)
    box((x,y+.74,z),(.46,.16,.44),'wood')
    profile((x,y+.83,z),[(0,.17),(.012,.17)],'black',20)
    rod((x+.16,y+.82,z-.12),(x+.16,y+1.02,z-.12),.02,'brass')
    a,b=Vector((x+.16,y+1.02,z-.12)),Vector((x+.34,y+1.3,z+.18))
    d=(b-a).normalized()
    u=d.orthogonal().normalized(); w=d.cross(u)
    rings=[(0,.025),(.45,.07),(.75,.14),(1.0,.27)]
    verts=[tuple(a.lerp(b,t)+(u*math.cos(i*PI/8)+w*math.sin(i*PI/8))*r) for t,r in rings for i in range(16)]
    faces=[(j*16+i,j*16+(i+1)%16,(j+1)*16+(i+1)%16,(j+1)*16+i) for j in range(3) for i in range(16)]
    add('brass',verts,faces+[tuple(reversed(f)) for f in faces])


def books(x,y,z,count):
    for i in range(count):
        xx,zz=x+random.uniform(-.45,.45),z+random.uniform(-.3,.3)
        a=random.uniform(0,PI)
        if i%3==0:                                        # one lies open
            for s in (-1,1):
                box(rotated((s*.085,.012,0),(xx,y,zz),a),(.17,.016,.23),'paper',a)
        else:
            box((xx,y+.025+.045*(i%2),zz),(.2,.045,.27),random.choice(['red','book','wood']),a)


def globe(x,y,z):
    profile((x,y,z),[(0,.11),(.03,.11),(.06,.025),(.2,.02)],'brass',12)
    profile((x,y+.19,z),[(0,.01),(.03,.09),(.09,.14),(.15,.15),(.21,.11),(.27,.01)],'book',14)


def cradle(x,y,z):
    box((x,y+.45,z),(.55,.06,1.0),'wood')
    for s in (-.27,.27):
        for i in range(9):
            box((x+s,y+.62,z-.46+i*.115),(.035,.3,.035),'wood')
        box((x+s,y+.78,z),(.05,.05,1.04),'wood')
    for s in (-.48,.48):
        box((x,y+.62,z+s),(.57,.34,.04),'wood')
        for k in (-.3,.3):
            rod((x+k,y,z+s),(x+k*.85,y+.8,z+s),.028,'wood')
    box((x,y+.52,z),(.5,.09,.9),'sheet')
    colliders.append(((x,y+.45,z),(.65,.9,1.05),0))
    doll(x,y+.57,z-.1)


def doll(x,y,z):
    profile((x,y,z),[(0,.07),(.12,.03),(.16,.012)],'red',8)
    profile((x,y+.15,z),[(0,.01),(.03,.045),(.07,.04),(.1,.01)],'sheet',8)
    for s in (-.014,.014):
        box((x+s,y+.205,z+.043),(.012,.012,.006),'black')


def dressing_table(x,y,z,a):
    for dx in (-.55,.55):
        box(rotated((dx,.38,0),(x,y,z),a),(.34,.76,.46),'wood',a)
    box(rotated((0,.79,0),(x,y,z),a),(1.5,.07,.52),'wood',a)
    box(rotated((0,1.45,-.19),(x,y,z),a),(.86,1.2,.06),'wood',a)
    face(rotated((0,1.45,-.155),(x,y,z),a),0,0,.72,1.04,a,'mirror')
    for i in range(5):
        p=rotated((-.55+i*.27,.83,.05),(x,y,z),a)
        profile(p,[(0,.03),(.08,.035),(.11,.012),(.15,.016)],random.choice(['brass','book','red']),8)
    colliders.append(((x,y+.45,z),(1.5,.9,.52),a))


def punkah(x,y,z,length):
    """The great cloth fan a servant pulled over the dining table."""
    for s in (-length*.4,length*.4):
        rod((x+s,y+4.35,z),(x+s,y+3.2,z),.012,'root',5)
    box((x,y+3.18,z),(length,.09,.09),'wood')
    cloth_sheet(x,y+3.14,z,length,.62,0)


def cloth_sheet(x,y,z,w,h,angle):
    """A hanging cloth for the draught shader: its rail is at y, the lower edge is torn."""
    nu,nv=10,6
    points,coords=[],[]
    torn=[random.uniform(0,.22)*h for _ in range(nu+1)]
    for j in range(nv+1):
        for i in range(nu+1):
            u,v=i/nu,j/nv
            points.append(rotated(((u-.5)*w,-v*h+(torn[i] if j==nv else 0),.05*math.sin(u*PI*5)*(.3+v)),(x,y,z),angle))
            coords.append((u,1-v))
    faces=[(j*(nu+1)+i,(j+1)*(nu+1)+i,(j+1)*(nu+1)+i+1,j*(nu+1)+i+1) for j in range(nv) for i in range(nu)]
    add('curtain',points,faces,coords=coords)


def moon_shaft(x,y,z,across,width):
    """Light falling in through a window: two sheets from the window down along the moon's way."""
    for head in (2.85,1.8):
        reach=head/.67
        down=(-.61*reach,-head+.03,-.43*reach)
        ends=[(x-across[0]*width/2,y+head,z-across[1]*width/2),(x+across[0]*width/2,y+head,z+across[1]*width/2)]
        points=ends+[tuple(p[k]+down[k] for k in range(3)) for p in reversed(ends)]
        add('shaft',points,[(0,1,2,3)],coords=[(0,1),(1,1),(1,0),(0,0)])


def crow(x,y,z,a):
    def at(dx,dy,dz):
        return rotated((dx,dy,dz),(x,y,z),a)
    profile(at(0,.07,0),[(0,.02),(.05,.085),(.13,.075),(.18,.03)],'black',8)
    profile(at(0,.21,.07),[(0,.02),(.04,.048),(.09,.012)],'black',8)
    rod(at(0,.25,.1),at(0,.235,.19),.012,'black',4)
    add('black',[at(-.05,.16,-.05),at(.05,.16,-.05),at(0,.07,-.3)],[(0,1,2),(2,1,0)])
    for s in (-.04,.04):
        rod(at(s,.1,0),at(s,0,.02),.006,'iron',4)


def rocking_chair():
    """Its own model, with the origin where the rockers touch the floor."""
    for s in (-.27,.27):
        for i in range(8):
            a,b=i/8-.5,(i+1)/8-.5
            rod((s,a*a*.55,a*1.05),(s,b*b*.55,b*1.05),.028,'wood',6)
        for zz,top in [(-.2,1.22),(.22,.66)]:
            rod((s,zz*zz*.55,zz),(s,top,zz*1.35 if zz<0 else zz),.026,'wood',8)
        box((s,.67,0),(.075,.035,.55),'wood')
    box((0,.45,.01),(.6,.06,.52),'wood')
    for y in (.72,.92,1.14):
        box((0,y,-.2-(y-.45)*.09),(.54,.11,.028),'wood')
    drape(0,.49,-.17,.42,.6,0,'red')


def bunches(x,y,z):
    for i in range(random.randrange(9,15)):
        xx,zz=x+random.uniform(-.25,.25),z+random.uniform(-.25,.25)
        h=random.uniform(.25,.6)
        rod((xx,y,zz),(xx+random.uniform(-.12,.12),y+h,zz+random.uniform(-.12,.12)),.007,'root',3)


def flower_bed(cx,cz,w,d):
    for side in (-1,1):
        for i in range(int(d/.2)):
            if random.random()<.85:
                box((cx+side*w/2,.06,cz-d/2+i*.2),(.09,.16,.18),'brick',random.uniform(-.2,.2))
        for i in range(int(w/.2)):
            if random.random()<.85:
                box((cx-w/2+i*.2,.06,cz+side*d/2),(.18,.16,.09),'brick',random.uniform(-.2,.2))
    for _ in range(9):
        bunches(cx+random.uniform(-w/2,w/2)*.8,.0,cz+random.uniform(-d/2,d/2)*.8)


# ---------------- the finer things: the shrine, the walls, the floors, nets, lamps and vines
def moulding(x,y,z,w,angle,mat='trim'):
    for dy,h,d in [(0,.05,.09),(.05,.04,.06),(.09,.03,.035)]:
        box(rotated((0,dy,d/2),(x,y,z),angle),(w,h,d),mat,angle)


def frame(x,y,z,w,h,angle,mat='trim',t=.06):
    """A raised stucco frame on a wall; (x, y, z) is its middle on the wall's face."""
    for dx,dy,ww,hh in [(0,h/2,w+t,t),(0,-h/2,w+t,t),(-w/2,0,t,h-t),(w/2,0,t,h-t)]:
        box(rotated((dx,dy,.018),(x,y,z),angle),(ww,hh,.036),mat,angle)
    for dx,dy,ww,hh in [(0,h/2-.09,w-.18,.018),(0,-h/2+.09,w-.18,.018),(-w/2+.09,0,.018,h-.2),(w/2-.09,0,.018,h-.2)]:
        box(rotated((dx,dy,.008),(x,y,z),angle),(ww,hh,.016),mat,angle)


def rosette(x,y,z,r,angle,mat='teak'):
    for i in range(10):
        a=i*2*PI/10
        box(rotated((math.cos(a)*r*.62,math.sin(a)*r*.62,.014),(x,y,z),angle),(r*.36,r*.36,.028),mat,angle)
    box(rotated((0,0,.03),(x,y,z),angle),(r*.42,r*.42,.05),mat,angle)
    frame(x,y,z,r*2.5,r*2.5,angle,mat,.03)


def wainscot(x,y,z,w,angle):
    """Wooden boarding along the foot of a wall."""
    box(rotated((0,.5,.012),(x,y,z),angle),(w,.96,.024),'teak',angle)
    for yy,h,d in [(.06,.14,.05),(1.0,.08,.07),(1.06,.035,.09)]:
        box(rotated((0,yy,d/2),(x,y,z),angle),(w,h,d),'wood',angle)
    n=max(1,int(w/.62))
    for i in range(n):
        frame(*rotated(((i+.5)*w/n-w/2,.54,.024),(x,y,z),angle),w/n-.16,.6,angle,'wood',.035)


def crack(x,y,z,angle,length=1.3):
    px,py=0.0,0.0
    for i in range(14):
        nx,ny=px+random.uniform(-.09,.09),py-length/14
        rod(rotated((px,py,.004),(x,y,z),angle),rotated((nx,ny,.004),(x,y,z),angle),.0045,'black',4)
        if i%4==2:
            rod(rotated((nx,ny,.004),(x,y,z),angle),rotated((nx+random.choice((-1,1))*.18,ny-.08,.004),(x,y,z),angle),.003,'black',4)
        px,py=nx,ny


def torn_paper(x,y,z,w,h,angle):
    """Wallpaper that hangs off in strips and shows the plaster behind it."""
    n=int(w/.34)
    for i in range(n):
        xx=(i+.5)*w/n-w/2
        low=random.uniform(.0,.55)*h
        ragged=[(xx-w/n/2,low+random.uniform(0,.15)),(xx,low+random.uniform(-.08,.2)),(xx+w/n/2,low+random.uniform(0,.15))]
        top=[(xx+w/n/2,h),(xx-w/n/2,h)]
        pts=[rotated((px,py,.006),(x,y,z),angle) for px,py in ragged+top]
        add('book' if i%2 else 'damp',pts,[(0,1,2,3,4)])
        if random.random()<.3:                             # a strip that has curled away
            curl=[rotated(p,(x,y,z),angle) for p in [(xx-.1,h,.008),(xx+.1,h,.008),(xx+.07,h*.55,.09),(xx-.07,h*.6,.11)]]
            add('paper',curl,[(0,1,2,3),(3,2,1,0)])


def vine(x,y,z,angle,length=2.0):
    """A creeper that has found a way in through a window."""
    px,py,pz=0.0,0.0,0.0
    for i in range(int(length/.13)):
        nx,ny,nz=px+random.uniform(-.09,.09),py-.12+random.uniform(-.03,.02),max(0,min(.16,pz+random.uniform(-.04,.05)))
        rod(rotated((px,py,pz),(x,y,z),angle),rotated((nx,ny,nz),(x,y,z),angle),.011,'root',5)
        for _ in range(3):
            cx,cy,cz=nx+random.uniform(-.12,.12),ny+random.uniform(-.09,.09),nz+random.uniform(.01,.07)
            s=random.uniform(.035,.075)
            add('leaf',[rotated(p,(x,y,z),angle) for p in [(cx-s,cy,cz),(cx,cy-s*.8,cz+.02),(cx+s,cy,cz),(cx,cy+s*.6,cz)]],[(0,1,2,3)])
        px,py,pz=nx,ny,nz


def chequer(x1,x2,z1,z2,y,step=.6):
    nx,nz=int((x2-x1)/step),int((z2-z1)/step)
    for i in range(nx):
        for j in range(nz):
            a,b=x1+(x2-x1)*i/nx,x1+(x2-x1)*(i+1)/nx
            c,d=z1+(z2-z1)*j/nz,z1+(z2-z1)*(j+1)/nz
            if random.random()<.03:
                continue                                  # a slab is gone
            add('marble_white' if (i+j)%2 else 'marble_black',[(a,y,c),(a,y,d),(b,y,d),(b,y,c)],[(0,1,2,3)],coords=[(a,c),(a,d),(b,d),(b,c)])


def red_floor(x1,x2,z1,z2,y):
    add('red_cement',[(x1,y,z1),(x1,y,z2),(x2,y,z2),(x2,y,z1)],[(0,1,2,3)])


def carpet(x,y,z,w,d):
    """A carpet worn through in places, with a border and a medallion."""
    for ww,dd,mat,lift in [(w,d,'red',.0),(w-.16,d-.16,'paper',.001),(w-.28,d-.28,'red',.002),(w*.34,d*.45,'book',.003),(w*.2,d*.28,'paper',.004),(w*.1,d*.14,'red',.005)]:
        a,b=ww/2,dd/2
        add(mat,[(x-a,y+lift,z-b),(x-a,y+lift,z+b),(x+a,y+lift,z+b),(x+a,y+lift,z-b)],[(0,1,2,3)])
    for i in range(int(d/.07)):
        for side in (-1,1):
            box((x+side*(w/2+.05),y+.003,z-d/2+.07*i+.03),(.1,.004,.012),'paper')


def net(x,y,z,w,d,h):
    """A mosquito net hung from the posts of a bed, torn and drawn back on one side."""
    def sheet(a,b,lift):
        n,m=14,6
        pts,uvs=[],[]
        for j in range(m+1):
            for i in range(n+1):
                u,v=i/n,j/m
                sag=math.sin(u*PI*6)*.035*(.4+v)
                torn=random.uniform(0,.35)*h if j==m and random.random()<.5 else 0
                gather=lift*v*v*(1-u)
                px=a[0]+(b[0]-a[0])*(u+gather)
                pz=a[1]+(b[1]-a[1])*(u+gather)
                pts.append((px+sag*(b[1]-a[1]!=0),y-v*h+torn+gather*.5,pz+sag*(b[0]-a[0]!=0)))
        add('net',pts,[(j*(n+1)+i,(j+1)*(n+1)+i,(j+1)*(n+1)+i+1,j*(n+1)+i+1) for j in range(m) for i in range(n)])
    l,r,back,front=x-w/2,x+w/2,z-d/2,z+d/2
    sheet((l,back),(r,back),0); sheet((l,back),(l,front),0); sheet((r,back),(r,front),0); sheet((l,front),(r,front),.55)


def chandelier(x,y,z):
    """y is the ceiling."""
    for i in range(10):
        profile((x,y-.12-i*.09,z),[(0,.012),(.035,.024),(.07,.012)],'brass',8)
    profile((x,y-1.45,z),[(0,.02),(.05,.09),(.14,.05),(.24,.13),(.3,.05),(.45,.035)],'brass',24)
    for i in range(8):
        a=i*PI/4
        out=[(.08,-1.3),(.24,-1.46),(.42,-1.45),(.53,-1.32)]
        for (r1,h1),(r2,h2) in zip(out,out[1:]):
            rod((x+r1*math.cos(a),y+h1,z+r1*math.sin(a)),(x+r2*math.cos(a),y+h2,z+r2*math.sin(a)),.016,'brass',8)
        tip=(x+.53*math.cos(a),y-1.32,z+.53*math.sin(a))
        if i%5:
            profile(tip,[(0,.02),(.02,.07),(.04,.02)],'glass',16)
            profile(tip,[(.04,.014),(.17,.012)],'sheet',10)
        for k in range(3):
            drop=(x+(.3+k*.08)*math.cos(a+.3),y-1.5-.04*k,z+(.3+k*.08)*math.sin(a+.3))
            profile(drop,[(0,.003),(.03,.016),(.075,.003)],'glass',8)


def brass_lamp(x,y,z,h=.7,lit=True):
    """A tall brass lamp stand with a saucer of oil."""
    k=h/.7
    profile((x,y,z),[(0,.14*k),(.03,.13*k),(.07,.05*k),(.12*k,.026),(.26*k,.045*k),(.34*k,.018),(.52*k,.022),(.58*k,.05*k),(.62*k,.02),(.66*k,.09*k),(h,.11*k),(h+.012,.085*k)],'brass',24)
    if lit:
        flame(x,y+h+.012,z)


def bell(x,y,z,drop=.6):
    for i in range(int(drop/.07)):
        profile((x,y-.07*(i+1),z),[(0,.006),(.035,.016),(.07,.006)],'brass',8)
    profile((x,y-drop-.2,z),[(0,.1),(.02,.095),(.06,.07),(.13,.055),(.17,.035),(.2,.012)],'brass',24)
    profile((x,y-drop-.23,z),[(0,.012),(.02,.024),(.04,.012)],'iron',8)


def garland(a,b,sag,count):
    for i in range(count+1):
        t=i/count
        p=(a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t-sag*math.sin(t*PI),a[2]+(b[2]-a[2])*t)
        profile(p,[(0,.008),(.018,.033),(.038,.034),(.052,.008)],'marigold' if i%7 else 'leaf',8,False,False)


def turned_column(x,y,z,h,r):
    box((x,y+.07,z),(r*3.2,.14,r*3.2),'trim')
    profile((x,y+.14,z),[(0,r*1.45),(.05,r*1.5),(.1,r*1.05),(.16,r*1.3),(.24,r*.9),(.42,r*1.18),(h*.55,r*.82),(h-.42,r*.74),(h-.34,r*1.1),(h-.3,r*.8),(h-.2,r*1.35),(h-.16,r*1.5)],'trim',24)
    box((x,y+h,z),(r*3.4,.12,r*3.4),'trim')


def thakur_dalan(y):
    """The family's shrine: a stepped dais under three arches, carved panels, brass, bells and dry garlands."""
    for i,(w,d,h) in enumerate([(3.7,1.75,.14),(3.2,1.45,.14),(2.7,1.15,.16)]):
        base=y+i*.14
        box((0,base+h/2,-11.78+d/2),(w,h,d),'marble_white' if i%2==0 else 'trim')
        box((0,base+h-.015,-11.78+d/2+.012),(w+.05,.03,d+.02),'trim')
    colliders.append(((0,y+.22,-11.05),(3.4,.44,1.5),0))
    deck=y+.44
    # three arches on turned columns
    for x in (-1.3,-.46,.46,1.3):
        turned_column(x,deck,-10.95,1.75,.075)
    colliders.append(((0,y+1.3,-11.45),(2.9,1.8,.5),0))
    for x,r in [(-.88,.36),(0,.4),(.88,.36)]:
        arc=[(r*math.cos(PI*i/14)*(1+.05*(i%2)),r*math.sin(PI*i/14)*(1+.09*(i%2))) for i in range(14,-1,-1)]
        prism((x,deck+1.58,-10.95),arc+[(r+.06,.62),(-r-.06,.62)],.14,'lime')
        rosette(x,deck+2.06,-10.88,.09,0,'trim')
    moulding(0,deck+2.2,-11.0,3.0,0)
    prism((0,deck+2.32,-10.95),[(-1.5,0),(1.5,0),(.95,.2),(.45,.5),(0,.62),(-.45,.5),(-.95,.2)],.1,'trim')
    rosette(0,deck+2.6,-10.9,.13,0,'trim')
    for x in (-1.3,0,1.3):
        profile((x,deck+2.32+(.62 if x==0 else .06),-10.95),[(0,.07),(.05,.1),(.14,.05),(.22,.012)],'brass',16)
    # the wall behind: a painted niche framed in carved wood
    face((0,deck+.9,-11.74),0,0,1.0,1.4,0,'red')
    frame(0,deck+.9,-11.75,1.08,1.48,0,'teak',.11)
    for x in (-.95,.95):
        frame(x,deck+.95,-11.75,.56,1.35,0,'teak',.07)
        rosette(x,deck+1.3,-11.73,.11,0)
        rosette(x,deck+.6,-11.73,.11,0)
    # the empty throne of the household god
    box((0,deck+.09,-11.35),(.8,.18,.5),'teak')
    profile((0,deck+.18,-11.35),[(0,.2),(.05,.22),(.1,.1),(.2,.14),(.26,.18),(.3,.05)],'brass',24)
    for x in (-.32,.32):
        turned_column(x,deck+.18,-11.45,.62,.028)
    prism((0,deck+.86,-11.45),[(-.42,0),(.42,0),(.2,.18),(0,.36),(-.2,.18)],.08,'brass')
    # offerings and lamps
    for x in (-1.15,1.15):
        brass_lamp(x,deck,-10.62,.72)
    for x in (-.72,-.5,.5,.72):
        pot(x,deck,-10.6,.07,'brass')
    for x in (-.28,.3):
        plate(x,deck+.002,-10.45)
        for i in range(9):
            profile((x+random.uniform(-.09,.09),deck+.02,-10.45+random.uniform(-.09,.09)),[(0,.008),(.014,.024),(.028,.008)],'marigold' if i%3 else 'leaf',8,False,False)
    for i in range(7):
        rod((-.05+i*.016,deck,-10.62),(-.07+i*.023,deck+.24,-10.62),.003,'root',4)
    for x,drop in [(-1.75,.9),(-.45,.55),(.45,.55),(1.75,.9)]:
        bell(x,y+4.35,-10.3,drop+.9)
    for a,b in [(-1.3,-.46),(-.46,.46),(.46,1.3)]:
        garland((a,deck+1.62,-10.85),(b,deck+1.62,-10.85),.28,18)
    for x in (-1.36,1.36):
        garland((x,deck+1.6,-10.85),(x+.05,deck+.5,-10.83),0,20)
    for x in (-2.35,2.35):
        picture(x,y+1.95,-11.72,.62,.82,0,'painting_1' if x<0 else 'painting_2')
        garland((x-.36,y+2.45,-11.66),(x+.36,y+2.45,-11.66),.22,12)
    drape(-2.75,y+.1,-11.45,.7,2.4,.25,'red')
    for i in range(30):
        a=i*2.4
        box((math.cos(a)*(.3+i*.05),y+.012,-9.85+math.sin(a)*.45),(.05,.01,.04),'marigold' if i%4 else 'root',a)
    mark('Altar_1',0,y+.62,-10.45)


def ladder(x,y,z,angle):
    for s in (-.26,.26):
        rod(rotated((s,0,.75),(x,y,z),angle),rotated((s,2.55,0),(x,y,z),angle),.032,'teak',10)
    for i in range(1,9):
        t=i/9
        rod(rotated((-.26,2.55*t,.75*(1-t)),(x,y,z),angle),rotated((.26,2.55*t,.75*(1-t)),(x,y,z),angle),.02,'wood',8)
    colliders.append((rotated((0,.8,.45),(x,y,z),angle),(.6,1.6,.4),angle))


def vase(x,y,z,h,mat):
    profile((x,y,z),[(0,h*.17),(h*.04,h*.18),(h*.22,h*.3),(h*.45,h*.27),(h*.66,h*.1),(h*.8,h*.08),(h*.94,h*.13),(h,h*.16),(h*1.005,h*.1)],mat,24)


rooms=raise_start()
part='Interior'
# Dining room: the table still laid, the fan above it.
for i in range(5):
    for zz in (9.12,9.88):
        plate(-15.0+i,Y0+.915,zz)
        pot(-14.78+i,Y0+.915,zz-.05,.045,'brass')
pot(-13.0,Y0+.915,9.5,.16,'brass')
candle(-13.8,Y0+.915,9.45,.22)
punkah(-13.0,Y0,9.5,4.6)
# Kitchen: the clay stove against the outer wall, soot above it, wood, water jars and sacks.
stove(16.15,Y0,-9.3)
for zz in (-9.9,-9.2,-8.6):
    damp(16.77,Y0+1.75,zz,1.6,2.1,-PI/2)
for i in range(22):
    rod((15.6+random.uniform(-.04,.04),Y0+.07+(i//6)*.11,-7.75+(i%6)*.13),(16.75,Y0+.07+(i//6)*.11,-7.75+(i%6)*.13),.052,'root',6)
for i in range(4):
    pot(9.4,Y0,-11.3+i*.62,.27)
sack(10.4,Y0,-11.3); sack(11.0,Y0,-11.2,.8)
for i in range(6):
    plate(10.0+random.uniform(-.5,.5),Y0+.87+i*.012,-10.1+random.uniform(-.03,.03))
candle(13.45,Y0+.84,-9.9,.14)
note('Drip',10.0,Y0,-7.4)
# Music room: tanpuras, a tabla on its mat, the gramophone.
tanpura(16.4,Y0,8.2,-PI/2)
tanpura(16.4,Y0,9.0,-PI/2)
box((12.0,Y0+.012,7.9),(2.4,.012,1.5),'red',.08)
tabla(11.7,Y0+.02,7.9)
tanpura(12.7,Y0+.03,8.2,PI*.8)
gramophone(9.6,Y0,11.2)
books(12.6,Y0+.02,7.6,4)
candle(14.3,Y0,7.6,.3)
# Study: the desk of the last zamindar, his books, his globe and a lamp that still burns.
books(-12.3,Y0+.915,-3.1,6)
globe(-11.75,Y0+.915,-3.4)
candle(-12.85,Y0+.915,-2.85,.2)
books(-14.5,Y0+.004,-3.2,9)
papers(-13.6,-11.0,-4.4,-2.0,Y0,20)
note('Clock',-5.1,Y0+1.5,11.1)
# Store room.
for x,z,sz in [(-16.1,-11.2,1.0),(-15.3,-11.35,.85),(-16.2,-10.4,.9),(-11.4,-11.3,1.0)]:
    sack(x,Y0,z,sz)
for i in range(5):
    pot(-9.3,Y0,-11.2+i*.55,.2+.05*(i%2))
trunk(-13.2,Y0,-11.3); trunk(-13.1,Y0+.8,-11.3)
# Sitting room: a chair that rocks by itself and a low table.
note('Rocker',13.8,Y0,2.4,-PI/2-.3)
colliders.append(((13.8,Y0+.55,2.4),(.75,1.1,.75),0))
table(11.9,Y0,2.2,1.0,.7,.55)
plate(11.8,Y0+.62,2.2)
pot(12.15,Y0+.62,2.3,.08,'brass')
# Nursery: the cradle, a doll, toys and a child's words on the wall.
cradle(-11.0,Y1,10.6)
toys(-13.0,Y1,7.2)
doll(-13.6,Y1+1.03,8.9)
candle(-9.4,Y1,7.2,.12)
writing(3,-16.77,Y1+1.15,7.9,2.4,PI/2)
# Master bedroom: the dressing table with her mirror.
dressing_table(10.4,Y1,11.4,PI)
candle(10.9,Y1+.825,11.4,.2)
# The entrance hall, the prayer room, the upper back room.
candle(-2.9,Y0,11.3,.45); candle(2.9,Y0,11.3,.45)
for x in (-.72,.72):
    candle(x,Y0+.6,-10.5,.1)
writing(0,-8.37,Y0+2.0,10.75,2.3,PI/2)
writing(1,-12.8,Y1+2.3,6.27,3.2,PI)
writing(2,12.8,Y1+2.3,6.27,3.0,PI)

thakur_dalan(Y0)
# Floors: old marble where guests came, red cement where the family lived.
chequer(-8.35,8.35,6.55,11.78,Y0+.006)
chequer(-16.75,-8.85,6.75,11.75,Y0+.006)
chequer(8.85,16.75,6.75,11.75,Y0+.006)
chequer(-2.75,2.75,-11.75,-6.75,Y0+.006,.45)
for y in (Y0,Y1):
    for x1,x2 in [(-16.75,-8.85),(8.85,16.75)]:
        for z1,z2 in [(-11.75,-6.75),(-6.25,-.25),(.25,6.25)]:
            red_floor(x1,x2,z1,z2,y+.008)
    red_floor(-8.35,-3.25,-11.75,-6.75,y+.008)
    red_floor(3.25,8.35,-11.75,-6.75,y+.008)
for x1,x2 in [(-16.75,-8.85),(8.85,16.75)]:
    red_floor(x1,x2,6.75,11.75,Y1+.008)
for x,y,z,w,d in [(-12.4,Y0,-3.3,3.6,3.0),(13,Y0,2.4,3.4,2.8),(-12.8,Y1,9.0,3.2,3.4),(12.4,Y1,9.0,3.0,3.6),(0,Y1,-9.2,3.4,2.4),(12,Y1,-2.8,3.4,3.0),(-12,Y1,2.8,3.2,3.0)]:
    carpet(x,y+.018,z,w,d)
# Walls: boarding below, stucco frames and family paintings above, cracks and torn paper.
for y in (Y0,Y1):
    # the solid cross walls of the front rooms, seen from both sides
    for x in (-12.8,12.8):
        for z,a in [(6.71,0),(6.29,PI)]:
            wainscot(x,y,z,8.0,a)
            for dx in (-2.6,2.6):
                frame(x+dx,y+2.45,z,1.7,2.0,a)
            picture(x,y+2.45,z+math.cos(a)*.06,1.15,1.45,a,'painting_1' if x<0 else 'painting_2')
    # the solid ends of the walls beside the doors
    for x in (-8.6,8.6):
        for side in (-1,1):
            a=side*PI/2
            frame(x+side*.215,y+2.45,10.75,1.9,2.3,a)
    for x in (-13,13):
        crack(x+2.6,y+3.9,6.71,0)
torn_paper(-13,Y1+1.1,6.72,3.0,2.4,0)
torn_paper(12.8,Y0+1.1,6.28,3.2,2.3,PI)
for x,y,z,a in [(-8.375,Y0,10.8,PI/2),(8.375,Y1,10.8,-PI/2),(-16.78,Y0,-8,PI/2),(16.78,Y1,4,-PI/2),(-5,Y1,-11.77,0)]:
    crack(x,y+random.uniform(2.6,3.6),z,a)
for x,y,z,a in [(16.62,Y0+3.15,7.0,-PI/2),(16.62,Y1+3.15,-1.0,-PI/2),(-16.62,Y0+3.15,3.2,PI/2),(-16.62,Y1+3.15,-6.9,PI/2),
                (-7.0,Y0+3.15,11.62,PI),(12.6,Y1+3.15,11.62,PI),(5.6,Y1+3.15,-11.62,0),(-9.6,Y0+3.15,-11.62,0)]:
    vine(x,y,z,a,random.uniform(1.6,2.6))
# Beds with their torn nets, lights from the ceiling, the library ladder, vases.
net(13.2,Y1+2.62,9.5,2.15,2.5,2.0)
net(-13.6,Y1+2.9,9.5,2.15,2.5,2.2)
chandelier(12.6,Y0+4.35,2.6)
chandelier(12.4,Y1+4.35,9.0)
chandelier(-13.0,Y1+4.35,-3.0)
ladder(-15.45,Y0,-2.0,PI/2)
for x,y,z,h,mat in [(-16.2,Y0,6.95,.62,'glaze'),(16.3,Y0,6.95,.62,'glaze'),(-8.1,Y0,11.45,.7,'brass'),(8.1,Y0,11.45,.7,'brass'),
                    (11.6,Y0+.62,2.05,.26,'glaze'),(-12.55,Y0+.915,-2.7,.22,'glass'),(10.0,Y1+.83,11.4,.24,'glass'),(12.2,Y1+.92,3.0,.34,'glaze'),(-12.2,Y1+.92,-4.4,.34,'brass')]:
    vase(x,y,z,h,mat)
for x,z in [(-6.2,11.3),(6.2,11.3)]:
    brass_lamp(x,Y0,z,1.15)
# Each dim room keeps one weak candle.
for x,y,z in [(-9.5,Y0,-9.4),(11.9,Y0+.62,2.2),(9.6,Y0+.78,-10.1),(-9.4,Y1,-9.6),(9.4,Y1,-9.6),(-9.4,Y1,2.6),(9.4,Y1,-1.6),(0,Y1,-10.9),(9.4,Y1,4.8)]:
    candle(x,y,z,.14)
# Damp on the walls of every room.
for y in (Y0,Y1):
    for x,a in [(-16.775,PI/2),(16.775,-PI/2)]:
        for z in (-8,-4,0,4,8):
            if random.random()<.7:
                damp(x,y+random.uniform(2.6,3.4),z+random.uniform(-.7,.7),random.uniform(.9,2.0),random.uniform(1.2,2.0),a)
    for x in (-13,-7,7,13):
        damp(x+random.uniform(-.8,.8),y+3.2,-11.77,random.uniform(1.0,2.2),1.8,0)
        damp(x+random.uniform(-.8,.8),y+3.2,11.77,random.uniform(1.0,2.2),1.8,PI)
# Plaster that has come down, with the heap under it.
for x,y,z,a in [(-16.76,Y0+.5,-1.5,PI/2),(16.76,Y0+1.4,3.6,-PI/2),(-9.5,Y1+.9,-11.76,0),(16.76,Y1+.4,-6.0,-PI/2),(2.0,Y1+2.0,-11.76,0),(-16.76,Y1+1.8,4.6,PI/2)]:
    patch((x,y,z),random.uniform(1.0,1.7),random.uniform(1.0,1.6),a)
    n=(math.sin(a),math.cos(a))
    for i in range(14):
        box((x+n[0]*random.uniform(.1,.55)+random.uniform(-.4,.4)*abs(n[1]),(Y1 if y>Y1 else Y0)+.03,z+n[1]*random.uniform(.1,.55)+random.uniform(-.4,.4)*abs(n[0])),
            (random.uniform(.05,.18),random.uniform(.02,.07),random.uniform(.05,.14)),random.choice(['lime','brick','mortar']),random.uniform(0,PI))
# Torn curtains at some windows, and the moon through the windows it can reach.
for y in (Y0,Y1):
    for i,z in enumerate((10,6,2,-2,-6,-10)):
        moon_shaft(16.75,y,z,(0,1),1.3)
        if i%2==0:
            rod((16.66,y+3.12,z-.95),(16.66,y+3.12,z+.95),.018,'iron',6)
            cloth_sheet(16.66,y+3.1,z+.55,.75,2.5,-PI/2)
    for x in (-15.1,-11.3,-7.6,3.8,11.3,15.1):
        moon_shaft(x,y,11.75,(1,0),1.3)
    for x in (-15.1,-7.6,3.8,11.3):
        rod((x-.95,y+3.12,11.66),(x+.95,y+3.12,11.66),.018,'iron',6)
        cloth_sheet(x-.55,y+3.1,11.66,.75,2.5,PI)
for x,y,z in [(-13,Y0,9.5),(13,Y0,9.3),(-13,Y0,-3),(0,Y0,9.5),(-13,Y1,9.3),(13,Y1,9.3),(0,Y0,-9.3)]:
    note('Dust',x,y+1.8,z)
note('Creak',-16.0,Y1+1.0,1.8)
note('Creak',13.0,Y0+1.0,-2.0)
raise_end(rooms)

# The cellar: shelves of jars, chains, water that drips and the warning.
part='Interior'
for z in (-7.6,7.6):
    for row in range(3):
        box((-5.0,B+.55+row*.55,z+(.95 if z>0 else -.95)),(3.2,.06,.42),'wood')
        for i in range(9):
            if random.random()<.8:
                pot(-6.4+i*.35,B+.58+row*.55,z+(.95 if z>0 else -.95),random.uniform(.07,.12),random.choice(['clay','clay','black','brass']))
    for x in (-6.6,-5.0,-3.4):
        box((x,B+.85,z+(.95 if z>0 else -.95)),(.07,1.7,.44),'wood')
    colliders.append(((-5.0,B+.85,z+(.95 if z>0 else -.95)),(3.3,1.7,.45),0))
for x in (-2.0,-.6,.8):
    for i in range(14):
        rod((x+(i%2)*.018,B+2.35-i*.07,-8.74),(x+((i+1)%2)*.018,B+2.28-i*.07,-8.74),.012,'iron',4)
writing(2,-7.77,B+1.65,0,4.6,PI/2)
candle(-7.35,B,1.3,.3)
candle(-7.45,B,-1.7,.16)
for x,z,a in [(-7.77,-4,PI/2),(-7.77,3.5,PI/2),(7.77,5.5,-PI/2),(7.77,-5.5,-PI/2)]:
    damp(x,B+1.6,z,2.0,2.4,a)
candle(2.0,B,-8.3,.2)
candle(-4.4,B+1.14,6.65,.2)
candle(20.0,B,1.25,.12)
note('Drip',3.0,B,6.0)
patch_points=[(3.0+.6*math.cos(i*PI/8)*random.uniform(.6,1.2),B+.004,6.0+.45*math.sin(i*PI/8)*random.uniform(.6,1.2)) for i in range(16)]
add('black',patch_points,[tuple(range(15,-1,-1))])
# The hiding places look used: a tall almirah in the cellar, a curtain across the corner of the hut.
cabinet(6.8,B,4.6,1.6,PI)
# More old almirahs with a leaf left open, so that a place to hide is never far.
for i,(x,y,z,a) in enumerate([(-7.31,B,3.6,PI/2),(3.0,B,-8.33,0),(6.0,U0,-11.33,0),(-6.0,U0,-11.33,0),(13.5,U0,5.83,PI),
 (-12.0,U0,5.83,PI),(-16.33,U0,-8.5,PI/2),(-1.5,U1,-11.33,0),(-12.0,U1,5.83,PI),
 # One on each side of the galleries by the stairs, where the front hall had none close by.
 (-7.96,U1,1.6,PI/2),(7.96,U1,1.6,-PI/2),(-7.96,U0,1.6,PI/2),(7.96,U0,1.6,-PI/2)],11):
    cabinet(x,y,z,1.3,a)
    mark('Hide_'+str(i),*rotated((.3,0,.25),(x,y,z),a),a)
rod((27.9,2.5,-20.4),(30.6,2.5,-20.4),.02,'iron',6)
cloth_sheet(29.2,2.48,-20.4,2.4,2.2,0)

part='Garden'
for side in (-1,1):
    for z in (21.0,26.0,31.0):
        flower_bed(side*5.2,z,2.2,3.2)
for x,z,a in [(-4.2,38,0.4),(52,4.5,-1.8),(-18,38,3.0),(43.3,1.5,1.2)]:
    crow(x,{-4.2:4.75,52:3.72,-18:2.75,43.3:3.5}[x],z,a)
note('Crow',-4.2,4.8,38)
note('Crow',-30,6,-20)
for x,z in [(0,27),(-24,20),(24,-22),(-24,-22),(32,14)]:
    note('Fog',x,.4,z)
# Thorns and dead trees crowd the wall.
for i,(x,z) in enumerate([(-37,35),(-18,35),(14,35.5),(34,35),(48,30),(48,-8),(47,-30),(24,-31),(2,-31),(-18,-31),(-38,-12),(-38,26),(-34,-30),(36,20),(-11,30)]):
    note('Tree_thorn',x,0,z)
for x,z in [(-38,32),(47,34),(48,-22),(-37,-20),(12,-31),(-9,-30)]:
    note('Tree_dead',x,0,z)
for a,b in [((-41,38),(-6,38)),((6,38),(52,38)),((52,37),(52,15)),((52,4),(52,-34)),((52,-34),(-41,-34)),((-41,-34),(-41,37))]:
    dx,dz=b[0]-a[0],b[1]-a[1]
    length=math.hypot(dx,dz)
    for i in range(int(length/1.3)):
        t=random.random()
        side=random.choice((-1,1))
        tuft(a[0]+dx*t-dz/length*side*random.uniform(.35,.8),a[1]+dz*t+dx/length*side*random.uniform(.35,.8),random.uniform(.25,.7),6)
part='Rocker'
rocking_chair()


def occlusion():
    """Darkens corners: the red of every vertex colour becomes the share of open sky around it."""
    verts,faces=[],[]
    for (group,mat),(vs,fs,_,_) in meshes.items():
        if mat in THIN or group in ('Door','Rocker'):
            continue
        n=len(verts)
        verts.extend(vs)
        faces.extend(tuple(n+i for i in f) for f in fs)
    n=len(verts)
    verts.extend([(-90,-90,-.01),(90,-90,-.01),(90,90,-.01),(-90,90,-.01)])
    faces.append((n,n+1,n+2,n+3))
    tree=BVHTree.FromPolygons(verts,faces)
    rays=[]
    for i in range(20):                                   # cosine weighted, around +z
        r=math.sqrt((i+.5)/20); a=i*2.39996
        rays.append(Vector((r*math.cos(a),r*math.sin(a),math.sqrt(1-r*r))))
    cache={}
    for (group,mat),(vs,fs,colors,_) in meshes.items():
        if mat in THIN:
            continue
        corner=0
        for f in fs:
            points=[Vector(vs[i]) for i in f]
            normal=(points[1]-points[0]).cross(points[2]-points[0]).normalized()
            turn=Vector((0,0,1)).rotation_difference(normal)
            middle=sum(points,Vector())/len(points)
            for p in points:
                start=p.lerp(middle,.04)+normal*.02
                key=tuple(int(c*12) for c in start)+tuple(round(c) for c in normal)
                if key not in cache:
                    shut=0.0
                    for ray in rays:
                        hit=tree.ray_cast(start,turn@ray,1.3)
                        if hit[0] is not None:
                            shut+=1-hit[3]/1.3*.6
                    cache[key]=1-.82*min(1,shut/len(rays)*1.15)
                colors[corner]=(cache[key]*random.uniform(.93,1.0),*colors[corner][1:])
                corner+=1


def export_models():
    occlusion()
    for section in ('Exterior','Interior','Ground','Garden','Door','Rocker'):
        bpy.ops.object.select_all(action='DESELECT')
        triangles=0
        for (group,mat),(vs,fs,colors,uvs) in meshes.items():
            if group!=section: continue
            mesh=bpy.data.meshes.new(mat)
            mesh.from_pydata(vs,[],fs)
            mesh.update()
            uv=mesh.uv_layers.new(name='UVMap')
            color=mesh.color_attributes.new(name='Color',type='FLOAT_COLOR',domain='CORNER')
            for i,value in enumerate(uvs): uv.data[i].uv=value
            for i,value in enumerate(colors): color.data[i].color=value
            if mat not in THIN:                       # weld the corners so that round things are shaded round
                welded=bmesh.new()
                welded.from_mesh(mesh)
                bmesh.ops.remove_doubles(welded,verts=welded.verts,dist=.0004)
                for f in welded.faces: f.smooth=True
                welded.to_mesh(mesh)
                welded.free()
                mesh.set_sharp_from_angle(angle=math.radians(38))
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
    node('Doors','Node3D','Near')
    for i,(p,a) in enumerate(doors):
        nodes.append(f'[node name="Door{i+1}" parent="Near/Doors" instance=ExtResource("5")]\nposition = {v(p)}\nrotation = {v((0,a,0))}')
    if nav.exists(): node('NavigationRegion3D','NavigationRegion3D','.', 'navigation_mesh = ExtResource("6")')
    (OUT/'mansion.tscn').write_text('[gd_scene format=3]\n\n'+'\n'.join(resources)+'\n\n'+'\n\n'.join(subs)+'\n\n'+'\n\n'.join(nodes)+'\n',encoding='utf8')


PLAIN='[gd_resource type="StandardMaterial3D" format=3]\n[resource]\nresource_name = "%s"\n'
SPECIAL={
    'flame': PLAIN%'flame'+'shading_mode = 0\nalbedo_color = Color(1, 0.62, 0.2, 1)\nemission_enabled = true\nemission = Color(1, 0.5, 0.12, 1)\nemission_energy_multiplier = 3.0\n',
    'writing': '[gd_resource type="StandardMaterial3D" format=3]\n[ext_resource type="Texture2D" path="res://zones/mansion/writing.png" id="1"]\n[resource]\nresource_name = "writing"\ntransparency = 1\nalbedo_texture = ExtResource("1")\nroughness = 1.0\n',
    'net': PLAIN%'net'+'transparency = 1\nalbedo_color = Color(0.7, 0.68, 0.6, 0.2)\ncull_mode = 2\nroughness = 1.0\n',
    'glass': PLAIN%'glass'+'transparency = 1\nalbedo_color = Color(0.45, 0.62, 0.55, 0.38)\nroughness = 0.05\nmetallic_specular = 0.9\n',
    'glaze': PLAIN%'glaze'+'albedo_color = Color(0.09, 0.17, 0.13, 1)\nroughness = 0.14\n',
    'leaf': PLAIN%'leaf'+'albedo_color = Color(0.07, 0.13, 0.04, 1)\ncull_mode = 2\nroughness = 0.8\n',
    'marigold': PLAIN%'marigold'+'albedo_color = Color(0.62, 0.24, 0.02, 1)\nroughness = 0.9\n',
    'brass': PLAIN%'brass'+'albedo_color = Color(0.55, 0.37, 0.13, 1)\nmetallic = 0.85\nroughness = 0.34\n',
}
for _name in ('curtain','shaft'):
    SPECIAL[_name]=f'[gd_resource type="ShaderMaterial" format=3]\n[ext_resource type="Shader" path="res://zones/mansion/{_name}.gdshader" id="1"]\n[resource]\nresource_name = "{_name}"\nshader = ExtResource("1")\n'


def save_materials():
    for name,(tex,tint) in MATERIALS.items():
        path=OUT/'materials'/f'{name}.tres'
        if name in SPECIAL:
            path.write_text(SPECIAL[name],encoding='utf8')
            continue
        if tex is None:
            path.write_text(f'[gd_resource type="StandardMaterial3D" format=3]\n[resource]\nresource_name = "{name}"\ntransparency = 1\ncull_mode = 2\nalbedo_color = Color({tint[0]}, {tint[1]}, {tint[2]}, 0.4)\nroughness = 1.0\n',encoding='utf8')
            continue
        if tex.startswith('art/'):
            path.write_text(f'[gd_resource type="StandardMaterial3D" format=3]\n[ext_resource type="Texture2D" path="res://textures/{tex}.jpg" id="1"]\n[resource]\nalbedo_texture = ExtResource("1")\nroughness = 0.94\n',encoding='utf8')
            continue
        suffixes=('_diff_2k','_nor_gl_2k','_arm_2k') if tex=='wooden_military_crate' else ('_diffuse','_nor_gl','_arm')
        lines=['[gd_resource type="ShaderMaterial" format=3]','[ext_resource type="Shader" path="res://shaders/building.gdshader" id="1"]']
        maps=[(i,key,f'{tex}{s}.jpg') for i,(key,s) in enumerate(zip(('albedo_tex','normal_tex','orm_tex'),suffixes),2) if (OUT.parents[1]/'textures'/f'{tex}{s}.jpg').exists()]
        for i,_,name_ in maps: lines.append(f'[ext_resource type="Texture2D" path="res://textures/{name_}" id="{i}"]')
        lines.extend(['[ext_resource type="Texture2D" path="res://textures/fx/noise.png" id="5"]','[resource]',f'resource_name = "{name}"','shader = ExtResource("1")'])
        for i,key,_ in maps+[(5,'noise_tex','')]: lines.append(f'shader_parameter/{key} = ExtResource("{i}")')
        lines.append(f'shader_parameter/tint = Color({tint[0]}, {tint[1]}, {tint[2]}, 1)')
        lines.append('shader_parameter/metallic_scale = 0.0')
        if name=='mirror': lines.append('shader_parameter/roughness_scale = 0.21')
        path.write_text('\n'.join(lines)+'\n',encoding='utf8')


export_models()
save_materials()
save_scene()

