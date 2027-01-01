"""The 7.62x39 bullet (M43, copper-washed steel jacket) for the bullet cam, as it is in flight: boat tail, knurled
cannelure, tangent ogive with a small flat tip, and the four land engravings the AK's barrel presses into it
(right-hand twist, one turn in 240 mm). Writes RawAssets/bullet/bullet.obj (millimetres scaled to metres) and its
pictures: base colour, roughness and normal map. Materials, look and export are done in Easy3D."""
import math, os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "RawAssets", "bullet")
L = 26.8
A = 3.96
TAIL = 3.2
BEAR = 12.2
CAN = (6.9, 8.1)
SEG = 288
TWIST = 240.0
LANDS = 4
LAND_W = 0.20
RHO = (A * A + (L - BEAR) ** 2) / (2 * A)
TEX = 1024
rng = np.random.default_rng(762)

def radius(z):
    if z < 0.18:
        return 3.12 + (3.30 - 3.12) * math.sin(z / 0.18 * math.pi / 2)
    if z < TAIL:
        return 3.30 + (A - 3.30) * (z - 0.18) / (TAIL - 0.18)
    if z < BEAR:
        return A
    x = z - BEAR
    return max(0.42, math.sqrt(max(0.0, RHO * RHO - x * x)) + A - RHO)

def engraved(z):
    """How deep the land engravings go here (they fade in on the tail end and out on the ogive)."""
    if z < TAIL - 0.6 or z > BEAR + 2.2:
        return 0.0
    k = min(1.0, (z - (TAIL - 0.6)) / 1.2) * min(1.0, (BEAR + 2.2 - z) / 2.2)
    return 0.085 * k

def land(theta, z):
    """1 inside a land engraving, with soft 0..1 shoulders."""
    a = (theta / (2 * math.pi) - z / TWIST) * LANDS % 1.0
    edge = 0.025
    return float(np.clip(min(a / edge, (LAND_W - a) / edge), 0.0, 1.0)) if a < LAND_W + edge else 0.0

zs = sorted(set([0.0] + list(np.linspace(0, 0.18, 6)) + list(np.linspace(0.18, TAIL, 22)) + list(np.linspace(TAIL, CAN[0], 18))
                + list(np.linspace(CAN[0], CAN[1], 40)) + list(np.linspace(CAN[1], BEAR, 22)) + list(np.linspace(BEAR, L - 1.0, 60))
                + list(np.linspace(L - 1.0, L - 0.02, 14))))
zs = [round(z, 5) for z in zs]
verts, uvs, faces = [], [], []
for z in zs:
    for s in range(SEG + 1):
        th = 2 * math.pi * s / SEG
        r = radius(z)
        r -= engraved(z) * land(th, z)
        if CAN[0] < z < CAN[1]:
            k = math.sin((z - CAN[0]) / (CAN[1] - CAN[0]) * math.pi)
            r -= k * (0.16 + 0.035 * math.sin(th * 48 + (z - CAN[0]) * 9.0))
        verts.append((r * math.cos(th), r * math.sin(th), z))
        uvs.append((s / SEG, 0.25 + 0.75 * z / L))
rows = len(zs)
for i in range(rows - 1):
    for s in range(SEG):
        a = i * (SEG + 1) + s
        b = a + SEG + 1
        faces.append((a, a + 1, b + 1, b))

tip_c = len(verts)
verts.append((0.0, 0.0, zs[-1]))
uvs.append((0.5, 0.999))
top = (rows - 1) * (SEG + 1)
for s in range(SEG):
    faces.append((top + s, top + s + 1, tip_c))

base_rings = [(3.12, 0.0), (2.75, 0.0), (2.62, 0.12), (2.45, 0.16), (1.2, 0.14), (0.0, 0.13)]
first = len(verts)
for j, (rr, dz) in enumerate(base_rings):
    for s in range(SEG + 1):
        th = 2 * math.pi * s / SEG
        verts.append((rr * math.cos(th), rr * math.sin(th), dz))
        uvs.append((0.125 + 0.12 * rr / 3.12 * math.cos(th), 0.125 + 0.12 * rr / 3.12 * math.sin(th)))
for j in range(len(base_rings) - 1):
    for s in range(SEG):
        a = first + j * (SEG + 1) + s
        b = a + SEG + 1
        faces.append((a, b, b + 1, a + 1))
os.makedirs(OUT, exist_ok=True)
with open(os.path.join(OUT, "bullet.obj"), "w") as f:
    f.write("# 7.62x39 bullet, made by tools/make_bullet.py\no Bullet\n")
    for x, y, z in verts:
        f.write("v %.6f %.6f %.6f\n" % (x / 1000, y / 1000, z / 1000))
    for u, v in uvs:
        f.write("vt %.6f %.6f\n" % (u, v))
    f.write("s 1\n")
    for fc in faces:
        f.write("f " + " ".join("%d/%d" % (i + 1, i + 1) for i in fc) + "\n")
print("bullet.obj", len(verts), "vertices", len(faces), "faces")

H = W = TEX
v = 1.0 - (np.arange(H) + 0.5) / H
u = (np.arange(W) + 0.5) / W
U, V = np.meshgrid(u, v)
Z = (V - 0.25) / 0.75 * L
side = V >= 0.25
TH = U * 2 * math.pi

def noise(scale_u, scale_v, octaves=4, seed=0):
    g = np.random.default_rng(seed)
    out = np.zeros((H, W))
    amp = 1.0
    for o in range(octaves):
        nu, nv = int(scale_u * 2 ** o) + 1, int(scale_v * 2 ** o) + 1
        grid = g.random((nv, nu))
        img = Image.fromarray((grid * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)
        out += amp * (np.asarray(img) / 255.0 - 0.5)
        amp *= 0.5
    return out

phase = ((U - Z / TWIST) * LANDS) % 1.0
lands = np.clip(np.minimum(phase / 0.025, (LAND_W - phase) / 0.025), 0, 1) * (phase < LAND_W + 0.025)
fade = np.clip((Z - (TAIL - 0.6)) / 1.2, 0, 1) * np.clip((BEAR + 2.2 - Z) / 2.2, 0, 1)
lands = lands * fade * side
can = ((Z > CAN[0]) & (Z < CAN[1]) & side).astype(float)

scr = np.zeros((H, W))
for i in range(900):
    p0 = rng.random()
    width = rng.uniform(0.0004, 0.0016)
    d = ((U - Z / TWIST - p0 + 0.5) % 1.0) - 0.5
    scr += np.exp(-(d / width) ** 2) * rng.uniform(0.2, 1.0)
scr = np.clip(scr, 0, 1.5) * lands
grain = noise(64, 32, 4, 1)
blotch = noise(10, 6, 5, 2)
spots = (noise(160, 90, 2, 3) > 0.40).astype(float) * (blotch > 0.05)
heat = np.clip(noise(4, 3, 3, 4) + 0.5, 0, 1)

copper = np.array([0.72, 0.36, 0.15])
dark = np.array([0.36, 0.17, 0.08])
scraped = np.array([0.92, 0.64, 0.42])
green = np.array([0.30, 0.36, 0.26])
col = copper[None, None, :] * (1.0 + 0.10 * grain[..., None])
col = col * (1 - 0.35 * np.clip(blotch[..., None] * 1.6, 0, 1)) + dark * 0.35 * np.clip(blotch[..., None] * 1.6, 0, 1)
col = col * (1 - 0.06 * heat[..., None]) + np.array([0.55, 0.30, 0.38]) * 0.06 * heat[..., None]
col = col * (1 - lands[..., None] * 0.7) + scraped * lands[..., None] * 0.7
col = col + 0.08 * scr[..., None]
col = col * (1 - can[..., None] * 0.45)
col = col * (1 - spots[..., None] * 0.5) + green * spots[..., None] * 0.5 * (1 - lands[..., None])

dx, dy = (U - 0.125) / 0.12, (V - 0.125) / 0.12
rr = np.sqrt(dx * dx + dy * dy) * 3.12
basez = (~side) & (rr <= 3.2)
lead = np.array([0.33, 0.33, 0.35])
core = np.array([0.46, 0.46, 0.47])
base_col = np.where((rr > 2.6)[..., None], copper * 0.75, np.where((rr < 1.25)[..., None], core, lead))
base_col = base_col * (1.0 + 0.12 * grain[..., None])
col = np.where(basez[..., None], base_col, col)
col = np.where((~side & ~basez)[..., None], 0.2, col)
Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "bullet_color.png"))

rough = 0.30 + 0.08 * grain + 0.25 * np.clip(blotch * 1.6, 0, 1) - 0.16 * lands + 0.25 * can + 0.3 * spots * (1 - lands)
rough = np.where(basez, np.where(rr > 2.6, 0.45, 0.7), rough)
Image.fromarray((np.clip(rough, 0.05, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "bullet_rough.png"))

height = 0.6 * scr - 0.3 * spots + 0.15 * grain + 0.4 * noise(300, 160, 1, 5) * can
gy, gx = np.gradient(height)
n = np.dstack([-gx * 6, gy * 6, np.ones_like(height)])
n /= np.linalg.norm(n, axis=2, keepdims=True)
Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(os.path.join(OUT, "bullet_normal.png"))
print("pictures", TEX, "px")
