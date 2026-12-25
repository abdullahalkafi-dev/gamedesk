"""Builds the river port meshes, collision layout and activity markers in metres."""
from pathlib import Path
from collections import defaultdict
import json
import math
import struct
import random
import sys
from types import SimpleNamespace
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
sys.dont_write_bytecode = True
import port_dressing

ROOT = Path(__file__).resolve().parents[1] / "zones/port"
RNG = random.Random(124)
GROUP = "Apron"
mesh_data = defaultdict(list)
instances = []
colliders = []
surfaces = {}                                # collider number -> what it is: metal, wood, cloth or glass
containers = []
occluders = []
markers = []
labels = []
lights = []
interactions = []
props = []

PALETTE = {
    "concrete": (.68, .66, .60), "apron": (.68, .67, .61),
    "road": (.34, .35, .33), "steel": (.13, .15, .15),
    "rust": (.53, .29, .19), "red": (.64, .19, .12),
    "blue": (.17, .35, .55), "green": (.24, .43, .31),
    "cream": (.83, .79, .65), "yellow": (.93, .69, .16),
    "teal": (.12, .43, .45), "white": (.90, .89, .82),
    "brick": (.61, .31, .23), "roof": (.46, .52, .52),
    "rubber": (.055, .052, .046), "glass": (.11, .23, .29),
    "glow": (.99, .88, .66), "wood": (.59, .43, .26),
    "black": (.10, .12, .12), "orange": (.90, .39, .11),
    "tarp_blue": (.08, .2, .4), "tarp_green": (.12, .26, .18), "tarp_orange": (.6, .25, .08), "cement": (.5, .5, .47), "weed": (.2, .3, .08),
    "patch": (.55, .55, .52), "plaster": (.72, .68, .55), "dado": (.2, .32, .26), "signs": (.8, .8, .8), "window": (.9, .75, .5),
    "mesh": (.45, .49, .46), "sack": (.6, .52, .38), "rope": (.5, .41, .27), "puddle": (.05, .06, .06), "stain": (.08, .07, .06), "deck": (.45,.48,.47), "poster": (.8,.8,.8),
}

def vec(v):
    return np.array(v, dtype=float)

def quad(mat, points, texture_scale=.5, uv=None):
    p = [vec(v) for v in points]
    normal = np.cross(p[1] - p[0], p[2] - p[0])
    length = np.linalg.norm(normal)
    if length < .00001:
        return
    normal /= length
    if uv is None:
        a = p[1] - p[0]
        a /= np.linalg.norm(a)
        b = np.cross(normal, a)
        uv = [(np.dot(v-p[0], a)*texture_scale, np.dot(v-p[0], b)*texture_scale) for v in p]
    for i in (0, 1, 2, 0, 2, 3):
        # A little dirt at the lower edge makes the large painted faces less uniform.
        shade = .82 + .16 * max(0, normal[1])
        grime = .22 if p[i][1] < .45 else .07
        mesh_data[GROUP, mat].append((*p[i], *normal, *uv[i], shade, grime, .02, 1.0))

def box(mat, center, size, rotation=0, solid=False, occlude=False):
    x,y,z = vec(size)/2
    points = [(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),
              (-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)]
    c,s=math.cos(rotation),math.sin(rotation)
    rot=np.array(((c,0,s),(0,1,0),(-s,0,c)))
    points=[rot@vec(p)+vec(center) for p in points]
    for face in ((0,3,2,1),(4,5,6,7),(0,4,7,3),(1,2,6,5),(3,7,6,2),(0,1,5,4)):
        quad(mat, [points[i] for i in face])
    if solid:
        collide(center,size,{"wood":"wood","sack":"cloth","glass":"glass"}.get(mat),rotation)
    if occlude:
        occluders.append((center,size,(0,rotation,0)))

def collide(center, size, surface=None, rotation=0):
    colliders.append((center,size,(0,rotation,0)))
    if surface:
        surfaces[len(colliders)-1]=surface

def beam(mat, a, b, width, depth=None):
    a,b=vec(a),vec(b)
    v=b-a
    length=np.linalg.norm(v)
    if length<.001:
        return
    v/=length
    ref=vec((0,0,1)) if abs(v[2])<.9 else vec((1,0,0))
    u=np.cross(v,ref); u/=np.linalg.norm(u)
    w=np.cross(u,v)
    d=(depth or width)/2
    u*=width/2
    w*=d
    pts=[a-u-w,a+u-w,a+u+w,a-u+w,b-u-w,b+u-w,b+u+w,b-u+w]
    for f in ((0,1,2,3),(4,7,6,5),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)):
        quad(mat,[pts[i] for i in f])

def cylinder(mat, center, radius, height, sides=24, top_radius=None):
    x,y,z=center
    top_radius=radius if top_radius is None else top_radius
    lo=[(x+radius*math.cos(i*math.tau/sides),y-height/2,z+radius*math.sin(i*math.tau/sides)) for i in range(sides)]
    hi=[(x+top_radius*math.cos(i*math.tau/sides),y+height/2,z+top_radius*math.sin(i*math.tau/sides)) for i in range(sides)]
    for i in range(sides):
        j=(i+1)%sides
        quad(mat,(lo[i],hi[i],hi[j],lo[j]))
        quad(mat,((x,y+height/2,z),hi[j],hi[i],(x,y+height/2,z)))
        quad(mat,((x,y-height/2,z),lo[i],lo[j],(x,y-height/2,z)))

def floor(mat,x0,x1,z0,z1,top=.10,thick=.22):
    box(mat,((x0+x1)/2,top-thick/2,(z0+z1)/2),(x1-x0,thick,z1-z0),solid=True)
    if mat=="steel":
        surfaces[len(colliders)-1]="metal"

def wall(mat, x0,z0,x1,z1,height,base=.1,thick=.24,solid=True,occlude=False):
    length=math.hypot(x1-x0,z1-z0)
    box(mat,((x0+x1)/2,base+height/2,(z0+z1)/2),(length,height,thick),
        math.atan2(z0-z1,x1-x0),solid,occlude)

def rail(a,b,base,mat="steel",height=1.05,solid=False):
    x0,z0=a; x1,z1=b
    length=math.hypot(x1-x0,z1-z0)
    count=max(1,math.ceil(length/2))
    for i in range(count+1):
        t=i/count
        box(mat,(x0+(x1-x0)*t,base+height/2,z0+(z1-z0)*t),(.07,height,.07))
    for y in (base+.45,base+height):
        beam(mat,(x0,y,z0),(x1,y,z1),.065)
    if solid:
        colliders.append((((x0+x1)/2,base+height/2,(z0+z1)/2),(length,height,.09),(0,math.atan2(z0-z1,x1-x0),0)))

def ramp(mat,start,end,width,steps=False,rails=True):
    a,b=vec(start),vec(end)
    d=b-a
    run=math.hypot(d[0],d[2])
    angle=math.atan2(d[0],d[2])
    side=vec((math.cos(angle),0,-math.sin(angle)))
    half=side*width/2
    length=np.linalg.norm(d)
    # A continuous sloped collider keeps movement and the navigation surface smooth.
    pitch=-math.atan2(d[1],run)
    normal=vec((math.sin(angle)*math.sin(pitch),math.cos(pitch),math.cos(angle)*math.sin(pitch)))
    center=(a+b)/2-normal*.10
    colliders.append((center,(width,.20,length),(pitch,angle,0)))
    if mat=="steel":
        surfaces[len(colliders)-1]="metal"
    if steps:
        n=max(2,math.ceil(abs(d[1])/.19))
        for i in range(n):
            t=(i+.5)/n
            p=a+d*t
            p[1]=a[1]+d[1]*(i+1)/n-.10
            box(mat,p,(width,.20,run/n+.025),angle)
            # a painted edge, so the steps read at dusk
            edge=p-vec((math.sin(angle),0,math.cos(angle)))*(run/n/2-.04)*(1 if d[1]>0 else -1)
            box("yellow",edge+vec((0,.105,0)),(width,.012,.07),angle)
    else:
        quad(mat,(a-half,b-half,b+half,a+half))
        for sign in (-1,1):
            beam("steel",a+half*sign-vec((0,.12,0)),b+half*sign-vec((0,.12,0)),.12)
    if rails:
        for sign in (-1,1):
            offset=half*sign
            for t in (0,.25,.5,.75,1):
                p=a+d*t+offset
                beam("steel",p,p+vec((0,1,0)),.065)
            beam("steel",a+offset+vec((0,1,0)),b+offset+vec((0,1,0)),.07)

def label(name,text,pos,scale=.012,rotation=0,color=(.94,.91,.82,1),width=0):
    labels.append((name,text,pos,scale,rotation,color,width))

def marker(name,pos,direction=0):
    markers.append((name,pos,direction))

def lamp(pos,energy=3,radius=18,interior=False):
    lights.append((pos,energy,radius,interior))

def use(name,prompt,pos,size):
    interactions.append((name,prompt,pos,size))

def prop(model,position,rotation=0):
    props.append((model,position,rotation))

def occlude(center,size,rotation=0):
    occluders.append((center,size,(0,rotation,0)))

def clear_ground(x,z,half_x,half_z,margin):
    """Whether nothing solid stands in this rectangle, and no spawn or standing place is near."""
    for (cx,cy,cz),(sx,sy,sz),(_,turn,_) in colliders:
        if cy+sy/2<.4 or cy-sy/2>2.4:
            continue
        c,s=abs(math.cos(turn)),abs(math.sin(turn))
        if abs(x-cx)<half_x+margin+(c*sx+s*sz)/2 and abs(z-cz)<half_z+margin+(s*sx+c*sz)/2:
            return False
    for name,p,_ in markers:
        near=4.0 if name.startswith("Spawn") else 2.6
        if abs(x-p[0])<near+half_x*.5 and abs(z-p[2])<near+half_z*.5:
            return False
    return True

def repeat(name,position,rotation=0):
    instances.append((name,position,rotation))

# Ground. Roads stay on the flat plateau until they meet the island road ends.
for piece in [(-78,80,-60,-32),(-78,-32,-32,32),(32,80,-32,32),
              (-78,80,32,100),(-38,80,100,152)]:
    floor("apron",*piece)
for piece in [(-150,-78,-14,-6),(-14,-6,-150,-60),(-140,-78,46,54),(-78,-66,-14,54)]:
    floor("road",*piece,top=.065)
# The quay slab is carried on a continuous retaining wall and piles.
box("concrete",(21,-3.4,151.5),(118,7.0,1.0),solid=True)
box("concrete",(21,-.35,151.3),(118,.9,1.4))
for x in range(-37,80,8):
    box("concrete",(x,-3.0,147),(1.1,6,2.2))
# Apron expansion joints, lane lines, crane rails and drain channels.
for x in range(-76,80,8):
    for z0,z1 in [(-58,-33),(33,99),(101,151)]:
        if z0>100 and x<-37:
            continue
        box("road",(x,.112,(z0+z1)/2),(.035,.014,z1-z0))
for z in range(-56,150,8):
    spans=[(-77,79)] if abs(z)>33 else [(-77,-33),(33,79)]
    if z>100:
        spans=[(-37,79)]
    for x0,x1 in spans:
        box("road",((x0+x1)/2,.111,z),(x1-x0,.012,.035))
for z in (-11,48,111,145):
    for x in range(-36,77,5):
        if z==-11 and -32<x<32:
            continue
        box("yellow",(x,.126,z),(3.4,.012,.12))
for z in (115,139):
    box("steel",(21,.16,z),(112,.10,.12))
    box("rust",(21,.118,z),(112,.045,.34))
for x in range(-34,80,8):
    box("steel",(x,.119,143),(1.1,.03,.47))
    for i in range(7):
        box("black",(x-.45+i*.15,.139,143),(.065,.014,.40))
for x in range(-34,79,13):
    cylinder("steel",(x,.26,150),.44,.32,16)
    cylinder("steel",(x,.60,150),.22,.55,16)
    cylinder("steel",(x,.84,150),.40,.12,16)
    box("rubber",(x,-1.15,152.05),(.70,2.3,.45))
    box("steel",(x,-.18,152.23),(.88,.28,.26))
# Four access ladders with substantial landings compatible with the climbing movement.
for i,x in enumerate((-35,-29,62,74),1):
    for y,z in [(-2.85,153.6),(-1.78,153.1),(-.72,152.65)]:
        box("steel",(x,y-.09,z),(1.25,.18,1.1),solid=True)
    for dx in (-.43,.43):
        beam("yellow",(x+dx,-3.4,153.25),(x+dx,.9,151.6),.075)
    for n in range(10):
        y=-3.15+n*.36
        z=153.25-(y+3.4)*1.65/4.3
        beam("steel",(x-.44,y,z),(x+.44,y,z),.07)
    if i<=3:
        marker(f"Boat_{i}",(x,-3,156),math.pi)

# Reusable containers: corrugation, corner posts, door locking bars and raised frame.
for color in ("red","blue","green","cream","teal","orange","rust"):
    GROUP="Repeat_container_"+color
    box(color,(0,1.30,0),(11.95,2.45,2.32))
    for s in (-1,1):
        for x in np.arange(-5.82,5.83,.29):
            box(color,(x,1.30,s*1.185),(.085,2.32,.075))
        for y in (.11,2.49):
            box("steel",(0,y,s*1.20),(12.12,.13,.12))
        for x in (-5.99,5.99):
            box(color,(x,1.3,s*1.19),(.18,2.59,.17))
    for z in (-.57,.57):
        box(color,(6.035,1.30,z),(.10,2.35,1.08))
        for dz in (-.24,.24):
            box("steel",(6.10,1.34,z+dz),(.06,2.13,.055))
        for y in (.47,1.32,2.18):
            box("steel",(6.11,y,z),(.064,.08,.88))
    for z in np.arange(-1.0,1.05,.26):
        box(color,(0,2.55,z),(11.65,.06,.08))
    box("yellow",(5.96,1.0,1.23),(.17,.28,.025))

GROUP="Stacks"
def container(x,z,color,level=0,rotation=0):
    y=.10+2.59*level
    repeat("Repeat_container_"+color,(x,y,z),rotation)
    containers.append((x,y,z,rotation))
    colliders.append(((x,y+1.295,z),(12.12,2.59,2.44),(0,rotation,0)))
    surfaces[len(colliders)-1]="metal"
    occluders.append(((x,y+1.295,z),(11.95,2.45,2.32),(0,rotation,0)))

# Stack rows leave wide truck aisles at the unfenced edge and little pockets for cover.
for i,(x,z,r) in enumerate([(-65,20,math.pi/2),(-65,34,math.pi/2),(-65,8,math.pi/2),
                           (57,-48,0),(70,-48,0),(57,-43,0),(70,-43,0),
                           (-55,76,math.pi/2),(-55,89,math.pi/2),
                           (65,102,0),(51,102,0),(65,106,0),
                           (-32,48,0),(-13,49,0),(5,41,math.pi/2),
                           (39,12,math.pi/2),(-35,-15,math.pi/2),
                           (46,35,0),(66,34,0),(-26,83,0),(7,91,0)]):
    color=("red","blue","green","rust","teal","orange","cream")[i%7]
    container(x,z,color,0,r)
    if i%3!=1:
        container(x+.04,z-.03,("green","cream","red","teal","rust","blue","orange")[i%7],1,r)
    if i%4==0:
        container(x-.05,z+.02,("blue","rust","orange","red")[i//4%4],2,r)
# Stacks behind the fences, so no view ends on bare ground.
for i,(x,z,r) in enumerate([(-73,42,math.pi/2),(-73,56,math.pi/2),(-73,69,math.pi/2),(-73,82,math.pi/2),(-73,94,math.pi/2),
                           (-62,95,0),(-30,-55,0),(-16,-55,0),(-2,-54,0),(12,-55,0),(30,-55,0),(44,-55,0),(-64,-28,0),(-64,-44,math.pi/2)]):
    for level in range(1+(i*7)%3+(i%5==0)):
        container(x,z,("rust","blue","red","green","orange","teal","cream")[(i*3+level)%7],min(level,2),r) if level<3 else None

# Walkways over the yard's existing solid perimeter. Wide stairs also make three paths.
GROUP="YardAccess"
for x,z,h in [(-22,5,3.10),(24,5,2.30)]:
    floor("steel",x-1.4,x+1.4,z-1.55,z+1.55,h,.25)
    run=6.8 if h>3 else 5.8
    ramp("steel",(x-run-1.4,.1,z),(x-1.4,h,z),2.7,True)
    ramp("steel",(x+1.4,h,z),(x+run+1.4,.1,z),2.7,True)
    rail((x-1.4,z-1.55),(x+1.4,z-1.55),h)
    rail((x-1.4,z+1.55),(x+1.4,z+1.55),h)
for x in (-13,11):
    floor("steel",x-1.5,x+1.5,23.8,26.2,3.10,.23)
    ramp("steel",(x,.1,34),(x,3.1,26.2),2.8,True)
    ramp("steel",(x,3.1,23.8),(x,.1,16.0),2.8,True)
    rail((x-1.5,23.8),(x-1.5,26.2),3.1)
    rail((x+1.5,23.8),(x+1.5,26.2),3.1)

# Clear mesh perimeter. The diamond pattern uses a cutout material on one sheet.
GROUP="Fence"
def fence(x0,z0,x1,z1):
    length=math.hypot(x1-x0,z1-z0)
    u=vec(((x1-x0)/length,0,(z1-z0)/length))
    a=vec((x0,.14,z0)); b=vec((x1,.14,z1))
    n=math.ceil(length/3)
    for i in range(n+1):
        p=a+(b-a)*i/n
        box("steel",p+vec((0,1.46,0)),(.11,2.92,.11))
        box("concrete",p+vec((0,.27,0)),(.33,.54,.33))
    for y in (.35,2.95):
        beam("steel",a+vec((0,y,0)),b+vec((0,y,0)),.07)
    quad("mesh",(a,b,b+vec((0,2.85,0)),a+vec((0,2.85,0))),uv=[(0,0),(length,0),(length,2.85),(0,2.85)])
    colliders.append((((x0+x1)/2,1.60,(z0+z1)/2),(length,3.0,.10),(0,math.atan2(z0-z1,x1-x0),0)))

for a,b in [((-44,-40), (76,-40)), ((76,-40),(76,110)), ((76,110),(80,152)),
            ((-44,-40),(-44,-22)),((-44,1),(-44,100)),((-44,100),(-38,100)),
            ((-38,100),(-38,152))]:
    fence(*a,*b)

# Warehouse: continuous accessible hall, four roller entrances, roof monitor, truss bays.
GROUP="Warehouse"
wx0,wx1,wz0,wz1=29,72,57,94
box("concrete",(50.5,.115,75.5),(42.5,.034,36.5))
for x in (44,58):
    for z in range(60,92,4):
        box("yellow",(x,.138,z),(.14,.016,2.9))
for x in (wx0,wx1):
    for lo,hi in [(57,66),(72,80),(86,94)]:
        wall("concrete",x,lo,x,hi,1.3,thick=.38,occlude=True)
        wall("roof",x,lo,x,hi,7.0,1.4,.24,occlude=True)
    wall("roof",x,57,x,94,3.9,4.5,.24,occlude=True)
for z in (wz0,wz1):
    for lo,hi in [(29,35),(42,54),(61,72)]:
        wall("concrete",lo,z,hi,z,1.3,thick=.38,occlude=True)
        wall("roof",lo,z,hi,z,7.0,1.4,.25,occlude=True)
    wall("roof",29,z,72,z,3.9,4.5,.25,occlude=True)
    # Each loading door has its rolled-up shutter, warning panels and surround.
    for x in (38.5,57.5):
        box("steel",(x,4.49,z),(7.0,.27,.56))
        box("steel",(x,5.0,z),(7.0,.8,.24))
        for y in (4.75,4.9,5.05,5.2):
            box("roof",(x,y,z), (6.8,.075,.29))
        for dz in (-.25,.25):
            box("yellow",(x,4.39,z+dz),(7.28,.16,.08))
        for s in (-1,1):
            box("yellow",(x+s*3.48,2.2,z),(.18,4.2,.37))
    for x in range(32,71,3):
        box("window" if (x+int(z))%4 else "glass",(x,6.7,z), (2.45,1.18,.28))
        box("steel",(x,6.7,z),(.08,1.22,.30))
for x in (29,72):
    for z in range(59,94,3):
        box("window" if (z+x)%4 else "glass",(x,6.7,z),(.28,1.18,2.45))
for z in range(57,95,6):
    for x in (29.4,71.6):
        box("steel",(x,4.25,z),(.33,8.3,.40))
    beam("steel",(29,8.4,z),(50.5,11.2,z),.25)
    beam("steel",(50.5,11.2,z),(72,8.4,z),.25)
    beam("steel",(29,8.25,z),(72,8.25,z),.22)
    for x in np.arange(30,71,5.1):
        beam("steel",(x,8.25,z),(min(x+5,72),8.4+2.8*(1-abs(min(x+5,72)-50.5)/21.5),z),.11)
for x0,x1 in [(28.4,50.5),(50.5,72.6)]:
    h0=8.45+2.8*(1-abs(x0-50.5)/22.1); h1=8.45+2.8*(1-abs(x1-50.5)/22.1)
    quad("roof",[(x0,h0,56.4),(x0,h0,94.6),(x1,h1,94.6),(x1,h1,56.4)])
    quad("roof",[(x1,h1-.08,56.4),(x1,h1-.08,94.6),(x0,h0-.08,94.6),(x0,h0-.08,56.4)])
    for z in np.arange(56.4,94.6,.55):
        beam("roof",(x0,h0+.035,z),(x1,h1+.035,z),.065)
for z in (56.75,94.25):
    quad("roof",[(29,8.3,z),(50.5,11.25,z),(72,8.3,z),(72,8.3,z)])
    quad("roof",[(72,8.3,z),(50.5,11.25,z),(29,8.3,z),(29,8.3,z)])
box("steel",(50.5,11.3,75.5),(.65,.16,38.4))
label("WarehouseSign","CARGO SHED   02",(50.5,7.6,56.78),.019,math.pi)
label("WarehouseSignSouth","GENERAL CARGO",(50.5,7.6,94.2),.019)
for x in (38,51,64):
    for z in (65,83):
        box("steel",(x,7.3,z),(1.55,.2,.45))
        box("glow",(x,7.16,z),(1.35,.1,.31))
        lamp((x,6.6,z),4.8,18,True)

GROUP="Near_Warehouse"
def crate(x,y,z,w=1.5,h=1.3,d=1.2):
    box("wood",(x,y+h/2,z),(w,h,d),solid=True)
    for s in (-1,1):
        box("wood",(x+s*(w/2-.07),y+h/2,z),( .13,h+.06,d+.06))
        box("steel",(x,y+.13,z+s*(d/2+.018)),(w,.07,.04))
        box("steel",(x,y+h-.15,z+s*(d/2+.018)),(w,.07,.04))

for x in (35,64):
    for z in (64,79):
        for dx in (-2.4,2.4):
            for dz in (-1.0,1.0):
                box("orange",(x+dx,2.5,z+dz),(.11,5,.11))
        for y in (.28,2.18,4.12):
            box("steel",(x,y,z),(5.0,.18,2.2),solid=True)
            for dz in (-1.08,1.08):
                box("teal",(x,y+.04,z+dz),(5.0,.25,.13))
            for dx in (-1.5,0,1.5):
                if RNG.random()>.18:
                    crate(x+dx,y+.13,z,1.30,.95,1.7)
        for dx in (-2.4,2.4):
            beam("steel",(x+dx,.4,z-1),(x+dx,4.5,z+1),.07)
for x,z in [(46,68),(52,83),(48,88),(60,88),(33,88),(68,69),(42,75)]:
    crate(x,.1,z,2.0,1.45,1.75)
    if x%2==0:
        crate(x,.1+1.45,z,1.7,1.1,1.5)
# Forklift with counterweight, cab cage, seat and prongs.
fx,fz=55,69
box("yellow",(fx,.82,fz),(1.38,1.30,2.4),solid=True)
box("black",(fx,1.36,fz+.33),(.9,.34,1.1))
for x in (fx-.73,fx+.73):
    for z in (fz-.72,fz+.75):
        # Square wheel hubs are surrounded by short octagonal treads.
        box("rubber",(x,.46,z),(.40,.85,.85))
        box("steel",(x,.46,z),(.46,.42,.42))
for x in (fx-.60,fx+.60):
    for z in (fz-.7,fz+.75):
        box("steel",(x,2.02,z),(.10,1.63,.1))
box("steel",(fx,2.87,fz),(1.42,.15,1.7))
for x in (fx-.42,fx+.42):
    box("steel",(x,1.62,fz-1.36),(.14,2.9,.15))
    box("steel",(x,.18,fz-2.05),(.14,.13,1.4))
box("steel",(fx,.67,fz-1.45),(1.16,.15,.22))

# Upstairs office has a broad stair, floor, windows and open doorway.
GROUP="Warehouse"
floor("concrete",56,71.6,86,93.7,3.05,.24)
def windowed(x0,z0,x1,z1,openings):
    """An office wall from the floor at 3.05 up, with openings (from, to, sill) measured along it."""
    length=math.hypot(x1-x0,z1-z0)
    at=lambda d:(x0+(x1-x0)*d/length,z0+(z1-z0)*d/length)
    done=0
    # the darker painted lower wall that hands and chairs rub against
    band=lambda lo,hi:wall("dado",*at(lo),*at(hi),.9,3.05,.2,False)
    for lo,hi,sill in openings:
        wall("plaster",*at(done),*at(lo),2.7,3.05,.18)
        band(done,lo)
        if sill:
            band(lo,hi)
            wall("plaster",*at(lo),*at(hi),sill,3.05,.18)
            wall("steel",*at(lo),*at(hi),.07,3.05+sill,.30,solid=False)
        wall("plaster",*at(lo),*at(hi),.5,5.25,.18)
        done=hi
    wall("plaster",*at(done),*at(length),2.7,3.05,.18)
    band(done,length)
windowed(56,86,71.6,86,[(1.3,3.9,1.0),(6.0,7.7,0),(9.2,11.6,1.0),(12.6,14.9,1.0)])
windowed(56,86,56,93.7,[(1.2,3.0,1.0)])
windowed(71.6,86,71.6,93.7,[(1.2,3.6,1.0),(4.6,6.6,1.0)])
wall("plaster",56,93.7,71.6,93.7,2.7,3.05,.18)
wall("dado",56,93.7,71.6,93.7,.9,3.05,.2,False)
for x in (60.8,66.6):
    windowed(x,86,x,93.7,[(2.0,3.5,0)])
box("roof",(63.8,5.85,89.85),(16,.24,8.0))
ramp("steel",(62.85,.1,79),(62.85,3.05,86),1.8,True)
label("Office","DISPATCH",(67.8,5.34,85.79),.009,math.pi)
GROUP="Near_Warehouse"
# The spectator entrance, with team selection, equipment desks and locker room.
GROUP="Gate"
floor("concrete",-61,-44,-22,1,.15,.3)
wall("teal",-61,-22,-44,-22,3.8,.15,.28,occlude=True)
wall("teal",-61,1,-44,1,3.8,.15,.28,occlude=True)
for x in (-61,-44):
    for lo,hi in ([(-22,-14),(-6,1)] if x==-61 else [(-22,-19),(-1,1)]):
        wall("cream",x,lo,x,hi,3.8,.15,.28,occlude=True)
    wall("teal",x,-14,x,-6,1.0,2.95,.28)
box("roof",(-52.5,4.10,-10.5),(18.2,.35,24.0))
for z in (-20.8,-15.2,-4.8,-.2):
    box("teal",(-61.2,1.98,z),(.38,3.65,.25))
    box("concrete",(-61.23,.25,z),(.55,.50,.40))
box("teal",(-61.25,.62,-17.8),(.09,.20,5.8))
box("teal",(-61.25,.62,-2.9),(.09,.20,5.8))
# Framed local rowing poster and noticeboard.
box("black",(-61.25,1.77,-18.65),(.14,1.57,1.14))
quad("poster",[(-61.34,1.06,-19.15),(-61.34,1.06,-18.15),(-61.34,2.48,-18.15),(-61.34,2.48,-19.15)],uv=[(0,1),(1,1),(1,0),(0,0)])
box("steel",(-61.28,1.8,-2.6),(.12,1.65,3.3))
label("NoticeTitle","ARENA",(-61.35,2.31,-2.6),.0085,-math.pi/2)
label("NoticeBody","CHECK IN  /  LOCKERS",(-61.35,1.77,-2.6),.0042,-math.pi/2)
label("NoticeRules","KEEP GATE CLEAR",(-61.35,1.33,-2.6),.0042,-math.pi/2)
box("teal",(-61.24,3.48,-10.0),(.27,1.2,12.8))
label("ArenaSign","PORT ARENA",(-61.40,3.53,-10.0),.0105,-math.pi/2)
label("EntranceSign","TEAM CHECK-IN",(-61.40,3.05,-10.0),.0052,-math.pi/2)
box("concrete",(-62.1,.12,-10),(2.4,.23,10))
lamp((-62.4,3.6,-10.0),1.8,11)
# Light from the work lamps and masts that stand in the container yard.
for pos in [(-5.6,2.2,6.8),(7.9,2.2,-3.0)]:
    lamp(pos,3,13)
for x in (-15.2,15.4):
    lamp((x,9.4,-13.9),5,31)
for z in (-22,1):
    box("cream",(-52.5,1.0,z),(16,.24,.06))
    box("steel",(-52.5,3.46,z),(16,.14,.14))
# Partition walls keep the entrance sightline offset from the fight.
wall("cream",-60,-15,-51,-15,2.9,.15,.15)
wall("cream",-50,-15,-50,-22,2.9,.15,.15)
wall("cream",-50,-5,-50,1,2.9,.15,.15)
wall("cream",-60,-5,-55,-5,2.9,.15,.15)
# Team selection board facing west, visible on entering.
box("steel",(-47.1,2.03,-10),(.30,2.70,7.6),solid=True)
for z,color,name in [(-11.92,"red","RED TEAM"),(-8.08,"blue","BLUE TEAM")]:
    box(color,(-47.32,2.02,z),(.15,2.45,3.68))
    box("cream",(-47.42,.92,z),(.05,.09,3.30))
    box("cream",(-47.42,3.10,z),(.05,.09,3.30))
    box("steel",(-47.45,1.31,z),(.08,.25,.78))
    label("Choose"+color,name,(-47.41,2.58,z),.0095,-math.pi/2)
    label("Join"+color,"JOIN TEAM",(-47.42,1.73,z),.0085,-math.pi/2)
    use("Team_"+color,"Join "+name.lower(),(-47.85,1.65,z),(1.1,2.2,3.6))
# How good the bots are, on a small board beside the teams.
box("steel",(-47.1,1.75,-3.1),(.24,1.5,2.3),solid=True)
label("BotLevel","BOTS: NORMAL",(-47.24,2.12,-3.1),.0052,-math.pi/2)
label("BotLevelHint","PRESS TO CHANGE",(-47.24,1.58,-3.1),.0036,-math.pi/2)
use("Bot_level","Change the bots",(-47.75,1.65,-3.1),(1.0,2.0,2.2))
# Separate doors around the selection wall.
for z in (-15.1,-4.9):
    box("yellow",(-45.6,.18,z),(2.6,.045,.16))
box("steel",(-54.3,2.92,-21.75),(7.5,1.1,.16))
label("Scoreboard","RED  00    |    00  BLUE",(-54.3,3.14,-21.64),.0095)
label("MatchStatus","WAITING FOR PLAYERS",(-54.3,2.62,-21.63),.0055)
# Equipment desks and locker room.
GROUP="Near_Gate"
for i,z in enumerate((-18.0,-2.3)):
    box("steel",(-55.2,.66,z),(4.3,1.0,.95),solid=True)
    box("wood",(-55.2,1.2,z),(4.5,.12,1.1))
    box("teal",(-55.2,1.62,z+.5),(1.5,.42,.05))
    for x in (-55.85,-54.55):
        box("steel",(x,1.34,z+.5),(.05,.2,.05))
    label("Counter"+str(i),"WEAPONS",(-55.2,1.62,z+.54),.0042)
    for dx in (-1.6,-.6,.4,1.4):
        box("black",(-55.2+dx,1.32,z),(.62,.12,.19))
for k in range(8):
    z=-1.0-k*.44
    box("blue",(-59.7,1.14,z),(.62,1.95,.40),solid=True)
    box("steel",(-59.35,1.14,z),(.07,1.90,.36))
    for y in (1.62,1.72):
        box("black",(-59.305,y,z),(.02,.035,.24))
    box("yellow",(-59.30,1.04,z+.10),(.035,.16,.035))
label("Lockers","LOCKER ROOM",(-59.25,2.50,-2.4),.011,math.pi/2)
box("wood",(-57.8,.59,-2.8),(1.0,.12,3.1),solid=True)
for x in (-56.8,-53.2,-49.3):
    box("glow",(x,3.76,-10),(.7,.10,1.5))
    lamp((x,3.55,-10),2.1,7,True)
for i in range(8):
    marker(f"Gate_{i+1}",(-58.8+i%4*2.4,.16,-12.8+i//4*4.7),-math.pi/2)

# Customs office with masonry piers, lintels, eaves, flat roof and a covered entrance.
GROUP="Customs"
floor("concrete",-74,-49,-52,-33,.18,.3)
for x in (-73.6,-49.4):
    wall("brick",x,-51.5,x,-33.5,5.6,.18,.36,occlude=True)
for z in (-51.5,-33.5):
    for lo,hi in [(-73.6,-66),(-63,-49.4)]:
        wall("brick",lo,z,hi,z,5.6,.18,.36,occlude=True)
    wall("brick",-66,z,-63,z,3.2,2.58,.36,occlude=True)
    for x in (-70.5,-60.2,-54.1):
        for y in (1.85,4.35):
            box("cream",(x,y,z),(2.3,1.75,.43))
            box("window" if y>3 and x<-55 else "glass",(x,y,z+(.24 if z>-40 else -.24)),(1.96,1.45,.07),solid=True)
            box("steel",(x,y,z+(.29 if z>-40 else -.29)),(.09,1.44,.08))
            box("steel",(x,y,z+(.29 if z>-40 else -.29)),(1.96,.09,.08))
    box("cream",(-61.5,3.02,z),(24.6,.20,.60))
box("concrete",(-61.5,5.93,-42.5),(25.2,.30,19.1))
for x in (-73.8,-49.2):
    box("brick",(x,6.35,-42.5),(.29,.65,19))
for z in (-51.8,-33.2):
    box("brick",(-61.5,6.35,z),(24.6,.65,.29))
box("teal",(-64.5,2.53,-32.45),(5.1,.26,2.3))
for x in (-66.75,-62.25):
    box("steel",(x,1.30,-31.7),(.13,2.45,.13))
label("CustomsSign","RIVER CUSTOMS",(-61.5,5.27,-33.22),.018)
label("CustomsDoor","OFFICE",(-64.5,2.85,-33.13),.010)

# Watch tower: raised platform outside the fence, spectator stairs and a roof.
GROUP="Tower"
tx,tz=-49.6,13.0
for x in (tx-2.6,tx+2.6):
    for z in (tz-3,tz+3):
        box("steel",(x,4.1,z),(.4,8.0,.4),solid=True)
for z in (tz-3,tz+3):
    beam("steel",(tx-2.6,.4,z),(tx+2.6,7.9,z),.20)
    beam("steel",(tx+2.6,.4,z),(tx-2.6,7.9,z),.20)
floor("steel",tx-3,tx+3,tz-3.3,tz+3.3,8.0,.30)
floor("steel",tx-3,tx-1.1,tz+11.2,tz+13.2,4.05,.22)
ramp("steel",(tx-2.1,.1,tz+21),(tx-2.1,4.05,tz+13.2),1.8,True)
ramp("steel",(tx-2.1,4.05,tz+11.2),(tx-2.1,8,tz+3.3),1.8,True)
# An upper platform opening at the staircase, with an outer catwalk.
rail((tx-3,tz-3.3),(tx+3,tz-3.3),8,solid=True)
rail((tx+3,tz-3.3),(tx+3,tz+3.3),8,solid=True)
rail((tx-1.1,tz+3.3),(tx+3,tz+3.3),8,solid=True)
rail((tx-3,tz-3.3),(tx-3,tz+3.3),8,solid=True)
for i in range(4):
    marker(f"Tower_{i+1}",(tx+1.8,8.03,tz-2.1+i*1.4),-math.pi/2)
for x in (tx-2.65,tx+2.65):
    for z in (tz-3,tz+3):
        box("steel",(x,9.4,z),(.15,2.8,.15))
box("roof",(tx,10.88,tz),(6.5,.18,7.1))
label("TowerSign","SPECTATORS",(tx,9.93,tz+3.55),.013)

# Tank farm to the north-east, with curved vessels, stair access, pipe manifold and bund.
GROUP="Tanks"
floor("concrete",26,77,-84,-60,.11,.25)
for x in (27,77):
    wall("concrete",x,-84,x,-60,.65,.1,.3)
for z in (-84,-60):
    wall("concrete",27,z,77,z,.65,.1,.3)
for i,x in enumerate((36,51,66),1):
    cylinder("concrete",(x,.35,-72),6.1,.5,32)
    cylinder("cream",(x,5.3,-72),5.8,9.6,40)
    cylinder("roof",(x,10.33,-72),5.84,.55,40,2.0)
    for y in (.9,3.5,6.1,8.7,10.1):
        cylinder("steel",(x,y,-72),5.85,.085,40)
    colliders.append(((x,5.0,-72),(9.3,10.0,9.3),(0,0,0)))
    box("yellow",(x,.8,-63.8),(1.0,1.2,1.0))
    box("rust",(x,1.05,-65.5),(.42,.42,4.8))
    box("rust",(x,1.05,-63.3),(14.8,.42,.42))
    label("Tank"+str(i),f"FUEL  0{i}",(x,6.1,-66.14),.022)
    for dx in (-.38,.38):
        beam("steel",(x+dx,.3,-65.95),(x+dx,10.7,-65.95),.065)
    for y in np.arange(.6,10.6,.34):
        beam("steel",(x-.38,y,-65.95),(x+.38,y,-65.95),.05)
    for j in range(16):
        a=j*math.tau/16;b=(j+1)*math.tau/16
        p=(x+4.9*math.cos(a),-72+4.9*math.sin(a))
        q=(x+4.9*math.cos(b),-72+4.9*math.sin(b))
        rail(p,q,10.45)
label("FuelWarning","FUEL DEPOT  /  NO SMOKING",(51,1.45,-59.8),.012)

# Ship-to-shore cranes. Box-section portal legs, trussed boom, trolley, cab and spreader.
GROUP="Cranes"
for idx,x in enumerate((2,57),1):
    for dx in (-7.2,7.2):
        for z in (115,139):
            box("steel",(x+dx,.55,z),(3.2,.9,1.9),solid=True)
            for dz in (-.55,.55):
                box("black",(x+dx,.35,z+dz),(2.9,.62,.38))
            box("teal",(x+dx,10.2,z),(1.25,19.3,1.25),solid=True)
            box("yellow",(x+dx,1.44,z),(1.4,.55,1.4))
        beam("teal",(x+dx,7.4,115),(x+dx,7.4,139),.85)
        beam("teal",(x+dx,8,115),(x+dx,19,139),.5)
        beam("teal",(x+dx,19,115),(x+dx,8,139),.5)
        beam("teal",(x+dx,19.7,112),(x+dx,19.7,181),.75)
        # The boom narrows at its far tip and carries a continuous truss.
        for z in range(112,181,6):
            beam("teal",(x+dx,23.5,z),(x+dx,23.5,min(z+6,181)),.45)
            beam("teal",(x+dx,19.7,z),(x+dx,23.5,z),.28)
            beam("teal",(x+dx,19.7,z),(x+dx,23.5,min(z+6,181)),.28)
    for z in (115,139):
        beam("teal",(x-7.2,19.5,z),(x+7.2,19.5,z),1.25)
        beam("teal",(x-7.2,13,z),(x+7.2,19.5,z),.48)
        beam("teal",(x+7.2,13,z),(x-7.2,19.5,z),.48)
    for z in range(112,181,6):
        beam("teal",(x-7.2,23.5,z),(x+7.2,23.5,z),.38)
        beam("teal",(x-7.2,23.5,z),(x+7.2,23.5,min(z+6,181)),.24)
    # Machine house and A-frame above the portal; tie rods support the cantilever.
    box("cream",(x,24.6,121),(7.0,2.2,8.4))
    box("glass",(x,24.8,125.24),(5.0,1.2,.08))
    for dx in (-4.8,4.8):
        beam("teal",(x+dx,23.5,125),(x,35,133),.54)
        beam("steel",(x,35,133),(x+dx,23.5,178),.17)
        beam("steel",(x,35,133),(x+dx,23.5,112),.17)
    box("steel",(x,20.6,163),(13.5,1.2,3.3))
    box("cream",(x-5.7,18.3,163),(2.7,2.6,3.3))
    box("glass",(x-5.72,18.5,164.69),(2.4,1.65,.08))
    box("glass",(x-7.08,18.5,163),(.08,1.65,2.7))
    for dx in (-3.7,3.7):
        for dz in (-.85,.85):
            beam("steel",(x+dx,20.0,163+dz),(x+dx,10.4 if idx==1 else 14.5,163+dz),.06)
    box("yellow",(x,10.15 if idx==1 else 14.25,163),(10.5,.5,2.65))
    floor("steel",x-8.6,x-6.3,113,141,18.6,.20)
    rail((x-8.6,113),(x-8.6,141),18.6)
    label(f"Crane_{idx}",f"STS 0{idx}",(x,19.7,114.32),.032,math.pi)

# Flood lights have visible luminaires which glow through the night parameter.
GROUP="Masts"
for x,z in [(-39,-36),(73,-35),(-37,39),(74,47),(-34,109),(76,110),(24,143)]:
    cylinder("concrete",(x,.4,z),.57,.7,12)
    cylinder("steel",(x,8.1,z),.16,15.2,12,.09)
    box("steel",(x,15.85,z),(3.9,.18,.33))
    for dx in (-1.3,0,1.3):
        box("steel",(x+dx,15.4,z),(.98,.65,.36))
        box("glow",(x+dx,15.4,z+.20),(.82,.47,.10))
        box("glow",(x+dx,15.4,z-.20),(.82,.47,.10))
    lamp((x,14.9,z),9,38)

# River freighter. A flared hull tapering into the bow and squared stern.
GROUP="Freighter"
sx,sz=13,165.8
stations=[(-40,1.7),(-38,4.3),(-31,6.8),(-20,7.25),(17,7.25),(28,6.2),(36,3.7),(40,.30)]
deck_y=.94
def hull(stations,cx,cz,deck,bottom,mat="blue"):
    for (a,wa),(b,wb) in zip(stations,stations[1:]):
        for s in (-1,1):
            for y0,y1,f0,f1,m in [(bottom,-2.55,.63,.93,"red"),(-2.55,-1.0,.93,.99,"rust"),(-1,deck,.99,1,mat)]:
                pts=[(cx+a,y0,cz+s*wa*f0),(cx+b,y0,cz+s*wb*f0),
                     (cx+b,y1,cz+s*wb*f1),(cx+a,y1,cz+s*wa*f1)]
                quad(m,pts if s==1 else pts[::-1],texture_scale=.45)
            beam("steel",(cx+a,deck-.16,cz+s*wa),(cx+b,deck-.16,cz+s*wb),.15)
            beam("rust",(cx+a,-1.0,cz+s*wa*.99),(cx+b,-1.0,cz+s*wb*.99),.11)
    for x,w in (stations[0],stations[-1]):
        quad("rust",[(cx+x,bottom,cz-w*.63),(cx+x,deck,cz-w),(cx+x,deck,cz+w),(cx+x,bottom,cz+w)])
def deck_strip(a,b,wa,wb,y,mat="deck"):
    quad(mat,[(sx+a,y,sz-wa),(sx+a,y,sz+wa),(sx+b,y,sz+wb),(sx+b,y,sz-wb)])
hull(stations,sx,sz,deck_y,-5.0,"teal")
# Hold opening is 27 m long, with walkable side decks and a sloping access route.
for (a,wa),(b,wb) in zip(stations,stations[1:]):
    if a==-20 and b==17:
        for s in (-1,1):
            p=[(sx+a,deck_y,sz+s*3.6),(sx+b,deck_y,sz+s*3.6),
               (sx+b,deck_y,sz+s*wb),(sx+a,deck_y,sz+s*wa)]
            quad("deck",p if s==-1 else p[::-1])
        for z in (sz-5.4,sz+5.4):
            colliders.append(((sx-1.5,deck_y-.11,z),(37,.22,3.60),(0,0,0)))
    else:
        deck_strip(a,b,wa,wb,deck_y)
        width=2*min(wa,wb)
        colliders.append(((sx+(a+b)/2,deck_y-.11,sz),(b-a,.22,width),(0,0,0)))
# The forward hatch edge and coaming, plus the open cargo hold floor and wall.
floor("steel",sx-20,sx+17,sz-3.6,sz+3.6,-1.58,.22)
for z in (sz-3.6,sz+3.6):
    wall("rust",sx-20,z,sx+17,z,2.52,-1.58,.22)
    wall("red",sx-20,z,sx+17,z,.65,deck_y,.22)
    for x in np.arange(sx-19.5,sx+17,2.6):
        box("steel",(x,-.32,z),(.12,2.5,.22))
wall("rust",sx-20,sz-3.6,sx-20,sz+3.6,2.52,-1.58,.22)
wall("rust",sx+17,sz-3.6,sx+17,sz+3.6,2.52,-1.58,.22)
floor("steel",sx+17,sx+19.3,sz-2.0,sz+2.0,deck_y,.22)
ramp("steel",(sx+17.1,deck_y,sz),(sx+8.8,-1.58,sz),2.1,True)
for x,z in [(sx-12,sz-1.5),(sx-6,sz+1.7),(sx+2,sz-1.4)]:
    crate(x,-1.58,z,2,1.35,2)
for (a,wa),(b,wb) in zip(stations,stations[1:]):
    for s in (-1,1):
        # Leave the starboard gangway opening between x=-7 and x=0.
        if a==-20 and b==17 and s==-1:
            rail((sx+a,sz-wa+.18),(sx-10,sz-wa+.18),deck_y,solid=True)
            rail((sx-5,sz-wa+.18),(sx+b,sz-wb+.18),deck_y,solid=True)
        else:
            rail((sx+a,sz+s*(wa-.18)),(sx+b,sz+s*(wb-.18)),deck_y,solid=True)
# Gangway connects the main apron to the side deck. Secondary gangway on the bow.
ramp("steel",(sx-7.5,.1,149.0),(sx-7.5,deck_y,sz-5.8),2.65,False)
# Stern bridge: exterior stairs, traversable bridge with large windows and wheel console.
bx=sx-29
floor("steel",bx-6,bx+7,sz-5,sz+5,deck_y,.24)
for z in (sz-4.65,sz+4.65):
    wall("cream",bx-5.5,z,bx+5.6,z,2.8,deck_y,.2)
for x in (bx-5.5,bx+5.6):
    for lo,hi in [(sz-4.65,sz-1.1),(sz+1.1,sz+4.65)]:
        wall("cream",x,lo,x,hi,2.8,deck_y,.2)
floor("deck",bx-6,bx+7.7,sz-5,sz+5,3.85,.21)
for z in (sz-3.95,sz+3.95):
    wall("cream",bx-4.8,z,bx+4.8,z,1.15,3.85,.19)
    for i in range(5):
        x=bx-3.8+i*1.9
        box("glass",(x,5.5,z),(1.65,1.1,.12))
        box("cream",(x+.89,5.5,z),(.19,1.2,.20))
for x in (bx-4.8,bx+4.8):
    wall("cream",x,sz-3.95,x,sz+3.95 if x<bx else sz+1.65,1.15,3.85,.20)
    for i in range(4 if x<bx else 3):
        z=sz-2.95+i*1.96
        box("glass",(x,5.5,z),(.12,1.1,1.7))
        box("cream",(x,5.5,z+.94),(.20,1.2,.16))
box("cream",(bx,6.24,sz),(10.3,.3,8.45))
ramp("steel",(bx+8.9,deck_y,sz-4.1),(bx+8.9,3.85,sz+3.8),1.7,True)
floor("deck",bx+6,bx+9.8,sz+2.8,sz+4.9,3.85,.21)
rail((bx+9.8,sz+2.8),(bx+9.8,sz+4.9),3.85)
rail((bx+6,sz+4.9),(bx+9.8,sz+4.9),3.85)
rail((bx-6,sz-5),(bx+6,sz-5),3.85)
rail((bx-6,sz+5),(bx+6,sz+5),3.85)
box("steel",(bx+3.5,4.45,sz),(1.1,1.2,4.2),solid=True)
for z in np.arange(sz-1.8,sz+1.9,.65):
    box("glow",(bx+3.46,5.10,z),(.44,.07,.36))
cylinder("rust",(bx-6.5,5.1,sz),.97,5.6,24)
cylinder("black",(bx-6.5,7.82,sz),1.03,.45,24)
beam("steel",(bx,6.4,sz),(bx,11.5,sz),.19)
beam("steel",(bx,10.5,sz-3),(bx,10.5,sz+3),.13)
box("glow",(bx,11.5,sz),(.23,.23,.23))
label("ShipNameNorth","MEGHNA TRADER", (sx+28,.22,sz-6.06),.019,math.pi)
label("ShipNameSouth","MEGHNA TRADER", (sx+28,.22,sz+6.06),.019)
label("ShipRegistry","RIVER SERVICE",(bx,2.85,sz-4.78),.011,math.pi)
for x in (sx-35,sx+33):
    box("steel",(x,deck_y+.30,sz),(2.1,.6,1.55),solid=True)
    for z in (sz-.58,sz+.58):
        cylinder("rust",(x,deck_y+.71,z),.37,.41,16)
        cylinder("steel",(x,deck_y+.96,z),.48,.11,16)
    for s in (-1,1):
        beam("steel",(x,deck_y+.7,sz+s*.65),(x-5 if x>sx else x+5,.80,151),.045)
for x in (sx-12,sx+4,sx+18):
    lamp((x,deck_y+2.3,sz-5.7),1.5,9)

# A partly submerged listing wreck beside the outer berth.
GROUP="Wreck"
hull([(-17,.9),(-15,3.9),(-6,4.5),(9,3.9),(17,.2)],105,181,-2.0,-5.7,"rust")
# Tilt the wreck mesh around its own longitudinal axis.
for x in (99,106):
    box("rust",(x,-1.95,180),(5.2,.19,6.0))
box("roof",(96,-.20,181),(6.5,3.4,6.2))
box("black",(96,.65,177.85),(5.4,1.05,.08))
box("rust",(96,1.55,181),(6.8,.32,6.5))
beam("rust",(96,1.6,181),(94,6.3,182.5),.16)
for key in list(mesh_data):
    if key[0]=="Wreck":
        updated=[]
        theta=.29
        c,s=math.cos(theta),math.sin(theta)
        for px,py,pz,nx,ny,nz,u,v,r,g,b,a in mesh_data[key]:
            y,z=py+2.9,pz-181
            updated.append((px,y*c-z*s-2.9,y*s+z*c+181,nx,ny*c-nz*s,ny*s+nz*c,u,v,r,g,b,a))
        mesh_data[key]=updated

# Combat cover, arranged as offset pockets instead of a single long firing lane.
GROUP="Cover"
for x,z,rot in [(-36,-26,0),(-33,-4,math.pi/2),(-36,17,0),(-31,34,0),
                (-18,41,math.pi/2),(-3,36,0),(16,34,0),(34,-25,0),(42,-9,0),
                (58,-7,math.pi/2),(67,15,0),(34,29,0),(-24,63,0),(-5,65,math.pi/2),
                (17,62,0),(-19,96,0),(4,109,0),(31,103,0),(52,111,0),
                (-28,135,math.pi/2),(13,128,0),(43,130,math.pi/2)]:
    box("concrete",(x,.76,z),(4.1,1.32,.85),rot,solid=True)
    box("cream",(x,1.44,z),(4.15,.13,.90),rot)
    for s in (-1,1):
        # Alternating colour accents tie the barriers to the port equipment.
        box("yellow",(x+s*1.45*math.cos(rot),1.08,z-s*1.45*math.sin(rot)),(.36,.38,.89),rot)
# Loading bays break the large pavement into working areas.
for x in (-28,-4,22):
    for dx in (-8,8):
        box("yellow",(x+dx,.133,78),(.12,.018,20))
    for z in (68,88):
        box("yellow",(x,.133,z),(16,.018,.12))
    for i in range(9):
        box("yellow",(x-7.5+i*.45,.138,87.1),(1.0,.018,.16),-.5)
for x,z in [(-27,76),(-6,76),(14,83),(18,47),(58,47),(37,119),(-17,120)]:
    crate(x,.1,z,2.4,1.5,2.0)
    crate(x+2.65,.1,z+.23,2.0,1.18,1.75)
    box("wood",(x,.15,z),(2.7,.16,2.25))
    for dx in (-.9,.9):
        box("steel",(x+dx,.88,z+1.02),(.06,1.42,.035))
# Spawns, each behind a screen the dressing puts up.
for i,(x,z) in enumerate([(-40,-17),(-40,-13),(-36,-12),(-40,12),(-36,14),(-39,19)],1):
    marker(f"Spawn_red_{i}",(x,.14,z),-math.pi/2)
for i,(x,z) in enumerate([(42,-19),(46,-20),(40,-11),(42,17),(46,17),(41,22)],1):
    marker(f"Spawn_blue_{i}",(x,.14,z),math.pi/2)
free=[(-36,-31),(-30,-10),(-34,27),(-17,38),(-5,39),(17,38),(35,-31),(48,3),
      (55,27),(-28,57),(5,58),(21,78),(42,69),(50,90),(20,120),(68,138)]
for i,(x,z) in enumerate(free,1):
    marker(f"Free_{i}",(x,.14,z),0)
cover=[(-36,-28,0),(-36,-24,math.pi),(-35,-4,-math.pi/2),(-31,-4,math.pi/2),
       (-36,15,0),(-36,19,math.pi),(-31,32,0),(-31,36,math.pi),(-20,41,-math.pi/2),(-16,41,math.pi/2),
       (-3,34,0),(-3,38,math.pi),(16,32,0),(16,36,math.pi),(34,-27,0),(34,-23,math.pi),
       (42,-11,0),(42,-7,math.pi),(56,-7,-math.pi/2),(60,-7,math.pi/2),(67,13,0),(67,17,math.pi),
       (34,27,0),(34,31,math.pi),(-24,61,0),(-24,65,math.pi),(-7,65,-math.pi/2),(-3,65,math.pi/2),
       (17,60,0),(17,64,math.pi),(-19,94,0),(-19,98,math.pi),(4,107,0),(4,111,math.pi),
       (31,101,0),(31,105,math.pi),(52,109,0),(52,113,math.pi),(13,126,0),(13,130,math.pi)]
for i,(x,z,r) in enumerate(cover,1):
    marker(f"Bot_{i}",(x,.14,z),r+math.pi)
for i,z in enumerate((17,25,35,43),1):
    marker(f"Truck_{i}",(-73,.15,z),0)
    for x in (-76,-70):
        box("white",(x,.13,z),( .10,.02,6.5))

def group(name):
    global GROUP
    GROUP=name

kit=SimpleNamespace(group=group,box=box,quad=quad,beam=beam,cylinder=cylinder,ramp=ramp,label=label,lamp=lamp,collide=collide,
                    prop=prop,occlude=occlude,free=clear_ground)
for i,(x,z,r) in enumerate(port_dressing.dress(kit,containers),len(cover)+1):
    marker(f"Bot_{i}",(x,.14,z),r)

# Package the static meshes by sector and material. The repeated meshes are shared.
# Red barrels in the contested middle, never near a team's spawn. Two pairs go off together.
BARRELS = [(-18,.1,37),(-3,.04,31),(16,.04,29),(1,.04,-3),(13,.04,-12),
           (-22,.1,58),(19,.1,66),(19.7,.1,66.5),(46,.1,74),(31,.1,99)]

def export_glb():
    gltf={"asset":{"version":"2.0"},"scene":0,"scenes":[{"nodes":[]}],
          "nodes":[],"meshes":[],"materials":[],"buffers":[{"byteLength":0}],
          "bufferViews":[],"accessors":[]}
    data=bytearray()
    mat_ids={}
    for name,col in PALETTE.items():
        mat_ids[name]=len(gltf["materials"])
        gltf["materials"].append({"name":name,"doubleSided":name in ("mesh","weed"),
              "pbrMetallicRoughness":{"baseColorFactor":[*col,1],"metallicFactor":0,"roughnessFactor":.76}})
    def accessor(array,kind,minimum=False):
        array=np.asarray(array,dtype="<f4")
        while len(data)%4:
            data.append(0)
        offset=len(data)
        data.extend(array.tobytes())
        view=len(gltf["bufferViews"])
        gltf["bufferViews"].append({"buffer":0,"byteOffset":offset,"byteLength":array.nbytes,"target":34962})
        acc={"bufferView":view,"componentType":5126,"count":len(array),"type":kind}
        if minimum:
            acc["min"]=array.min(axis=0).tolist()
            acc["max"]=array.max(axis=0).tolist()
        gltf["accessors"].append(acc)
        return len(gltf["accessors"])-1
    sectors=defaultdict(list)
    for (sector,material),vertices in mesh_data.items():
        if not vertices:
            continue
        array=np.asarray(vertices,dtype="<f4")
        attributes={"POSITION":accessor(array[:,:3],"VEC3",True),
                    "NORMAL":accessor(array[:,3:6],"VEC3"),
                    "TEXCOORD_0":accessor(array[:,6:8],"VEC2"),
                    "COLOR_0":accessor(array[:,8:12],"VEC4")}
        sectors[sector].append({"attributes":attributes,"material":mat_ids[material],"mode":4})
    mesh_ids={}
    for sector,primitives in sectors.items():
        mesh_ids[sector]=len(gltf["meshes"])
        gltf["meshes"].append({"name":sector,"primitives":primitives})
        if not sector.startswith("Repeat_"):
            gltf["scenes"][0]["nodes"].append(len(gltf["nodes"]))
            gltf["nodes"].append({"name":sector,"mesh":mesh_ids[sector]})
    for i,(name,position,rotation) in enumerate(instances):
        gltf["scenes"][0]["nodes"].append(len(gltf["nodes"]))
        gltf["nodes"].append({"name":f"{name}_{i}","mesh":mesh_ids[name],"translation":list(position),
                             "rotation":[0,math.sin(rotation/2),0,math.cos(rotation/2)]})
    gltf["buffers"][0]["byteLength"]=len(data)
    metadata=json.dumps(gltf,separators=(",",":")).encode()
    metadata+=b" "*((-len(metadata))%4)
    result=struct.pack("<4sII",b"glTF",2,12+8+len(metadata)+8+len(data))
    result+=struct.pack("<I4s",len(metadata),b"JSON")+metadata
    result+=struct.pack("<I4s",len(data),b"BIN\x00")+data
    (ROOT/"models/port.glb").write_bytes(result)
    print("Unique triangles:",sum(len(v)//3 for v in mesh_data.values()))

def v3(values):
    return "Vector3("+", ".join(f"{float(v):.5f}" for v in values)+")"

def export_scene():
    resources=[]
    nodes=['[node name="Port" type="Node3D"]\nscript = ExtResource("port")\ntitle = "River port"',
           '[node name="Yard" parent="." instance=ExtResource("yard")]\nposition = Vector3(0, 0.04, 0)',
           '[node name="Structures" parent="." instance=ExtResource("model")]',
           '[node name="Near" type="Node3D" parent="."]',
           '[node name="Collision" type="StaticBody3D" parent="."]\ncollision_layer = 1\ncollision_mask = 0',
           '[node name="Markers" type="Node3D" parent="."]']
    for surface in sorted(set(surfaces.values())):
        nodes.append(f'[node name="{surface.title()}" type="StaticBody3D" parent="."]\ncollision_layer = 1\ncollision_mask = 0\nmetadata/surface = &"{surface}"')
    shapes={}
    for i,(pos,size,rotation) in enumerate(colliders):
        key=tuple(round(float(v),5) for v in size)
        if key not in shapes:
            shape=f"Shape_{len(shapes)}"
            shapes[key]=shape
            resources.append(f'[sub_resource type="BoxShape3D" id="{shape}"]\nsize = {v3(size)}')
        nodes.append(f'[node name="Box_{i}" type="CollisionShape3D" parent="{surfaces[i].title() if i in surfaces else "Collision"}"]\nposition = {v3(pos)}\nrotation = {v3(rotation)}\nshape = SubResource("{shapes[key]}")')
    for i,(pos,size,rotation) in enumerate(occluders):
        name=f"Occluder_{i}"
        resources.append(f'[sub_resource type="BoxOccluder3D" id="{name}"]\nsize = {v3(size)}')
        nodes.append(f'[node name="{name}" type="OccluderInstance3D" parent="."]\nposition = {v3(pos)}\nrotation = {v3(rotation)}\noccluder = SubResource("{name}")')
    for name,pos,r in markers:
        nodes.append(f'[node name="{name}" type="Marker3D" parent="Markers"]\nposition = {v3(pos)}\nrotation = {v3((0,r,0))}')
    for name,txt,pos,scale,r,color,width in labels:
        nodes.append(f'[node name="{name}" type="Label3D" parent="."]\nposition = {v3(pos)}\nrotation = {v3((0,r,0))}\ntext = {json.dumps(txt)}\nfont_size = 64\npixel_size = {scale}\nmodulate = Color{color}\noutline_size = 3\nshaded = true\ndouble_sided = false')
    for i,(pos,energy,radius,interior) in enumerate(lights):
        light_name = 'Interior' if interior else 'Lamp'
        nodes.append(f'[node name="{light_name}_{i}" type="OmniLight3D" parent="Near"]\nposition = {v3(pos)}\nlight_color = Color(1, 0.88, 0.72, 1)\nlight_energy = {energy}\nomni_range = {radius}\nomni_attenuation = {0.7 if interior or radius > 30 else 1.5}\ndistance_fade_enabled = true\ndistance_fade_begin = {150.0 if radius > 30 else 60.0}\ndistance_fade_length = 30.0')
    for name,prompt,pos,size in interactions:
        shape="Use_"+name
        resources.append(f'[sub_resource type="BoxShape3D" id="{shape}"]\nsize = {v3(size)}')
        nodes.append(f'[node name="{name}" type="Area3D" parent="."]\nposition = {v3(pos)}\nscript = ExtResource("use")\nprompt = "{prompt}"')
        nodes.append(f'[node name="Shape" type="CollisionShape3D" parent="{name}"]\nshape = SubResource("{shape}")')
    nodes.append('[node name="Barrels" type="Node3D" parent="."]')
    for i,pos in enumerate(BARRELS):
        nodes.append(f'[node name="Barrel_{i}" parent="Barrels" instance=ExtResource("barrel")]\nposition = {v3(pos)}\nrotation = {v3((0,i*2.4,0))}')
    nodes.append('[node name="Props" type="Node3D" parent="."]')
    models={}
    for i,(model,pos,turn) in enumerate(props):
        where=f'[node name="Prop_{i}" type="Node3D" parent="Props"'
        place=f'\nposition = {v3(pos)}\nrotation = {v3((0,turn,0))}'
        if model.startswith("japan/"):
            nodes.append(where+']'+place+f'\nscript = ExtResource("piece")\nmodel = "{model}"\nsee_range = 90.0')
        else:
            models[model]=model.replace("/","_")
            nodes.append(f'[node name="Prop_{i}" parent="Props" instance=ExtResource("{models[model]}")]'+place)
    nodes.append('[node name="Life" type="Node3D" parent="."]\nscript = ExtResource("life")')
    nodes.append('[node name="NavigationRegion3D" type="NavigationRegion3D" parent="."]\nnavigation_mesh = ExtResource("nav")')
    nodes.append('[node name="Match" type="Node3D" parent="."]\nscript = ExtResource("match")')
    header='''[gd_scene format=3]

[ext_resource type="Script" path="res://activities/port_match.gd" id="match"]
[ext_resource type="Script" path="res://zones/port/port.gd" id="port"]
[ext_resource type="PackedScene" path="res://zones/port/yard/yard.tscn" id="yard"]
[ext_resource type="PackedScene" path="res://zones/port/models/port.glb" id="model"]
[ext_resource type="Script" path="res://zones/life/life.gd" id="life"]
[ext_resource type="NavigationMesh" path="res://zones/port/navigation.tres" id="nav"]
[ext_resource type="Script" path="res://core/interactable.gd" id="use"]
[ext_resource type="PackedScene" path="res://weapons/explosive_barrel.tscn" id="barrel"]
[ext_resource type="Script" path="res://zones/japan/piece.gd" id="piece"]
'''
    for model,key in sorted(models.items()):
        folder,file=model.split("/")
        header+=f'[ext_resource type="PackedScene" path="res://zones/{folder}/models/{file}.glb" id="{key}"]\n'
    (ROOT/"port.tscn").write_text(header+"\n"+"\n\n".join(resources+nodes)+"\n",encoding="utf-8",newline="\n")
    print("Boxes:",len(colliders),"markers:",len(markers),"repeated containers:",len(instances))

if __name__=="__main__":
    export_glb()
    export_scene()

