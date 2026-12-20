"""Closed, skinned scalp and guide-shaped clumps for the game athletes.

The scalp is sampled from the unposed head mesh. Clumps use overlapping solid
geometry instead of translucent cards so close-up silhouettes and shadows
work without alpha sorting. Coordinates are Blender metres, facing -Y.
"""
from math import cos, sin, pi, exp, tau
from random import Random


# Crown depth, sweep in radians, flyaway height, fringe extension, tint.
STYLE = {
    'yellowhair': (.013, .53, .012, .009, '302429'),
    'striker':    (.018,-.72, .019, .004, '30232a'),
    'heavy':      (.007, .18, .004, .003, '241e24'),
    'black':      (.004,-.12, .002, .001, '201d24'),
    'gold':       (.012,-.32, .008, .016, '30242a'),
    'green':      (.012, .09, .007, .011, '27222b'),
    'coachgold':  (.007, .48, .004, .001, '504748'),
    'coachblack': (.009,-.45, .005, .001, '302c34'),
}


def smooth(t):
    t = min(1., max(0., t))
    return t*t*(3-2*t)


def add_hair(name, verts, faces, colors, weights, bones, head_range):
    if name in ('yellow', 'red'):
        return
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    depth, sweep, lift, fringe, tint = STYLE[name]
    long = name == 'green'
    rgb = [(c/255.)**2.2 for c in bytes.fromhex(tint)]
    rng = Random('cup-hair-' + name)
    points = [verts[i] for i in head_range]
    top = max(p[2] for p in points)
    # Place the origin inside the cranium. The forehead and occipital extent
    # at brow height determine its centre, independent of the nose and neck.
    brow = [p for p in points if top-.086 < p[2] < top-.045]
    if not brow:
        raise ValueError('No brow vertices in the supplied head range')
    y0 = (max(p[1] for p in brow)+min(p[1] for p in brow))*.5
    center = Vector((0., y0, top-.100))
    bones['hair_flow'] = ('head', 0., y0+.022, top-(.144 if long else .094))
    start = head_range.start
    polygons = [tuple(j-start for j in f) for f in faces if all(j in head_range for j in f)]
    skull = BVHTree.FromPolygons(points, polygons)

    def emit(pos, tone, motion=0.):
        motion = min(.985, max(0., motion))
        verts.append(tuple(pos))
        colors.append(tuple(v*tone for v in rgb)+(1.,))
        weights.append({'head':1.-motion,'hair_flow':motion} if motion else {'head':1.})
        return len(verts)-1

    def edge(a):
        # Smooth hairline, short temple points and a low rear hairline.
        c = cos(a)
        limit = 1.06 + .48*smooth((.85-c)/.65) + .68*smooth((.05-c)/.68)
        limit += .29*exp(-((c-.28)/.102)**2)
        limit += .023*cos(11*a+.67)+.012*sin(23*a)
        if name.startswith('coach'):
            limit -= .19*max(0., c)
        if name in ('green','gold'):
            limit -= .11*exp(-(sin(a)*4)**2)*max(0., c)
        return limit

    def point(a, fraction):
        phi = edge(a)*fraction
        # The lateral radius is smaller than front/back depth. Cast from
        # inside the scalp so disconnected ears cannot bulge the crown.
        ray = Vector((.82*sin(a)*sin(phi),-cos(a)*sin(phi),cos(phi))).normalized()
        hit = skull.ray_cast(center, ray, .19)[0]
        if hit is None:
            hit = center+Vector((.079*sin(a)*sin(phi),-.097*cos(a)*sin(phi),.100*cos(phi)))
        crown = smooth(1.-phi/1.58)
        radius = .003+depth*(.19+.81*crown)
        radius += .00085*sin(25*(a-sweep*fraction))*sin(phi)
        return hit+ray*radius,ray

    # Continuous sealed underlayer with a rolled edge inside the skull.
    count = 96
    cap_top = emit(point(0.,0.)[0],.65)
    for j in range(1,27):
        u = min(1.,j/25)
        base = len(verts)
        for i in range(count):
            a = tau*i/count
            surface,normal = point(a,u)
            if j==26:
                surface -= normal*.013
            emit(surface,.62+.095*sin(33*(a-sweep*u))*u)
        for i in range(count):
            k,n = base+i,base+(i+1)%count
            if j==1:
                faces.append((cap_top,k,n))
            else:
                faces.append((k-count,k,n,n-count))
    inner = emit(center,.32)
    for i in range(count):
        faces.append((inner,base+(i+1)%count,base+i))

    def clump(path, width, thickness, shade, free, sections=8):
        # Parallel tangent frames make each elliptical cross section lie
        # flat on the curved scalp even as the direction changes at the ear.
        arc = len(path)-1
        for j,(pos,normal) in enumerate(path):
            t = j/arc
            tangent = (path[min(j+1,arc)][0]-path[max(j-1,0)][0]).normalized()
            across = normal.cross(tangent).normalized()
            if across.length < .1:
                across = tangent.orthogonal().normalized()
            up = tangent.cross(across).normalized()
            scale = (.10+.90*sin(pi*t)**.55)*(1.-.78*smooth((t-.63)/.37))
            start_ring = len(verts)
            for k in range(sections):
                a = tau*k/sections
                displacement = (across*(width*cos(a))+up*(thickness*sin(a)))*scale
                sheen = exp(-((t-.47-.08*cos(a))/.18)**2)
                tone = shade*(.85+.27*sin(a)+.34*sheen+.10*cos(a*3))
                emit(pos+displacement,tone,free*smooth((t-.16)/.84))
            if j==0:
                faces.append(tuple(reversed(range(start_ring,start_ring+sections))))
                continue
            for k in range(sections):
                here = start_ring+k
                nxt = start_ring+(k+1)%sections
                faces.append((here-sections,nxt-sections,nxt,here))
        faces.append(tuple(range(start_ring,start_ring+sections)))

    # Three overlapping lengths prevent a regular radial fringe. The narrow
    # top tier starts across the centre to keep the crown from opening up.
    for layer,(n,root,tip) in enumerate(((17,.01,.67),(28,.25,.91),(36,.55,1.))):
        for k in range(n):
            angle = tau*(k+rng.uniform(-.29,.29)+layer*.39)/n
            front = max(0.,cos(angle))
            curl = rng.uniform(-.095,.095)
            bias = sweep + curl
            if name in ('green','gold'):
                bias += .40*sin(angle*2.1)*front
            reach = tip+rng.uniform(-.073,.015)
            extra = fringe*front*rng.uniform(.34,1.3) if layer==2 else 0
            volume = lift*rng.uniform(.55,1.15)*(.47+front*.61)*(1.-layer*.20)
            path = []
            for j in range(11):
                t=j/10
                a=angle-bias*(1.-t)+curl*sin(pi*t)
                u=root+(reach-root)*t
                pos,normal=point(a,u)
                offset = volume*sin(pi*t)+.002-.007*(1.-t)**5
                if layer==2:
                    offset += .002*t**3
                    pos.z -= extra*t**3
                else:
                    offset -= .004*t**6
                path.append((pos+normal*offset,normal))
            shade = rng.uniform(.78,1.18)
            if name.startswith('coach') and layer==2 and abs(cos(angle))<.6:
                shade *= rng.uniform(1.2,2.1)
            clump(path,rng.uniform(.009,.015),.0024+volume*.28,shade,.56 if layer==2 else .26)

    if long:
        # Broad overlap under finer wavy locks, kept clear of the eyes.
        for layer,count in enumerate((25,32)):
            for j in range(count):
                a=1.005+(tau-2.01)*(j+rng.uniform(-.13,.13))/(count-1)
                side=abs(sin(a))
                length=.156+.057*side+rng.uniform(-.028,.013)-layer*.027
                curl=rng.uniform(-.13,.13)
                edge_point,_=point(a,.84)
                path=[]
                for i in range(17):
                    t=i/16
                    if i<5:
                        pos,normal=point(a+curl*(1-i/5),.36+.48*i/5)
                        pos+=normal*(.009*layer-.005+.015*i/5)
                    else:
                        u=(i-5)/11
                        phase=a+curl*sin(tau*u)
                        normal=Vector((sin(phase),-cos(phase),0))
                        pos=edge_point.copy()
                        pos+=normal*(.012+.011*layer+.009*sin(2*pi*u+curl*13)*u)
                        pos.z-=u*length
                        pos.y+=.035*u+.017*u*u
                        pos.x+=.009*sin(phase)*sin(u*pi)
                    path.append((pos,normal))
                clump(path,.024 if not layer else .014,.011 if not layer else .006,
                      rng.uniform(.66,.89) if not layer else rng.uniform(.95,1.38),.99)
