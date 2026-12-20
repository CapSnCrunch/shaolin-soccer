"""Validate imported animation channels and skinning with Python alone."""
import json
import math
import struct
import sys
from pathlib import Path


def verify(path):
    data = path.read_bytes()
    magic, version, size, count = struct.unpack_from("<4sIII", data)
    assert (magic, version, size) == (b"glTF", 2, len(data))
    asset = json.loads(data[20:20+count])
    binary = memoryview(data)[28+count:]

    def read(index):
        acc = asset['accessors'][index]
        view = asset['bufferViews'][acc['bufferView']]
        start = view.get('byteOffset', 0) + acc.get('byteOffset', 0)
        components = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[acc['type']]
        fmt = struct.Struct('<'+str(components)+{5126:'f',5121:'B',5123:'H'}[acc['componentType']])
        stride = view.get('byteStride', fmt.size)
        return [fmt.unpack_from(binary, start+i*stride) for i in range(acc['count'])]

    names = [node.get('name') for node in asset['nodes']]
    joints = [names[n] for n in asset['skins'][0]['joints']]
    attr = asset['meshes'][0]['primitives'][0]['attributes']
    weighted = set()
    for indices, weights in zip(read(attr['JOINTS_0']), read(attr['WEIGHTS_0'])):
        assert abs(sum(weights)-1) < .0001
        weighted.update(joints[j] for j,w in zip(indices, weights) if w>.001)
    expected = {'hem'}
    if path.stem not in ('yellow','red'):
        expected.add('hair_flow')
    if path.stem!='green' and not path.stem.startswith('coach'):
        expected.update(['cuff-1','cuff1'])
    assert expected <= weighted, (path, expected-weighted)
    clips = {a['name']:a for a in asset['animations']}
    assert len(clips)==(1 if path.stem.startswith('coach') else 17)
    for name,clip in clips.items():
        moving=set()
        for channel in clip['channels']:
            target=channel['target']
            bone=names[target['node']]
            sampler=clip['samplers'][channel['sampler']]
            poses=read(sampler['output'])
            assert all(math.isfinite(x) for pose in poses for x in pose)
            if name not in ('run','idle'): continue
            times=read(sampler['input'])
            assert abs(times[-1][0]-(2/3 if name=='run' else 2))<.0001
            assert math.dist(poses[0],poses[-1])<.0001, (path,name,bone)
            if max(math.dist(poses[0],pose) for pose in poses)>.0001:
                moving.add(bone)
                if name=='run' and bone in expected:
                    assert len(times)==41, (path,bone,len(times))
        if name=='run':
            assert expected <= moving, (path,expected-moving)
    print(path.name,len(clips),'clips',sorted(expected))


if __name__=='__main__':
    root=Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parent.parent / "assets/models"
    models=sorted(p for p in root.glob('*.glb') if p.name!='football.glb')
    assert len(models)==10
    for model in models:
        verify(model)
