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
from auto_rig_character import (
    _repair_zero_weights_and_clamp as auto_rig_repair_weights,
    bind_mesh_to_armature as bind_standard_armature,
    build_armature as build_standard_armature,
    compute_joint_layout,
)
from generate_biped_animations import (
    BONE_MAP,
    FPS as BIPED_FPS,
    apply_attack_curve_shaping,
    apply_bezier_curves,
    begin_clean_action,
    build_bone_lookup,
    finalize_action_and_nla,
    generate_run_action,
    generate_sword_attack_action,
    generate_walk_action,
    key_resolved_bones,
    pose_bone,
    reset_pose as reset_biped_pose,
)
from standard_rig_common import (
    anim_standard_death,
    anim_standard_hit,
    anim_standard_idle,
    apply_standard_biped_weights,
    measure_rig_scale,
    pose_legs_ik_scaled,
    set_biped_guard_pose,
)


def _pose_knight_legs_ik(arm_obj, lookup, l_loc=(0.0, 0.0, 0.0), l_rx=0.0, l_rz=0.0, l_toe=0.0,
                          r_loc=(0.0, 0.0, 0.0), r_rx=0.0, r_rz=0.0, r_toe=0.0,
                          pole_l=(0.02, -0.04, 0.0), pole_r=(-0.02, 0.04, 0.0)):
    pose_bone(arm_obj, lookup, "IK_Foot_L", rx_deg=l_rx, rz_deg=l_rz, loc=l_loc)
    pose_bone(arm_obj, lookup, "Toe_L", rx_deg=l_toe)
    pose_bone(arm_obj, lookup, "IK_Foot_R", rx_deg=r_rx, rz_deg=r_rz, loc=r_loc)
    pose_bone(arm_obj, lookup, "Toe_R", rx_deg=r_toe)
    pose_bone(arm_obj, lookup, "Pole_Knee_L", loc=pole_l)
    pose_bone(arm_obj, lookup, "Pole_Knee_R", loc=pole_r)


def _set_knight_guard_pose(arm_obj, lookup):
    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=4.0, rz_deg=-6.0, loc=(0.0, 0.0, -0.055))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=3.0, rz_deg=4.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=3.0, rz_deg=4.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=-2.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-3.0, rz_deg=0.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=4.0, rz_deg=-4.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-18.0, ry_deg=10.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-24.0)
    pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-6.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-4.0, rz_deg=4.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-14.0, ry_deg=-10.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-24.0)
    pose_bone(arm_obj, lookup, "Cape", rx_deg=10.0)
    _pose_knight_legs_ik(
        arm_obj, lookup,
        l_loc=(0.015, -0.105, 0.0), l_rx=0.0, l_toe=0.0,
        r_loc=(-0.015, 0.095, 0.0), r_rx=4.0, r_toe=-4.0,
        pole_l=(0.025, -0.08, 0.0), pole_r=(-0.025, 0.06, 0.0),
    )


def anim_hero_idle_ik(arm_obj, lookup, end_frame=40, breath_z=0.022):
    """Guardia atlética del caballero con pies IK clavados en el suelo y respiración orgánica."""
    act = begin_clean_action(arm_obj, "Idle", BIPED_FPS)
    prev_eulers = {}
    span = max(end_frame - 1, 1)
    frames = list(range(1, end_frame, 2))
    if frames[-1] != end_frame:
        frames.append(end_frame)

    for f in frames:
        t = 2.0 * math.pi * (f - 1) / span
        b_hips = 0.5 - 0.5 * math.cos(t)
        b_chest = 0.5 - 0.5 * math.cos(t - 0.45)
        b_head = 0.5 - 0.5 * math.cos(t - 0.90)
        b_arms = 0.5 - 0.5 * math.cos(t - 0.70)
        sway = math.sin(t)
        sway_lag = math.sin(t - 0.65)
        head_scan = math.sin(t - 0.35) * 6.0 + math.sin(t * 2.0) * 1.5

        reset_biped_pose(arm_obj)
        hip_dz = -0.055 + (b_hips * 2.0 - 1.0) * breath_z * 0.55
        pose_bone(
            arm_obj, lookup, "Hips",
            rx_deg=4.0 + (b_hips - 0.5) * 3.0,
            ry_deg=sway * 2.0,
            rz_deg=-5.0 + sway * 3.0,
            loc=(sway * 0.018, 0.0, hip_dz),
        )
        pose_bone(arm_obj, lookup, "Spine", rx_deg=3.0 + (b_chest - 0.5) * 3.0, ry_deg=-sway_lag * 1.8, rz_deg=3.0 - sway * 2.5)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=3.0 + (b_chest - 0.5) * 4.5, ry_deg=-sway_lag * 1.8, rz_deg=4.0 - sway * 2.5)
        pose_bone(arm_obj, lookup, "Neck", rx_deg=-2.0 - (b_head - 0.5) * 2.5, rz_deg=head_scan * 0.35)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-3.0 - (b_head - 0.5) * 4.5, ry_deg=sway_lag * 2.0, rz_deg=head_scan * 0.65)

        pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=3.0 + (b_chest - 0.5) * 3.0, rz_deg=-4.0)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-18.0 + (b_arms - 0.5) * 7.5, ry_deg=10.0 + sway_lag * 3.0, rz_deg=-sway * 2.5)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-24.0 + (b_head - 0.5) * 7.0)
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-6.0 + (b_arms - 0.5) * 4.0)

        pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-3.0 - (b_chest - 0.5) * 3.0, rz_deg=4.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-14.0 + (b_arms - 0.5) * 6.5, ry_deg=-10.0 - sway_lag * 3.0, rz_deg=-sway * 2.5)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-24.0 + (b_head - 0.5) * 6.0)
        pose_bone(arm_obj, lookup, "Cape", rx_deg=10.0 + (b_head - 0.5) * 4.5, ry_deg=-sway_lag * 3.5)

        _pose_knight_legs_ik(
            arm_obj, lookup,
            l_loc=(0.015, -0.105, 0.0), l_rx=0.0, l_toe=0.0,
            r_loc=(-0.015, 0.095, 0.0), r_rx=4.0, r_toe=-4.0,
            pole_l=(0.025 + sway * 0.015, -0.08, 0.0),
            pole_r=(-0.025 + sway * 0.015, 0.06, 0.0),
        )
        key_resolved_bones(arm_obj, lookup, f, prev_eulers)

    apply_bezier_curves(act, arm_obj, cyclic=True)
    finalize_action_and_nla(arm_obj, act, "Idle", 1, end_frame, push_nla=True)
    return act


def anim_hero_hit_ik(arm_obj, lookup, end_frame=10):
    """Retroceso seco de impacto con pies IK firmemente apoyados en el suelo."""
    act = begin_clean_action(arm_obj, "Hit", BIPED_FPS)
    prev_eulers = {}

    _set_knight_guard_pose(arm_obj, lookup)
    key_resolved_bones(arm_obj, lookup, 1, prev_eulers)

    f_peak = max(3, round(end_frame * 0.35))
    f_rec = max(f_peak + 2, round(end_frame * 0.65))

    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=-14.0, rz_deg=12.0, loc=(-0.02, 0.06, -0.07))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=-12.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=-14.0, rz_deg=12.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=-14.0, rz_deg=-10.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-20.0, rz_deg=-14.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-14.0, rz_deg=12.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-42.0, ry_deg=-24.0, rz_deg=16.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-34.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=14.0, rz_deg=-16.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=24.0, ry_deg=32.0, rz_deg=-18.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-28.0)
    pose_bone(arm_obj, lookup, "Hand_R", rx_deg=10.0)
    pose_bone(arm_obj, lookup, "Cape", rx_deg=-18.0, ry_deg=-8.0)
    _pose_knight_legs_ik(
        arm_obj, lookup,
        l_loc=(0.02, -0.11, 0.01), l_rx=-8.0, l_toe=4.0,
        r_loc=(-0.02, 0.11, 0.0), r_rx=6.0, r_toe=-6.0,
        pole_l=(0.03, -0.06, 0.0), pole_r=(-0.03, 0.08, 0.0),
    )
    key_resolved_bones(arm_obj, lookup, f_peak, prev_eulers)

    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=-4.0, rz_deg=4.0, loc=(-0.01, 0.03, -0.075))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=-4.0, rz_deg=4.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=-6.0, rz_deg=4.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-8.0, rz_deg=-6.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-24.0, ry_deg=-14.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-28.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-6.0, ry_deg=18.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-26.0)
    pose_bone(arm_obj, lookup, "Cape", rx_deg=16.0)
    _pose_knight_legs_ik(
        arm_obj, lookup,
        l_loc=(0.02, -0.10, 0.0), l_rx=0.0, l_toe=0.0,
        r_loc=(-0.02, 0.10, 0.0), r_rx=4.0, r_toe=-4.0,
        pole_l=(0.025, -0.07, 0.0), pole_r=(-0.025, 0.07, 0.0),
    )
    key_resolved_bones(arm_obj, lookup, f_rec, prev_eulers)

    _set_knight_guard_pose(arm_obj, lookup)
    key_resolved_bones(arm_obj, lookup, end_frame, prev_eulers)

    apply_bezier_curves(act, arm_obj, cyclic=False)
    finalize_action_and_nla(arm_obj, act, "Hit", 1, end_frame, push_nla=True)
    return act


def anim_hero_death_ik(arm_obj, lookup, end_frame=28, hips_z=0.88):
    """Colapso completo del caballero sin atravesar el suelo usando cadenas completas + Leg IK."""
    act = begin_clean_action(arm_obj, "Death", BIPED_FPS)
    prev_eulers = {}

    _set_knight_guard_pose(arm_obj, lookup)
    key_resolved_bones(arm_obj, lookup, 1, prev_eulers)

    buckle = max(4, round(end_frame * 0.22))
    recoil = max(buckle + 3, round(end_frame * 0.44))
    impact = max(recoil + 4, round(end_frame * 0.76))
    bounce = max(impact + 2, round(end_frame * 0.88))

    # Rodillas se doblan al frente mientras los pies quedan atrás apoyados en punteras
    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=18.0, rz_deg=-8.0, loc=(0.0, 0.02, -0.26))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=12.0, rz_deg=-6.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=14.0, rz_deg=-6.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=10.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=16.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-8.0, rz_deg=8.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-24.0, ry_deg=-16.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-32.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=10.0, rz_deg=-10.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-20.0, ry_deg=22.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-28.0)
    pose_bone(arm_obj, lookup, "Cape", rx_deg=12.0)
    _pose_knight_legs_ik(
        arm_obj, lookup,
        l_loc=(0.02, 0.04, 0.02), l_rx=26.0, l_toe=-24.0,
        r_loc=(-0.02, 0.08, 0.03), r_rx=32.0, r_toe=-28.0,
        pole_l=(0.04, -0.18, -0.10), pole_r=(-0.04, -0.16, -0.10),
    )
    key_resolved_bones(arm_obj, lookup, buckle, prev_eulers)

    # Desplome hacia atrás abriendo escudo y brazo de espada (capa elevada para no hundirse)
    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=-30.0, rz_deg=-12.0, loc=(0.0, 0.14, -0.18))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=-14.0, rz_deg=8.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=-16.0, rz_deg=8.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=-14.0, rz_deg=6.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-18.0, rz_deg=6.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-10.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-48.0, ry_deg=-24.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-24.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=14.0, rz_deg=-14.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-44.0, ry_deg=34.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-18.0)
    pose_bone(arm_obj, lookup, "Cape", rx_deg=-20.0)
    _pose_knight_legs_ik(
        arm_obj, lookup,
        l_loc=(0.04, -0.16, 0.02), l_rx=-28.0, l_toe=10.0,
        r_loc=(-0.05, -0.06, 0.01), r_rx=-18.0, r_toe=6.0,
        pole_l=(0.08, -0.02, 0.02), pole_r=(-0.08, 0.04, 0.02),
    )
    key_resolved_bones(arm_obj, lookup, recoil, prev_eulers)

    drop_z = -(hips_z - 0.34)
    for fr, h_rx, h_dz, head_rx in [
        (impact,    -84.0, drop_z,        -10.0),
        (bounce,    -78.0, drop_z + 0.04,  -2.0),
        (end_frame, -84.0, drop_z,        -10.0),
    ]:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=h_rx, rz_deg=-16.0, loc=(0.0, 0.34, h_dz))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=-4.0)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=-4.0)
        pose_bone(arm_obj, lookup, "Neck", rx_deg=-4.0, rz_deg=8.0)
        pose_bone(arm_obj, lookup, "Head", rx_deg=head_rx, rz_deg=14.0)
        pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-8.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-2.0, ry_deg=-24.0, rz_deg=8.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-12.0)
        pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=12.0)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=24.0, ry_deg=42.0, rz_deg=-12.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-10.0)
        pose_bone(arm_obj, lookup, "Cape", rx_deg=-20.0, rz_deg=8.0)
        _pose_knight_legs_ik(
            arm_obj, lookup,
            l_loc=(0.05, -0.34, 0.01), l_rx=-64.0, l_rz=-8.0, l_toe=14.0,
            r_loc=(-0.06, -0.30, 0.01), r_rx=-58.0, r_rz=12.0, r_toe=12.0,
            pole_l=(0.12, 0.35, 0.02), pole_r=(-0.12, 0.35, 0.02),
        )
        key_resolved_bones(arm_obj, lookup, fr, prev_eulers)

    apply_bezier_curves(act, arm_obj, cyclic=False)
    finalize_action_and_nla(arm_obj, act, "Death", 1, end_frame, push_nla=True)
    return act


def _guard_knight_weights(mesh_obj, arm_obj):
    """Refina pesos por isla de armadura del Caballero (24 huesos estándar) sin mezclar piernas ni placas rígidas."""
    bpy.ops.object.mode_set(mode='OBJECT')
    arm_mask_data = mesh_obj.data.attributes["arm_mask"].data
    cape_mask_data = mesh_obj.data.attributes["cape_mask"].data
    cloak_set = set(tag_material_group(mesh_obj, ["MatCrimsonCloak"]))

    def _set_weights(v_idx, weights_dict):
        for vg in mesh_obj.vertex_groups:
            vg.remove([v_idx])
        for bname, w in weights_dict.items():
            if w <= 1e-5 or bname not in arm_obj.data.bones:
                continue
            vg = mesh_obj.vertex_groups.get(bname)
            if vg is None:
                vg = mesh_obj.vertex_groups.new(name=bname)
            vg.add([v_idx], w, 'REPLACE')

    # Eliminar pesos residuales de huesos de control o de Weapon_R
    for ctrl in ("Root", "Weapon_R", "IK_Foot.L", "IK_Foot.R", "Pole_Knee.L", "Pole_Knee.R"):
        vg = mesh_obj.vertex_groups.get(ctrl)
        if vg is not None:
            mesh_obj.vertex_groups.remove(vg)

    bm = bmesh.new()
    bm.from_mesh(mesh_obj.data)
    bm.verts.ensure_lookup_table()
    seen = set()
    islands = []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack = [v]
        comp = []
        while stack:
            cur = stack.pop()
            if cur.index in seen:
                continue
            seen.add(cur.index)
            comp.append((cur.index, cur.co.copy()))
            for e in cur.link_edges:
                stack.append(e.other_vert(cur))
        islands.append(comp)
    bm.free()

    for comp in islands:
        idxs = [i for i, _ in comp]
        cos = [c for _, c in comp]
        masks = [arm_mask_data[i].value for i in idxs]
        cape_hits = sum(1 for i in idxs if i in cloak_set and cape_mask_data[i].value == 1)
        n = float(len(idxs))
        cx = sum(c.x for c in cos) / n
        cy = sum(c.y for c in cos) / n
        cz = sum(c.z for c in cos) / n
        min_x = min(c.x for c in cos)
        max_x = max(c.x for c in cos)
        min_z = min(c.z for c in cos)
        max_z = max(c.z for c in cos)
        max_abs_x = max(abs(min_x), abs(max_x))

        # 1. Brazo derecho de arma (WeaponRight): brazo + antebrazo + guantelete rígidos
        if all(m == 1 for m in masks):
            if cz >= 1.05:
                tgt = "UpperArm.R"
            elif cy <= -0.17:
                tgt = "Hand.R"
            else:
                tgt = "LowerArm.R"
            for i in idxs:
                _set_weights(i, {tgt: 1.0})
            continue

        # 2. Escudo y antebrazo izquierdo (ShieldLeft): 100% rígido a LowerArm.L
        if all(m == 2 for m in masks):
            for i in idxs:
                _set_weights(i, {"LowerArm.L": 1.0})
            continue

        # 3. Capa carmesí trasera: 100% Cape
        if cape_hits == len(idxs):
            for i in idxs:
                _set_weights(i, {"Cape": 1.0})
            continue

        side = "L" if cx >= 0.0 else "R"

        # 4. Casco, visor, cimera y ojos: Head rígido (con transición suave en cuello bajo)
        if cz > 1.50 or min_z > 1.425:
            for i, co in comp:
                if co.z < 1.445:
                    _set_weights(i, {"Head": 0.72, "Neck": 0.28})
                else:
                    _set_weights(i, {"Head": 1.0})
            continue

        # 5. Gorguera / cuello
        if 1.40 <= cz <= 1.51 and max_abs_x <= 0.10:
            for i, co in comp:
                t = max(0.0, min(1.0, (co.z - 1.42) / 0.08))
                _set_weights(i, {"Neck": 0.35 + 0.45 * t, "Chest": 0.65 - 0.45 * t})
            continue

        # 6. Hombreras altas, cuello de hombrera y faldón inferior de hombrera
        if cz >= 1.35 and 0.16 <= abs(cx) <= 0.25 and max_z >= 1.41:
            for i in idxs:
                _set_weights(i, {f"Shoulder.{side}": 0.70, "Chest": 0.30})
            continue
        if cz >= 1.26 and abs(cx) > 0.22:
            for i in idxs:
                _set_weights(i, {f"Shoulder.{side}": 0.60, f"UpperArm.{side}": 0.40})
            continue
        if 1.15 <= cz < 1.26 and abs(cx) > 0.24 and min_z >= 1.14:
            for i in idxs:
                _set_weights(i, {f"UpperArm.{side}": 0.85, f"Shoulder.{side}": 0.15})
            continue

        # 7. Brazo izquierdo en KnightBody (manga + banda + codera + brazal + guantelete)
        if cx > 0.24 and 0.96 <= cz <= 1.28:
            for i in idxs:
                _set_weights(i, {"UpperArm.L": 1.0})
            continue
        if cx > 0.29 and 0.75 <= cz <= 1.08:
            tgt_l = "Hand.L" if (cy <= -0.17 and cz < 0.91) else "LowerArm.L"
            for i in idxs:
                _set_weights(i, {tgt_l: 1.0})
            continue

        # 8. Peto, cuello de capa y tablero frontal
        if min_z >= 0.95 and cz >= 1.20 and max_abs_x <= 0.26:
            for i, co in comp:
                if i in cloak_set and cape_mask_data[i].value == 1:
                    _set_weights(i, {"Cape": 1.0})
                elif co.z >= 1.20:
                    _set_weights(i, {"Chest": 1.0})
                else:
                    t = max(0.0, min(1.0, (co.z - 1.02) / 0.18))
                    _set_weights(i, {"Chest": t, "Spine": 1.0 - t})
            continue

        if 0.96 <= cz < 1.24 and max_abs_x <= 0.24:
            for i, co in comp:
                if co.z >= 1.22:
                    _set_weights(i, {"Chest": 0.70, "Spine": 0.30})
                elif co.z >= 1.01:
                    _set_weights(i, {"Spine": 1.0})
                else:
                    t = max(0.0, min(1.0, (co.z - 0.92) / 0.09))
                    _set_weights(i, {"Spine": t, "Hips": 1.0 - t})
            continue

        # 9. Cinturón, hebilla y pelvis
        if 0.71 <= cz <= 1.01 and max_abs_x <= 0.22:
            for i, co in comp:
                if co.z >= 0.94:
                    _set_weights(i, {"Hips": 0.78, "Spine": 0.22})
                else:
                    _set_weights(i, {"Hips": 1.0})
            continue

        # 10. Escarcelas laterales de cadera y correas
        if 0.62 <= cz < 0.94 and abs(cx) > 0.10:
            for i in idxs:
                _set_weights(i, {"Hips": 0.65, f"UpperLeg.{side}": 0.35})
            continue

        # 11. Botas (tobillos, empeine y puntera para Toe.L/R)
        if max_z <= 0.155 and cy <= 0.125:
            for i, co in comp:
                if co.z > 0.105:
                    _set_weights(i, {f"Foot.{side}": 0.75, f"LowerLeg.{side}": 0.25})
                elif co.y < -0.095:
                    t = max(0.0, min(1.0, (-0.095 - co.y) / 0.085))
                    _set_weights(i, {f"Toe.{side}": t * 0.90, f"Foot.{side}": 1.0 - t * 0.90})
                else:
                    _set_weights(i, {f"Foot.{side}": 1.0})
            continue

        # 12. Espinilleras, rodilleras y muslos con transición suave en la articulación de rodilla (0.43..0.55)
        if min_z >= 0.10 and max_z <= 0.525 and abs(cx) >= 0.06:
            for i, co in comp:
                if co.z > 0.455:
                    t = max(0.0, min(1.0, (co.z - 0.455) / 0.075))
                    _set_weights(i, {f"LowerLeg.{side}": 1.0 - 0.45 * t, f"UpperLeg.{side}": 0.45 * t})
                else:
                    _set_weights(i, {f"LowerLeg.{side}": 1.0})
            continue
        if 0.40 <= min_z and max_z <= 0.58 and 0.45 <= cz <= 0.53 and abs(cx) >= 0.06:
            for i in idxs:
                _set_weights(i, {f"UpperLeg.{side}": 0.55, f"LowerLeg.{side}": 0.45})
            continue
        if 0.42 <= cz <= 0.88 and abs(cx) >= 0.05 and max_abs_x <= 0.26:
            for i, co in comp:
                if co.z >= 0.80:
                    _set_weights(i, {f"UpperLeg.{side}": 0.75, "Hips": 0.25})
                elif co.z < 0.52:
                    t = max(0.0, min(1.0, (0.52 - co.z) / 0.09))
                    _set_weights(i, {f"UpperLeg.{side}": 1.0 - 0.50 * t, f"LowerLeg.{side}": 0.50 * t})
                else:
                    _set_weights(i, {f"UpperLeg.{side}": 1.0})
            continue

    repaired = auto_rig_repair_weights(mesh_obj, arm_obj)
    for ctrl in ("Root", "Weapon_R"):
        if ctrl in arm_obj.data.bones:
            arm_obj.data.bones[ctrl].use_deform = True
    bpy.ops.object.select_all(action='DESELECT')
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='POSE')
    print(f"[OK] Guardados pesos estándar del Caballero (repaired_zero={repaired})")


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
        is_sword_mat = (
            mat_name == "MatBladeSteel"
            or (mat_name in ("MatLeatherDark", "MatGoldMuted") and c.z < 0.98 and c.y < -0.04)
        )
        if is_sword_mat or is_crossguard:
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
    tag_int_attribute(body_obj, "cape_mask", lambda co: 1 if (co.y > 0.145 and co.z < 1.395) else 0)
    tag_int_attribute(weapon_obj, "cape_mask", lambda co: 0)
    tag_int_attribute(shield_obj, "cape_mask", lambda co: 0)

    bpy.ops.object.select_all(action='DESELECT')
    for m in [body_obj, shield_obj, weapon_obj]:
        m.select_set(True)
    bpy.context.view_layer.objects.active = body_obj
    bpy.ops.object.join()
    mesh_obj = bpy.context.active_object
    mesh_obj.name = "HeroKnight_Mesh"

    joints = compute_joint_layout(mesh_obj)
    # Anclar proporciones exactas y simétricas al esqueleto acorazado del Caballero
    joints["Root"]  = (Vector((0.0, 0.0, 0.0)),   Vector((0.0, 0.0, 0.35)))
    joints["Hips"]  = (Vector((0.0, 0.0, 0.88)),  Vector((0.0, 0.0, 1.02)))
    joints["Spine"] = (Vector((0.0, 0.0, 1.02)),  Vector((0.0, 0.0, 1.24)))
    joints["Chest"] = (Vector((0.0, 0.0, 1.24)),  Vector((0.0, 0.0, 1.43)))
    joints["Neck"]  = (Vector((0.0, 0.0, 1.43)),  Vector((0.0, 0.0, 1.50)))
    joints["Head"]  = (Vector((0.0, 0.0, 1.50)),  Vector((0.0, 0.0, 1.77)))
    joints["meta"].update({"cx": 0.0, "body_y": 0.0, "leg_x": 0.155, "knee_z": 0.49, "arm_pose": "HANGING"})

    for side in ("L", "R"):
        sx = 1.0 if side == "L" else -1.0
        joints[f"Shoulder_{side}"] = (Vector((sx * 0.09, 0.0, 1.34)),   Vector((sx * 0.295, 0.0, 1.32)))
        joints[f"UpperArm_{side}"] = (Vector((sx * 0.295, 0.0, 1.32)),  Vector((sx * 0.395, -0.05, 1.03)))
        joints[f"LowerArm_{side}"] = (Vector((sx * 0.395, -0.05, 1.03)), Vector((sx * 0.440, -0.20, 0.86)))
        joints[f"Hand_{side}"]     = (Vector((sx * 0.440, -0.20, 0.86)), Vector((sx * 0.440, -0.31, 0.84)))
        joints[f"UpperLeg_{side}"] = (Vector((sx * 0.155, 0.0, 0.86)),  Vector((sx * 0.155, -0.025, 0.49)))
        joints[f"LowerLeg_{side}"] = (Vector((sx * 0.155, -0.025, 0.49)), Vector((sx * 0.155, 0.0, 0.10)))
        joints[f"Foot_{side}"]     = (Vector((sx * 0.155, 0.0, 0.10)),  Vector((sx * 0.155, -0.10, 0.02)))
        joints[f"Toe_{side}"]      = (Vector((sx * 0.155, -0.10, 0.02)), Vector((sx * 0.155, -0.18, 0.015)))

    arm_obj = build_standard_armature(
        joints,
        name="Armature",
        extra_bones=[{"name": "Cape", "head": (0.0, 0.19, 1.38), "tail": (0.0, 0.32, 0.25), "parent": "Chest", "deform": True}],
        weapon_spec=((-0.440, -0.210, 0.860), (-0.440, -0.510, 0.860)),
    )
    bind_standard_armature(mesh_obj, arm_obj)
    _guard_knight_weights(mesh_obj, arm_obj)

    lookup = build_bone_lookup(arm_obj, BONE_MAP)

    # 1. Idle (1-40 loop @ 30 FPS)
    anim_hero_idle_ik(arm_obj, lookup, 40, breath_z=0.022)

    # 2. Walk (1-30) + Run (1-18 con vuelo) + Sword_Attack (1-24 en 3 fases) @ 30 FPS con Leg IK
    generate_walk_action(arm_obj, lookup, "Walk", heavy=False, cape=True, sword_guard_arm=True)
    generate_run_action(arm_obj, lookup, "Run", heavy=False, cape=True, sword_guard_arm=True)
    generate_sword_attack_action(arm_obj, lookup, "Sword_Attack", heavy=False, cape=True)

    # 3. Dash (1-12 @ 30 FPS): embestida aerodinámica con escudo al frente y piernas IK recogidas
    act_d = begin_clean_action(arm_obj, "Dash", BIPED_FPS)
    prev_d = {}
    for f, dz, wing_lag in [(1, 0.03, -6.0), (6, 0.07, -10.0), (12, 0.03, -6.0)]:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=26.0, rz_deg=14.0, loc=(0.0, -0.10, dz))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=11.0, rz_deg=-10.0)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=13.0, rz_deg=-12.0)
        pose_bone(arm_obj, lookup, "Neck", rx_deg=-16.0, rz_deg=4.0)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-24.0, rz_deg=6.0)
        pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-8.0, rz_deg=10.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-68.0, ry_deg=-18.0, rz_deg=-18.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-24.0)
        pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=10.0, rz_deg=-10.0)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=34.0, ry_deg=18.0, rz_deg=-16.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-14.0)
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=6.0)
        pose_bone(arm_obj, lookup, "Cape", rx_deg=wing_lag)
        _pose_knight_legs_ik(
            arm_obj, lookup,
            l_loc=(0.02, -0.22, 0.14 + dz * 0.6), l_rx=-18.0, l_toe=4.0,
            r_loc=(-0.02, 0.25, 0.22 + dz * 0.6), r_rx=38.0, r_toe=-12.0,
            pole_l=(0.04, -0.18, 0.08), pole_r=(-0.04, 0.14, 0.12),
        )
        key_resolved_bones(arm_obj, lookup, f, prev_d)
    apply_bezier_curves(act_d, arm_obj, cyclic=True)
    finalize_action_and_nla(arm_obj, act_d, "Dash", 1, 12, push_nla=True)

    # 4. Attack_1 (1-18 @ 30 FPS): tajo diagonal descendente frontal con pies IK firmes
    act_a1 = begin_clean_action(arm_obj, "Attack_1", BIPED_FPS)
    prev_a1 = {}
    _set_knight_guard_pose(arm_obj, lookup)
    key_resolved_bones(arm_obj, lookup, 1, prev_a1)
    # Carga alta derecha (f=5)
    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=-4.0, rz_deg=-14.0, loc=(-0.03, 0.04, -0.09))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=-4.0, rz_deg=-10.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=-5.0, rz_deg=-12.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=2.0, rz_deg=12.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=3.0, rz_deg=22.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=18.0, rz_deg=-8.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-124.0, ry_deg=-32.0, rz_deg=-10.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=6.0)
    pose_bone(arm_obj, lookup, "Hand_R", rx_deg=14.0, ry_deg=-10.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-6.0, rz_deg=8.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-22.0, ry_deg=-16.0, rz_deg=12.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-28.0)
    pose_bone(arm_obj, lookup, "Cape", rx_deg=12.0, ry_deg=14.0)
    _pose_knight_legs_ik(
        arm_obj, lookup,
        l_loc=(0.02, -0.12, 0.03), l_rx=-12.0, l_toe=4.0,
        r_loc=(-0.02, 0.14, 0.0), r_rx=4.0, r_toe=-4.0,
        pole_l=(0.03, -0.10, 0.0), pole_r=(-0.03, 0.10, 0.0),
    )
    key_resolved_bones(arm_obj, lookup, 5, prev_a1)
    # Impacto f=9 & Extensión f=11 por delante
    for f, dz, hip_rz, sp_rz, ch_rz, ar_rx, ar_ry, ar_rz, fr_rx, hr_rx in [
        (9,  -0.11, 14.0, 12.0, 14.0, -64.0, -18.0, 10.0, -12.0, -24.0),
        (11, -0.10, 18.0, 14.0, 16.0, -46.0, -24.0, 16.0,  -8.0, -18.0),
    ]:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=12.0, rz_deg=hip_rz, loc=(0.04, -0.11, dz))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=8.0, rz_deg=sp_rz)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=10.0, rz_deg=ch_rz)
        pose_bone(arm_obj, lookup, "Neck", rx_deg=-6.0, rz_deg=-14.0)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-10.0, rz_deg=-24.0)
        pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=-8.0, rz_deg=12.0)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=ar_rx, ry_deg=ar_ry, rz_deg=ar_rz)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=fr_rx, rz_deg=8.0)
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=hr_rx, rz_deg=12.0)
        pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-8.0, rz_deg=-10.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=18.0, ry_deg=-28.0, rz_deg=16.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-22.0)
        pose_bone(arm_obj, lookup, "Cape", rx_deg=-10.0, ry_deg=-16.0)
        _pose_knight_legs_ik(
            arm_obj, lookup,
            l_loc=(0.03, -0.19, 0.0), l_rx=0.0, l_toe=0.0,
            r_loc=(-0.02, 0.16, 0.03), r_rx=20.0, r_toe=-16.0,
            pole_l=(0.04, -0.14, 0.0), pole_r=(-0.04, 0.12, 0.0),
        )
        key_resolved_bones(arm_obj, lookup, f, prev_a1)
    _set_knight_guard_pose(arm_obj, lookup)
    key_resolved_bones(arm_obj, lookup, 18, prev_a1)
    apply_attack_curve_shaping(act_a1, arm_obj, antic_end=5, impact_peak=9, follow_end=11)
    finalize_action_and_nla(arm_obj, act_a1, "Attack_1", 1, 18, push_nla=True)

    # 5. Attack_2 (1-18 @ 30 FPS): revés ágil derecha<-izquierda frontal con escudo despejado
    act_a2 = begin_clean_action(arm_obj, "Attack_2", BIPED_FPS)
    prev_a2 = {}
    _set_knight_guard_pose(arm_obj, lookup)
    key_resolved_bones(arm_obj, lookup, 1, prev_a2)
    # Carga cruzada izquierda (f=5)
    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=6.0, rz_deg=14.0, loc=(0.03, 0.04, -0.09))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=4.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=5.0, rz_deg=12.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=-4.0, rz_deg=-12.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-6.0, rz_deg=-20.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=-8.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-52.0, ry_deg=-26.0, rz_deg=16.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-28.0, rz_deg=14.0)
    pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-14.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-6.0, rz_deg=-8.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=14.0, ry_deg=-24.0, rz_deg=14.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-28.0)
    pose_bone(arm_obj, lookup, "Cape", rx_deg=-4.0, ry_deg=-12.0)
    _pose_knight_legs_ik(
        arm_obj, lookup,
        l_loc=(0.02, 0.12, 0.0), l_rx=6.0, l_toe=-6.0,
        r_loc=(-0.02, -0.14, 0.02), r_rx=-10.0, r_toe=4.0,
        pole_l=(0.03, 0.08, 0.0), pole_r=(-0.03, -0.10, 0.0),
    )
    key_resolved_bones(arm_obj, lookup, 5, prev_a2)
    # Barrido inverso abierto hacia adelante-derecha (f=9 -> f=11)
    for f, hip_rz, sp_rz, ch_rz, ar_rx, ar_ry, ar_rz, fr_rx, hr_rx in [
        (9,  -14.0, -10.0, -12.0, -78.0, 28.0, -14.0, -10.0, 14.0),
        (11, -18.0, -12.0, -14.0, -68.0, 38.0, -20.0,  -8.0, 18.0),
    ]:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=12.0, rz_deg=hip_rz, loc=(-0.04, -0.11, -0.09))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=8.0, rz_deg=sp_rz)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=10.0, rz_deg=ch_rz)
        pose_bone(arm_obj, lookup, "Neck", rx_deg=-6.0, rz_deg=14.0)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-10.0, rz_deg=22.0)
        pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=12.0, rz_deg=-10.0)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=ar_rx, ry_deg=ar_ry, rz_deg=ar_rz)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=fr_rx, rz_deg=-12.0)
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=hr_rx, rz_deg=-10.0)
        pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-6.0, rz_deg=8.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-18.0, ry_deg=-24.0, rz_deg=10.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-28.0)
        pose_bone(arm_obj, lookup, "Cape", rx_deg=-10.0, ry_deg=16.0)
        _pose_knight_legs_ik(
            arm_obj, lookup,
            l_loc=(0.02, -0.18, 0.0), l_rx=0.0, l_toe=0.0,
            r_loc=(-0.02, 0.16, 0.03), r_rx=18.0, r_toe=-14.0,
            pole_l=(0.04, -0.14, 0.0), pole_r=(-0.04, 0.12, 0.0),
        )
        key_resolved_bones(arm_obj, lookup, f, prev_a2)
    _set_knight_guard_pose(arm_obj, lookup)
    key_resolved_bones(arm_obj, lookup, 18, prev_a2)
    apply_attack_curve_shaping(act_a2, arm_obj, antic_end=5, impact_peak=9, follow_end=11)
    finalize_action_and_nla(arm_obj, act_a2, "Attack_2", 1, 18, push_nla=True)

    # 6. Attack_3 (1-24 @ 30 FPS): torbellino aéreo de 360° girando pies e IK Poles en órbita limpia
    act_a3 = begin_clean_action(arm_obj, "Attack_3", BIPED_FPS)
    prev_a3 = {}
    _set_knight_guard_pose(arm_obj, lookup)
    key_resolved_bones(arm_obj, lookup, 1, prev_a3)

    # Agachado de resorte (f=4) con pies bien plantados
    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=12.0, rz_deg=-36.0, loc=(0.0, 0.03, -0.18))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=8.0, rz_deg=-8.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=8.0, rz_deg=-10.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=-4.0, rz_deg=16.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-6.0, rz_deg=28.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=10.0, rz_deg=-8.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-62.0, ry_deg=24.0, rz_deg=-12.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-36.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-24.0, ry_deg=-22.0, rz_deg=12.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-34.0)
    pose_bone(arm_obj, lookup, "Cape", rx_deg=-6.0, ry_deg=12.0)
    _pose_knight_legs_ik(
        arm_obj, lookup,
        l_loc=(0.03, -0.06, 0.0), l_rx=0.0, l_toe=0.0,
        r_loc=(-0.03, 0.08, 0.0), r_rx=0.0, r_toe=0.0,
        pole_l=(0.06, -0.08, 0.0), pole_r=(-0.06, -0.04, 0.0),
    )
    key_resolved_bones(arm_obj, lookup, 4, prev_a3)

    # Rotar objetivos IK alrededor del eje Z junto con la cadera para giro aéreo 360° limpio
    rest_ik_l = Vector((0.155, 0.0, 0.10))
    rest_ik_r = Vector((-0.155, 0.0, 0.10))
    rest_pole_l = Vector((0.155, -0.74, 0.49))
    rest_pole_r = Vector((-0.155, -0.74, 0.49))
    for f, deg_z, dz, arm_r_rx, foot_tuck_z in [
        (7,   45.0,  0.16, -68.0, 0.16),
        (9,  135.0,  0.24, -74.0, 0.22),
        (11, 225.0,  0.22, -74.0, 0.20),
        (13, 315.0,  0.12, -68.0, 0.14),
        (15, 372.0, -0.09, -56.0, 0.00),
    ]:
        reset_biped_pose(arm_obj)
        rot_z = Matrix.Rotation(math.radians(deg_z), 3, 'Z')
        pose_bone(arm_obj, lookup, "Hips", rx_deg=12.0, rz_deg=deg_z, loc=(0.0, -0.14, dz))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=8.0, rz_deg=8.0)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=10.0, rz_deg=10.0)
        pose_bone(arm_obj, lookup, "Neck", rx_deg=-4.0, rz_deg=-6.0)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-6.0, rz_deg=-10.0)
        pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=-4.0, rz_deg=10.0)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=arm_r_rx, ry_deg=26.0, rz_deg=12.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-12.0, rz_deg=10.0)
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-16.0, rz_deg=10.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-22.0, ry_deg=-28.0, rz_deg=12.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-30.0)
        pose_bone(arm_obj, lookup, "Cape", rx_deg=-8.0, ry_deg=-18.0)

        w_ik_l = rot_z @ (rest_ik_l + Vector((0.0, -0.06, foot_tuck_z))) - rest_ik_l
        w_ik_r = rot_z @ (rest_ik_r + Vector((0.0,  0.08, foot_tuck_z + 0.04 if foot_tuck_z > 0.01 else 0.0))) - rest_ik_r
        w_pl_l = rot_z @ (rest_pole_l + Vector((0.0, -0.04, foot_tuck_z))) - rest_pole_l
        w_pl_r = rot_z @ (rest_pole_r + Vector((0.0,  0.02, foot_tuck_z))) - rest_pole_r
        _pose_knight_legs_ik(
            arm_obj, lookup,
            l_loc=tuple(w_ik_l), l_rx=18.0 if foot_tuck_z > 0.01 else 0.0, l_rz=deg_z, l_toe=0.0,
            r_loc=tuple(w_ik_r), r_rx=24.0 if foot_tuck_z > 0.01 else 0.0, r_rz=deg_z, r_toe=0.0,
            pole_l=tuple(w_pl_l), pole_r=tuple(w_pl_r),
        )
        key_resolved_bones(arm_obj, lookup, f, prev_a3)

    # Aterrizaje amortiguado (f=18) -> guardia limpia en ángulo 360° equivalente (f=24)
    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=10.0, rz_deg=354.0, loc=(0.0, -0.07, -0.14))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=8.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=8.0)
    pose_bone(arm_obj, lookup, "Cape", rx_deg=12.0)
    _pose_knight_legs_ik(
        arm_obj, lookup,
        l_loc=(0.02, -0.12, 0.0), l_rx=0.0, l_rz=360.0, l_toe=0.0,
        r_loc=(-0.02, 0.10, 0.0), r_rx=4.0, r_rz=360.0, r_toe=-4.0,
        pole_l=(0.04, -0.10, 0.0), pole_r=(-0.04, 0.08, 0.0),
    )
    key_resolved_bones(arm_obj, lookup, 18, prev_a3)

    _set_knight_guard_pose(arm_obj, lookup)
    # Mantener giro continuo +360° en Hips/IK_Foot al cerrar
    pose_bone(arm_obj, lookup, "Hips", rx_deg=4.0, rz_deg=354.0, loc=(0.0, 0.0, -0.055))
    pose_bone(arm_obj, lookup, "IK_Foot_L", rx_deg=0.0, rz_deg=360.0, loc=(0.015, -0.105, 0.0))
    pose_bone(arm_obj, lookup, "IK_Foot_R", rx_deg=4.0, rz_deg=360.0, loc=(-0.015, 0.095, 0.0))
    key_resolved_bones(arm_obj, lookup, 24, prev_a3)
    apply_attack_curve_shaping(act_a3, arm_obj, antic_end=4, impact_peak=11, follow_end=15)
    finalize_action_and_nla(arm_obj, act_a3, "Attack_3", 1, 24, push_nla=True)

    # 7. Hit (1-10 @ 30 FPS)
    anim_hero_hit_ik(arm_obj, lookup, 10)

    # 8. Death (1-28 @ 30 FPS)
    anim_hero_death_ik(arm_obj, lookup, 28, hips_z=0.88)

    if bpy.context.mode != 'OBJECT':
        bpy.ops.object.mode_set(mode='OBJECT')
    return arm_obj, mesh_obj


def process_enemy_skeleton(filepath):
    meshes = import_and_prepare_meshes(filepath)
    body_obj = [m for m in meshes if "weapon" not in m.name.lower()][0]
    wep_obj = [m for m in meshes if "weapon" in m.name.lower()][0]

    tag_int_attribute(body_obj, "arm_mask", lambda co: 0)
    tag_int_attribute(wep_obj, "arm_mask", lambda co: 1)
    mesh_obj = join_meshes(meshes, "Skeleton_Mesh")

    joints = compute_joint_layout(mesh_obj)
    joints["Root"]  = (Vector((0.0, 0.0, 0.0)),   Vector((0.0, 0.0, 0.35)))
    joints["Hips"]  = (Vector((0.0, 0.0, 0.86)),  Vector((0.0, 0.0, 1.02)))
    joints["Spine"] = (Vector((0.0, 0.0, 1.02)),  Vector((0.0, 0.0, 1.24)))
    joints["Chest"] = (Vector((0.0, 0.0, 1.24)),  Vector((0.0, 0.0, 1.42)))
    joints["Neck"]  = (Vector((0.0, 0.0, 1.42)),  Vector((0.0, 0.0, 1.48)))
    joints["Head"]  = (Vector((0.0, 0.0, 1.48)),  Vector((0.0, 0.0, 1.74)))
    joints["meta"].update({"cx": 0.0, "body_y": 0.0, "leg_x": 0.14, "knee_z": 0.49, "arm_pose": "HANGING"})

    for side in ("L", "R"):
        sx = 1.0 if side == "L" else -1.0
        joints[f"Shoulder_{side}"] = (Vector((sx * 0.07, 0.0, 1.35)),   Vector((sx * 0.26, 0.0, 1.32)))
        joints[f"UpperArm_{side}"] = (Vector((sx * 0.26, 0.0, 1.32)),   Vector((sx * 0.34, -0.05, 1.04)))
        joints[f"LowerArm_{side}"] = (Vector((sx * 0.34, -0.05, 1.04)), Vector((sx * 0.37, -0.20, 0.88)))
        joints[f"Hand_{side}"]     = (Vector((sx * 0.37, -0.20, 0.88)), Vector((sx * 0.37, -0.31, 0.85)))
        joints[f"UpperLeg_{side}"] = (Vector((sx * 0.14, -0.02, 0.84)), Vector((sx * 0.14, -0.04, 0.49)))
        joints[f"LowerLeg_{side}"] = (Vector((sx * 0.14, -0.04, 0.49)), Vector((sx * 0.14, -0.02, 0.09)))
        joints[f"Foot_{side}"]     = (Vector((sx * 0.14, -0.02, 0.09)), Vector((sx * 0.14, -0.10, 0.02)))
        joints[f"Toe_{side}"]      = (Vector((sx * 0.14, -0.10, 0.02)), Vector((sx * 0.14, -0.16, 0.015)))

    arm_obj = build_standard_armature(
        joints,
        name="Armature",
        weapon_spec=((-0.37, -0.22, 0.87), (-0.37, -0.52, 0.87)),
    )
    bind_standard_armature(mesh_obj, arm_obj)

    def _skel_wep_split(comp, mats, cx, cy, cz):
        if "MatIronRusted" in mats or "MatLeatherDark" in mats or cy <= -0.20:
            return "Hand.R"
        if cz >= 1.04:
            return "UpperArm.R"
        return "LowerArm.R"

    repaired = apply_standard_biped_weights(mesh_obj, arm_obj, {
        "hips_z": 0.86, "spine_z": 1.02, "chest_z": 1.24, "neck_z": 1.42,
        "knee_z": 0.49, "ankle_z": 0.09, "ball_y": -0.09, "hand_z": 0.72,
        "torso_x": 0.22, "shoulder_x": 0.26, "knee_band": 0.05,
        "weapon_split_fn": _skel_wep_split,
    })
    print(f"[OK] Guardados pesos estándar del Esqueleto (repaired_zero={repaired})")

    lookup = build_bone_lookup(arm_obj, BONE_MAP)
    anim_standard_idle(arm_obj, lookup, 40, heavy=False, breath_z=0.025)
    generate_walk_action(arm_obj, lookup, "Walk", heavy=False, sword_guard_arm=True)
    generate_run_action(arm_obj, lookup, "Run", heavy=False, sword_guard_arm=True)
    generate_sword_attack_action(arm_obj, lookup, "Sword_Attack", heavy=False)
    generate_sword_attack_action(arm_obj, lookup, "Attack_Sword", heavy=False)
    anim_standard_hit(arm_obj, lookup, 10)
    anim_standard_death(arm_obj, lookup, 24, heavy=False, hips_z=0.86)

    if bpy.context.mode != 'OBJECT':
        bpy.ops.object.mode_set(mode='OBJECT')
    return arm_obj, mesh_obj


def main():
    print("=== animate_core_characters.py START ===")
    raw_dir = os.path.join(PROJECT_ROOT, "blender", "raw_glb", "characters")
    out_dir = os.path.join(PROJECT_ROOT, "assets", "models", "characters")
    from animate_sculpted_knight import _animate_sculpted_knight, _prepare_sculpted_mesh
    hero_src = os.path.join(raw_dir, "hero_player.glb")
    hero_mesh = _prepare_sculpted_mesh(hero_src)
    hero_arm = _animate_sculpted_knight(hero_mesh)
    hero_out = os.path.join(out_dir, "hero_player_anim.glb")
    export_animated_glb(hero_arm, hero_mesh, hero_out, def_bones_only=True)
    print(f"[OK] hero_player_anim.glb | bones={len(hero_arm.data.bones)} | nla_tracks={[t.name for t in hero_arm.animation_data.nla_tracks]}")

    from animate_sculpted_enemies import process_sculpted_skeleton
    skel_src = os.path.join(raw_dir, "enemy_skeleton.glb")
    skel_arm, skel_mesh = process_sculpted_skeleton(skel_src)
    skel_out = os.path.join(out_dir, "enemy_skeleton_anim.glb")
    export_animated_glb(skel_arm, skel_mesh, skel_out, def_bones_only=True)
    print(f"[OK] enemy_skeleton_anim.glb | bones={len(skel_arm.data.bones)} | nla_tracks={[t.name for t in skel_arm.animation_data.nla_tracks]}")
    print("=== animate_core_characters.py COMPLETE ===")


if __name__ == "__main__":
    main()
