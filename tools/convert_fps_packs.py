"""Turns the downloaded Sketchfab first-person packs (RawAssets/sketchfab, all CC-BY, see credits in
main.gd / RawAssets/sketchfab/credits.json) into game-ready binary glTF files in weapon/:

    weapon/fps_ak.glb      "FPS Character Animation Pack Ak-47" by Cristian David Duque Camacho
    weapon/fps_pistol.glb  "9mm Pistol | First Person Animations" by 1Matzh
    weapon/fps_rpg.glb     "RPG-7 Animations" by TheParaziT
    weapon/fps_handgun.glb "FPS Character Animation Pack Pistol" by Cristian David Duque Camacho
    weapon/fps_spas.glb    "FPS Character Animation Pack Saps-12" by Cristian David Duque Camacho
    weapon/fps_minigun.glb "Minigun M-134 | First Person Animations" by 1Matzh
    weapon/fps_fists.glb   "Fists (2025) | First Person Animations" by 1Matzh
    weapon/fps_sniper.glb  "FPS animations sniper rifle" by Cransh (rifle by Naches, arms by DJMaesen)
    weapon/fps_scorpion.glb "Scorpion | First Person Animations (2026 Remake)" by 1Matzh

What it does to each: drops what is not part of the arms and the gun (the skybox, the reticle, the sun, the
viewer cube), puts everything under one root node that scales it to metres, renames the clips to short names
the game looks for (idle, fire, reload, ...), shrinks the pictures to at most 2048 pixels (JPEG unless they
need their alpha) and packs it all into one .glb.

Run from the project folder:  python -I tools/convert_fps_packs.py
"""
import io
import json
import os
import struct
import sys

from PIL import Image

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(HERE, "RawAssets", "sketchfab")
OUT = os.path.join(HERE, "weapon")
MAX_SIZE = 2048

PACKS = {
    "fps_ak": {
        "src": "fps_ak47_pack",
        "scale": 1.0,
        "drop": [],
        "clips": {
            "RIG_UE5_Comando_AK_Equip": "draw",
            "RIG_UE5_Comando_AK_Aim_Fire": "aim_fire",
            "RIG_UE5_Comando_AK_Fire": "fire",
            "RIG_UE5_Comando_AK_Hold": "hold",
            "RIG_UE5_Comando_AK_Idle": "idle",
            "RIG_UE5_Comando_AK_Idle_Aim": "aim_idle",
            "RIG_UE5_Comando_AK_Reload": "reload",
            "RIG_UE5_Comando_AK_Walk": "walk",
            "RIG_UE5_Comando_AK_Walk_Aim": "aim_walk",
            "RIG_UE5_Comando_AK__Run": "run",
            "RIG_UE5_Comando_Natural_pose": None,
        },
    },
    "fps_pistol": {
        "src": "fps_pistol_9mm",
        "scale": 1.0,
        "drop": ["Skybox_Baked_1163", "Aim_1165"],
        "clips": {
            "Equip": "draw", "Idle": "idle", "Idle_2": "idle_2", "Walk": "walk", "Run": "run", "Fire": "fire",
            "Reload": "reload", "Reload_Empty": "reload_empty", "Inspect": "inspect", "Unequip": "holster",
        },
    },
    "fps_rpg": {
        "src": "fps_rpg7",
        "scale": 1.0,
        "drop": ["Sun", "Viewer_Cube"],
        "clips": {
            "MC_RPG7_inspect": "inspect", "MC_RPG7_show": "draw", "MC_RPG7_shoot": "fire",
            "MC_RPG7_shoot_dry": "fire_dry", "MC_RPG7_after_shoot": "after_fire", "MC_RPG7_reload": "reload",
            "MC_RPG7_idle": "idle", "MC_RPG7_ready_to_low": "lower", "MC_RPG7_hide": "holster",
            "MC_RPG7_walk_fwd_cycle": "walk", "MC_RPG7_walk_fwd_end": "walk_end",
            "MC_RPG7_walk_fwd_loop": "walk_fwd", "MC_RPG7_walk_fwd_start": "walk_start",
            "MC_RPG7_static_pose_empty": None,
        },
    },
    "fps_handgun": {
        "src": "fps_pistol_duque",
        "scale": 1.0,
        "drop": [],
        "clips": {
            "RIG_UE5_Comando_Equip": "draw", "RIG_UE5_Comando_Idle": "idle", "RIG_UE5_Comando_Aim_Idle": "aim_idle",
            "RIG_UE5_Comando_Walk": "walk", "RIG_UE5_Comando_Aim_Walk": "aim_walk", "RIG_UE5_Comando_Run": "run",
            "RIG_UE5_Comando_Aim_Fire": "aim_fire", "RIG_UE5_Comando_Fire": "fire", "RIG_UE5_Comando_Reload": "reload",
            "RIG_UE5_Comando_Change": "change", "RIG_UE5_Comando_Hold": "hold",
        },
    },
    "fps_spas": {
        "src": "fps_saps12",
        "scale": 1.0,
        "drop": [],
        "clips": {
            "RIG_UE5_Comando_Equip": "draw", "RIG_UE5_Comando_Idle": "idle", "RIG_UE5_Comando_Walk": "walk",
            "RIG_UE5_Comando_Fire": "fire", "RIG_UE5_Comando_Accion_Fire": "pump", "RIG_UE5_Comando_IdleToReload": "reload_start",
            "RIG_UE5_Comando_Reload": "reload", "RIG_UE5_Comando_ReloadToIdle": "reload_end", "RIG_UE5_Comando_Run": "run",
            "RIG_UE5_Comando_Hold": "hold",
        },
    },
    "fps_minigun": {
        "src": "fps_minigun",
        "scale": 1.0,
        "drop": ["Background"],
        "clips": {
            "rig|Equip": "draw", "rig|Idle": "idle", "rig|Walk": "walk", "rig|Sprint": "run", "rig|Fire_Start": "fire_start",
            "rig|Fire_Loop": "fire_loop", "rig|Fire_Stop": "fire_stop", "rig|Reload": "reload", "rig|Inspect": "inspect",
            "rig|Unequip": "holster",
        },
    },
    "fps_scorpion": {
        "src": "fps_scorpion",
        "scale": 1.0,
        "prune": True,
        "keep_bones": ["DEF-spine.006_027", "Changing_handle_0726", "Weapon_0725", "Camera_0733"],
        "drop": ["Skybox_Baked"],
        "clips": {
            "rig|Equip": "draw", "rig|Idle": "idle", "rig|Walk": "walk", "rig|Run": "run", "rig|Fire": "fire",
            "rig|Reload": "reload", "rig|Reload_Empty": "reload_empty", "rig|Inspect": "inspect", "rig|Unequip": "holster",
        },
    },
    "fps_knife": {
        "src": "fps_knife_b",
        "scale": 0.01,
        "drop": [],
        "clips": {"anims": "all"},
    },
    "fps_throw": {
        "src": "arms_throwing",
        "scale": 0.01,
        "drop": [],
        "clips": {},
    },
    "frag_grenade": {
        "src": "frag_grenade",
        "scale": 0.0216,
        "drop": [],
        "clips": {"Action": None, "EmptyAction": None},
    },
    "fps_fists": {
        "src": "fps_fists2025",
        "scale": 1.0,
        "drop": ["Background"],
        "clips": {
            "rig|Equip": "draw", "rig|Idle": "idle", "rig|Idle_Fidget": "idle_2", "rig|Walk": "walk", "rig|Sprint_Type_1": "run",
            "rig|Sprint_Type_2": "run_2", "rig|Punch_R": "punch_r", "rig|Punch_L": "punch_l", "rig|Block_Start": "block_start",
            "rig|Block_Loop": "block_loop", "rig|Block_Stop": "block_stop", "rig|Inspect": "inspect", "rig|Take_Start": "take_start",
            "rig|Take_Loop": "take_loop", "rig|Take_Stop": "take_stop", "rig|Unequip": "holster",
        },
    },
    "fps_sniper": {
        "src": "fps_sniper",
        "scale": 1.0,
        "drop": ["Sun"],
        "cut": [{"mesh": 1, "axis": 2, "above": 0.565}],
        "clips": {
            "Rig|SRifle_Idle": "idle", "Rig|SRifle_Walk": "walk", "Rig|SRifle_Shot_nosight": "fire",
            "Rig|SRifle_Shot_sight": "aim_fire", "Rig|SRifle_Reload": "reload", "Rig|SRifle_Reload_Full": "reload_empty",
        },
    },
}

def _read(g, blob, ai):
    """An accessor's values as tuples (floats or unsigned ints)."""
    a = g["accessors"][ai]
    v = g["bufferViews"][a["bufferView"]]
    n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
    f = {5126: "f", 5125: "I", 5123: "H", 5121: "B"}[a["componentType"]]
    size = struct.calcsize(f) * n
    off = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    step = v.get("byteStride", size)
    return [struct.unpack_from("<%d%s" % (n, f), blob, off + i * step) for i in range(a["count"])]

def _texture_refs(obj, found):
    """Every {"index": n} that is a texture reference inside a material."""
    if isinstance(obj, dict):
        for k, v in obj.items():
            if k.endswith("Texture") and isinstance(v, dict) and "index" in v:
                found.append(v)
            else:
                _texture_refs(v, found)
    elif isinstance(obj, list):
        for v in obj:
            _texture_refs(v, found)

def _rebind(g, blob):
    """Some packs keep their meshes in different units and let the skin's inverse bind matrices make up for it
    (the arms 100 times bigger than the gun, say). The glTF viewer copes; Godot does not and the arms come out
    huge or torn. So each skinned vertex is put where the skin puts it at rest, and every joint is bound where it
    stands at rest: the same look, with nothing left for an importer to get wrong."""
    import numpy as np
    nodes = g["nodes"]
    parent = {}
    for i, n in enumerate(nodes):
        for c in n.get("children", []):
            parent[c] = i

    def local(n):
        if "matrix" in n:
            return np.array(n["matrix"], dtype=np.float64).reshape(4, 4).T
        x, y, z, w = n.get("rotation", [0, 0, 0, 1])
        r = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                      [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                      [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
        m = np.eye(4)
        m[:3, :3] = r * np.array(n.get("scale", [1, 1, 1]))
        m[:3, 3] = n.get("translation", [0, 0, 0])
        return m

    cache = {}

    def world(i):
        if i not in cache:
            cache[i] = (world(parent[i]) if i in parent else np.eye(4)) @ local(nodes[i])
        return cache[i]

    def add(values, ctype, kind, target=None, minmax=False):
        data = np.ascontiguousarray(values, dtype=np.float32 if ctype == 5126 else np.uint32)
        while len(blob) % 4:
            blob.append(0)
        view = {"buffer": 0, "byteOffset": len(blob), "byteLength": data.nbytes}
        if target:
            view["target"] = target
        blob.extend(data.tobytes())
        g["bufferViews"].append(view)
        acc = {"bufferView": len(g["bufferViews"]) - 1, "componentType": ctype, "count": len(data), "type": kind}
        if minmax:
            acc["min"] = data.min(axis=0).tolist()
            acc["max"] = data.max(axis=0).tolist()
        g["accessors"].append(acc)
        return len(g["accessors"]) - 1

    def read(ai):
        a = g["accessors"][ai]
        v = np.array(_read(g, blob, ai), dtype=np.float64)
        if a.get("normalized"):
            v /= {5121: 255.0, 5123: 65535.0}[a["componentType"]]
        return v

    done = {}
    for n in nodes:
        if "mesh" not in n or "skin" not in n:
            continue
        skin = g["skins"][n["skin"]]
        ibm = np.array(_read(g, blob, skin["inverseBindMatrices"]), dtype=np.float64).reshape(-1, 4, 4).transpose(0, 2, 1)
        joints = np.array([world(j) for j in skin["joints"]]) @ ibm
        for prim in g["meshes"][n["mesh"]]["primitives"]:
            at = prim["attributes"]
            key = (at["POSITION"], at["JOINTS_0"], n["skin"])
            if key in done:
                at.update(done[key])
                continue
            pos = read(at["POSITION"])
            ids = read(at["JOINTS_0"]).astype(int)
            wts = read(at["WEIGHTS_0"])
            wts /= np.maximum(wts.sum(axis=1, keepdims=True), 1e-9)
            m = np.einsum("vk,vkij->vij", wts, joints[ids])
            new = {"POSITION": add(np.einsum("vij,vj->vi", m[:, :3, :3], pos) + m[:, :3, 3], 5126, "VEC3", 34962, True)}
            if "NORMAL" in at:
                nrm = np.einsum("vij,vj->vi", np.linalg.inv(m[:, :3, :3]).transpose(0, 2, 1), read(at["NORMAL"]))
                new["NORMAL"] = add(nrm / np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9), 5126, "VEC3", 34962)
            if "TANGENT" in at:
                t = read(at["TANGENT"])
                xyz = np.einsum("vij,vj->vi", m[:, :3, :3], t[:, :3])
                xyz /= np.maximum(np.linalg.norm(xyz, axis=1, keepdims=True), 1e-9)
                new["TANGENT"] = add(np.hstack([xyz, t[:, 3:4]]), 5126, "VEC4", 34962)
            at.update(new)
            done[key] = new
    for skin in g["skins"]:
        rest = np.array([np.linalg.inv(world(j)) for j in skin["joints"]]).transpose(0, 2, 1).reshape(-1, 16)
        skin["inverseBindMatrices"] = add(rest, 5126, "MAT4")
    print("rebound", len(done), "skinned primitives to their rest pose")

def _prune(g, blob):
    """Drops animation channels that only hold a bone where it stands at rest anyway (most of a big rig's bones,
    in every clip)."""
    nodes = g["nodes"]
    rest_of = {"translation": [0, 0, 0], "rotation": [0, 0, 0, 1], "scale": [1, 1, 1]}
    gone = 0
    for a in g.get("animations", []):
        keep = []
        for ch in a["channels"]:
            n = nodes[ch["target"]["node"]]
            path = ch["target"]["path"]
            sampler = a["samplers"][ch["sampler"]]
            if "matrix" in n or path not in rest_of or sampler.get("interpolation") == "CUBICSPLINE":
                keep.append(ch)
                continue
            rest = n.get(path, rest_of[path])
            values = _read(g, blob, sampler["output"])
            same = all(all(abs(v - r) < 1e-5 for v, r in zip(value, rest)) for value in values)
            if path == "rotation" and not same:
                same = all(all(abs(v + r) < 1e-5 for v, r in zip(value, rest)) for value in values)
            if same:
                gone += 1
            else:
                keep.append(ch)
        used = sorted({ch["sampler"] for ch in keep})
        remap = {old: new for new, old in enumerate(used)}
        a["samplers"] = [a["samplers"][i] for i in used]
        for ch in keep:
            ch["sampler"] = remap[ch["sampler"]]
        a["channels"] = keep
    print("pruned", gone, "animation channels that never leave the rest pose")

def _prune_helpers(g, blob, keep_names):
    """Drops the animation of bones that move no vertex and carry no bone that does (a rig's helpers), except the
    ones named (the eyes, parts of the gun the game follows)."""
    nodes = g["nodes"]
    parent = {}
    for i, n in enumerate(nodes):
        for c in n.get("children", []):
            parent[c] = i
    needed = {i for i, n in enumerate(nodes) if n.get("name") in keep_names}
    for n in nodes:
        if "mesh" not in n or "skin" not in n:
            continue
        joints = g["skins"][n["skin"]]["joints"]
        for p in g["meshes"][n["mesh"]]["primitives"]:
            ids = _read(g, blob, p["attributes"]["JOINTS_0"])
            wts = _read(g, blob, p["attributes"]["WEIGHTS_0"])
            for ji, wi in zip(ids, wts):
                for j, w in zip(ji, wi):
                    if w > 0:
                        needed.add(joints[j])
    for i in list(needed):
        while i in parent:
            i = parent[i]
            needed.add(i)
    gone = 0
    for a in g.get("animations", []):
        keep = [ch for ch in a["channels"] if ch["target"]["node"] in needed]
        gone += len(a["channels"]) - len(keep)
        used = sorted({ch["sampler"] for ch in keep})
        remap = {old: new for new, old in enumerate(used)}
        a["samplers"] = [a["samplers"][i] for i in used]
        for ch in keep:
            ch["sampler"] = remap[ch["sampler"]]
        a["channels"] = keep
    print("pruned", gone, "animation channels of helper bones")

def _compact(g, blob):
    """A new buffer with only the data something still uses."""
    used_acc = set()
    for m in g["meshes"]:
        for p in m["primitives"]:
            used_acc.update(p["attributes"].values())
            if "indices" in p:
                used_acc.add(p["indices"])
            for t in p.get("targets", []):
                used_acc.update(t.values())
    for sk in g.get("skins", []):
        if "inverseBindMatrices" in sk:
            used_acc.add(sk["inverseBindMatrices"])
    for a in g.get("animations", []):
        for smp in a["samplers"]:
            used_acc.update([smp["input"], smp["output"]])
    acc_list = sorted(used_acc)
    acc_map = {old: new for new, old in enumerate(acc_list)}
    accessors = [g["accessors"][i] for i in acc_list]

    out = bytearray()
    views = []
    comps = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT2": 4, "MAT3": 9, "MAT4": 16}
    for a in accessors:
        if "bufferView" not in a:
            continue
        old = g["bufferViews"][a["bufferView"]]
        size = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}[a["componentType"]] * comps[a["type"]]
        stride = old.get("byteStride", size)
        start = old.get("byteOffset", 0) + a.get("byteOffset", 0)
        while len(out) % 4:
            out.append(0)
        view = {"buffer": 0, "byteOffset": len(out), "byteLength": size * a["count"]}
        if "target" in old:
            view["target"] = old["target"]
        if stride == size:
            out += blob[start:start + size * a["count"]]
        else:
            for i in range(a["count"]):
                out += blob[start + i * stride:start + i * stride + size]
        a["bufferView"] = len(views)
        a.pop("byteOffset", None)
        views.append(view)
    for im in g.get("images", []):
        if "bufferView" in im:
            old = g["bufferViews"][im["bufferView"]]
            while len(out) % 4:
                out.append(0)
            start = old.get("byteOffset", 0)
            views.append({"buffer": 0, "byteOffset": len(out), "byteLength": old["byteLength"]})
            out += blob[start:start + old["byteLength"]]
            im["bufferView"] = len(views) - 1
    for m in g["meshes"]:
        for p in m["primitives"]:
            p["attributes"] = {k: acc_map[v] for k, v in p["attributes"].items()}
            if "indices" in p:
                p["indices"] = acc_map[p["indices"]]
            p["targets"] = [{k: acc_map[v] for k, v in t.items()} for t in p.get("targets", [])] or p.pop("targets", None)
            if p.get("targets") is None:
                p.pop("targets", None)
    for sk in g.get("skins", []):
        if "inverseBindMatrices" in sk:
            sk["inverseBindMatrices"] = acc_map[sk["inverseBindMatrices"]]
    for a in g.get("animations", []):
        for smp in a["samplers"]:
            smp["input"] = acc_map[smp["input"]]
            smp["output"] = acc_map[smp["output"]]
    g["accessors"] = accessors
    g["bufferViews"] = views
    blob[:] = out

def convert(out_name, pack):
    folder = os.path.join(RAW, pack["src"])
    g = json.load(open(os.path.join(folder, "scene.gltf"), encoding="utf-8"))
    assert len(g["buffers"]) == 1
    blob = bytearray(open(os.path.join(folder, g["buffers"][0]["uri"]), "rb").read())
    nodes = g["nodes"]

    if pack.get("rebind"):
        _rebind(g, blob)

    by_name = {n.get("name"): i for i, n in enumerate(nodes)}
    for name in pack["drop"]:
        gone = by_name[name]
        for n in nodes:
            if gone in n.get("children", []):
                n["children"].remove(gone)
        for s in g["scenes"]:
            if gone in s["nodes"]:
                s["nodes"].remove(gone)

    for cut in pack.get("cut", []):
        prim = g["meshes"][cut["mesh"]]["primitives"][0]
        pos = _read(g, blob, prim["attributes"]["POSITION"])
        acc = g["accessors"][prim["indices"]]
        idx = [i[0] for i in _read(g, blob, prim["indices"])]
        keep = []
        for t in range(0, len(idx), 3):
            tri = idx[t:t + 3]
            if not all(pos[i][cut["axis"]] > cut["above"] for i in tri):
                keep += tri
        while len(blob) % 4:
            blob.append(0)
        data = struct.pack("<%dI" % len(keep), *keep)
        g["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data), "target": 34963})
        blob += data
        g["accessors"].append({"bufferView": len(g["bufferViews"]) - 1, "componentType": 5125, "count": len(keep),
                               "type": "SCALAR", "max": [max(keep)], "min": [min(keep)]})
        prim["indices"] = len(g["accessors"]) - 1
        print("cut", (len(idx) - len(keep)) // 3, "triangles from mesh", cut["mesh"])

    root = {"name": "FpsRoot", "children": list(g["scenes"][0]["nodes"])}
    if pack["scale"] != 1.0:
        root["scale"] = [pack["scale"]] * 3
    nodes.append(root)
    g["scenes"] = [{"name": out_name, "nodes": [len(nodes) - 1]}]
    g["scene"] = 0

    kept = []
    for a in g.get("animations", []):
        new = pack["clips"].get(a.get("name"), a.get("name"))
        if new is None:
            continue
        a["name"] = new
        kept.append(a)
    g["animations"] = kept

    shown, todo = set(), list(g["scenes"][0]["nodes"])
    while todo:
        n = nodes[todo.pop()]
        if "mesh" in n:
            for p in g["meshes"][n["mesh"]]["primitives"]:
                shown.add(p.get("material", -1))
        todo += n.get("children", [])
    for i, m in enumerate(g["materials"]):
        if i not in shown:
            g["materials"][i] = {"name": m.get("name", "unused")}

    for m in g["materials"]:
        m.get("extensions", {}).pop("KHR_materials_specular", None)
        if "extensions" in m and not m["extensions"]:
            del m["extensions"]
    g.pop("extensionsUsed", None)
    refs = []
    _texture_refs(g["materials"], refs)
    used_tex = sorted({r["index"] for r in refs})
    tex_map = {old: new for new, old in enumerate(used_tex)}
    for r in refs:
        r["index"] = tex_map[r["index"]]
    textures = [g["textures"][i] for i in used_tex]
    used_img = sorted({t["source"] for t in textures})
    img_map = {old: new for new, old in enumerate(used_img)}
    for t in textures:
        t["source"] = img_map[t["source"]]
    g["textures"] = textures

    images = []
    for old in used_img:
        im = g["images"][old]
        path = os.path.join(folder, im["uri"].replace("%20", " "))
        pic = Image.open(path)
        pic.load()
        if max(pic.size) > MAX_SIZE:
            f = MAX_SIZE / max(pic.size)
            pic = pic.resize((max(1, round(pic.size[0] * f)), max(1, round(pic.size[1] * f))), Image.LANCZOS)
        alpha = pic.mode in ("RGBA", "LA") and pic.getchannel("A").getextrema()[0] < 250
        data = io.BytesIO()
        if alpha:
            pic.save(data, "PNG", optimize=True)
            mime = "image/png"
        else:
            pic.convert("RGB").save(data, "JPEG", quality=90)
            mime = "image/jpeg"
        while len(blob) % 4:
            blob.append(0)
        g["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data.getvalue())})
        blob += data.getvalue()
        name = os.path.splitext(os.path.basename(im["uri"]))[0]
        images.append({"name": name, "mimeType": mime, "bufferView": len(g["bufferViews"]) - 1})
    g["images"] = images
    if pack.get("prune"):
        _prune(g, blob)
        _prune_helpers(g, blob, set(pack.get("keep_bones", [])))
    _compact(g, blob)
    while len(blob) % 4:
        blob.append(0)
    g["buffers"] = [{"byteLength": len(blob)}]
    g.setdefault("asset", {})["generator"] = "HBS2 tools/convert_fps_packs.py"

    text = json.dumps(g, separators=(",", ":")).encode("utf-8")
    while len(text) % 4:
        text += b" "
    path = os.path.join(OUT, out_name + ".glb")
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(text) + 8 + len(blob)))
        f.write(struct.pack("<II", len(text), 0x4E4F534A))
        f.write(text)
        f.write(struct.pack("<II", len(blob), 0x004E4942))
        f.write(blob)
    print(path, round(os.path.getsize(path) / 1e6, 1), "MB,", len(images), "pictures,", [a["name"] for a in kept])

if __name__ == "__main__":
    for name in sys.argv[1:] or PACKS:
        convert(name, PACKS[name])
