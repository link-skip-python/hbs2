"""Turns the fitted anatomy of each person into a block of little cubes (2.5 mm): what tissue is at every point
inside them, and how deep under the skin it is. A cut face then only has to look up the points it goes through,
so it is solid everywhere, whatever holes the simplified meshes have.

    python -I tools/anatomy/volume.py [avatar ...]

Reads gore/anatomy/base.bin and <avatar>.bin (from fit.py) and people/<avatar>.glb; writes gore/anatomy/<avatar>.vox.
Only the 8x8x8 blocks that have some of the body in them are kept (and the file is deflated).

    each cube is one byte: the label in the low 5 bits, how many cubes in from the skin (0..7) in the high 3
    label 0 outside, 1..23 a tissue (fit.TISSUES index + 1), 24 the sheath round a muscle, 25 inside, nothing known

BodyParts3D, (c) The Database Center for Life Science, licensed under CC Attribution 4.0 International.
"""
import json, os, sys, time, zlib
import numpy as np
from scipy import ndimage

sys.path.insert(0, os.path.dirname(__file__))
from glb import Glb

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, '..', '..'))
OUT = os.path.join(GAME, 'gore', 'anatomy')
VOXEL = 0.0025
BRICK = 8
TISSUES = ['bone', 'cartilage', 'muscle', 'tendon', 'artery', 'vein', 'nerve', 'brain', 'brain_white', 'cord', 'dura', 'eye',
           'tooth', 'tongue', 'airway', 'lung', 'heart', 'liver', 'gut', 'gland', 'kidney', 'bladder', 'marrow']
SHEATH, INSIDE = 24, 25

ORDER = ['muscle', 'tongue', 'SHEATH', 'gland', 'gut', 'liver', 'kidney', 'bladder', 'lung', 'heart', 'airway', 'dura', 'brain',
         'brain_white', 'cord', 'eye', 'cartilage', 'tendon', 'bone', 'marrow', 'tooth', 'vein', 'artery', 'nerve']
SOLID = {'muscle', 'tongue', 'gland', 'gut', 'liver', 'kidney', 'bladder', 'lung', 'heart', 'dura', 'brain', 'brain_white', 'cord',
         'eye', 'cartilage', 'tendon', 'bone', 'marrow', 'tooth', 'vein', 'artery', 'nerve'}

def load_base():
    b = open(os.path.join(OUT, 'base.bin'), 'rb').read()
    n = int(np.frombuffer(b[:4], np.uint32)[0])
    h = json.loads(b[4:4 + n])
    v, t = h['vertices'], h['triangles']
    at = 4 + n
    tris = np.frombuffer(b, np.int32, t * 3, at).reshape(-1, 3)
    at += t * 12 + v * 16 * 2
    pos = np.frombuffer(b, np.float32, v * 3, at).reshape(-1, 3).astype(np.float64)
    at += v * 12 * 2 + v * 16
    extra = np.frombuffer(b, np.float32, v * 4, at).reshape(-1, 4)
    return h, tris, pos, extra[:, 1].round().astype(int), extra[:, 2].round().astype(int)

def surface_points(v, t, step):
    """Points all over the triangles, no further apart than `step`."""
    a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    longest = np.maximum(np.maximum(np.linalg.norm(b - a, axis=1), np.linalg.norm(c - b, axis=1)), np.linalg.norm(a - c, axis=1))
    n = np.clip(np.ceil(longest / step).astype(int), 1, 1024)
    out = []
    for k in np.unique(n):
        sel = n == k
        i, j = np.meshgrid(np.arange(k + 1), np.arange(k + 1), indexing='ij')
        ok = i + j <= k
        u = (i[ok] / k)[None, :, None]
        w = (j[ok] / k)[None, :, None]
        A, B, C = a[sel][:, None], b[sel][:, None], c[sel][:, None]
        out.append((A + (B - A) * u + (C - A) * w).reshape(-1, 3))
    return np.concatenate(out) if out else np.zeros((0, 3))

def to_cells(p, origin, dims):
    c = np.floor((p - origin) / VOXEL).astype(np.int64)
    ok = np.all((c >= 0) & (c < dims), axis=1)
    return c[ok]

def spans(box, axis):
    """Each slice across `axis` filled between its outermost cubes, row by row and column by column (either
    agree is enough): right for the round cross-sections of a long bone, whatever holes its mesh has."""
    b = np.moveaxis(box, axis, 0)
    out = np.zeros_like(b)
    for k in range(len(b)):
        s = b[k]
        if not s.any():
            continue
        parts, n = ndimage.label(s, np.ones((3, 3)))
        for i, sl in enumerate(ndimage.find_objects(parts)):
            c = parts[sl] == i + 1
            rows = np.maximum.accumulate(c, 1) & np.maximum.accumulate(c[:, ::-1], 1)[:, ::-1]
            cols = np.maximum.accumulate(c, 0) & np.maximum.accumulate(c[::-1], 0)[::-1]
            out[k][sl] |= rows | cols
    return np.moveaxis(out, 0, axis)

def solid(cells, dims, close=1, level=False, round_=False):
    """`level`: the slices across the y axis are trusted alone. Otherwise, for a long thin thing (a bone, a muscle,
    a vessel), the slices across its length are."""
    """The cubes a closed surface goes through, and those it shuts in (small holes in it closed first)."""
    lo = np.maximum(cells.min(0) - close - 2, 0)
    hi = np.minimum(cells.max(0) + close + 3, dims)
    box = np.zeros(hi - lo, bool)
    box[tuple((cells - lo).T)] = True
    shell = box
    if close:
        box = ndimage.binary_closing(np.pad(box, close + 1), iterations=close)[tuple(slice(close + 1, -close - 1) for _ in range(3))] | shell

    votes = np.zeros(box.shape, np.uint8)
    flat = None
    alone = 1 if level else -1
    if not level and len(cells) > 20:
        c = cells - cells.mean(0)
        _, sv, vt = np.linalg.svd(c.astype(np.float64), full_matrices=False)
        if sv[0] > 2.5 * sv[1]:
            alone = int(np.argmax(np.abs(vt[0])))
    for axis in range(3):
        s = np.zeros((3, 3, 3), bool)
        idx = [slice(None)] * 3
        idx[axis] = 1
        s[tuple(idx)] = ndimage.generate_binary_structure(2, 1)
        filled = ndimage.binary_fill_holes(box, structure=s)
        votes += filled
        if axis == alone:
            flat = filled
    out = (votes >= 2) | box
    if flat is not None:
        out |= flat
        if round_ and not level:
            out |= spans(box, alone)
    return lo, hi, ndimage.binary_fill_holes(out), shell

def build(avatar, base):
    h, tris, ref, tissue, piece = base
    t0 = time.time()
    pos = ref
    if avatar != h['reference']:
        d = np.fromfile(os.path.join(OUT, avatar + '.bin'), np.float16).reshape(-1, 3).astype(np.float64)
        pos = ref + d
    g = Glb(os.path.join(GAME, 'people', avatar + '.glb'))
    body = g.body()
    rest = np.concatenate([body['TEXCOORD_2'], body['TEXCOORD_3'][:, :1]], 1).astype(np.float64)
    sv, st = rest, body['INDICES'].astype(np.int64)
    origin = sv.min(0) - 0.02
    dims = np.ceil((sv.max(0) + 0.02 - origin) / VOXEL / BRICK).astype(int) * BRICK

    cells = to_cells(surface_points(sv, st, VOXEL * 0.5), origin, dims)
    lo, hi, inside, _ = solid(cells, dims, close=2, level=True)
    mask = np.zeros(dims, bool)
    mask[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]] = inside
    label = np.zeros(dims, np.uint8)
    label[mask] = INSIDE

    tri_tissue = tissue[tris[:, 0]]
    tri_piece = piece[tris[:, 0]]
    sheath = []
    for name in ORDER:
        if name == 'SHEATH':
            for c in sheath:
                label[tuple(c.T)] = SHEATH
            continue
        t = TISSUES.index(name)
        sel = tri_tissue == t
        if not sel.any():
            continue
        for p in np.unique(tri_piece[sel]):
            tt = tris[sel & (tri_piece == p)]
            cells = to_cells(surface_points(pos, tt, VOXEL * 0.5), origin, dims)
            if len(cells) == 0:
                continue
            if name in SOLID:
                lo, hi, box, shell = solid(cells, dims, close=2, round_=name in ('bone', 'marrow', 'tendon'))
                region = label[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]]
                region[box] = t + 1
            else:
                label[tuple(cells.T)] = t + 1
            if name == 'muscle':
                sheath.append(cells)
    mask |= label != 0

    grown = ndimage.binary_dilation(mask, iterations=1)
    label[grown & ~mask] = INSIDE
    mask = grown

    depth = np.zeros(dims, np.uint8)
    m = mask.copy()
    for k in range(7):
        m = ndimage.binary_erosion(m)
        if not m.any():
            break
        depth[m] += 1
    print(f'  {avatar}: {dims} cubes, {int(mask.sum())} inside, {time.time() - t0:.0f} s', flush=True)
    return origin, dims, label, depth

def write(avatar, origin, dims, label, depth):
    nb = dims // BRICK
    lab = label.reshape(nb[0], BRICK, nb[1], BRICK, nb[2], BRICK)
    used = (lab != 0).any(axis=(1, 3, 5))
    ids = -np.ones(nb, np.float32)
    count = int(used.sum())
    ids[used] = np.arange(count)
    side = int(np.ceil(count ** (1 / 3)))
    atlas_n = np.array([side, side, int(np.ceil(count / (side * side)))])
    atlas = np.zeros((atlas_n[2] * BRICK, atlas_n[1] * BRICK, atlas_n[0] * BRICK), np.uint8)
    both = (label | (np.minimum(depth, 7) << 5)).astype(np.uint8).reshape(nb[0], BRICK, nb[1], BRICK, nb[2], BRICK)
    for k, (bx, by, bz) in enumerate(np.argwhere(used)):
        ax, ay, az = k % side, (k // side) % side, k // (side * side)
        block = both[bx, :, by, :, bz, :]
        atlas[az * BRICK:(az + 1) * BRICK, ay * BRICK:(ay + 1) * BRICK, ax * BRICK:(ax + 1) * BRICK] = block.transpose(2, 1, 0)
    index = ids.transpose(2, 1, 0).copy()
    payload = index.tobytes() + atlas.tobytes()
    head = {'origin': [float(x) for x in origin], 'voxel': VOXEL, 'brick': BRICK, 'bricks': [int(x) for x in nb], 'count': count,
            'atlas': [int(x) for x in atlas_n], 'size': len(payload),
            'labels': TISSUES + ['sheath', 'inside'],
            'credit': 'BodyParts3D, (c) The Database Center for Life Science, licensed under CC Attribution 4.0 International'}
    hb = json.dumps(head).encode()
    hb += b' ' * (-len(hb) % 4)
    packed = zlib.compress(payload, 9)
    with open(os.path.join(OUT, avatar + '.vox'), 'wb') as f:
        f.write(np.uint32(len(hb)).tobytes() + hb + packed)
    print(f'  {count} blocks, atlas {atlas_n}, {len(packed) / 1e6:.2f} MB on disk, {len(payload) / 1e6:.1f} MB loaded', flush=True)

def main():
    base = load_base()
    import glob
    avatars = sys.argv[1:] or sorted(os.path.basename(f)[:-4] for f in glob.glob(os.path.join(OUT, '*.bin')) if not f.endswith('base.bin'))
    for a in avatars:
        write(a, *build(a, base))

if __name__ == '__main__':
    main()
