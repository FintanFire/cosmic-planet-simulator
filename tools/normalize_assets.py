# Normalize curated downloaded 3D models using Blender 5.3 headless Python
# Run with: blender.exe --background --python normalize_assets.py
import os
import sys
import bpy
from mathutils import Vector

REPO_ROOT = r"C:\Users\Hani Ali\Desktop\Cosmic Planet Simulator (Roblox)"
STAGING_RAW = os.path.join(REPO_ROOT, "assets", "models", "_raw_staging")
OUT_DIR = os.path.join(REPO_ROOT, "assets", "models", "studio_import")
os.makedirs(OUT_DIR, exist_ok=True)

# (target_name, relative_source_path, target_max_dimension)
ASSETS = [
    ("BasicDrone", r"BasicDrone\craft_miner.glb", 4.5),
    ("RapidPulse", r"RapidPulse\craft_racer.glb", 4.8),
    ("HeavyCannon", r"HeavyCannon\craft_cargoA.glb", 5.8),
    ("LongRangeScout", r"LongRangeScout\craft_speederA.glb", 5.5),
    ("SpreadShot", r"SpreadShot\craft_speederD.glb", 5.2),
    ("Asteroid_Standard", r"Asteroid_Standard\meteor_detailed.glb", 16.0),
    ("Asteroid_Crystal", r"Asteroid_Crystal\rock_crystalsLargeA.glb", 18.0),
    ("Planet_Terrestrial", r"Planet_Terrestrial\Planet_1.fbx", 26.0),
    ("Planet_Volcanic", r"Planet_Volcanic\Planet_4.fbx", 26.0),
    ("Planet_GasGiant", r"Planet_GasGiant\Planet_7.fbx", 28.0),
    ("Planet_CryoGlacial", r"Planet_CryoGlacial\Planet_10.fbx", 26.0),
    ("Planet_BlackHole", r"Planet_BlackHole\BlackHole.obj", 28.0),
    ("Hub_WarpGate", r"Hub_WarpGate\gate_complex.glb", 90.0),
    ("Hub_DroneHangar", r"Hub_DroneHangar\hangar_roundGlass.glb", 48.0),
    ("SpaceStation", r"SpaceStation\InternationalSpaceStation.obj", 120.0),
]

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def import_model(filepath):
    ext = os.path.splitext(filepath)[1].lower()
    if ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=filepath)
    elif ext == ".obj":
        if hasattr(bpy.ops.wm, "obj_import"):
            bpy.ops.wm.obj_import(filepath=filepath)
        else:
            bpy.ops.import_scene.obj(filepath=filepath)
    elif ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=filepath)
    else:
        raise RuntimeError(f"Unsupported extension: {ext}")

def normalize_and_export(target_name, src_path, target_size):
    clear_scene()
    import_model(src_path)

    objs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    if not objs:
        print(f"WARN: No mesh objects in {src_path}")
        return False

    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = target_name

    # Clear parent and apply rotation/scale
    if obj.parent:
        bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    # Center bounding box at world origin (0, 0, 0)
    bbox = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
    min_v = Vector((min(v.x for v in bbox), min(v.y for v in bbox), min(v.z for v in bbox)))
    max_v = Vector((max(v.x for v in bbox), max(v.y for v in bbox), max(v.z for v in bbox)))
    center = (min_v + max_v) * 0.5
    dims = max_v - min_v
    max_dim = max(dims.x, dims.y, dims.z)

    scale_factor = (target_size / max_dim) if max_dim > 1e-5 else 1.0
    obj.location -= center
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    obj.scale = (scale_factor, scale_factor, scale_factor)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    out_path = os.path.join(OUT_DIR, f"{target_name}.fbx")
    bpy.ops.export_scene.fbx(
        filepath=out_path,
        use_selection=True,
        apply_scale_options='FBX_SCALE_ALL',
        path_mode='COPY',
        embed_textures=True,
        use_mesh_modifiers=True,
        axis_forward='-Z',
        axis_up='Y',
    )
    print(f"EXPORTED OK: {out_path} (scale {scale_factor:.4f}, verts {len(obj.data.vertices)})")
    return True

def main():
    ok_count = 0
    for target_name, rel_src, target_size in ASSETS:
        src_path = os.path.join(STAGING_RAW, rel_src)
        if not os.path.exists(src_path):
            print(f"MISSING SRC: {src_path}")
            continue
        try:
            if normalize_and_export(target_name, src_path, target_size):
                ok_count += 1
        except Exception as e:
            print(f"ERROR exporting {target_name}: {e}")
    print(f"DONE: {ok_count}/{len(ASSETS)} normalized models exported to {OUT_DIR}")

if __name__ == "__main__":
    main()
