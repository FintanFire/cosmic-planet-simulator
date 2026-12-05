# Build & normalize ALL 3D models for Cosmic Planet Simulator (Diep.io Edition) using Blender 5.3
import os
import zipfile
import shutil
import math
import bpy
import bmesh
from mathutils import Vector, Matrix

DL = r"C:\Users\Hani Ali\Downloads"
REPO = r"C:\Users\Hani Ali\Desktop\Cosmic Planet Simulator (Roblox)"
STAGING = os.path.join(REPO, "assets", "models", "_raw_build_tmp")
OUT_DIR = os.path.join(REPO, "assets", "models", "studio_import")
os.makedirs(STAGING, exist_ok=True)
os.makedirs(OUT_DIR, exist_ok=True)

# 1. Downloaded model extraction map: (target_name, zip_filename, internal_path, target_max_size)
DOWNLOAD_SPECS = [
    # All 9 Planets
    ("Planet_Terrestrial", "Ultimate Space Kit-zip.zip", "Planet-B7xd3SZq0z/Planet_1.fbx", 26.0),
    ("Planet_Oceanic", "Ultimate Space Kit-zip.zip", "Planet-rYguWNNPvA/Planet_2.fbx", 26.0),
    ("Planet_Volcanic", "Ultimate Space Kit-zip.zip", "Planet-EC1Lk2IamI/Planet_4.fbx", 26.0),
    ("Planet_Crystalline", "Ultimate Space Kit-zip.zip", "Planet/Planet_3.fbx", 26.0),
    ("Planet_Bioluminescent", "Ultimate Space Kit-zip.zip", "Planet/Planet_5.fbx", 26.0),
    ("Planet_GasGiant", "Ultimate Space Kit-zip.zip", "Planet-9g1aIbfR9Y/Planet_7.fbx", 28.0),
    ("Planet_CyberForge", "Ultimate Space Kit-zip.zip", "Planet/Planet_6.fbx", 26.0),
    ("Planet_CryoGlacial", "Ultimate Space Kit-zip.zip", "Planet-hKZtOOMadH/Planet_10.fbx", 26.0),
    ("Planet_BlackHole", "planets.zip", "Black hole/BlackHole.obj", 28.0),
    # Space Shapes (3 downloaded + 1 sculpted RogueCore)
    ("Shape_Meteorite", "kenney_space-kit.zip", "Models/GLTF format/meteor.glb", 13.0),
    ("Shape_CrystalComet", "kenney_space-kit.zip", "Models/GLTF format/meteor_detailed.glb", 15.0),
    ("Shape_NebulaGeode", "kenney_space-kit.zip", "Models/GLTF format/rock_crystalsLargeA.glb", 19.0),
    # Downloaded Drones (Starter + Tier 1 + downloaded Tier 2/3)
    ("BasicDrone", "kenney_space-kit.zip", "Models/GLTF format/craft_miner.glb", 4.6),
    ("RapidPulse", "kenney_space-kit.zip", "Models/GLTF format/craft_racer.glb", 4.8),
    ("TwinDrone", "kenney_space-kit.zip", "Models/GLTF format/craft_speederB.glb", 5.0),
    ("TripletDrone", "Upload-zip.zip", "Spaceship/Spaceship2.fbx", 5.4),
    ("HeavyCannon", "kenney_space-kit.zip", "Models/GLTF format/craft_cargoA.glb", 5.8),
    ("DestroyerDrone", "kenney_space-kit.zip", "Models/GLTF format/craft_cargoB.glb", 6.2),
    ("LongRangeScout", "kenney_space-kit.zip", "Models/GLTF format/craft_speederA.glb", 5.4),
    ("SniperDrone", "Starships.zip", "Spaceship-5nWeu4IQXVX/Lo_poly_Spaceship_01_by_Liz_Reddington.obj", 5.8),
    ("RangerDrone", "Upload-zip.zip", "Spaceship/Spaceship3.fbx", 6.0),
    ("SpreadShot", "kenney_space-kit.zip", "Models/GLTF format/craft_speederD.glb", 5.2),
    ("FlankDrone", "kenney_space-kit.zip", "Models/GLTF format/craft_speederC.glb", 5.4),
    ("PentaShotDrone", "Upload-zip.zip", "Spaceship/Spaceship4.fbx", 5.8),
    # Hub & Station Landmarks
    ("Hub_WarpGate", "kenney_space-kit.zip", "Models/GLTF format/gate_complex.glb", 90.0),
    ("Hub_DroneHangar", "kenney_space-kit.zip", "Models/GLTF format/hangar_roundGlass.glb", 48.0),
    ("SpaceStation", "space zone.zip", "International Space Station/InternationalSpaceStation.obj", 120.0),
]


def extract_downloads():
    zips = {}
    extracted = []
    for target_name, zname, internal_file, target_size in DOWNLOAD_SPECS:
        zpath = os.path.join(DL, zname)
        if not os.path.exists(zpath):
            print("MISSING ZIP:", zpath)
            continue
        if zname not in zips:
            zips[zname] = zipfile.ZipFile(zpath)
        zf = zips[zname]
        sub = os.path.join(STAGING, target_name)
        os.makedirs(sub, exist_ok=True)
        parent = os.path.dirname(internal_file)
        if internal_file not in zf.namelist():
            print("MISSING INTERNAL:", zname, internal_file)
            continue
        for n in zf.namelist():
            if n.endswith("/"):
                continue
            if n == internal_file or (os.path.dirname(n) == parent and n.lower().endswith((".mtl", ".png", ".jpg"))):
                with open(os.path.join(sub, os.path.basename(n)), "wb") as f:
                    f.write(zf.read(n))
        extracted.append((target_name, os.path.join(sub, os.path.basename(internal_file)), target_size))
    for zf in zips.values():
        zf.close()
    return extracted


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, metallic=0.2, roughness=0.45, emission=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        if "Metallic" in bsdf.inputs:
            bsdf.inputs["Metallic"].default_value = metallic
        if "Roughness" in bsdf.inputs:
            bsdf.inputs["Roughness"].default_value = roughness
        if emission > 0 and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = rgba
            bsdf.inputs["Emission Strength"].default_value = emission
    return mat


def join_center_scale_export(objs, target_name, target_size):
    if not objs:
        return False
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = target_name

    if obj.parent:
        bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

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
        apply_scale_options="FBX_SCALE_ALL",
        path_mode="COPY",
        embed_textures=True,
        use_mesh_modifiers=True,
        axis_forward="-Z",
        axis_up="Y",
    )
    print(f"EXPORTED: {target_name}.fbx ({len(obj.data.vertices)} verts)")
    return True


def import_and_export(target_name, src_path, target_size):
    clear_scene()
    ext = os.path.splitext(src_path)[1].lower()
    if ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=src_path)
    elif ext == ".obj":
        if hasattr(bpy.ops.wm, "obj_import"):
            bpy.ops.wm.obj_import(filepath=src_path)
        else:
            bpy.ops.import_scene.obj(filepath=src_path)
    elif ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=src_path)
    else:
        raise RuntimeError(f"Unsupported extension: {ext}")

    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    return join_center_scale_export(objs, target_name, target_size)


def add_prim(kind, name, loc, scale, rot=(0, 0, 0), mat=None, **kwargs):
    if kind == "cube":
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    elif kind == "cyl":
        bpy.ops.mesh.primitive_cylinder_add(vertices=kwargs.get("verts", 12), radius=0.5, depth=1.0, location=loc, rotation=rot)
    elif kind == "cone":
        bpy.ops.mesh.primitive_cone_add(vertices=kwargs.get("verts", 8), radius1=0.5, radius2=0.15, depth=1.0, location=loc, rotation=rot)
    elif kind == "ico":
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=kwargs.get("sub", 2), radius=0.5, location=loc, rotation=rot)
    elif kind == "torus":
        bpy.ops.mesh.primitive_torus_add(major_segments=20, minor_segments=8, major_radius=0.5, minor_radius=0.06, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    if mat:
        obj.data.materials.append(mat)
    return obj


def build_procedural_blender_models():
    # Common materials
    def mats():
        return {
            "dark": make_mat("DarkAlloy", (0.14, 0.17, 0.23, 1.0), metallic=0.6, roughness=0.35),
            "steel": make_mat("SteelTrim", (0.55, 0.62, 0.72, 1.0), metallic=0.5, roughness=0.3),
            "cyan": make_mat("CyanGlow", (0.18, 0.88, 1.0, 1.0), emission=2.0),
            "red": make_mat("CrimsonCore", (0.95, 0.22, 0.22, 1.0), emission=1.8),
            "amber": make_mat("HazardAmber", (1.0, 0.72, 0.15, 1.0), roughness=0.35),
            "purple": make_mat("VoidPurple", (0.72, 0.28, 1.0, 1.0), emission=2.0),
            "emerald": make_mat("RangerGreen", (0.22, 0.92, 0.58, 1.0), emission=1.6),
            "gold": make_mat("ApexGold", (1.0, 0.82, 0.24, 1.0), metallic=0.8, roughness=0.2),
        }

    # 1. Shape_RogueCore (Center Nest Alpha Pentagon Crystal Boss)
    clear_scene()
    m = mats()
    parts = [
        add_prim("ico", "BossCore", (0, 0, 0), (1.4, 1.4, 1.4), mat=m["purple"], sub=2),
        add_prim("ico", "ArmorShell", (0, 0, 0), (1.05, 1.05, 1.05), mat=m["dark"], sub=1),
        add_prim("torus", "RingA", (0, 0, 0), (2.2, 2.2, 1.2), rot=(0.55, 0.2, 0), mat=m["gold"]),
        add_prim("torus", "RingB", (0, 0, 0), (2.2, 2.2, 1.2), rot=(-0.55, -0.35, 0.4), mat=m["cyan"]),
    ]
    join_center_scale_export(parts, "Shape_RogueCore", 26.0)

    # 2. StickyBomb (Beveled C4 Mine with 4 gripping claws + top LED)
    clear_scene()
    m = mats()
    parts = [
        add_prim("cyl", "MineBody", (0, 0, 0), (1.4, 1.4, 0.65), mat=m["dark"], verts=8),
        add_prim("cyl", "HazardBand", (0, 0, 0.08), (1.48, 1.48, 0.22), mat=m["amber"], verts=8),
        add_prim("ico", "BombLED", (0, 0, 0.42), (0.55, 0.55, 0.45), mat=m["red"], sub=1),
    ]
    for a in range(4):
        ang = a * math.pi * 0.5 + 0.785
        cx, cy = math.cos(ang) * 0.78, math.sin(ang) * 0.78
        parts.append(add_prim("cone", f"Claw_{a}", (cx, cy, -0.25), (0.35, 0.35, 0.55), rot=(0.35 * math.sin(ang), -0.35 * math.cos(ang), 0), mat=m["steel"], verts=6))
    join_center_scale_export(parts, "StickyBomb", 2.4)

    # 3. StreamlinerDrone (Sleek elongated 5-step rapid barrel hull)
    clear_scene()
    m = mats()
    parts = [
        add_prim("cyl", "MainPod", (0, 0, 0.3), (1.4, 1.4, 1.2), rot=(math.pi * 0.5, 0, 0), mat=m["dark"], verts=12),
        add_prim("cube", "WingL", (-1.1, 0, 0.2), (1.2, 0.18, 0.9), mat=m["cyan"]),
        add_prim("cube", "WingR", (1.1, 0, 0.2), (1.2, 0.18, 0.9), mat=m["cyan"]),
    ]
    for step in range(5):
        w = 1.0 - step * 0.15
        parts.append(add_prim("cyl", f"StreamBarrel_{step}", (0, -0.5 - step * 0.38, 0), (w, w, 0.48), rot=(math.pi * 0.5, 0, 0), mat=m["steel"] if step % 2 == 0 else m["cyan"], verts=10))
    join_center_scale_export(parts, "StreamlinerDrone", 5.8)

    # 4. AnnihilatorDrone (Colossal Siege Cannon Hull)
    clear_scene()
    m = mats()
    parts = [
        add_prim("cube", "SiegeBody", (0, 0.4, 0), (2.2, 1.8, 1.3), mat=m["dark"]),
        add_prim("cube", "ArmorPlateL", (-1.35, 0.3, 0), (0.6, 1.6, 1.1), mat=m["steel"]),
        add_prim("cube", "ArmorPlateR", (1.35, 0.3, 0), (0.6, 1.6, 1.1), mat=m["steel"]),
        add_prim("cyl", "MegaBarrel", (0, -1.1, 0), (1.45, 1.45, 1.8), rot=(math.pi * 0.5, 0, 0), mat=m["dark"], verts=10),
        add_prim("cyl", "MegaMuzzle", (0, -2.05, 0), (1.6, 1.6, 0.35), rot=(math.pi * 0.5, 0, 0), mat=m["red"], verts=10),
        add_prim("ico", "ReactorCore", (0, 0.5, 0.72), (0.95, 0.95, 0.6), mat=m["red"], sub=1),
    ]
    join_center_scale_export(parts, "AnnihilatorDrone", 6.4)

    # 5. HybridDrone (Heavy Front Cannon + Rear Twin Auto-Drone Hangar Bay)
    clear_scene()
    m = mats()
    parts = [
        add_prim("cube", "HybridBody", (0, 0, 0), (2.0, 2.0, 1.1), mat=m["dark"]),
        add_prim("cyl", "FrontCannon", (0, -1.35, 0), (1.05, 1.05, 1.4), rot=(math.pi * 0.5, 0, 0), mat=m["steel"], verts=10),
        add_prim("cyl", "RearBayL", (-0.65, 1.1, 0.15), (0.55, 0.55, 0.9), rot=(math.pi * 0.5, 0, 0), mat=m["amber"], verts=8),
        add_prim("cyl", "RearBayR", (0.65, 1.1, 0.15), (0.55, 0.55, 0.9), rot=(math.pi * 0.5, 0, 0), mat=m["amber"], verts=8),
        add_prim("cube", "FinL", (-1.35, 0.2, 0), (0.8, 1.4, 0.2), mat=m["amber"]),
        add_prim("cube", "FinR", (1.35, 0.2, 0), (0.8, 1.4, 0.2), mat=m["amber"]),
    ]
    join_center_scale_export(parts, "HybridDrone", 6.2)

    # 6. StalkerDrone (Sleek Stealth Needle Sniper with Cloak Fins)
    clear_scene()
    m = mats()
    parts = [
        add_prim("cone", "StealthHull", (0, -0.4, 0), (1.4, 1.4, 2.4), rot=(math.pi * 0.5, 0, 0), mat=m["dark"], verts=4),
        add_prim("cyl", "LongSniperRail", (0, -2.0, 0), (0.35, 0.35, 2.2), rot=(math.pi * 0.5, 0, 0), mat=m["emerald"], verts=8),
        add_prim("cone", "CloakFinL", (-1.1, 0.5, 0), (0.9, 0.16, 1.7), rot=(math.pi * 0.5, 0, 0.35), mat=m["purple"], verts=4),
        add_prim("cone", "CloakFinR", (1.1, 0.5, 0), (0.9, 0.16, 1.7), rot=(math.pi * 0.5, 0, -0.35), mat=m["purple"], verts=4),
    ]
    join_center_scale_export(parts, "StalkerDrone", 6.2)

    # 7. OctoDrone (Symmetric 8-Barrel 360 Ring Hull)
    clear_scene()
    m = mats()
    parts = [
        add_prim("cyl", "OctoCore", (0, 0, 0), (1.8, 1.8, 0.9), mat=m["dark"], verts=8),
        add_prim("ico", "CenterDome", (0, 0, 0.55), (0.95, 0.95, 0.55), mat=m["amber"], sub=1),
    ]
    for b in range(8):
        ang = (b / 8.0) * math.pi * 2.0
        bx, by = math.cos(ang) * 1.15, math.sin(ang) * 1.15
        parts.append(add_prim("cyl", f"OctoBarrel_{b}", (bx, by, 0), (0.38, 0.38, 0.95), rot=(math.pi * 0.5, 0, ang - math.pi * 0.5), mat=m["steel"], verts=8))
    join_center_scale_export(parts, "OctoDrone", 6.0)

    # 8. StickyBomber, TrapperDrone, MegaC4Drone, ClusterSapperDrone
    bomber_configs = [
        ("StickyBomber", 1, "amber", 5.2),
        ("TrapperDrone", 1, "purple", 5.6),
        ("MegaC4Drone", 1, "red", 6.3),
        ("ClusterSapperDrone", 2, "gold", 6.1),
    ]
    for name, barrels, core_mat_key, sz in bomber_configs:
        clear_scene()
        m = mats()
        parts = [
            add_prim("cube", "BomberChassis", (0, 0.2, 0), (1.8, 1.8, 1.1), mat=m["dark"]),
            add_prim("cube", "SidePodL", (-1.15, 0.2, 0), (0.55, 1.5, 0.85), mat=m["amber"]),
            add_prim("cube", "SidePodR", (1.15, 0.2, 0), (0.55, 1.5, 0.85), mat=m["amber"]),
            add_prim("ico", "PayloadDome", (0, 0.25, 0.72), (1.05, 1.05, 0.65), mat=m[core_mat_key], sub=1),
        ]
        if barrels == 1:
            parts.append(add_prim("cone", "FlaredMortar", (0, -1.15, 0), (1.15, 1.15, 1.1), rot=(-math.pi * 0.5, 0, 0), mat=m["steel"], verts=8))
        else:
            parts.append(add_prim("cone", "MortarL", (-0.52, -1.15, 0), (0.75, 0.75, 1.1), rot=(-math.pi * 0.5, 0, 0), mat=m["steel"], verts=8))
            parts.append(add_prim("cone", "MortarR", (0.52, -1.15, 0), (0.75, 0.75, 1.1), rot=(-math.pi * 0.5, 0, 0), mat=m["steel"], verts=8))
        join_center_scale_export(parts, name, sz)


def main():
    extracted = extract_downloads()
    ok = 0
    for target_name, src_path, target_size in extracted:
        try:
            if import_and_export(target_name, src_path, target_size):
                ok += 1
        except Exception as e:
            print(f"ERROR on {target_name} ({src_path}): {e}")
    build_procedural_blender_models()
    if os.path.exists(STAGING):
        shutil.rmtree(STAGING, ignore_errors=True)
    print(f"COMPLETE: Exported {ok} downloaded models + 10 Blender-sculpted models into {OUT_DIR}")


if __name__ == "__main__":
    main()
