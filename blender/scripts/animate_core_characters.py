"""
animate_core_characters.py — Blender 4.x / 5.x Rigging & NLA Animation Exporter for Hero Knight & Basic Skeleton.

Reuses shared rig, cleanup, pose, and glTF NLA export helpers from animate_expansion.py
to export `hero_player_anim.glb` and `enemy_skeleton_anim.glb`.
"""

import math
import os
import sys
import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

from animate_expansion import (
    PROJECT_ROOT,
    anim_death_collapse,
    anim_hit,
    anim_humanoid_idle,
    anim_humanoid_walk,
    begin_action,
    bind_with_auto_or_envelope,
    clamp_leg_knees,
    create_armature,
    export_animated_glb,
    guard_humanoid_weights,
    import_and_prepare_meshes,
    join_meshes,
    key_all_bones,
    pose_world,
    push_action_to_nla,
    repair_zero_weights_and_normalize,
    reset_pose,
    set_vertex_exclusive_weight,
    split_arm_with_rigid_islands,
    tag_int_attribute,
    tag_material_group,
)


def anim_hero_walk(arm_obj, end_frame=20):
    """Athletic sprint-stride tailored so the Knight's longsword always clears the floor."""
    act = begin_action(arm_obj, "Walk")
    step_ang = 38.0
    bob_h = 0.075
    roll = 5.0
    lean = 14.0
    lat_shift = 0.045
    span = max(end_frame - 1, 1)
    frames = list(range(1, end_frame, 2))
    if frames[-1] != end_frame:
        frames.append(end_frame)

    for f in frames:
        t = 2.0 * math.pi * (f - 1) / span
        stride = math.cos(t)
        pass_wave = math.sin(t)
        double_bob = -math.cos(2.0 * t)
        arm_phase = math.cos(t - 0.42)
        spine_lag = math.cos(t - 0.25)
        head_lag = math.cos(t - 0.55)
        cape_wave = math.cos(2.0 * t - 0.85)

        reset_pose(arm_obj)
        pose_world(
            arm_obj, "Hips",
            rx_deg=4.0 + math.sin(2.0 * t) * 3.0,
            ry_deg=pass_wave * roll * 0.75,
            rz_deg=stride * 8.0,
            loc=(pass_wave * lat_shift, 0.0, -0.03 + double_bob * bob_h * 0.65),
        )
        pose_world(
            arm_obj, "Spine",
            rx_deg=lean + math.cos(2.0 * t) * 3.5,
            ry_deg=-pass_wave * roll * 1.15,
            rz_deg=-spine_lag * 11.0,
        )
        pose_world(
            arm_obj, "Head",
            rx_deg=-8.0 - math.cos(2.0 * t) * 3.0,
            ry_deg=pass_wave * 3.0,
            rz_deg=head_lag * 6.0,
        )
        l_lift = max(0.0, -pass_wave) * 0.045
        r_lift = max(0.0, pass_wave) * 0.045
        l_knee = 10.0 + max(0.0, -pass_wave) * 48.0 + max(0.0, stride) * 10.0
        r_knee = 10.0 + max(0.0, pass_wave) * 48.0 + max(0.0, -stride) * 10.0
        pose_world(arm_obj, "Leg_L", rx_deg=-stride * step_ang - max(0.0, -pass_wave) * 12.0, ry_deg=pass_wave * 3.5, loc=(0.0, 0.0, l_lift))
        pose_world(arm_obj, "Shin_L", rx_deg=l_knee)
        pose_world(arm_obj, "Leg_R", rx_deg=stride * step_ang - max(0.0, pass_wave) * 12.0, ry_deg=pass_wave * 3.5, loc=(0.0, 0.0, r_lift))
        pose_world(arm_obj, "Shin_R", rx_deg=r_knee)
        pose_world(arm_obj, "Arm_L", rx_deg=arm_phase * 32.0 - 10.0, ry_deg=-8.0 - abs(arm_phase) * 6.0)
        pose_world(arm_obj, "Forearm_L", rx_deg=-22.0 - max(0.0, -arm_phase) * 24.0)
        # Keep sword arm & elbow poised so the blade tip stays well clear of Z=0
        pose_world(arm_obj, "Arm_R", rx_deg=-arm_phase * 20.0 - 24.0, ry_deg=11.0 + abs(arm_phase) * 6.0)
        pose_world(arm_obj, "Forearm_R", rx_deg=-12.0 - max(0.0, arm_phase) * 14.0)
        pose_world(arm_obj, "Cape", rx_deg=16.0 + cape_wave * 7.0, ry_deg=-pass_wave * 7.0, rz_deg=-stride * 5.0)
        key_all_bones(arm_obj, f)

    push_action_to_nla(arm_obj, act, "Walk", 1, end_frame)


def anim_hero_death(arm_obj, end_frame=28, hips_z=0.88):
    """Knight collapse keeping shield (Arm_L) and cape cleanly resting above the floor."""
    act = begin_action(arm_obj, "Death")
    key_all_bones(arm_obj, 1)

    buckle = max(4, round(end_frame * 0.22))
    recoil = max(buckle + 3, round(end_frame * 0.44))
    impact = max(recoil + 4, round(end_frame * 0.76))
    bounce = max(impact + 2, round(end_frame * 0.88))

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=16.0, rz_deg=-8.0, loc=(0.0, 0.02, -hips_z * 0.22))
    pose_world(arm_obj, "Spine", rx_deg=22.0, rz_deg=-10.0)
    pose_world(arm_obj, "Head", rx_deg=24.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-34.0)
    pose_world(arm_obj, "Shin_L", rx_deg=54.0)
    pose_world(arm_obj, "Leg_R", rx_deg=-22.0)
    pose_world(arm_obj, "Shin_R", rx_deg=44.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-24.0, ry_deg=-16.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-32.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-20.0, ry_deg=22.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-28.0)
    pose_world(arm_obj, "Cape", rx_deg=10.0)
    key_all_bones(arm_obj, buckle)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=-32.0, rz_deg=-12.0, loc=(0.0, 0.16, -hips_z * 0.26))
    pose_world(arm_obj, "Spine", rx_deg=-28.0, rz_deg=14.0)
    pose_world(arm_obj, "Head", rx_deg=-32.0, rz_deg=10.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-26.0, ry_deg=-10.0)
    pose_world(arm_obj, "Leg_R", rx_deg=-12.0, ry_deg=10.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-48.0, ry_deg=-24.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-44.0, ry_deg=34.0)
    pose_world(arm_obj, "Cape", rx_deg=16.0)
    key_all_bones(arm_obj, recoil)

    drop_z = -(hips_z - 0.18)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=-86.0, rz_deg=-16.0, loc=(0.0, 0.38, drop_z))
    pose_world(arm_obj, "Spine", rx_deg=-8.0)
    pose_world(arm_obj, "Head", rx_deg=-12.0, rz_deg=20.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-18.0, ry_deg=-14.0)
    pose_world(arm_obj, "Leg_R", rx_deg=-6.0, ry_deg=14.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-10.0, ry_deg=-18.0)
    pose_world(arm_obj, "Arm_R", rx_deg=10.0, ry_deg=28.0)
    pose_world(arm_obj, "Cape", rx_deg=12.0)
    key_all_bones(arm_obj, impact)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=-80.0, rz_deg=-16.0, loc=(0.0, 0.38, drop_z + 0.04))
    pose_world(arm_obj, "Head", rx_deg=-2.0, rz_deg=24.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-4.0, ry_deg=-22.0)
    pose_world(arm_obj, "Arm_R", rx_deg=22.0, ry_deg=38.0)
    pose_world(arm_obj, "Cape", rx_deg=10.0)
    key_all_bones(arm_obj, bounce)

    pose_world(arm_obj, "Hips", rx_deg=-86.0, rz_deg=-16.0, loc=(0.0, 0.39, drop_z - 0.01))
    pose_world(arm_obj, "Head", rx_deg=-10.0, rz_deg=22.0)
    pose_world(arm_obj, "Arm_L", rx_deg=2.0, ry_deg=-26.0, rz_deg=10.0)
    pose_world(arm_obj, "Arm_R", rx_deg=30.0, ry_deg=44.0, rz_deg=-14.0)
    pose_world(arm_obj, "Cape", rx_deg=4.0)
    key_all_bones(arm_obj, end_frame)
    push_action_to_nla(arm_obj, act, "Death", 1, end_frame)


def _extract_sword_and_keep_gauntlet(weapon_obj, sword_out_path):
    """Separate the original sword out of WeaponRight -> sword_iron.glb upright (+Z tip, grip at origin)."""
    # Note: import_and_prepare_meshes already applied Z-180 so hero faces -Y and sword grip is ~(-0.44, -0.21, 0.86)
    bm = bmesh.new()
    bm.from_mesh(weapon_obj.data)
    bm.faces.ensure_lookup_table()
    sword_mats = {"MatBladeSteel", "MatLeatherDark", "MatGoldMuted"}

    sword_face_idxs = []
    for f in bm.faces:
        mat_name = weapon_obj.data.materials[f.material_index].name if f.material_index < len(weapon_obj.data.materials) else ""
        c = f.calc_center_median()
        is_crossguard = (
            mat_name == "MatIronRusted"
            and -0.340 <= c.y <= -0.285
            and (c.x < -0.492 or c.x > -0.388 or c.y < -0.302)
        )
        if mat_name in sword_mats or is_crossguard:
            sword_face_idxs.append(f.index)

    # Duplicate weapon_obj to carve out sword_iron.glb cleanly
    sword_copy = weapon_obj.copy()
    sword_copy.data = weapon_obj.data.copy()
    bpy.context.collection.objects.link(sword_copy)

    # Keep only sword faces on sword_copy
    bm_s = bmesh.new()
    bm_s.from_mesh(sword_copy.data)
    bm_s.faces.ensure_lookup_table()
    sword_set = set(sword_face_idxs)
    del_s = [f for f in bm_s.faces if f.index not in sword_set]
    if del_s:
        bmesh.ops.delete(bm_s, geom=del_s, context='FACES')
    # Delete loose verts
    for v in [v for v in bm_s.verts if not v.link_faces]:
        bm_s.verts.remove(v)
    # Translate grip center (-0.440, -0.210, 0.860) to origin, then rotate -90 deg X so tip (-Y) -> +Z upright!
    for v in bm_s.verts:
        v.co = v.co - Vector((-0.440, -0.210, 0.860))
    bmesh.ops.rotate(bm_s, verts=bm_s.verts, cent=(0.0, 0.0, 0.0), matrix=Matrix.Rotation(math.radians(-90.0), 3, 'X'))
    bm_s.to_mesh(sword_copy.data)
    bm_s.free()
    for p in sword_copy.data.polygons:
        p.use_smooth = False

    os.makedirs(os.path.dirname(sword_out_path), exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    sword_copy.select_set(True)
    bpy.context.view_layer.objects.active = sword_copy
    bpy.ops.export_scene.gltf(
        filepath=sword_out_path,
        export_format='GLB',
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_animations=False,
    )
    bpy.data.objects.remove(sword_copy, do_unlink=True)

    # Remove sword faces from Hero's WeaponRight (keep armored arm + iron gauntlet intact!)
    bm_w = bmesh.new()
    bm_w.from_mesh(weapon_obj.data)
    bm_w.faces.ensure_lookup_table()
    del_w = [f for f in bm_w.faces if f.index in sword_set]
    if del_w:
        bmesh.ops.delete(bm_w, geom=del_w, context='FACES')
    for v in [v for v in bm_w.verts if not v.link_faces]:
        bm_w.verts.remove(v)
    bm_w.to_mesh(weapon_obj.data)
    bm_w.free()
    print(f"[OK] Extracted sword_iron.glb ({len(sword_set)} faces) -> {sword_out_path}")


def process_hero_player(filepath):
    meshes = import_and_prepare_meshes(filepath)
    body_obj = [m for m in meshes if "knightbody" in m.name.lower()][0]
    shield_obj = [m for m in meshes if "shield" in m.name.lower()][0]
    weapon_obj = [m for m in meshes if "weapon" in m.name.lower()][0]

    sword_out_path = os.path.join(PROJECT_ROOT, "assets", "models", "weapons", "sword_iron.glb")
    _extract_sword_and_keep_gauntlet(weapon_obj, sword_out_path)

    # Part masks: 0=Body, 1=WeaponRight(Arm_R), 2=ShieldLeft(Arm_L)
    tag_int_attribute(body_obj, "arm_mask", lambda co: 0)
    tag_int_attribute(weapon_obj, "arm_mask", lambda co: 1)
    tag_int_attribute(shield_obj, "arm_mask", lambda co: 2)

    cloak_verts_raw = tag_material_group(body_obj, ["MatCrimsonCloak"])
    tag_int_attribute(body_obj, "cape_mask", lambda co: 1 if co.y > 0.13 else 0)
    tag_int_attribute(weapon_obj, "cape_mask", lambda co: 0)
    tag_int_attribute(shield_obj, "cape_mask", lambda co: 0)

    bpy.ops.object.select_all(action='DESELECT')
    for m in [body_obj, shield_obj, weapon_obj]:
        m.select_set(True)
    bpy.context.view_layer.objects.active = body_obj
    bpy.ops.object.join()
    mesh_obj = bpy.context.active_object
    mesh_obj.name = "HeroKnight_Mesh"

    arm_obj = create_armature("Armature", [
        {"name": "Root",      "head": (0.0, 0.0, 0.0),      "tail": (0.0, 0.0, 0.35),      "parent": None, "deform": False},
        {"name": "Hips",      "head": (0.0, 0.0, 0.88),     "tail": (0.0, 0.0, 1.04),      "parent": "Root"},
        {"name": "Spine",     "head": (0.0, 0.0, 1.04),     "tail": (0.0, 0.0, 1.44),      "parent": "Hips"},
        {"name": "Head",      "head": (0.0, 0.0, 1.45),     "tail": (0.0, 0.0, 1.80),      "parent": "Spine"},
        {"name": "Arm_L",     "head": (0.30, 0.0, 1.32),    "tail": (0.39, -0.04, 1.03),   "parent": "Spine"},
        {"name": "Forearm_L", "head": (0.39, -0.04, 1.03),  "tail": (0.46, -0.18, 0.85),   "parent": "Arm_L"},
        {"name": "Arm_R",     "head": (-0.30, 0.0, 1.32),   "tail": (-0.40, -0.06, 1.03),  "parent": "Spine"},
        {"name": "Forearm_R", "head": (-0.40, -0.06, 1.03), "tail": (-0.44, -0.25, 0.86),  "parent": "Arm_R"},
        {"name": "Hand_R",    "head": (-0.44, -0.21, 0.86), "tail": (-0.44, -0.51, 0.86),  "parent": "Forearm_R", "deform": False},
        {"name": "Cape",      "head": (0.0, 0.19, 1.38),    "tail": (0.0, 0.32, 0.25),     "parent": "Spine"},
        {"name": "Leg_L",     "head": (0.14, -0.02, 0.86),  "tail": (0.15, -0.02, 0.49),   "parent": "Hips"},
        {"name": "Shin_L",    "head": (0.15, -0.02, 0.49),  "tail": (0.15, -0.02, 0.04),   "parent": "Leg_L"},
        {"name": "Leg_R",     "head": (-0.14, -0.02, 0.86), "tail": (-0.15, -0.02, 0.49),  "parent": "Hips"},
        {"name": "Shin_R",    "head": (-0.15, -0.02, 0.49), "tail": (-0.15, -0.02, 0.04),  "parent": "Leg_R"},
    ])
    bind_with_auto_or_envelope(mesh_obj, arm_obj, use_auto=True)

    # Exclusive protection for gauntlet forearm (Forearm_R), shield forearm (Forearm_L), cape, and knees
    wep_verts = [i for i, item in enumerate(mesh_obj.data.attributes["arm_mask"].data) if item.value == 1]
    split_arm_with_rigid_islands(mesh_obj, wep_verts, "Arm_R", "Forearm_R", (-0.40, -0.06, 1.03), (-0.15, -0.75, -0.65))
    sh_verts = [i for i, item in enumerate(mesh_obj.data.attributes["arm_mask"].data) if item.value == 2]
    set_vertex_exclusive_weight(mesh_obj, sh_verts, "Forearm_L", 1.0)
    cape_verts = [i for i in cloak_verts_raw if mesh_obj.data.attributes["cape_mask"].data[i].value == 1]
    set_vertex_exclusive_weight(mesh_obj, cape_verts, "Cape", 1.0)
    guard_humanoid_weights(mesh_obj, arm_obj, inner_hip_x=0.25, arm_cut_z=1.16, wing_or_cape_bones=["Cape"])
    clamp_leg_knees(mesh_obj, knee_z=0.49, leg_top_z=0.92, blend_band=0.055, max_y=0.14)
    repair_zero_weights_and_normalize(mesh_obj, arm_obj, exclude_bones=["Root", "Hand_R"])

    # 1. Idle (1-40 loop): agile knight guard stance with gentle shield poise & articulated knees/elbows
    anim_humanoid_idle(arm_obj, 40, heavy=False, cape_bone="Cape", breath_z=0.03)

    # 2. Walk (1-20 loop): energetic sprint-stride with articulated knee bend & elbow swing
    anim_hero_walk(arm_obj, 20)

    # 3. Dash (1-12 loop/hold): aerodynamic shield-ram lunge forward with trailing elbow & bent lead knee
    act_d = begin_action(arm_obj, "Dash")
    for f, dz, wing_lag in [(1, 0.08, 14.0), (6, 0.14, 18.0), (12, 0.08, 14.0)]:
        reset_pose(arm_obj)
        pose_world(arm_obj, "Hips", rx_deg=26.0, rz_deg=18.0, loc=(0.0, -0.10, dz))
        pose_world(arm_obj, "Spine", rx_deg=24.0, rz_deg=-26.0)
        pose_world(arm_obj, "Head", rx_deg=-34.0, rz_deg=10.0)
        pose_world(arm_obj, "Arm_L", rx_deg=-68.0, ry_deg=-18.0, rz_deg=-24.0)
        pose_world(arm_obj, "Forearm_L", rx_deg=-24.0)
        pose_world(arm_obj, "Arm_R", rx_deg=48.0, ry_deg=20.0, rz_deg=-26.0)
        pose_world(arm_obj, "Forearm_R", rx_deg=22.0)
        pose_world(arm_obj, "Leg_L", rx_deg=-38.0, loc=(0.0, 0.0, 0.05))
        pose_world(arm_obj, "Shin_L", rx_deg=46.0)
        pose_world(arm_obj, "Leg_R", rx_deg=38.0)
        pose_world(arm_obj, "Shin_R", rx_deg=18.0)
        pose_world(arm_obj, "Cape", rx_deg=wing_lag)
        key_all_bones(arm_obj, f)
    push_action_to_nla(arm_obj, act_d, "Dash", 1, 12)

    # 4. Attack_1 (1-16): snappy forehand diagonal cleave with elbow cock & snap extension
    act_a1 = begin_action(arm_obj, "Attack_1")
    key_all_bones(arm_obj, 1)
    # Windup right-back (f=4)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=-6.0, rz_deg=-24.0, loc=(-0.04, 0.05, -0.08))
    pose_world(arm_obj, "Spine", rx_deg=-10.0, rz_deg=-34.0)
    pose_world(arm_obj, "Head", rz_deg=28.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-66.0, ry_deg=24.0, rz_deg=-44.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-42.0, rz_deg=-18.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-24.0, ry_deg=-24.0, rz_deg=-14.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-28.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-20.0)
    pose_world(arm_obj, "Shin_L", rx_deg=30.0)
    pose_world(arm_obj, "Leg_R", rx_deg=16.0)
    pose_world(arm_obj, "Shin_R", rx_deg=24.0)
    pose_world(arm_obj, "Cape", rx_deg=10.0, ry_deg=10.0)
    key_all_bones(arm_obj, 4)
    # Explosive slash sweep through across with forearm whip extension (f=8 -> f=10!)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=16.0, rz_deg=26.0, loc=(0.06, -0.18, -0.10))
    pose_world(arm_obj, "Spine", rx_deg=26.0, rz_deg=44.0)
    pose_world(arm_obj, "Head", rx_deg=-10.0, rz_deg=-28.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-18.0, ry_deg=-12.0, rz_deg=56.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=36.0, rz_deg=22.0)
    pose_world(arm_obj, "Arm_L", rx_deg=18.0, ry_deg=-32.0, rz_deg=24.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-24.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-28.0)
    pose_world(arm_obj, "Shin_L", rx_deg=34.0)
    pose_world(arm_obj, "Leg_R", rx_deg=24.0)
    pose_world(arm_obj, "Shin_R", rx_deg=18.0)
    pose_world(arm_obj, "Cape", rx_deg=14.0, ry_deg=-14.0)
    key_all_bones(arm_obj, 8)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=12.0, rz_deg=32.0, loc=(0.08, -0.20, -0.08))
    pose_world(arm_obj, "Spine", rx_deg=20.0, rz_deg=50.0)
    pose_world(arm_obj, "Head", rx_deg=-14.0, rz_deg=-34.0)
    pose_world(arm_obj, "Arm_R", rx_deg=6.0, ry_deg=-22.0, rz_deg=76.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=42.0, rz_deg=26.0)
    pose_world(arm_obj, "Arm_L", rx_deg=24.0, ry_deg=-34.0, rz_deg=28.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-28.0)
    pose_world(arm_obj, "Shin_L", rx_deg=34.0)
    pose_world(arm_obj, "Leg_R", rx_deg=22.0)
    pose_world(arm_obj, "Shin_R", rx_deg=18.0)
    pose_world(arm_obj, "Cape", rx_deg=16.0, ry_deg=-16.0)
    key_all_bones(arm_obj, 10)
    reset_pose(arm_obj)
    key_all_bones(arm_obj, 16)
    push_action_to_nla(arm_obj, act_a1, "Attack_1", 1, 16)

    # 5. Attack_2 (1-16): agile reverse backhand cleave with elbow snap
    act_a2 = begin_action(arm_obj, "Attack_2")
    key_all_bones(arm_obj, 1)
    # Coil left across body (f=4)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=6.0, rz_deg=26.0, loc=(0.04, 0.04, -0.08))
    pose_world(arm_obj, "Spine", rx_deg=10.0, rz_deg=38.0)
    pose_world(arm_obj, "Head", rx_deg=-6.0, rz_deg=-28.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-34.0, ry_deg=-18.0, rz_deg=66.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-38.0, rz_deg=22.0)
    pose_world(arm_obj, "Arm_L", rx_deg=22.0, ry_deg=-26.0, rz_deg=18.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-32.0)
    pose_world(arm_obj, "Leg_L", rx_deg=14.0)
    pose_world(arm_obj, "Shin_L", rx_deg=22.0)
    pose_world(arm_obj, "Leg_R", rx_deg=-22.0)
    pose_world(arm_obj, "Shin_R", rx_deg=32.0)
    pose_world(arm_obj, "Cape", rx_deg=8.0, ry_deg=-10.0)
    key_all_bones(arm_obj, 4)
    # Reverse whip open to right (f=8 -> f=10 overshoot)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=14.0, rz_deg=-26.0, loc=(-0.06, -0.18, -0.06))
    pose_world(arm_obj, "Spine", rx_deg=22.0, rz_deg=-42.0)
    pose_world(arm_obj, "Head", rx_deg=-10.0, rz_deg=26.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-56.0, ry_deg=34.0, rz_deg=-48.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=34.0, rz_deg=-20.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-30.0, ry_deg=-18.0, rz_deg=-22.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-34.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-26.0)
    pose_world(arm_obj, "Shin_L", rx_deg=32.0)
    pose_world(arm_obj, "Leg_R", rx_deg=22.0)
    pose_world(arm_obj, "Shin_R", rx_deg=18.0)
    pose_world(arm_obj, "Cape", rx_deg=14.0, ry_deg=14.0)
    key_all_bones(arm_obj, 8)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=10.0, rz_deg=-32.0, loc=(-0.08, -0.20, -0.05))
    pose_world(arm_obj, "Spine", rx_deg=18.0, rz_deg=-48.0)
    pose_world(arm_obj, "Head", rx_deg=-12.0, rz_deg=34.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-44.0, ry_deg=44.0, rz_deg=-66.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=40.0, rz_deg=-26.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-38.0, ry_deg=-16.0, rz_deg=-28.0)
    pose_world(arm_obj, "Shin_L", rx_deg=28.0)
    pose_world(arm_obj, "Shin_R", rx_deg=20.0)
    pose_world(arm_obj, "Cape", rx_deg=16.0, ry_deg=16.0)
    key_all_bones(arm_obj, 10)
    reset_pose(arm_obj)
    key_all_bones(arm_obj, 16)
    push_action_to_nla(arm_obj, act_a2, "Attack_2", 1, 16)

    # 6. Attack_3 (1-22): airborne 360 whirlwind finisher cleave with bent-knee coil & landing!
    act_a3 = begin_action(arm_obj, "Attack_3")
    key_all_bones(arm_obj, 1)
    # Deep crouch knee coil (f=4)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=14.0, rz_deg=-42.0, loc=(0.0, 0.04, -0.18))
    pose_world(arm_obj, "Spine", rx_deg=18.0, rz_deg=-22.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-36.0, ry_deg=26.0, rz_deg=-40.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-38.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-24.0, ry_deg=-24.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-36.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-28.0)
    pose_world(arm_obj, "Shin_L", rx_deg=48.0)
    pose_world(arm_obj, "Leg_R", rx_deg=-18.0)
    pose_world(arm_obj, "Shin_R", rx_deg=44.0)
    key_all_bones(arm_obj, 4)
    # Full 360 whirlwind sampled every 2 frames so Euler rotation spins monotonically cleanly!
    for f, deg_z, dz, arm_r_rx in [
        (6,  45.0,  0.18, -32.0),
        (8,  135.0, 0.28, -26.0),
        (10, 225.0, 0.26, -24.0),
        (12, 315.0, 0.14, -22.0),
        (14, 378.0, -0.08, -14.0),
    ]:
        reset_pose(arm_obj)
        pose_world(arm_obj, "Hips", rx_deg=14.0, rz_deg=deg_z, loc=(0.0, -0.16, dz))
        pose_world(arm_obj, "Spine", rx_deg=22.0, rz_deg=26.0)
        pose_world(arm_obj, "Head", rx_deg=-10.0, rz_deg=-16.0)
        pose_world(arm_obj, "Arm_R", rx_deg=arm_r_rx, ry_deg=54.0, rz_deg=28.0)
        pose_world(arm_obj, "Forearm_R", rx_deg=32.0, ry_deg=18.0)
        pose_world(arm_obj, "Arm_L", rx_deg=-20.0, ry_deg=-38.0)
        pose_world(arm_obj, "Forearm_L", rx_deg=-34.0)
        pose_world(arm_obj, "Leg_L", rx_deg=-24.0)
        pose_world(arm_obj, "Shin_L", rx_deg=40.0)
        pose_world(arm_obj, "Leg_R", rx_deg=-14.0)
        pose_world(arm_obj, "Shin_R", rx_deg=36.0)
        pose_world(arm_obj, "Cape", rx_deg=14.0, ry_deg=-16.0)
        key_all_bones(arm_obj, f)
    # Land knee cushion squash + snap settle (f=17 -> f=22)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=10.0, rz_deg=360.0, loc=(0.0, -0.08, -0.14))
    pose_world(arm_obj, "Spine", rx_deg=16.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-24.0)
    pose_world(arm_obj, "Shin_L", rx_deg=44.0)
    pose_world(arm_obj, "Leg_R", rx_deg=-16.0)
    pose_world(arm_obj, "Shin_R", rx_deg=38.0)
    pose_world(arm_obj, "Cape", rx_deg=10.0)
    key_all_bones(arm_obj, 17)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rz_deg=360.0)
    key_all_bones(arm_obj, 22)
    push_action_to_nla(arm_obj, act_a3, "Attack_3", 1, 22)

    # 7. Hit (1-10)
    anim_hit(arm_obj, 10, cape_bone="Cape")

    # 8. Death (1-28)
    anim_hero_death(arm_obj, 28, hips_z=0.88)

    return arm_obj, mesh_obj


def process_enemy_skeleton(filepath):
    meshes = import_and_prepare_meshes(filepath)
    body_obj = [m for m in meshes if "weapon" not in m.name.lower()][0]
    wep_obj = [m for m in meshes if "weapon" in m.name.lower()][0]

    tag_int_attribute(body_obj, "arm_mask", lambda co: 0)
    tag_int_attribute(wep_obj, "arm_mask", lambda co: 1)
    mesh_obj = join_meshes(meshes, "Skeleton_Mesh")

    arm_obj = create_armature("Armature", [
        {"name": "Root",      "head": (0.0, 0.0, 0.0),      "tail": (0.0, 0.0, 0.35),      "parent": None, "deform": False},
        {"name": "Hips",      "head": (0.0, 0.0, 0.86),     "tail": (0.0, 0.0, 1.02),      "parent": "Root"},
        {"name": "Spine",     "head": (0.0, 0.0, 1.02),     "tail": (0.0, 0.0, 1.44),      "parent": "Hips"},
        {"name": "Head",      "head": (0.0, 0.0, 1.46),     "tail": (0.0, 0.0, 1.76),      "parent": "Spine"},
        {"name": "Arm_L",     "head": (0.26, 0.0, 1.32),    "tail": (0.34, 0.0, 0.97),     "parent": "Spine"},
        {"name": "Forearm_L", "head": (0.34, 0.0, 0.97),    "tail": (0.39, -0.08, 0.65),   "parent": "Arm_L"},
        {"name": "Arm_R",     "head": (-0.26, 0.0, 1.32),   "tail": (-0.34, -0.05, 1.04),  "parent": "Spine"},
        {"name": "Forearm_R", "head": (-0.34, -0.05, 1.04), "tail": (-0.37, -0.35, 0.86),  "parent": "Arm_R"},
        {"name": "Leg_L",     "head": (0.14, -0.02, 0.84),  "tail": (0.14, -0.02, 0.49),   "parent": "Hips"},
        {"name": "Shin_L",    "head": (0.14, -0.02, 0.49),  "tail": (0.14, -0.02, 0.04),   "parent": "Leg_L"},
        {"name": "Leg_R",     "head": (-0.14, -0.02, 0.84), "tail": (-0.14, -0.02, 0.49),  "parent": "Hips"},
        {"name": "Shin_R",    "head": (-0.14, -0.02, 0.49), "tail": (-0.14, -0.02, 0.04),  "parent": "Leg_R"},
    ])
    bind_with_auto_or_envelope(mesh_obj, arm_obj, use_auto=True)

    # Split WeaponArm cleanly at elbow (-0.34,-0.05,1.04) + keep ribcage solid & clamp knees
    arm_verts = [i for i, item in enumerate(mesh_obj.data.attributes["arm_mask"].data) if item.value == 1]
    split_arm_with_rigid_islands(mesh_obj, arm_verts, "Arm_R", "Forearm_R", (-0.34, -0.05, 1.04), (-0.15, -0.8, -0.5))
    rib_verts = [
        i for i, v in enumerate(mesh_obj.data.vertices)
        if mesh_obj.data.attributes["arm_mask"].data[i].value == 0
        and 0.96 <= v.co.z <= 1.44
        and abs(v.co.x) <= 0.21
    ]
    set_vertex_exclusive_weight(mesh_obj, rib_verts, "Spine", 1.0)
    guard_humanoid_weights(mesh_obj, arm_obj, inner_hip_x=0.22, arm_cut_z=1.12)
    clamp_leg_knees(mesh_obj, knee_z=0.49, leg_top_z=0.90, blend_band=0.045)
    repair_zero_weights_and_normalize(mesh_obj, arm_obj, exclude_bones=["Root"])

    anim_humanoid_idle(arm_obj, 40, heavy=False, breath_z=0.025)
    anim_humanoid_walk(arm_obj, 24, heavy=False)

    # Attack_Sword (1-24): crouch rattle coil -> 3-frame lunging elbow whip slash -> follow-through -> recover
    act_s = begin_action(arm_obj, "Attack_Sword")
    key_all_bones(arm_obj, 1)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=-6.0, rz_deg=-22.0, loc=(-0.04, 0.06, -0.08))
    pose_world(arm_obj, "Spine", rx_deg=-12.0, rz_deg=-30.0)
    pose_world(arm_obj, "Head", rx_deg=-6.0, rz_deg=22.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-72.0, ry_deg=22.0, rz_deg=-38.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-40.0, rz_deg=-14.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-26.0, ry_deg=-24.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-32.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-20.0)
    pose_world(arm_obj, "Shin_L", rx_deg=32.0)
    pose_world(arm_obj, "Leg_R", rx_deg=14.0)
    pose_world(arm_obj, "Shin_R", rx_deg=24.0)
    key_all_bones(arm_obj, 8)

    # Peak coil slightly higher at f=10
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=-10.0, rz_deg=-26.0, loc=(-0.05, 0.08, -0.06))
    pose_world(arm_obj, "Spine", rx_deg=-16.0, rz_deg=-36.0)
    pose_world(arm_obj, "Head", rx_deg=-8.0, rz_deg=28.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-86.0, ry_deg=24.0, rz_deg=-42.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-46.0, rz_deg=-18.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-32.0, ry_deg=-28.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-38.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-22.0)
    pose_world(arm_obj, "Shin_L", rx_deg=34.0)
    pose_world(arm_obj, "Leg_R", rx_deg=16.0)
    pose_world(arm_obj, "Shin_R", rx_deg=22.0)
    key_all_bones(arm_obj, 10)

    # 3-frame snap lunge & wide horizontal forearm whip cleave (f=13 -> f=15 overshoot)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=16.0, rz_deg=26.0, loc=(0.06, -0.18, -0.10))
    pose_world(arm_obj, "Spine", rx_deg=28.0, rz_deg=44.0)
    pose_world(arm_obj, "Head", rx_deg=-8.0, rz_deg=-26.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-20.0, ry_deg=-12.0, rz_deg=56.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=34.0, rz_deg=18.0)
    pose_world(arm_obj, "Arm_L", rx_deg=22.0, ry_deg=-30.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-24.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-28.0)
    pose_world(arm_obj, "Shin_L", rx_deg=34.0)
    pose_world(arm_obj, "Leg_R", rx_deg=24.0)
    pose_world(arm_obj, "Shin_R", rx_deg=18.0)
    key_all_bones(arm_obj, 13)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=14.0, rz_deg=32.0, loc=(0.08, -0.20, -0.08))
    pose_world(arm_obj, "Spine", rx_deg=22.0, rz_deg=48.0)
    pose_world(arm_obj, "Head", rx_deg=-14.0, rz_deg=-34.0)
    pose_world(arm_obj, "Arm_R", rx_deg=4.0, ry_deg=-20.0, rz_deg=74.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=40.0, rz_deg=22.0)
    pose_world(arm_obj, "Arm_L", rx_deg=26.0, ry_deg=-32.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-28.0)
    pose_world(arm_obj, "Shin_L", rx_deg=34.0)
    pose_world(arm_obj, "Leg_R", rx_deg=22.0)
    pose_world(arm_obj, "Shin_R", rx_deg=18.0)
    key_all_bones(arm_obj, 15)

    reset_pose(arm_obj)
    key_all_bones(arm_obj, 24)
    push_action_to_nla(arm_obj, act_s, "Attack_Sword", 1, 24)

    anim_hit(arm_obj, 10)
    anim_death_collapse(arm_obj, 24, heavy=False, hips_z=0.86)
    return arm_obj, mesh_obj


def main():
    print("=== animate_core_characters.py START ===")
    raw_dir = os.path.join(PROJECT_ROOT, "blender", "raw_glb", "characters")
    out_dir = os.path.join(PROJECT_ROOT, "assets", "models", "characters")
    targets = [
        ("hero_player", os.path.join(raw_dir, "hero_player.glb"), process_hero_player),
        ("enemy_skeleton", os.path.join(raw_dir, "enemy_skeleton.glb"), process_enemy_skeleton),
    ]
    for name, src_path, fn in targets:
        arm_obj, mesh_obj = fn(src_path)
        out_path = os.path.join(out_dir, f"{name}_anim.glb")
        export_animated_glb(arm_obj, mesh_obj, out_path)
        tracks = [t.name for t in arm_obj.animation_data.nla_tracks]
        print(f"[OK] {name}_anim.glb | bones={len(arm_obj.data.bones)} | nla_tracks={tracks}")
    print("=== animate_core_characters.py COMPLETE ===")


if __name__ == "__main__":
    main()
