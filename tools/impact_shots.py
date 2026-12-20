"""Render the three staged impact_feed.gd match sequences offline."""
import sys,struct,numpy as np
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
sys.argv.append('--director')
from storm_preview import *
sc.render.threads=2
frames=Path('/tmp/cup-impact')
plays=json.loads((frames/'plays.json').read_text())
stream=(frames/'mesh.bin').open('rb')
def read(dtype,n):
    size=struct.unpack('<I',stream.read(4))[0]
    return np.frombuffer(stream.read(size),dtype=dtype).reshape(-1,n)
def point(v):return V((-v[0],v[2],v[1]))
def view(target,offset,lens):
    cam.location=target+V(offset)
    cam.rotation_euler=(-V(offset)).to_track_quat('-Z','Y').to_euler()
    cam.data.lens=lens
class Player:
    def __init__(self,key):
        self.key=key
        p=read('<f4',3)
        self.col=read('<f4',4)
        faces=read('<i4',3)
        bones=read('<i4',4)
        weights=read('<f4',4)
        self.o=shape('Player'+key,p.tolist(),faces[:,::-1].tolist(),[kit])
        mesh=self.o.data
        mesh.polygons.foreach_set('use_smooth',np.ones(len(faces),dtype=bool))
        self.attr=mesh.color_attributes.new(name='Color',type='FLOAT_COLOR',domain='POINT')
        self.attr.data.foreach_set('color',self.col.copy().ravel())
        self.sh=disc(.53)
        self.groups=[]
        ph=np.c_[p,np.ones(len(p),dtype=np.float32)]
        for k in range(bones.max()+1):
            ii,slot=np.nonzero((bones==k)&(weights>0))
            self.groups.append((ii,ph[ii]*weights[ii,slot,None]))
        self.rest=p
    def draw(self,row):
        self.o.hide_render=self.sh.hide_render=self.key not in row
        if self.o.hide_render:return
        a=row[self.key]
        q=point(a['pos'])
        self.sh.location=(q.x,q.y,.019)
        pts=np.zeros_like(self.rest)
        for (ii,weighted),m in zip(self.groups,np.asarray(a['bones'],np.float32)):
            pts[ii]+=weighted@m
        pts[:,0]*=-1
        self.o.data.vertices.foreach_set('co',np.ascontiguousarray(pts[:,[0,2,1]]).ravel())
        if self.key=='11':
            c=self.col.copy()
            x,y,z=self.rest.T
            edge=abs(x)+.12*abs(y-1.29)+.02*np.sin(73*x+13*z)+.013*np.sin(191*x+22*y)
            mask=(edge<min(.48,a['tear']*1.36))&(y>1.01)&(y<1.51)
            shade=1-.18*np.exp(-((y-1.31)*52)**2)-.11*np.exp(-(x*43)**2)
            c[mask,:3]=shade[mask,None]*np.array([.51,.255,.15])
            self.attr.data.foreach_set('color',c.ravel())
        self.o.data.update()
cast=[Player(i) for i in ('10','11','13')]
debris=[]
for k in range(75):
    o=shape('Fragments',[(-.5,0,0),(.5,0,0),(.3,.16,.58),(.45,0,1),(-.36,0,.8),(-.53,.13,.4)],[(0,1,2,5),(5,2,3,4)],[white])
    debris.append((o,random.uniform(-1,1),random.random(),random.random()))
earth=[mat('693f28'),mat('a88150'),mat('529252')]
cloth=[mat('098059'),mat('116044'),white]
timings={'slide':[(0,0),(24,12),(28,12),(77,51),(95,69)],'wall':[(0,33),(13,58),(26,70),(30,70),(70,118),(95,150)],'keeper':[(0,33),(13,58),(36,78),(40,78),(76,110),(95,141)]}
def draw(case,n):
    i=round(np.interp(n,*zip(*timings[case])))
    row=plays[case][i]
    for actor in cast:actor.draw(row)
    p=point(row['ball'])
    ball.location=p
    ball.rotation_euler=(i*.21,i*.16,0)
    ballshadow.location=(p.x,p.y,.02)
    a=point(row['10']['pos'])
    b=point(row.get('13',row.get('11'))['pos'])
    if case=='slide':
        view(V((0,(a.y+b.y)/2,.95-max(0,min(.27,(n-30)*.01)))),(6.6-min(n,24)*.1,1.6-n*.039,.48),32)
    elif n<18:
        view(a+V((0,-1,.95)),(-3.5,3.15-n*.12,.53),32)
    elif case=='wall':
        view(V((b.x,b.y+max(0,26-n)*.27,.84+b.z*.55)),(4.9,max(-1.4,(n-46)*.08),.75),32)
    else:
        view(b+V((0,0,1.07)),(-2.9+n*.012,4.4-min(n-18,22)*.075+max(0,n-52)*.017,.17),35)
    for k,(o,x,y,z) in enumerate(debris):
        cloth_hit=case=='keeper'
        board=case=='wall' and k<36
        t=(i-(78 if cloth_hit else 118 if board else 12 if case=='slide' else 70)-y*(14 if cloth_hit else 1 if board else 24))/60
        o.hide_render=t<0 or t>1.1
        if o.hide_render:continue
        if cloth_hit:
            origin=b+V((x*.26,.16,1.27))
            vel=V((x*3,.8*z,1+z*3))
            o.scale=(.037+y*.07, .12,.06+z*.23)
            palette=cloth
        elif board:
            origin=V((-10+x,-50.5,.62))
            vel=V((x*4,z*2,1+y*5))
            o.scale=(.15,.14,.14+z*.33)
            palette=[sea,gold,white]
        else:
            origin=V((x*.25,-24+y*3,.08)) if case=='slide' else V((-10+x*.25,-28-y*13,.08))
            vel=V((x*2,2*z,1+z*3))
            o.scale=(.04,.05,.065)
            palette=earth
        q=origin+vel*t
        q.z=max(.055,q.z-5*t*t)
        o.location=q
        o.rotation_euler=(x+t*11,y*8+t*6,z*7+t*10) if q.z>.06 else (pi/2,0,z*8)
        o.data.materials[0]=palette[k%3]
    for k,o in enumerate(tails):
        o.hide_render=not(case=='keeper' and 78<=i<107)
        if not o.hide_render:
            o.data.materials[0]=ice[k%3]
            for j,v in enumerate(o.data.vertices):
                angle=pi*(k+(j//2)*.021)/6
                r=.23+(i-78)*.12+(j%2)*.033
                v.co=(r*cos(angle),-45.66,.91+r*sin(angle)*.68)
            o.data.update()
    sc.render.filepath=str(frames/f'{case}-{n:03d}.png')
    bpy.ops.render.render(write_still=True)
for case in timings:
    for n in ([10,30,51,79] if '--sample' in sys.argv else range(96)):
        draw(case,n)
