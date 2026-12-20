"""Offscreen reenactment of the Godot drills exported by skills_feed.gd."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
sys.argv.append('--director')
from storm_preview import *
from mathutils import Matrix
data=json.loads(Path('/tmp/cup-skills.json').read_text())
sc.render.threads=2
frames=Path('/tmp/cup-skills')
frames.mkdir(exist_ok=True)
timings={
 2:[(0,0),(38,80),(49,91),(55,91),(63,97),(95,117)],
 5:[(0,0),(24,30),(32,35),(39,35),(69,73),(95,120)],
 9:[(0,0),(30,39),(36,40),(55,65),(56,66),(66,69),(74,69),(95,119)],
 20:[(0,0),(42,50),(51,59),(57,59),(63,64),(85,93),(95,94)]}
lineups={2:{2:'yellow',12:'black',13:'black',14:'black'},5:{5:'heavy',12:'black',13:'black',14:'black'},9:{9:'yellow',11:'green'},20:{20:'black',0:'red'}}
def clock(keys,n):
    for (a,x),(b,y) in zip(keys,keys[1:]):
        if n<=b:return round(x+(y-x)*(n-a)/(b-a))
def point(v):return V((-side*v[0],side*v[2],v[1]))
def place(o,pose,camera=False):
    p,x,y,z=map(point,pose)
    basis=Matrix((x,y,z) if camera else (x,-z,y)).transposed()
    o.matrix_world=Matrix.Translation(p)@basis.to_4x4()
def view(target,off,lens):
    cam.location=target+V(off)
    cam.rotation_euler=(-V(off)).to_track_quat('-Z','Y').to_euler()
    cam.data.lens=lens
def draw(n):
    i=clock(timings[hero],n)
    pose,fov,pos,players,_,owner=seq[i]
    place(cam,pose,True)
    cam.data.lens=cam.data.sensor_width*504/896/(2*math.tan(math.radians(fov)/2))
    p=point(pos)
    ball.location=p
    ball.rotation_euler=(i*.24,i*.18,0)
    ballshadow.location=V((p.x,p.y,.02))
    for idx,(rig,clips,sh) in cast.items():
        transform,act,t,_=players[str(idx)]
        place(rig,transform)
        sh.location=V((rig.location.x,rig.location.y,.02))
        action=clips[act or 'idle']
        for c in action.fcurves:
            if 'pose.bones' in c.data_path:rig.path_resolve(c.data_path)[c.array_index]=c.evaluate(t*action.frame_range[1])
        rig.update_tag()
    if hero==2:
        if i<92:
            view(V((0,-18.18,1.05)),(1.6-n*.054,-3.25,.25),35+9*n/55)
        else:
            u=(n-56)/39
            view(V((0,-21.2-u*.7,1.13+u*1.65)),(7.1,7.35+u,1.75),29)
    elif hero==5:
        u=n/95
        target=point(players['5'][0][0])
        target.z=.89+max(0,target.z)*.51
        radius=8.3+2.7*sin(min(1,n/73)*pi)
        angle=-1.09+u*1.05
        view(target,(radius*cos(angle),radius*sin(angle),1.55-u*1.32),28)
    elif hero==9 and i>=66:
        view(V((-2.65,-45.7,1.2)),(-1.75+(n-56)*.083,3.35,.35),36+6*sin((n-56)*pi/40))
    elif hero==20 and i>=76:
        view(V((-2.15,-44.8,1.38)),(7.5,5.1,1.7),30+max(0,n-85)*.66)
    elif hero in (9,20) and owner==hero:
        cam.data.lens*=1+.18*sin(n*pi/(37 if hero==9 else 63))
    for k,o in enumerate(tails):
        catch=hero==9 and i>=66
        o.hide_render=hero==5 or (hero==9 and i<22) or (hero==20 and (i<12 or i>=94)) or (hero==2 and i>106)
        if o.hide_render:continue
        o.data.materials[0]=(ice if catch else flame)[k%3]
        arr=[]
        for j in range(41):
            u=j/40
            a=2*pi*k/12+i*.21+u*6
            axis=V((cos(a),0,sin(a)))
            if catch:
                center=p+axis*(.25+.055*(n-56)+u*.26)+V((0,.12*cos(a),0))
            elif owner>=0:
                center=p+axis*(.215+u*.08)+V((0,.08*cos(a),0))
            else:
                first={2:92,9:41,20:62}[hero]
                center=point(seq[max(first,i-round(u*8))][2])+axis*(.13+u*.31)
            w=(.009+.011*(k%3))*(1-u)**.8
            if owner<0:w*=1.7
            arr.extend(center-axis*w)
            arr.extend(center+axis*w)
        o.data.vertices.foreach_set('co',arr)
        o.data.update()
    sc.render.filepath=str(frames/f'{hero}-{n:03d}.png')
    bpy.ops.render.render(write_still=True)
for hero in ((5,2) if '--wide' in sys.argv else (2,5,9,20)):
    if '--only' in sys.argv and hero!=int(sys.argv[sys.argv.index('--only')+1]):continue
    side=-1 if hero==20 else 1
    seq=data[str(hero)]
    cast={i:player(name) for i,name in lineups[hero].items()}
    for n in range(56 if hero==2 and '--wide' in sys.argv else 0,96):draw(n)
    for rig,_,sh in cast.values():
        rig.location.x=200
        sh.location.x=200
