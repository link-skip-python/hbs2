"""Tiny glTF-binary reader for the people models (people/*.glb)."""
import json, struct
import numpy as np

TYPES = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
COUNT = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}

class Glb:
    def __init__(self, path):
        b = open(path, 'rb').read()
        n = struct.unpack('<I', b[12:16])[0]
        self.j = json.loads(b[20:20 + n])
        self.bin = b[20 + n + 8:]

    def acc(self, i):
        a = self.j['accessors'][i]
        v = self.j['bufferViews'][a['bufferView']]
        k = COUNT[a['type']]
        dt = TYPES[a['componentType']]
        off = v.get('byteOffset', 0) + a.get('byteOffset', 0)
        stride = v.get('byteStride', 0)
        item = np.dtype(dt).itemsize * k
        if stride and stride != item:
            raw = np.frombuffer(self.bin, np.uint8, a['count'] * stride, off).reshape(a['count'], stride)[:, :item]
            out = np.frombuffer(raw.tobytes(), dt).reshape(a['count'], k)
        else:
            out = np.frombuffer(self.bin, dt, a['count'] * k, off).reshape(a['count'], k)
        if a.get('normalized'):
            out = out.astype(np.float32) / np.iinfo(dt).max
        return out

    def joints(self):
        sk = self.j['skins'][0]
        names = [self.j['nodes'][i]['name'] for i in sk['joints']]
        ibm = self.acc(sk['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1)
        world = np.linalg.inv(ibm)
        return names, world

    def body(self):
        """All primitives joined: positions, normals, joints, weights, uv, and TEXCOORD_2.. as extra."""
        out = {}
        for m in self.j['meshes']:
            for p in m['primitives']:
                at = p['attributes']
                for key in at:
                    out.setdefault(key, []).append(self.acc(at[key]))
                out.setdefault('INDICES', []).append(self.acc(p['indices']).reshape(-1, 3) + sum(len(x) for x in out['POSITION'][:-1]))
        return {k: np.concatenate(v) for k, v in out.items()}
