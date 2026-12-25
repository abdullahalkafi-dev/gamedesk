"""River craft with fitted plank hulls, dry decks and working fittings."""
import sys
from pathlib import Path
from math import sin, cos, acos, pi, tau
sys.path.insert(0, str(Path(__file__).resolve().parent))
from vehicles_parts import *


def build(motor):
    clear()
    length, beam = (5.2, .93) if motor else (8.4, .75)
    paint = material("Ivory" if motor else "WoodHull", (.83,.85,.76) if motor else (.23,.085,.034))
    bottom = material("Copper red" if motor else "Tar", (.28,.038,.023) if motor else (.038,.025,.019))
    stripe = material("River blue" if motor else "Red lacquer", (.026,.19,.39) if motor else (.66,.075,.026))
    gold = material("Ochre", (.92,.55,.10))
    cream = material("Cream", (.93,.82,.49))
    green = material("Jade", (.026,.32,.23))
    wood = material("Wood", (.39,.22,.095))
    inside = material("WoodInterior", (.32,.16,.068))
    rail = material("WoodRail", (.21,.085,.029), .32)
    iron = material("Iron", (.035,.044,.047), .4, .55)
    steel = material("Steel", (.42,.45,.44), .3, .8)
    rubber = material("Rubber", (.021,.024,.025))
    bamboo = material("Bamboo", (.57,.39,.12), .65)
    mat = material("Mat", (.54,.35,.105))
    mat_dark = material("Mat shadow", (.34,.21,.061))
    ts = [-1+i/16 for i in range(33)]

    def profile(t):
        width = (max(.007, cos(t*pi/2))**.67 if motor else max(.006,cos(t*pi/2))**.83)
        if motor and t < 0:
            width = max(width, .77-.12*abs(t))
        keel = -.43 + (.20*abs(t)**4 if motor else .83*abs(t)**5)
        sheer = .66 + (.22*max(t,0)**4 if motor else .65*abs(t)**5)
        return width*beam, keel, sheer

    def hull(t, angle, inset=0, lap=0):
        width, keel, sheer = profile(t)
        return ((max(.004,width-inset)+lap)*sin(angle), -t*length/2,
                keel+inset+(sheer-keel-inset)*(1-cos(angle)))

    # Courses share edges, and the narrow raised lips follow the curvature.
    angles = [0,.32,.62,.88,1.11,1.34,pi/2]
    for side in (-1,1):
        for i in range(6):
            a,b = angles[i:i+2]
            rows = [[hull(t, side*q, lap=.013*sin(pi*j/2))
                     for j,q in enumerate([a+(b-a)*k/2 for k in range(3)])] for t in ts]
            color = bottom if i<3 else stripe if i==5 else paint
            grid("Lapped plank", rows, color,
                 [(t*length/2, q*beam) for t in ts for q in [a+(b-a)*k/2 for k in range(3)]],
                 ao=lambda p: .73+.20*max(0,min(1,p[2]+.4)), reverse=side<0)
            if i:
                tube("Lap edge", [hull(t,side*a,lap=.012) for t in ts], .010, color, 4)
        rows = [[hull(t,side*q,.043) for q in [pi/2*i/8 for i in range(9)]] for t in ts]
        grid("Inner planking", rows, inside, ao=lambda p: .55+.37*min(1,max(0,p[2]+.25)), reverse=side>0)
        tube("Gunwale", [hull(t,side*pi/2,.015) for t in ts], .043, rail, 8)
        tube("Rub rail", [hull(t,side*1.43,lap=.018) for t in ts], .016, gold if not motor else rail, 4)
        # Connect the outer and inner hull along the entire sheer.
        grid("Sheer cap", [[hull(t,side*pi/2),hull(t,side*pi/2,.043)] for t in ts], rail, reverse=side<0)
    for end in (-1,1):
        for inset, material_ in [(0,paint),(.043,inside)]:
            contour = [hull(end,-pi/2+i*pi/20,inset) for i in range(21)]
            mesh("Stem closure", contour, [tuple(range(21)) if end==1 else tuple(reversed(range(21)))], material_)
    # Continuous dry floor touches the inner shell. Thin seams are painted over it.
    def floor(t):
        width, keel, sheer = profile(t)
        z = max(.27 if not motor else .31, keel+.105)
        q = acos(max(0,min(1,1-(z-keel-.043)/(sheer-keel-.043))))
        return max(.009,(width-.031)*sin(q)), z

    for i in range(7):
        f0,f1 = -1+i*2/7,-1+(i+1)*2/7
        rows = [[(floor(t)[0]*f,-t*length/2,floor(t)[1]) for f in (f0,f1)] for t in ts]
        grid("Floor board", rows, wood, ao=.82, smooth=False, reverse=True)
        if i:
            tube("Floor seam", [row[0] for row in rows], .004, rail, 4)
    for t in [-.84,-.63,-.42,-.21,0,.21,.42,.63,.84]:
        for side in (-1,1):
            points = [hull(t,side*(.86+i*(pi/2-.86)/6),.075) for i in range(7)]
            tube("Inside frame", points, .027, wood, 6, ao=.79)
    if motor:
        # Foredeck has a cambered top and a cockpit coaming.
        fore = [t for t in ts if t>=.44]
        grid("Foredeck", [[(hull(t,pi/2)[0]*s,-t*length/2,profile(t)[2]-.025+.055*(1-s*s))
                          for s in [-1,-.5,0,.5,1]] for t in fore], wood, reverse=True)
        tube("Cockpit lip", [(x,-fore[0]*length/2,.70) for x in [-.65,0,.65]], .036, rail)
        upholstery = material("Sea green vinyl", (.075,.30,.28), .43)
        for y in (-.22,1.15):
            for x in (-.4,.4):
                box("Seat pedestal",(x,y,.46),(.32,.34,.29),wood)
                box("Seat cushion",(x,y,.66),(.53,.51,.15),upholstery,.055)
                back = box("Seat back",(x,y+.24,.91),(.53,.13,.43),upholstery,.055)
                back.rotation_euler.x = -.15
                tube("Back support",[(x-.18,y+.24,.43),(x-.18,y+.24,1.02)],.018,steel)
        box("Dashboard",(.38,-.78,.83),(.53,.26,.35),rail,.045)
        center = (.38,-.58,1.02)
        parts = [ring("Helm rim",center,.17,.022,iron,"y",32)]
        for i in range(3):
            q=i*tau/3
            parts.append(tube("Helm spoke",[center,(center[0]+.17*cos(q),center[1],center[2]+.17*sin(q))],.012,steel))
        parts.append(ellipsoid("Helm boss",center,(.06,.04,.06),iron))
        pivot("WHEEL",center,parts)
        wind = [(-.70,-1.02,.72),(-.64,-.89,1.26),(0,-.97,1.31),(.64,-.89,1.26),(.70,-1.02,.72)]
        tube("Windscreen frame",wind,.021,steel,8)
        tube("Screen divider",[(0,-1.02,.74),(0,-.97,1.31)],.016,steel)
        glass = material("Windscreen",(.52,.77,.80),.18)
        bsdf = glass.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Alpha"].default_value = .19
        glass.surface_render_method = "DITHERED"
        mesh("Windscreen",[wind[0],wind[1],wind[2],(0,-1.02,.74),wind[3],wind[4]],[(0,1,2,3),(3,2,4,5)],glass)
        shell = material("Motor enamel",(.065,.09,.115),.24,.35)
        box("Transom bracket",(0,2.56,.53),(.39,.20,.43),steel,.025)
        box("Rounded powerhead",(0,2.73,.75),(.46,.57,.48),shell,.14)
        box("Cowling band",(0,2.73,.60),(.475,.55,.05),stripe,.018)
        tube("Drive shaft",[(0,2.72,.58),(0,2.86,-.34)],.078,shell,12)
        ellipsoid("Gear case",(0,2.88,-.34),(.11,.23,.095),shell)
        box("Skeg",(0,2.92,-.48),(.045,.19,.24),shell,.019)
        box("Anti ventilation plate",(0,2.83,-.18),(.29,.45,.045),shell)
        prop_center=(0,3.06,-.34)
        parts=[ellipsoid("Prop hub",prop_center,(.043,.12,.043),steel)]
        for i in range(3):
            q=i*tau/3
            blade=ellipsoid("Prop blade",(.10*cos(q),3.07,-.34+.10*sin(q)),(.052,.025,.125),steel,12,8)
            blade.rotation_euler.y = pi/2-q
            parts.append(blade)
        pivot("PROP",prop_center,parts)
        for side in (-1,1):
            for y in (-.85,.95):
                ring("Tyre fender",(side*.96,y,.40),.18,.065,rubber,"x",28)
                tube("Fender line",[(side*.84,y,.69),(side*.97,y,.53),(side*.97,y,.37)],.012,cream)
        tube("Lamp stem",[(0,-1.78,.76),(0,-1.78,.87)],.02,steel)
        box("Lamp housing",(0,-1.78,.885),(.085,.10,.035),iron,.012)
        ellipsoid("Navigation lamp",(0,-1.78,.915),(.032,.04,.026),cream)
    else:
        for y in (-2.26,.58,2.05,2.78):
            t=-y/(length/2)
            width=profile(t)[0]-.065
            box("Cross bench",(0,y,.54),(width*2,.32,.075),wood,.012)
            for side in (-1,1):
                box("Bench knee",(side*(width-.045),y,.46),(.10,.14,.19),inside)
        # Chhoi: a curved mat suspended from bamboo hoops, open at both ends.
        ys=[-1.34+i*2.6/18 for i in range(19)]
        arcs=[i*pi/18 for i in range(19)]
        def hood(y,a,offset=0):
            return ((.67+offset)*cos(a),y,.76+(.985+offset)*sin(a))
        grid("Woven mat",[[hood(y,a) for a in arcs] for y in ys],mat,
             [(y*2,a*.9) for y in ys for a in arcs], ao=.88, reverse=True)
        for y in ys[::4]+[ys[-1]]:
            tube("Bamboo hoop",[hood(y,a,-.026) for a in arcs],.025,bamboo,6)
        for a in arcs[::3]:
            tube("Mat warp",[hood(y,a,.005) for y in ys],.008,cream,4)
        for y in ys:
            tube("Mat weft",[hood(y,a,.008) for a in arcs],.007,mat_dark,4)
        for s in (-1,1):
            tube("Bamboo sill",[(s*.67,ys[0],.76),(s*.67,ys[-1],.76)],.027,bamboo)
        for y in (ys[0],ys[-1]):
            tube("Bound mat edge",[hood(y,a,.014) for a in arcs],.024,bamboo,6)
        # The eye and floral paint sit flush along the flared bow.
        for side in (-1,1):
            for t in (.68,.88):
                tube("Bow bands",[hull(t,side*q,lap=.022) for q in [1.03+i*.54/12 for i in range(13)]],.025,gold,8)
            p=hull(.79,side*1.33,lap=.028)
            eye=ellipsoid("Painted eye",p,(.033,.17,.095),cream)
            ellipsoid("Eye pupil",(p[0]+side*.023,p[1]-.028,p[2]),(.02,.059,.059),iron)
            for t in (.48,.58):
                p=hull(t,side*1.36,lap=.017)
                for i in range(5):
                    q=i*tau/5
                    ellipsoid("Painted petal",(p[0]+side*.018,p[1]+.064*cos(q),p[2]+.064*sin(q)),(.018,.044,.035),gold,10,6)
                ellipsoid("Flower heart",(p[0]+side*.03,p[1],p[2]),(.016,.03,.03),green,10,6)
        pin=(.49,2.63,.79)
        tube("Rowlock post",[(.49,2.63,.48),pin],.035,rail)
        ring("Rowlock",pin,.055,.015,iron,"y",20)
        parts=[tube("Oar shaft",[(-.18,2.12,1.02),pin,(.93,4.43,-.10)],.032,rail,10)]
        blade=box("Oar blade",(1.0,4.55,-.16),(.18,.67,.052),wood,.022)
        blade.rotation_euler=(.48,0,-.22)
        parts.append(blade)
        pivot("OAR",pin,parts)
        tube("Bamboo pole",[(-.52,-3.1,.68),(-.48,-.35,.70),(-.43,2.9,.72)],.023,bamboo)
        for y in range(-3,3):
            ring("Pole node",(-.48,y,.70),.025,.005,mat_dark,"y",12,5)
        clay=material("Terracotta",(.54,.19,.076))
        ellipsoid("Clay stove",(.23,-2.81,.41),(.17,.17,.13),clay)
        ring("Stove mouth",(.23,-2.81,.52),.105,.035,clay,"z",24)
        ellipsoid("Charcoal",(.23,-2.81,.49),(.08,.08,.025),iron)
        towel=material("Gamcha",(.9,.9,.9),image="art/gamcha_1.jpg")
        box("Folded towel",(-.18,2.05,.60),(.33,.22,.048),towel,.012)
    # Coiled mooring rope, with a short end leading to the bow.
    high = profile(.78)[2]+.045 if motor else .43          # on the motor boat it lies on the raised foredeck
    points=[(.09+(.03+.0012*i)*cos(i*tau/24),-length*.39+(.03+.0012*i)*sin(i*tau/24),high) for i in range(110)]
    tube("Mooring rope",points,.013,bamboo,6)
    export("motor_boat" if motor else "nouka")


for motor in (False, True):
    build(motor)

