import bpy, math, random, sys
from mathutils import Vector
mode,out=sys.argv[sys.argv.index('--')+1:][:2]
random.seed(4)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
def mat(n,c,r=.5,m=0,e=0,noise=False):
    x=bpy.data.materials.new(n); x.use_nodes=True; t=x.node_tree; b=t.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=r; b.inputs['Metallic'].default_value=m
    if e: b.inputs['Emission Color'].default_value=(*c,1); b.inputs['Emission Strength'].default_value=e
    if noise:
        co=t.nodes.new('ShaderNodeTexCoord'); nz=t.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value=noise; nz.inputs['Detail'].default_value=8
        rp=t.nodes.new('ShaderNodeValToRGB'); rp.color_ramp.elements[0].position=.4; rp.color_ramp.elements[1].position=.62
        rp.color_ramp.elements[0].color=(r*.25,)*3+(1,); rp.color_ramp.elements[1].color=(min(1,r*1.2),)*3+(1,)
        t.links.new(co.outputs['Object'],nz.inputs['Vector']); t.links.new(nz.outputs[0],rp.inputs[0]); t.links.new(rp.outputs[0],b.inputs['Roughness'])
        mx=t.nodes.new('ShaderNodeValToRGB'); mx.color_ramp.elements[0].color=(*[v*.55 for v in c],1); mx.color_ramp.elements[1].color=(*c,1)
        t.links.new(nz.outputs[0],mx.inputs[0]); t.links.new(mx.outputs[0],b.inputs['Base Color'])
    return x
steel=mat('steel',(.12,.13,.14),.4,.8); dark=mat('dark',(.025,.028,.032),.45,.3); conc=mat('conc',(.2,.2,.2),.75,0,0,.35)
wood=mat('wood',(.32,.19,.09),.75,0,0,3); hazard=mat('haz',(.85,.5,.03),.5); warm=mat('warm',(1,.62,.28),.5,0,14); cool=mat('cool',(.45,.75,1),.5,0,10)
skin=mat('skin',(.45,.28,.19),.55); cloth=mat('cloth',(.10,.115,.10),.9); cloth2=mat('cloth2',(.17,.15,.12),.9)
blue=mat('blue',(.03,.22,.62),.5); red=mat('red',(.65,.06,.03),.5); visor=mat('visor',(.02,.03,.04),.08,.6)
def fin(o,m,par=None,bev=0,smooth=False):
    o.data.materials.append(m)
    if bev:
        b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=3
    if smooth:
        for p in o.data.polygons: p.use_smooth=True
    if par: o.parent=par
    return o
def box(l,s,m,par=None,rot=(0,0,0),bev=.01):
    bpy.ops.mesh.primitive_cube_add(size=1,location=l,rotation=rot); o=bpy.context.object; o.scale=s
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); return fin(o,m,par,min(bev,min(s)*.3))
def ball(l,s,m,par=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=28,ring_count=16,radius=1,location=l); o=bpy.context.object; o.scale=s; return fin(o,m,par,0,True)
def limb(a,b,r1,r2,m,par=None):
    a,b=Vector(a),Vector(b); d=b-a
    bpy.ops.mesh.primitive_cone_add(vertices=24,radius1=r1,radius2=r2,depth=d.length,location=(a+b)/2); o=bpy.context.object
    o.rotation_mode='QUATERNION'; o.rotation_quaternion=d.to_track_quat('Z','Y'); fin(o,m,par,0,True)
    ball(a,(r1,)*3,m,par); ball(b,(r2,)*3,m,par)
def empty(l,rz):
    e=bpy.data.objects.new('e',None); sc.collection.objects.link(e); e.location=l; e.rotation_euler=(0,0,rz); return e
cols=[(.36,.07,.035),(.04,.14,.22),(.40,.22,.05),(.10,.16,.11),(.28,.29,.29)]
cm=[mat('c%d'%i,c,.6,.3,0,1.6) for i,c in enumerate(cols)]
def container(x,y,z,rz,k):
    e=empty((x,y,z),rz); L,W,H=6.06,2.44,2.6; m=cm[k%5]; vs=[];fs=[]
    for sgn in(-1,1):
        base=len(vs); n=0; px=-L/2+.12
        while px<L/2-.12:
            for dx,dy in((0,0),(.07,.045),(.17,.045),(.24,0)):
                vs+= [(px+dx,sgn*(W/2-.05+dy-.045),.12),(px+dx,sgn*(W/2-.05+dy-.045),H-.12)]; n+=1
            px+=.30
        fs+=[(base+2*i,base+2*i+2,base+2*i+3,base+2*i+1) for i in range(n-1)]
    me=bpy.data.meshes.new('cw'); me.from_pydata(vs,[],fs); o=bpy.data.objects.new('cw',me); sc.collection.objects.link(o); fin(o,m,e)
    box((0,0,H-.09),(L-.1,W-.1,.06),m,e); box((0,0,.1),(L-.1,W-.1,.1),m,e)
    for sx in(-1,1):
        box((sx*(L/2-.08),0,H/2),(.05,W-.16,H-.2),m,e)
        for sy in(-1,1):
            box((sx*(L/2-.07),sy*(W/2-.07),H/2),(.14,.14,H),m,e); box((sx*(L/2+.0),sy*.45,H/2),(.04,.04,H-.3),steel,e); box((sx*(L/2+.0),sy*.75,H/2),(.04,.04,H-.3),steel,e)
    for sy in(-1,1):
        for h in(.07,H-.07): box((0,sy*(W/2-.07),h),(L,.14,.14),m,e)
def crate(x,y,z,s,rz):
    e=empty((x,y,z),rz); box((0,0,s/2),(s*.94,)*3,wood,e)
    for a in(-1,1):
        for b in(-1,1):
            box((a*s*.46,b*s*.46,s/2),(s*.1,s*.1,s),wood,e); box((0,a*s*.46,s/2+b*s*.45),(s,s*.1,s*.1),wood,e); box((a*s*.46,0,s/2+b*s*.45),(s*.1,s,s*.1),wood,e)
def rifle(par,l,rot):
    g=empty(l,0); g.rotation_euler=rot; g.parent=par
    box((0,0,0),(.05,.30,.085),dark,g); box((0,.30,.012),(.05,.30,.06),steel,g); limb((0,.44,.015),(0,.66,.015),.012,.012,dark,g)
    box((0,.66,.015),(.034,.07,.034),dark,g); box((0,.06,-.13),(.032,.075,.20),dark,g,(.22,0,0)); box((0,-.11,-.09),(.036,.05,.12),dark,g,(-.35,0,0))
    box((0,-.27,-.01),(.034,.26,.05),dark,g); box((0,-.39,-.03),(.042,.035,.13),dark,g); box((0,.12,.058),(.03,.5,.014),steel,g); box((0,.03,.095),(.045,.09,.06),dark,g)
def figure(x,y,rz,team,pose):
    e=empty((x,y,0),rz); st=.17
    for s in(-1,1):
        fy=.14*s if pose=='aim' else .03*s
        hip,knee,ank=(s*.1,0,.94),(s*(st-.02),fy*.6+.05,.50),(s*st,fy-.02,.10)
        limb(hip,knee,.095,.068,cloth,e); limb(knee,ank,.066,.048,cloth,e); box((s*st,fy+.05,.05),(.105,.29,.10),dark,e,bev=.035)
        box((s*(st-.015),fy*.6+.105,.50),(.11,.05,.14),dark,e,bev=.02)
    limb((0,0,.96),(0,0,1.2),.15,.145,cloth,e); limb((0,0,1.2),(0,0,1.38),.15,.16,cloth,e)
    box((0,.01,1.26),(.34,.29,.40),cloth2,e,bev=.06); box((0,0,.98),(.33,.25,.06),dark,e,bev=.02)
    for i in(-1,0,1): box((i*.1,.175,1.13),(.08,.05,.13),cloth2,e,bev=.015)
    box((0,-.20,1.27),(.28,.16,.36),cloth2,e,bev=.05); box((0,-.285,1.33),(.18,.012,.07),team,e)
    limb((0,0,1.46),(0,.01,1.57),.055,.055,skin,e); ball((0,.02,1.665),(.088,.105,.12),skin,e)
    ball((0,0,1.70),(.122,.142,.118),cloth2,e); box((0,.105,1.67),(.17,.05,.065),visor,e,bev=.022)
    for s in(-1,1): ball((s*.115,.01,1.655),(.03,.045,.05),dark,e)
    if pose=='aim':
        rh,lh,re,le=(.10,.28,1.41),(.07,.58,1.44),(.34,.10,1.26),(-.12,.34,1.24); rifle(e,(.09,.37,1.49),(0,0,0))
    else:
        rh,lh,re,le=(.13,.26,1.08),(-.12,.29,1.22),(.33,.02,1.14),(-.32,.05,1.16); rifle(e,(.03,.29,1.18),(math.radians(-32),0,math.radians(82)))
    for s,h,el in((1,rh,re),(-1,lh,le)):
        sh=(s*.21,0,1.43); limb(sh,el,.072,.055,cloth,e); limb(el,h,.052,.04,cloth,e); ball(h,(.047,.055,.047),dark,e)
        m=Vector(sh).lerp(Vector(el),.4); limb(m-(Vector(el)-Vector(sh))*.12,m+(Vector(el)-Vector(sh))*.12,.074,.069,team,e)
def light(t,l,en,c,size=1,target=None):
    d=bpy.data.lights.new('l',t); d.energy=en; d.color=c; o=bpy.data.objects.new('l',d); sc.collection.objects.link(o); o.location=l
    if t=='AREA': d.size=size
    if t=='SPOT': d.spot_size=math.radians(75); d.spot_blend=.6; d.shadow_soft_size=.2
    if t=='SUN': d.angle=.02
    if target is not None: o.rotation_euler=(Vector(target)-Vector(l)).to_track_quat('-Z','Y').to_euler()
def cam(l,t,lens):
    c=bpy.data.cameras.new('c'); c.lens=lens; o=bpy.data.objects.new('c',c); sc.collection.objects.link(o); o.location=l
    o.rotation_euler=(Vector(t)-Vector(l)).to_track_quat('-Z','Y').to_euler(); sc.camera=o; return c
def warehouse(y):
    box((0,y,4),(44,1,8),steel); 
    for i in range(-14,15): box((i*1.5,y-.55,4),(.12,.14,8),dark)
    for x in(-9,0,9):
        box((x,y-.6,2.2),(5.4,.15,4.4),dark)
        for k in range(6): box((x,y-.7,.5+k*.72),(5.2,.06,.10),steel)
        box((x,y-.95,4.9),(2.2,.12,.16),warm); light('AREA',(x,y-1.6,4.7),260,(1,.6,.3),2,(x,y-5,0))
    box((0,y-.6,6.6),(44,.1,.35),hazard)
box((0,20,-.05),(120,120,.1),conc,bev=0)
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; nt=w.node_tree; bg=nt.nodes.get('Background') or nt.nodes.new('ShaderNodeBackground')
co=nt.nodes.new('ShaderNodeTexCoord'); sp=nt.nodes.new('ShaderNodeSeparateXYZ'); rp=nt.nodes.new('ShaderNodeValToRGB')
rp.color_ramp.elements[0].color=(.75,.36,.18,1); rp.color_ramp.elements[1].color=(.05,.10,.19,1); rp.color_ramp.elements[1].position=.38
nt.links.new(co.outputs['Generated'],sp.inputs[0]); nt.links.new(sp.outputs['Z'],rp.inputs[0]); nt.links.new(rp.outputs[0],bg.inputs[0]); bg.inputs[1].default_value=.55
if mode=='arena':
    light('SUN',(0,0,10),3.2,(1,.68,.42),target=(9,8,4.5))
    for a in[(-7,7,0,1.57,0),(-7,7,2.6,1.57,1),(-7.4,14.5,0,1.5,3),(7.2,9,0,1.57,2),(7.2,9,2.6,1.62,4),(7,16.5,0,1.57,0),(-2.5,24,0,.12,1),(-2.2,24,2.6,.05,2),(8,25,0,.3,3),(-12,24,0,.2,4),(-7,.5,0,1.57,2)]: container(*a)
    for a in[(2.6,8.5,0,1.1,.2),(3.5,9.3,0,1.1,.6),(2.9,8.8,1.1,.8,.5),(-3.4,12,0,1.2,.1),(-3.2,18,0,1.1,.4),(4,18.5,0,1.2,.2)]: crate(*a)
    for x in(-1.6,-.2,1.2): box((x,14.5,.45),(1.25,.35,.9),conc,bev=.06); box((x,14.31,.7),(1.1,.02,.14),hazard)
    warehouse(34)
    for x,y in((-9.5,19),(10,20)):
        limb((x,y,0),(x,y,8),.1,.07,steel); box((x,y-.2,8),(1.3,.2,.5),cool); light('SPOT',(x,y-.5,7.8),2600,(.55,.78,1),target=(x*.15,9,0))
    figure(-.1,1.2,0,blue,'aim'); figure(-3.9,7.2,-.1,blue,'aim'); figure(1.9,17.2,math.pi+.1,red,'aim'); figure(-2,20.6,math.pi-.1,red,'aim')
    cam((.62,-1.55,1.95),(.75,12,1.35),24)
else:
    light('SUN',(0,0,10),1.0,(1,.6,.36),target=(6,3,-3))
    for a in[(-6.2,6.5,0,.15,1),(-5.8,6.6,2.6,.1,0),(0.4,8.6,0,0,3),(.2,8.6,2.6,.03,4),(6.6,6.6,0,-.15,2),(6.3,6.8,2.6,-.1,1)]: container(*a)
    crate(-4.4,2.6,0,1.1,.3); crate(4.6,2.7,0,1.1,-.2); crate(4.5,2.7,1.1,.75,.3)
    box((0,.3,.0),(7.2,2.6,.12),dark,bev=.03); box((0,-1.01,.03),(7.2,.03,.05),warm)
    for i,x in enumerate((-2.25,-.75,.75)): figure(x,(.25,-.15,.25)[i],math.pi+(.18,.0,-.15)[i],blue,'idle')
    light('AREA',(-3,-4.5,4),330,(1,.86,.72),3,(-.4,0,1.1)); light('AREA',(5,3.2,3.6),420,(.35,.62,1),2,(0,0,1.2)); light('AREA',(-5,3.2,3.4),380,(1,.5,.2),2,(0,0,1.2))
    cam((0,-7.2,1.55),(0,0,1.12),40)
sc.render.engine='CYCLES'; cy=sc.cycles; cy.samples=72; cy.use_denoising=True; cy.max_bounces=5; cy.time_limit=50
p=bpy.context.preferences.addons['cycles'].preferences
try:
    p.compute_device_type='OPTIX'; p.get_devices()
    for d in p.devices: d.use=d.type!='CPU'
    cy.device='GPU'
except Exception as x: print('GPU fallback',x)
sc.render.resolution_x,sc.render.resolution_y=1920,1080; sc.view_settings.view_transform='AgX'
try: sc.view_settings.look='AgX - Medium High Contrast'
except Exception as x: print(x)
sc.view_settings.exposure=.35
sc.render.filepath=out; bpy.ops.render.render(write_still=True)
