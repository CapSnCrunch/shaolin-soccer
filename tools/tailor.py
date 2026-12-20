"""Fit a regular jersey pattern to the rest body before skinning it."""
from math import atan2, cos, floor, hypot, sin, tau
from mathutils import Vector
from mathutils.bvhtree import BVHTree


def drape(verts, start, end, body, jacket):
    points, polys, weights = body
    # Exclude upper arms so they cannot pull the shirt out at the armhole.
    torso = [f for f in polys if all(
        abs(points[i][0]) < .235 and .86 < points[i][2] < 1.56 and
        not any(bone.startswith(('upper','fore')) and w>.4
                for bone,w in weights[i].items()) for i in f)]
    surface = BVHTree.FromPolygons(points,torso)
    steps = 64
    rows = 26

    # The pattern is assembled from the waist up, with lapels and embroidery
    # added last. Measure the original panel radius before changing any points.
    pattern = {}
    for i in range(start,end):
        x,y,z = verts[i]
        if 1. < z < 1.5:
            key = round((z-1.)/.02),round(atan2(y,x)*steps/tau)%steps
            pattern.setdefault(key,hypot(x,y))

    # Radial sampling leaves room for the cloth to bridge hollows in the
    # anatomy. Taper the effect to zero at the waist and neck bindings.
    offsets = {}
    ease = .026 if jacket else .014
    for (j,k),radius in pattern.items():
        a = tau*k/steps
        d = Vector((cos(a),sin(a),0))
        _,_,_,r = surface.ray_cast(Vector((0,0,1.+j*.02)),d,.26)
        if r is not None:
            offsets[j,k] = max(-.016,min(.023,r+ease-radius))
    if len(offsets)<len(pattern)*.55:
        raise ValueError("Insufficient torso coverage for the jersey pattern")

    # Filter skin detail across a few centimetres of fabric. All features,
    # including the crest and collar trim, get the same interpolated shift.
    grid = {}
    for j in range(rows):
        for k in range(steps):
            grid[j,k] = sum(offsets.get((j+v,(k+u)%steps),0.)
                            for v in range(-1,2) for u in range(-2,3))/15.
    for i in range(start,end):
        x,y,z = verts[i]
        if not 1. < z < 1.5:
            continue
        a = atan2(y,x)
        h = (z-1.)/.02
        j = floor(h)
        u = a*steps/tau
        k = floor(u)
        shift = sum(t*w*grid[row,col%steps]
                    for row,t in ((j,1-h+j),(j+1,h-j))
                    for col,w in ((k,1-u+k),(k+1,u-k)))
        shift *= min(1.,(z-1.)/.10,(1.50-z)/.11)*(.40 if jacket else .70)
        verts[i] = (x+shift*cos(a),y+shift*sin(a),z)
