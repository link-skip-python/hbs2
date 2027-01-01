"""Cross sections of a fitted anatomy inside its avatar, at several heights: the skin and every tissue near the plane."""
import json, os, sys
import numpy as np
import trimesh
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(__file__))
from glb import Glb
GAME = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
avatar, out_png = sys.argv[1], sys.argv[2]
heights = [float(x) for x in (sys.argv[3].split(',') if len(sys.argv) > 3 else '1.62,1.45,1.3,1.12,0.95,0.6,0.35'.split(','))]
f = open(os.path.join(GAME, 'gore', 'anatomy', 'base.bin'), 'rb')
n = np.frombuffer(f.read(4), np.uint32)[0]
h = json.loads(f.read(n))
V, T = h['vertices'], h['triangles']
tris = np.frombuffer(f.read(T * 12), np.uint32).reshape(T, 3).astype(np.int64)
f.read(V * 16); f.read(V * 16); f.read(V * 20)
tp = np.frombuffer(f.read(V * 8), np.float32).reshape(V, 2)
pos = np.frombuffer(open(os.path.join(GAME, 'gore', 'anatomy', avatar + '.bin'), 'rb').read(V * 12), np.float32).reshape(V, 3).astype(np.float64)
COL = {'bone': (235, 225, 200), 'muscle': (170, 40, 35), 'artery': (255, 40, 40), 'vein': (70, 70, 230), 'brain': (230, 180, 170),
       'lung': (240, 150, 160), 'heart': (140, 20, 30), 'liver': (110, 40, 25), 'gut': (220, 170, 120), 'nerve': (250, 240, 120),
       'marrow': (200, 60, 30), 'cartilage': (170, 200, 230), 'tendon': (240, 240, 240), 'kidney': (150, 50, 40), 'airway': (120, 220, 220)}
g = Glb(os.path.join(GAME, 'people', avatar + '.glb')).body()
skin = trimesh.Trimesh(g['POSITION'].astype(np.float64), g['INDICES'].reshape(-1, 3).astype(np.int64), process=False)
ana = trimesh.Trimesh(pos, tris, process=False)
S = 420
img = Image.new('RGB', (S * len(heights), S + 20), (20, 20, 24))
d = ImageDraw.Draw(img)
tissue_of_tri = tp[tris[:, 0], 0].astype(int)
for k, y in enumerate(heights):
    ox = k * S + S / 2
    def P(p):
        return (ox + p[0] * 900, S / 2 - p[2] * 900)
    sec = skin.section(plane_origin=[0, y, 0], plane_normal=[0, 1, 0])
    if sec is not None:
        for e in sec.entities:
            pts = sec.vertices[e.points]
            d.line([P(p) for p in pts], fill=(90, 150, 200), width=2)
    segs, fi = trimesh.intersections.mesh_plane(ana, [0, 1, 0], [0, y, 0], return_faces=True)
    for s, fidx in zip(segs, fi):
        t = h['tissues'][tissue_of_tri[fidx]]
        d.line([P(s[0]), P(s[1])], fill=COL.get(t, (200, 120, 200)), width=1)
    d.text((k * S + 5, S + 4), f'y={y}', fill=(200, 200, 200))
img.save(out_png)
