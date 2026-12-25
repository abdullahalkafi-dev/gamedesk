"""A painted three-wheel passenger cycle with moving steering and crank."""
import sys
from pathlib import Path
from math import sin, cos, pi, tau
sys.path.insert(0, str(Path(__file__).resolve().parent))
from vehicles_parts import *

clear()
red=material("Scarlet enamel",(.66,.025,.038),.32,.15)
green=material("Emerald enamel",(.02,.39,.19),.38,.15)
blue=material("Blue upholstery",(.025,.16,.46),.48)
yellow=material("Golden trim",(.95,.55,.035),.5)
cream=material("Ivory trim",(.95,.78,.42),.65)
chrome=material("Polished steel",(.55,.59,.60),.22,.78)
iron=material("Chain steel",(.04,.05,.052),.53,.46)
rubber=material("Tyres",(.028,.029,.026),.78)
hood=material("Embroidered hood",(.9,.9,.9),image="art/rickshaw_hood.jpg")
panel=material("Painted back",(.9,.9,.9),image="art/rickshaw_back_1.jpg")
alt=material("Painted sides",(.9,.9,.9),image="art/rickshaw_back_2.jpg")

# Wheels share the same axle centres used by the suspension.
def wheel(name, center):
    x,y,z=center
    parts=[ring("Tyre",center,.314,.037,rubber,"x",48,8),
           ring("Rim",center,.283,.017,chrome,"x",48,6),
           tube("Hub",[(x-.075,y,z),(x+.075,y,z)],.044,chrome,12)]
    for j in range(28):
        a=j*tau/28
        for side in (-1,1):
            b=a+side*.14
            parts.append(tube("Spoke",[(x+side*.039,y+.035*cos(b),z+.035*sin(b)),
                         (x,y+.282*cos(a),z+.282*sin(a))],.004,chrome,5))
    return pivot(name,center,parts)

front=(0,-1.12,.35)
front_wheel=wheel("FRONT",front)
fork=[]
for side in (-1,1):
    fork.append(tube("Fork",[(side*.067,-1.12,.35),(side*.085,-1.08,.57),(side*.034,-.95,.91)],.024,green))
fork.append(tube("Steering stem",[(0,-.95,.83),(0,-.91,1.24)],.032,chrome))
fork.append(tube("Handlebars",[(-.39,-.72,1.20),(-.27,-.84,1.25),(0,-.91,1.24),(.27,-.84,1.25),(.39,-.72,1.20)],.023,chrome))
for side in (-1,1):
    fork.append(tube("Grip",[(side*.28,-.83,1.25),(side*.40,-.71,1.20)],.03,rubber))
fork.append(ellipsoid("Bell",(.25,-.84,1.29),(.05,.052,.038),yellow))
fork.append(tube("Front brake cable",[(.30,-.83,1.23),(.13,-.99,1.03),(.07,-1.1,.61)],.007,iron))
for i in range(2):
    fork.append(tube("Front mudguard",[(0,-1.12+.376*cos(a),.35+.376*sin(a)) for a in [pi*.16+j*pi*.69/28 for j in range(29)]],.033,red if i==0 else yellow,8))
pivot("STEER",(0,-.95,.91),fork+[front_wheel])
for side in (-1,1):
    wheel("LEFT" if side>0 else "RIGHT",(side*.66,.76,.35))
    grid("Rear mudguard", [[(side*.66+s,.76+.392*cos(a),.35+.392*sin(a)) for s in [-.08,0,.08]]
                           for a in [pi*.10+i*pi*.80/24 for i in range(25)]],green)
    for s in (-1,1):
        tube("Mudguard edge",[(side*.66+s*.08,.76+.394*cos(a),.35+.394*sin(a)) for a in [pi*.1+i*pi*.8/24 for i in range(25)]],.009,yellow,6)
tube("Rear axle",[(-.69,.76,.35),(.69,.76,.35)],.029,iron)
# Diamond frame, chain and saddle.
crank=(0,-.24,.39)
for a,b in [((0,-.95,.91),(0,-.20,.94)),((0,-.95,.91),crank),((0,-.20,.94),crank),(crank,(0,.76,.35)),((0,-.20,.94),(0,.76,.52))]:
    tube("Cycle frame",[a,b],.036,green,10)
tube("Saddle stem",[(0,-.20,.90),(0,-.18,1.11)],.025,chrome)
box("Saddle",(0,-.18,1.13),(.24,.32,.095),rubber,.048)
parts=[ring("Chainring",(.095,-.24,.39),.13,.014,chrome,"x",36,6)]
for s in (-1,1):
    pedal=(s*.16,-.24+s*.145,.39)
    parts.append(tube("Crank arm",[(s*.08,-.24,.39),pedal],.018,chrome))
    platform=box("Pedal tread",pedal,(.13,.11,.037),rubber,.01)
    parts.append(pivot("PEDAL_L" if s>0 else "PEDAL_R",pedal,[platform]))
pivot("CRANK",crank,parts)
tube("Chain",[(.11,-.24,.52),(.11,.76,.42),(.11,.82,.35),(.11,.76,.28),(.11,-.24,.26),(.11,-.37,.39),(.11,-.24,.52)],.012,iron,6)
# Footwell and painted passenger box.
box("Passenger platform",(0,.67,.48),(1.13,1.28,.11),green,.025)
for x in [-.45,-.3,-.15,0,.15,.3,.45]:
    box("Floor slat",(x,.37,.55),(.125,.61,.035),cream,.008)
box("Seat base",(0,.93,.68),(1.13,.63,.29),red,.035)
box("Passenger cushion",(0,.91,.87),(1.1,.57,.13),blue,.05)
box("Back cushion",(0,1.21,1.16),(1.12,.13,.55),blue,.04)
for s in (-1,1):
    tube("Armrest",[(s*.55,.37,.80),(s*.55,.4,1.07),(s*.55,1.23,1.07)],.035,chrome)
    box("Side panel backing",(s*.54,.88,.68),(.075,.78,.34),red,.025)
    mesh("Side painting",[(s*.583,.5,.53),(s*.583,1.25,.53),(s*.583,1.25,.83),(s*.583,.5,.83)],[(0,1,2,3)],alt,[(0,0),(1,0),(1,1),(0,1)])
    tube("Side trim",[(s*.59,.5,.53),(s*.59,1.25,.53),(s*.59,1.25,.83),(s*.59,.5,.83),(s*.59,.5,.53)],.013,yellow)
box("Painted panel backing",(0,1.29,.98),(1.16,.10,.91),green,.028)
mesh("Rear painting",[(-.54,1.347,.56),(.54,1.347,.56),(.54,1.347,1.40),(-.54,1.347,1.40)],[(0,1,2,3)],panel,[(1,0),(0,0),(0,1),(1,1)])
tube("Rear picture frame",[(-.55,1.355,.55),(.55,1.355,.55),(.55,1.355,1.41),(-.55,1.355,1.41),(-.55,1.355,.55)],.018,yellow)
# The folding canopy has curved ribs hinged above the passenger seat.
arcs=[i*pi/24 for i in range(25)]
ys=[.24+i*1.05/12 for i in range(13)]
def canopy(y,a):
    return (.59*cos(a),y,1.40+.67*sin(a)-.07*((y-.76)/.53)**2)
grid("Cloth canopy",[[canopy(y,a) for a in arcs] for y in ys],hood,
     [(i/12,j/24) for i,y in enumerate(ys) for j,a in enumerate(arcs)],reverse=True)
# Closed rear curtain.
grid("Rear curtain", [[(x,1.30,z) for x in [-w,0,w]] for z,w in [(1.20,.57),(1.42,.58),(1.65,.55),(1.85,.43),(2.0,.12)]],hood)
for y in ys[::3]:
    tube("Canopy rib",[canopy(y,a) for a in arcs],.019,chrome,6)
for s in (-1,1):
    tube("Hood support",[(s*.56,.91,1.02),(s*.59,.24,1.33)],.025,chrome)
    tube("Hood support",[(s*.56,.91,1.02),(s*.59,1.29,1.33)],.025,chrome)
    tube("Cloth border",[canopy(y,0 if s>0 else pi) for y in ys],.022,yellow)
    for y in ys[::2]:
        tube("Tassel cord",[(s*.59,y,1.38),(s*.60,y,1.28)],.009,cream,5)
        ellipsoid("Tassel",(s*.60,y,1.265),(.019,.019,.032),red,10,6)
tube("Front embroidery edge",[canopy(.24,a) for a in arcs],.026,red,8)
tube("Gold piping",[canopy(.225,a) for a in arcs],.011,yellow,6)
for s in (-1,1):
    ellipsoid("Rear reflector",(s*.45,1.36,.48),(.065,.026,.042),red)
export("rickshaw")
