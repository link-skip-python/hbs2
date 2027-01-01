"""Run inside Blender (blender -b --factory-startup -P tools/anatomy/decimate_blender.py): every BodyParts3D piece in
tools/anatomy/classes.json is simplified to the triangle budget of its tissue and written to
RawAssets/bodyparts3d/simple/<tissue>.npz (vertices in mm, triangles, which piece each triangle belongs to)."""
import bpy, bmesh, json, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..', '..', 'RawAssets', 'bodyparts3d')
OBJ = os.path.join(ROOT, 'obj', 'isa_BP3D_4.0_obj_99')
OUT = os.path.join(ROOT, 'simple')
os.makedirs(OUT, exist_ok=True)

BUDGET = {'muscle': 120000, 'bone': 75000, 'artery': 26000, 'vein': 20000, 'brain': 30000, 'brain_white': 8000, 'lung': 16000,
          'gut': 16000, 'liver': 11000, 'heart': 11000, 'gland': 6000, 'cartilage': 6000, 'nerve': 5000, 'tendon': 9000,
          'tooth': 5000, 'airway': 6000, 'eye': 4000, 'bladder': 1200, 'cord': 2000, 'dura': 3000, 'kidney': 2500, 'tongue': 800,
          'skin': 60000}
classes = json.load(open(os.path.join(HERE, 'classes.json')))
only = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []

def faces_of(path):
    with open(path, errors='ignore') as f:
        return sum(1 for l in f if l.startswith('f '))

for tissue, budget in BUDGET.items():
    if only and tissue not in only:
        continue
    pieces = [fj for fj, v in classes.items() if v['tissue'] == tissue or (tissue == 'skin' and v['name'] == 'skin')]
    sizes = {fj: faces_of(os.path.join(OBJ, fj + '.obj')) for fj in pieces}
    total = sum(sizes.values())
    ratio = min(1.0, budget / max(total, 1))
    verts, tris, owner = [], [], []
    base = 0
    for n, fj in enumerate(pieces):
        bpy.ops.object.select_all(action='DESELECT')
        bpy.ops.wm.obj_import(filepath=os.path.join(OBJ, fj + '.obj'), forward_axis='Y', up_axis='Z')
        ob = bpy.context.selected_objects[0]
        r = max(ratio, min(1.0, 48.0 / max(sizes[fj], 1)))
        if r < 0.999:
            mod = ob.modifiers.new('d', 'DECIMATE')
            mod.ratio = r
            mod.use_collapse_triangulate = True
        dg = bpy.context.evaluated_depsgraph_get()
        me = ob.evaluated_get(dg).to_mesh()
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.05)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        v = np.array([tuple(x.co) for x in bm.verts], dtype=np.float32)
        t = np.array([[x.index for x in f.verts] for f in bm.faces], dtype=np.int32) if bm.faces else np.zeros((0, 3), np.int32)
        bm.free()
        ob.evaluated_get(dg).to_mesh_clear()
        bpy.data.objects.remove(ob, do_unlink=True)
        verts.append(v)
        tris.append(t + base)
        owner.append(np.full(len(t), n, np.int32))
        base += len(v)
    if verts:
        np.savez_compressed(os.path.join(OUT, tissue + '.npz'), verts=np.concatenate(verts), tris=np.concatenate(tris),
                            owner=np.concatenate(owner), pieces=np.array(pieces), names=np.array([classes[p]['name'] for p in pieces]))
    print(tissue, len(pieces), 'pieces', total, '->', sum(len(t) for t in tris), flush=True)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)
