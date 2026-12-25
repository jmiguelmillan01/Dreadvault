"""
animate_sculpted_knight.py — Rigging & 30 FPS NLA Animation Exporter para el Caballero Esculpido (`textured_mesh.glb`).

Procesa `blender/raw_glb/characters/hero_player_sculpted.glb`, repara costuras UV manteniendo
su textura empaquetada 2K, ajusta proporciones reales (1.86m en Z=0 mirando a -Y), construye
el Armature estándar de 24 huesos + Leg IK, aplica pesos protegidos por regiones (capa, escudo,
espada integrada, piernas y pauldrons sin fugas) y exporta `hero_player_sculpted_anim.glb`
con las 10 acciones a 30 FPS compatibles con Dreadvault.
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

from animate_core_characters import (
    _pose_knight_legs_ik,
    _set_knight_guard_pose,
    anim_hero_death_ik,
    anim_hero_hit_ik,
    anim_hero_idle_ik,
)
from animate_expansion import PROJECT_ROOT, export_animated_glb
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

RAW_SCULPTED_GLB = os.path.join(PROJECT_ROOT, "blender", "raw_glb", "characters", "hero_player.glb")
ANIM_SCULPTED_GLB = os.path.join(PROJECT_ROOT, "assets", "models", "characters", "hero_player_anim.glb")
SHOWCASE_BLEND = os.path.join(PROJECT_ROOT, "blender", "scenes", "hero_knight_model.blend")


def _prepare_sculpted_mesh(filepath):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=filepath)

    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    for m in meshes:
        mw = m.matrix_world.copy()
        m.parent = None
        m.matrix_world = mw
    for o in list(bpy.data.objects):
        if o.type != 'MESH':
            bpy.data.objects.remove(o, do_unlink=True)

    bpy.ops.object.select_all(action='DESELECT')
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(meshes) > 1:
        bpy.ops.object.join()
    mesh_obj = bpy.context.active_object
    mesh_obj.name = "SculptedKnight_Mesh"

    # Merge duplicate UV-seam vertices cleanly while removing tiny disconnected noise shards
    bm = bmesh.new()
    bm.from_mesh(mesh_obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bm.verts.ensure_lookup_table()
    seen = set()
    to_remove = []
    for v in bm.verts:
        if v.index in seen:
            continue
        st = [v]
        comp = []
        while st:
            cur = st.pop()
            if cur.index in seen:
                continue
            seen.add(cur.index)
            comp.append(cur)
            for e in cur.link_edges:
                st.append(e.other_vert(cur))
        if len(comp) < 25:
            to_remove.extend(comp)
    if to_remove:
        bmesh.ops.delete(bm, geom=to_remove, context='VERTS')

    # Normalize to exact 1.86m height centered around head/torso XY and resting flush at Z=0
    pts = [v.co.copy() for v in bm.verts]
    z0 = min(p.z for p in pts)
    z1 = max(p.z for p in pts)
    sc = 1.86 / max(z1 - z0, 0.1)
    head_pts = [p for p in pts if (p.z - z0) / max(z1 - z0, 0.1) > 0.85]
    hx = 0.5 * (min(p.x for p in head_pts) + max(p.x for p in head_pts))
    hy = 0.5 * (min(p.y for p in head_pts) + max(p.y for p in head_pts))
    for v in bm.verts:
        v.co = Vector(((v.co.x - hx) * sc, (v.co.y - hy) * sc, (v.co.z - z0) * sc))
    bm.normal_update()
    bm.to_mesh(mesh_obj.data)
    bm.free()
    for p in mesh_obj.data.polygons:
        p.use_smooth = True
    mesh_obj.data.update()

    # Calibrate Material_0 PBR scalars (raw upload had metallic=1.0, roughness=0.90 turning cloth/steel dark)
    for mat in mesh_obj.data.materials:
        if mat and mat.use_nodes:
            for n in mat.node_tree.nodes:
                if n.type == 'BSDF_PRINCIPLED':
                    n.inputs["Metallic"].default_value = 0.24
                    n.inputs["Roughness"].default_value = 0.56

    print(f"[PREP] SculptedKnight_Mesh verts={len(mesh_obj.data.vertices)} polys={len(mesh_obj.data.polygons)}")
    return mesh_obj


def _guard_sculpted_knight_weights(mesh_obj, arm_obj):
    """Enforce clean anatomical weight boundaries on fused sculpted mesh."""
    bpy.ops.object.mode_set(mode='OBJECT')

    def _get_w(vi):
        w = {}
        for vg in mesh_obj.vertex_groups:
            try:
                val = vg.weight(vi)
                if val > 1e-5:
                    w[vg.name] = val
            except RuntimeError:
                pass
        return w

    def _set_w(vi, wd):
        for vg in mesh_obj.vertex_groups:
            vg.remove([vi])
        for bname, w in wd.items():
            if w <= 1e-5 or bname not in arm_obj.data.bones:
                continue
            vg = mesh_obj.vertex_groups.get(bname)
            if vg is None:
                vg = mesh_obj.vertex_groups.new(name=bname)
            vg.add([vi], w, 'REPLACE')

    for ctrl in ("Root", "Weapon_R", "IK_Foot.L", "IK_Foot.R", "Pole_Knee.L", "Pole_Knee.R"):
        vg = mesh_obj.vertex_groups.get(ctrl)
        if vg is not None:
            mesh_obj.vertex_groups.remove(vg)

    def _is_cape_vert(co):
        if co.z >= 1.48:
            return False
        max_x = 0.50 if co.z >= 0.68 else 0.70
        if abs(co.x) >= max_x:
            return False
        if co.x > 0.54 and co.y <= 0.155:
            return False
        if abs(co.x) < 0.34:
            if co.z < 0.50:
                return co.y > 0.22
            if co.z < 0.85:
                t_x = max(0.0, min(1.0, (abs(co.x) - 0.07) / 0.14))
                return co.y > (0.175 + 0.042 * t_x)
            if co.z < 1.20:
                return co.y > 0.185
            return co.y > 0.155
        return co.y > 0.145

    verts = mesh_obj.data.vertices
    for i, v in enumerate(verts):
        co = v.co
        side = "L" if co.x >= 0.0 else "R"
        opp = "R" if side == "L" else "L"

        # 1. Built-in Broadsword blade, crossguard & rear pommel -> rigid Hand.R
        if (co.x < -0.46 and co.y < -0.24 and co.z < 0.96) or (co.x < -0.54 and co.y > 0.02 and 0.76 <= co.z <= 0.96):
            _set_w(i, {"Hand.R": 1.0})
            continue

        # 2. Left Heater Shield -> rigid LowerArm.L
        if co.x > 0.56 and co.y < 0.145 and 0.65 <= co.z <= 1.28:
            _set_w(i, {"LowerArm.L": 1.0})
            continue

        # 3. Flowing Back Cape -> exact Y-gap separated Chest-to-Cape gradient (0 heel/leg pulls!)
        if _is_cape_vert(co):
            if co.z >= 1.40:
                _set_w(i, {"Chest": 1.0})
            elif co.z >= 1.22:
                t = max(0.0, min(1.0, (1.40 - co.z) / 0.18))
                _set_w(i, {"Chest": 1.0 - t, "Cape": t})
            else:
                _set_w(i, {"Cape": 1.0})
            continue

        # 4. Head & Helmet -> Head (smooth neck transition 1.48..1.57)
        if co.z >= 1.57 and abs(co.x) < 0.18:
            _set_w(i, {"Head": 1.0})
            continue
        if 1.48 <= co.z < 1.57 and abs(co.x) < 0.16 and co.y < 0.14:
            t = max(0.0, min(1.0, (co.z - 1.48) / 0.09))
            _set_w(i, {"Head": t, "Neck": 1.0 - t})
            continue

        # 5. Sabatons & Feet (z <= 0.135, y < 0.155) -> Foot.L/R + Toe.L/R isolated per side
        if co.z <= 0.135 and co.y < 0.155:
            if co.y < -0.105:
                t = max(0.0, min(1.0, (-0.105 - co.y) / 0.085))
                _set_w(i, {f"Toe.{side}": t * 0.90, f"Foot.{side}": 1.0 - t * 0.90})
            elif co.z > 0.095:
                _set_w(i, {f"Foot.{side}": 0.78, f"LowerLeg.{side}": 0.22})
            else:
                _set_w(i, {f"Foot.{side}": 1.0})
            continue

        # 6. Front Tabard & Leg/Shin Guards -> purge opposite-leg/cape/arm leaks
        cur = _get_w(i)
        changed = False
        if co.z < 0.88 and abs(co.x) < 0.36:
            # Front red tabard gently follows hips + upper leg split
            if abs(co.x) < 0.12 and co.y < -0.11 and 0.40 <= co.z <= 0.88:
                t_leg = max(0.0, min(0.45, (0.86 - co.z) / 0.35 * 0.45))
                _set_w(i, {"Hips": 1.0 - t_leg, "UpperLeg.L": t_leg * 0.5, "UpperLeg.R": t_leg * 0.5})
                continue
            for bad in list(cur.keys()):
                if bad.endswith(f".{opp}") or bad == "Cape" or "Arm" in bad or "Shoulder" in bad or "Hand" in bad:
                    del cur[bad]
                    changed = True

        # 7. Arm regions (abs(co.x) > 0.36) -> purge torso/leg/cape leaks
        elif abs(co.x) > 0.36:
            for bad in list(cur.keys()):
                if bad.endswith(f".{opp}") or "Leg" in bad or "Foot" in bad or "Toe" in bad or bad == "Cape" or bad == "Hips":
                    del cur[bad]
                    changed = True

        if changed:
            if not cur:
                if co.z < 0.50:
                    cur = {f"LowerLeg.{side}": 1.0}
                elif co.z < 0.88:
                    cur = {f"UpperLeg.{side}": 1.0}
                elif co.z < 1.15:
                    cur = {f"LowerArm.{side}": 1.0}
                else:
                    cur = {f"UpperArm.{side}": 1.0}
            _set_w(i, cur)

    repaired = auto_rig_repair_weights(mesh_obj, arm_obj)
    for ctrl in ("Root", "Weapon_R"):
        if ctrl in arm_obj.data.bones:
            arm_obj.data.bones[ctrl].use_deform = True
    bpy.ops.object.select_all(action='DESELECT')
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='POSE')
    print(f"[OK] Guardados pesos del Caballero Esculpido (repaired_zero={repaired})")


def _animate_sculpted_knight(mesh_obj):
    joints = compute_joint_layout(mesh_obj)
    joints["Root"]  = (Vector((0.0, 0.0, 0.0)),   Vector((0.0, 0.0, 0.35)))
    joints["Hips"]  = (Vector((0.0, 0.0, 0.90)),  Vector((0.0, 0.0, 1.04)))
    joints["Spine"] = (Vector((0.0, 0.0, 1.04)),  Vector((0.0, 0.0, 1.24)))
    joints["Chest"] = (Vector((0.0, 0.0, 1.24)),  Vector((0.0, 0.0, 1.48)))
    joints["Neck"]  = (Vector((0.0, 0.0, 1.48)),  Vector((0.0, 0.0, 1.56)))
    joints["Head"]  = (Vector((0.0, 0.0, 1.56)),  Vector((0.0, 0.0, 1.86)))
    joints["meta"].update({"cx": 0.0, "body_y": 0.0, "leg_x": 0.215, "knee_z": 0.50, "arm_pose": "A_POSE"})

    # Arms matching exact A-pose geometry of hero_player_sculpted
    joints["Shoulder_R"] = (Vector((-0.11, -0.02, 1.42)), Vector((-0.34, -0.04, 1.40)))
    joints["UpperArm_R"] = (Vector((-0.34, -0.04, 1.40)), Vector((-0.49, -0.03, 1.13)))
    joints["LowerArm_R"] = (Vector((-0.49, -0.03, 1.13)), Vector((-0.57, -0.10, 0.87)))
    joints["Hand_R"]     = (Vector((-0.57, -0.10, 0.87)), Vector((-0.61, -0.22, 0.80)))

    joints["Shoulder_L"] = (Vector((0.11, -0.02, 1.42)),  Vector((0.34, -0.04, 1.40)))
    joints["UpperArm_L"] = (Vector((0.34, -0.04, 1.40)),  Vector((0.50, -0.05, 1.13)))
    joints["LowerArm_L"] = (Vector((0.50, -0.05, 1.13)),  Vector((0.59, -0.09, 0.88)))
    joints["Hand_L"]     = (Vector((0.59, -0.09, 0.88)),  Vector((0.62, -0.18, 0.81)))

    for side in ("L", "R"):
        sx = 1.0 if side == "L" else -1.0
        joints[f"UpperLeg_{side}"] = (Vector((sx * 0.185, -0.02, 0.88)), Vector((sx * 0.215, -0.05, 0.50)))
        joints[f"LowerLeg_{side}"] = (Vector((sx * 0.215, -0.05, 0.50)), Vector((sx * 0.215, -0.04, 0.10)))
        joints[f"Foot_{side}"]     = (Vector((sx * 0.215, -0.04, 0.10)), Vector((sx * 0.215, -0.11, 0.02)))
        joints[f"Toe_{side}"]      = (Vector((sx * 0.215, -0.11, 0.02)), Vector((sx * 0.215, -0.19, 0.015)))

    arm_obj = build_standard_armature(
        joints,
        name="Armature",
        extra_bones=[{"name": "Cape", "head": (0.0, 0.16, 1.44), "tail": (0.0, 0.26, 0.34), "parent": "Chest", "deform": True}],
        weapon_spec=((-0.60, -0.22, 0.82), (-0.60, -0.52, 0.82)),
    )
    bind_standard_armature(mesh_obj, arm_obj)
    _guard_sculpted_knight_weights(mesh_obj, arm_obj)

    lookup = build_bone_lookup(arm_obj, BONE_MAP)

    # 1. Idle, Walk, Run, Sword_Attack @ 30 FPS
    anim_hero_idle_ik(arm_obj, lookup, 40, breath_z=0.022)
    generate_walk_action(arm_obj, lookup, "Walk", heavy=False, cape=True, sword_guard_arm=True)
    generate_run_action(arm_obj, lookup, "Run", heavy=False, cape=True, sword_guard_arm=True)
    generate_sword_attack_action(arm_obj, lookup, "Sword_Attack", heavy=False, cape=True)

    # 2. Dash (1-12 loop @ 30 FPS)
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
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-52.0, ry_deg=-14.0, rz_deg=-12.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-14.0)
        pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=10.0, rz_deg=-10.0)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=32.0, ry_deg=16.0, rz_deg=-14.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-12.0)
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

    # 3. Attack_1 (1-18 @ 30 FPS)
    act_a1 = begin_clean_action(arm_obj, "Attack_1", BIPED_FPS)
    prev_a1 = {}
    _set_knight_guard_pose(arm_obj, lookup)
    key_resolved_bones(arm_obj, lookup, 1, prev_a1)
    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=-4.0, rz_deg=-14.0, loc=(-0.03, 0.04, -0.09))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=-4.0, rz_deg=-10.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=-5.0, rz_deg=-12.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=2.0, rz_deg=12.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=3.0, rz_deg=22.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=18.0, rz_deg=-8.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-120.0, ry_deg=-28.0, rz_deg=-10.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=6.0)
    pose_bone(arm_obj, lookup, "Hand_R", rx_deg=12.0, ry_deg=-10.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-6.0, rz_deg=8.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-16.0, ry_deg=-14.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-18.0)
    pose_bone(arm_obj, lookup, "Cape", rx_deg=12.0, ry_deg=14.0)
    _pose_knight_legs_ik(
        arm_obj, lookup,
        l_loc=(0.02, -0.12, 0.03), l_rx=-12.0, l_toe=4.0,
        r_loc=(-0.02, 0.14, 0.0), r_rx=4.0, r_toe=-4.0,
        pole_l=(0.03, -0.10, 0.0), pole_r=(-0.03, 0.10, 0.0),
    )
    key_resolved_bones(arm_obj, lookup, 5, prev_a1)
    for f, dz, hip_rz, sp_rz, ch_rz, ar_rx, ar_ry, ar_rz, fr_rx, hr_rx in [
        (9,  -0.11, 14.0, 12.0, 14.0, -64.0, -18.0, 10.0, -12.0, -22.0),
        (11, -0.10, 18.0, 14.0, 16.0, -46.0, -24.0, 16.0,  -8.0, -16.0),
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
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=14.0, ry_deg=-22.0, rz_deg=14.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-16.0)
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

    # 4. Attack_2 (1-18 @ 30 FPS)
    act_a2 = begin_clean_action(arm_obj, "Attack_2", BIPED_FPS)
    prev_a2 = {}
    _set_knight_guard_pose(arm_obj, lookup)
    key_resolved_bones(arm_obj, lookup, 1, prev_a2)
    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=6.0, rz_deg=14.0, loc=(0.03, 0.04, -0.09))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=4.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=5.0, rz_deg=12.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=-4.0, rz_deg=-12.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-6.0, rz_deg=-20.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=-8.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-50.0, ry_deg=-24.0, rz_deg=16.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-26.0, rz_deg=14.0)
    pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-12.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-6.0, rz_deg=-8.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=14.0, ry_deg=-20.0, rz_deg=14.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-20.0)
    pose_bone(arm_obj, lookup, "Cape", rx_deg=-4.0, ry_deg=-12.0)
    _pose_knight_legs_ik(
        arm_obj, lookup,
        l_loc=(0.02, 0.12, 0.0), l_rx=6.0, l_toe=-6.0,
        r_loc=(-0.02, -0.14, 0.02), r_rx=-10.0, r_toe=4.0,
        pole_l=(0.03, 0.08, 0.0), pole_r=(-0.03, -0.10, 0.0),
    )
    key_resolved_bones(arm_obj, lookup, 5, prev_a2)
    for f, hip_rz, sp_rz, ch_rz, ar_rx, ar_ry, ar_rz, fr_rx, hr_rx in [
        (9,  -14.0, -10.0, -12.0, -76.0, 26.0, -14.0, -10.0, 14.0),
        (11, -18.0, -12.0, -14.0, -66.0, 34.0, -20.0,  -8.0, 18.0),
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
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-16.0, ry_deg=-18.0, rz_deg=10.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-18.0)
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

    # 5. Attack_3 (1-24 @ 30 FPS) calibrado a leg_x=0.215, knee_z=0.50
    act_a3 = begin_clean_action(arm_obj, "Attack_3", BIPED_FPS)
    prev_a3 = {}
    _set_knight_guard_pose(arm_obj, lookup)
    key_resolved_bones(arm_obj, lookup, 1, prev_a3)

    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=12.0, rz_deg=-36.0, loc=(0.0, 0.03, -0.18))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=8.0, rz_deg=-8.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=8.0, rz_deg=-10.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=-4.0, rz_deg=16.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-6.0, rz_deg=28.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=10.0, rz_deg=-8.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-60.0, ry_deg=22.0, rz_deg=-12.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-32.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-18.0, ry_deg=-16.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-20.0)
    pose_bone(arm_obj, lookup, "Cape", rx_deg=-6.0, ry_deg=12.0)
    _pose_knight_legs_ik(
        arm_obj, lookup,
        l_loc=(0.03, -0.06, 0.0), l_rx=0.0, l_toe=0.0,
        r_loc=(-0.03, 0.08, 0.0), r_rx=0.0, r_toe=0.0,
        pole_l=(0.06, -0.08, 0.0), pole_r=(-0.06, -0.04, 0.0),
    )
    key_resolved_bones(arm_obj, lookup, 4, prev_a3)

    rest_ik_l = Vector((0.215, -0.04, 0.10))
    rest_ik_r = Vector((-0.215, -0.04, 0.10))
    rest_pole_l = Vector((0.215, -0.82, 0.50))
    rest_pole_r = Vector((-0.215, -0.82, 0.50))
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
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=arm_r_rx, ry_deg=24.0, rz_deg=12.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-12.0, rz_deg=10.0)
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-16.0, rz_deg=10.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-16.0, ry_deg=-22.0, rz_deg=12.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-18.0)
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
    pose_bone(arm_obj, lookup, "Hips", rx_deg=4.0, rz_deg=354.0, loc=(0.0, 0.0, -0.055))
    pose_bone(arm_obj, lookup, "IK_Foot_L", rx_deg=0.0, rz_deg=360.0, loc=(0.015, -0.105, 0.0))
    pose_bone(arm_obj, lookup, "IK_Foot_R", rx_deg=4.0, rz_deg=360.0, loc=(-0.015, 0.095, 0.0))
    key_resolved_bones(arm_obj, lookup, 24, prev_a3)
    apply_attack_curve_shaping(act_a3, arm_obj, antic_end=4, impact_peak=11, follow_end=15)
    finalize_action_and_nla(arm_obj, act_a3, "Attack_3", 1, 24, push_nla=True)

    # 6. Hit & Death
    anim_hero_hit_ik(arm_obj, lookup, 10)
    anim_hero_death_ik(arm_obj, lookup, 28, hips_z=0.90)

    if bpy.context.mode != 'OBJECT':
        bpy.ops.object.mode_set(mode='OBJECT')
    return arm_obj


def _save_showcase_and_previews(arm_obj, mesh_obj):
    sc = bpy.context.scene
    world = bpy.data.worlds.new("SculptedShowcaseWorld")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.03, 0.03, 0.04, 1.0)
        bg.inputs[1].default_value = 1.0

    def _add_area(lname, loc, target, energy, color, size=2.4):
        ld = bpy.data.lights.new(lname, type='AREA')
        ld.energy = energy
        ld.color = color
        ld.size = size
        lo = bpy.data.objects.new(lname, ld)
        lo.location = Vector(loc)
        lo.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        sc.collection.objects.link(lo)
        return lo

    _add_area("KeyLight", (-2.2, -2.5, 2.7), (0.0, 0.0, 0.98), 260.0, (1.0, 0.96, 0.92), 2.4)
    _add_area("FillLight", (2.4, -2.0, 1.6), (0.0, 0.0, 0.98), 115.0, (0.86, 0.90, 1.0), 2.8)
    _add_area("RimLight", (0.5, 2.6, 2.3), (0.0, 0.0, 1.08), 210.0, (0.94, 0.96, 1.0), 2.2)

    out_dir = os.environ.get("ALT_PREVIEW_DIR", "")
    if out_dir:
        os.makedirs(out_dir, exist_ok=True)
        sc.render.engine = 'BLENDER_EEVEE'
        sc.render.resolution_x = 640
        sc.render.resolution_y = 640
        cam_data = bpy.data.cameras.new("ReviewCam")
        cam_data.lens = 42.0
        cam_obj = bpy.data.objects.new("ReviewCam", cam_data)
        cam_obj.location = Vector((-1.95, -3.55, 1.50))
        cam_obj.rotation_euler = (Vector((0.0, -0.05, 0.96)) - cam_obj.location).to_track_quat('-Z', 'Y').to_euler()
        sc.collection.objects.link(cam_obj)
        sc.camera = cam_obj

        def play_nla(track_name, frame):
            ad = arm_obj.animation_data
            ad.use_nla = True
            for tr in ad.nla_tracks:
                tr.mute = (tr.name != track_name)
            sc.frame_set(frame)
            bpy.context.view_layer.update()

        for tag, tr_name, fr in [
            ("idle", "Idle", 10),
            ("walk", "Walk", 8),
            ("attack1", "Attack_1", 9),
            ("attack3", "Attack_3", 9),
        ]:
            play_nla(tr_name, fr)
            sc.render.filepath = os.path.join(out_dir, f"alt_pose_{tag}.png")
            bpy.ops.render.render(write_still=True)

    for tr in arm_obj.animation_data.nla_tracks:
        tr.mute = (tr.name != "Idle")
    sc.frame_set(1)
    os.makedirs(os.path.dirname(SHOWCASE_BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=SHOWCASE_BLEND)
    print(f"[OK] Saved {SHOWCASE_BLEND}")


def main():
    print("=== animate_sculpted_knight.py START ===")
    mesh_obj = _prepare_sculpted_mesh(RAW_SCULPTED_GLB)
    arm_obj = _animate_sculpted_knight(mesh_obj)
    export_animated_glb(arm_obj, mesh_obj, ANIM_SCULPTED_GLB, def_bones_only=True)
    tracks = [t.name for t in arm_obj.animation_data.nla_tracks]
    print(f"[OK] Exported {ANIM_SCULPTED_GLB} | bones={len(arm_obj.data.bones)} | nla_tracks={tracks}")
    _save_showcase_and_previews(arm_obj, mesh_obj)
    print("=== animate_sculpted_knight.py COMPLETE ===")


if __name__ == "__main__":
    main()
