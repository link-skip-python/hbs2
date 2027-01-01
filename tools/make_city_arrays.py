"""Packs the city's wall textures into 4x4 sheets that Godot imports as texture arrays (one layer per tile),
so every building in the city draws with one material. Run from the project folder: python tools/make_city_arrays.py
The order of LAYERS is the layer number city/kit.gd uses."""
import os
from PIL import Image

LAYERS = [
    "city/large_red_bricks", "city/brick_wall_10", "ph/brick_wall_001", "city/white_plaster_02",
    "city/beige_wall_001", "ph/painted_plaster_wall", "city/concrete_wall_008", "ph/concrete",
    "city/rectangular_facade_tiles", "city/concrete_tile_facade", "city/white_stucco", "city/yellow_plaster",
    "city/corrugated_iron", "city/rusty_corrugated_iron", "city/tarred_gravel", "city/container_side",
]
SIZE = 2048
IMPORT = """[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
slices/horizontal=4
slices/vertical=4
"""

os.makedirs("city/arrays", exist_ok=True)
for kind, out in (("diff", "walls_albedo"), ("nor_gl", "walls_normal"), ("arm", "walls_arm")):
    sheet = Image.new("RGB", (SIZE * 4, SIZE * 4))
    for i, name in enumerate(LAYERS):
        tile = Image.open(f"textures/{name}_{kind}.jpg").convert("RGB")
        if tile.size != (SIZE, SIZE):
            tile = tile.resize((SIZE, SIZE), Image.LANCZOS)
        sheet.paste(tile, ((i % 4) * SIZE, (i // 4) * SIZE))
    path = f"city/arrays/{out}.jpg"
    sheet.save(path, quality=93)
    with open(path + ".import", "w") as f:
        f.write(IMPORT)
    print(path, os.path.getsize(path) // 1024 // 1024, "MB")
