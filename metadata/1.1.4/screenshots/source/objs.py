import bpy, math, sys
from mathutils import Vector
argv=sys.argv[sys.argv.index('--')+1:]; names=argv[0].split(','); RES=int(argv[1]); SPP=int(argv[2]); OUT=argv[3]
R=math.radians
def hexc(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(((x/12.92) if x<=0.04045 else ((x+0.055)/1.055)**2.4) for x in c)+(1,)
def mat(h,rough=.32,metal=0,coat=.35):
    m=bpy.data.materials.new('m'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=hexc(h); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if 'Coat Weight' in b.inputs: b.inputs['Coat Weight'].default_value=coat; b.inputs['Coat Roughness'].default_value=.15
    return m
def fin(o,m,bev=0,seg=6,smooth=True):
    o.data.materials.clear(); o.data.materials.append(m)
    if bev:
        x=o.modifiers.new('b','BEVEL'); x.width=bev; x.segments=seg; x.limit_method='ANGLE'; x.angle_limit=R(40)
    if smooth and hasattr(o.data,'polygons'):
        for p in o.data.polygons: p.use_smooth=True
        if bev: 
            w=o.modifiers.new('w','WEIGHTED_NORMAL'); w.keep_sharp=True
    return o
def box(s,loc,m,bev=.08,rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc,rotation=rot); o=bpy.context.object; o.scale=s
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); return fin(o,m,bev)
def cyl(r,d,loc,m,bev=.03,rot=(0,0,0),v=96):
    bpy.ops.mesh.primitive_cylinder_add(radius=r,depth=d,location=loc,rotation=rot,vertices=v); return fin(bpy.context.object,m,bev)
def sph(s,loc,m,rot=(0,0,0)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1,location=loc,rotation=rot,segments=64,ring_count=32); o=bpy.context.object; o.scale=s; return fin(o,m)
def tor(R1,r,loc,m,rot=(0,0,0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R1,minor_radius=r,location=loc,rotation=rot,major_segments=96,minor_segments=32); return fin(bpy.context.object,m)
def mesh(v,f,m,bev=.05,sm=True):
    me=bpy.data.meshes.new('x'); me.from_pydata(v,[],f); me.update(); o=bpy.data.objects.new('x',me); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active=o; return fin(o,m,bev,smooth=sm)
def tube(pts,r,m):
    c=bpy.data.curves.new('c','CURVE'); c.dimensions='3D'; c.bevel_depth=r; c.bevel_resolution=12; c.resolution_u=32; c.use_fill_caps=True
    s=c.splines.new('BEZIER'); s.bezier_points.add(len(pts)-1)
    for p,q in zip(s.bezier_points,pts): p.co=q; p.handle_left_type=p.handle_right_type='AUTO'
    o=bpy.data.objects.new('t',c); bpy.context.collection.objects.link(o); c.materials.append(m); return o
def text(t,size,ext,loc,rot,m,font):
    c=bpy.data.curves.new('t','FONT'); c.body=t; c.size=size; c.extrude=ext; c.bevel_depth=.012; c.bevel_resolution=3; c.align_x='CENTER'; c.align_y='CENTER'
    c.font=bpy.data.fonts.load(font); o=bpy.data.objects.new('t',c); bpy.context.collection.objects.link(o); o.location=loc; o.rotation_euler=rot; c.materials.append(m); return o
F='/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf'

import bmesh
RED='#E0261F'; GRN='#2F9E44'; INK='#17171B'
def lathe(prof,m,seg=96,loc=(0,0,0),fn=None,sub=0):
    """prof: (radius, z) from bottom to top; fn(x,y,z) moves each point"""
    v=[];f=[]
    for r,z in prof:
        for i in range(seg):
            a=i*2*math.pi/seg; p=(r*math.cos(a),r*math.sin(a),z); v.append(fn(*p) if fn else p)
    for j in range(len(prof)-1):
        for i in range(seg): a=j*seg+i; b=j*seg+(i+1)%seg; f.append((a,b,b+seg,a+seg))
    f.append(tuple(range(seg))[::-1]); n=(len(prof)-1)*seg; f.append(tuple(range(n,n+seg)))
    o=mesh(v,f,m,0); o.location=loc
    if sub: x=o.modifiers.new('s','SUBSURF'); x.levels=x.render_levels=sub
    return o
def group(parts,loc=(0,0,0),s=1,rot=(0,0,0)):
    e=bpy.data.objects.new('g',None); bpy.context.collection.objects.link(e)
    for o in parts:
        if o.parent is None: o.parent=e
    e.location=loc; e.scale=(s,s,s); e.rotation_euler=rot; return e
def tz(rho,up=1):
    """tomato surface height at distance rho from the axis"""
    c=math.sqrt(max(0,1-min(rho,1)**2)); z=.82*c*up
    return z-(.26*math.exp(-(rho/.30)**2) if up>0 else -.10*math.exp(-(rho/.25)**2))
def tomato(m=None,stem=True,lobes=.035):
    m=m or mat(RED,.16,0,.9); prof=[]
    N=72
    for i in range(1,N): 
        t=math.pi*i/N; prof.append((math.sin(t),-math.cos(t)))
    def fn(x,y,z):
        r=math.hypot(x,y); a=math.atan2(y,x); k=1+lobes*math.cos(6*a)*(.25+.75*max(z,0))*r
        return (x*k,y*k,tz(r,1 if z>=0 else -1)*(1 if z>=0 else 1))
    P=[lathe(prof,m,fn=fn)]
    if stem: P+=calyx()
    return P
def calyx(col=GRN,n=6,L=.66,top=.56,surf=tz):
    g=mat(col,.42,0,.25); P=[]
    for k in range(n):
        a0=k*2*math.pi/n+.2; v=[];f=[]; S=14; l=L*(1+.12*math.sin(k*2.3))
        for i in range(S+1):
            t=i/S; w=.135*math.sin(math.pi*min(1,t*.86+.14))**.8*(1-t**3)+.004; r=.03+l*t; lift=.035+.17*max(0,t-.62)**1.3*2
            for q in(-1,0,1):
                da=q*w; x=r*math.cos(a0)-da*math.sin(a0); y=r*math.sin(a0)+da*math.cos(a0)
                v.append((x,y,surf(math.hypot(x,y))+lift+(.0 if q else .035)))
        for i in range(S):
            for q in(0,1): p=i*3+q; f.append((p,p+1,p+4,p+3))
        o=mesh(v,f,g,0); x=o.modifiers.new('s','SOLIDIFY'); x.thickness=.045; x.offset=1; y=o.modifiers.new('u','SUBSURF'); y.levels=y.render_levels=2; P.append(o)
    P.append(tube([(0,0,surf(0)+.02),(.02,0,surf(0)+.22),(.10,.02,surf(0)+.44)],.062,g)); return P
def star(r,loc,m,d=.22):
    v=[]; n=48
    for i in range(n):
        a=i*2*math.pi/n; c,s0=math.cos(a),math.sin(a); k=r/(abs(c)**.5+abs(s0)**.5)**2; v.append((k*c,0,k*s0))
    return extr(v,d,m,loc,.05)
def extr(v,d,m,loc=(0,0,0),bev=.08):
    n=len(v); V=[(x,-d/2,z) for x,_,z in v]+[(x,d/2,z) for x,_,z in v]
    F0=[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]+[(i+n,(i+1)%n+n,(i+1)%n,i) for i in range(n)]
    o=mesh(V,F0,m,bev); o.location=loc; return o
def build(n):
    WH=lambda:mat('#FFFFFF',.3); K=lambda:mat(INK,.35)
    if n=='tomato': tomato(); return (R(66),0,R(14)),1
    if n=='timer':                                                        # the kitchen timer the technique is named after
        P=tomato(); w=mat('#FFFFFF',.35)
        for i in range(60):
            a=i*2*math.pi/60; maj=i%5==0; h=.17 if maj else .09; z=-.13-h/2; r=1.004*math.sqrt(1-(z/.82)**2); r*=1+.035*math.cos(6*a)*.25*r
            tilt=math.atan2(z*1.49,r); P.append(box((.022,.022 if maj else .016,h),(r*math.cos(a),r*math.sin(a),z),w,0,(0,-tilt*-1,a)))
            if maj:
                z2=-.40; r2=1.0*math.sqrt(1-(z2/.82)**2)*(1+.035*math.cos(6*a)*.25); t2=math.atan2(z2/.82**2,r2)
                P.append(text(str(i),.20,.010,(r2*math.cos(a)*1.03,r2*math.sin(a)*1.03,z2),(R(90)+t2*.35,0,a+R(90)),w,F))
        P.append(tor(1.0,.012,(0,0,-.045),mat('#8E0F0B',.5)))
        P.append(mesh([(.99,-.085,.13),(.99,.085,.13),(1.012,0,-.015),(1.05,-.085,.13),(1.05,.085,.13),(1.06,0,-.015)],[(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(2,5,3,0)],w,.0,False))
        group(P,rot=(0,0,R(-90-25))); return (R(78),0,R(0)),1
    if n=='trio':
        for x,y,s0,r in((-2.08,-.35,.52,20),(-.78,-.1,.78,-15),(1.22,.1,1.18,40)): group(tomato(),(x,y,s0*.80),s0,(R(4),R(-5),R(r)))
        return (R(76),0,0),1
    if n=='clock':
        red=mat(RED,.2,0,.8); st=mat('#E7EAEE',.18,.9); f=(R(90),0,0)
        cyl(1.25,.62,(0,0,0),red,.12,f); cyl(1.08,.04,(0,-.315,0),WH(),.01,f)
        for i in range(12):
            a=i*math.pi/6; box((.07 if i%3 else .10,.03,.13 if i%3 else .22),(.90*math.sin(a),-.345,.90*math.cos(a)),K(),.0,(0,a,0))
        box((.11,.05,.66),(-.21*math.sin(R(50))*1.2,-.37,.26),K(),.02,(0,R(-42),0)); box((.08,.05,.86),(.36,-.40,.12),mat(RED,.3),.02,(0,R(72),0)); cyl(.11,.1,(0,-.40,0),K(),.02,f)
        for q in(-1,1):
            o=sph((.50,.50,.36),(q*.82,0,1.24),st,(0,R(q*34),0)); b=bmesh.new(); b.from_mesh(o.data); bmesh.ops.delete(b,geom=[v for v in b.verts if v.co.z<-.0],context='VERTS'); b.to_mesh(o.data); b.free(); x=o.modifiers.new('s','SOLIDIFY'); x.thickness=.05
            tube([(q*.62,0,1.0),(q*.76,0,1.22)],.06,st); tube([(q*.72,0,-1.0),(q*.98,0,-1.42)],.11,red); sph((.13,.13,.13),(q*.99,0,-1.44),K())
        tube([(-.32,0,1.36),(-.26,0,1.82),(0,0,1.95),(.26,0,1.82),(.32,0,1.36)],.055,st); cyl(.045,.42,(0,0,1.40),st,.01); cyl(.13,.16,(0,0,1.60),st,.04,(0,R(90),0))
        return (R(82),0,R(-20)),1
    if n=='hourglass':
        red=mat(RED,.2,0,.8); g=bpy.data.materials.new('g'); g.use_nodes=True; b=g.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.86,.95,1,1); b.inputs['Roughness'].default_value=.02; b.inputs['Transmission Weight'].default_value=1; b.inputs['IOR'].default_value=1.12
        for q in(-1,1): cyl(.98,.24,(0,0,q*1.62),red,.08); cyl(.84,.10,(0,0,q*1.47),mat('#FFC93A',.25,0,.6),.03)
        rad=lambda z:.075+.70*(math.sin(min(1,abs(z)/1.25)*math.pi/2)**1.7)
        o=lathe([(rad(z/40*1.42),z/40*1.42) for z in range(-40,41)],g,fn=None); 
        s0=mat('#FF9A2E',.7,0,0); lathe([(rad(z)*.90,z) for z in [i*.05 for i in range(1,15)]],s0)
        lathe([(rad(-1.40)*.90*q0,z) for q0,z in((1,-1.40),(1,-1.15),(.82,-.98),(.5,-.80),(.2,-.66),(.02,-.60))],s0); cyl(.022,.72,(0,0,-.3),s0,0)
        for i in range(3): a=i*2*math.pi/3+R(30); cyl(.06,3.1,(.88*math.cos(a),.88*math.sin(a),0),red,.01)
        return (R(80),R(14),0),1
    if n=='bubble':
        w=mat('#FFFFFF',.25,0,.6); box((3.1,.62,2.1),(0,0,0),w,.30); extr([(-1.0,0,-.8),(-.15,0,-.8),(-1.15,0,-1.65)],.5,w,(0,0,0),.10)
        star(.74,(.10,-.36,.02),mat(RED,.2,0,.8),.30); star(.36,(.92,-.36,.52),mat('#FFC93A',.2,0,.8),.24); star(.30,(-.82,-.36,-.42),mat('#FF7A45',.2,0,.8),.22)
        return (R(80),0,R(-20)),1
    if n=='flame':
        def fl(k,dx=0,dz=0):
            p=[(0,-1.5),(.78,-1.32),(1.16,-.66),(1.02,.12),(.66,.62),(.52,.30),(.36,.98),(-.06,1.72),(-.14,1.02),(-.52,.52),(-.98,-.02),(-1.14,-.66),(-.80,-1.30)]; o=[]
            for i in range(len(p)):
                a,b,c,e=[p[(i+j)%len(p)] for j in(-1,0,1,2)]
                for u in [j/8 for j in range(8)]: o.append(tuple(.5*(2*b[q]+(c[q]-a[q])*u+(2*a[q]-5*b[q]+4*c[q]-e[q])*u*u+(-a[q]+3*b[q]-3*c[q]+e[q])*u**3) for q in(0,1)))
            return [(x*k+dx,0,z*k+dz) for x,z in o]
        extr(fl(1),.66,mat('#F2401B',.18,0,.9),bev=.24); extr(fl(.66,0,-.42),.80,mat('#FF9A2E',.2,0,.8),bev=.18); extr(fl(.36,0,-.84),.94,mat('#FFD84A',.2,0,.8),bev=.12)
        return (R(84),0,R(-24)),1
    if n=='mug':
        red=mat(RED,.18,0,.9); o=lathe([(.74,-1.0),(.84,-.96),(.90,-.85),(.94,.9),(.93,.96),(.87,.98),(.83,.92),(.81,.6)],red); cyl(.82,.05,(0,0,.62),mat('#4A2511',.12,0,.8),0)
        tube([(.88,0,.55),(1.32,0,.58),(1.58,0,.1),(1.36,0,-.42),(.88,0,-.48)],.125,red); w=mat('#FFFFFF',.35)
        for x,y,h in((-.34,.1,1.0),(.08,-.1,1.35),(.44,.12,.95)): tube([(x,y,1.12),(x+.16,y,1.12+h*.33),(x-.10,y,1.12+h*.66),(x+.08,y,1.12+h)],.065,w)
        group(tomato(mat('#FFFFFF',.4)),(-.20,-.97,-.05),.30,(R(90),0,0)) if False else None
        return (R(72),0,R(-24)),1
    if n=='lemon':
        y=mat('#FFD21F',.34,0,.45); prof=[]
        for i in range(1,80): t=math.pi*i/80; z=-math.cos(t); prof.append((.80*math.sin(t)**.92+.0,1.02*z+.20*math.copysign(max(0,abs(z)-.93)/.07,z)))
        o=lathe(prof,y); tx=bpy.data.textures.new('n','CLOUDS'); tx.noise_scale=.07; x=o.modifiers.new('d','DISPLACE'); x.texture=tx; x.strength=.022
        g=mat(GRN,.4,0,.3); tube([(0,0,1.16),(.03,0,1.32)],.06,g); v=[];f=[]
        for i in range(17):
            t=i/16; w=.30*math.sin(math.pi*t)**.8+.002
            for q in(-1,0,1): v.append((.05+1.05*t,q*w,1.28+.42*math.sin(t*2.2)-(.0 if q else .05)))
        for i in range(16):
            for q in(0,1): p=i*3+q; f.append((p,p+1,p+4,p+3))
        l=mesh(v,f,g,0); l.modifiers.new('s','SOLIDIFY').thickness=.035; u=l.modifiers.new('u','SUBSURF'); u.levels=u.render_levels=2
        return (R(74),R(24),R(10)),1
    if n=='carrot':
        c=mat('#FF7A1A',.32,0,.5); prof=[(.03,-1.9)]
        for i in range(1,70): t=i/70; prof.append((.05+.58*t**.72-(.022 if i%9==0 else 0),-1.9+2.7*t))
        prof+=[(.60,.88),(.48,.97),(.25,1.0),(.05,.95)]; lathe(prof,c); g=mat(GRN,.42,0,.3)
        for k in range(7):
            a=k*2*math.pi/7; b=.55 if k else .05; h=1.25+.25*math.sin(k*2.1); tube([(.10*math.cos(a),.10*math.sin(a),.92),(.22*b*math.cos(a)*1.6,.22*b*math.sin(a)*1.6,1.45),(.85*b*math.cos(a),.85*b*math.sin(a),.92+h)],.085,g); sph((.17,.17,.24),(.85*b*math.cos(a),.85*b*math.sin(a),.92+h),g)
        return (R(80),R(26),0),1
    if n=='eggplant':
        p0=mat('#4B1D78',.10,0,1); prof=[]
        for i in range(1,80): t=i/80; z=-1.5+3.0*t; prof.append(((.92*math.sin(math.pi*min(1,t*.955+.02))**.62)*(1-.42*t**1.6),z))
        bend=lambda x,y,z:(x+.20*((z+1.5)/3)**2*1.6,y,z); lathe(prof,p0,fn=bend); top=1.5
        sf=lambda r:1.50-.95*min(r,1)**1.7; g=calyx(GRN,6,.62,surf=sf); group(g,(.32,0,0),.95,(0,R(8),0))
        return (R(78),R(22),0),1
s=bpy.context.scene
for n in names:
    bpy.ops.wm.read_factory_settings(use_empty=True); s=bpy.context.scene
    s.render.engine='CYCLES'; pr=bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type='METAL'; pr.get_devices(); [setattr(d,'use',True) for d in pr.devices]; s.cycles.device='GPU'
    s.cycles.samples=SPP; s.cycles.use_denoising=True; s.render.film_transparent=True; s.render.resolution_x=s.render.resolution_y=RES; s.view_settings.view_transform='Standard'; s.view_settings.exposure=.38
    w=bpy.data.worlds.new('w'); s.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.9,.94,1,1); w.node_tree.nodes['Background'].inputs[1].default_value=.55
    (rx,ry,rz),z=build(n)
    e=bpy.data.objects.new('e',None); bpy.context.collection.objects.link(e)
    for o in list(s.objects):
        if o is not e and o.parent is None: o.parent=e
    e.rotation_euler=(0,ry,rz); bpy.context.view_layer.update()
    dg=bpy.context.evaluated_depsgraph_get(); P=[]
    for o in s.objects:
        if o.type in('MESH','CURVE','FONT'):
            ev=o.evaluated_get(dg); me=ev.to_mesh(); P+=[ev.matrix_world@v.co for v in me.vertices]; ev.to_mesh_clear()
    d=Vector((0,-math.sin(rx),math.cos(rx))); cam=bpy.data.objects.new('cam',bpy.data.cameras.new('cam')); bpy.context.collection.objects.link(cam); s.camera=cam
    cam.rotation_euler=(rx,0,0); M=cam.rotation_euler.to_matrix(); rt=M@Vector((1,0,0)); up=M@Vector((0,1,0))
    xs=[p.dot(rt) for p in P]; ys=[p.dot(up) for p in P]; ds=[p.dot(d) for p in P]; size=max(max(xs)-min(xs),max(ys)-min(ys))*1.06
    ctr=rt*((max(xs)+min(xs))/2)+up*((max(ys)+min(ys))/2)+d*((max(ds)+min(ds))/2)
    cam.data.lens=85; dist=size*85/36*1.05; cam.location=ctr+d*dist
    def area(loc,pw,sz,col):
        l=bpy.data.lights.new('l','AREA'); l.energy=pw*size*size; l.size=sz*size; l.color=col; o=bpy.data.objects.new('l',l); bpy.context.collection.objects.link(o); o.location=ctr+Vector(loc)*size; o.rotation_euler=(ctr-o.location).to_track_quat('-Z','Y').to_euler()
    area((-1.1,-1.2,1.5),24,.9,(1,.97,.92)); area((1.5,-.8,.5),9,1.2,(.9,.95,1)); area((.4,1.4,1.2),16,.8,(1,1,1))
    s.render.filepath=f'{OUT}/{n}.png'; s.render.image_settings.color_mode='RGBA'; bpy.ops.render.render(write_still=True)
