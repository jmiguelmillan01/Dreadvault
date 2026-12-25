"""
animate_sculpted_enemies.py — Rigging & 30 FPS NLA Animation Exporter para los 7 Enemigos y Jefes Esculpidos.

Procesa los modelos de alta calidad ubicados en `blender/raw_glb/characters/`:
  - `enemy_skeleton.glb` (23 huesos, H=1.78m)
  - `enemy_archer.glb` (23 huesos, H=1.86m, arco en Hand.R, carcaj en Chest)
  - `enemy_necromancer.glb` (23 huesos, H=1.98m, báculo en Hand.R, túnica aislada)
  - `enemy_brute.glb` (23 huesos, H=2.12m, martillo pesado en Hand.R)
  - `enemy_wraith.glb` (15 huesos sin piernas, H=1.92m flotando en Z=0.14m, guadaña en Hand.R)
  - `boss_warden.glb` (24 huesos con Cape, H=2.82m, mandoble en Hand.R)
  - `boss_dreadlord.glb` (25 huesos con Wing_L/Wing_R, H=3.10m, alabarda en Hand.R)

Limpieza anatómica estricta por regiones, calibración PBR de `Material_0`, huesos Leg IK
para pies sin deslizamiento y exportación directa a `assets/models/characters/<nombre>_anim.glb`.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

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
from standard_rig_common import (
    anim_standard_death,
    anim_standard_hit,
    anim_standard_idle,
    measure_rig_scale,
    pose_legs_ik_scaled,
    set_biped_guard_pose,
)


def _median(vals):
    s = sorted(vals)
    return s[len(s) // 2] if s else 0.0


def _dist_point_to_seg(pt, a, b):
    ab = b - a
    denom = ab.length_squared
    if denom < 1e-8:
        return (pt - a).length
    t = max(0.0, min(1.0, (pt - a).dot(ab) / denom))
    return (pt - (a + ab * t)).length


def _sample_vertex_colors(mesh_obj):
    """Muestrea el RGB de la textura empaquetada `Image_0` para distinguir materiales en mallas continuas."""
    img = None
    for mat in mesh_obj.data.materials:
        if mat and mat.use_nodes:
            for n in mat.node_tree.nodes:
                if n.type == 'TEX_IMAGE' and n.image:
                    img = n.image
                    break
        if img is not None:
            break
    if img is None or mesh_obj.data.uv_layers.active is None:
        return {}
    uv_layer = mesh_obj.data.uv_layers.active.data
    w_px, h_px = img.size[0], img.size[1]
    px = list(img.pixels[:])
    out = {}
    for poly in mesh_obj.data.polygons:
        for li in poly.loop_indices:
            vi = mesh_obj.data.loops[li].vertex_index
            if vi in out:
                continue
            u, v = uv_layer[li].uv
            ix = max(0, min(w_px - 1, int((u % 1.0) * w_px)))
            iy = max(0, min(h_px - 1, int((v % 1.0) * h_px)))
            idx4 = (iy * w_px + ix) * 4
            out[vi] = (px[idx4], px[idx4 + 1], px[idx4 + 2])
    return out


def prepare_sculpted_enemy(filepath, mesh_name, target_h, z_base=0.0, center_mode="feet", metallic=0.16, roughness=0.64):
    """Importa un GLB esculpido (ya mirando hacia -Y), suelda costuras UV, limpia fragmentos y normaliza."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=filepath)
    scene = bpy.context.scene
    scene.render.fps = BIPED_FPS
    scene.render.fps_base = 1.0
    scene.frame_start = 1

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
    mesh_obj.name = mesh_name

    bm = bmesh.new()
    bm.from_mesh(mesh_obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bm.verts.ensure_lookup_table()
    seen = set()
    noise = []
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
            noise.extend(comp)
    if noise:
        bmesh.ops.delete(bm, geom=noise, context='VERTS')
    bm.verts.ensure_lookup_table()

    rpts = [v.co.copy() for v in bm.verts]
    rz0 = min(p.z for p in rpts)
    rz1 = max(p.z for p in rpts)
    sc = target_h / max(rz1 - rz0, 0.05)

    # Escalado preliminar en Z=z_base para centrar simetría anatómica sin sesgo de armas/alas
    spts = [Vector((p.x * sc, p.y * sc, (p.z - rz0) * sc + z_base)) for p in rpts]
    neck_band = [p for p in spts if z_base + 0.74 * target_h <= p.z <= z_base + 0.82 * target_h]
    nx_med = _median([p.x for p in neck_band])
    core_neck = [p for p in neck_band if abs(p.x - nx_med) < 0.12 * target_h]
    cy_neck = _median([p.y for p in (core_neck or neck_band)])

    if center_mode in ("feet", "dreadlord"):
        foot_band = [p for p in spts if p.z <= z_base + 0.075 * target_h and p.y < 0.45 * target_h]
        sx_mid = 0.5 * (min(p.x for p in foot_band) + max(p.x for p in foot_band)) if foot_band else nx_med
        fl = [p for p in foot_band if p.x > sx_mid + 0.02 * target_h]
        fr = [p for p in foot_band if p.x < sx_mid - 0.02 * target_h]
        if center_mode == "dreadlord":
            cx = 0.0
        elif fl and fr:
            cx = 0.5 * (_median([p.x for p in fl]) + _median([p.x for p in fr]))
        else:
            cx = nx_med
        ank_band = [p for p in spts if z_base + 0.08 * target_h <= p.z <= z_base + 0.22 * target_h]
        al = [p for p in ank_band if p.x > cx + 0.02 * target_h]
        ar = [p for p in ank_band if p.x < cx - 0.02 * target_h]
        cy_ank = 0.5 * (_median([p.y for p in al]) + _median([p.y for p in ar])) if (al and ar) else cy_neck
        cy = 0.5 * (cy_ank + cy_neck)
    else:
        cx = nx_med
        waist_core = [p for p in spts if z_base + 0.48 * target_h <= p.z <= z_base + 0.62 * target_h and abs(p.x - cx) < 0.16 * target_h]
        cy = _median([p.y for p in (waist_core or core_neck)])

    for v, sp in zip(bm.verts, spts):
        v.co = Vector((sp.x - cx, sp.y - cy, sp.z))
    bm.normal_update()
    bm.to_mesh(mesh_obj.data)
    bm.free()
    for poly in mesh_obj.data.polygons:
        poly.use_smooth = True
    mesh_obj.data.update()

    for mat in mesh_obj.data.materials:
        if mat and mat.use_nodes:
            for node in mat.node_tree.nodes:
                if node.type == 'BSDF_PRINCIPLED':
                    node.inputs["Metallic"].default_value = metallic
                    node.inputs["Roughness"].default_value = roughness

    print(f"[PREP] {mesh_name} verts={len(mesh_obj.data.vertices)} polys={len(mesh_obj.data.polygons)} sc={sc:.3f}")
    return mesh_obj


def _make_joints(base_mesh, hips_z, spine_z, chest_z, neck_z, head_z, arm_l, arm_r=None, legs=None, arm_pose="HANGING", leg_x=0.16, knee_z=0.48):
    joints = compute_joint_layout(base_mesh)
    joints["Root"]  = (Vector((0.0, 0.0, 0.0)),      Vector((0.0, 0.0, hips_z * 0.40)))
    joints["Hips"]  = (Vector((0.0, 0.0, hips_z)),   Vector((0.0, 0.0, spine_z)))
    joints["Spine"] = (Vector((0.0, 0.0, spine_z)),  Vector((0.0, 0.0, chest_z)))
    joints["Chest"] = (Vector((0.0, 0.0, chest_z)),  Vector((0.0, 0.0, neck_z)))
    joints["Neck"]  = (Vector((0.0, 0.0, neck_z)),   Vector((0.0, 0.0, head_z[0])))
    joints["Head"]  = (Vector((0.0, 0.0, head_z[0])), Vector((0.0, 0.0, head_z[1])))
    joints["meta"].update({"cx": 0.0, "body_y": 0.0, "leg_x": leg_x, "knee_z": knee_z, "arm_pose": arm_pose})

    for side, pts in (("L", arm_l), ("R", arm_r if arm_r is not None else [Vector((-p.x, p.y, p.z)) for p in arm_l])):
        joints[f"Shoulder_{side}"] = (Vector(pts[0]), Vector(pts[1]))
        joints[f"UpperArm_{side}"] = (Vector(pts[1]), Vector(pts[2]))
        joints[f"LowerArm_{side}"] = (Vector(pts[2]), Vector(pts[3]))
        joints[f"Hand_{side}"]     = (Vector(pts[3]), Vector(pts[4]))

    if legs is not None:
        lx_hip, lx_ank, ank_y, ball_y, toe_y, ank_z = legs
        for side in ("L", "R"):
            sx = 1.0 if side == "L" else -1.0
            joints[f"UpperLeg_{side}"] = (Vector((sx * lx_hip, 0.0, hips_z - 0.02)), Vector((sx * lx_ank, -0.04, knee_z)))
            joints[f"LowerLeg_{side}"] = (Vector((sx * lx_ank, -0.04, knee_z)),     Vector((sx * lx_ank, ank_y, ank_z)))
            joints[f"Foot_{side}"]     = (Vector((sx * lx_ank, ank_y, ank_z)),      Vector((sx * lx_ank, ball_y, 0.022)))
            joints[f"Toe_{side}"]      = (Vector((sx * lx_ank, ball_y, 0.022)),     Vector((sx * lx_ank, toe_y, 0.015)))

    return joints


def guard_sculpted_biped_weights(mesh_obj, arm_obj, cfg):
    """Aísla regiones anatómicas y repara ceros/normalización sobre mallas esculpidas continuas."""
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
        for bname, val in wd.items():
            if val <= 1e-5 or bname not in arm_obj.data.bones:
                continue
            vg = mesh_obj.vertex_groups.get(bname)
            if vg is None:
                vg = mesh_obj.vertex_groups.new(name=bname)
            vg.add([vi], val, 'REPLACE')

    for ctrl in ("Root", "Weapon_R", "IK_Foot.L", "IK_Foot.R", "Pole_Knee.L", "Pole_Knee.R"):
        vg = mesh_obj.vertex_groups.get(ctrl)
        if vg is not None:
            mesh_obj.vertex_groups.remove(vg)

    head_z = cfg["head_z"]
    neck_z = cfg["neck_z"]
    head_max_x = cfg["head_max_x"]
    hip_cut_z = cfg["hip_cut_z"]
    knee_z = cfg.get("knee_z", 0.48)
    foot_z = cfg.get("foot_z", 0.125)
    ank_blend_z = cfg.get("ank_blend_z", 0.095)
    ball_y = cfg.get("ball_y", -0.10)
    foot_max_y = cfg.get("foot_max_y", 0.22)
    leg_x_lim = cfg["leg_x_lim"]
    arm_x_lim = cfg["arm_x_lim"]
    arm_z_min = cfg.get("arm_z_min", hip_cut_z - 0.10)
    arm_z_max = cfg.get("arm_z_max", head_z + 0.10)
    has_legs = cfg.get("has_legs", True)
    cape_name = cfg.get("cape_name")
    wing_names = cfg.get("wing_names", ())
    special_fn = cfg.get("special_fn")
    fallback_arm_elb_z = cfg.get("arm_elb_z", 1.12)

    for i, v in enumerate(mesh_obj.data.vertices):
        co = v.co
        side = "L" if co.x >= 0.0 else "R"
        opp = "R" if side == "L" else "L"

        if special_fn is not None:
            try:
                sw = special_fn(co, i)
            except TypeError:
                sw = special_fn(co)
            if sw is not None:
                _set_w(i, sw)
                continue

        # Cabeza y cuello aislados (evita que hombros o alas tiren de cabeza/cuernos)
        if co.z >= head_z and abs(co.x) < head_max_x:
            _set_w(i, {"Head": 1.0})
            continue
        if (neck_z - 0.04) <= co.z < head_z and abs(co.x) < head_max_x * 0.85:
            t = max(0.0, min(1.0, (co.z - (neck_z - 0.04)) / max(0.04, head_z - (neck_z - 0.04))))
            _set_w(i, {"Head": t, "Neck": 1.0 - t})
            continue

        # Pies y dedos por lado en bípedos con piernas
        if has_legs and co.z <= foot_z and co.y < foot_max_y and abs(co.x) < leg_x_lim * 1.15:
            if co.y < ball_y:
                t = max(0.0, min(1.0, (ball_y - co.y) / max(0.05, abs(ball_y) * 0.85)))
                _set_w(i, {f"Toe.{side}": t * 0.90, f"Foot.{side}": 1.0 - t * 0.90})
            elif co.z > ank_blend_z:
                _set_w(i, {f"Foot.{side}": 0.78, f"LowerLeg.{side}": 0.22})
            else:
                _set_w(i, {f"Foot.{side}": 1.0})
            continue

        cur = _get_w(i)
        changed = False
        if co.z < hip_cut_z and abs(co.x) < leg_x_lim:
            for bad in list(cur.keys()):
                if (
                    bad.endswith(f".{opp}")
                    or bad == cape_name
                    or bad in wing_names
                    or "Arm" in bad
                    or "Shoulder" in bad
                    or "Hand" in bad
                    or bad in ("Head", "Neck")
                ):
                    del cur[bad]
                    changed = True
        elif abs(co.x) > arm_x_lim and arm_z_min <= co.z <= arm_z_max:
            for bad in list(cur.keys()):
                if bad.endswith(f".{opp}") or bad == cape_name or bad in wing_names or "Leg" in bad or "Foot" in bad or "Toe" in bad or bad == "Hips":
                    del cur[bad]
                    changed = True

        if changed:
            if not cur:
                if has_legs and co.z < hip_cut_z and abs(co.x) < leg_x_lim:
                    cur = {f"LowerLeg.{side}": 1.0} if co.z < knee_z else {f"UpperLeg.{side}": 1.0}
                elif abs(co.x) > arm_x_lim and arm_z_min <= co.z <= arm_z_max:
                    cur = {f"LowerArm.{side}": 1.0} if co.z < fallback_arm_elb_z else {f"UpperArm.{side}": 1.0}
                else:
                    cur = {"Hips": 1.0}
            _set_w(i, cur)

    repaired = auto_rig_repair_weights(mesh_obj, arm_obj)
    for ctrl in ("Root", "Weapon_R"):
        if ctrl in arm_obj.data.bones:
            arm_obj.data.bones[ctrl].use_deform = True
    bpy.ops.object.select_all(action='DESELECT')
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='POSE')
    return repaired


def _bind_and_prepare(mesh_obj, joints, extra_bones=None, weapon_spec=None, include_legs=True):
    arm_obj = build_standard_armature(
        joints,
        name="Armature",
        extra_bones=extra_bones,
        weapon_spec=weapon_spec,
        include_legs=include_legs,
    )
    bind_standard_armature(mesh_obj, arm_obj)
    return arm_obj


def _make_keyed_timeline(arm_obj, lookup, action_name, end_frame, poses, antic_end=None, impact_peak=None, follow_end=None, cyclic=False):
    """Helper uniforme para construir Actions limpias por lista de poses."""
    act = begin_clean_action(arm_obj, action_name, BIPED_FPS)
    prev = {}
    for frame, spec in poses:
        reset_biped_pose(arm_obj)
        for bkey, kw in spec.items():
            pose_bone(arm_obj, lookup, bkey, **kw)
        key_resolved_bones(arm_obj, lookup, frame, prev)
    if antic_end is not None and impact_peak is not None and follow_end is not None:
        apply_attack_curve_shaping(act, arm_obj, antic_end=antic_end, impact_peak=impact_peak, follow_end=follow_end)
    else:
        apply_bezier_curves(act, arm_obj, cyclic=cyclic)
    finalize_action_and_nla(arm_obj, act, action_name, 1, end_frame, push_nla=True)
    return act


# =============================================================================
# 1. ENEMY_SKELETON (23 huesos, H=1.78m)
# =============================================================================

def process_sculpted_skeleton(filepath):
    mesh_obj = prepare_sculpted_enemy(filepath, "Skeleton_Mesh", 1.78, center_mode="feet", metallic=0.14, roughness=0.68)
    joints = _make_joints(
        mesh_obj,
        hips_z=0.86, spine_z=1.02, chest_z=1.24, neck_z=1.44, head_z=(1.50, 1.78),
        arm_l=[
            Vector((0.08, 0.02, 1.36)),
            Vector((0.26, 0.02, 1.34)),
            Vector((0.40, 0.04, 1.08)),
            Vector((0.49, -0.02, 0.84)),
            Vector((0.50, -0.12, 0.77)),
        ],
        legs=(0.16, 0.25, -0.02, -0.10, -0.17, 0.10),
        leg_x=0.20, knee_z=0.47,
    )
    arm_obj = _bind_and_prepare(mesh_obj, joints, weapon_spec=((-0.50, -0.10, 0.78), (-0.50, -0.52, 0.78)))

    def _skel_special(co):
        # Espada en Hand.R (por encima de z=0.35 para no capturar jamás la punta de Toe.R!)
        if co.z > 0.35 and co.x < -0.25 and co.y < -0.15 and co.z < 1.18:
            return {"Hand.R": 1.0}
        if 0.65 <= co.z <= 1.05 and co.x < -0.36 and co.y < -0.04:
            return {"Hand.R": 1.0}
        # Faldón de cota delantero
        if 0.50 <= co.z <= 0.88 and abs(co.x) < 0.14 and co.y < 0.10:
            t_leg = max(0.0, min(0.45, (0.86 - co.z) / 0.35 * 0.45))
            return {"Hips": 1.0 - t_leg, "UpperLeg.L": t_leg * 0.5, "UpperLeg.R": t_leg * 0.5}
        return None

    repaired = guard_sculpted_biped_weights(mesh_obj, arm_obj, {
        "neck_z": 1.44, "head_z": 1.50, "head_max_x": 0.18,
        "hip_cut_z": 0.87, "knee_z": 0.47, "foot_z": 0.125, "ank_blend_z": 0.095,
        "ball_y": -0.08, "foot_max_y": 0.14, "leg_x_lim": 0.36, "arm_x_lim": 0.34, "arm_elb_z": 1.08,
        "special_fn": _skel_special,
    })
    print(f"[OK] Skeleton esculpido rig (repaired_zero={repaired})")

    lookup = build_bone_lookup(arm_obj, BONE_MAP)
    anim_standard_idle(arm_obj, lookup, 40, heavy=False, breath_z=0.025)
    generate_walk_action(arm_obj, lookup, "Walk", heavy=False, sword_guard_arm=True)
    generate_run_action(arm_obj, lookup, "Run", heavy=False, sword_guard_arm=True)
    generate_sword_attack_action(arm_obj, lookup, "Sword_Attack", heavy=False)
    generate_sword_attack_action(arm_obj, lookup, "Attack_Sword", heavy=False)
    anim_standard_hit(arm_obj, lookup, 10)
    anim_standard_death(arm_obj, lookup, 24, heavy=False, hips_z=0.86)
    return arm_obj, mesh_obj


# =============================================================================
# 2. ENEMY_ARCHER (23 huesos, H=1.86m, Arco en Hand.R + Carcaj en Chest)
# =============================================================================

def process_sculpted_archer(filepath):
    mesh_obj = prepare_sculpted_enemy(filepath, "Archer_Mesh", 1.86, center_mode="feet", metallic=0.08, roughness=0.72)
    joints = _make_joints(
        mesh_obj,
        hips_z=0.86, spine_z=1.06, chest_z=1.26, neck_z=1.45, head_z=(1.52, 1.86),
        arm_l=[
            Vector((0.08, 0.0, 1.36)),
            Vector((0.25, 0.0, 1.34)),
            Vector((0.39, 0.0, 1.08)),
            Vector((0.49, -0.06, 0.84)),
            Vector((0.52, -0.14, 0.77)),
        ],
        legs=(0.14, 0.15, -0.02, -0.11, -0.20, 0.10),
        leg_x=0.145, knee_z=0.47,
    )
    arm_obj = _bind_and_prepare(mesh_obj, joints, weapon_spec=((-0.50, -0.10, 0.82), (-0.50, -0.46, 0.82)))

    def _archer_special(co):
        # Arco completo en Hand.R (evitar tomar el antebrazo alrededor de y=-0.10..0.06)
        if co.z < 1.36 and ((co.x < -0.34 and (co.y < -0.15 or co.y > 0.09)) or co.x < -0.49):
            return {"Hand.R": 1.0}
        # Carcaj y flechas en espalda -> fijos a Chest para no oscilar con la cabeza
        if co.x > 0.12 and co.y > 0.11 and 1.15 <= co.z <= 1.84:
            return {"Chest": 1.0}
        if 0.45 <= co.z <= 0.86 and abs(co.x) < 0.11 and co.y < 0.08:
            t_leg = max(0.0, min(0.45, (0.84 - co.z) / 0.35 * 0.45))
            return {"Hips": 1.0 - t_leg, "UpperLeg.L": t_leg * 0.5, "UpperLeg.R": t_leg * 0.5}
        return None

    repaired = guard_sculpted_biped_weights(mesh_obj, arm_obj, {
        "neck_z": 1.45, "head_z": 1.52, "head_max_x": 0.22,
        "hip_cut_z": 0.86, "knee_z": 0.47, "foot_z": 0.12, "ank_blend_z": 0.09,
        "ball_y": -0.10, "foot_max_y": 0.12, "leg_x_lim": 0.28, "arm_x_lim": 0.28, "arm_elb_z": 1.08,
        "special_fn": _archer_special,
    })
    print(f"[OK] Archer esculpido rig (repaired_zero={repaired})")

    lookup = build_bone_lookup(arm_obj, BONE_MAP)
    scale = measure_rig_scale(arm_obj, lookup)
    anim_standard_idle(arm_obj, lookup, 40, heavy=False, bow_hold=True, bow_side="R")
    generate_walk_action(arm_obj, lookup, "Walk", heavy=False, bow_hold=True, bow_side="R")
    generate_run_action(arm_obj, lookup, "Run", heavy=False, bow_hold=True, bow_side="R")
    generate_sword_attack_action(arm_obj, lookup, "Sword_Attack", heavy=False)

    # Attack_Bow diestro-de-arco (1-28 @ 30 FPS): Arm_R levanta arco vertical al frente, Arm_L tensa cuerda a la mejilla
    act = begin_clean_action(arm_obj, "Attack_Bow", BIPED_FPS)
    prev_b = {}
    set_biped_guard_pose(arm_obj, lookup, scale=scale, bow_hold=True, bow_side="R")
    key_resolved_bones(arm_obj, lookup, 1, prev_b)

    def _bow_draw_pose(frame, hip_rz, sp_rz, ch_rz, arm_r_rx, arm_r_ry, arm_r_rz, arm_l_rx, arm_l_ry, arm_l_rz, fr_l_rx):
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rz_deg=hip_rz, loc=(0.0, 0.02, -0.09 * scale))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=3.0, rz_deg=sp_rz)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=3.0, rz_deg=ch_rz)
        pose_bone(arm_obj, lookup, "Neck", rz_deg=-hip_rz * 0.65)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-4.0, rz_deg=-hip_rz * 0.85)
        pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=4.0, rz_deg=-8.0)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=arm_r_rx, ry_deg=arm_r_ry, rz_deg=arm_r_rz)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-10.0, ry_deg=-8.0)
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-6.0, rz_deg=8.0)
        pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-12.0, rz_deg=12.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=arm_l_rx, ry_deg=arm_l_ry, rz_deg=arm_l_rz)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=fr_l_rx, ry_deg=-14.0)
        pose_bone(arm_obj, lookup, "Hand_L", rx_deg=-10.0)
        pose_legs_ik_scaled(
            arm_obj, lookup, scale=scale,
            l_loc=(0.02, 0.14, 0.01), l_rx=6.0, l_toe=-6.0,
            r_loc=(-0.02, -0.16, 0.0), r_rx=0.0, r_toe=0.0,
            pole_l=(0.04, 0.10, 0.0), pole_r=(-0.04, -0.12, 0.0),
        )
        key_resolved_bones(arm_obj, lookup, frame, prev_b)

    _bow_draw_pose(5, 10.0, 6.0, 8.0, -58.0, -4.0, -8.0, -54.0, 6.0, -28.0, -52.0)
    _bow_draw_pose(12, 14.0, 9.0, 11.0, -72.0, -4.0, -8.0, -64.0, 26.0, -34.0, -72.0)
    _bow_draw_pose(15, 16.0, 10.0, 12.0, -74.0, -6.0, -8.0, -66.0, 30.0, -36.0, -76.0)
    _bow_draw_pose(18, 16.0, 10.0, 13.0, -75.0, -6.0, -8.0, -68.0, 32.0, -36.0, -78.0)

    # Suelta de flecha y retroceso
    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rz_deg=10.0, loc=(0.0, 0.04, -0.055 * scale))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=-5.0, rz_deg=4.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=-6.0, rz_deg=6.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=4.0, rz_deg=-8.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=4.0, rz_deg=-10.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-72.0, ry_deg=10.0, rz_deg=-26.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-14.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-38.0, ry_deg=-62.0, rz_deg=18.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=10.0)
    pose_legs_ik_scaled(arm_obj, lookup, scale=scale, l_loc=(0.02, 0.13, 0.0), l_rx=4.0, l_toe=-4.0, r_loc=(-0.02, -0.14, 0.0))
    key_resolved_bones(arm_obj, lookup, 20, prev_b)

    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rz_deg=6.0, loc=(0.0, 0.01, -0.055 * scale))
    pose_bone(arm_obj, lookup, "Chest", rx_deg=-3.0, rz_deg=4.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-48.0, rz_deg=-12.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-24.0, ry_deg=-28.0)
    pose_legs_ik_scaled(arm_obj, lookup, scale=scale, l_loc=(0.02, 0.10, 0.0), r_loc=(-0.02, -0.11, 0.0))
    key_resolved_bones(arm_obj, lookup, 23, prev_b)

    set_biped_guard_pose(arm_obj, lookup, scale=scale, bow_hold=True, bow_side="R")
    key_resolved_bones(arm_obj, lookup, 28, prev_b)
    apply_attack_curve_shaping(act, arm_obj, antic_end=18, impact_peak=20, follow_end=23)
    finalize_action_and_nla(arm_obj, act, "Attack_Bow", 1, 28, push_nla=True)

    anim_standard_hit(arm_obj, lookup, 10, bow_hold=True, bow_side="R")
    anim_standard_death(arm_obj, lookup, 24, heavy=False, hips_z=0.86)
    return arm_obj, mesh_obj


# =============================================================================
# 3. ENEMY_NECROMANCER (23 huesos, H=1.98m, Báculo en Hand.R + Túnica larga)
# =============================================================================

def process_sculpted_necromancer(filepath):
    mesh_obj = prepare_sculpted_enemy(filepath, "Necromancer_Mesh", 1.98, center_mode="robe", metallic=0.06, roughness=0.74)
    joints = _make_joints(
        mesh_obj,
        hips_z=0.84, spine_z=1.04, chest_z=1.28, neck_z=1.52, head_z=(1.60, 1.98),
        arm_l=[
            Vector((0.09, 0.0, 1.42)),
            Vector((0.28, 0.0, 1.40)),
            Vector((0.40, -0.04, 1.12)),
            Vector((0.49, -0.16, 0.88)),
            Vector((0.50, -0.28, 0.82)),
        ],
        legs=(0.14, 0.15, 0.0, -0.10, -0.16, 0.10),
        leg_x=0.14, knee_z=0.44,
    )
    arm_obj = _bind_and_prepare(mesh_obj, joints, weapon_spec=((-0.48, -0.26, 0.84), (-0.48, -0.26, 1.40)))

    staff_p0 = Vector((-0.42, -0.20, 0.02))
    staff_p1 = Vector((-0.45, -0.45, 1.66))

    def _necro_special(co):
        # Báculo rígido por encima y debajo del puño (deja que el manguito/muñeca en z=0.82..1.13 mezcle suave)
        d_staff = _dist_point_to_seg(co, staff_p0, staff_p1)
        if d_staff < 0.068 and co.x < -0.32 and co.y < -0.15 and (co.z < 0.82 or co.z > 1.13):
            return {"Hand.R": 1.0}
        if co.z > 1.24 and co.x < -0.30 and co.y < -0.27:
            return {"Hand.R": 1.0}
        # Valle sin vértices entre falda (|x|<=0.405 hasta z=0.68) y manga caída (|x|>=0.43)
        in_skirt = (co.z < 0.50) or (co.z < 0.68 and abs(co.x) < 0.415) or (co.z < 0.84 and abs(co.x) < 0.315)
        if in_skirt:
            if co.z < 0.44:
                return {"Hips": 1.0}
            t = max(0.0, min(1.0, (co.z - 0.44) / 0.40))
            return {"Hips": 1.0 - 0.32 * t, "Spine": 0.32 * t}
        return None

    repaired = guard_sculpted_biped_weights(mesh_obj, arm_obj, {
        "neck_z": 1.52, "head_z": 1.60, "head_max_x": 0.22,
        "hip_cut_z": 0.50, "knee_z": 0.44, "foot_z": 0.02, "ank_blend_z": 0.02,
        "ball_y": -0.09, "foot_max_y": 0.10, "leg_x_lim": 0.41, "arm_x_lim": 0.425, "arm_z_min": 0.52, "arm_elb_z": 1.12,
        "special_fn": _necro_special,
    })
    print(f"[OK] Necromancer esculpido rig (repaired_zero={repaired})")

    lookup = build_bone_lookup(arm_obj, BONE_MAP)
    scale = measure_rig_scale(arm_obj, lookup)
    anim_standard_idle(arm_obj, lookup, 40, heavy=False, breath_z=0.024, robe_safe=True, staff_hold=True)
    generate_walk_action(arm_obj, lookup, "Walk", heavy=False, short_step=True, staff_hold=True, robe_safe=True)
    generate_run_action(arm_obj, lookup, "Run", heavy=False, short_step=True, staff_hold=True, robe_safe=True)
    generate_sword_attack_action(arm_obj, lookup, "Sword_Attack", heavy=False, robe_safe=True)

    # Attack_Cast (1-24 @ 30 FPS)
    act = begin_clean_action(arm_obj, "Attack_Cast", BIPED_FPS)
    prev_c = {}
    set_biped_guard_pose(arm_obj, lookup, scale=scale)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=1.0, rz_deg=-6.0, loc=(0.0, 0.0, 0.015 * scale))
    key_resolved_bones(arm_obj, lookup, 1, prev_c)

    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=2.0, rz_deg=-10.0, loc=(0.0, 0.04, 0.015 * scale))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=9.0, rz_deg=-6.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=10.0, rz_deg=-6.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-8.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-26.0, ry_deg=10.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-34.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-22.0, ry_deg=-12.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-38.0)
    pose_legs_ik_scaled(arm_obj, lookup, scale=scale, l_loc=(0.02, -0.06, 0.0), r_loc=(-0.02, 0.08, 0.0))
    key_resolved_bones(arm_obj, lookup, 4, prev_c)

    for f, dz, pitch in [(10, 0.14, -8.0), (12, 0.16, -10.0)]:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=-4.0, rz_deg=-10.0, loc=(0.0, 0.04, dz))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=pitch * 0.5, rz_deg=-6.0)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=pitch * 0.5, rz_deg=-8.0)
        pose_bone(arm_obj, lookup, "Neck", rx_deg=-4.0, rz_deg=5.0)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-6.0, rz_deg=8.0)
        pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=12.0, rz_deg=-8.0)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-46.0, ry_deg=14.0, rz_deg=-6.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-34.0)
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=66.0)
        pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-8.0, rz_deg=10.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-36.0, ry_deg=-22.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-34.0)
        pose_legs_ik_scaled(arm_obj, lookup, scale=scale, l_loc=(0.02, -0.08, 0.10), l_rx=14.0, r_loc=(-0.02, 0.08, 0.12), r_rx=18.0)
        key_resolved_bones(arm_obj, lookup, f, prev_c)

    for f, dz_m, h_rz, sp_rx, ar_rx, hr_rx in [(15, 0.04, 14.0, 14.0, -52.0, 36.0), (17, 0.03, 10.0, 10.0, -38.0, 26.0)]:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=2.0, rz_deg=h_rz, loc=(0.0, -0.06, dz_m * scale))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=sp_rx, rz_deg=8.0)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=sp_rx + 2.0, rz_deg=10.0)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-4.0, rz_deg=-10.0)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=ar_rx, ry_deg=-6.0, rz_deg=12.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=6.0, rz_deg=10.0)
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=hr_rx)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=18.0, ry_deg=-28.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-20.0)
        pose_legs_ik_scaled(arm_obj, lookup, scale=scale, l_loc=(0.02, -0.13, 0.0), r_loc=(-0.02, 0.11, 0.0))
        key_resolved_bones(arm_obj, lookup, f, prev_c)

    set_biped_guard_pose(arm_obj, lookup, scale=scale)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=1.0, rz_deg=-6.0, loc=(0.0, 0.0, 0.015 * scale))
    key_resolved_bones(arm_obj, lookup, 24, prev_c)
    apply_attack_curve_shaping(act, arm_obj, antic_end=12, impact_peak=15, follow_end=17)
    finalize_action_and_nla(arm_obj, act, "Attack_Cast", 1, 24, push_nla=True)

    anim_standard_hit(arm_obj, lookup, 10, robe_safe=True)
    anim_standard_death(arm_obj, lookup, 24, heavy=False, hips_z=0.84, robe_safe=True)
    return arm_obj, mesh_obj


# =============================================================================
# 4. ENEMY_BRUTE (23 huesos, H=2.12m, Martillo masivo en Hand.R)
# =============================================================================

def process_sculpted_brute(filepath):
    mesh_obj = prepare_sculpted_enemy(filepath, "Brute_Mesh", 2.12, center_mode="feet", metallic=0.24, roughness=0.58)
    joints = _make_joints(
        mesh_obj,
        hips_z=0.88, spine_z=1.12, chest_z=1.44, neck_z=1.74, head_z=(1.82, 2.12),
        arm_l=[
            Vector((0.16, 0.04, 1.58)),
            Vector((0.50, 0.04, 1.56)),
            Vector((0.72, 0.04, 1.18)),
            Vector((0.80, -0.16, 0.88)),
            Vector((0.80, -0.32, 0.84)),
        ],
        legs=(0.24, 0.34, -0.02, -0.14, -0.26, 0.14),
        leg_x=0.30, knee_z=0.48,
    )
    arm_obj = _bind_and_prepare(mesh_obj, joints, weapon_spec=((-0.80, -0.32, 0.84), (-0.80, -0.94, 0.84)))

    def _brute_special(co):
        # Martillo de guerra colosal al frente/derecha -> rígido en Hand.R
        if co.y < -0.32 and co.x < -0.38:
            return {"Hand.R": 1.0}
        # Puño derecho agarrando el mango
        if -0.88 <= co.x <= -0.52 and -0.34 <= co.y <= -0.18 and 0.72 <= co.z <= 0.96:
            return {"Hand.R": 1.0}
        # Delantal ensangrentado delantero
        if 0.42 <= co.z <= 0.90 and abs(co.x) < 0.24 and co.y < -0.06:
            t_leg = max(0.0, min(0.42, (0.86 - co.z) / 0.42 * 0.42))
            return {"Hips": 1.0 - t_leg, "UpperLeg.L": t_leg * 0.5, "UpperLeg.R": t_leg * 0.5}
        return None

    repaired = guard_sculpted_biped_weights(mesh_obj, arm_obj, {
        "neck_z": 1.74, "head_z": 1.82, "head_max_x": 0.24,
        "hip_cut_z": 0.90, "knee_z": 0.48, "foot_z": 0.16, "ank_blend_z": 0.11,
        "ball_y": -0.13, "foot_max_y": 0.28, "leg_x_lim": 0.55, "arm_x_lim": 0.50, "arm_elb_z": 1.18,
        "special_fn": _brute_special,
    })
    print(f"[OK] Brute esculpido rig (repaired_zero={repaired})")

    lookup = build_bone_lookup(arm_obj, BONE_MAP)
    scale = measure_rig_scale(arm_obj, lookup)
    anim_standard_idle(arm_obj, lookup, 48, heavy=True, breath_z=0.045)
    generate_walk_action(arm_obj, lookup, "Walk", heavy=True)
    generate_run_action(arm_obj, lookup, "Run", heavy=True)
    generate_sword_attack_action(arm_obj, lookup, "Sword_Attack", heavy=True)

    # Attack_Smash (1-30 @ 30 FPS)
    act = begin_clean_action(arm_obj, "Attack_Smash", BIPED_FPS)
    prev_m = {}
    set_biped_guard_pose(arm_obj, lookup, scale=scale, heavy=True)
    key_resolved_bones(arm_obj, lookup, 1, prev_m)

    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=12.0, rz_deg=-10.0, loc=(0.0, 0.04, -0.14 * scale))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=7.0, rz_deg=-6.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=8.0, rz_deg=-6.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-8.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=16.0, ry_deg=14.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-34.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-18.0, ry_deg=-18.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-36.0)
    pose_legs_ik_scaled(arm_obj, lookup, scale=scale, l_loc=(0.03, -0.14, 0.0), r_loc=(-0.03, 0.14, 0.0), pole_l=(0.06, -0.12, 0.0), pole_r=(-0.06, 0.12, 0.0))
    key_resolved_bones(arm_obj, lookup, 5, prev_m)

    for f, rx_b, dz in [(12, -16.0, -0.02 * scale), (15, -22.0, 0.02 * scale)]:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=-10.0, rz_deg=-14.0, loc=(-0.05 * scale, 0.06 * scale, dz))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=rx_b * 0.5, ry_deg=-3.0, rz_deg=-8.0)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=rx_b * 0.5, ry_deg=-3.0, rz_deg=-10.0)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-8.0, rz_deg=10.0)
        pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=18.0, rz_deg=-8.0)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-118.0, ry_deg=-22.0, rz_deg=-12.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-14.0)
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=14.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-32.0, ry_deg=-28.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-42.0)
        pose_legs_ik_scaled(arm_obj, lookup, scale=scale, l_loc=(0.03, -0.16, 0.04), l_rx=-12.0, r_loc=(-0.03, 0.16, 0.0))
        key_resolved_bones(arm_obj, lookup, f, prev_m)

    for f, dz_m, h_rz, ar_rx, ar_ry, head_rx in [
        (17, -0.08, 10.0, -72.0, -8.0, 0.0),
        (18, -0.11, 14.0, -58.0, -14.0, 8.0),
        (21, -0.09, 10.0, -54.0, -10.0, 6.0),
    ]:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=10.0, rz_deg=h_rz, loc=(0.02 * scale, -0.11 * scale, dz_m * scale))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=13.0, rz_deg=8.0)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=15.0, rz_deg=8.0)
        pose_bone(arm_obj, lookup, "Head", rx_deg=head_rx, rz_deg=-6.0)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=ar_rx, ry_deg=ar_ry, rz_deg=10.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-8.0)
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-8.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=24.0, ry_deg=-20.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-20.0)
        pose_legs_ik_scaled(arm_obj, lookup, scale=scale, l_loc=(0.05, -0.22, 0.0), r_loc=(-0.04, 0.19, 0.02), r_rx=18.0, r_toe=-14.0)
        key_resolved_bones(arm_obj, lookup, f, prev_m)

    set_biped_guard_pose(arm_obj, lookup, scale=scale, heavy=True)
    key_resolved_bones(arm_obj, lookup, 30, prev_m)
    apply_attack_curve_shaping(act, arm_obj, antic_end=15, impact_peak=18, follow_end=21)
    finalize_action_and_nla(arm_obj, act, "Attack_Smash", 1, 30, push_nla=True)

    anim_standard_hit(arm_obj, lookup, 10)
    anim_standard_death(arm_obj, lookup, 28, heavy=True, hips_z=0.88)
    return arm_obj, mesh_obj


# =============================================================================
# 5. ENEMY_WRAITH (15 huesos sin piernas, H=1.92m en Z=0.14m, Guadaña en Hand.R)
# =============================================================================

def process_sculpted_wraith(filepath):
    mesh_obj = prepare_sculpted_enemy(filepath, "Wraith_Mesh", 1.92, z_base=0.14, center_mode="robe", metallic=0.10, roughness=0.68)
    joints = _make_joints(
        mesh_obj,
        hips_z=0.72, spine_z=0.94, chest_z=1.20, neck_z=1.46, head_z=(1.54, 2.06),
        arm_l=[
            Vector((0.10, 0.04, 1.40)),
            Vector((0.30, 0.04, 1.38)),
            Vector((0.48, 0.06, 1.12)),
            Vector((0.68, -0.06, 0.94)),
            Vector((0.78, -0.16, 0.88)),
        ],
        arm_r=[
            Vector((-0.10, 0.04, 1.40)),
            Vector((-0.28, 0.04, 1.38)),
            Vector((-0.40, 0.02, 1.14)),
            Vector((-0.46, -0.14, 0.94)),
            Vector((-0.48, -0.24, 0.92)),
        ],
        legs=None, arm_pose="HANGING",
    )
    arm_obj = _bind_and_prepare(
        mesh_obj, joints,
        weapon_spec=((-0.48, -0.18, 0.94), (-0.48, -0.60, 0.94)),
        include_legs=False,
    )

    scythe_p0 = Vector((-0.320, -0.156, 0.14))
    scythe_p1 = Vector((-0.440, -0.310, 1.84))

    def _wraith_special(co):
        # Guadaña completa hasta la base (z=0.14 sin brecha de deformación) + hoja superior en Hand.R
        in_scy_cyl = _dist_point_to_seg(co, scythe_p0, scythe_p1) < 0.064 and co.x < -0.245 and co.y < -0.082
        if in_scy_cyl or (co.z >= 1.24 and co.x < -0.36 and co.y < -0.23):
            return {"Hand.R": 1.0}
        # Manto inferior limpio debajo de z=0.68 sin capturar la mano izquierda colgante (x>+0.54)
        if co.z < 0.68 and abs(co.x) < 0.54:
            if co.z < 0.48:
                return {"Hips": 1.0}
            t = max(0.0, min(1.0, (co.z - 0.48) / 0.25))
            return {"Hips": 1.0 - 0.35 * t, "Spine": 0.35 * t}
        return None

    repaired = guard_sculpted_biped_weights(mesh_obj, arm_obj, {
        "neck_z": 1.46, "head_z": 1.54, "head_max_x": 0.24,
        "hip_cut_z": 0.68, "knee_z": 0.45, "leg_x_lim": 0.28, "arm_x_lim": 0.38, "arm_z_min": 0.54, "arm_elb_z": 1.12,
        "has_legs": False, "special_fn": _wraith_special,
    })
    print(f"[OK] Wraith esculpido rig (repaired_zero={repaired})")

    lookup = build_bone_lookup(arm_obj, BONE_MAP)

    # Idle flotante (1-40 @ 30 FPS)
    act_i = begin_clean_action(arm_obj, "Idle", BIPED_FPS)
    prev_w = {}
    for f in list(range(1, 40, 2)) + [40]:
        t = 2.0 * math.pi * (f - 1) / 39.0
        h = 0.20 + math.sin(t) * 0.10
        sx = math.sin(t - 0.5) * 0.055
        sway = math.sin(t) * 6.0
        arm_lag = math.sin(t - 0.75) * 8.0
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=3.0, ry_deg=sway * 0.5, rz_deg=math.sin(t) * 3.0, loc=(sx, 0.0, h))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=2.0 + math.cos(t) * 2.5, ry_deg=sway * 0.4)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=2.0 + math.cos(t) * 3.0, rz_deg=-sway * 0.3)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-4.0 - math.cos(t - 0.5) * 4.0, ry_deg=-sway * 0.5, rz_deg=-math.sin(t - 0.4) * 5.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-12.0 + arm_lag, ry_deg=-4.0 - sway * 0.5)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-20.0 + arm_lag * 0.5)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-16.0 - arm_lag * 0.6, ry_deg=4.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-12.0 - arm_lag * 0.4)
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=6.0 - arm_lag * 0.4)
        key_resolved_bones(arm_obj, lookup, f, prev_w)
    apply_bezier_curves(act_i, arm_obj, cyclic=True)
    finalize_action_and_nla(arm_obj, act_i, "Idle", 1, 40, push_nla=True)

    # Walk (1-30 @ 30 FPS)
    act_w = begin_clean_action(arm_obj, "Walk", BIPED_FPS)
    prev_ww = {}
    for f in [1, 5, 8, 12, 16, 20, 23, 27, 30]:
        t = 2.0 * math.pi * (f - 1) / 29.0
        dz = 0.20 + math.cos(2.0 * t) * 0.055
        roll = math.sin(t) * 7.5
        lag = math.sin(t - 0.55)
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=10.0, ry_deg=roll * 0.5, rz_deg=-roll * 0.4, loc=(math.sin(t) * 0.08, -0.05, dz))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=5.0 + math.cos(2.0 * t) * 2.0, ry_deg=roll * 0.3)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=5.0 + math.cos(2.0 * t) * 2.0, rz_deg=-roll * 0.4)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-12.0, ry_deg=-roll * 0.5, rz_deg=lag * 6.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-12.0 + lag * 8.0, ry_deg=-6.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-22.0 + lag * 6.0)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-20.0 - lag * 7.0, ry_deg=4.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-12.0 - lag * 4.0)
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=6.0)
        key_resolved_bones(arm_obj, lookup, f, prev_ww)
    apply_bezier_curves(act_w, arm_obj, cyclic=True)
    finalize_action_and_nla(arm_obj, act_w, "Walk", 1, 30, push_nla=True)

    # Run (1-18 @ 30 FPS)
    act_r = begin_clean_action(arm_obj, "Run", BIPED_FPS)
    prev_wr = {}
    for f in [1, 4, 7, 10, 13, 16, 18]:
        t = 2.0 * math.pi * (f - 1) / 17.0
        dz = 0.20 + 0.5 * (1.0 - math.cos(2.0 * t)) * 0.12
        roll = math.sin(t) * 12.0
        lag = math.sin(t - 0.5)
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=18.0, ry_deg=roll * 0.5, rz_deg=-roll * 0.4, loc=(math.sin(t) * 0.12, -0.09, dz))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=8.0 + math.cos(2.0 * t) * 2.5, ry_deg=roll * 0.4)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=8.0 + math.cos(2.0 * t) * 2.5, rz_deg=-roll * 0.5)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-14.0, ry_deg=-roll * 0.5, rz_deg=lag * 8.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-8.0 + lag * 10.0, ry_deg=-8.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-24.0)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-26.0 - lag * 8.0, ry_deg=6.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-12.0)
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=8.0)
        key_resolved_bones(arm_obj, lookup, f, prev_wr)
    apply_bezier_curves(act_r, arm_obj, cyclic=True)
    finalize_action_and_nla(arm_obj, act_r, "Run", 1, 18, push_nla=True)

    # Attack_Scythe (1-22 @ 30 FPS) y Sword_Attack (1-24 @ 30 FPS)
    def _wraith_slash_frames(end_f, frames):
        poses = [(1, {"Hips": {"rx_deg": 4.0, "loc": (0.0, 0.0, 0.20)}})]
        for f, dz, dx, dy, rz_tot, ar_rx, ar_ry, ar_rz, fr_rx, hr_rz in frames:
            poses.append((f, {
                "Hips": {"rx_deg": (12.0 if f >= 10 else -6.0), "rz_deg": rz_tot * 0.45, "loc": (dx, dy, dz)},
                "Spine": {"rx_deg": (8.0 if f >= 10 else -5.0), "rz_deg": rz_tot * 0.25},
                "Chest": {"rx_deg": (10.0 if f >= 10 else -6.0), "rz_deg": rz_tot * 0.30},
                "Neck": {"rx_deg": -4.0, "rz_deg": -rz_tot * 0.35},
                "Head": {"rx_deg": -6.0, "rz_deg": -rz_tot * 0.45},
                "Shoulder_R": {"ry_deg": (12.0 if f < 10 else -10.0), "rz_deg": (8.0 if f >= 10 else -6.0)},
                "Arm_R": {"rx_deg": ar_rx, "ry_deg": ar_ry, "rz_deg": ar_rz},
                "Forearm_R": {"rx_deg": fr_rx},
                "Hand_R": {"rz_deg": hr_rz},
                "Arm_L": {"rx_deg": (-24.0 if f < 10 else 16.0), "ry_deg": -22.0},
                "Forearm_L": {"rx_deg": -28.0},
            }))
        poses.append((end_f, {"Hips": {"rx_deg": 4.0, "loc": (0.0, 0.0, 0.20)}}))
        return poses

    _make_keyed_timeline(
        arm_obj, lookup, "Attack_Scythe", 22,
        _wraith_slash_frames(22, [
            (4,  0.24, -0.08,  0.08, -22.0, -76.0, -18.0, -8.0,  -34.0, -12.0),
            (7,  0.26, -0.12,  0.12, -32.0, -96.0, -24.0, -12.0, -38.0, -16.0),
            (10, 0.18,  0.06, -0.16,  28.0, -72.0,  18.0,  10.0, -10.0,  14.0),
            (12, 0.16,  0.12, -0.20,  38.0, -56.0,  26.0,  18.0,  -6.0,  18.0),
            (16, 0.20,  0.06, -0.10,  20.0, -32.0,  12.0,  10.0, -16.0,  10.0),
        ]),
        antic_end=7, impact_peak=10, follow_end=12,
    )
    _make_keyed_timeline(
        arm_obj, lookup, "Sword_Attack", 24,
        _wraith_slash_frames(24, [
            (7,  0.24,  0.0,  0.10, -28.0, -92.0, -22.0, -10.0, -34.0, -14.0),
            (10, 0.18,  0.0, -0.14,  28.0, -68.0,  16.0,  10.0, -12.0,  14.0),
            (13, 0.18,  0.0, -0.16,  34.0, -52.0,  22.0,  16.0,  -8.0,  16.0),
        ]),
        antic_end=7, impact_peak=10, follow_end=13,
    )
    _make_keyed_timeline(
        arm_obj, lookup, "Hit", 10,
        [
            (1, {"Hips": {"loc": (0.0, 0.0, 0.20)}}),
            (4, {
                "Hips": {"rx_deg": -16.0, "rz_deg": 14.0, "loc": (0.0, 0.12, 0.24)},
                "Spine": {"rx_deg": -14.0}, "Chest": {"rx_deg": -16.0},
                "Head": {"rx_deg": -22.0, "rz_deg": -12.0},
                "Arm_L": {"rx_deg": -36.0, "ry_deg": -20.0},
                "Arm_R": {"rx_deg": -24.0, "ry_deg": -8.0},
                "Forearm_R": {"rx_deg": -24.0},
            }),
            (10, {"Hips": {"loc": (0.0, 0.0, 0.20)}}),
        ],
    )
    _make_keyed_timeline(
        arm_obj, lookup, "Death", 24,
        [
            (1, {"Hips": {"loc": (0.0, 0.0, 0.18)}}),
            (10, {"Hips": {"rx_deg": -22.0, "rz_deg": 110.0, "loc": (0.0, 0.0, 0.02), "scale": (0.82, 0.82, 0.82)}, "Arm_L": {"ry_deg": -30.0}, "Arm_R": {"ry_deg": 30.0}}),
            (24, {"Hips": {"rx_deg": 18.0, "rz_deg": 260.0, "loc": (0.0, 0.0, -0.56), "scale": (0.15, 0.15, 0.15)}}),
        ],
    )
    return arm_obj, mesh_obj


# =============================================================================
# 6. BOSS_WARDEN (24 huesos con Cape, H=2.82m, Mandoble en Hand.R)
# =============================================================================

def process_sculpted_warden(filepath):
    mesh_obj = prepare_sculpted_enemy(filepath, "Warden_Mesh", 2.82, center_mode="feet", metallic=0.26, roughness=0.52)
    joints = _make_joints(
        mesh_obj,
        hips_z=1.18, spine_z=1.44, chest_z=1.78, neck_z=2.14, head_z=(2.24, 2.82),
        arm_l=[
            Vector((0.18, -0.02, 1.98)),
            Vector((0.56, -0.02, 1.94)),
            Vector((0.84, 0.0, 1.48)),
            Vector((0.94, -0.12, 1.20)),
            Vector((0.96, -0.24, 1.12)),
        ],
        legs=(0.28, 0.30, -0.04, -0.24, -0.42, 0.14),
        leg_x=0.30, knee_z=0.68,
    )
    arm_obj = _bind_and_prepare(
        mesh_obj, joints,
        extra_bones=[{"name": "Cape", "head": (0.0, 0.28, 1.98), "tail": (0.0, 0.62, 0.30), "parent": "Chest", "deform": True}],
        weapon_spec=((-0.92, -0.24, 1.14), (-0.92, -0.96, 1.14)),
    )

    warden_cols = _sample_vertex_colors(mesh_obj)

    def _warden_special(co, vi=0):
        # Mandoble completo FUERA del muslo derecho (muslo llega hasta x=-0.47, espada va de x=-0.52 a -1.27!)
        if co.z >= 0.62 and co.z < 1.50 and co.x < -0.52 and co.y < -0.34:
            return {"Hand.R": 1.0}
        if 0.96 <= co.z <= 1.38 and co.x < -0.78 and co.y < -0.10:
            return {"Hand.R": 1.0}
        # Capa roja trasera: centro en y>0.24, extremos laterales (|x|>=0.72) estrictamente detrás de y>0.36 (antebrazo termina en y<=0.30)
        r, g, b = warden_cols.get(vi, (0.0, 0.0, 0.0))
        is_red_cape = (r > b + 0.06 and r > g + 0.04 and r > 0.19)
        if co.y > 0.24 and co.z < 2.04 and (abs(co.x) < 0.72 or (is_red_cape and co.y > 0.36)):
            if co.z >= 1.92:
                return {"Chest": 1.0}
            if co.z >= 1.72:
                t = max(0.0, min(1.0, (1.92 - co.z) / 0.20))
                return {"Chest": 1.0 - t, "Cape": t}
            return {"Cape": 1.0}
        if 0.56 <= co.z <= 1.20 and abs(co.x) < 0.20 and co.y < 0.12:
            t_leg = max(0.0, min(0.50, (1.16 - co.z) / 0.58 * 0.50))
            return {"Hips": 1.0 - t_leg, "UpperLeg.L": t_leg * 0.5, "UpperLeg.R": t_leg * 0.5}
        return None

    repaired = guard_sculpted_biped_weights(mesh_obj, arm_obj, {
        "neck_z": 2.14, "head_z": 2.24, "head_max_x": 0.54,
        "hip_cut_z": 1.20, "knee_z": 0.68, "foot_z": 0.19, "ank_blend_z": 0.13,
        "ball_y": -0.22, "foot_max_y": 0.18, "leg_x_lim": 0.47, "arm_x_lim": 0.56, "arm_z_min": 1.05, "arm_elb_z": 1.48,
        "cape_name": "Cape", "special_fn": _warden_special,
    })
    print(f"[OK] BossWarden esculpido rig (repaired_zero={repaired})")

    lookup = build_bone_lookup(arm_obj, BONE_MAP)
    scale = measure_rig_scale(arm_obj, lookup)
    anim_standard_idle(arm_obj, lookup, 48, heavy=True, cape=True, breath_z=0.05)
    generate_walk_action(arm_obj, lookup, "Walk", heavy=True, cape=True, sword_guard_arm=True)
    generate_run_action(arm_obj, lookup, "Run", heavy=True, cape=True, sword_guard_arm=True)
    generate_sword_attack_action(arm_obj, lookup, "Sword_Attack", heavy=True, cape=True)

    # Attack_Slash (1-28 @ 30 FPS)
    act_s = begin_clean_action(arm_obj, "Attack_Slash", BIPED_FPS)
    prev_ws = {}
    set_biped_guard_pose(arm_obj, lookup, scale=scale, heavy=True, cape=True)
    key_resolved_bones(arm_obj, lookup, 1, prev_ws)
    for f, h_rx, h_rz, loc, sp_rx, sp_rz, ar_rx, ar_ry, ar_rz, hr_rx, cp_rx, cp_ry in [
        (4,   8.0, -10.0, (-0.03, 0.04, -0.10),  6.0,  -8.0,  -62.0, -18.0,  -8.0,   0.0,  4.0,  12.0),
        (10, -6.0, -16.0, (-0.06, 0.06, -0.07), -6.0, -12.0, -108.0, -30.0, -10.0,  14.0,  8.0,  20.0),
        (14, 12.0,  14.0, ( 0.05,-0.12, -0.10), 10.0,  12.0,  -72.0, -14.0,  10.0, -16.0, 24.0, -20.0),
        (16, 12.0,  18.0, ( 0.05,-0.12, -0.10), 10.0,  14.0,  -56.0, -24.0,  16.0, -22.0, 24.0, -20.0),
        (21,  8.0,   8.0, ( 0.02,-0.06, -0.07),  6.0,   6.0,  -24.0,  -4.0,  10.0,  -4.0, 14.0, -10.0),
    ]:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=h_rx, rz_deg=h_rz, loc=(loc[0] * scale, loc[1] * scale, loc[2] * scale))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=sp_rx, rz_deg=sp_rz)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=sp_rx * 1.15, rz_deg=sp_rz * 1.15)
        pose_bone(arm_obj, lookup, "Neck", rx_deg=-4.0, rz_deg=-sp_rz)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-6.0, rz_deg=-sp_rz * 1.5)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=ar_rx, ry_deg=ar_ry, rz_deg=ar_rz)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-14.0, rz_deg=(12.0 if f >= 14 else 0.0))
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=hr_rx, rz_deg=(14.0 if f >= 14 else 0.0))
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=(18.0 if f in (14, 16) else -22.0), ry_deg=-24.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-26.0)
        pose_bone(arm_obj, lookup, "Cape", rx_deg=cp_rx, ry_deg=cp_ry)
        pose_legs_ik_scaled(
            arm_obj, lookup, scale=scale,
            l_loc=(0.03, (-0.22 if f in (14, 16) else -0.15), 0.0), l_rx=(-8.0 if f == 10 else 0.0),
            r_loc=(-0.03, (0.18 if f in (14, 16) else 0.14), (0.02 if f in (14, 16) else 0.0)), r_rx=(16.0 if f in (14, 16) else 0.0),
        )
        key_resolved_bones(arm_obj, lookup, f, prev_ws)
    set_biped_guard_pose(arm_obj, lookup, scale=scale, heavy=True, cape=True)
    key_resolved_bones(arm_obj, lookup, 28, prev_ws)
    apply_attack_curve_shaping(act_s, arm_obj, antic_end=10, impact_peak=14, follow_end=16)
    finalize_action_and_nla(arm_obj, act_s, "Attack_Slash", 1, 28, push_nla=True)

    # Attack_Slam (1-34 @ 30 FPS)
    act_l = begin_clean_action(arm_obj, "Attack_Slam", BIPED_FPS)
    prev_wl = {}
    set_biped_guard_pose(arm_obj, lookup, scale=scale, heavy=True, cape=True)
    key_resolved_bones(arm_obj, lookup, 1, prev_wl)
    for f, h_rx, dy_m, dz_m, sp_rx, ar_rx, fr_rx, hd_rx, cp_rx in [
        (5,  12.0,  0.03, -0.14,  8.0,   14.0, -34.0, -4.0,  4.0),
        (12,-10.0,  0.06,  0.02, -7.0, -120.0, -14.0,-10.0, 10.0),
        (15,-10.0,  0.06,  0.05, -9.0, -126.0, -14.0,-12.0, 14.0),
        (18, 10.0, -0.12, -0.08, 12.0,  -72.0,  -4.0,  0.0, 26.0),
        (20, 11.0, -0.12, -0.11, 12.0,  -54.0, -10.0, 10.0, 28.0),
        (22,  9.0, -0.11, -0.10, 10.0,  -58.0, -12.0,  8.0, 24.0),
        (28,  8.0, -0.05, -0.07,  7.0,  -14.0, -18.0,  2.0, 14.0),
    ]:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=h_rx, loc=(0.0, dy_m * scale, dz_m * scale))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=sp_rx)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=sp_rx)
        pose_bone(arm_obj, lookup, "Head", rx_deg=hd_rx)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=ar_rx, ry_deg=-8.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=fr_rx)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=(24.0 if 18 <= f <= 22 else -40.0), ry_deg=-20.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-28.0)
        pose_bone(arm_obj, lookup, "Cape", rx_deg=cp_rx)
        pose_legs_ik_scaled(
            arm_obj, lookup, scale=scale,
            l_loc=(0.04, (-0.22 if 18 <= f <= 22 else -0.15), (0.04 if f in (12, 15) else 0.0)), l_rx=(-12.0 if f in (12, 15) else 0.0),
            r_loc=(-0.04, (0.20 if 18 <= f <= 22 else 0.14), (0.02 if 18 <= f <= 22 else 0.0)), r_rx=(18.0 if 18 <= f <= 22 else 0.0),
        )
        key_resolved_bones(arm_obj, lookup, f, prev_wl)
    set_biped_guard_pose(arm_obj, lookup, scale=scale, heavy=True, cape=True)
    key_resolved_bones(arm_obj, lookup, 34, prev_wl)
    apply_attack_curve_shaping(act_l, arm_obj, antic_end=15, impact_peak=20, follow_end=22)
    finalize_action_and_nla(arm_obj, act_l, "Attack_Slam", 1, 34, push_nla=True)

    anim_standard_hit(arm_obj, lookup, 10, cape=True)
    anim_standard_death(arm_obj, lookup, 36, heavy=True, cape=True, hips_z=1.18)
    return arm_obj, mesh_obj


# =============================================================================
# 7. BOSS_DREADLORD (25 huesos con Wing_L/Wing_R, H=3.10m, Alabarda en Hand.R)
# =============================================================================

def process_sculpted_dreadlord(filepath):
    mesh_obj = prepare_sculpted_enemy(filepath, "Dreadlord_Mesh", 3.10, center_mode="dreadlord", metallic=0.24, roughness=0.54)
    joints = _make_joints(
        mesh_obj,
        hips_z=1.26, spine_z=1.54, chest_z=1.90, neck_z=2.26, head_z=(2.36, 3.10),
        arm_l=[
            Vector((0.16, 0.02, 2.04)),
            Vector((0.52, 0.02, 2.02)),
            Vector((0.72, 0.02, 1.56)),
            Vector((0.78, -0.06, 1.18)),
            Vector((0.78, -0.18, 1.08)),
        ],
        legs=(0.25, 0.25, 0.0, -0.13, -0.24, 0.14),
        leg_x=0.26, knee_z=0.74,
    )
    arm_obj = _bind_and_prepare(
        mesh_obj, joints,
        extra_bones=[
            {"name": "Wing_L", "head": (0.36, 0.24, 2.08),  "tail": (2.05, 0.48, 2.55),  "parent": "Chest", "deform": True, "roll_ref": (0.0, 0.0, 1.0)},
            {"name": "Wing_R", "head": (-0.36, 0.24, 2.08), "tail": (-2.05, 0.48, 2.55), "parent": "Chest", "deform": True, "roll_ref": (0.0, 0.0, 1.0)},
        ],
        weapon_spec=((-0.78, -0.22, 1.08), (-0.78, -0.88, 1.08)),
    )

    halberd_p0 = Vector((-0.75, -1.85, 0.90))
    halberd_p1 = Vector((-0.75,  2.15, 1.06))

    def _dread_special(co):
        # Eje continuo de alabarda (de punta delantera a regatón trasero) + hoja delantera completa -> Hand.R
        if _dist_point_to_seg(co, halberd_p0, halberd_p1) < 0.145 and -0.92 <= co.x <= -0.58 and co.z < 1.38:
            return {"Hand.R": 1.0}
        if (-0.92 <= co.x <= -0.52 and co.y < -0.22 and co.z < 1.50) or (-1.80 <= co.x <= -0.55 and co.y > 0.78 and co.z < 1.38):
            return {"Hand.R": 1.0}
        # Alas demoníacas L/R detrás del hueco de aire y=[0.32..0.44] (evita atrapar el dorso de brazo en y<=0.34!)
        wing_y_cut = 0.38 if co.z < 1.88 else (0.28 if abs(co.x) < 0.56 else 0.38)
        if abs(co.x) > 0.86 or (abs(co.x) > 0.54 and co.z >= 2.25) or (abs(co.x) > 0.36 and co.y > wing_y_cut and 1.12 <= co.z <= 3.15):
            wname = "Wing_L" if co.x >= 0.0 else "Wing_R"
            if abs(co.x) < 0.56:
                t = max(0.0, min(1.0, (abs(co.x) - 0.36) / 0.20))
                return {wname: t, "Chest": 1.0 - t}
            return {wname: 1.0}
        # Escarcelas frontales cintura (transición suave hasta z=0.80 para evitar corte duro)
        if 0.80 <= co.z <= 1.28 and abs(co.x) < 0.24 and co.y < -0.08:
            t_leg = max(0.0, min(0.55, (1.24 - co.z) / 0.44 * 0.55))
            return {"Hips": 1.0 - t_leg, "UpperLeg.L": t_leg * 0.5, "UpperLeg.R": t_leg * 0.5}
        return None

    repaired = guard_sculpted_biped_weights(mesh_obj, arm_obj, {
        "neck_z": 2.26, "head_z": 2.36, "head_max_x": 0.54,
        "hip_cut_z": 1.28, "knee_z": 0.74, "foot_z": 0.19, "ank_blend_z": 0.13,
        "ball_y": -0.12, "foot_max_y": 0.28, "leg_x_lim": 0.46, "arm_x_lim": 0.54, "arm_z_min": 0.98, "arm_z_max": 2.15, "arm_elb_z": 1.56,
        "wing_names": ("Wing_L", "Wing_R"), "special_fn": _dread_special,
    })
    print(f"[OK] BossDreadlord esculpido rig (repaired_zero={repaired})")

    lookup = build_bone_lookup(arm_obj, BONE_MAP)
    scale = measure_rig_scale(arm_obj, lookup)
    anim_standard_idle(arm_obj, lookup, 48, heavy=True, wings=True, breath_z=0.055)
    generate_walk_action(arm_obj, lookup, "Walk", heavy=True, wings=True, sword_guard_arm=True)
    generate_run_action(arm_obj, lookup, "Run", heavy=True, wings=True, sword_guard_arm=True)
    generate_sword_attack_action(arm_obj, lookup, "Sword_Attack", heavy=True, wings=True)

    # Attack_Halberd (1-28 @ 30 FPS)
    act_h = begin_clean_action(arm_obj, "Attack_Halberd", BIPED_FPS)
    prev_dh = {}
    set_biped_guard_pose(arm_obj, lookup, scale=scale, heavy=True, wings=True)
    key_resolved_bones(arm_obj, lookup, 1, prev_dh)
    for f, h_rx, h_rz, loc, sp_rx, sp_rz, ar_rx, ar_ry, ar_rz, hr_rx, w_rx, w_ry, w_rz in [
        (4,   8.0, -10.0, (-0.03, 0.04, -0.11),  6.0,  -8.0,  -62.0, -18.0,  -8.0,   0.0,  -6.0,  -6.0,  14.0),
        (10, -8.0, -16.0, (-0.06, 0.08, -0.07), -8.0, -12.0, -112.0, -28.0, -10.0,  14.0,  -8.0,  -8.0,  18.0),
        (14, 14.0,  14.0, ( 0.05,-0.14, -0.11), 12.0,  12.0,  -72.0, -14.0,  10.0, -16.0,  -4.0,  -4.0,  12.0),
        (16, 14.0,  18.0, ( 0.05,-0.14, -0.11), 12.0,  14.0,  -56.0, -24.0,  16.0, -22.0,  -4.0,  -4.0,  12.0),
        (21,  8.0,   8.0, ( 0.02,-0.06, -0.07),  6.0,   6.0,  -22.0,  -4.0,  10.0,  -4.0,  -2.0,  -6.0,   8.0),
    ]:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=h_rx, rz_deg=h_rz, loc=(loc[0] * scale, loc[1] * scale, loc[2] * scale))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=sp_rx, rz_deg=sp_rz)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=sp_rx * 1.15, rz_deg=sp_rz * 1.15)
        pose_bone(arm_obj, lookup, "Neck", rx_deg=-4.0, rz_deg=-sp_rz)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-8.0, rz_deg=-sp_rz * 1.6)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=ar_rx, ry_deg=ar_ry, rz_deg=ar_rz)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-14.0, rz_deg=(14.0 if f in (14, 16) else 0.0))
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=hr_rx, rz_deg=(16.0 if f in (14, 16) else 0.0))
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=(20.0 if f in (14, 16) else -24.0), ry_deg=-26.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-26.0)
        pose_bone(arm_obj, lookup, "Wing_L", rx_deg=w_rx, ry_deg=w_ry, rz_deg=w_rz)
        pose_bone(arm_obj, lookup, "Wing_R", rx_deg=w_rx, ry_deg=-w_ry, rz_deg=-w_rz)
        pose_legs_ik_scaled(
            arm_obj, lookup, scale=scale,
            l_loc=(0.03, (-0.22 if f in (14, 16) else -0.15), 0.0), l_rx=(-10.0 if f == 10 else 0.0),
            r_loc=(-0.03, (0.18 if f in (14, 16) else 0.14), (0.02 if f in (14, 16) else 0.0)), r_rx=(18.0 if f in (14, 16) else 0.0),
        )
        key_resolved_bones(arm_obj, lookup, f, prev_dh)
    set_biped_guard_pose(arm_obj, lookup, scale=scale, heavy=True, wings=True)
    key_resolved_bones(arm_obj, lookup, 28, prev_dh)
    apply_attack_curve_shaping(act_h, arm_obj, antic_end=10, impact_peak=14, follow_end=16)
    finalize_action_and_nla(arm_obj, act_h, "Attack_Halberd", 1, 28, push_nla=True)

    # Attack_Roar (1-32 @ 30 FPS)
    act_r = begin_clean_action(arm_obj, "Attack_Roar", BIPED_FPS)
    prev_dr = {}
    set_biped_guard_pose(arm_obj, lookup, scale=scale, heavy=True, wings=True)
    key_resolved_bones(arm_obj, lookup, 1, prev_dr)

    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=12.0, loc=(0.0, 0.02 * scale, -0.16 * scale))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=10.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=12.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=16.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-34.0, ry_deg=-14.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-42.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-34.0, ry_deg=14.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-44.0)
    pose_bone(arm_obj, lookup, "Wing_L", ry_deg=22.0, rz_deg=-24.0)
    pose_bone(arm_obj, lookup, "Wing_R", ry_deg=-22.0, rz_deg=24.0)
    pose_legs_ik_scaled(arm_obj, lookup, scale=scale, l_loc=(0.04, -0.12, 0.0), r_loc=(-0.04, 0.12, 0.0))
    key_resolved_bones(arm_obj, lookup, 6, prev_dr)

    for f, shake, wing_lift, dz in [(11, -3.0, -38.0, 0.02 * scale), (14, 5.0, -32.0, 0.0), (17, -5.0, -40.0, 0.02 * scale), (20, 4.0, -33.0, 0.0), (23, -2.0, -36.0, 0.01 * scale)]:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=-10.0, loc=(0.0, 0.04 * scale, dz))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=-10.0, ry_deg=shake * 0.4, rz_deg=shake * 0.5)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=-12.0, ry_deg=shake * 0.4, rz_deg=shake * 0.5)
        pose_bone(arm_obj, lookup, "Neck", rx_deg=-10.0, rz_deg=-shake * 0.6)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-14.0, rz_deg=-shake * 0.6)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-64.0, ry_deg=-38.0, rz_deg=-18.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=14.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-64.0, ry_deg=38.0, rz_deg=18.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-24.0)
        pose_bone(arm_obj, lookup, "Wing_L", rx_deg=28.0, ry_deg=wing_lift, rz_deg=18.0, scale=(1.08, 1.08, 1.08))
        pose_bone(arm_obj, lookup, "Wing_R", rx_deg=28.0, ry_deg=-wing_lift, rz_deg=-18.0, scale=(1.08, 1.08, 1.08))
        pose_legs_ik_scaled(arm_obj, lookup, scale=scale, l_loc=(0.05, -0.14, 0.0), r_loc=(-0.05, 0.14, 0.0))
        key_resolved_bones(arm_obj, lookup, f, prev_dr)

    set_biped_guard_pose(arm_obj, lookup, scale=scale, heavy=True, wings=True)
    key_resolved_bones(arm_obj, lookup, 32, prev_dr)
    apply_bezier_curves(act_r, arm_obj, cyclic=False)
    finalize_action_and_nla(arm_obj, act_r, "Attack_Roar", 1, 32, push_nla=True)

    anim_standard_hit(arm_obj, lookup, 10, wings=True)
    anim_standard_death(arm_obj, lookup, 40, heavy=True, wings=True, hips_z=1.26)
    return arm_obj, mesh_obj


SCULPTED_PROCESSORS = {
    "enemy_skeleton":    process_sculpted_skeleton,
    "enemy_archer":      process_sculpted_archer,
    "enemy_necromancer": process_sculpted_necromancer,
    "enemy_brute":       process_sculpted_brute,
    "enemy_wraith":      process_sculpted_wraith,
    "boss_warden":       process_sculpted_warden,
    "boss_dreadlord":    process_sculpted_dreadlord,
}


def main():
    print("=== animate_sculpted_enemies.py START ===")
    raw_dir = os.path.join(PROJECT_ROOT, "blender", "raw_glb", "characters")
    out_dir = os.path.join(PROJECT_ROOT, "assets", "models", "characters")
    preview_dir = os.environ.get("SCULPTED_ENEMY_PREVIEW_DIR", "")

    for name, fn in SCULPTED_PROCESSORS.items():
        src_path = os.path.join(raw_dir, f"{name}.glb")
        if not os.path.exists(src_path):
            print(f"[SKIP] Missing {src_path}")
            continue
        arm_obj, mesh_obj = fn(src_path)
        out_path = os.path.join(out_dir, f"{name}_anim.glb")
        export_animated_glb(arm_obj, mesh_obj, out_path, def_bones_only=True)
        tracks = [t.name for t in arm_obj.animation_data.nla_tracks]
        print(f"[EXPORTED] {name}_anim.glb | bones={len(arm_obj.data.bones)} | nla={tracks}")

        if preview_dir:
            _render_character_poses(arm_obj, mesh_obj, name, preview_dir)

    print("=== animate_sculpted_enemies.py COMPLETE ===")


def _render_character_poses(arm_obj, mesh_obj, name, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    sc = bpy.context.scene
    world = bpy.data.worlds.new("PrevW")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.14, 0.15, 0.18, 1.0)
        bg.inputs[1].default_value = 1.1

    pts = [mesh_obj.matrix_world @ v.co for v in mesh_obj.data.vertices]
    h = max(p.z for p in pts) - min(p.z for p in pts)
    center = Vector((0.0, 0.0, 0.52 * h))
    dist = max(h * 1.85, max(max(p.x for p in pts) - min(p.x for p in pts), h) * 1.25)

    for lname, loc, eng in [
        ("Key", (-dist * 0.7, -dist * 0.9, center.z + dist * 0.7), 180.0 * h * h),
        ("Fill", (dist * 0.8, -dist * 0.7, center.z + dist * 0.4), 95.0 * h * h),
        ("Rim", (0.2, dist * 0.9, center.z + dist * 0.8), 140.0 * h * h),
    ]:
        ld = bpy.data.lights.new(lname, type='AREA')
        ld.energy = eng
        ld.size = h * 1.2
        lo = bpy.data.objects.new(lname, ld)
        lo.location = Vector(loc)
        lo.rotation_euler = (center - lo.location).to_track_quat('-Z', 'Y').to_euler()
        sc.collection.objects.link(lo)

    sc.render.engine = 'BLENDER_EEVEE'
    sc.render.resolution_x = 512
    sc.render.resolution_y = 512
    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 42.0
    cam_o = bpy.data.objects.new("Cam", cam_d)
    cam_o.location = Vector((-dist * 0.45, -dist * 1.15, center.z + dist * 0.22))
    cam_o.rotation_euler = (center - cam_o.location).to_track_quat('-Z', 'Y').to_euler()
    sc.collection.objects.link(cam_o)
    sc.camera = cam_o

    atk_track = {
        "enemy_skeleton": "Attack_Sword",
        "enemy_archer": "Attack_Bow",
        "enemy_necromancer": "Attack_Cast",
        "enemy_brute": "Attack_Smash",
        "enemy_wraith": "Attack_Scythe",
        "boss_warden": "Attack_Slash",
        "boss_dreadlord": "Attack_Halberd",
    }[name]
    atk_fr = {"enemy_archer": 15, "enemy_necromancer": 12, "enemy_brute": 15}.get(name, 14)

    ad = arm_obj.animation_data
    ad.use_nla = True
    for tag, tr_name, fr in [("idle", "Idle", 10), ("walk", "Walk", 8), ("atk", atk_track, atk_fr)]:
        for tr in ad.nla_tracks:
            tr.mute = (tr.name != tr_name)
        sc.frame_set(fr)
        bpy.context.view_layer.update()
        sc.render.filepath = os.path.join(out_dir, f"{name}_{tag}.png")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
