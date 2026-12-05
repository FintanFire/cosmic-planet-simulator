# Builds progressive Diep.io Drone evolution families plus 3D Sun and Star models using Blender 5.3
import os
import math
import bpy
from mathutils import Vector

REPO = r"C:\Users\Hani Ali\Desktop\Cosmic Planet Simulator (Roblox)"
OUT_DIR = os.path.join(REPO, "assets", "models", "studio_import")
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, metallic=0.25, roughness=0.42, emission=0.0):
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


def add_prim(kind, name, loc, scale, rot=(0, 0, 0), mat=None, **kwargs):
    if kind == "cube":
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    elif kind == "cyl":
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=kwargs.get("verts", 12),
            radius=0.5,
            depth=1.0,
            location=loc,
            rotation=rot,
        )
    elif kind == "cone":
        bpy.ops.mesh.primitive_cone_add(
            vertices=kwargs.get("verts", 10),
            radius1=kwargs.get("r1", 0.5),
            radius2=kwargs.get("r2", 0.18),
            depth=1.0,
            location=loc,
            rotation=rot,
        )
    elif kind == "ico":
        bpy.ops.mesh.primitive_ico_sphere_add(
            subdivisions=kwargs.get("sub", 2),
            radius=0.5,
            location=loc,
            rotation=rot,
        )
    elif kind == "torus":
        bpy.ops.mesh.primitive_torus_add(
            major_segments=kwargs.get("maj", 24),
            minor_segments=kwargs.get("min", 8),
            major_radius=0.5,
            minor_radius=kwargs.get("minor_r", 0.06),
            location=loc,
            rotation=rot,
        )
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    if mat:
        obj.data.materials.append(mat)
    return obj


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


def make_palette():
    return {
        "hull_dark": make_mat("HullDark", (0.14, 0.17, 0.24, 1.0), metallic=0.55, roughness=0.35),
        "hull_mid": make_mat("HullMid", (0.28, 0.34, 0.44, 1.0), metallic=0.45, roughness=0.35),
        "steel": make_mat("SteelBarrel", (0.58, 0.65, 0.76, 1.0), metallic=0.65, roughness=0.28),
        "cyan": make_mat("CyanArmor", (0.14, 0.85, 1.0, 1.0), metallic=0.3, roughness=0.3, emission=1.2),
        "cyan_glow": make_mat("CyanGlow", (0.45, 0.96, 1.0, 1.0), emission=2.4),
        "crimson": make_mat("CrimsonArmor", (0.94, 0.24, 0.24, 1.0), metallic=0.35, roughness=0.32),
        "crimson_glow": make_mat("CrimsonGlow", (1.0, 0.42, 0.18, 1.0), emission=2.4),
        "emerald": make_mat("EmeraldArmor", (0.18, 0.88, 0.56, 1.0), metallic=0.35, roughness=0.3),
        "emerald_glow": make_mat("EmeraldGlow", (0.38, 1.0, 0.68, 1.0), emission=2.2),
        "violet": make_mat("StealthViolet", (0.58, 0.28, 0.95, 1.0), metallic=0.4, roughness=0.3),
        "amber": make_mat("AmberArmor", (1.0, 0.72, 0.14, 1.0), metallic=0.3, roughness=0.32),
        "amber_glow": make_mat("AmberGlow", (1.0, 0.86, 0.28, 1.0), emission=2.2),
        "gold": make_mat("GoldTrim", (1.0, 0.82, 0.22, 1.0), metallic=0.82, roughness=0.22),
        "solar_gold": make_mat("SolarGold", (1.0, 0.78, 0.18, 1.0), emission=2.8),
        "solar_flare": make_mat("SolarFlare", (1.0, 0.46, 0.10, 1.0), emission=2.0),
        "red_giant": make_mat("RedGiant", (1.0, 0.28, 0.12, 1.0), emission=2.5),
        "blue_star": make_mat("BlueStar", (0.48, 0.82, 1.0, 1.0), emission=2.8),
        "star_white": make_mat("StarWhite", (1.0, 0.96, 0.86, 1.0), emission=2.4),
    }


# ============================================================================
# 1. CELESTIAL SUNS & 3D CRYSTALLINE STARS
# ============================================================================
def build_suns_and_stars():
    # Sun_SolarCorona (Blazing Golden G-Type Star with 3 Corona Flare Rings & Prominences)
    clear_scene()
    m = make_palette()
    parts = [
        add_prim("ico", "SunCore", (0, 0, 0), (1.45, 1.45, 1.45), mat=m["solar_gold"], sub=3),
        add_prim("torus", "CoronaA", (0, 0, 0), (2.25, 2.25, 0.9), rot=(0.45, 0.25, 0), mat=m["solar_flare"], maj=28, minor_r=0.055),
        add_prim("torus", "CoronaB", (0, 0, 0), (2.05, 2.05, 0.85), rot=(-0.62, 0.48, 0.35), mat=m["solar_gold"], maj=28, minor_r=0.045),
        add_prim("torus", "CoronaEquatorial", (0, 0, 0), (2.45, 2.45, 0.65), rot=(0.12, -0.35, 0.2), mat=m["amber_glow"], maj=32, minor_r=0.035),
    ]
    join_center_scale_export(parts, "Sun_SolarCorona", 220.0)

    # Sun_RedGiant (Massive Crimson-Orange Red Giant Star)
    clear_scene()
    m = make_palette()
    parts = [
        add_prim("ico", "RedGiantCore", (0, 0, 0), (1.55, 1.55, 1.55), mat=m["red_giant"], sub=3),
        add_prim("torus", "GiantCoronaA", (0, 0, 0), (2.35, 2.35, 1.0), rot=(0.35, -0.4, 0.2), mat=m["crimson_glow"], maj=28, minor_r=0.065),
        add_prim("torus", "GiantCoronaB", (0, 0, 0), (2.15, 2.15, 0.9), rot=(-0.55, 0.35, -0.3), mat=m["solar_flare"], maj=28, minor_r=0.05),
    ]
    join_center_scale_export(parts, "Sun_RedGiant", 240.0)

    # Sun_BlueSupergiant (Intense Cyan-Blue Supergiant)
    clear_scene()
    m = make_palette()
    parts = [
        add_prim("ico", "BlueCore", (0, 0, 0), (1.42, 1.42, 1.42), mat=m["blue_star"], sub=3),
        add_prim("torus", "BlueCoronaA", (0, 0, 0), (2.3, 2.3, 0.9), rot=(0.55, 0.3, 0.1), mat=m["cyan_glow"], maj=28, minor_r=0.05),
        add_prim("torus", "BlueCoronaB", (0, 0, 0), (2.1, 2.1, 0.8), rot=(-0.4, -0.6, 0.5), mat=m["star_white"], maj=28, minor_r=0.04),
    ]
    join_center_scale_export(parts, "Sun_BlueSupergiant", 215.0)

    # Star_CrystalCluster (3D Six-Pointed Celestial Star for Major Background Stars)
    clear_scene()
    m = make_palette()
    parts = [
        add_prim("ico", "StarCenter", (0, 0, 0), (0.8, 0.8, 0.8), mat=m["star_white"], sub=1),
        add_prim("cone", "RayX1", (0.7, 0, 0), (0.35, 0.35, 1.1), rot=(0, math.pi * 0.5, 0), mat=m["star_white"], verts=6, r1=0.5, r2=0.04),
        add_prim("cone", "RayX2", (-0.7, 0, 0), (0.35, 0.35, 1.1), rot=(0, -math.pi * 0.5, 0), mat=m["star_white"], verts=6, r1=0.5, r2=0.04),
        add_prim("cone", "RayY1", (0, 0.7, 0), (0.35, 0.35, 1.1), rot=(-math.pi * 0.5, 0, 0), mat=m["star_white"], verts=6, r1=0.5, r2=0.04),
        add_prim("cone", "RayY2", (0, -0.7, 0), (0.35, 0.35, 1.1), rot=(math.pi * 0.5, 0, 0), mat=m["star_white"], verts=6, r1=0.5, r2=0.04),
        add_prim("cone", "RayZ1", (0, 0, 0.7), (0.35, 0.35, 1.1), rot=(0, 0, 0), mat=m["cyan_glow"], verts=6, r1=0.5, r2=0.04),
        add_prim("cone", "RayZ2", (0, 0, -0.7), (0.35, 0.35, 1.1), rot=(math.pi, 0, 0), mat=m["cyan_glow"], verts=6, r1=0.5, r2=0.04),
    ]
    join_center_scale_export(parts, "Star_CrystalCluster", 16.0)


# ============================================================================
# 2. PROGRESSIVE DIEP.IO DRONE FAMILIES (Visual Parent -> Child Inheritance!)
#    Forward Axis = Blender -Y (exports to Roblox -Z)
# ============================================================================
def add_chassis_interceptor(parts, m, scale=1.0, armor_key="cyan", glow_key="cyan_glow"):
    parts.append(add_prim("cyl", "CoreBody", (0, 0.15 * scale, 0), (1.35 * scale, 1.35 * scale, 0.95 * scale), rot=(math.pi * 0.5, 0, 0), mat=m["hull_dark"], verts=12))
    parts.append(add_prim("cube", "Canopy", (0, 0.05 * scale, 0.55 * scale), (0.78 * scale, 1.05 * scale, 0.42 * scale), mat=m[armor_key]))
    parts.append(add_prim("cube", "SidePodL", (-0.98 * scale, 0.28 * scale, 0), (0.58 * scale, 1.15 * scale, 0.62 * scale), mat=m[armor_key]))
    parts.append(add_prim("cube", "SidePodR", (0.98 * scale, 0.28 * scale, 0), (0.58 * scale, 1.15 * scale, 0.62 * scale), mat=m[armor_key]))
    parts.append(add_prim("cube", "FinTipL", (-1.42 * scale, 0.45 * scale, 0), (0.45 * scale, 0.78 * scale, 0.22 * scale), mat=m[glow_key]))
    parts.append(add_prim("cube", "FinTipR", (1.42 * scale, 0.45 * scale, 0), (0.45 * scale, 0.78 * scale, 0.22 * scale), mat=m[glow_key]))
    parts.append(add_prim("cyl", "RearThruster", (0, 0.85 * scale, 0), (0.72 * scale, 0.72 * scale, 0.45 * scale), rot=(math.pi * 0.5, 0, 0), mat=m[glow_key], verts=10))


def build_rapid_family():
    # T1: RapidPulse (1 rapid barrel)
    clear_scene()
    m = make_palette()
    p = []
    add_chassis_interceptor(p, m, 1.0, "cyan", "cyan_glow")
    p.append(add_prim("cyl", "RapidBarrel", (0, -1.05, 0), (0.42, 0.42, 1.25), rot=(math.pi * 0.5, 0, 0), mat=m["steel"], verts=10))
    p.append(add_prim("cyl", "RapidTip", (0, -1.72, 0), (0.48, 0.48, 0.22), rot=(math.pi * 0.5, 0, 0), mat=m["cyan_glow"], verts=10))
    join_center_scale_export(p, "RapidPulse", 4.9)

    # T2: TwinDrone (SAME interceptor chassis, wider armor + 2 parallel twin barrels!)
    clear_scene()
    m = make_palette()
    p = []
    add_chassis_interceptor(p, m, 1.12, "cyan", "cyan_glow")
    p.append(add_prim("cube", "AmmoDrumL", (-1.15, -0.05, 0.22), (0.52, 0.95, 0.52), mat=m["hull_mid"]))
    p.append(add_prim("cube", "AmmoDrumR", (1.15, -0.05, 0.22), (0.52, 0.95, 0.52), mat=m["hull_mid"]))
    for sx in (-0.36, 0.36):
        p.append(add_prim("cyl", f"TwinBarrel_{sx}", (sx, -1.25, 0), (0.40, 0.40, 1.55), rot=(math.pi * 0.5, 0, 0), mat=m["steel"], verts=10))
        p.append(add_prim("cyl", f"TwinTip_{sx}", (sx, -2.06, 0), (0.46, 0.46, 0.24), rot=(math.pi * 0.5, 0, 0), mat=m["cyan_glow"], verts=10))
    join_center_scale_export(p, "TwinDrone", 5.5)

    # T3A: TripletDrone (Upgraded Twin -> 3 barrels + heavy armored side drums + crest!)
    clear_scene()
    m = make_palette()
    p = []
    add_chassis_interceptor(p, m, 1.24, "cyan", "cyan_glow")
    p.append(add_prim("cube", "TripletArmorDeck", (0, 0.05, 0.72), (1.15, 1.35, 0.34), mat=m["gold"]))
    p.append(add_prim("cyl", "CenterBarrel", (0, -1.55, 0.12), (0.46, 0.46, 1.95), rot=(math.pi * 0.5, 0, 0), mat=m["steel"], verts=10))
    p.append(add_prim("cyl", "CenterTip", (0, -2.58, 0.12), (0.52, 0.52, 0.28), rot=(math.pi * 0.5, 0, 0), mat=m["cyan_glow"], verts=10))
    for sx in (-0.54, 0.54):
        p.append(add_prim("cyl", f"SideBarrel_{sx}", (sx, -1.32, -0.08), (0.40, 0.40, 1.62), rot=(math.pi * 0.5, 0, 0), mat=m["steel"], verts=10))
        p.append(add_prim("cyl", f"SideTip_{sx}", (sx, -2.18, -0.08), (0.46, 0.46, 0.24), rot=(math.pi * 0.5, 0, 0), mat=m["cyan_glow"], verts=10))
    join_center_scale_export(p, "TripletDrone", 6.1)

    # T3B: StreamlinerDrone (Upgraded Twin -> 5-collar telescoping accelerator barrel!)
    clear_scene()
    m = make_palette()
    p = []
    add_chassis_interceptor(p, m, 1.22, "cyan", "cyan_glow")
    p.append(add_prim("cube", "StreamFinTop", (0, 0.25, 0.85), (0.28, 1.45, 0.55), mat=m["cyan_glow"]))
    for step in range(5):
        w = 0.76 - step * 0.095
        y_off = -0.82 - step * 0.42
        p.append(add_prim("cyl", f"StreamCollar_{step}", (0, y_off, 0), (w, w, 0.36), rot=(math.pi * 0.5, 0, 0), mat=m["steel"] if step % 2 == 0 else m["cyan"], verts=12))
    p.append(add_prim("cyl", "StreamMuzzle", (0, -2.75, 0), (0.42, 0.42, 0.26), rot=(math.pi * 0.5, 0, 0), mat=m["cyan_glow"], verts=12))
    join_center_scale_export(p, "StreamlinerDrone", 6.2)


def add_chassis_siege(parts, m, scale=1.0):
    parts.append(add_prim("cube", "SiegeHull", (0, 0.15 * scale, 0), (1.75 * scale, 1.65 * scale, 1.15 * scale), mat=m["hull_dark"]))
    parts.append(add_prim("cube", "PauldronL", (-1.18 * scale, 0.15 * scale, 0.08 * scale), (0.62 * scale, 1.55 * scale, 1.05 * scale), mat=m["crimson"]))
    parts.append(add_prim("cube", "PauldronR", (1.18 * scale, 0.15 * scale, 0.08 * scale), (0.62 * scale, 1.55 * scale, 1.05 * scale), mat=m["crimson"]))
    parts.append(add_prim("ico", "SiegeReactor", (0, 0.25 * scale, 0.72 * scale), (0.78 * scale, 0.78 * scale, 0.45 * scale), mat=m["crimson_glow"], sub=1))


def build_heavy_family():
    # T1: HeavyCannon
    clear_scene()
    m = make_palette()
    p = []
    add_chassis_siege(p, m, 1.0)
    p.append(add_prim("cyl", "HeavyBore", (0, -1.15, 0), (0.95, 0.95, 1.35), rot=(math.pi * 0.5, 0, 0), mat=m["steel"], verts=12))
    p.append(add_prim("cyl", "HeavyTip", (0, -1.86, 0), (1.06, 1.06, 0.26), rot=(math.pi * 0.5, 0, 0), mat=m["crimson_glow"], verts=12))
    join_center_scale_export(p, "HeavyCannon", 5.5)

    # T2: DestroyerDrone (Bigger armor, wider flared Destroyer bore + dual recoil struts)
    clear_scene()
    m = make_palette()
    p = []
    add_chassis_siege(p, m, 1.15)
    p.append(add_prim("cube", "HeavyShoulderL", (-1.45, 0.2, 0.35), (0.55, 1.55, 0.65), mat=m["hull_mid"]))
    p.append(add_prim("cube", "HeavyShoulderR", (1.45, 0.2, 0.35), (0.55, 1.55, 0.65), mat=m["hull_mid"]))
    p.append(add_prim("cyl", "DestroyerBore", (0, -1.35, 0), (1.35, 1.35, 1.65), rot=(math.pi * 0.5, 0, 0), mat=m["steel"], verts=14))
    p.append(add_prim("cyl", "DestroyerMuzzle", (0, -2.22, 0), (1.52, 1.52, 0.32), rot=(math.pi * 0.5, 0, 0), mat=m["crimson_glow"], verts=14))
    join_center_scale_export(p, "DestroyerDrone", 6.1)

    # T3A: AnnihilatorDrone (Massive Mega-Bore Cannon + Gold trim + colossal shoulder plates!)
    clear_scene()
    m = make_palette()
    p = []
    add_chassis_siege(p, m, 1.30)
    p.append(add_prim("cube", "ApexCrest", (0, 0.25, 1.05), (1.45, 1.55, 0.38), mat=m["gold"]))
    p.append(add_prim("cyl", "AnnihilatorBore", (0, -1.55, 0), (1.82, 1.82, 1.95), rot=(math.pi * 0.5, 0, 0), mat=m["hull_mid"], verts=16))
    p.append(add_prim("cyl", "AnnihilatorCollar", (0, -2.42, 0), (2.02, 2.02, 0.40), rot=(math.pi * 0.5, 0, 0), mat=m["gold"], verts=16))
    p.append(add_prim("ico", "AnnihilatorPlasma", (0, -2.55, 0), (1.28, 1.28, 0.45), mat=m["crimson_glow"], sub=2))
    join_center_scale_export(p, "AnnihilatorDrone", 6.8)

    # T3B: HybridDrone (Destroyer front cannon + twin rear auto-drone launch bays!)
    clear_scene()
    m = make_palette()
    p = []
    add_chassis_siege(p, m, 1.24)
    p.append(add_prim("cyl", "HybridFrontBore", (0, -1.45, 0), (1.32, 1.32, 1.70), rot=(math.pi * 0.5, 0, 0), mat=m["steel"], verts=14))
    p.append(add_prim("cyl", "HybridFrontTip", (0, -2.35, 0), (1.48, 1.48, 0.30), rot=(math.pi * 0.5, 0, 0), mat=m["crimson_glow"], verts=14))
    p.append(add_prim("cyl", "HybridBayL", (-0.68, 1.28, 0.15), (0.62, 0.62, 1.05), rot=(math.pi * 0.5, 0, 0), mat=m["amber"], verts=8))
    p.append(add_prim("cyl", "HybridBayR", (0.68, 1.28, 0.15), (0.62, 0.62, 1.05), rot=(math.pi * 0.5, 0, 0), mat=m["amber"], verts=8))
    join_center_scale_export(p, "HybridDrone", 6.5)


def add_chassis_sniper(parts, m, scale=1.0, wing_key="emerald", glow_key="emerald_glow"):
    parts.append(add_prim("cone", "SniperHull", (0, 0.15 * scale, 0), (1.25 * scale, 1.25 * scale, 1.85 * scale), rot=(math.pi * 0.5, 0, 0), mat=m["hull_dark"], verts=6, r1=0.6, r2=0.22))
    parts.append(add_prim("cube", "WingL", (-1.15 * scale, 0.42 * scale, 0), (1.35 * scale, 0.95 * scale, 0.22 * scale), rot=(0, 0, 0.28), mat=m[wing_key]))
    parts.append(add_prim("cube", "WingR", (1.15 * scale, 0.42 * scale, 0), (1.35 * scale, 0.95 * scale, 0.22 * scale), rot=(0, 0, -0.28), mat=m[wing_key]))
    parts.append(add_prim("cube", "ScopeMount", (0, 0.10 * scale, 0.58 * scale), (0.48 * scale, 0.85 * scale, 0.38 * scale), mat=m["hull_mid"]))
    parts.append(add_prim("cyl", "ScopeLens", (0, -0.35 * scale, 0.62 * scale), (0.34 * scale, 0.34 * scale, 0.24 * scale), rot=(math.pi * 0.5, 0, 0), mat=m[glow_key], verts=10))


def build_sniper_family():
    # T1: LongRangeScout
    clear_scene()
    m = make_palette()
    p = []
    add_chassis_sniper(p, m, 1.0, "emerald", "emerald_glow")
    p.append(add_prim("cyl", "ScoutRail", (0, -1.35, 0), (0.36, 0.36, 1.85), rot=(math.pi * 0.5, 0, 0), mat=m["steel"], verts=10))
    p.append(add_prim("cyl", "ScoutTip", (0, -2.32, 0), (0.44, 0.44, 0.24), rot=(math.pi * 0.5, 0, 0), mat=m["emerald_glow"], verts=10))
    join_center_scale_export(p, "LongRangeScout", 5.3)

    # T2: SniperDrone (Bigger delta wing + 1.4x longer rail + focus collar!)
    clear_scene()
    m = make_palette()
    p = []
    add_chassis_sniper(p, m, 1.12, "emerald", "emerald_glow")
    p.append(add_prim("cyl", "SniperRail", (0, -1.75, 0), (0.40, 0.40, 2.55), rot=(math.pi * 0.5, 0, 0), mat=m["steel"], verts=10))
    p.append(add_prim("cyl", "SniperFocusRing", (0, -1.85, 0), (0.58, 0.58, 0.32), rot=(math.pi * 0.5, 0, 0), mat=m["emerald"], verts=10))
    p.append(add_prim("cyl", "SniperTip", (0, -3.05, 0), (0.48, 0.48, 0.28), rot=(math.pi * 0.5, 0, 0), mat=m["emerald_glow"], verts=10))
    join_center_scale_export(p, "SniperDrone", 6.0)

    # T3A: RangerDrone (Massive wide sniper wings + ultra-long Ranger railgun + 2 accelerator coils + gold scope!)
    clear_scene()
    m = make_palette()
    p = []
    add_chassis_sniper(p, m, 1.24, "emerald", "emerald_glow")
    p.append(add_prim("cube", "RangerFinL", (-1.85, 0.65, 0), (0.65, 1.05, 0.22), rot=(0, 0, 0.35), mat=m["gold"]))
    p.append(add_prim("cube", "RangerFinR", (1.85, 0.65, 0), (0.65, 1.05, 0.22), rot=(0, 0, -0.35), mat=m["gold"]))
    p.append(add_prim("cyl", "RangerRail", (0, -2.25, 0), (0.44, 0.44, 3.45), rot=(math.pi * 0.5, 0, 0), mat=m["steel"], verts=12))
    p.append(add_prim("cyl", "RangerCoil1", (0, -1.75, 0), (0.68, 0.68, 0.32), rot=(math.pi * 0.5, 0, 0), mat=m["emerald"], verts=12))
    p.append(add_prim("cyl", "RangerCoil2", (0, -2.85, 0), (0.62, 0.62, 0.32), rot=(math.pi * 0.5, 0, 0), mat=m["gold"], verts=12))
    p.append(add_prim("cyl", "RangerTip", (0, -4.02, 0), (0.52, 0.52, 0.32), rot=(math.pi * 0.5, 0, 0), mat=m["emerald_glow"], verts=12))
    join_center_scale_export(p, "RangerDrone", 6.8)

    # T3B: StalkerDrone (Sleek angular Stealth delta hull + heavy suppressed violet ambush rail!)
    clear_scene()
    m = make_palette()
    p = []
    add_chassis_sniper(p, m, 1.20, "violet", "emerald_glow")
    p.append(add_prim("cyl", "StalkerSuppressedRail", (0, -1.95, 0), (0.52, 0.52, 2.85), rot=(math.pi * 0.5, 0, 0), mat=m["hull_dark"], verts=8))
    p.append(add_prim("cyl", "StalkerCloakRing", (0, -2.25, 0), (0.68, 0.68, 0.42), rot=(math.pi * 0.5, 0, 0), mat=m["violet"], verts=8))
    p.append(add_prim("cyl", "StalkerTip", (0, -3.42, 0), (0.46, 0.46, 0.28), rot=(math.pi * 0.5, 0, 0), mat=m["emerald_glow"], verts=8))
    join_center_scale_export(p, "StalkerDrone", 6.5)


def build_spread_family():
    # T1: SpreadShot (5-barrel fan bow)
    clear_scene()
    m = make_palette()
    p = [
        add_prim("cyl", "SpreadCore", (0, 0.15, 0), (1.55, 1.55, 0.9), rot=(0, 0, 0), mat=m["hull_dark"], verts=8),
        add_prim("cube", "SpreadBow", (0, -0.58, 0), (1.85, 0.58, 0.72), mat=m["amber"]),
        add_prim("ico", "TurretCap", (0, 0.15, 0.58), (0.85, 0.85, 0.42), mat=m["amber_glow"], sub=1),
    ]
    for b in range(5):
        rel = b - 2.0
        ang = rel * 0.24
        bx = rel * 0.34
        by = -1.05 + abs(rel) * 0.08
        p.append(add_prim("cyl", f"FanB_{b}", (bx, by, 0), (0.30, 0.30, 0.95), rot=(math.pi * 0.5, 0, ang), mat=m["steel"], verts=8))
    join_center_scale_export(p, "SpreadShot", 5.2)

    # T2: FlankDrone (Armored hull + Front triple-spread AND Rear opposite flank barrels!)
    clear_scene()
    m = make_palette()
    p = [
        add_prim("cyl", "FlankCore", (0, 0, 0), (1.75, 1.75, 1.0), mat=m["hull_dark"], verts=8),
        add_prim("ico", "FlankCap", (0, 0, 0.65), (0.98, 0.98, 0.48), mat=m["amber"], sub=1),
        add_prim("cube", "SideStabilizerL", (-1.15, 0, 0), (0.55, 1.15, 0.65), mat=m["amber"]),
        add_prim("cube", "SideStabilizerR", (1.15, 0, 0), (0.55, 1.15, 0.65), mat=m["amber"]),
    ]
    for b in range(3):
        rel = b - 1.0
        ang = rel * 0.25
        p.append(add_prim("cyl", f"FrontFlank_{b}", (rel * 0.38, -1.15, 0), (0.34, 0.34, 1.1), rot=(math.pi * 0.5, 0, ang), mat=m["steel"], verts=8))
        p.append(add_prim("cyl", f"RearFlank_{b}", (rel * 0.38, 1.15, 0), (0.34, 0.34, 1.1), rot=(math.pi * 0.5, 0, ang), mat=m["amber_glow"], verts=8))
    join_center_scale_export(p, "FlankDrone", 5.8)

    # T3A: PentaShotDrone (Wide armored fortress bow + 7 graduated wide-fan cannons!)
    clear_scene()
    m = make_palette()
    p = [
        add_prim("cyl", "PentaCore", (0, 0.25, 0), (1.95, 1.95, 1.15), mat=m["hull_dark"], verts=10),
        add_prim("cube", "PentaShield", (0, -0.58, 0), (2.45, 0.72, 0.92), mat=m["amber"]),
        add_prim("ico", "PentaDome", (0, 0.25, 0.75), (1.1, 1.1, 0.55), mat=m["gold"], sub=1),
    ]
    for b in range(7):
        rel = b - 3.0
        ang = rel * 0.20
        bx = rel * 0.32
        length = 1.45 - abs(rel) * 0.14
        by = -0.82 - length * 0.48
        p.append(add_prim("cyl", f"PentaB_{b}", (bx, by, 0), (0.32, 0.32, length), rot=(math.pi * 0.5, 0, ang), mat=m["steel"], verts=8))
        p.append(add_prim("cyl", f"PentaTip_{b}", (bx - math.sin(ang) * 0.45, by - math.cos(ang) * 0.45, 0), (0.36, 0.36, 0.18), rot=(math.pi * 0.5, 0, ang), mat=m["amber_glow"], verts=8))
    join_center_scale_export(p, "PentaShotDrone", 6.4)

    # T3B: OctoDrone (Heavy Octagonal Core + 8 radial 360-degree barrels!)
    clear_scene()
    m = make_palette()
    p = [
        add_prim("cyl", "OctoCore", (0, 0, 0), (2.05, 2.05, 1.05), mat=m["hull_dark"], verts=8),
        add_prim("cyl", "OctoArmorRim", (0, 0, 0), (2.22, 2.22, 0.45), mat=m["amber"], verts=8),
        add_prim("ico", "OctoCrown", (0, 0, 0.72), (1.05, 1.05, 0.58), mat=m["gold"], sub=1),
    ]
    for b in range(8):
        ang = (b / 8.0) * math.pi * 2.0
        bx, by = math.cos(ang) * 1.32, math.sin(ang) * 1.32
        tx, ty = math.cos(ang) * 1.82, math.sin(ang) * 1.82
        rot_z = ang - math.pi * 0.5
        p.append(add_prim("cyl", f"OctoBarrel_{b}", (bx, by, 0), (0.38, 0.38, 1.15), rot=(math.pi * 0.5, 0, rot_z), mat=m["steel"], verts=8))
        p.append(add_prim("cyl", f"OctoTip_{b}", (tx, ty, 0), (0.44, 0.44, 0.22), rot=(math.pi * 0.5, 0, rot_z), mat=m["amber_glow"], verts=8))
    join_center_scale_export(p, "OctoDrone", 6.5)


def add_chassis_bomber(parts, m, scale=1.0, core_key="amber_glow"):
    parts.append(add_prim("cube", "BomberBody", (0, 0.15 * scale, 0), (1.65 * scale, 1.55 * scale, 1.05 * scale), mat=m["hull_dark"]))
    parts.append(add_prim("cube", "RackL", (-1.08 * scale, 0.15 * scale, 0), (0.50 * scale, 1.35 * scale, 0.80 * scale), mat=m["amber"]))
    parts.append(add_prim("cube", "RackR", (1.08 * scale, 0.15 * scale, 0), (0.50 * scale, 1.35 * scale, 0.80 * scale), mat=m["amber"]))
    parts.append(add_prim("ico", "HazardDome", (0, 0.18 * scale, 0.68 * scale), (0.90 * scale, 0.90 * scale, 0.52 * scale), mat=m[core_key], sub=1))


def build_bomber_family():
    # T1: StickyBomber
    clear_scene()
    m = make_palette()
    p = []
    add_chassis_bomber(p, m, 1.0, "amber_glow")
    p.append(add_prim("cone", "BombChute", (0, -1.02, 0), (0.98, 0.98, 1.05), rot=(-math.pi * 0.5, 0, 0), mat=m["steel"], verts=8, r1=0.55, r2=0.35))
    join_center_scale_export(p, "StickyBomber", 5.2)

    # T2: TrapperDrone (Wider armor + flared classic Diep.io Trapper funnel!)
    clear_scene()
    m = make_palette()
    p = []
    add_chassis_bomber(p, m, 1.14, "crimson_glow")
    p.append(add_prim("cyl", "TrapperNeck", (0, -0.95, 0), (0.85, 0.85, 0.72), rot=(math.pi * 0.5, 0, 0), mat=m["hull_mid"], verts=8))
    p.append(add_prim("cone", "TrapperFlare", (0, -1.48, 0), (1.42, 1.42, 0.62), rot=(math.pi * 0.5, 0, 0), mat=m["amber"], verts=8, r1=0.62, r2=0.34))
    join_center_scale_export(p, "TrapperDrone", 5.7)

    # T3A: MegaC4Drone (Oversized dorsal C4 tank + mega siege mortar!)
    clear_scene()
    m = make_palette()
    p = []
    add_chassis_bomber(p, m, 1.28, "crimson_glow")
    p.append(add_prim("cyl", "VolatileTank", (0, 0.25, 0.95), (1.28, 1.28, 0.85), mat=m["crimson_glow"], verts=10))
    p.append(add_prim("cone", "MegaMortar", (0, -1.52, 0), (1.68, 1.68, 1.35), rot=(-math.pi * 0.5, 0, 0), mat=m["steel"], verts=10, r1=0.62, r2=0.38))
    join_center_scale_export(p, "MegaC4Drone", 6.5)

    # T3B: ClusterSapperDrone (Twin cluster mortars + 4 armed side mines!)
    clear_scene()
    m = make_palette()
    p = []
    add_chassis_bomber(p, m, 1.24, "gold")
    for sx in (-0.48, 0.48):
        p.append(add_prim("cone", f"ClusterMortar_{sx}", (sx, -1.38, 0), (0.82, 0.82, 1.25), rot=(-math.pi * 0.5, 0, 0), mat=m["steel"], verts=8, r1=0.55, r2=0.32))
    for side in (-1.38, 1.38):
        for my in (-0.25, 0.45):
            p.append(add_prim("ico", f"RackMine_{side}_{my}", (side, my, 0.15), (0.45, 0.45, 0.45), mat=m["crimson_glow"], sub=1))
    join_center_scale_export(p, "ClusterSapperDrone", 6.3)


def main():
    build_suns_and_stars()
    build_rapid_family()
    build_heavy_family()
    build_sniper_family()
    build_spread_family()
    build_bomber_family()
    print(f"PROGRESSIVE EXPORT COMPLETE into {OUT_DIR}")


if __name__ == "__main__":
    main()
