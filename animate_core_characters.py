"""
animate_core_characters.py — Blender 4.x / 5.x Rigging & NLA Animation Exporter for Hero Knight & Basic Skeleton.

Reuses shared rig, cleanup, pose, and glTF NLA export helpers from animate_expansion.py
to export `hero_player_anim.glb` and `enemy_skeleton_anim.glb`.
"""

import math
import os
import sys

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
        l_lift = max(0.0, -pass_wave) * 0.085
        r_lift = max(0.0, pass_wave) * 0.085
        pose_world(arm_obj, "Leg_L", rx_deg=-stride * step_ang, ry_deg=pass_wave * 3.5, loc=(0.0, 0.0, l_lift))
        pose_world(arm_obj, "Leg_R", rx_deg=stride * step_ang, ry_deg=pass_wave * 3.5, loc=(0.0, 0.0, r_lift))
        pose_world(arm_obj, "Arm_L", rx_deg=arm_phase * 32.0 - 10.0, ry_deg=-8.0 - abs(arm_phase) * 6.0)
        # Keep sword arm raised in ready guard so the blade tip stays well clear of Z=0
        pose_world(arm_obj, "Arm_R", rx_deg=-arm_phase * 20.0 - 24.0, ry_deg=11.0 + abs(arm_phase) * 6.0)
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
    pose_world(arm_obj, "Hips", rx_deg=16.0, rz_deg=-8.0, loc=(0.0, 0.02, -hips_z * 0.16))
    pose_world(arm_obj, "Spine", rx_deg=22.0, rz_deg=-10.0)
    pose_world(arm_obj, "Head", rx_deg=24.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-22.0)
    pose_world(arm_obj, "Leg_R", rx_deg=14.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-24.0, ry_deg=-16.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-20.0, ry_deg=22.0)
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


def process_hero_player(filepath):
    meshes = import_and_prepare_meshes(filepath)
    body_obj = [m for m in meshes if "knightbody" in m.name.lower()][0]
    shield_obj = [m for m in meshes if "shield" in m.name.lower()][0]
    weapon_obj = [m for m in meshes if "weapon" in m.name.lower()][0]

    # Part masks: 0=Body, 1=WeaponRight(Arm_R), 2=ShieldLeft(Arm_L)
    tag_int_attribute(body_obj, "arm_mask", lambda co: 0)
    tag_int_attribute(weapon_obj, "arm_mask", lambda co: 1)
    tag_int_attribute(shield_obj, "arm_mask", lambda co: 2)

    cloak_verts_raw = tag_material_group(body_obj, ["MatCrimsonCloak"])
    tag_int_attribute(body_obj, "cape_mask", lambda co: 1 if co.y > 0.13 else 0)
    tag_int_attribute(weapon_obj, "cape_mask", lambda co: 0)
    tag_int_attribute(shield_obj, "cape_mask", lambda co: 0)

    # Custom join preferring body_obj active at index 0
    import bpy
    bpy.ops.object.select_all(action='DESELECT')
    for m in [body_obj, shield_obj, weapon_obj]:
        m.select_set(True)
    bpy.context.view_layer.objects.active = body_obj
    bpy.ops.object.join()
    mesh_obj = bpy.context.active_object
    mesh_obj.name = "HeroKnight_Mesh"

    arm_obj = create_armature("Armature", [
        {"name": "Root",  "head": (0.0, 0.0, 0.0),     "tail": (0.0, 0.0, 0.35),    "parent": None, "deform": False},
        {"name": "Hips",  "head": (0.0, 0.0, 0.88),    "tail": (0.0, 0.0, 1.04),    "parent": "Root"},
        {"name": "Spine", "head": (0.0, 0.0, 1.04),    "tail": (0.0, 0.0, 1.44),    "parent": "Hips"},
        {"name": "Head",  "head": (0.0, 0.0, 1.45),    "tail": (0.0, 0.0, 1.80),    "parent": "Spine"},
        {"name": "Arm_L", "head": (0.30, 0.0, 1.32),   "tail": (0.44, -0.14, 0.85), "parent": "Spine"},
        {"name": "Arm_R", "head": (-0.30, 0.0, 1.32),  "tail": (-0.44, -0.45, 0.88), "parent": "Spine"},
        {"name": "Cape",  "head": (0.0, 0.19, 1.38),   "tail": (0.0, 0.32, 0.25),   "parent": "Spine"},
        {"name": "Leg_L", "head": (0.14, -0.02, 0.86), "tail": (0.14, -0.02, 0.05), "parent": "Hips"},
        {"name": "Leg_R", "head": (-0.14, -0.02, 0.86), "tail": (-0.14, -0.02, 0.05), "parent": "Hips"},
    ])
    bind_with_auto_or_envelope(mesh_obj, arm_obj, use_auto=True)

    # Exclusive protection for sword arm (Arm_R), shield arm (Arm_L), cape, and core torso
    wep_verts = [i for i, item in enumerate(mesh_obj.data.attributes["arm_mask"].data) if item.value == 1]
    sh_verts = [i for i, item in enumerate(mesh_obj.data.attributes["arm_mask"].data) if item.value == 2]
    set_vertex_exclusive_weight(mesh_obj, wep_verts, "Arm_R", 1.0)
    set_vertex_exclusive_weight(mesh_obj, sh_verts, "Arm_L", 1.0)
    cape_verts = [i for i in cloak_verts_raw if mesh_obj.data.attributes["cape_mask"].data[i].value == 1]
    set_vertex_exclusive_weight(mesh_obj, cape_verts, "Cape", 1.0)
    guard_humanoid_weights(mesh_obj, arm_obj, inner_hip_x=0.25, arm_cut_z=1.16, wing_or_cape_bones=["Cape"])
    repair_zero_weights_and_normalize(mesh_obj, arm_obj, exclude_bones=["Root"])

    # 1. Idle (1-40 loop): agile knight guard stance with gentle shield poise & trailing cloak
    anim_humanoid_idle(arm_obj, 40, heavy=False, cape_bone="Cape", breath_z=0.03)

    # 2. Walk (1-20 loop): energetic sprint-stride with crisp cape trail & raised sword guard
    anim_hero_walk(arm_obj, 20)

    # 3. Dash (1-12 loop/hold): aerodynamic shield-ram lunge forward with trailing sword & natural cloak flow
    act_d = begin_action(arm_obj, "Dash")
    for f, dz, wing_lag in [(1, 0.08, 14.0), (6, 0.14, 18.0), (12, 0.08, 14.0)]:
        reset_pose(arm_obj)
        pose_world(arm_obj, "Hips", rx_deg=26.0, rz_deg=18.0, loc=(0.0, -0.10, dz))
        pose_world(arm_obj, "Spine", rx_deg=24.0, rz_deg=-26.0)
        pose_world(arm_obj, "Head", rx_deg=-34.0, rz_deg=10.0)
        pose_world(arm_obj, "Arm_L", rx_deg=-68.0, ry_deg=-18.0, rz_deg=-24.0)  # Shield braced straight forward
        pose_world(arm_obj, "Arm_R", rx_deg=48.0, ry_deg=20.0, rz_deg=-26.0)   # Sword swept back aerodynamically
        pose_world(arm_obj, "Leg_L", rx_deg=-34.0, loc=(0.0, 0.0, 0.06))
        pose_world(arm_obj, "Leg_R", rx_deg=38.0)
        pose_world(arm_obj, "Cape", rx_deg=wing_lag)
        key_all_bones(arm_obj, f)
    push_action_to_nla(arm_obj, act_d, "Dash", 1, 12)

    # 4. Attack_1 (1-16): snappy forehand diagonal cleave from right-high across to left-low
    act_a1 = begin_action(arm_obj, "Attack_1")
    key_all_bones(arm_obj, 1)
    # Windup right-back (f=4)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=-6.0, rz_deg=-24.0, loc=(-0.04, 0.05, -0.06))
    pose_world(arm_obj, "Spine", rx_deg=-10.0, rz_deg=-34.0)
    pose_world(arm_obj, "Head", rz_deg=28.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-84.0, ry_deg=24.0, rz_deg=-48.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-24.0, ry_deg=-24.0, rz_deg=-14.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-14.0)
    pose_world(arm_obj, "Leg_R", rx_deg=18.0)
    pose_world(arm_obj, "Cape", rx_deg=10.0, ry_deg=10.0)
    key_all_bones(arm_obj, 4)
    # Explosive slash sweep through across (f=8 -> f=10 follow-through!)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=16.0, rz_deg=26.0, loc=(0.06, -0.18, -0.08))
    pose_world(arm_obj, "Spine", rx_deg=26.0, rz_deg=44.0)
    pose_world(arm_obj, "Head", rx_deg=-10.0, rz_deg=-28.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-14.0, ry_deg=-12.0, rz_deg=64.0)
    pose_world(arm_obj, "Arm_L", rx_deg=18.0, ry_deg=-32.0, rz_deg=24.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-24.0)
    pose_world(arm_obj, "Leg_R", rx_deg=24.0)
    pose_world(arm_obj, "Cape", rx_deg=14.0, ry_deg=-14.0)
    key_all_bones(arm_obj, 8)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=12.0, rz_deg=32.0, loc=(0.08, -0.20, -0.06))
    pose_world(arm_obj, "Spine", rx_deg=20.0, rz_deg=50.0)
    pose_world(arm_obj, "Head", rx_deg=-14.0, rz_deg=-34.0)
    pose_world(arm_obj, "Arm_R", rx_deg=10.0, ry_deg=-22.0, rz_deg=86.0)
    pose_world(arm_obj, "Arm_L", rx_deg=24.0, ry_deg=-34.0, rz_deg=28.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-24.0)
    pose_world(arm_obj, "Leg_R", rx_deg=22.0)
    pose_world(arm_obj, "Cape", rx_deg=16.0, ry_deg=-16.0)
    key_all_bones(arm_obj, 10)
    reset_pose(arm_obj)
    key_all_bones(arm_obj, 16)
    push_action_to_nla(arm_obj, act_a1, "Attack_1", 1, 16)

    # 5. Attack_2 (1-16): agile reverse backhand cleave from left across to right!
    act_a2 = begin_action(arm_obj, "Attack_2")
    key_all_bones(arm_obj, 1)
    # Coil left across body (f=4)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=6.0, rz_deg=26.0, loc=(0.04, 0.04, -0.06))
    pose_world(arm_obj, "Spine", rx_deg=10.0, rz_deg=38.0)
    pose_world(arm_obj, "Head", rx_deg=-6.0, rz_deg=-28.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-36.0, ry_deg=-18.0, rz_deg=72.0)
    pose_world(arm_obj, "Arm_L", rx_deg=22.0, ry_deg=-26.0, rz_deg=18.0)
    pose_world(arm_obj, "Leg_L", rx_deg=14.0)
    pose_world(arm_obj, "Leg_R", rx_deg=-18.0)
    pose_world(arm_obj, "Cape", rx_deg=8.0, ry_deg=-10.0)
    key_all_bones(arm_obj, 4)
    # Reverse whip open to right (f=8 -> f=10 overshoot)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=14.0, rz_deg=-26.0, loc=(-0.06, -0.18, -0.05))
    pose_world(arm_obj, "Spine", rx_deg=22.0, rz_deg=-42.0)
    pose_world(arm_obj, "Head", rx_deg=-10.0, rz_deg=26.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-64.0, ry_deg=34.0, rz_deg=-52.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-30.0, ry_deg=-18.0, rz_deg=-22.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-24.0)
    pose_world(arm_obj, "Leg_R", rx_deg=22.0)
    pose_world(arm_obj, "Cape", rx_deg=14.0, ry_deg=14.0)
    key_all_bones(arm_obj, 8)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=10.0, rz_deg=-32.0, loc=(-0.08, -0.20, -0.04))
    pose_world(arm_obj, "Spine", rx_deg=18.0, rz_deg=-48.0)
    pose_world(arm_obj, "Head", rx_deg=-12.0, rz_deg=34.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-48.0, ry_deg=44.0, rz_deg=-74.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-38.0, ry_deg=-16.0, rz_deg=-28.0)
    pose_world(arm_obj, "Cape", rx_deg=16.0, ry_deg=16.0)
    key_all_bones(arm_obj, 10)
    reset_pose(arm_obj)
    key_all_bones(arm_obj, 16)
    push_action_to_nla(arm_obj, act_a2, "Attack_2", 1, 16)

    # 6. Attack_3 (1-22): airborne 360 whirlwind finisher cleave!
    act_a3 = begin_action(arm_obj, "Attack_3")
    key_all_bones(arm_obj, 1)
    # Deep crouch coil (f=4)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=14.0, rz_deg=-42.0, loc=(0.0, 0.04, -0.14))
    pose_world(arm_obj, "Spine", rx_deg=18.0, rz_deg=-22.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-38.0, ry_deg=26.0, rz_deg=-42.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-24.0, ry_deg=-24.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-24.0)
    pose_world(arm_obj, "Leg_R", rx_deg=20.0)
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
        pose_world(arm_obj, "Arm_R", rx_deg=arm_r_rx, ry_deg=54.0, rz_deg=28.0)  # Sword extended horizontally wide!
        pose_world(arm_obj, "Arm_L", rx_deg=-20.0, ry_deg=-38.0)
        pose_world(arm_obj, "Leg_L", rx_deg=-22.0)
        pose_world(arm_obj, "Leg_R", rx_deg=26.0)
        pose_world(arm_obj, "Cape", rx_deg=14.0, ry_deg=-16.0)
        key_all_bones(arm_obj, f)
    # Land squash + snap settle (f=17 -> f=22)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=10.0, rz_deg=360.0, loc=(0.0, -0.08, -0.10))
    pose_world(arm_obj, "Spine", rx_deg=16.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-16.0)
    pose_world(arm_obj, "Leg_R", rx_deg=16.0)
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
        {"name": "Root",  "head": (0.0, 0.0, 0.0),     "tail": (0.0, 0.0, 0.35),    "parent": None, "deform": False},
        {"name": "Hips",  "head": (0.0, 0.0, 0.86),    "tail": (0.0, 0.0, 1.02),    "parent": "Root"},
        {"name": "Spine", "head": (0.0, 0.0, 1.02),    "tail": (0.0, 0.0, 1.44),    "parent": "Hips"},
        {"name": "Head",  "head": (0.0, 0.0, 1.46),    "tail": (0.0, 0.0, 1.76),    "parent": "Spine"},
        {"name": "Arm_L", "head": (0.26, 0.0, 1.32),   "tail": (0.39, -0.08, 0.68), "parent": "Spine"},
        {"name": "Arm_R", "head": (-0.26, 0.0, 1.32),  "tail": (-0.37, -0.45, 0.88), "parent": "Spine"},
        {"name": "Leg_L", "head": (0.14, -0.02, 0.84), "tail": (0.14, -0.02, 0.04), "parent": "Hips"},
        {"name": "Leg_R", "head": (-0.14, -0.02, 0.84), "tail": (-0.14, -0.02, 0.04), "parent": "Hips"},
    ])
    bind_with_auto_or_envelope(mesh_obj, arm_obj, use_auto=True)

    # Exclusive weight on WeaponArm -> Arm_R + keep ribcage solid with Spine so ribs never tear!
    arm_verts = [i for i, item in enumerate(mesh_obj.data.attributes["arm_mask"].data) if item.value == 1]
    set_vertex_exclusive_weight(mesh_obj, arm_verts, "Arm_R", 1.0)
    rib_verts = [
        i for i, v in enumerate(mesh_obj.data.vertices)
        if mesh_obj.data.attributes["arm_mask"].data[i].value == 0
        and 0.96 <= v.co.z <= 1.44
        and abs(v.co.x) <= 0.21
    ]
    set_vertex_exclusive_weight(mesh_obj, rib_verts, "Spine", 1.0)
    guard_humanoid_weights(mesh_obj, arm_obj, inner_hip_x=0.22, arm_cut_z=1.12)
    repair_zero_weights_and_normalize(mesh_obj, arm_obj, exclude_bones=["Root"])

    anim_humanoid_idle(arm_obj, 40, heavy=False, breath_z=0.025)
    anim_humanoid_walk(arm_obj, 24, heavy=False)

    # Attack_Sword (1-24): crouch rattle coil -> 3-frame lunging blade slash -> follow-through -> recover
    act_s = begin_action(arm_obj, "Attack_Sword")
    key_all_bones(arm_obj, 1)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=-6.0, rz_deg=-22.0, loc=(-0.04, 0.06, -0.07))
    pose_world(arm_obj, "Spine", rx_deg=-12.0, rz_deg=-30.0)
    pose_world(arm_obj, "Head", rx_deg=-6.0, rz_deg=22.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-92.0, ry_deg=22.0, rz_deg=-42.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-26.0, ry_deg=-24.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-14.0)
    pose_world(arm_obj, "Leg_R", rx_deg=18.0)
    key_all_bones(arm_obj, 8)

    # Peak coil slightly higher at f=10
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=-10.0, rz_deg=-26.0, loc=(-0.05, 0.08, -0.05))
    pose_world(arm_obj, "Spine", rx_deg=-16.0, rz_deg=-36.0)
    pose_world(arm_obj, "Head", rx_deg=-8.0, rz_deg=28.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-108.0, ry_deg=24.0, rz_deg=-48.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-32.0, ry_deg=-28.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-16.0)
    pose_world(arm_obj, "Leg_R", rx_deg=20.0)
    key_all_bones(arm_obj, 10)

    # 3-frame snap lunge & wide horizontal cleave (f=13 -> f=15 overshoot)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=16.0, rz_deg=26.0, loc=(0.06, -0.18, -0.08))
    pose_world(arm_obj, "Spine", rx_deg=28.0, rz_deg=44.0)
    pose_world(arm_obj, "Head", rx_deg=-8.0, rz_deg=-26.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-16.0, ry_deg=-12.0, rz_deg=64.0)
    pose_world(arm_obj, "Arm_L", rx_deg=22.0, ry_deg=-30.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-24.0)
    pose_world(arm_obj, "Leg_R", rx_deg=24.0)
    key_all_bones(arm_obj, 13)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=14.0, rz_deg=32.0, loc=(0.08, -0.20, -0.06))
    pose_world(arm_obj, "Spine", rx_deg=22.0, rz_deg=48.0)
    pose_world(arm_obj, "Head", rx_deg=-14.0, rz_deg=-34.0)
    pose_world(arm_obj, "Arm_R", rx_deg=8.0, ry_deg=-20.0, rz_deg=82.0)
    pose_world(arm_obj, "Arm_L", rx_deg=26.0, ry_deg=-32.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-24.0)
    pose_world(arm_obj, "Leg_R", rx_deg=22.0)
    key_all_bones(arm_obj, 15)

    reset_pose(arm_obj)
    key_all_bones(arm_obj, 24)
    push_action_to_nla(arm_obj, act_s, "Attack_Sword", 1, 24)

    anim_hit(arm_obj, 10)
    anim_death_collapse(arm_obj, 24, heavy=False, hips_z=0.86)
    return arm_obj, mesh_obj


def main():
    print("=== animate_core_characters.py START ===")
    char_dir = os.path.join(PROJECT_ROOT, "assets", "models", "characters")
    targets = [
        ("hero_player", os.path.join(char_dir, "hero_player.glb"), process_hero_player),
        ("enemy_skeleton", os.path.join(char_dir, "enemy_skeleton.glb"), process_enemy_skeleton),
    ]
    for name, src_path, fn in targets:
        arm_obj, mesh_obj = fn(src_path)
        out_path = os.path.join(char_dir, f"{name}_anim.glb")
        export_animated_glb(arm_obj, mesh_obj, out_path)
        tracks = [t.name for t in arm_obj.animation_data.nla_tracks]
        print(f"[OK] {name}_anim.glb | bones={len(arm_obj.data.bones)} | nla_tracks={tracks}")
    print("=== animate_core_characters.py COMPLETE ===")


if __name__ == "__main__":
    main()
