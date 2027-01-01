"""BodyParts3D has the bronchial tree of the lungs but not the lungs themselves: this grows a lung round each tree,
inside the ribs and out of the way of the heart. Writes RawAssets/bodyparts3d/simple/lung_body.npz (mm, BodyParts3D axes)."""
import os
import numpy as np
import trimesh

HERE = os.path.dirname(os.path.abspath(__file__))
SIMPLE = os.path.normpath(os.path.join(HERE, '..', '..', 'RawAssets', 'bodyparts3d', 'simple'))

def pieces(name, want):
    d = np.load(os.path.join(SIMPLE, name + '.npz'))
    names = [str(n) for n in d['names']]
    keep = np.array([want(n) for n in names])
    t = d['tris'][keep[d['owner']]]
    return d['verts'][np.unique(t)]

def main():
    tree = pieces('lung', lambda n: True)
    heart = pieces('heart', lambda n: True)
    heart = heart[heart[:, 2] < 1400]
    ribs = pieces('bone', lambda n: 'rib' in n or 'sternum' in n or 'manubrium' in n or 'thoracic vertebra' in n)
    ribs = np.concatenate([ribs, pieces('cartilage', lambda n: 'costal' in n)])
    cage = trimesh.convex.convex_hull(ribs)
    heart_hull = trimesh.convex.convex_hull(heart)
    verts, tris, owner = [], [], []
    base = 0
    for k, side in enumerate((1, -1)):
        p = tree[tree[:, 0] * side > 8]
        m = trimesh.convex.convex_hull(p)
        while len(m.faces) < 2500:
            m = m.subdivide()
        m = trimesh.Trimesh(m.vertices, m.faces)
        v = m.vertices + m.vertex_normals * 14.0
        v[:, 2] = np.maximum(v[:, 2], p[:, 2].min() - 18)
        for _ in range(6):

            inside = heart_hull.contains(v)
            if inside.any():
                cp, _, _ = trimesh.proximity.closest_point(heart_hull, v[inside])
                d = cp - heart_hull.centroid
                v[inside] = cp + d / np.linalg.norm(d, axis=1, keepdims=True) * 3.0

            out = ~cage.contains(v)
            if out.any():
                cp, _, _ = trimesh.proximity.closest_point(cage, v[out])
                d = cage.centroid - cp
                v[out] = cp + d / np.linalg.norm(d, axis=1, keepdims=True) * 9.0

            v[:, 0] = np.where(v[:, 0] * side < 6, side * 6, v[:, 0])
            m = trimesh.Trimesh(v, m.faces, process=False)
            trimesh.smoothing.filter_taubin(m, iterations=4)
            v = np.array(m.vertices)
        m = trimesh.Trimesh(v, m.faces)

        verts.append(m.vertices)
        tris.append(m.faces + base)
        owner.append(np.full(len(m.faces), k))
        base += len(m.vertices)
        print('left' if side > 0 else 'right', 'lung', len(m.vertices), 'points', len(m.faces), 'triangles', 'volume', round(m.volume / 1e6, 2), 'l')
    np.savez(os.path.join(SIMPLE, 'lung_body.npz'), verts=np.concatenate(verts).astype(np.float32), tris=np.concatenate(tris).astype(np.int32),
             owner=np.concatenate(owner).astype(np.int32), pieces=np.array([0, 1]), names=np.array(['left lung', 'right lung']))

if __name__ == '__main__':
    main()
