"""Sorts every BodyParts3D piece (RawAssets/bodyparts3d) into a tissue, for gore/anatomy: writes tools/anatomy/classes.json.
BodyParts3D, (c) The Database Center for Life Science, CC BY 4.0."""
import collections, json, os, sys

ROOT = os.path.join(os.path.dirname(__file__), '..', '..', 'RawAssets', 'bodyparts3d')
OBJ = os.path.join(ROOT, 'obj', 'isa_BP3D_4.0_obj_99')

TISSUES = [
    ('skip', ['skin', 'hair', 'retina', 'choroid', 'ciliaris', 'ventricle of brain', 'lateral ventricle', 'fourth ventricle',
              'third ventricle', 'choroid plexus', 'suspensory ligament of', 'inner ear', 'cochlea', 'labyrinth', 'ossicle',
              'vestibul', 'semicircular']),
    ('kidney', ['kidney', 'renal pelvis', 'renal papilla', 'renal pyramid', 'renal cortex', 'nephr']),
    ('tooth', ['tooth', 'incisor', 'canine', 'premolar', 'molar']),
    ('eye', ['sclera', 'cornea', 'vitreous', 'lens', 'eyeball', 'iris']),
    ('cord', ['spinal cord', 'medulla oblongata', 'cauda equina']),
    ('brain_white', ['white matter', 'corpus callosum', 'internal capsule', 'fornix', 'peduncle', 'commissure', 'pons']),
    ('brain', ['gyrus', 'lobule', 'lobe of cerebr', 'cerebellum', 'cerebral', 'brain', 'midbrain', 'putamen', 'globus pallidus',
               'caudate nucleus', 'thalamus', 'hypothalamus', 'amygdala', 'hippocampus', 'insula', 'cortex', 'telencephalon',
               'diencephalon', 'metencephalon', 'neuraxis', 'septum pellucidum', 'olfactory bulb', 'pineal', 'pituitary', 'occipital lobe',
               'frontal lobe', 'parietal lobe', 'temporal lobe', 'orbital gyrus', 'claustrum', 'nucleus']),
    ('dura', ['dura mater', 'falx', 'tentorium', 'arachnoid']),
    ('heart', ['ventricle', 'atrium', 'heart', 'myocardium', 'leaflet', 'cusp', 'papillary', 'trabecula', 'septum of heart',
               'interventricular', 'interatrial', 'chordae']),
    ('lung', ['lobe of lung', 'lung', 'pulmonary segment', 'bronchopulmonary', 'segmental bronchial tree', 'lingular bronchial tree']),
    ('airway', ['bronch', 'trachea', 'larynx', 'laryngeal cartilage', 'epiglott', 'thyroid cartilage', 'cricoid', 'arytenoid']),
    ('liver', ['liver', 'hepat', 'gallbladder', 'bile']),
    ('gut', ['stomach', 'intestin', 'duoden', 'jejun', 'ileum', 'colon', 'caecum', 'cecum', 'rectum', 'appendix', 'esophag',
             'oesophag', 'pharynx', 'taenia', 'sigmoid', 'anal canal']),
    ('fatty', ['mesentery', 'omentum', 'mesocolon', 'fat body', 'peritoneum']),
    ('gland', ['lacrimal', 'gingiva', 'epididymis', 'deferent duct', 'penis', 'cavernous', 'pancreatic duct', 'pancreas', 'spleen', 'thyroid gland', 'parathyroid', 'adrenal', 'suprarenal', 'thymus', 'salivary', 'parotid',
               'submandibular gland', 'sublingual gland', 'prostate', 'testis', 'seminal', 'lymph']),
    ('bladder', ['urinary bladder', 'ureter', 'urethra']),
    ('tongue', ['tongue']),
    ('cartilage', ['cartilage', 'meniscus', 'intervertebral disc', 'intervertebral disk', 'articular disk', 'nucleus pulposus', 'annulus fibrosus', 'symphysis']),
    ('tendon', ['tendon', 'ligament', 'aponeurosis', 'fascia', 'tract', 'membrane', 'retinaculum', 'raphe', 'sheath', 'capsule',
                'linea alba']),
    ('artery', ['artery', 'aorta', 'arterial', 'arteries', 'trunk of arter']),
    ('vein', ['vein', 'vena', 'venous', 'veins', 'sinus']),
    ('nerve', ['nerve', 'plexus', 'ganglion']),
    ('bone', ['bone', 'vertebra', 'rib', 'sternum', 'skull', 'cranium', 'mandible', 'maxilla', 'clavicle', 'scapula', 'humerus',
              'radius', 'ulna', 'femur', 'tibia', 'fibula', 'patella', 'pelvis', 'sacrum', 'coccyx', 'phalanx', 'metacarpal',
              'metatarsal', 'carpal', 'tarsal', 'calcaneus', 'talus', 'hyoid', 'atlas', 'axis', 'ilium', 'ischium', 'pubis']),
    ('muscle', ['muscle', 'muscul', 'head of', 'part of', 'belly of', 'biceps', 'triceps', 'deltoid', 'pectoralis', 'trapezius',
                'vastus', 'rectus', 'gluteus', 'soleus', 'gastrocnemius', 'sartorius', 'gracilis', 'adductor', 'abductor', 'flexor',
                'extensor', 'levator', 'oblique', 'serratus', 'latissimus', 'diaphragm', 'pubococcygeus', 'iliococcygeus',
                'puborectalis', 'cricothyroid', 'masseter', 'temporalis', 'platysma', 'sphincter', 'constrictor']),
]

rows = [l.rstrip('\n').split('\t') for l in open(os.path.join(ROOT, 'isa_element_parts.txt'), encoding='utf-8')][1:]
by = collections.defaultdict(set)
of = collections.defaultdict(set)
for cid, name, fj in rows:
    by[name].add(fj)
    of[fj].add(name)

def own(fj):
    return min(of[fj], key=lambda n: (len(by[n]), n))

def tissue(fj):
    names = sorted(of[fj], key=lambda n: len(by[n]))
    first = names[0].lower()
    for t, words in TISSUES[:2] + [x for x in TISSUES if x[0] in ('kidney', 'eye', 'cord', 'brain_white', 'brain', 'dura', 'heart',
                                                                   'lung', 'airway', 'liver', 'gut', 'fatty', 'gland', 'bladder', 'tongue')]:
        if any(w in first for w in words) and not (t == 'heart' and 'muscle organ' not in of[fj] and 'ventricle' in first and 'brain' in ' '.join(of[fj])):
            return t

    for big, t in (('intervertebral disk', 'cartilage'), ('cartilage organ', 'cartilage'), ('bone organ', 'bone'), ('muscle organ', 'muscle'),
                   ('artery', 'artery'), ('vein', 'vein')):
        if big in of[fj] or any(big in n for n in names[:1]):
            return t
    for n in names:
        low = n.lower()
        for t, words in TISSUES:
            if any(w in low for w in words):
                return t
    return 'other'

def faces(fj):
    with open(os.path.join(OBJ, fj + '.obj'), errors='ignore') as f:
        return sum(1 for l in f if l.startswith('f '))

out = {}
count = collections.Counter()
tris = collections.Counter()
for fj in sorted(of):
    if not os.path.exists(os.path.join(OBJ, fj + '.obj')):
        continue
    t = tissue(fj)
    out[fj] = {'tissue': t, 'name': own(fj)}
    count[t] += 1
    tris[t] += faces(fj)
json.dump(out, open(os.path.join(os.path.dirname(__file__), 'classes.json'), 'w'), indent=0)
for t, n in count.most_common():
    print(f'{t:12s} {n:5d} pieces {tris[t]:9d} tris')
if '-v' in sys.argv:
    for fj, v in out.items():
        if v['tissue'] == sys.argv[-1]:
            print(v['name'])
    sys.exit()
