"""Builds the island's Japanese, Bangladeshi and exploration relics."""
import math, os, sys, random
import bpy
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1]
os.makedirs(OUT, exist_ok=True)
random.seed(23)
bpy.ops.wm.read_factory_settings(use_empty=True)

PALETTE = {
    "gold": ((.72,.43,.10),.25,.85), "brass": ((.57,.34,.10),.32,.82), "bronze": ((.28,.16,.07),.48,.78),
    "patina": ((.10,.31,.25),.65,.35), "dark_lacquer": ((.045,.022,.018),.23,.12), "red_lacquer": ((.53,.035,.022),.25,.10),
    "porcelain": ((.82,.83,.76),.22,.02), "blue": ((.045,.20,.40),.28,.02), "clay": ((.43,.15,.08),.82,0),
    "wood": ((.28,.12,.045),.72,0), "paper": ((.68,.52,.31),.88,0), "cloth": ((.50,.11,.09),.92,0),
    "jade": ((.07,.34,.23),.25,.05), "glass": ((.72,.83,.72),.12,.05), "iron": ((.075,.085,.08),.55,.7),
    "silver": ((.66,.69,.68),.24,.85), "black": ((.018,.015,.013),.5,.03), "cream": ((.84,.72,.50),.8,0),
}
M = {}
for n,(c,r,k) in PALETTE.items():
    m=bpy.data.materials.new(n); m.diffuse_color=(*c,1); m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF"); p.inputs["Base Color"].default_value=(*c,1); p.inputs["Roughness"].default_value=r; p.inputs["Metallic"].default_value=k
    a=m.node_tree.nodes.new("ShaderNodeVertexColor"); a.layer_name="Color"; m.node_tree.links.new(a.outputs["Color"],p.inputs["Base Color"])
    a=m.node_tree.nodes.new("ShaderNodeVertexColor"); a.layer_name="Color"; m.node_tree.links.new(a.outputs["Color"],p.inputs["Base Color"]); M[n]=m

def mat(o,n): o.data.materials.append(M[n]); return o
def bevel(o,w=.008):
    b=o.modifiers.new("soft worn edges","BEVEL"); b.width=w; b.segments=2
    o.modifiers.new("weighted corners","WEIGHTED_NORMAL"); return o
def box(loc,dim,n,bev=.006,rot=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc); o=bpy.context.object; o.dimensions=dim
    if rot: o.rotation_euler=rot
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); mat(o,n)
    if bev: bevel(o,min(bev,min(dim)*.3))
    return o
def ball(loc,scale,n,seg=24,rings=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, radius=1, location=loc); o=bpy.context.object; o.scale=scale; mat(o,n); bpy.ops.object.shade_smooth(); return o
def lathe(loc,profile,n,segments=40):
    vs=[]; fs=[]
    for z,r in profile:
        for i in range(segments):
            a=i*math.tau/segments; vs.append((loc[0]+r*math.cos(a),loc[1]+r*math.sin(a),loc[2]+z))
    for j in range(len(profile)-1):
        for i in range(segments): a=j*segments+i; b=j*segments+(i+1)%segments; fs.append((a,b,b+segments,a+segments))
    fs.extend([tuple(range(segments-1,-1,-1)),tuple((len(profile)-1)*segments+i for i in range(segments))])
    me=bpy.data.meshes.new("turned form"); me.from_pydata(vs,[],fs); me.update(); o=bpy.data.objects.new("turned form",me); bpy.context.collection.objects.link(o); mat(o,n); bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active=o; bevel(o,.003); return o
def sweep(points,r,n,cyclic=False,steps=10):
    cu=bpy.data.curves.new("rounded cord","CURVE"); cu.dimensions="3D"; cu.resolution_u=2; cu.bevel_depth=r; cu.bevel_resolution=2
    sp=cu.splines.new("POLY")
    sp.points.add(len(points)-1)
    for p,v in zip(sp.points,points): p.co=(*v,1)
    sp.use_cyclic_u=cyclic; o=bpy.data.objects.new("rounded detail",cu); bpy.context.collection.objects.link(o); mat(o,n); return o

def ring(z,r,t,n="gold",y=0): return lathe((0,y,0),[(z,r),(z+.006,r),(z+.006,r-t),(z,r-t),(z,r)],n,40)
def eyes(y=-.16,z=.24,span=.07):
    for x in (-span,span): ball((x,y,z),(.016,.008,.011),"black",16,10)
def face_disc(n="porcelain",z=.28,rx=.15,rz=.18):
    ball((0,-.09,z),(rx,.055,rz),n,32,20); eyes(-.145,z+.025,rx*.36)
def base(z=.02,r=.13,n="wood"): lathe((0,0,0),[(0,r),(z,r),(z+.01,r*.9),(z+.01,r*.9)],n,40)

def make(kind):
    # Every shape uses metres and rests on z=0. Front details face Blender -Y.
    if kind in ("daruma","kokeshi","doll","maneki_neko","horse","noh_mask","kitsune_mask","photo_frame"):
        if kind=="daruma": ball((0,0,.19),(.17,.15,.19),"red_lacquer",40,28); face_disc("paper",.27,.12,.095); ball((0,-.165,.18),(.055,.01,.022),"black"); box((0,-.13,.08),(.20,.025,.045),"gold",.006)
        elif kind=="kokeshi": lathe((0,0,0),[(0,.085),(.09,.09),(.13,.055),(.20,.052),(.22,.12),(.25,.13),(.31,.105),(.33,.06)],"wood",40); ball((0,-.105,.27),(.008,.008,.01),"black"); eyes(-.11,.27,.042); sweep([(-.04,-.118,.23),(0,-.12,.22),(.04,-.118,.23)],.004,"red_lacquer")
        elif kind=="doll": ball((0,0,.24),(.105,.085,.13),"porcelain",32,20); face_disc("porcelain",.29,.08,.09); lathe((0,0,0),[(0,.10),(.08,.14),(.2,.10),(.31,.06)],"cloth",32); sweep([(-.09,-.09,.13),(0,-.12,.08),(.09,-.09,.13)],.006,"gold")
        elif kind=="maneki_neko": ball((0,0,.17),(.14,.12,.17),"porcelain",20,12); ball((0,-.015,.35),(.12,.11,.11),"porcelain",20,12); ball((-.08,-.03,.44),(.045,.04,.06),"porcelain",16,10); ball((.08,-.03,.44),(.045,.04,.06),"porcelain",16,10); face_disc("porcelain",.35,.08,.07); ball((.065,-.11,.22),(.045,.035,.085),"porcelain",16,10); ring(.14,.145,.012,"red_lacquer",0)
        elif kind=="horse":
            ball((0,0,.23),(.19,.095,.12),"clay",32,20)
            for x in (-.12,.12):
                for y in (-.055,.055): lathe((x,y,0),[(0,.022),(.18,.020),(.23,.025)],"clay",16)
            sweep([(-.10,0,.27),(-.14,0,.42),(-.12,0,.53),(0,0,.55),(.08,0,.48)],.07,"clay")
            ball((.08,-.01,.49),(.11,.075,.09),"clay",24,16)
            for x in (.03,.12): sweep([(x,-.015,.54),(x+.02,-.01,.62),(x+.05,-.01,.55)],.026,"clay")
            sweep([(-.17,0,.25),(-.24,0,.31),(-.28,0,.26)],.014,"clay")
            eyes(-.085,.50,.04)
        elif kind in ("noh_mask","kitsune_mask"):
            face_disc("porcelain" if kind=="noh_mask" else "paper",.28,.15,.19)
            if kind=="kitsune_mask":
                for x in (-.12,.12): sweep([(x*.7,-.08,.39),(x,-.08,.49),(x*1.2,-.06,.40)],.026,"red_lacquer")
                ball((0,-.15,.22),(.04,.02,.03),"red_lacquer")
            else: sweep([(-.10,-.14,.31),(0,-.15,.30),(.10,-.14,.31)],.006,"black"); ball((0,-.12,.18),(.035,.02,.014),"red_lacquer")
        else:
            box((0,0,.22),(.32,.055,.38),"wood",.025); box((0,-.033,.22),(.27,.012,.32),"gold",.012); box((0,-.041,.22),(.245,.008,.295),"dark_lacquer",.01); box((0,-.048,.22),(.21,.006,.25),"paper",.006)
    elif kind in ("tea_bowl","tetsubin","kolshi","betel_box","incense","bell","lantern","hurricane","oil_lamp","torch","plate","music_box","chest","kettle"):
        if kind in ("tea_bowl","kolshi","tetsubin","kettle","hurricane","oil_lamp"):
            prof=[(0,.06),(.02,.11),(.08,.16),(.18,.17),(.28,.13),(.32,.08),(.34,.07)] if kind in ("kolshi","tetsubin","kettle") else [(0,.07),(.02,.14),(.07,.17),(.15,.16),(.19,.11),(.20,.07),(.195,.05),(.16,.08),(.05,.09),(0,.06)]
            n="bronze" if kind in ("tetsubin","kettle") else ("brass" if kind in ("kolshi","hurricane","oil_lamp") else "clay")
            lathe((0,0,0),prof,n,48)
            if kind in ("tea_bowl",):
                ring(.14,.162,.018,"gold")
                sweep([(-.12,-.11,.17),(-.07,-.145,.14),(-.03,-.15,.10),(.015,-.15,.06)],.004,"gold")
                sweep([(.02,-.15,.19),(.05,-.15,.15),(.09,-.14,.12),(.13,-.11,.08)],.004,"gold")
            if kind in ("kolshi","tetsubin","kettle"): ring(.31,.085,.012,"gold"); sweep([(-.13,0,.25),(-.23,0,.29),(-.24,0,.17),(-.17,0,.08)],.018,n)
            if kind=="tetsubin": sweep([(-.12,0,.31),(-.12,0,.43),(0,0,.49),(.12,0,.43),(.12,0,.31)],.014,"iron"); ring(.05,.13,.006,"patina")
            if kind in ("hurricane","oil_lamp"): lathe((0,0,.19),[(0,.07),(.20,.075),(.22,.065)],"glass",32); lathe((0,0,.19),[(.20,.016),(.30,.012),(.31,.003)],"gold",20)
        elif kind in ("bell",): lathe((0,0,0),[(0,.08),(.03,.10),(.15,.14),(.23,.13),(.26,.09),(.27,.07)],"bronze",48); ring(.03,.102,.015,"gold"); sweep([(-.08,0,.23),(0,0,.31),(.08,0,.23)],.012,"bronze")
        elif kind=="lantern": lathe((0,0,0),[(0,.10),(.03,.15),(.08,.17),(.22,.17),(.27,.15),(.30,.10)],"paper",32); ring(.03,.16,.01,"wood"); ring(.27,.15,.01,"wood"); box((0,-.17,.17),(.12,.012,.10),"red_lacquer",.01)
        elif kind in ("torch",): lathe((0,0,0),[(0,.022),(.32,.024),(.34,.04),(.42,.025)],"wood",20); ball((0,0,.44),(.035,.035,.055),"cloth",20,12)
        elif kind in ("betel_box","music_box","chest"): box((0,0,.10),(.26,.22,.20),"brass" if kind=="betel_box" else "wood",.025); box((0,-.003,.205),(.27,.23,.045),"gold" if kind=="betel_box" else "dark_lacquer",.018); ring(.1,.105,.01,"gold",-.12)
        elif kind=="incense": lathe((0,0,0),[(0,.12),(.04,.14),(.12,.11),(.16,.06)],"bronze",40); ring(.05,.14,.01,"gold")
        elif kind=="plate": lathe((0,0,0),[(0,.17),(.025,.20),(.04,.20),(.045,.16)],"clay",48); ring(.031,.17,.007,"cream")
    elif kind in ("katana","fan","paddle","dotara","ektara","boat","key","keys","compass","bell_small","beads","ghungroo","prayer_beads","shika","jute_roll","pati","kantha","letter","diary","omamori","photo","fish","conch","rickshaw_bell","dhol","koinobori","string_bells","incense_burner","kokeshi_doll"):
        if kind=="katana":
            box((0,0,.08),(.52,.12,.06),"dark_lacquer",.018); box((0,0,.13),(.70,.045,.024),"silver",.009,rot=(0,0,-.035)); box((-.34,0,.13),(.18,.05,.035),"dark_lacquer",.008); box((-.22,0,.13),(.035,.11,.045),"gold",.008); box((.38,0,.13),(.05,.09,.035),"gold",.008)
            for i in range(4): box((-.39+i*.035,-.03,.13),(.012,.006,.045),"cream",.003)
        elif kind in ("fan","paddle"):
            box((0,0,.15),(.045,.06,.30),"wood",.012)
            if kind=="fan":
                for i in range(9):
                    a0=-1.05+i*.2625; a1=a0+.245; r=.34
                    me=bpy.data.meshes.new("fan silk"); me.from_pydata([(0,-.014,.28),(r*math.sin(a0),-.014,.28+r*math.cos(a0)),(r*math.sin(a1),-.014,.28+r*math.cos(a1))],[],[(0,1,2)]); me.materials.append(M["paper" if i%3 else "blue"]); ob=bpy.data.objects.new("fan panel",me); bpy.context.collection.objects.link(ob)
                    sweep([(0,-.022,.28),(r*math.sin(a1),-.022,.28+r*math.cos(a1))],.004,"wood")
                sweep([(-.29,-.02,.42),(0,-.02,.62),(.29,-.02,.42)],.01,"gold")
            else:
                verts=[(-.13,-.014,.32),(-.20,-.014,.42),(-.17,-.014,.52),(0,-.014,.59),(.17,-.014,.52),(.20,-.014,.42),(.13,-.014,.32),(0,-.014,.41)]
                faces=[(7,i,(i+1)%7) for i in range(7)]
                me=bpy.data.meshes.new("paddle face"); me.from_pydata(verts,[],faces); me.materials.append(M["wood"]); ob=bpy.data.objects.new("paddle face",me); bpy.context.collection.objects.link(ob)
        elif kind in ("dotara","ektara"): ball((0,0,.22),(.12,.07,.17),"wood"); box((0,0,.55),(.045,.045,.60),"wood",.01,rot=(0,-.13,0)); sweep([(-.08,-.075,.18),(0,-.08,.12),(.08,-.075,.18)],.004,"gold")
        elif kind=="boat": box((0,0,.10),(.42,.16,.08),"wood",.035); box((0,0,.16),(.31,.13,.07),"wood",.02); box((0,0,.34),(.018,.02,.33),"wood",.004)
        elif kind in ("key","keys"): ring(.18,.11,.018,"iron"); box((0,0,.04),(.025,.02,.20),"iron",.004); box((.04,0,.02),(.08,.02,.025),"iron",.003)
        elif kind=="compass": lathe((0,0,0),[(0,.12),(.025,.13),(.06,.13),(.075,.11)],"brass",48); ring(.07,.11,.012,"gold"); sweep([(0,-.14,.09),(0,-.14,.04)],.004,"red_lacquer")
        elif kind in ("beads","prayer_beads","ghungroo","string_bells"): 
            for i in range(16):
                a=math.tau*i/16; ball((.13*math.cos(a),-.03,.13+.13*math.sin(a)),(.025,.022,.028),"gold" if kind in ("ghungroo","string_bells") else "jade",16,10)
        elif kind in ("shika","jute_roll"): sweep([(-.12,0,.28),(-.12,0,.38),(0,0,.43),(.12,0,.38),(.12,0,.28)],.012,"wood"); lathe((0,0,0),[(0,.11),(.02,.12),(.13,.08),(.15,.07)],"clay",36)
        elif kind=="pati":
            roll=lathe((0,0,.12),[(0,.12),(.035,.12),(.32,.12),(.36,.12)],"wood",32); roll.rotation_euler.y=math.pi/2
            sweep([(-.12,-.06,.09),(-.12,-.06,.15),(-.12,-.06,.21)],.003,"cream")
        elif kind=="kantha":
            box((0,0,.045),(.40,.27,.09),"cloth",.018); box((.015,-.015,.095),(.33,.20,.018),"cream",.008); box((0,-.018,.108),(.25,.14,.012),"cloth",.006)
            for x in (-.13,-.09,-.05,-.01,.03,.07,.11): sweep([(x,-.094,.116),(x+.02,-.094,.116)],.0025,"gold")
        elif kind in ("letter","diary"): box((0,0,.10),(.26,.05,.20),"paper" if kind=="letter" else "dark_lacquer",.012); box((0,-.03,.10),(.18,.008,.14),"cream",.006)
        elif kind=="omamori": box((0,0,.20),(.16,.045,.24),"red_lacquer",.02); sweep([(-.08,-.03,.28),(0,-.04,.31),(.08,-.03,.28)],.004,"gold")
        elif kind in ("fish","koinobori"): ball((0,0,.25),(.22,.07,.11),"cloth",32,20); sweep([(.18,0,.25),(.28,0,.32),(.28,0,.18)],.014,"paper"); ball((-.10,-.065,.27),(.02,.01,.02),"black")
        elif kind in ("conch",):
            lathe((0,0,0),[(0,.05),(.035,.10),(.10,.15),(.18,.16),(.25,.12),(.31,.07),(.34,.025),(.35,.004)],"porcelain",40)
            ring(.12,.153,.012,"silver")
            sweep([(-.07,-.12,.29),(-.05,-.14,.25),(-.02,-.15,.21),(.02,-.15,.17),(.06,-.14,.13)],.003,"cream")
        elif kind in ("rickshaw_bell","bell_small"): lathe((0,0,0),[(0,.05),(.03,.08),(.10,.09),(.13,.06)],"brass",32); ring(.03,.08,.01,"gold")
        elif kind=="dhol":
            drum=lathe((0,0,0),[(0,.11),(.04,.13),(.23,.13),(.27,.11)],"wood",36)
            for part in [drum,ring(.04,.13,.012,"cloth"),ring(.23,.13,.012,"cloth")]:
                for v in part.data.vertices:
                    old=v.co.copy(); v.co=(old.z-.135,old.y,old.x+.13)
            for x in (-.09,.09): sweep([(x,-.12,.04),(x,-.12,.22)],.003,"gold")
        elif kind=="photo": box((0,0,.20),(.32,.06,.40),"wood",.025); box((0,-.04,.20),(.24,.012,.32),"paper",.01)
        elif kind=="incense_burner": lathe((0,0,0),[(0,.10),(.04,.14),(.15,.11),(.20,.05)],"bronze",40)
        else: lathe((0,0,0),[(0,.1),(.2,.1)],"wood",24)
    # Each relic has enough small geometry for close inspection, with only its own materials.

JAPAN=["daruma","maneki_neko","tea_bowl","katana","kitsune_mask","fan","bell","omamori","kokeshi","tetsubin","incense_burner","koinobori","lantern","noh_mask","paddle"]
BANGLA=["kolshi","hurricane","horse","kantha","dotara","ektara","pati","shika","conch","betel_box","boat","rickshaw_bell","dhol","plate","keys"]
OTHER=["torch","oil_lamp","photo","diary","music_box","doll","ghungroo","key","beads","letter","chest","compass"]
ALIASES={"bell":"bell","omamori":"omamori","kokeshi":"kokeshi","tetsubin":"tetsubin","incense_burner":"incense_burner","koinobori":"koinobori","paddle":"paddle","kolshi":"kolshi","hurricane":"hurricane","kantha":"kantha","pati":"pati","shika":"shika","conch":"conch","betel_box":"betel_box","boat":"boat","rickshaw_bell":"rickshaw_bell","keys":"keys","oil_lamp":"oil_lamp","photo":"photo","diary":"diary","music_box":"music_box","doll":"doll","ghungroo":"ghungroo","key":"key","beads":"beads","letter":"letter","chest":"chest","compass":"compass"}

def finish_meshes():
    # Join parts per material while keeping the exported assembly as one discoverable prop.
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.convert(target="MESH")
    meshes=[o for o in bpy.context.selected_objects if o.type=="MESH"]
    bpy.context.view_layer.objects.active=meshes[0]
    bpy.ops.object.join(); o=bpy.context.object
    # Apply bevels and give edges restrained baked grime / occlusion in vertex colour.
    for mod in list(o.modifiers):
        try: bpy.ops.object.modifier_apply(modifier=mod.name)
        except: pass
    if len(o.data.polygons)<140:
        s=o.modifiers.new("fine surface detail","SUBSURF"); s.subdivision_type="SIMPLE"; s.levels=2
        bpy.ops.object.modifier_apply(modifier=s.name)
    elif len(o.data.polygons)<500:
        s=o.modifiers.new("fine surface detail","SUBSURF"); s.subdivision_type="SIMPLE"; s.levels=1
        bpy.ops.object.modifier_apply(modifier=s.name)
    attr=o.data.color_attributes.new(name="Color",type="FLOAT_COLOR",domain="POINT")
    for poly in o.data.polygons:
        name=o.data.materials[poly.material_index].name
        color=PALETTE.get(name,((.8,.8,.8),.5,0))[0]
        for vi in poly.vertices:
            grime=.92 + .07*random.random(); attr.data[vi].color=(*[v*grime for v in color],1)
    # Center the pickup footprint while keeping its lowest point at ground height.
    bounds=[o.matrix_world @ Vector(c) for c in o.bound_box]
    lo=Vector((min(v.x for v in bounds),min(v.y for v in bounds),min(v.z for v in bounds)))
    hi=Vector((max(v.x for v in bounds),max(v.y for v in bounds),max(v.z for v in bounds)))
    o.location-=Vector(((lo.x+hi.x)*.5,(lo.y+hi.y)*.5,lo.z))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,ID+".glb"),export_format="GLB",export_apply=True)

ids=JAPAN+BANGLA+OTHER
for ID in ids:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # Restore material datablocks after factory reset.
    M={}
    for n,(c,r,k) in PALETTE.items():
        m=bpy.data.materials.new(n); m.diffuse_color=(*c,1); m.use_nodes=True; p=m.node_tree.nodes.get("Principled BSDF"); p.inputs["Base Color"].default_value=(*c,1); p.inputs["Roughness"].default_value=r; p.inputs["Metallic"].default_value=k; a=m.node_tree.nodes.new("ShaderNodeVertexColor"); a.layer_name="Color"; m.node_tree.links.new(a.outputs["Color"],p.inputs["Base Color"]); M[n]=m
    make(ALIASES.get(ID,ID)); finish_meshes()
    print("exported",ID)
