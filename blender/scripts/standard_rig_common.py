"""
standard_rig_common.py — Helpers compartidos para rigging estándar de 23+ huesos, Leg IK,
aislamiento limpio de pesos por isla/región y animaciones Idle/Hit/Death para enemigos y jefes.
"""

import math
import bmesh
import bpy
from mathutils import Matrix, Vector

from auto_rig_character import (
    _repair_zero_weights_and_clamp as auto_rig_repair_weights,
    bind_mesh_to_armature as bind_standard_armature,
    build_armature as build_standard_armature,
    compute_joint_layout,
)
from generate_biped_animations import (
    BONE_MAP,
    FPS as BIPED_FPS,
    apply_bezier_curves,
    begin_clean_action,
    build_bone_lookup,
    finalize_action_and_nla,
    has_active_leg_ik,
    key_resolved_bones,
    pose_bone,
    reset_pose as reset_biped_pose,
)


def measure_rig_scale(arm_obj, lookup):
    """Devuelve factor de escala lineal relativo al Caballero base (leg_len=0.76m o torso=0.80m)."""
    ul = arm_obj.data.bones.get(lookup.get("Leg_L", ""))
    ll = arm_obj.data.bones.get(lookup.get("Shin_L", ""))
    if ul and ll:
        return max(0.45, (ul.length + ll.length) / 0.76)
    hips = arm_obj.data.bones.get(lookup.get("Hips", ""))
    head = arm_obj.data.bones.get(lookup.get("Head", ""))
    if hips and head:
        return max(0.45, (head.tail_local.z - hips.head_local.z) / 0.89)
    return 1.0


def pose_legs_ik_scaled(
    arm_obj,
    lookup,
    scale=1.0,
    l_loc=(0.0, 0.0, 0.0),
    l_rx=0.0,
    l_ry=0.0,
    l_rz=0.0,
    l_toe=0.0,
    r_loc=(0.0, 0.0, 0.0),
    r_rx=0.0,
    r_ry=0.0,
    r_rz=0.0,
    r_toe=0.0,
    pole_l=(0.02, -0.04, 0.0),
    pole_r=(-0.02, 0.04, 0.0),
):
    if not has_active_leg_ik(arm_obj, lookup):
        return
    pose_bone(arm_obj, lookup, "IK_Foot_L", rx_deg=l_rx, ry_deg=l_ry, rz_deg=l_rz, loc=(l_loc[0] * scale, l_loc[1] * scale, l_loc[2] * scale))
    pose_bone(arm_obj, lookup, "Toe_L", rx_deg=l_toe)
    pose_bone(arm_obj, lookup, "IK_Foot_R", rx_deg=r_rx, ry_deg=r_ry, rz_deg=r_rz, loc=(r_loc[0] * scale, r_loc[1] * scale, r_loc[2] * scale))
    pose_bone(arm_obj, lookup, "Toe_R", rx_deg=r_toe)
    pose_bone(arm_obj, lookup, "Pole_Knee_L", loc=(pole_l[0] * scale, pole_l[1] * scale, pole_l[2] * scale))
    pose_bone(arm_obj, lookup, "Pole_Knee_R", loc=(pole_r[0] * scale, pole_r[1] * scale, pole_r[2] * scale))


def arm_is_forward_at_rest(arm_obj, lookup, key="Arm_L"):
    b = arm_obj.data.bones.get(lookup.get(key, ""))
    if b is None or b.length < 1e-4:
        return False
    d = (b.tail_local - b.head_local).normalized()
    return d.y < -0.45 and d.z > -0.65


def set_biped_guard_pose(arm_obj, lookup, scale=1.0, heavy=False, cape=False, wings=False, bow_hold=False, bow_side="L", sword_guard_arm=True):
    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=4.0, rz_deg=-6.0, loc=(0.0, 0.0, -0.055 * scale))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=3.0 if not heavy else 4.0, rz_deg=4.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=3.0 if not heavy else 5.0, rz_deg=4.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=-2.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-3.0, rz_deg=0.0)

    if bow_hold:
        if bow_side == "R":
            r_fwd = arm_is_forward_at_rest(arm_obj, lookup, "Arm_R")
            pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=3.0, rz_deg=-4.0)
            pose_bone(arm_obj, lookup, "Arm_R", rx_deg=(-8.0 if r_fwd else -38.0), ry_deg=8.0)
            pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=(-4.0 if r_fwd else -12.0))
            pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-3.0, rz_deg=4.0)
            pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-14.0, ry_deg=-8.0)
            pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-22.0)
        else:
            l_fwd = arm_is_forward_at_rest(arm_obj, lookup, "Arm_L")
            pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-3.0, rz_deg=4.0)
            pose_bone(arm_obj, lookup, "Arm_L", rx_deg=(-6.0 if l_fwd else -46.0), ry_deg=6.0)
            pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=(4.0 if l_fwd else 8.0))
            pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=3.0, rz_deg=-4.0)
            pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-14.0, ry_deg=8.0)
            pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-22.0)
    else:
        pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=4.0, rz_deg=-4.0)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=(-18.0 if sword_guard_arm else -12.0), ry_deg=10.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=(-22.0 if sword_guard_arm else -14.0))
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-5.0)
        pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-4.0, rz_deg=4.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-14.0, ry_deg=-10.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-22.0)

    if cape and "Cape" in lookup:
        pose_bone(arm_obj, lookup, "Cape", rx_deg=8.0)
    if wings and "Wing_L" in lookup and "Wing_R" in lookup:
        pose_bone(arm_obj, lookup, "Wing_L", rx_deg=8.0, ry_deg=-8.0)
        pose_bone(arm_obj, lookup, "Wing_R", rx_deg=8.0, ry_deg=8.0)

    pose_legs_ik_scaled(
        arm_obj, lookup, scale=scale,
        l_loc=(0.015, -0.105, 0.0), l_rx=0.0, l_toe=0.0,
        r_loc=(-0.015, 0.095, 0.0), r_rx=4.0, r_toe=-4.0,
        pole_l=(0.025, -0.08, 0.0), pole_r=(-0.025, 0.06, 0.0),
    )


def anim_standard_idle(arm_obj, lookup, end_frame=40, heavy=False, cape=False, wings=False, bow_hold=False, bow_side="L", breath_z=0.03, robe_safe=False, staff_hold=False):
    """Idle orgánico @ 30 FPS con pies IK plantados en el suelo (o fallback sin piernas)."""
    act = begin_clean_action(arm_obj, "Idle", BIPED_FPS)
    prev_eulers = {}
    scale = measure_rig_scale(arm_obj, lookup)
    l_fwd = bow_hold and bow_side == "L" and arm_is_forward_at_rest(arm_obj, lookup, "Arm_L")
    r_fwd = bow_hold and bow_side == "R" and arm_is_forward_at_rest(arm_obj, lookup, "Arm_R")
    chest_p = 6.0 if heavy else 4.0
    sway_x = (0.030 if heavy else 0.020) * scale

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
        if robe_safe:
            hip_dz = 0.014 * scale + b_hips * breath_z * 0.45
            hip_rx = 1.0 + (b_hips - 0.5) * 1.2
        else:
            hip_dz = -0.055 * scale + (b_hips * 2.0 - 1.0) * breath_z * 0.55
            hip_rx = 3.5 + (b_hips - 0.5) * 3.0
        pose_bone(
            arm_obj, lookup, "Hips",
            rx_deg=hip_rx,
            ry_deg=sway * (1.2 if robe_safe else (2.8 if heavy else 2.0)),
            rz_deg=-4.0 + sway * 3.0,
            loc=(sway * sway_x, 0.0, hip_dz),
        )
        pose_bone(arm_obj, lookup, "Spine", rx_deg=chest_p * 0.5 + (b_chest - 0.5) * 3.5, ry_deg=-sway_lag * 1.8, rz_deg=2.0 - sway * 2.5)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=chest_p * 0.5 + (b_chest - 0.5) * (5.5 if heavy else 4.0), ry_deg=-sway_lag * 1.8, rz_deg=3.0 - sway * 2.5)
        pose_bone(arm_obj, lookup, "Neck", rx_deg=-chest_p * 0.25 - (b_head - 0.5) * 2.5, rz_deg=head_scan * 0.35)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-chest_p * 0.30 - (b_head - 0.5) * 4.5, ry_deg=sway_lag * 2.0, rz_deg=head_scan * 0.65)

        pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=3.0 + (b_chest - 0.5) * 3.0, rz_deg=-4.0)
        if staff_hold:
            pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-10.0 + (b_arms - 0.5) * 5.0, ry_deg=8.0 + sway_lag * 2.0, rz_deg=-sway * 2.0)
            pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-10.0 + (b_head - 0.5) * 4.0)
            pose_bone(arm_obj, lookup, "Hand_R", rx_deg=4.0 + (b_arms - 0.5) * 3.0)
        elif bow_hold and bow_side == "R":
            pose_bone(arm_obj, lookup, "Arm_R", rx_deg=(-8.0 if r_fwd else -36.0) + (b_arms - 0.5) * 6.0, ry_deg=8.0 + sway_lag * 2.0, rz_deg=-sway * 2.0)
            pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=(-4.0 if r_fwd else -12.0) + (b_head - 0.5) * 5.0)
            pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-4.0 + (b_arms - 0.5) * 4.0)
        else:
            pose_bone(arm_obj, lookup, "Arm_R", rx_deg=(-14.0 if bow_hold else -16.0) + (b_arms - 0.5) * (9.0 if heavy else 7.5), ry_deg=(-6.0 if bow_hold else 10.0) + sway_lag * 3.0, rz_deg=-sway * 2.5)
            pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-20.0 + (b_head - 0.5) * 7.0)
            pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-4.0 + (b_arms - 0.5) * 4.0)

        pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-3.0 - (b_chest - 0.5) * 3.0, rz_deg=4.0)
        arm_l_rx = (-6.0 if l_fwd else (-44.0 if (bow_hold and bow_side == "L") else -12.0)) + (b_arms - 0.5) * 6.0
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=arm_l_rx, ry_deg=(6.0 if (bow_hold and bow_side == "L") else -9.0) - sway_lag * 3.0, rz_deg=-sway * 2.5)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=(4.0 if (bow_hold and bow_side == "L") else -22.0) + (b_head - 0.5) * 6.0)

        if cape and "Cape" in lookup:
            pose_bone(arm_obj, lookup, "Cape", rx_deg=8.0 + (b_head - 0.5) * 5.0, ry_deg=-sway_lag * 4.0)
        if wings and "Wing_L" in lookup and "Wing_R" in lookup:
            flap = (b_chest - 0.5) * 18.0
            flap_lag = (b_arms - 0.5) * 10.0
            pose_bone(arm_obj, lookup, "Wing_L", rx_deg=8.0 + flap_lag * 0.4, ry_deg=-10.0 - flap, rz_deg=-6.0 - sway_lag * 5.0)
            pose_bone(arm_obj, lookup, "Wing_R", rx_deg=8.0 + flap_lag * 0.4, ry_deg=10.0 + flap, rz_deg=6.0 + sway_lag * 5.0)

        pose_legs_ik_scaled(
            arm_obj, lookup, scale=scale,
            l_loc=(0.015, -0.105, 0.0), l_rx=0.0, l_toe=0.0,
            r_loc=(-0.015, 0.095, 0.0), r_rx=4.0, r_toe=-4.0,
            pole_l=(0.025 + sway * 0.015, -0.08, 0.0),
            pole_r=(-0.025 + sway * 0.015, 0.06, 0.0),
        )
        key_resolved_bones(arm_obj, lookup, f, prev_eulers)

    apply_bezier_curves(act, arm_obj, cyclic=True)
    finalize_action_and_nla(arm_obj, act, "Idle", 1, end_frame, push_nla=True)
    return act


def anim_standard_hit(arm_obj, lookup, end_frame=10, cape=False, wings=False, bow_hold=False, bow_side="L", robe_safe=False):
    """Retroceso limpio @ 30 FPS con brazo protector al frente, capa hacia atrás y pies IK clavados."""
    act = begin_clean_action(arm_obj, "Hit", BIPED_FPS)
    prev_eulers = {}
    scale = measure_rig_scale(arm_obj, lookup)
    has_hips = "Hips" in lookup

    set_biped_guard_pose(arm_obj, lookup, scale=scale, cape=cape, wings=wings, bow_hold=bow_hold, bow_side=bow_side)
    if robe_safe and has_hips:
        pose_bone(arm_obj, lookup, "Hips", rx_deg=1.0, rz_deg=-6.0, loc=(0.0, 0.0, 0.015 * scale))
    key_resolved_bones(arm_obj, lookup, 1, prev_eulers)

    f_peak = max(3, round(end_frame * 0.35))
    f_rec = max(f_peak + 2, round(end_frame * 0.65))

    reset_biped_pose(arm_obj)
    if has_hips:
        if robe_safe:
            pose_bone(arm_obj, lookup, "Hips", rx_deg=-3.0, rz_deg=10.0, loc=(-0.02 * scale, 0.05 * scale, 0.025 * scale))
        else:
            pose_bone(arm_obj, lookup, "Hips", rx_deg=-12.0, rz_deg=12.0, loc=(-0.02 * scale, 0.06 * scale, -0.065 * scale))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=-12.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=-14.0, rz_deg=12.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=-12.0, rz_deg=-10.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-18.0, rz_deg=-14.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-12.0, rz_deg=12.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=(-14.0 if (bow_hold and arm_is_forward_at_rest(arm_obj, lookup, "Arm_L")) else -36.0), ry_deg=-18.0, rz_deg=14.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-26.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=10.0, rz_deg=-14.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-32.0, ry_deg=-12.0, rz_deg=-16.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-32.0)
    pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-6.0)
    if cape and "Cape" in lookup:
        pose_bone(arm_obj, lookup, "Cape", rx_deg=44.0, ry_deg=-10.0)
    if wings and "Wing_L" in lookup and "Wing_R" in lookup:
        pose_bone(arm_obj, lookup, "Wing_L", rx_deg=24.0, ry_deg=-28.0, rz_deg=22.0)
        pose_bone(arm_obj, lookup, "Wing_R", rx_deg=24.0, ry_deg=28.0, rz_deg=-22.0)
    pose_legs_ik_scaled(
        arm_obj, lookup, scale=scale,
        l_loc=(0.02, -0.11, 0.01), l_rx=-8.0, l_toe=4.0,
        r_loc=(-0.02, 0.11, 0.0), r_rx=6.0, r_toe=-6.0,
        pole_l=(0.03, -0.06, 0.0), pole_r=(-0.03, 0.08, 0.0),
    )
    key_resolved_bones(arm_obj, lookup, f_peak, prev_eulers)

    reset_biped_pose(arm_obj)
    if has_hips:
        if robe_safe:
            pose_bone(arm_obj, lookup, "Hips", rx_deg=-1.0, rz_deg=4.0, loc=(-0.01 * scale, 0.02 * scale, 0.018 * scale))
        else:
            pose_bone(arm_obj, lookup, "Hips", rx_deg=-4.0, rz_deg=4.0, loc=(-0.01 * scale, 0.03 * scale, -0.055 * scale))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=-4.0, rz_deg=4.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=-5.0, rz_deg=4.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-8.0, rz_deg=-6.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=(-8.0 if (bow_hold and arm_is_forward_at_rest(arm_obj, lookup, "Arm_L")) else -20.0), ry_deg=-12.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-20.0, ry_deg=-4.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-22.0)
    if cape and "Cape" in lookup:
        pose_bone(arm_obj, lookup, "Cape", rx_deg=20.0)
    pose_legs_ik_scaled(
        arm_obj, lookup, scale=scale,
        l_loc=(0.02, -0.10, 0.0), l_rx=0.0, l_toe=0.0,
        r_loc=(-0.02, 0.10, 0.0), r_rx=4.0, r_toe=-4.0,
        pole_l=(0.025, -0.07, 0.0), pole_r=(-0.025, 0.07, 0.0),
    )
    key_resolved_bones(arm_obj, lookup, f_rec, prev_eulers)

    set_biped_guard_pose(arm_obj, lookup, scale=scale, cape=cape, wings=wings, bow_hold=bow_hold, bow_side=bow_side)
    if robe_safe and has_hips:
        pose_bone(arm_obj, lookup, "Hips", rx_deg=1.0, rz_deg=-6.0, loc=(0.0, 0.0, 0.015 * scale))
    key_resolved_bones(arm_obj, lookup, end_frame, prev_eulers)

    apply_bezier_curves(act, arm_obj, cyclic=False)
    finalize_action_and_nla(arm_obj, act, "Hit", 1, end_frame, push_nla=True)
    return act


def anim_standard_death(arm_obj, lookup, end_frame=28, heavy=False, cape=False, wings=False, hips_z=0.86, robe_safe=False):
    """Colapso completo @ 30 FPS sin atravesar el suelo (capa/alas plegadas sobre Z=0)."""
    act = begin_clean_action(arm_obj, "Death", BIPED_FPS)
    prev_eulers = {}
    scale = measure_rig_scale(arm_obj, lookup)

    set_biped_guard_pose(arm_obj, lookup, scale=scale, heavy=heavy, cape=cape, wings=wings)
    if robe_safe:
        pose_bone(arm_obj, lookup, "Hips", rx_deg=1.0, rz_deg=-6.0, loc=(0.0, 0.0, 0.015 * scale))
    key_resolved_bones(arm_obj, lookup, 1, prev_eulers)

    buckle = max(4, round(end_frame * 0.22))
    recoil = max(buckle + 3, round(end_frame * 0.44))
    impact = max(recoil + 4, round(end_frame * 0.76))
    bounce = max(impact + 2, round(end_frame * 0.88))

    # Rodillas se doblan
    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=(4.0 if robe_safe else 18.0), rz_deg=-8.0, loc=(0.0, 0.02 * scale, (-0.02 if robe_safe else -0.24) * scale))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=12.0, rz_deg=-6.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=14.0, rz_deg=-6.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=10.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=16.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-8.0, rz_deg=8.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-22.0, ry_deg=-16.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-28.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=10.0, rz_deg=-10.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-18.0, ry_deg=20.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-26.0)
    if cape and "Cape" in lookup:
        pose_bone(arm_obj, lookup, "Cape", rx_deg=12.0)
    if wings and "Wing_L" in lookup and "Wing_R" in lookup:
        pose_bone(arm_obj, lookup, "Wing_L", rx_deg=16.0, ry_deg=12.0, rz_deg=-16.0)
        pose_bone(arm_obj, lookup, "Wing_R", rx_deg=16.0, ry_deg=-12.0, rz_deg=16.0)
    pose_legs_ik_scaled(
        arm_obj, lookup, scale=scale,
        l_loc=(0.02, 0.04, 0.02), l_rx=24.0, l_toe=-22.0,
        r_loc=(-0.02, 0.08, 0.03), r_rx=30.0, r_toe=-26.0,
        pole_l=(0.04, -0.18, -0.10), pole_r=(-0.04, -0.16, -0.10),
    )
    key_resolved_bones(arm_obj, lookup, buckle, prev_eulers)

    # Desplome hacia atrás
    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=-28.0, rz_deg=-12.0, loc=(0.0, 0.14 * scale, (-0.01 if robe_safe else -0.18) * scale))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=-10.0, rz_deg=8.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=-12.0, rz_deg=8.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=-8.0, rz_deg=6.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-10.0, rz_deg=6.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-10.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-42.0, ry_deg=-22.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-22.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=14.0, rz_deg=-14.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-40.0, ry_deg=20.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-18.0)
    if cape and "Cape" in lookup:
        pose_bone(arm_obj, lookup, "Cape", rx_deg=2.0)
    if wings and "Wing_L" in lookup and "Wing_R" in lookup:
        pose_bone(arm_obj, lookup, "Wing_L", rx_deg=28.0, ry_deg=-18.0, rz_deg=-12.0)
        pose_bone(arm_obj, lookup, "Wing_R", rx_deg=28.0, ry_deg=18.0, rz_deg=12.0)
    pose_legs_ik_scaled(
        arm_obj, lookup, scale=scale,
        l_loc=(0.04, -0.16, 0.02), l_rx=-28.0, l_toe=10.0,
        r_loc=(-0.05, -0.06, 0.01), r_rx=-18.0, r_toe=6.0,
        pole_l=(0.08, -0.02, 0.02), pole_r=(-0.08, 0.04, 0.02),
    )
    key_resolved_bones(arm_obj, lookup, recoil, prev_eulers)

    drop_z = -(hips_z - (0.72 * scale if robe_safe else (0.50 * scale if wings else (0.40 * scale if heavy else 0.34 * scale))))
    for fr, h_rx, h_dz, head_rx in [
        (impact,    -76.0, drop_z,               10.0),
        (bounce,    -70.0, drop_z + 0.04 * scale, 14.0),
        (end_frame, -76.0, drop_z,               10.0),
    ]:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=h_rx, rz_deg=-14.0, loc=(0.0, 0.32 * scale, h_dz))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=(-8.0 if robe_safe else 6.0))
        pose_bone(arm_obj, lookup, "Chest", rx_deg=(-8.0 if robe_safe else 6.0))
        pose_bone(arm_obj, lookup, "Neck", rx_deg=4.0, rz_deg=8.0)
        pose_bone(arm_obj, lookup, "Head", rx_deg=head_rx, rz_deg=12.0)
        pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-8.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-22.0, ry_deg=-22.0, rz_deg=8.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-16.0)
        pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=12.0)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-18.0, ry_deg=24.0, rz_deg=-10.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-14.0)
        if cape and "Cape" in lookup:
            pose_bone(arm_obj, lookup, "Cape", rx_deg=-14.0, rz_deg=6.0)
        if wings and "Wing_L" in lookup and "Wing_R" in lookup:
            pose_bone(arm_obj, lookup, "Wing_L", rx_deg=-12.0, ry_deg=-6.0, rz_deg=-14.0)
            pose_bone(arm_obj, lookup, "Wing_R", rx_deg=-12.0, ry_deg=6.0, rz_deg=14.0)
        pose_legs_ik_scaled(
            arm_obj, lookup, scale=scale,
            l_loc=(0.05, -0.34, 0.01), l_rx=-64.0, l_rz=-8.0, l_toe=14.0,
            r_loc=(-0.06, -0.30, 0.01), r_rx=-58.0, r_rz=12.0, r_toe=12.0,
            pole_l=(0.12, 0.35, 0.02), pole_r=(-0.12, 0.35, 0.02),
        )
        key_resolved_bones(arm_obj, lookup, fr, prev_eulers)

    apply_bezier_curves(act, arm_obj, cyclic=False)
    finalize_action_and_nla(arm_obj, act, "Death", 1, end_frame, push_nla=True)
    return act


def apply_standard_biped_weights(mesh_obj, arm_obj, cfg):
    """
    Refina pesos limpios por isla y banda anatómica en el esqueleto estándar (23+ huesos).
    cfg campos:
      weapon_side: 'R' | 'L'
      weapon_split_fn(comp_idxs, cos, mats, avg_co) -> bone_name | dict(idx->weights) | None
      hips_z, spine_z, chest_z, neck_z, knee_z, ankle_z, ball_y, torso_x, shoulder_x, knee_band
      soft_robe: bool (para Nigromante; permite que falda baja mezcle Hips/UpperLeg suavemente)
      cape_bone: str | None
      quiver_bone: str | None
      wing_side_attr: bool
    """
    bpy.ops.object.mode_set(mode='OBJECT')
    arm_mask_data = mesh_obj.data.attributes["arm_mask"].data if "arm_mask" in mesh_obj.data.attributes else None
    cape_mask_data = mesh_obj.data.attributes["cape_mask"].data if "cape_mask" in mesh_obj.data.attributes else None
    quiver_mask_data = mesh_obj.data.attributes["quiver_mask"].data if "quiver_mask" in mesh_obj.data.attributes else None
    wing_side_data = mesh_obj.data.attributes["wing_side"].data if "wing_side" in mesh_obj.data.attributes else None

    for ctrl in ("Root", "Weapon_R", "IK_Foot.L", "IK_Foot.R", "Pole_Knee.L", "Pole_Knee.R"):
        vg = mesh_obj.vertex_groups.get(ctrl)
        if vg is not None:
            mesh_obj.vertex_groups.remove(vg)

    def _set_weights(v_idx, wdict):
        for vg in mesh_obj.vertex_groups:
            vg.remove([v_idx])
        for bname, w in wdict.items():
            if w <= 1e-5 or bname not in arm_obj.data.bones:
                continue
            vg = mesh_obj.vertex_groups.get(bname)
            if vg is None:
                vg = mesh_obj.vertex_groups.new(name=bname)
            vg.add([v_idx], w, 'REPLACE')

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
            mats = set()
            for f in cur.link_faces:
                if f.material_index < len(mesh_obj.data.materials) and mesh_obj.data.materials[f.material_index]:
                    mats.add(mesh_obj.data.materials[f.material_index].name)
            comp.append((cur.index, cur.co.copy(), mats))
            for e in cur.link_edges:
                stack.append(e.other_vert(cur))
        islands.append(comp)
    bm.free()

    z_hips = cfg["hips_z"]
    z_spine = cfg["spine_z"]
    z_chest = cfg["chest_z"]
    z_neck = cfg["neck_z"]
    z_knee = cfg["knee_z"]
    z_ankle = cfg["ankle_z"]
    y_ball = cfg.get("ball_y", -0.10)
    torso_x = cfg["torso_x"]
    sh_x = cfg["shoulder_x"]
    k_band = cfg.get("knee_band", 0.055)
    soft_robe = cfg.get("soft_robe", False)
    cape_bone = cfg.get("cape_bone")
    cape_mats = set(cfg.get("cape_mats", ()))
    cape_min_y = cfg.get("cape_min_y", 0.08)
    wing_mats = set(cfg.get("wing_mats", ()))
    quiver_bone = cfg.get("quiver_bone")
    hand_cut_z = cfg.get("hand_z", z_hips - 0.14)
    wep_fn = cfg.get("weapon_split_fn")

    for comp in islands:
        idxs = [i for i, _, _ in comp]
        cos = [c for _, c, _ in comp]
        n = float(len(idxs))
        cx = sum(c.x for c in cos) / n
        cy = sum(c.y for c in cos) / n
        cz = sum(c.z for c in cos) / n
        min_z = min(c.z for c in cos)
        max_z = max(c.z for c in cos)
        max_abs_x = max(abs(c.x) for c in cos)
        isl_mats = set().union(*(m for _, _, m in comp))

        # 1. WeaponArm (arm_mask == 1)
        if arm_mask_data and all(arm_mask_data[i].value == 1 for i in idxs):
            res = wep_fn(comp, isl_mats, cx, cy, cz) if wep_fn else None
            if isinstance(res, str):
                for i in idxs:
                    _set_weights(i, {res: 1.0})
                continue
            if isinstance(res, dict):
                for i, wdict in res.items():
                    _set_weights(i, wdict)
                continue

        # 2. Cape & Wings & Quiver
        if cape_bone and ((cape_mask_data and all(cape_mask_data[i].value == 1 for i in idxs)) or (cape_mats and any(m in cape_mats for m in isl_mats) and cy >= cape_min_y)):
            for i in idxs:
                _set_weights(i, {cape_bone: 1.0})
            continue
        if wing_mats and any(m in wing_mats for m in isl_mats):
            for i, co, _ in comp:
                _set_weights(i, {("Wing_L" if co.x >= 0.0 else "Wing_R"): 1.0})
            continue
        if wing_side_data:
            w_vals = [wing_side_data[i].value for i in idxs]
            if all(w == 1 for w in w_vals):
                for i in idxs:
                    _set_weights(i, {"Wing_L": 1.0})
                continue
            if all(w == -1 for w in w_vals):
                for i in idxs:
                    _set_weights(i, {"Wing_R": 1.0})
                continue
        if quiver_bone and quiver_mask_data and sum(1 for i in idxs if quiver_mask_data[i].value == 1) > len(idxs) * 0.5:
            for i in idxs:
                _set_weights(i, {quiver_bone: 1.0})
            continue

        side = "L" if cx >= 0.0 else "R"

        # 3. Cabeza / casco / ojos / cuernos
        if min_z >= z_neck - 0.03 or (cz >= z_neck + 0.06 and max_abs_x <= torso_x * 1.05):
            for i, co, _ in comp:
                if co.z < z_neck + 0.03:
                    t = max(0.0, min(1.0, (co.z - (z_neck - 0.03)) / 0.06))
                    _set_weights(i, {"Head": t, "Neck": 1.0 - t})
                else:
                    _set_weights(i, {"Head": 1.0})
            continue

        # 4. Hombreras, brazos y manos (incluye puños bajos sin contaminar muslos)
        if abs(cx) > torso_x and cz >= z_chest - 0.05:
            for i, co, _ in comp:
                if co.z >= z_chest + 0.04:
                    _set_weights(i, {f"Shoulder.{side}": 0.65, f"UpperArm.{side}": 0.35})
                elif abs(co.x) > sh_x:
                    _set_weights(i, {f"UpperArm.{side}": 0.85, f"Shoulder.{side}": 0.15})
                else:
                    _set_weights(i, {f"Shoulder.{side}": 0.80, "Chest": 0.20})
            continue
        if abs(cx) > torso_x * 1.05 and z_knee * 0.85 <= cz < z_chest:
            elb_z = (z_hips + z_chest) * 0.5
            if max_z <= hand_cut_z + 0.02 and (max_z - min_z) <= 0.24:
                for i in idxs:
                    _set_weights(i, {f"Hand.{side}": 1.0})
                continue
            for i, co, _ in comp:
                if co.z >= elb_z:
                    _set_weights(i, {f"UpperArm.{side}": 1.0})
                elif co.z >= hand_cut_z:
                    _set_weights(i, {f"LowerArm.{side}": 1.0})
                else:
                    _set_weights(i, {f"Hand.{side}": 1.0})
            continue

        # 5. Torso / pecho / cintura (excluye faldas largas bajas)
        if not soft_robe and min_z >= z_hips - 0.14 and max_abs_x <= torso_x * 1.15 and cy <= 0.26:
            for i, co, _ in comp:
                if co.z >= z_neck - 0.03:
                    t = max(0.0, min(1.0, (co.z - (z_neck - 0.03)) / 0.06))
                    _set_weights(i, {"Neck": 0.35 + 0.45 * t, "Chest": 0.65 - 0.45 * t})
                elif co.z >= z_chest:
                    _set_weights(i, {"Chest": 1.0})
                elif co.z >= z_spine:
                    t = max(0.0, min(1.0, (co.z - z_spine) / max(0.04, z_chest - z_spine)))
                    _set_weights(i, {"Chest": t, "Spine": 1.0 - t})
                elif co.z >= z_hips:
                    t = max(0.0, min(1.0, (co.z - z_hips) / max(0.04, z_spine - z_hips)))
                    _set_weights(i, {"Spine": t, "Hips": 1.0 - t})
                else:
                    _set_weights(i, {"Hips": 1.0})
            continue

        # 6. Piernas y pies (sin mezclar lados ni absorber brazos externos)
        if not soft_robe and "UpperLeg.L" in arm_obj.data.bones and max_abs_x <= torso_x * 1.18:
            if max_z <= z_ankle + 0.055 and cy <= 0.18:
                for i, co, _ in comp:
                    if co.z > z_ankle + 0.01:
                        _set_weights(i, {f"Foot.{side}": 0.78, f"LowerLeg.{side}": 0.22})
                    elif co.y < y_ball:
                        t = max(0.0, min(1.0, (y_ball - co.y) / max(0.04, abs(y_ball) * 0.85)))
                        _set_weights(i, {f"Toe.{side}": t * 0.90, f"Foot.{side}": 1.0 - t * 0.90})
                    else:
                        _set_weights(i, {f"Foot.{side}": 1.0})
                continue
            if min_z >= z_ankle - 0.02 and max_z <= z_knee + k_band and abs(cx) >= 0.03:
                for i, co, _ in comp:
                    if co.z > z_knee - k_band:
                        t = max(0.0, min(1.0, (co.z - (z_knee - k_band)) / (2.0 * k_band)))
                        _set_weights(i, {f"UpperLeg.{side}": t * 0.5, f"LowerLeg.{side}": 1.0 - t * 0.5})
                    else:
                        _set_weights(i, {f"LowerLeg.{side}": 1.0})
                continue
            if min_z >= z_knee - k_band and max_z <= z_hips + 0.08 and abs(cx) >= 0.04:
                for i, co, _ in comp:
                    if co.z >= z_hips - 0.04:
                        _set_weights(i, {f"UpperLeg.{side}": 0.72, "Hips": 0.28})
                    elif co.z <= z_knee + k_band:
                        t = max(0.0, min(1.0, (z_knee + k_band - co.z) / (2.0 * k_band)))
                        _set_weights(i, {f"LowerLeg.{side}": t * 0.45, f"UpperLeg.{side}": 1.0 - t * 0.45})
                    else:
                        _set_weights(i, {f"UpperLeg.{side}": 1.0})
                continue

        # 7. En islas mixtas / túnicas largas: limpiar contaminación cruzada y fijar borde inferior plano en Hips
        if soft_robe:
            for i, co, _ in comp:
                if co.z < z_hips:
                    for b in list(mesh_obj.vertex_groups):
                        if any(k in b.name for k in ("Arm", "Hand", "Shoulder", "Neck", "Head")):
                            b.remove([i])
                    if co.z < z_ankle + 0.12:
                        _set_weights(i, {"Hips": 1.0})
                    else:
                        t = max(0.0, min(1.0, (co.z - (z_ankle + 0.12)) / max(0.08, z_hips - (z_ankle + 0.12))))
                        _set_weights(i, {f"UpperLeg.{side}": 0.25 * t, "Hips": 1.0 - 0.25 * t})
                elif co.z >= z_chest and max_abs_x <= torso_x:
                    _set_weights(i, {"Chest": 1.0})
                elif co.z >= z_spine and max_abs_x <= torso_x:
                    _set_weights(i, {"Spine": 1.0})

    repaired = auto_rig_repair_weights(mesh_obj, arm_obj)
    for ctrl in ("Root", "Weapon_R"):
        if ctrl in arm_obj.data.bones:
            arm_obj.data.bones[ctrl].use_deform = True
    bpy.ops.object.select_all(action='DESELECT')
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='POSE')
    return repaired
