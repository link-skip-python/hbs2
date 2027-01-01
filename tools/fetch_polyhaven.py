"""Download Poly Haven models (CC0) as glTF with 1k textures into city/furniture/<id>/.

    python tools/fetch_polyhaven.py sofa_02 Television_01 ...

Poly Haven's API: https://api.polyhaven.com/files/<id> lists each resolution's glTF file and the
textures it includes. No key needed.
"""
import json
import os
import sys
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "city", "furniture")
AGENT = {"User-Agent": "hbs2-asset-fetch"}

def get(url: str) -> bytes:
    with urllib.request.urlopen(urllib.request.Request(url, headers=AGENT), timeout=60) as r:
        return r.read()

def fetch(asset: str, res: str = "1k") -> None:
    files = json.loads(get("https://api.polyhaven.com/files/" + asset))
    gltf = files["gltf"].get(res) or files["gltf"][sorted(files["gltf"])[0]]
    entry = gltf["gltf"]
    folder = os.path.join(OUT, asset)
    os.makedirs(folder, exist_ok=True)
    name = os.path.basename(entry["url"])
    with open(os.path.join(folder, name), "wb") as f:
        f.write(get(entry["url"]))
    for rel, inc in entry.get("include", {}).items():
        path = os.path.normpath(os.path.join(folder, rel))
        if not path.startswith(os.path.normpath(folder)):
            continue
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(get(inc["url"]))
    print("ok", asset, name)

if __name__ == "__main__":
    for a in sys.argv[1:]:
        try:
            fetch(a)
        except Exception as e:
            print("FAILED", a, e)
