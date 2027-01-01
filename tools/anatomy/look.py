"""A quick picture of a fitted anatomy inside its avatar: front and side, coloured by tissue."""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(__file__))
from glb import Glb
GAME = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
avatar = sys.argv[1]
out_png = sys.argv[2]
f = open(os.path.join(GAME, 'gore', 'anatomy', 'base.bin'), 'rb')
n = np.frombuffer(f.read(4), np.uint32)[0]
h = json.loads(f.read(n))
V, T = h['vertices'], h['triangles']
tris = np.frombuffer(f.read(T * 12), np.uint32).reshape(T, 3)
f.read(V * 16); f.read(V * 16); f.read(V * 20)
tp = np.frombuffer(f.read(V * 8), np.float32).reshape(V, 2)
pos = np.frombuffer(open(os.path.join(GAME, 'gore', 'anatomy', avatar + '.bin'), 'rb').read(V * 12), np.float32).reshape(V, 3)
COL = {'bone': (235, 225, 200), 'muscle': (170, 40, 35), 'artery': (230, 30, 30), 'vein': (60, 60, 200), 'brain': (230, 180, 170),
       'lung': (240, 150, 160), 'heart': (140, 20, 30), 'liver': (100, 30, 20), 'gut': (220, 170, 120), 'nerve': (250, 240, 120),
       'marrow': (200, 60, 30), 'cartilage': (170, 200, 230), 'tendon': (240, 240, 240)}
body = Glb(os.path.join(GAME, 'people', avatar + '.glb')).body()['POSITION']
W, H = 900, 1000
img = Image.new('RGB', (W * 2, H), (20, 20, 24))
d = ImageDraw.Draw(img)
def px(p, view):
    x = p[:, 0] if view == 0 else p[:, 2]
    return np.stack([(x * 480 + W / 2 + view * W), (H - 40 - p[:, 1] * 520)], 1)
for view in (0, 1):
    q = px(body, view)
    for x, y in q:
        d.ellipse((x - 1.5, y - 1.5, x + 1.5, y + 1.5), fill=(70, 110, 140))
    order = np.argsort(pos[:, 2] if view == 0 else -pos[:, 0])
    q = px(pos, view)
    for i in order[::6]:
        t = h['tissues'][int(tp[i, 0])]
        d.point(tuple(q[i]), fill=COL.get(t, (200, 120, 200)))
img.save(out_png)
