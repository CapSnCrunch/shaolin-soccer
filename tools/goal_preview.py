"""Render a camera_feed.gd replay with the same stadium as storm_preview.py."""
import sys, json
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
sys.argv.append('--director')
from storm_preview import *
from mathutils import Matrix
frames=Path('/tmp/cupgoal')
frames.mkdir(exist_ok=True)
data=json.loads(Path('/tmp/cup-camera.json').read_text())
actors={10:player('striker'),11:player('green'),18:player('black'),14:player('black')}
def point(v):return V((-v[0],v[2],v[1]))
def place(o,pose,camera=False):
    p,x,y,z=map(point,pose)
    basis=Matrix((x,y,z) if camera else (x,-z,y)).transposed()
    o.matrix_world=Matrix.Translation(p)@basis.to_4x4()
def draw(i):
    pose,fov,pos,players,_,owner=data[i]
    place(cam,pose,True)
    cam.data.lens=cam.data.sensor_width*504/896/(2*math.tan(math.radians(fov)/2))
    p=point(pos)
    ball.location=p
    ball.rotation_euler=(i*.29,i*.15,0)
    ballshadow.location=V((p.x,p.y,.02))
    for idx,(rig,clips,sh) in actors.items():
        transform,act,t=players[idx]
        place(rig,transform)
        sh.location=V((rig.location.x,rig.location.y,.02))
        action=clips[act]
        for c in action.fcurves:
            if 'pose.bones' in c.data_path:rig.path_resolve(c.data_path)[c.array_index]=c.evaluate(t*action.frame_range[1])
        rig.update_tag()
    for k,o in enumerate(tails):
        o.hide_render=i<77 or i>=116
        if o.hide_render:continue
        o.data.materials[0]=flame[k%3]
        arr=[]
        for n in range(41):
            t=n/40
            a=2*pi*k/12+i*.41+t*5
            axis=V((cos(a),0,sin(a)))
            center=point(data[i-round(t*min(6,i-77))][2])+axis*(.17+t*.39)
            w=(.022+.025*(k%3))*(1-t)**.8
            arr.extend(center-axis*w)
            arr.extend(center+axis*w)
        o.data.vertices.foreach_set('co',arr)
        o.data.update()
    sc.render.filepath=str(frames/f'{i:04d}.png')
    bpy.ops.render.render(write_still=True)
for i in range(40,len(data)):
    if '--sample' not in sys.argv or i in [51,64,88,110,123]:draw(i)
