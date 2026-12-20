"""Landmark fit of Blender Studio CC0 adult human bases into the Cup skeleton.

Read mesh datablocks only. The untrimmed result is available to garment tools.
The game export retains only skin visible beyond the garment openings.
"""
import math
import os
from functools import lru_cache
from pathlib import Path

BUNDLE=Path(os.environ.get('CUP_HUMAN_BLEND','')).expanduser()

def smooth(v):
    v=max(0.,min(1.,v))
    return v*v*(3-2*v)

def lerp(a,b,t):
    return a+(b-a)*t

def interp(x,profile):
    for (a,y),(b,z) in zip(profile,profile[1:]):
        if x<=b:return lerp(y,z,(x-a)/(b-a))
    return profile[-1][1]

def mix(a,b,t):
    if t<=0:return {a:1.}
    if t>=1:return {b:1.}
    return {a:1.-t,b:t}

@lru_cache(maxsize=2)
def _source(female):
    import bpy
    if not BUNDLE.is_file():
        raise FileNotFoundError('Set CUP_HUMAN_BLEND to human_base_meshes_bundle.blend as described in docs/development.md')
    key='GEO-body_'+('female' if female else 'male')+'_realistic'
    with bpy.data.libraries.load(str(BUNDLE),link=False) as (_,data):
        data.objects=[key]
    obj=data.objects[0]
    if obj is None: raise ValueError(f'{key} missing from {BUNDLE}')
    mesh=obj.data
    result=([tuple(v.co) for v in mesh.vertices],[tuple(p.vertices) for p in mesh.polygons])
    bpy.data.objects.remove(obj,do_unlink=True)
    return result

def _landmarks(name):
    return (1.53444,-.12090,1.641334) if name=='red' else (1.573706,-.121822,1.684413)

def _head(name,x,y,z):
    eye,depth,crown=_landmarks(name)
    h=1.665+(z-eye)*(.129/(crown-eye) if z>eye else 1.035)
    jaw={'red':.9,'heavy':1.11,'green':1.085,'coachblack':1.058,'striker':.968}.get(name,1)
    x*=1+(jaw-1)*smooth((1.65-h)/.085)
    y+=-.088-depth
    # Character variation stays local to facial landmarks. Do not move the
    # eyelid opening relative to the fitted eyeball, or the neck pivot.
    if y<-.056:
        u=abs(x)
        def region(px,pz,rx,rz):
            return math.exp(-((u-px)/rx)**2-((h-pz)/rz)**2)
        bridge,cheek,smile,chin={
            'green':(3,-1,-2,4),'gold':(-2,2,1,-1),'heavy':(-3,6,4,0),
            'red':(-2,1,1,-2),'yellow':(2,1,0,1),'black':(1,-2,-1,2),
            'striker':(-1,2,2,1),'yellowhair':(-1,0,0,2),
            'coachblack':(3,-1,-1,1),'coachgold':(2,2,2,0)
        }[name]
        y-=.001*(bridge*region(0,1.633,.012,.018)+cheek*region(.042,1.631,.024,.023)+chin*region(.0,1.566,.023,.015))
        h+=.001*smile*region(.021,1.593,.013,.015)
    return x,y,h

@lru_cache(maxsize=10)
def fitted_body(name):
    female=name=='red'
    points,faces=_source(female)
    eye,_,_=_landmarks(name)
    width=.89 if female else 1.045 if name in ('yellow','yellowhair','heavy','striker') else 1.04
    verts=[];weights=[]
    for x,y,z in points:
        s=1 if x>=0 else -1
        side=str(s)
        r=abs(x)
        # Rotate each A-pose arm around its shoulder into the neutral hanging
        # pose. Interpolate the wrist and elbow offsets independently.
        arm=r>(.154 if female else .183)+max(0,1.12-z)*.19 and .65<z<1.33
        if arm:
            ref=z+(.035 if female else 0)
            center=interp(ref,[(.65,.442),(.775,.419),(.875,.38),(1.075,.301),(1.205,.236),(1.32,.184)])
            if female:center-=.026
            offset=r-center
            depth=interp(ref,[(.67,-.132),(.79,-.110),(.87,-.085),(.95,-.029),(1.1,.004),(1.32,.009)])
            if female:depth+=.024
            x=s*(.205*width+offset*.9)
            y=(y-depth)*.85
            h=1.133+(ref-1.067)*1.09-offset*.38
            # Preserve the proportions of each finger when the palm drops.
            h+=.13*min(0,y)
            w=mix('fore'+side,'upper'+side,smooth((h-1.082)/.11))
        elif z<.79:
            h=interp(z,[(0,.035),(.45 if female else .466,.493),(.79,.914)])
            axis=interp(z,[(0,.165),(.44,.134),(.79,.098)])-(.022 if female else 0)
            x=s*(.102+(r-axis)*.973)
            y-=interp(z,[(0,.065),(.335,.04),(.47,.006),(.69,-.017),(.79,-.008)])
            w=mix('shin'+side,'thigh'+side,smooth((h-.433)/.122)) if h>.2 else mix('foot'+side,'shin'+side,smooth((h-.092)/.06))
        else:
            high=eye-.135
            h=interp(z,[(.79,.914),(.96,1.062),(1.24-.032*female,1.34),(high,1.525)])
            yshift=interp(z,[(.79,.008),(1.04,.044),(1.28,.021),(high,.018)])
            if z>high-.033:
                nx,ny,nh=_head(name,x,y,z)
                f=smooth((z-high+.033)/.05)
                x,y,h=lerp(x,nx,f),lerp(y+yshift,ny,f),lerp(h,nh,f)
            else:y+=yshift
            if h>1.46:w=mix('chest','head',smooth((h-1.477)/.07))
            elif h<.964:w=mix('thigh'+side,'root',smooth((h-.86)/.104))
            else:w=mix('root','chest',smooth((h-1.)/.18))
        verts.append((x,y,h))
        weights.append(w)
    return verts,faces,weights

def add_body(name,skin,verts,faces,colors,weights):
    body,polys,groups=fitted_body(name)
    tint=tuple((x/255)**2.2 for x in bytes.fromhex(skin))
    def flesh(x,y,z):
        if z<1.438:return tint+(1.,)
        if y>-.048:
            # Low-contrast color across the scalp, ears and neck.
            shade=.90+.10*smooth((z-1.48)/.125)
            return tuple(v*shade for v in tint)+(1.,)
        u=abs(x)
        def spot(px,pz,rx,rz):
            return math.exp(-((u-px)/rx)**2-((z-pz)/rz)**2)
        scarlet=spot(.042,1.639,.023,.017)
        mouth=1.594 if name=='red' else 1.591
        lips=spot(.003,mouth,.021,.011)
        seam=spot(.008,mouth,.019,.002)
        shadow=1-.26*spot(.032,1.667,.021,.009)-.16*spot(.0,1.615,.014,.006)
        shadow-=.56*seam+.48*spot(.009,1.621,.005,.003)
        shadow-=.18*spot(.008,mouth-.014,.016,.004)
        shadow+=.10*spot(.036,1.647,.023,.005)
        if name in ('green','coachblack','coachgold','yellow'):
            shadow*=1-.27*smooth((1.614-z)/.041)*(1-.9*lips)
        return tuple(a*shadow*(1+scarlet*(.064 if k==0 else -.14))*(1-lips*(.095 if k==0 else .51)) for k,a in enumerate(tint))+(1.,)
    def keep(test):
        start=len(verts)
        ids={}
        for i,(x,y,z) in enumerate(body):
            if not test(x,y,z,groups[i]):continue
            ids[i]=len(verts)
            verts.append((x,y,z))
            weights.append(groups[i])
            colors.append(flesh(x,y,z))
        for poly in polys:
            if all(i in ids for i in poly):faces.append(tuple(ids[i] for i in poly))
        return range(start,len(verts))
    head=keep(lambda x,y,z,w:z>1.438 and abs(x)<.102)
    # Long sleeves terminate at the wrist. Leave only a narrow overlap so
    # skin can't poke through the compression fabric as the elbow bends.
    if name not in ('green','gold'):
        cuff=.932 if name.startswith('coach') else .905 if name in ('red','black') else 1.235
        keep(lambda x,y,z,w:.65<z<cuff and any(b.startswith(('fore','upper')) for b in w))
    if name in ('yellow','yellowhair','striker','heavy','black','gold'):
        keep(lambda x,y,z,w:.38<z<.69 and any(b.startswith(('thigh','shin')) for b in w))
    def oval(x,y,z,w,d,h,color):
        base=len(verts)
        rgb=tuple((c/255)**2.2 for c in bytes.fromhex(color))
        for j in range(13):
            a=.01+(math.pi-.02)*j/12
            for k in range(24):
                b=math.tau*k/24
                verts.append((x+w*math.cos(b)*math.sin(a),y+d*math.sin(b)*math.sin(a),z-h*math.cos(a)))
                weights.append({'head':1.})
                colors.append(rgb+(1.,))
                if j:
                    i=base+24*(j-1)+k
                    u=base+24*(j-1)+(k+1)%24
                    faces.append((i,u,u+24,i+24))
    from mathutils.bvhtree import BVHTree
    topology=[tuple(i-head.start for i in p) for p in faces if all(i in head for i in p)]
    bvh=BVHTree.FromPolygons([verts[j] for j in head],topology)
    def depth(x,z):
        hit=bvh.ray_cast((x,-.3,z),(0,1,0),.29)[0]
        return hit.y if hit is not None else -.1
    for s in (-1,1):
        angle={'green':.010,'black':.009,'gold':.005,'striker':.006,'coachblack':.005,'heavy':-.001}.get(name,.002)
        brow='473834' if name=='coachgold' else '291c1a'
        for j in range(31):
            t=j/30
            xx=s*(.011+.048*t)
            zz=1.682+angle*(t-.5)+.006*math.sin(math.pi*t)
            size=(.006 if name=='red' else .0085)*(1-.7*t)*(.56+.44*math.sin(math.pi*t)**.45)
            for k in range(3):
                z=zz+(k*.5-.5)*size
                verts.append((xx,depth(xx,z)-(.0016 if k==1 else .0008),z))
                colors.append(tuple((v/255)**2.2 for v in bytes.fromhex(brow))+(1.,))
                weights.append({'head':1.})
                if j and k:
                    idx=len(verts)-1
                    face=(idx-4,idx-1,idx,idx-3)
                    faces.append(face if s==1 else face[::-1])
        x=.0329*s
        oval(x,-.088,1.665,.0123,.0124,.0125,'e8d8c8')
        oval(x,-.0997,1.665,.0057,.0016,.0057,'533626')
        oval(x,-.1008,1.665,.0034,.0008,.0034,'1e1412')
        oval(x-.0018,-.1016,1.666,.001,.00055,.001,'ffffff')
    return head
