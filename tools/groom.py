"""Layered, head-fitted hair for the soccer rigs. All distances in metres."""
from math import cos, sin, pi, tau, exp
from random import Random
from mathutils import Vector
from mathutils.bvhtree import BVHTree

# Crown volume, direction of comb, fringe length, base pigment and seed.
CUTS = {
    'striker':    (.022,  .72, .016, '30231f', 10),
    'yellowhair': (.016, -.60, .032, '302322',  2),
    'heavy':      (.005,  .16, .009, '30231d',  6),
    'black':      (.009, -.24, .005, '1e1c21',  9),
    'gold':       (.018,  .47, .010, '252024',  1),
    'green':      (.014,  .12, .007, '231d21', 21),
    'coachblack': (.013, -.52, .008, '28272b', 30),
    'coachgold':  (.011,  .48, .009, '403631', 31),
}


def smooth(x):
    x = min(1., max(0., x))
    return x*x*(3-2*x)


def groom(name, verts, faces, colors, weights, surface, paint):
    volume, comb, fringe, pigment, seed = CUTS[name]
    rng = Random(seed)
    long = name == 'green'
    veteran = name.startswith('coach')
    crop = name in ('black', 'heavy')
    # Project the undercoat onto the fitted head, excluding eyes and clothing.
    scalp = [f for f in faces if all(surface.get(i, (0,))[0] == 2 for i in f)]
    tree = BVHTree.FromPolygons(verts, scalp)
    center = Vector((0., 0., 1.67))
    base = paint(pigment)

    def point(p, tone, motion, u, v, tint=base):
        i = len(verts)
        verts.append(tuple(p))
        colors.append(tuple(c*tone for c in tint[:3])+(1.,))
        weights.append({'head': 1-motion, 'hair_flow': motion})
        surface[i] = (3, u, v)
        return i

    def shape(a, t):
        # Latitude follows a widow's peak, temple recesses, ear and nape.
        front = max(0., cos(a))
        back = max(0., -cos(a))
        edge = 1.40-.31*front**3+.66*back**1.7
        edge += .125*exp(-((abs(sin(a))-.88)/.075)**2)*front
        edge += .022*sin(7*a)+.012*cos(15*a)
        if name == 'black':
            edge -= .19+.11*abs(sin(a))**2
        if name == 'heavy':
            edge -= .082
        if name in ('gold', 'striker') or veteran:
            edge -= (.17 if veteran else .13)*front**2
        if long:
            edge -= .21*front**4
        theta = t*edge
        ray = Vector((.079*sin(theta)*sin(a), -.096*sin(theta)*cos(a), .117*cos(theta)))
        hit = tree.ray_cast(center, ray.normalized(), .16)[0]
        assert hit is not None, (name, a, t)
        # Keep above the skull but below the ear rim in side views.
        radius = min((hit-center).length, ray.length+.003)
        normal = Vector((ray.x/.079**2, ray.y/.096**2, ray.z/.117**2)).normalized()
        height = volume*(.72+.43*front)*(.86+.14*cos(4*a))*smooth((1.07-t)/.49)
        if name=='black':
            height *= .62+.6*front
        if name in ('striker','gold') or veteran:
            height += front**2*.011*smooth((1-t)/.28)
        if long:
            height += .019*smooth((t-.33)/.6)*(1-front**4)
        pos = center+ray.normalized()*radius + normal*(height+.0025)
        pos.x += comb*.021*sin(theta)*cos(theta)
        return pos, normal

    # Sample once. Interpolate the same surface for every layer of locks.
    count, rows = 112, 24
    grid = [[shape(tau*i/count, r/rows) for i in range(count)] for r in range(rows+1)]
    crown = point(grid[0][0][0], .44, 0., .5, 1.)
    for r in range(1, rows+1):
        start = len(verts)
        for k,(p,n) in enumerate(grid[r]):
            fade = smooth((r/rows-.82)/.18)
            point(p-n*(.001+.004*fade), .34+.33*fade, 0., k/count, 1-r/rows)
        for k in range(count):
            i, j = start+k, start+(k+1)%count
            faces.append((crown,i,j) if r==1 else (i-count,i,j,j-count))

    def sample(a,t):
        col = (a/tau%1)*count
        i = int(col)%count
        q = min(.99999,t)*rows
        j = int(q)
        def row(r, channel):
            return grid[r][i][channel].lerp(grid[r][(i+1)%count][channel], col-int(col))
        return [row(j,c).lerp(row(j+1,c),q-j) for c in (0,1)]

    # Shingled foundation locks, smaller overlapping tufts, then stray hairs.
    for layer,number,steps,across in [(0,58,17,5),(1,84,13,4),(2,34,12,3)]:
        for i in range(number):
            a = tau*(i+rng.uniform(-.35,.35))/number
            front, back = max(0.,cos(a)), max(0.,-cos(a))
            temple = abs(sin(a))**5
            curtain = smooth((.60-cos(a))/.65) if long else 0.
            length = (.008+.008*back+front**3*fringe)*rng.uniform(.57,1.27)
            if name=='striker':
                length *= 1+.35*sin(4*a+.2)
            if crop:
                length *= .5+.38*front
            if veteran:
                length *= .5
            if long:
                length += .024*abs(sin(a))*front
            length += curtain*rng.uniform(.108,.157)
            stray = layer==2
            if layer==0 and not long:
                length *= .65
            start = rng.uniform(.02,.13) if layer==0 else rng.uniform(.10,.66)
            stop = 1. if not stray else rng.uniform(.70,1.)
            width = (.102, .043, .006)[layer]*rng.uniform(.64,1.25)
            lift = (.004,.006,.013)[layer]*rng.uniform(.5,1.3)*(.48 if crop else 1.)
            if crop:
                lift *= .62+.68*front
            if veteran:
                lift *= .7
            twist = comb*(.50+.85*front)+rng.uniform(-.22,.22)
            if long:
                twist = .56*sin(a)*front+.2*sin(2*a)
            if name=='black':
                twist -= .24*front
            phase = rng.uniform(0,tau)
            shade = rng.uniform(.66,1.18)*(.72 if layer==0 else 1.)
            tint = paint('887e72') if veteran and rng.random()<.08+.23*temple else base
            for j in range(steps+1):
                t = j/steps
                lat = start+(stop-start)*(1-(1-t)**1.45)
                curl = .035*sin(phase+6*t)+.02*sin(9*a+3*t)
                angle = a-twist*(1-t)**1.16+curl+.14*twist*sin(t*pi*2)
                tip = smooth((t-.53)/.47)
                fall = length*tip
                # Anchor the roots and limit motion on the short cuts.
                motion = tip*(.14+.23*front+.62*curtain)
                for k in range(across):
                    u = k/(across-1)
                    delta = width*(2*u-1)*(.012+.988*(1-t**2))
                    p,n = sample(angle+delta,lat)
                    arch = sin(pi*u)
                    crest = lift*(.56+.55*arch)*sin(pi*.91*t)**.65
                    p += n*(crest-.003*(1-smooth(t/.23))+.003*tip)
                    if layer==0 and not long:
                        p-=n*.003*tip
                    p.z -= fall
                    p.x += tip*(.018*twist+curtain*.009*sin(phase+4*t))
                    p.y += fall*(.40*curtain+.05*back-.12*front)
                    if stray:
                        p += n*.006*sin(t*pi)
                    tone = shade*(.52+.62*arch)*(.65+.45*sin(pi*t))
                    h = point(p,tone,motion,u,1-t,tint)
                    if j and k:
                        faces.append((h-across-1,h-1,h,h-across))

    # Lay swept locks along a side part. The tips change direction as they
    # cross the forehead. For the keeper, fan two curtains away from centre.
    if crop:
        return
    for group in ([1,-1] if long else [1 if comb>0 else -1]):
        for strand in range(26):
            f = strand/25
            fine = strand%4==0
            origin = (.02 if long else -.70)+rng.uniform(-.11,.11)
            end = (.68+.43*f if long else -.15+1.26*f)+rng.uniform(-.085,.085)
            reach = rng.uniform(.80,1.04)
            if name=='striker':
                reach += .14*sin(pi*f)
            if veteran:
                reach -= .14
            width = rng.uniform(.047,.10)*(.19 if fine else 1.)
            puff = rng.uniform(.006,.014)+(.005 if fine else 0)
            shade = rng.uniform(.65,1.32)
            for row in range(19):
                t = row/18
                travel = smooth(t)
                theta = group*(origin+(end-origin)*travel+.19*sin(pi*t))
                lat = .54+.53*sin(t*pi/2)*reach
                if long:
                    lat = .41+.59*t
                for k in range(5):
                    u = k/4
                    fanned = theta+width*(u*2-1)*(1-.996*t*t)
                    pos,n = sample(fanned,min(lat,.999))
                    pos+=n*((puff+.002*sin(pi*u))*sin(pi*t)**.65-.004*(1-t)**5+.005*t)
                    pos.z-=max(0,lat-1)*.15
                    pos.z+=.006*sin(2*pi*t)
                    if long:
                        pos.z-=.064*t**3
                        pos.y-=.009*t
                    else:
                        pos.x+=group*.015*t**3
                        pos.y-=.006*t**3
                    tone=shade*(.53+.51*sin(pi*u))*(.71+.45*sin(pi*t))
                    idx=point(pos,tone,t*t*(.47 if long else .22),u,1-t)
                    if k and row:
                        faces.append((idx-6,idx-1,idx,idx-5))
