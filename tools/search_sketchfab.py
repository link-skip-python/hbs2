"""Lists downloadable, animated, CC-licensed Sketchfab models: python tools/search_sketchfab.py "query" [more queries]."""
import json, sys, urllib.parse, urllib.request

for q in sys.argv[1:]:
    url = "https://api.sketchfab.com/v3/search?" + urllib.parse.urlencode(
        {"type": "models", "q": q, "downloadable": "true", "animated": "true", "count": 24, "sort_by": "-likeCount"})
    data = json.load(urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "hbs2-asset-search"})))
    print("==", q)
    for m in data.get("results", []):
        lic = (m.get("license") or {}).get("label", "?")
        print(f"  {m['uid']}  {m.get('animationCount', 0):>3} anims  {m.get('faceCount', 0):>7} tris  {lic:28.28}  {m['name'][:60]}  by {m['user']['username']}")
