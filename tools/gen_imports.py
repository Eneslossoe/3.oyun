#!/usr/bin/env python3
"""Karakter/animasyon GLB dosyaları için Godot .import dosyalarını üretir (BoneMap retarget)."""
import os, glob
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def write(path, importer, rtype, bonemap, extra=""):
    rel = "res://" + os.path.relpath(path, ROOT)
    with open(path + ".import", "w") as f:
        f.write(f'''[remap]

importer="{importer}"
importer_version=1
type="{rtype}"

[deps]

source_file="{rel}"

[params]

{extra}_subresources={{
"nodes": {{
"PATH:Armature/Skeleton3D": {{
"retarget/bone_map": Resource("res://assets/retarget/{bonemap}")
}}
}}
}}
''')
for p in glob.glob(os.path.join(ROOT, "assets/models/chars/*.glb")):
    write(p, "scene", "PackedScene", "bonemap_meshy.tres", "meshes/generate_lods=true\nmeshes/create_shadow_meshes=true\n")
for p in glob.glob(os.path.join(ROOT, "assets/anims/m_*.glb")):
    write(p, "animation_library", "AnimationLibrary", "bonemap_meshy.tres")
for p in glob.glob(os.path.join(ROOT, "assets/anims/ual_*.glb")):
    write(p, "animation_library", "AnimationLibrary", "bonemap_ual.tres")
print("ok")
