"""Build 12 pentagons and 20 hexagons from a truncated icosahedron."""
import bpy
from itertools import combinations, product
from math import atan2
from mathutils import Vector

def football():
    v=[]
    for a,b in product([-1,1],repeat=2):
        p=[0,a,b*1.618033989]
        v.extend(Vector(p[i:]+p[:i]) for i in range(3))
    near=lambda i,j:(v[i]-v[j]).length<2.01 and i!=j
    faces=[]
    for i in range(12):
        faces.append([(i,j) for j in range(12) if near(i,j)])
    for i,j,k in combinations(range(12),3):
        if near(i,j) and near(j,k) and near(k,i):
            faces.append([(i,j),(j,i),(j,k),(k,j),(k,i),(i,k)])
    assert len(faces)==32
    vertices=[]; polys=[]; indices=[]
    def add(p):
        vertices.append(p)
        return len(vertices)-1
    for f in faces:
        corners=[(2*v[i]+v[j]).normalized() for i,j in f]
        center=sum(corners,Vector()).normalized()
        x=center.orthogonal().normalized()
        y=center.cross(x)
        corners.sort(key=lambda p:atan2(y.dot(p),x.dot(p)))
        count=len(f)*6
        edge=[corners[i].lerp(corners[(i+1)%len(f)],j/6).normalized() for i in range(len(f)) for j in range(6)]
        material=int(len(f)==5)
        middle=add(center*.188)
        for frac,r in [(.35,.188),(.65,.188),(.91,.1879),(.962,.1873),(.986,.186),(1.001,.184)]:
            ring=[add(center.lerp(p,frac).normalized()*r) for p in edge]
            for i in range(count):
                j=(i+1)%count
                polys.append((middle,ring[i],ring[j]) if frac==.35 else (prev[i],ring[i],ring[j],prev[j]))
                indices.append(2 if frac>1 else material)
            prev=ring
    mesh=bpy.data.meshes.new('Stitched panels')
    mesh.from_pydata(vertices,[],polys)
    for rgb in [(.89,.875,.80),(.012,.019,.034),(.07,.065,.058)]:
        mat=bpy.data.materials.new('Leather')
        mat.use_nodes=True
        bs=mat.node_tree.nodes.get('Principled BSDF')
        bs.inputs['Base Color'].default_value=(*rgb,1)
        bs.inputs['Roughness'].default_value=.52
        mesh.materials.append(mat)
    mesh.polygons.foreach_set('material_index',indices)
    for face in mesh.polygons:face.use_smooth=True
    obj=bpy.data.objects.new('Football',mesh)
    bpy.context.collection.objects.link(obj)
    return obj
