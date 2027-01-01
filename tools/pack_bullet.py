"""Pack RawAssets/bullet (obj + textures from make_bullet.py) into weapon/bullet.glb, textures and UVs included."""
import numpy as np, trimesh
from PIL import Image
src = "RawAssets/bullet/"
mesh = trimesh.load(src + "bullet.obj", process=False, force="mesh")
rough = np.asarray(Image.open(src + "bullet_rough.png").convert("L"))
mr = np.zeros(rough.shape + (3,), np.uint8)
mr[..., 1] = rough
mr[..., 2] = 255
mat = trimesh.visual.material.PBRMaterial(
    name="bullet_copper",
    baseColorTexture=Image.open(src + "bullet_color.png").convert("RGB"),
    metallicRoughnessTexture=Image.fromarray(mr),
    normalTexture=Image.open(src + "bullet_normal.png").convert("RGB"),
    metallicFactor=1.0, roughnessFactor=1.0)
mesh.visual = trimesh.visual.TextureVisuals(uv=mesh.visual.uv, material=mat)
mesh.export("weapon/bullet.glb", include_normals=True)
print("verts", len(mesh.vertices), "bounds", mesh.bounds.round(4).tolist())
