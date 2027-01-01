"""Downloads CC-BY Sketchfab models (glTF) into RawAssets/sketchfab/<name>/ and records credits.
The API token is read from Easy3D's .env (SKETCHFAB_API_TOKEN); it is never printed."""
import io, json, os, sys, urllib.request, zipfile

ENV = r'C:\Users\bypassadmin\Downloads\New folder (3)\.env'
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'RawAssets', 'sketchfab')
MODELS = {
    'ak47_detailed': '5d08c2e227d04a0f87cd5a005e6b56d1',
    'ak47_parts': 'a1a1750320864923884608db5dc0ea33',
    'rpg7_detailed': '6c8683f0dbc04d75b610a2e656e639a8',
    'rpg7_free': '99c0af8a1803490a86edc48cd3bfc700',
    'knife_kabar': 'b3c3a8c7c28349268f6631567cf01d8a',
    'knife_survival': 'f088779fadce407483329b38685ea5d1',

    'fps_ak47_pack': 'b95778a564094fc3a49d1d6a3b6a30ab',
    'fps_ak74m': 'effd52406532433eaac9454740572c57',
    'fps_pistol_mg': '93e5143258aa48b4a20c836177969f34',
    'fps_pistol_9mm': 'c26d7f5aa72f4b01a6da4578caa8f07f',
    'fps_rpg7': 'f2bef085e0164a34a4b090c73dcdc3f5',

    'fps_pistol_duque': 'e2815a5bea3a4e3895b3c29a2586e671',
    'fps_saps12': '3e5ebbd4ace24f2e92eadb7252927b31',
    'fps_minigun': 'be0238198a6742faaac6055dd24ef90e',
    'fps_fists2025': 'c7e8f959c4094be991b02213d4e66c20',
    'fps_sniper': 'c15ae8393d824f5b929e3f69691cdd31',

    'fps_deagle': '09a213d8510a42d1b747135e85712eff',
    'fps_scorpion': 'f2bdfac775344004ad38d0318f0664a4',
    'fps_uzi': '73266e9f1eb949b69a3ab11d8f636048',
    'fps_fists2023': 'b178e95c4b7f4e95b52a12752aff57d0',
    'fps_ar15': 'e3b0951ec7a54de188f7fe3e6c38a9ad',
    'fps_xiri': '9c66f74e346e4c5e8b1d4e5fcddc8a37',
    'fps_mp7': '0a55689855594f2496c2debdb7e6f5bc',
    'fps_knife': '7bee900b43f24ed9b3d48304362d5599',
    'fps_knife_b': 'f3140db917cc43389c14b5b2536c1dc8',
    'arms_throwing': '1f9a5c717aae4d0f9b77232b7da4b875',
    'frag_grenade': '67dd45ac1a1c4c02bdc1ab8b1f3f4316',
}
token = next(l.split('=', 1)[1].strip().strip('"') for l in open(ENV) if l.startswith('SKETCHFAB_API_TOKEN='))
H = {'Authorization': 'Token ' + token, 'User-Agent': 'hbs2-asset-fetch'}

def get(url, headers=None):
    return urllib.request.urlopen(urllib.request.Request(url, headers=headers or {'User-Agent': 'hbs2-asset-fetch'}), timeout=300).read()

credits = {}
for name in sys.argv[1:] or MODELS:
    uid = MODELS[name]
    info = json.loads(get('https://api.sketchfab.com/v3/models/' + uid))
    d = os.path.join(OUT, name)
    if not os.path.isdir(d):
        dl = json.loads(get('https://api.sketchfab.com/v3/models/%s/download' % uid, H))
        z = zipfile.ZipFile(io.BytesIO(get(dl['gltf']['url'])))
        os.makedirs(d)
        for m in z.infolist():
            if '..' in m.filename or m.filename.startswith(('/', '\\')):
                continue
            z.extract(m, d)
    credits[name] = {'title': info['name'], 'author': info['user']['displayName'], 'url': info['viewerUrl'],
                     'license': info['license']['label']}
    print(name, '|', info['name'], '|', info['user']['displayName'], '|', info['license']['label'], '|', sum(len(f) for _, _, f in os.walk(d)), 'files')
cp = os.path.join(OUT, 'credits.json')
old = json.load(open(cp)) if os.path.exists(cp) else {}
old.update(credits)
json.dump(old, open(cp, 'w'), indent=1)
