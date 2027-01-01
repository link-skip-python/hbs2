"""Fits the BodyParts3D anatomy (RawAssets/bodyparts3d/simple/*.npz, from decimate_blender.py) into the people of the game.

    python -I tools/anatomy/fit.py [avatar ...]

Writes gore/anatomy/base.bin (what every body shares: triangles, bones, weights, masks, tissue) and
gore/anatomy/<avatar>.bin (where it lies in that body: positions and normals, half floats), and a picture to check.
BodyParts3D, (c) The Database Center for Life Science, licensed under CC Attribution 4.0 International.
"""
import glob, json, os, sys
import numpy as np
import trimesh

sys.path.insert(0, os.path.dirname(__file__))
from glb import Glb

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, '..', '..'))
SIMPLE = os.path.join(GAME, 'RawAssets', 'bodyparts3d', 'simple')
OUT = os.path.join(GAME, 'gore', 'anatomy')
REFERENCE = 'Business_Male_01'
TISSUES = ['bone', 'cartilage', 'muscle', 'tendon', 'artery', 'vein', 'nerve', 'brain', 'brain_white', 'cord', 'dura', 'eye',
           'tooth', 'tongue', 'airway', 'lung', 'heart', 'liver', 'gut', 'gland', 'kidney', 'bladder', 'marrow']
BONES = ['pelvis', 'spine', 'chest', 'neck', 'head', 'upper_arm_L', 'forearm_L', 'hand_L', 'thigh_L', 'shin_L', 'foot_L',
         'upper_arm_R', 'forearm_R', 'hand_R', 'thigh_R', 'shin_R', 'foot_R']
CHILD = {'pelvis': 'spine', 'spine': 'chest', 'chest': 'neck', 'neck': 'head', 'upper_arm_L': 'forearm_L', 'forearm_L': 'hand_L',
         'thigh_L': 'shin_L', 'shin_L': 'foot_L', 'upper_arm_R': 'forearm_R', 'forearm_R': 'hand_R', 'thigh_R': 'shin_R', 'shin_R': 'foot_R'}
CHAIN = {'arm_L': ['upper_arm_L', 'forearm_L', 'hand_L'], 'arm_R': ['upper_arm_R', 'forearm_R', 'hand_R'],
         'leg_L': ['thigh_L', 'shin_L', 'foot_L'], 'leg_R': ['thigh_R', 'shin_R', 'foot_R'], 'trunk': ['pelvis', 'spine', 'chest', 'neck', 'head']}

def to_game(v):
    """BodyParts3D mm (x left, y back, z up) -> metres (x left, y up, z front)."""
    v = np.asarray(v, np.float64) / 1000.0
    return np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1)

def weld(v, t, owner):
    """Some parts come with every triangle on its own corners: the same place in the same part becomes one point."""
    vo = np.full(len(v), -1, np.int64)
    for k in range(3):
        vo[t[:, k]] = owner
    used = vo >= 0
    key = np.concatenate([np.round(np.asarray(v, np.float64) * 20).astype(np.int64), vo[:, None]], 1)
    key[~used] = -1
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inv = inv.reshape(-1)
    nt = inv[t]
    good = (nt[:, 0] != nt[:, 1]) & (nt[:, 1] != nt[:, 2]) & (nt[:, 0] != nt[:, 2])
    nt, owner = nt[good], owner[good]
    keep = np.unique(nt)
    remap = -np.ones(len(first), np.int64)
    remap[keep] = np.arange(len(keep))
    return np.asarray(v)[first[keep]], remap[nt], owner

def load_anatomy():
    verts, tris, tissue, piece, names = [], [], [], [], []
    base = 0
    for t, name in enumerate(TISSUES):
        for file in [name] + (['lung_body'] if name == 'lung' else []):
            f = os.path.join(SIMPLE, file + '.npz')
            if not os.path.exists(f):
                continue
            d = np.load(f)
            v, tri, owner = weld(d['verts'], d['tris'], d['owner'])
            v = to_game(v)
            verts.append(v)
            tris.append(tri[:, ::-1] + base)
            vt = np.zeros(len(v), np.int32)
            vt[tri[:, 0]] = owner
            tissue.append(np.full(len(v), t, np.int32))
            piece.append(vt + len(names))
            names += [str(n) for n in d['names']]
            base += len(v)
    return np.concatenate(verts), np.concatenate(tris), np.concatenate(tissue), np.concatenate(piece), names

def pieces_by_name(names, piece, verts):
    out = {}
    for i, n in enumerate(names):
        out.setdefault(n, []).append(verts[piece == i])
    return {k: np.concatenate(v) for k, v in out.items()}

def bp_joints(parts):
    """Where the joints of the BodyParts3D man are, worked out from his bones (metres, game axes)."""
    j = {}
    for side, s in (('L', 'left'), ('R', 'right')):
        sign = 1.0 if side == 'L' else -1.0
        femur = parts[f'{s} femur']
        top = femur[femur[:, 1] > femur[:, 1].max() - 0.045]
        head = top[top[:, 0] * sign < np.percentile(top[:, 0] * sign, 40)]
        j['thigh_' + side] = head.mean(0)
        tibia = parts[f'{s} tibia']
        j['shin_' + side] = (femur[femur[:, 1] < femur[:, 1].min() + 0.02].mean(0) + tibia[tibia[:, 1] > tibia[:, 1].max() - 0.02].mean(0)) / 2
        j['foot_' + side] = parts[f'{s} talus'].mean(0)
        hum = parts[f'{s} humerus']
        top = hum[hum[:, 1] > hum[:, 1].max() - 0.035]
        j['upper_arm_' + side] = top.mean(0)
        j['forearm_' + side] = hum[hum[:, 1] < hum[:, 1].min() + 0.025].mean(0)
        j['hand_' + side] = parts[f'{s} lunate'].mean(0)
    hips = (j['thigh_L'] + j['thigh_R']) / 2

    names = ['fifth lumbar vertebra', 'fourth lumbar vertebra', 'third lumbar vertebra', 'second lumbar vertebra', 'first lumbar vertebra'] + \
        [f'{n} thoracic vertebra' for n in ['twelfth', 'eleventh', 'tenth', 'ninth', 'eighth', 'seventh', 'sixth', 'fifth', 'fourth', 'third', 'second', 'first']] + \
        [f'{n} cervical vertebra' for n in ['seventh', 'sixth', 'fifth', 'fourth', 'third']] + ['axis', 'atlas']
    line = [np.array([0.0, hips[1], hips[2]])] + [parts[n].mean(0) for n in names if n in parts]
    line = np.array(line)
    line[:, 0] = 0.0
    j['_spine'] = line
    j['pelvis'] = np.array([0.0, hips[1], hips[2]])
    return j

def along(line, share):
    seg = np.linalg.norm(np.diff(line, axis=0), axis=1)
    want = share * seg.sum()
    acc = np.concatenate([[0], np.cumsum(seg)])
    k = min(np.searchsorted(acc, want) - 1, len(seg) - 1)
    k = max(k, 0)
    return line[k] + (line[k + 1] - line[k]) * ((want - acc[k]) / max(seg[k], 1e-9))

def rotation(a, b):
    a = a / np.linalg.norm(a)
    b = b / np.linalg.norm(b)
    v = np.cross(a, b)
    c = float(np.dot(a, b))
    if np.linalg.norm(v) < 1e-9:
        return np.eye(3)
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k * (1.0 / (1.0 + c))

def segment_distance(p, a, b):
    ab = b - a
    t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-12), 0.0, 1.0)
    return np.linalg.norm(p - (a + t[:, None] * ab), axis=1), t

def weights_for(p, joints, tips):
    """Each place gets the bones nearest to it, the arms and legs only outside the trunk."""
    d = np.full((len(p), len(BONES)), np.inf)
    for i, b in enumerate(BONES):
        a = joints[b]
        e = joints[CHILD[b]] if b in CHILD else tips[b]
        d[:, i], _ = segment_distance(p, a, e)
    shoulder_x = (abs(joints['upper_arm_L'][0]) + abs(joints['upper_arm_R'][0])) / 2
    hip_y = joints['thigh_L'][1]
    in_trunk = np.abs(p[:, 0]) < shoulder_x - 0.025
    above_legs = p[:, 1] > hip_y + 0.02
    for i, b in enumerate(BONES):
        if b in CHAIN['arm_L'] + CHAIN['arm_R']:
            d[in_trunk & (p[:, 1] > hip_y), i] = np.inf
        if b in CHAIN['leg_L'] + CHAIN['leg_R']:
            d[above_legs, i] = np.inf
        if b in CHAIN['arm_L'] or b in CHAIN['leg_L']:
            d[p[:, 0] < 0.0, i] = np.inf
        if b in CHAIN['arm_R'] or b in CHAIN['leg_R']:
            d[p[:, 0] > 0.0, i] = np.inf
    w = 1.0 / (d + 0.012) ** 6
    w[~np.isfinite(d)] = 0.0
    order = np.argsort(-w, axis=1)[:, :4]
    top = np.take_along_axis(w, order, 1)
    top /= np.maximum(top.sum(1, keepdims=True), 1e-12)
    return order.astype(np.int32), top.astype(np.float32)

def bone_frames(joints, tips, girth):
    """For every bone: where it starts, where it ends."""
    return {b: (joints[b], joints[CHILD[b]] if b in CHILD else tips[b]) for b in BONES}

def pose(p, idx, w, src, dst, girth):
    """Moves every place from the BodyParts3D man's bones onto the game's: each bone turns, stretches along itself."""
    out = np.zeros_like(p)
    for i, b in enumerate(BONES):
        a, e = src[b]
        A, E = dst[b]
        R = rotation(e - a, E - A)
        axis = (e - a) / np.linalg.norm(e - a)
        long_ = np.linalg.norm(E - A) / np.linalg.norm(e - a)
        q = p - a
        along_ = (q @ axis)[:, None] * axis
        q = along_ * long_ + (q - along_) * girth
        moved = A + q @ R.T
        share = (w * (idx == i)).sum(1)
        out += moved * share[:, None]
    return out

def radial_table(mesh, a, e, rings=16, turns=24, lo=-0.2, hi=1.2):
    """How far the skin is from this bone, all round it: [rings, turns] in metres (0: nothing there)."""
    axis = (e - a) / np.linalg.norm(e - a)
    side = np.cross(axis, [0, 0, 1.0]) if abs(axis[2]) < 0.9 else np.cross(axis, [1.0, 0, 0])
    side /= np.linalg.norm(side)
    up = np.cross(axis, side)
    ts = np.linspace(lo, hi, rings)
    angles = np.linspace(0, 2 * np.pi, turns, endpoint=False)
    origins, dirs = [], []
    for t in ts:
        for ang in angles:
            origins.append(a + (e - a) * t)
            dirs.append(side * np.cos(ang) + up * np.sin(ang))
    origins = np.array(origins)
    dirs = np.array(dirs)
    r = nearest_hits(mesh.vertices[mesh.faces], origins, dirs)
    return r.reshape(rings, turns), (axis, side, up, ts, angles)

def nearest_hits(tri, origins, dirs, chunk=64):
    """Moller-Trumbore, all rays against all triangles: distance to the nearest hit, 0 for none."""
    v0 = tri[:, 0]
    e1 = tri[:, 1] - v0
    e2 = tri[:, 2] - v0
    out = np.zeros(len(origins))
    for s in range(0, len(origins), chunk):
        o = origins[s:s + chunk, None, :]
        d = dirs[s:s + chunk, None, :]
        p = np.cross(d, e2[None])
        det = (e1[None] * p).sum(-1)
        ok = np.abs(det) > 1e-12
        inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
        tv = o - v0[None]
        u = (tv * p).sum(-1) * inv
        q = np.cross(tv, e1[None])
        v = (d * q).sum(-1) * inv
        t = (e2[None] * q).sum(-1) * inv
        hit = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-4)
        t = np.where(hit, t, np.inf)
        best = t.min(1)
        out[s:s + chunk] = np.where(np.isfinite(best), best, 0.0)
    return out

def chain_mesh(body_verts, tris, idx, w, chain):
    ids = [BONES.index(b) for b in CHAIN[chain]]
    share = np.zeros(len(body_verts))
    for i in ids:
        share += (w * (idx == i)).sum(1)
    keep = share[tris].min(1) > 0.5
    return trimesh.Trimesh(body_verts, tris[keep], process=False)

def chain_of(b):
    for c, bones in CHAIN.items():
        if b in bones:
            return c

def sample(table, frame, a, e, p):
    """Skin distance from the bone at places p (bilinear in the table)."""
    axis, side, up, ts, angles = frame
    q = p - a
    t = (q @ axis) / np.linalg.norm(e - a)
    flat = q - (q @ axis)[:, None] * axis
    r = np.linalg.norm(flat, axis=1)
    ang = np.mod(np.arctan2(flat @ up, flat @ side), 2 * np.pi)
    fi = np.clip((t - ts[0]) / (ts[1] - ts[0]), 0, len(ts) - 1.001)
    fj = ang / (2 * np.pi) * len(angles)
    i0 = fi.astype(int)
    j0 = fj.astype(int) % len(angles)
    j1 = (j0 + 1) % len(angles)
    u = fi - i0
    v = fj - np.floor(fj)
    tv = table
    val = (tv[i0, j0] * (1 - u) * (1 - v) + tv[i0 + 1, j0] * u * (1 - v) + tv[i0, j1] * (1 - u) * v + tv[i0 + 1, j1] * u * v)
    return val, r, flat

def smooth_table(t):
    good = t > 0
    out = t.copy()
    for _ in range(3):
        n = (np.roll(out, 1, 1) + np.roll(out, -1, 1) + np.roll(out, 1, 0) + np.roll(out, -1, 0)) / 4
        out = np.where(good, out, n)
    s = (out * 2 + np.roll(out, 1, 1) + np.roll(out, -1, 1)) / 4
    return s

def fit(avatar, anatomy, bp_skin, bp_j):
    verts, tris, tissue, piece, names = anatomy
    g = Glb(os.path.join(GAME, 'people', avatar + '.glb'))
    jn, world = g.joints()
    rb = {n: world[i][:3, 3].astype(np.float64) for i, n in enumerate(jn)}
    body = g.body()
    body_v = body['POSITION'].astype(np.float64)
    body_t = body['INDICES'].astype(np.int64)
    body_idx = body['JOINTS_0'].astype(np.int32)
    body_w = body['WEIGHTS_0'].astype(np.float64)
    top = body_v[:, 1].max()

    tips_rb, tips_bp = {}, {}
    bp_top = bp_skin.vertices[:, 1].max()
    for side in 'LR':
        tips_rb['hand_' + side] = rb['hand_' + side] + (rb['hand_' + side] - rb['forearm_' + side]) * 0.7
        tips_bp['hand_' + side] = bp_j['hand_' + side] + (bp_j['hand_' + side] - bp_j['forearm_' + side]) * 0.7
        tips_rb['foot_' + side] = rb['foot_' + side] + np.array([0, -0.08, 0.17])
        tips_bp['foot_' + side] = bp_j['foot_' + side] + np.array([0, -0.06, 0.15])
    tips_rb['head'] = np.array([0, top, rb['head'][2]])
    tips_bp['head'] = np.array([0, bp_top, bp_j['_head'][2]])
    src = {b: (bp_j[b], bp_j[CHILD[b]] if b in CHILD else tips_bp[b]) for b in BONES}
    dst = {b: (rb[b], rb[CHILD[b]] if b in CHILD else tips_rb[b]) for b in BONES}
    girth = (rb['head'][1] - rb['pelvis'][1]) / (bp_j['head'][1] - bp_j['pelvis'][1])

    idx, w = weights_for(verts, bp_j, tips_bp)
    sidx, sw = weights_for(bp_skin.vertices, bp_j, tips_bp)
    posed = pose(verts, idx, w, src, dst, girth)
    skin_posed = trimesh.Trimesh(pose(bp_skin.vertices, sidx, sw, src, dst, girth), bp_skin.faces, process=False)

    out = np.zeros_like(posed)
    total = np.zeros(len(posed))
    for i, b in enumerate(BONES):
        share = (w * (idx == i)).sum(1)
        sel = share > 0.002
        if not sel.any():
            continue
        a, e = dst[b]
        chain = chain_of(b)
        mesh_rb = chain_mesh(body_v, body_t, body_idx, body_w, chain)
        mesh_bp = chain_mesh(skin_posed.vertices, skin_posed.faces, sidx, sw, chain)
        r_rb, frame = radial_table(mesh_rb, a, e)
        r_bp, _ = radial_table(mesh_bp, a, e)
        r_rb = smooth_table(r_rb)
        r_bp = smooth_table(r_bp)
        have, r, flat = sample(r_bp, frame, a, e, posed[sel])
        want, _, _ = sample(r_rb, frame, a, e, posed[sel])
        ok = (have > 0.01) & (want > 0.01)
        s = np.where(ok, want / np.maximum(have, 1e-6), 1.0)
        s = np.clip(s, 0.6, 1.6)
        u = np.clip(r / np.maximum(have, 1e-3), 0, 1.2)
        k = 0.35 + 0.65 * u * u
        new_r = r * (1 + (s - 1) * k)
        new_r = np.where(ok, np.minimum(new_r, np.maximum(want - 0.004, r * 0.6)), new_r)
        scale = np.where(r > 1e-6, new_r / np.maximum(r, 1e-6), 1.0)
        moved = posed[sel] - flat + flat * scale[:, None]
        out[sel] += moved * share[sel, None]
        total[sel] += share[sel]
    out = np.where(total[:, None] > 1e-6, out / np.maximum(total, 1e-6)[:, None], posed)
    out = contain(out, idx, body, body_idx, body_w)
    return out, idx, w, body_v, body_t

def contain(p, idx, body, body_idx, body_w, inside=0.004, k=8):
    """Last of all, nothing may come through the skin: a point outside it (or nearer than `inside`) is pushed back in.
    The skin it is measured against is that of its own part of the body (an arm, a leg, the trunk), so that a
    thigh does not push the other thigh about."""
    from scipy.spatial import cKDTree
    sv = body['POSITION'].astype(np.float64)
    sn = body['NORMAL'].astype(np.float64)
    dense = np.zeros((len(sv), len(BONES)))
    for c in range(4):
        np.add.at(dense, (np.arange(len(sv)), body_idx[:, c].astype(np.int64)), body_w[:, c])
    chain_id = {c: i for i, c in enumerate(CHAIN)}
    of_bone = np.array([chain_id[chain_of(b)] for b in BONES])
    skin_chain = of_bone[dense.argmax(1)]
    own_chain = of_bone[idx[:, 0]]
    out = p.copy()
    for _ in range(2):
        dist, near = cKDTree(sv).query(out, k=k)
        same = skin_chain[near] == own_chain[:, None]
        dist = np.where(same, dist, np.inf)
        first = np.argmin(dist, axis=1)
        ok = np.isfinite(dist[np.arange(len(out)), first])
        f = np.where(same, 1.0 / np.maximum(dist, 0.003) ** 2, 0.0)
        f /= np.maximum(f.sum(1, keepdims=True), 1e-12)
        n = np.einsum('nk,nkc->nc', f, sn[near])
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        s = sv[near[np.arange(len(out)), first]]
        d = ((out - s) * n).sum(1)
        move = ok & (d > -inside)
        out[move] -= n[move] * (d[move] + inside)[:, None]
        print('  pushed back inside:', int(move.sum()), 'points', flush=True)
    return out

def normals(v, t):
    n = np.zeros_like(v)
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    for k in range(3):
        np.add.at(n, t[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)

def like_the_skin(points, own_idx, own_w, k=8):
    """Bones, weights and the masks of the cuts for the insides of the reference avatar. Near the skin they are
    the skin's own, from its nearest points on the same part of the body (an arm, a leg, the trunk), so the insides
    bend exactly as the skin round them does and come off with it; deeper in they turn into the insides' own
    weights, which follow the bones."""
    from scipy.spatial import cKDTree
    body = Glb(os.path.join(GAME, 'people', REFERENCE + '.glb')).body()
    sv = body['POSITION'].astype(np.float64)
    dense = np.zeros((len(sv), len(BONES)))
    j = body['JOINTS_0'].astype(np.int64)
    for c in range(4):
        np.add.at(dense, (np.arange(len(sv)), j[:, c]), body['WEIGHTS_0'][:, c])
    chain_id = {c: i for i, c in enumerate(CHAIN)}
    of_bone = np.array([chain_id[chain_of(b)] for b in BONES])
    skin_chain = of_bone[dense.argmax(1)]
    own_chain = of_bone[own_idx[:, 0]]
    dist, near = cKDTree(sv).query(points, k=k)
    same = skin_chain[near] == own_chain[:, None]
    f = np.where(same, 1.0 / np.maximum(dist, 0.004) ** 2, 0.0)
    any_ = f.sum(1) > 0
    f = np.where(any_[:, None], f, 1.0 / np.maximum(dist, 0.004) ** 2)
    f /= f.sum(1, keepdims=True)
    skin_w = np.einsum('nk,nkb->nb', f, dense[near])
    own = np.zeros((len(points), len(BONES)))
    for c in range(4):
        np.add.at(own, (np.arange(len(points)), own_idx[:, c].astype(np.int64)), own_w[:, c])
    depth = np.where(same, dist, np.inf).min(1)
    depth = np.where(np.isfinite(depth), depth, dist[:, 0])
    near_skin = np.clip(1.0 - (depth - 0.015) / 0.035, 0.0, 1.0)[:, None]
    weights = skin_w * near_skin + own * (1 - near_skin)
    order = np.argsort(-weights, axis=1)[:, :4]
    top = np.take_along_axis(weights, order, 1)
    top /= np.maximum(top.sum(1, keepdims=True), 1e-12)
    head = np.einsum('nk,nk->n', f, body['TEXCOORD_3'][:, 1][near])
    limbs = np.einsum('nk,nkc->nc', f, np.concatenate([body['TEXCOORD_4'], body['TEXCOORD_5']], 1)[near])
    return order.astype(np.int32), top.astype(np.float32), head, limbs

def masks(idx, w):
    """CUSTOM1 of the people: arm L, arm R, leg L, leg R; and the head (with the neck) for CUSTOM0.w."""
    def share(bones):
        s = np.zeros(len(idx))
        for b in bones:
            s += (w * (idx == BONES.index(b))).sum(1)
        return s
    return share(['neck', 'head']), np.stack([share(CHAIN['arm_L']), share(CHAIN['arm_R']), share(CHAIN['leg_L']), share(CHAIN['leg_R'])], 1)

def marrow(verts, tris, tissue, piece, names):
    """A marrow cavity inside every long bone: the bone shrunk towards its own middle line."""
    long_bones = [i for i, n in enumerate(names) if any(k in n for k in ['femur', 'tibia', 'fibula', 'humerus', 'radius', 'ulna'])]
    add_v, add_t, add_p = [], [], []
    base = len(verts)
    for i in long_bones:
        sel = np.where(piece == i)[0]
        if len(sel) < 10:
            continue
        p = verts[sel]
        c = p.mean(0)
        u, s, vt = np.linalg.svd(p - c, full_matrices=False)
        axis = vt[0]
        q = p - c
        t = q @ axis
        flat = q - t[:, None] * axis
        lo, hi = t.min(), t.max()
        middle = np.clip((t - lo) / (hi - lo), 0, 1)
        shrink = 0.55 * (1 - 0.6 * (np.abs(middle - 0.5) * 2) ** 3)
        np_ = c + t[:, None] * axis * 0.92 + flat * shrink[:, None]
        remap = -np.ones(len(verts), np.int64)
        remap[sel] = np.arange(len(sel)) + base
        tt = tris[np.isin(tris, sel).all(1)]
        add_t.append(remap[tt])
        add_v.append(np_)
        add_p.append(np.full(len(sel), i))
        base += len(sel)
    if not add_v:
        return verts, tris, tissue, piece
    return (np.concatenate([verts] + add_v), np.concatenate([tris] + add_t), np.concatenate([tissue, np.full(base - len(verts), TISSUES.index('marrow'))]),
            np.concatenate([piece] + add_p))

def main():
    os.makedirs(OUT, exist_ok=True)
    verts, tris, tissue, piece, names = load_anatomy()
    verts, tris, tissue, piece = marrow(verts, tris, tissue, piece, names)
    anatomy = (verts, tris, tissue, piece, names)
    parts = pieces_by_name(names, piece[:len(piece)], verts)
    bp_j = bp_joints(parts)
    line = bp_j.pop('_spine')

    shares = {'spine': 0.173, 'chest': 0.618, 'neck': 0.908, 'head': 1.0}
    for b, s in shares.items():
        bp_j[b] = along(line, s)
    bp_j['_head'] = bp_j['head']
    d = np.load(os.path.join(SIMPLE, 'skin.npz'))
    bp_skin = trimesh.Trimesh(to_game(d['verts']), d['tris'][:, ::-1], process=False)
    avatars = sys.argv[1:] or sorted(os.path.basename(f)[:-4] for f in glob.glob(os.path.join(GAME, 'people', '*.glb')))

    ref, idx, w, _, _ = fit(REFERENCE, anatomy, bp_skin, bp_j)
    idx, w, head, limbs = like_the_skin(ref, idx, w)
    header = {'vertices': len(verts), 'triangles': len(tris), 'tissues': TISSUES, 'reference': REFERENCE, 'winding': 'godot',
              'credit': 'BodyParts3D, (c) The Database Center for Life Science, licensed under CC Attribution 4.0 International'}
    with open(os.path.join(OUT, 'base.bin'), 'wb') as f:
        h = json.dumps(header).encode()
        h += b' ' * (-len(h) % 4)
        f.write(np.uint32(len(h)).tobytes() + h)
        f.write(tris.astype(np.int32).tobytes())
        f.write(idx.astype(np.int32).tobytes())
        f.write(w.astype(np.float32).tobytes())
        f.write(ref.astype(np.float32).tobytes())
        f.write((-normals(ref, tris)).astype(np.float32).tobytes())
        f.write(limbs.astype(np.float32).tobytes())
        f.write(np.stack([head, tissue, piece, np.zeros(len(head))], 1).astype(np.float32).tobytes())

        for k, m in enumerate([head, limbs[:, 0], limbs[:, 1], limbs[:, 2], limbs[:, 3]]):
            keep = m[tris].max(1) > 0.2
            ids = np.unique(tris[keep])
            remap = -np.ones(len(verts), np.int64)
            remap[ids] = np.arange(len(ids))
            f.write(np.array([len(ids), int(keep.sum())], np.int32).tobytes())
            f.write(ids.astype(np.int32).tobytes())
            f.write(remap[tris[keep]].astype(np.int32).tobytes())
            print('part', k, len(ids), 'points', int(keep.sum()), 'triangles')
    print('base', len(verts), 'vertices', len(tris), 'triangles', flush=True)
    for avatar in avatars:
        out = ref if avatar == REFERENCE else fit(avatar, anatomy, bp_skin, bp_j)[0]
        with open(os.path.join(OUT, avatar + '.bin'), 'wb') as f:
            f.write((out - ref).astype(np.float16).tobytes())
        print(avatar, 'fitted, largest move from the reference', round(float(np.abs(out - ref).max()), 3), flush=True)

if __name__ == '__main__':
    main()
