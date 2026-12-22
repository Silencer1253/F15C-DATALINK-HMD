"""Every texture the plugin's panel models ask for is shipped in its Textures folder.

DCS looks textures up by name (no extension, any case) in the mounted texture
paths. A name that is not found leaves that material slot undefined: the 2.0
test builds drew the IEWS bezel with olive blotches because the F-15J IEWS
panel asks for f2_cockpit_mfd_ilm / f2_cockpit_mfd_roughmet, which no package
ships.

usage: python3 -I check_textures.py <plugin folder, e.g. .../Mods/tech/F15C_DL>
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "tools"))
import edm  # noqa: E402

plugin = sys.argv[1]
shipped = {os.path.splitext(n)[0].lower() for n in os.listdir(os.path.join(plugin, "Textures"))}
fails = 0
for name in sorted(os.listdir(os.path.join(plugin, "Shapes"))):
    if not name.lower().endswith(".edm"):
        continue
    m = edm.read(os.path.join(plugin, "Shapes", name))
    for mat in m["root"]["materials"]:
        for t in mat.get("TEXTURES", []):
            if t["name"].lower() in shipped:
                print(f"PASS {name}: {mat['NAME']} slot {t['index']} -> {t['name']}")
            else:
                print(f"FAIL {name}: {mat['NAME']} slot {t['index']} -> {t['name']} not in Textures/")
                fails += 1
# the two panel textures added for the IEWS bezel: black self-illumination and
# the roughness of the F-15J mod's own MFD bezel (15J_CMFD_rgh: AO 128, rough 127, metal 0)
from PIL import Image  # noqa: E402
import numpy as np  # noqa: E402
tex = os.path.join(plugin, "Textures")
ilm = np.asarray(Image.open(os.path.join(tex, "F15DL_IEWS_MFD_ILM.png")).convert("RGB"))
rm = np.asarray(Image.open(os.path.join(tex, "F15DL_IEWS_MFD_RoughMet.png")).convert("RGB"))
if ilm.max() == 0 and (rm.reshape(-1, 3) == (128, 127, 0)).all():
    print("PASS IEWS bezel ILM black, RoughMet 128/127/0")
else:
    print("FAIL IEWS bezel ILM / RoughMet contents")
    fails += 1
sys.exit(1 if fails else 0)
