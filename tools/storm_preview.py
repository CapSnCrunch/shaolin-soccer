"""Render the Storm replay offline with Blender 4.1 -b -t 1 -P tools/storm_preview.py."""
import bpy, math, json, random, subprocess, sys
from math import pi, sin, cos, atan2
from mathutils import Vector as V
from pathlib import Path

root=Path(__file__).resolve().parents[1]
director='--director' in sys.argv
feed=[] if director else json.loads(Path('/tmp/cup_feed.json').read_text())
frames=Path('/tmp/stormcup')
frames.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.device='CPU'
sc.cycles.samples=1
sc.cycles.use_denoising=False
sc.cycles.max_bounces=0
sc.cycles.use_light_tree=False
sc.render.threads_mode='FIXED'
sc.render.threads=1
sc.render.use_persistent_data=True
sc.render.resolution_x=896
sc.render.resolution_y=504
sc.render.resolution_percentage=100
sc.render.image_settings.file_format='PNG'
sc.render.image_settings.compression=4
sc.view_settings.view_transform='Standard'
sc.world=bpy.data.worlds.new('Twilight')
sc.world.color=(.12,.23,.38)
random.seed(310)
def mat(c,power=1,shaded=False):
    m=bpy.data.materials.new('paint')
    m.use_nodes=True
    if hasattr(m.cycles,"emission_sampling"):m.cycles.emission_sampling="NONE"
    nt=m.node_tree
    new=nt.nodes.new
    link=nt.links.new
    e=new('ShaderNodeEmission')
    if c:e.inputs[0].default_value=tuple((u/255)**2.2 for u in bytes.fromhex(c))+(1,)
    else:
        vc=new('ShaderNodeVertexColor')
        vc.layer_name='Color'
        link(vc.outputs[0],e.inputs[0])
    e.inputs[1].default_value=power
    if shaded:
        norm=new('ShaderNodeNewGeometry')
        dot=new('ShaderNodeVectorMath')
        dot.operation='DOT_PRODUCT'
        dot.inputs[1].default_value=(.55,-.38,.75)
        link(norm.outputs['Normal'],dot.inputs[0])
        gain=new('ShaderNodeMath')
        gain.operation='MULTIPLY_ADD'
        gain.inputs[1].default_value=.62
        gain.inputs[2].default_value=.83
        link(dot.outputs[1],gain.inputs[0])
        link(gain.outputs[0],e.inputs[1])
    link(e.outputs[0],nt.nodes.get('Material Output').inputs[0])
    return m
white=mat('fdf5d9')
black=mat('0e1b2d')
sea=mat('175777')
gold=mat('ffae38')
grass=[mat('177661'),mat('1b8068')]
shadow=mat('0e504b')
kit=mat(None,shaded=True)
red=mat('ff4320')
flame=[mat('ff4b15',1.7),mat('ffad14',1.65),mat('fffabd',1.5)]
ice=[mat('2674ef',1.6),mat('19d7ff',1.55),mat('edffff',1.4)]
def shape(name,verts,faces,materials,indices=None):
    data=bpy.data.meshes.new(name)
    data.from_pydata(verts,[],faces)
    o=bpy.data.objects.new(name,data)
    sc.collection.objects.link(o)
    for m in materials:data.materials.append(m)
    if indices:data.polygons.foreach_set('material_index',indices)
    return o
# Batch the architecture and audience into one static mesh.
verts=[];faces=[];indices=[];palette=[]
def block(x,y,z,w,d,h,m):
    j=len(verts)
    if m not in palette:palette.append(m)
    verts.extend((x+i*w/2,y+k*d/2,z+l*h/2) for l in (-1,1) for k in (-1,1) for i in (-1,1))
    for f in [(0,1,3,2),(4,5,7,6),(0,1,5,4),(2,3,7,6),(0,2,6,4),(1,3,7,5)]:
        faces.append(tuple(j+k for k in f))
        indices.append(palette.index(m))
for k in range(23):block(0,-4.8*k,-.05,85,4.8,.1,grass[k%2])
for y in (-48,-31.5,-42.5):block(0,y,.005,66 if y==-48 else 40 if y==-31.5 else 18,.12,.01,white)
for s in [-1,1]:
    for x,y,l in [(20,39.75,16.5),(9,45.25,5.5),(33,24,48)]:block(x*s,-y,.005,.12,l,.01,white)
    block(s*4.4,-48,1.5,.13,.14,3,white)
    for j in range(11):block(s*4.4,-48-j*.2,1.5,.016,.016,3,white)
    for j in range(16):block(s*4.4,-49,j*.2,.016,2,.016,white)
block(0,-48,3,8.94,.15,.15,white)
for j in range(45):
    block(j*.2-4.4,-50,1.5,.019,.019,3,white)
    block(j*.2-4.4,-49,3,.019,2,.019,white)
for j in range(16):block(0,-50,j*.2,8.8,.019,.019,white)
seats=[mat(c) for c in ('294160','36758b','734951','577284','485b67','385373','b79362','417692')]
for side in range(4):
    def tier(x,y,z,w,d,h,m):
        if side%2:block(y*(side-2),x-30,z,d,w,h,m)
        else:block(x,y*(side-1)-30,z,w,d,h,m)
    dist=[26,37,46,37][side]
    tier(0,dist,6,116,.4,12,black)
    for lvl in range(13):
        depth=dist-4+lvl*.29
        tier(0,depth,1+lvl*.8,110,.52,.32,sea if lvl%5==0 else black)
        for i in range(150):
            tier(i*.65-48,depth-.22,1.44+lvl*.8,.47,.38,random.uniform(.45,.81),random.choice(seats))
    for i in range(26):
        tier(i*4-50,dist-5,.58,3.93,.3,1.16,sea if i%3 else gold)
        tier(i*4-50,dist-5.2,.6,2.5,.07,.12,white)
        tier(i*4-50,dist,12,.24,.28,2,black)
        for j in range(5):tier(i*4-50+j*.52-1,dist,13,.39,.32,.47,white)
shape('Arena',verts,faces,palette,indices)
def disc(r):
    return shape('Contact',[(r*cos(i*pi/12),r*.63*sin(i*pi/12),0) for i in range(24)],[tuple(range(24))],[shadow])
def player(model):
    old=set(sc.objects)
    bpy.ops.import_scene.gltf(filepath=str(root/'assets/models'/(model+'.glb')))
    rig=next(o for o in sc.objects if o not in old and o.type=='ARMATURE')
    clips={tr.name.split('_')[0]:tr.strips[0].action for tr in rig.animation_data.nla_tracks}
    rig.animation_data_clear()
    rig.rotation_mode='XYZ'
    for o in sc.objects:
        if o not in old and o.type=='MESH' and len(o.data.materials):o.data.materials[0]=kit
    return rig,clips,disc(.55)
actors={} if director else {21:player('black'),0:player('red'),20:player('black')}
if not director: print('Clips',list(actors[21][1]),flush=True)
sys.path.insert(0,str(Path(__file__).parent))
from football import football
ball=football()
for old_mat,col in enumerate(['fffbed','182032','726951']):
    ball.data.materials[old_mat]=mat(col,shaded=True)
ballshadow=disc(.24)
bpy.ops.object.camera_add()
cam=bpy.context.object
sc.camera=cam
def point(v):return V((v[0],-v[2],v[1]))
def mix(a,b,t):return a+(b-a)*t
def sample(f,idx=None):
    k=int(f)
    a,b=feed[k],feed[k+1]
    if idx is None:return point(a['ball']).lerp(point(b['ball']),f-k)
    u,v=a['players'][idx],b['players'][idx]
    return point(u).lerp(point(v),f-k),u[3],u[4],u[5],mix(u[6],v[6],f-k) if u[5]==v[5] else u[6]
def move(idx,f):
    rig,clips,sh=actors[idx]
    pos,yaw,speed,act,t=sample(f,idx)
    if idx==0 and f>925:yaw=pi
    if idx==0 and 932<=f<966:
        act='spiral'
        t=min(1,(f-932)/41)
    if act not in clips:
        act='run' if speed>1 else 'idle'
        t=(f/(20 if act=='run' else 60))%1
    rig.location=pos
    rig.rotation_euler.z=yaw
    sh.location=V((pos.x,pos.y,.02))
    action=clips[act]
    for channel in action.fcurves:
        if 'pose.bones' not in channel.data_path:continue
        attr=rig.path_resolve(channel.data_path)
        attr[channel.array_index]=channel.evaluate(t*action.frame_range[1])
    rig.update_tag()
# Helical trails and wind ribbons built in world space.
def ribbon():
    verts=[(0,0,0)]*82
    faces=[(i,i+1,i+3,i+2) for i in range(0,80,2)]
    return shape('Plume',verts,faces,[white])
tails=[ribbon() for _ in range(12)]
def effects(f,p):
    for k,o in enumerate(tails):
        o.hide_render=f<888
        if o.hide_render:continue
        cool=f>=933.5
        o.data.materials[0]=(ice if cool else flame)[k%3]
        arr=[]
        for n in range(41):
            t=n/40
            a=2*pi*k/12+f*.33+t*(7+k%4)
            ux=V((cos(a),0,sin(a)))
            if not cool and f<924:
                h=min(1,(f-888)/21)
                center=p+ux*(.16+t*(.23+.09*sin(f*.24+k)))*h+V((0,t*.27,t*.18))*h
            elif cool and f<963:
                center=V((.508,-45.53,1.13))+ux*(.55+.39*t)+V((0,.33*sin(a),.12*cos(a)))
            else:
                length=min(f-(963 if cool else 923),6.3)
                center=sample(f-t*length*(.6+.35*(k%4)/3))+ux*(.14+t*.51)
            w=(.014+.021*(k%3))*(1-t)**.8
            if f<924 or 933.5<=f<963:w*=.54
            arr.extend(center-ux*w)
            arr.extend(center+ux*w)
        o.data.vertices.foreach_set('co',arr)
        o.data.update()
def view(f,p):
    hero=sample(f,21)[0]
    if f<885:
        target=sample(f,20)[0].lerp(hero,min(1,max(0,(f-862)/10)))+V((0,0,.84))
        offset=V((-6,-4,1.9))
        lens=31
    elif f<924:
        t=(f-885)/39
        target=hero+V((0,-.26,.96))
        offset=V((-4.15*cos(t*1.04),-4.15*sin(t*1.04),.95-t*2.1))
        lens=34
    elif f<933.5:
        target=p.lerp(V((.51,-46,1.26)),.18)
        offset=V((-4,6,1.5))
        lens=30
    elif f<963:
        t=(f-933.5)/29.5
        target=V((.51,-45.75,1.04))
        offset=V((-2.9+4.6*t,4.5,.37-t*.65))
        lens=36
    else:
        target=p
        offset=V((4,4.9,1.2))
        lens=28
    cam.location=target+offset
    cam.rotation_euler=(-offset).to_track_quat('-Z','Y').to_euler()
    cam.data.lens=lens
timeline=[858+i for i in range(27)]+[885+i*.65 for i in range(60)]+[924+i*.4 for i in range(24)]+[933.6+i*.6 for i in range(49)]+[963+i*.93 for i in range(19)]
timeline[64:64]=[timeline[64]]*12
for i,f in enumerate([] if director else timeline):
    if '--sample' in sys.argv and i not in (4,52,91,135,167):continue
    for idx in actors:move(idx,f)
    p=sample(f)
    if f<883 and f>870:
        p.z+=.045*abs(sin(f*.48))
    ball.location=p
    ball.rotation_euler=(f*.31,f*.12,0)
    ballshadow.location=(p.x,p.y,.025)
    view(f,p)
    if 64<=i<94:cam.data.lens+=7*sin(pi*(i-64)/30)
    effects(f,p)
    sc.render.filepath=str(frames/f'{i:04d}.png')
    bpy.ops.render.render(write_still=True)
if not director and '--sample' not in sys.argv:
    subprocess.run(['/opt/homebrew/bin/ffmpeg','-loglevel','error','-y','-threads','1','-framerate','30','-i',str(frames/'%04d.png'),'-frames:v',str(len(timeline)),'-c:v','libx264','-threads','1','-crf','17','-pix_fmt','yuv420p','-movflags','+faststart',str(root/'previews/storm.mp4')],check=True)
