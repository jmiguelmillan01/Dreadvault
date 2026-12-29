"""
animate_mazmorras_enemies.py — Auto-rigging anatómico & 30 FPS NLA Animator para los 18 Enemigos y Jefes de las 5 Mazmorras.

Procesa desde `blender/raw_glb/characters/` hacia `assets/models/characters/<nombre>_anim.glb`:
  Acto 1 (Cripta):   enemy_crypt_hound (cuadrúpedo 19h), enemy_iron_halberdier, enemy_jailer_acolyte
  Acto 2 (Osario):   enemy_plague_zombie, enemy_blight_spitter, enemy_plague_priest, boss_ossuary_lord
  Acto 3 (Claustro): enemy_ember_knight, enemy_pyre_acolyte, enemy_cinder_golem, boss_ash_warden
  Acto 4 (Abismo):   enemy_blood_cultist, enemy_crimson_vampire, enemy_flesh_abomination, boss_crimson_executioner
  Acto 5 (Trono):    enemy_void_sentinel, enemy_abyss_mage, enemy_shadow_stalker (15h flotante)
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

from animate_expansion import PROJECT_ROOT, export_animated_glb
from animate_sculpted_enemies import (
    _bind_and_prepare,
    _make_joints,
    _make_keyed_timeline,
    bind_standard_armature,
    guard_sculpted_biped_weights,
    prepare_sculpted_enemy,
)
from auto_rig_character import (
    _repair_zero_weights_and_clamp as auto_rig_repair_weights,
    _symmetric_band_half_width,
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


# =============================================================================
# 1. MEDICIÓN ANATÓMICA AUTOMÁTICA SOBRE MALLA ESPONJA / ARMADURA (-Y FRONT)
# =============================================================================

def _avg_pt(pts, fallback):
    if not pts:
        return Vector(fallback)
    acc = Vector((0.0, 0.0, 0.0))
    for p in pts:
        acc += p
    return acc / float(len(pts))


def _measure_biped_spec(mesh_obj, target_h, z_base=0.0, heavy=False, robe_safe=False, has_legs=True, weapon_kind="sword"):
    """Mide hombros, brazo izquierdo libre (+X), caderas y pies para ubicar huesos sin deformación."""
    verts = [v.co.copy() for v in mesh_obj.data.vertices]
    H = target_h
    sc = H / 1.85

    hips_r = 0.46 if heavy else 0.47
    hips_z = z_base + hips_r * H
    spine_z = z_base + 0.56 * H
    chest_z = z_base + 0.68 * H
    neck_z = z_base + 0.785 * H
    head_z = (z_base + 0.835 * H, z_base + H)

    # Semiancho simétrico de pecho/cintura ignorando el arma derecha (-X) y las capas (+Y)
    front_core = [v for v in verts if v.y < 0.24 * sc]
    torso_hw = _symmetric_band_half_width(
        front_core, z_base + 0.58 * H, z_base + 0.76 * H,
        0.34 * sc if heavy else 0.24 * sc,
        0.18 * sc if heavy else 0.13 * sc,
    ) or (0.24 * sc if heavy else 0.17 * sc)

    hip_hw = _symmetric_band_half_width(
        front_core, z_base + 0.38 * H, z_base + 0.52 * H,
        0.26 * sc if heavy else 0.22 * sc,
        0.12 * sc,
    ) or (0.18 * sc if heavy else 0.14 * sc)

    # Brazo izquierdo (+X, siempre libre de arma y cape atrás: restringir y <= 0.15*sc)
    sh_z = z_base + (0.715 if heavy else 0.73) * H
    arm_l_verts = [
        v for v in verts
        if v.x > torso_hw * 1.02 and (z_base + 0.33 * H) <= v.z <= (z_base + 0.79 * H) and -0.22 * sc <= v.y <= 0.15 * sc
    ]
    if len(arm_l_verts) >= 12:
        sh_pts = [v for v in arm_l_verts if z_base + 0.65 * H <= v.z <= z_base + 0.78 * H and v.x <= torso_hw * 1.65]
        sh_tip = _avg_pt(sh_pts, (torso_hw * 1.15, 0.0, sh_z))
        sh_tip.x = max(torso_hw * 1.02, min(torso_hw * 1.45, sh_tip.x))
        sh_tip.z = max(z_base + 0.66 * H, min(z_base + 0.76 * H, sh_tip.z))

        outer_pts = sorted(arm_l_verts, key=lambda p: p.x, reverse=True)
        hand_band = [p for p in arm_l_verts if p.z <= z_base + 0.49 * H]
        if hand_band:
            hand_tip = sorted(hand_band, key=lambda p: p.z)[0]
            wrist_pts = [p for p in hand_band if hand_tip.z + 0.03 * sc <= p.z <= hand_tip.z + 0.12 * sc]
            wrist = _avg_pt(wrist_pts, (sh_tip.x + 0.18 * sc, -0.05 * sc, z_base + 0.45 * H))
        else:
            wrist = Vector((outer_pts[0].x * 0.90, -0.05 * sc, z_base + 0.46 * H))
            hand_tip = Vector((outer_pts[0].x * 0.96, -0.10 * sc, z_base + 0.41 * H))

        mid_z = 0.5 * (sh_tip.z + wrist.z)
        elb_pts = [p for p in arm_l_verts if abs(p.z - mid_z) <= 0.07 * H]
        elbow = _avg_pt(elb_pts, (0.5 * (sh_tip.x + wrist.x) + 0.02 * sc, 0.03 * sc, mid_z))
        elbow.x = max(sh_tip.x + 0.04 * sc, elbow.x)
        wrist.x = max(elbow.x * 0.92, wrist.x)
        hand_end = Vector((
            max(wrist.x + 0.02 * sc, min(wrist.x + 0.10 * sc, hand_tip.x)),
            wrist.y - 0.06 * sc,
            min(wrist.z - 0.04 * sc, max(wrist.z - 0.11 * sc, hand_tip.z)),
        ))
    else:
        sh_tip = Vector((0.26 * sc, 0.0, sh_z))
        elbow = Vector((0.40 * sc, 0.03 * sc, z_base + 0.59 * H))
        wrist = Vector((0.48 * sc, -0.06 * sc, z_base + 0.47 * H))
        hand_end = Vector((0.50 * sc, -0.13 * sc, z_base + 0.42 * H))

    arm_l = [
        Vector((torso_hw * 0.52, 0.0, sh_z + 0.02 * sc)),
        sh_tip,
        elbow,
        wrist,
        hand_end,
    ]
    arm_r = [Vector((-p.x, p.y, p.z)) for p in arm_l]

    # Medición real de pies + ancho simétrico inferior de túnica/falda desde el lado libre (+X)
    legs_tuple = None
    leg_x = (0.20 if heavy else 0.15) * sc
    knee_z = z_base + 0.255 * H
    toe_front_y = -0.18 * sc
    boot_outer_x = leg_x + 0.12 * sc
    low_skirt_x = 0.42 * sc
    low_l = [v for v in verts if v.z < wrist.z - 0.10 * sc and v.y < 0.14 * sc and v.x > 0.01 * sc]
    if low_l:
        low_l_sorted = sorted(v.x for v in low_l)
        low_skirt_x = max(0.28 * sc, low_l_sorted[int(len(low_l_sorted) * 0.96)])
    if has_legs:
        foot_band = [v for v in verts if v.z <= z_base + 0.09 * H and v.y < 0.22 * sc]
        fl = [v for v in foot_band if v.x > 0.02 * sc]
        fr = [v for v in foot_band if v.x < -0.02 * sc]
        if fl and fr:
            fx_l = sorted(v.x for v in fl)[len(fl) // 2]
            fx_r = sorted(-v.x for v in fr)[len(fr) // 2]
            leg_x = max(0.11 * sc, min(0.26 * sc, 0.5 * (fx_l + fx_r)))
            boot_outer_x = max(leg_x + 0.10 * sc, sorted(v.x for v in fl)[min(len(fl) - 1, int(len(fl) * 0.95))])
            front_ys = sorted(v.y for v in foot_band)
            toe_front_y = max(-0.28 * sc, min(-0.11 * sc, front_ys[max(0, int(len(front_ys) * 0.05))]))
        ank_z = max(0.085, 0.06 * H)
        ball_y = toe_front_y * 0.62
        legs_tuple = (leg_x * 0.85, leg_x, -0.015 * sc, ball_y, toe_front_y, ank_z)

    return {
        "H": H,
        "sc": sc,
        "z_base": z_base,
        "hips_z": hips_z,
        "spine_z": spine_z,
        "chest_z": chest_z,
        "neck_z": neck_z,
        "head_z": head_z,
        "arm_l": arm_l,
        "arm_r": arm_r,
        "legs": legs_tuple,
        "leg_x": leg_x,
        "boot_outer_x": boot_outer_x,
        "low_skirt_x": low_skirt_x,
        "hip_hw": hip_hw,
        "torso_hw": torso_hw,
        "knee_z": knee_z,
        "wrist_r": arm_r[3],
        "sh_r": arm_r[1],
        "toe_y": toe_front_y,
    }


def _smooth_seam_weights(mesh_obj, arm_obj, iterations=6, seam_thresh=0.22):
    """Suaviza transiciones abruptas de pesos a lo largo de aristas reales para evitar triángulos estirados."""
    bpy.ops.object.mode_set(mode='OBJECT')
    n_verts = len(mesh_obj.data.vertices)
    if n_verts == 0:
        return 0

    vg_by_idx = {vg.index: vg.name for vg in mesh_obj.vertex_groups}
    neighbors = [[] for _ in range(n_verts)]
    for e in mesh_obj.data.edges:
        a, b = e.vertices[0], e.vertices[1]
        neighbors[a].append(b)
        neighbors[b].append(a)

    weights = []
    for v in mesh_obj.data.vertices:
        wd = {}
        tot = 0.0
        for g in v.groups:
            if g.weight > 1e-4:
                bname = vg_by_idx.get(g.group)
                if bname and bname in arm_obj.data.bones:
                    wd[bname] = g.weight
                    tot += g.weight
        if tot > 1e-5:
            for k in wd:
                wd[k] /= tot
        weights.append(wd)

    def _l1_diff(w1, w2):
        keys = set(w1.keys()) | set(w2.keys())
        return sum(abs(w1.get(k, 0.0) - w2.get(k, 0.0)) for k in keys) * 0.5

    smoothed_count = 0
    for it in range(iterations):
        nxt = [None] * n_verts
        changed_here = 0
        for vi in range(n_verts):
            nbs = neighbors[vi]
            if not nbs:
                continue
            wi = weights[vi]
            # No suavizar la planta de los pies para preservar pisado firme en Suelo Z=0
            if wi.get("Foot.L", 0.0) + wi.get("Toe.L", 0.0) + wi.get("Foot.R", 0.0) + wi.get("Toe.R", 0.0) > 0.85:
                continue
            max_d = 0.0
            for nb in nbs:
                d = _l1_diff(wi, weights[nb])
                if d > max_d:
                    max_d = d
            if max_d < seam_thresh:
                continue
            acc = {k: v * 0.52 for k, v in wi.items()}
            inv_n = 0.48 / float(len(nbs))
            for nb in nbs:
                for bk, bv in weights[nb].items():
                    acc[bk] = acc.get(bk, 0.0) + bv * inv_n
            # Top-4 huesos por vértice (compatible glTF SKIN JOINTS_0)
            top4 = sorted(acc.items(), key=lambda x: x[1], reverse=True)[:4]
            s = sum(val for _, val in top4)
            if s > 1e-5:
                nxt[vi] = {k: val / s for k, val in top4 if val / s >= 0.015}
                s2 = sum(nxt[vi].values())
                for k in nxt[vi]:
                    nxt[vi][k] /= s2
                changed_here += 1
        for vi, nw in enumerate(nxt):
            if nw is not None:
                weights[vi] = nw
        if it == 0:
            smoothed_count = changed_here

    if smoothed_count > 0:
        for vg in mesh_obj.vertex_groups:
            vg.remove(range(n_verts))
        vg_map = {vg.name: vg for vg in mesh_obj.vertex_groups}
        for vi, wd in enumerate(weights):
            for bname, val in wd.items():
                vg = vg_map.get(bname)
                if vg is None:
                    vg = mesh_obj.vertex_groups.new(name=bname)
                    vg_map[bname] = vg
                vg.add([vi], val, 'REPLACE')
    return smoothed_count


def _build_adaptive_special_fn(spec, name_key="", robe_safe=False, has_cape=False, has_legs=True, weapon_kind="sword"):
    sc = spec["sc"]
    H = spec["H"]
    sh_r = spec["sh_r"]
    wr_r = spec["wrist_r"]
    arm_x_lim = max(0.24 * sc, abs(sh_r.x) + 0.03 * sc)
    leg_x_lim = max(spec["leg_x"] + 0.14 * sc, spec["hip_hw"] + 0.08 * sc)
    boot_x = spec["boot_outer_x"]
    skirt_x = max(leg_x_lim, spec["low_skirt_x"] + 0.04 * sc)
    hips_z = spec["hips_z"]
    chest_z = spec["chest_z"]
    z_base = spec["z_base"]
    cape_half_x = max(0.26 * sc, min(abs(sh_r.x) * 0.92, spec["torso_hw"] * 1.18))

    def _special(co, _vi=0):
        # A) Arma rígida por categoría anatómica segura (nunca invade pies, escarcelas ni capas traseras)
        if weapon_kind == "staff":
            in_upper = co.x < -(abs(wr_r.x) - 0.10 * sc) and co.z > sh_r.z + 0.04 * sc and co.y < 0.14 * sc
            if in_upper:
                return {"Hand.R": 1.0}
            if name_key == "enemy_pyre_acolyte":
                # Cetro diagonal alto en mano derecha (por encima de z=0.68 y fuera del torso)
                if co.x < -(abs(sh_r.x) + 0.04 * sc) and (co.y < -0.08 * sc or co.z > sh_r.z - 0.04 * sc) and co.z > 0.66:
                    return {"Hand.R": 1.0}
            elif name_key == "enemy_plague_priest":
                # Báculo diagonal de Plague Priest desde base z=0 hasta orbe z=1.95 sin cortar por x=-0.34
                t_st = max(0.0, min(1.0, co.z / max(0.1, H)))
                sx_c = -0.36 - 0.35 * t_st
                sy_c = -0.08 - 0.11 * t_st
                if co.y < 0.04 * sc and co.x < -0.25 * sc and math.hypot(co.x - sx_c, co.y - sy_c) < 0.145 * sc:
                    return {"Hand.R": 1.0}
            elif name_key == "enemy_abyss_mage":
                # Báculo frontal derecho de Abyss Mage completo hasta Z=0 (x < -0.39, y < -0.08)
                if co.y < -0.08 * sc and co.x < -0.39 * sc and co.z >= -0.05:
                    return {"Hand.R": 1.0}

        elif weapon_kind == "halberd":
            if co.x < -(arm_x_lim + 0.02 * sc) and co.y < 0.12 * sc and (co.z > sh_r.z + 0.04 * sc or co.z < wr_r.z - 0.08 * sc or co.y < wr_r.y - 0.10 * sc):
                return {"Hand.R": 1.0}

        elif weapon_kind == "spear":
            if co.y < -0.14 * sc and co.x < -(arm_x_lim - 0.04 * sc) and co.z >= 0.40:
                return {"Hand.R": 1.0}
            if co.y > 0.10 * sc and co.x < -(arm_x_lim - 0.10 * sc) and co.z >= sh_r.z - 0.04 * sc:
                return {"Hand.R": 1.0}

        elif weapon_kind == "greataxe":
            if name_key == "enemy_flesh_abomination":
                # Hacha derecha (incluyendo reverso de muñeca hasta X<-0.72, Y<0.32) + colgante izq separados del delantal
                if co.z >= 0.34 and co.y < 0.32 and (co.x < -0.72 or (co.x < -0.60 and co.y < -0.14)):
                    return {"Hand.R": 1.0}
                if co.z >= 0.42 and co.y < 0.18 * sc and co.x > 0.66:
                    return {"Hand.L": 1.0}
            elif name_key == "boss_ash_warden":
                # Espadón completo hasta la punta baja Z=0 sin invadir capa (y<0.06) ni escarcelas (x<-0.84)
                if co.y < 0.06 * sc and (co.x < -0.84 or (co.x < -0.64 and co.y < -0.20)):
                    return {"Hand.R": 1.0}
            elif name_key == "boss_crimson_executioner":
                # Asta baja exactamente en hueco X=-0.60 frente a bota; asta media delante del faldón (y<-0.20 o x<-0.71)
                if co.z <= 0.38 and co.y < -0.06 and co.x < -0.60:
                    return {"Hand.R": 1.0}
                if 0.38 < co.z <= sh_r.z + 0.06 and ((co.x < -0.71 and co.y < 0.05) or (co.x < -0.60 and co.y < -0.20)):
                    return {"Hand.R": 1.0}
                if co.z > sh_r.z + 0.06 * sc and co.x < -0.64 and co.y < 0.14 * sc:
                    return {"Hand.R": 1.0}
            else:
                # boss_ossuary_lord: hacha ósea y pomo trasero/inferior delante de capa trasera
                if co.y < 0.10 * sc and co.x < -0.66 and co.z >= 0.30:
                    return {"Hand.R": 1.0}
                if 0.62 <= co.z <= 1.25 and co.x < -0.60 and co.y < 0.24:
                    return {"Hand.R": 1.0}

        elif weapon_kind == "scythe":
            # Acechador sombrío: guadaña frontal/lateral incluyendo punta en x=-0.50, y=-0.09, z=0.31
            if co.y < -0.02 * sc and co.x < -0.47 * sc and co.z >= 0.24:
                return {"Hand.R": 1.0}
            if co.y < -0.16 * sc and co.x < -0.24 * sc and 0.24 <= co.z <= sh_r.z:
                return {"Hand.R": 1.0}

        elif weapon_kind in ("sword", "dagger", "mace", "launcher"):
            if name_key == "enemy_crimson_vampire":
                if co.x < -0.46 * sc and co.y < 0.05 * sc and co.z >= 0.22:
                    return {"Hand.R": 1.0}
            elif co.x < -(arm_x_lim - 0.02 * sc) and co.y < -0.14 * sc and co.z >= 0.26 * H:
                return {"Hand.R": 1.0}
            elif co.x < -(abs(wr_r.x) + 0.05 * sc) and (co.z > sh_r.z + 0.04 * sc) and co.y < 0.14 * sc:
                return {"Hand.R": 1.0}

        # B) Mochila / tanque trasero del escupidor (evita estirón al apuntar ballesta)
        if name_key == "enemy_blight_spitter" and co.y > 0.16 * sc and co.z >= 0.44 * H:
            return {"Chest": 1.0}

        # C) Capas traseras estrictamente detrás del torso central (jamás muerde muñecas en y=0.14 ni flancos)
        if has_cape and co.y > 0.20 * sc and abs(co.x) < cape_half_x and co.z < (chest_z + 0.10 * H):
            top_c = chest_z + 0.06 * H
            if co.z >= top_c:
                return {"Chest": 1.0}
            if co.z >= chest_z - 0.08 * H:
                t = max(0.0, min(1.0, (top_c - co.z) / max(0.05, 0.14 * H)))
                return {"Chest": 1.0 - t, "Cape": t}
            return {"Cape": 1.0}

        # D) Manto / túnica amplia completa (protege cintura/falda y bloquea robo de Hand.L sobre el manto)
        if robe_safe:
            in_cloak_back = (not has_legs) and co.y > 0.10 * sc and co.z < (chest_z + 0.06 * H)
            skirt_top_z = z_base + (0.42 * H if has_legs else 0.42 * H)
            core_waist = (abs(co.x) < spec["torso_hw"] + 0.08 * sc and (z_base + 0.35 * H) <= co.z < chest_z)
            skirt_span_x = (0.72 * sc) if name_key == "enemy_abyss_mage" else max(skirt_x + 0.08 * sc, boot_x + 0.16 * sc)
            in_skirt = (co.z < skirt_top_z and abs(co.x) < skirt_span_x) or in_cloak_back or core_waist
            if in_skirt:
                if co.z < z_base + 0.28 * H:
                    return {"Hips": 1.0}
                if co.z >= hips_z:
                    t_sp = max(0.0, min(1.0, (co.z - hips_z) / max(0.05, chest_z - hips_z)))
                    return {"Hips": max(0.15, 0.65 * (1.0 - t_sp)), "Spine": min(0.85, 0.35 + 0.65 * t_sp)}
                t = max(0.0, min(1.0, (co.z - (z_base + 0.28 * H)) / max(0.05, hips_z - (z_base + 0.28 * H))))
                return {"Hips": 1.0 - 0.35 * t, "Spine": 0.35 * t}
        else:
            # Limpia faldones, bolsillos y escarcelas laterales debajo de cintura en armaduras
            if has_legs and co.z < hips_z - 0.02 * sc and co.z >= spec["knee_z"] * 0.72 and abs(co.x) < max(skirt_x, boot_x + 0.08 * sc) and co.y > -0.24 * sc:
                side = "L" if co.x >= 0.0 else "R"
                if abs(co.x) < leg_x_lim * 0.65:
                    t_leg = max(0.0, min(0.45, ((hips_z - co.z) / max(0.05, 0.24 * H)) * 0.45))
                    return {"Hips": 1.0 - t_leg, f"UpperLeg.{side}": t_leg}
                t_waist = max(0.0, min(0.75, (hips_z - co.z) / max(0.05, hips_z - spec["knee_z"] * 0.72)))
                return {"Hips": 1.0 - t_waist, f"UpperLeg.{side}": t_waist}

        return None

    return _special


# =============================================================================
# 2. GENERADORES DE ATAQUES ESPECÍFICOS BÍPEDOS
# =============================================================================

def _anim_polearm_thrust(arm_obj, lookup, clip_name="Attack_Halberd", heavy=False, cape=False):
    scale = measure_rig_scale(arm_obj, lookup)
    act = begin_clean_action(arm_obj, clip_name, BIPED_FPS)
    prev = {}
    set_biped_guard_pose(arm_obj, lookup, scale=scale, heavy=heavy, cape=cape)
    key_resolved_bones(arm_obj, lookup, 1, prev)

    frames = [
        (5,  -8.0, -14.0, (-0.03, 0.07, -0.08), -6.0, -12.0, -52.0, -18.0, -10.0, -34.0,  10.0,  6.0),
        (10, -10.0,-18.0, (-0.04, 0.10, -0.06), -8.0, -14.0, -48.0, -24.0, -12.0, -42.0,  14.0,  8.0),
        (14, 14.0,  18.0, ( 0.04,-0.16, -0.10), 12.0,  16.0, -88.0,   6.0,  14.0,  -4.0, -16.0, 22.0),
        (16, 14.0,  22.0, ( 0.05,-0.18, -0.11), 12.0,  18.0, -92.0,  10.0,  16.0,  -2.0, -18.0, 24.0),
        (22,  8.0,   8.0, ( 0.02,-0.06, -0.07),  6.0,   6.0, -38.0,   4.0,   8.0, -14.0,  -4.0, 14.0),
    ]
    for f, h_rx, h_rz, loc, sp_rx, sp_rz, ar_rx, ar_ry, ar_rz, fr_rx, hr_rx, cp_rx in frames:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=h_rx, rz_deg=h_rz, loc=(loc[0] * scale, loc[1] * scale, loc[2] * scale))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=sp_rx, rz_deg=sp_rz)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=sp_rx * 1.15, rz_deg=sp_rz * 1.15)
        pose_bone(arm_obj, lookup, "Neck", rx_deg=-4.0, rz_deg=-sp_rz)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-6.0, rz_deg=-sp_rz * 1.4)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=ar_rx, ry_deg=ar_ry, rz_deg=ar_rz)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=fr_rx)
        pose_bone(arm_obj, lookup, "Hand_R", rx_deg=hr_rx)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=(18.0 if f in (14, 16) else -32.0), ry_deg=-22.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-24.0)
        if cape and "Cape" in lookup:
            pose_bone(arm_obj, lookup, "Cape", rx_deg=cp_rx)
        pose_legs_ik_scaled(
            arm_obj, lookup, scale=scale,
            l_loc=(0.03, (-0.22 if f in (14, 16) else -0.14), 0.0), l_rx=(-8.0 if f == 10 else 0.0),
            r_loc=(-0.03, (0.18 if f in (14, 16) else 0.13), (0.02 if f in (14, 16) else 0.0)), r_rx=(16.0 if f in (14, 16) else 0.0),
        )
        key_resolved_bones(arm_obj, lookup, f, prev)
    set_biped_guard_pose(arm_obj, lookup, scale=scale, heavy=heavy, cape=cape)
    key_resolved_bones(arm_obj, lookup, 28, prev)
    apply_attack_curve_shaping(act, arm_obj, antic_end=10, impact_peak=14, follow_end=16)
    finalize_action_and_nla(arm_obj, act, clip_name, 1, 28, push_nla=True)


def _anim_cast_spell(arm_obj, lookup, robe_safe=True, cape=False):
    scale = measure_rig_scale(arm_obj, lookup)
    act = begin_clean_action(arm_obj, "Attack_Cast", BIPED_FPS)
    prev = {}
    set_biped_guard_pose(arm_obj, lookup, scale=scale, cape=cape)
    if robe_safe:
        pose_bone(arm_obj, lookup, "Hips", rx_deg=1.0, rz_deg=-6.0, loc=(0.0, 0.0, 0.015 * scale))
    key_resolved_bones(arm_obj, lookup, 1, prev)

    dz_base = 0.02 * scale if robe_safe else -0.05 * scale
    cast_poses = [
        (5,  -4.0,  -6.0,  -56.0,  10.0, -8.0, -24.0, -24.0,  6.0),
        (10, -7.0,  -9.0,  -78.0,  12.0, -10.0, -14.0, -38.0, 10.0),
        (14,  7.0,   9.0,  -54.0,  -6.0,   6.0, -12.0, -28.0, 16.0),
        (18,  4.0,   5.0,  -38.0,   4.0,   4.0, -18.0, -18.0, 12.0),
    ] if robe_safe else [
        (5,  -4.0,  -6.0,  -68.0,  10.0, -10.0, -28.0, -34.0,  6.0),
        (10, -8.0, -10.0, -112.0,  14.0, -12.0, -16.0, -68.0, 12.0),
        (14,  8.0,  10.0,  -72.0,  -8.0,   6.0, -12.0, -48.0, 22.0),
        (18,  5.0,   6.0,  -46.0,   4.0,   4.0, -18.0, -26.0, 16.0),
    ]
    for f, s_rx, c_rx, ar_rx, ar_ry, ar_rz, fr_rx, al_rx, cp_rx in cast_poses:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=(1.0 if robe_safe else s_rx * 0.5), rz_deg=(-6.0 if f < 14 else 6.0), loc=(0.0, 0.0, dz_base))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=s_rx)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=c_rx)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-c_rx * 0.8)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=ar_rx, ry_deg=ar_ry, rz_deg=ar_rz)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=fr_rx)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=al_rx, ry_deg=-18.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-24.0)
        if cape and "Cape" in lookup:
            pose_bone(arm_obj, lookup, "Cape", rx_deg=cp_rx)
        pose_legs_ik_scaled(arm_obj, lookup, scale=scale, l_loc=(0.02, -0.10, 0.0), r_loc=(-0.02, 0.10, 0.0))
        key_resolved_bones(arm_obj, lookup, f, prev)

    set_biped_guard_pose(arm_obj, lookup, scale=scale, cape=cape)
    if robe_safe:
        pose_bone(arm_obj, lookup, "Hips", rx_deg=1.0, rz_deg=-6.0, loc=(0.0, 0.0, 0.015 * scale))
    key_resolved_bones(arm_obj, lookup, 24, prev)
    apply_attack_curve_shaping(act, arm_obj, antic_end=10, impact_peak=14, follow_end=18)
    finalize_action_and_nla(arm_obj, act, "Attack_Cast", 1, 24, push_nla=True)


def _anim_heavy_smash(arm_obj, lookup, clip_name="Attack_Smash", end_f=30, heavy=True, cape=False):
    scale = measure_rig_scale(arm_obj, lookup)
    act = begin_clean_action(arm_obj, clip_name, BIPED_FPS)
    prev = {}
    set_biped_guard_pose(arm_obj, lookup, scale=scale, heavy=heavy, cape=cape)
    key_resolved_bones(arm_obj, lookup, 1, prev)

    frames = [
        (5,   8.0,  0.03, -0.12,   6.0,   10.0, -28.0, -4.0,  4.0),
        (12,-10.0,  0.06,  0.02,  -7.0, -118.0, -14.0,-10.0, 10.0),
        (15,-12.0,  0.06,  0.04,  -9.0, -124.0, -14.0,-12.0, 14.0),
        (18, 12.0, -0.12, -0.09,  12.0,  -68.0,  -6.0,  2.0, 26.0),
        (20, 12.0, -0.13, -0.11,  13.0,  -52.0, -10.0, 10.0, 28.0),
        (23,  8.0, -0.08, -0.08,   8.0,  -36.0, -14.0,  6.0, 20.0),
    ]
    for f, h_rx, dy_m, dz_m, sp_rx, ar_rx, fr_rx, hd_rx, cp_rx in frames:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=h_rx, rz_deg=(-10.0 if f <= 15 else 12.0), loc=(0.0, dy_m * scale, dz_m * scale))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=sp_rx)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=sp_rx * 1.1)
        pose_bone(arm_obj, lookup, "Head", rx_deg=hd_rx)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=ar_rx, ry_deg=-10.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=fr_rx)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=(24.0 if 18 <= f <= 20 else -38.0), ry_deg=-22.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-26.0)
        if cape and "Cape" in lookup:
            pose_bone(arm_obj, lookup, "Cape", rx_deg=cp_rx)
        pose_legs_ik_scaled(
            arm_obj, lookup, scale=scale,
            l_loc=(0.04, (-0.22 if 18 <= f <= 20 else -0.14), (0.03 if f in (12, 15) else 0.0)), l_rx=(-10.0 if f in (12, 15) else 0.0),
            r_loc=(-0.04, (0.19 if 18 <= f <= 20 else 0.14), (0.02 if 18 <= f <= 20 else 0.0)), r_rx=(16.0 if 18 <= f <= 20 else 0.0),
        )
        key_resolved_bones(arm_obj, lookup, f, prev)

    set_biped_guard_pose(arm_obj, lookup, scale=scale, heavy=heavy, cape=cape)
    key_resolved_bones(arm_obj, lookup, end_f, prev)
    apply_attack_curve_shaping(act, arm_obj, antic_end=15, impact_peak=18, follow_end=20)
    finalize_action_and_nla(arm_obj, act, clip_name, 1, end_f, push_nla=True)


def _anim_bow_draw(arm_obj, lookup):
    scale = measure_rig_scale(arm_obj, lookup)
    act = begin_clean_action(arm_obj, "Attack_Bow", BIPED_FPS)
    prev = {}
    set_biped_guard_pose(arm_obj, lookup, scale=scale, bow_hold=True, bow_side="R")
    key_resolved_bones(arm_obj, lookup, 1, prev)
    for f, h_rz, ar_rx, ar_ry, al_rx, al_ry, fr_l in [
        (5,  10.0, -58.0, -4.0, -52.0,   6.0, -50.0),
        (14, 15.0, -72.0, -6.0, -64.0,  26.0, -72.0),
        (18, 16.0, -74.0, -6.0, -66.0,  30.0, -76.0),
        (20, 10.0, -70.0, 10.0, -36.0, -58.0,  10.0),
        (23,  6.0, -46.0,  4.0, -24.0, -28.0, -14.0),
    ]:
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rz_deg=h_rz, loc=(0.0, 0.02 * scale, -0.07 * scale))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=(-5.0 if f == 20 else 3.0), rz_deg=h_rz * 0.6)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=(-6.0 if f == 20 else 3.0), rz_deg=h_rz * 0.75)
        pose_bone(arm_obj, lookup, "Head", rx_deg=(4.0 if f == 20 else -4.0), rz_deg=-h_rz * 0.8)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=ar_rx, ry_deg=ar_ry, rz_deg=(-22.0 if f == 20 else -8.0))
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-12.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=al_rx, ry_deg=al_ry, rz_deg=(16.0 if f == 20 else -30.0))
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=fr_l)
        pose_legs_ik_scaled(arm_obj, lookup, scale=scale, l_loc=(0.02, 0.13, 0.0), r_loc=(-0.02, -0.14, 0.0))
        key_resolved_bones(arm_obj, lookup, f, prev)
    set_biped_guard_pose(arm_obj, lookup, scale=scale, bow_hold=True, bow_side="R")
    key_resolved_bones(arm_obj, lookup, 28, prev)
    apply_attack_curve_shaping(act, arm_obj, antic_end=18, impact_peak=20, follow_end=23)
    finalize_action_and_nla(arm_obj, act, "Attack_Bow", 1, 28, push_nla=True)


# =============================================================================
# 3. PROCESADOR BÍPEDO UNIFICADO + FLOTANTE + CUADRÚPEDO
# =============================================================================

def process_biped_enemy(filepath, name_key, cfg):
    target_h = cfg["height"]
    heavy = cfg.get("heavy", False)
    robe_safe = cfg.get("robe_safe", False)
    has_cape = cfg.get("has_cape", False)
    weapon_kind = cfg.get("weapon_kind", "sword")
    center_mode = "robe" if robe_safe else "feet"
    metal = cfg.get("metallic", 0.18)
    rough = cfg.get("roughness", 0.62)

    mesh_obj = prepare_sculpted_enemy(
        filepath, f"{name_key}_Mesh", target_h,
        z_base=0.0, center_mode=center_mode, metallic=metal, roughness=rough,
    )
    spec = _measure_biped_spec(mesh_obj, target_h, z_base=0.0, heavy=heavy, robe_safe=robe_safe, has_legs=True, weapon_kind=weapon_kind)

    joints = _make_joints(
        mesh_obj,
        hips_z=spec["hips_z"], spine_z=spec["spine_z"], chest_z=spec["chest_z"],
        neck_z=spec["neck_z"], head_z=spec["head_z"],
        arm_l=spec["arm_l"], arm_r=spec["arm_r"],
        legs=spec["legs"], leg_x=spec["leg_x"], knee_z=spec["knee_z"],
    )
    wr = spec["wrist_r"]
    extra_bones = None
    if has_cape:
        extra_bones = [{
            "name": "Cape",
            "head": (0.0, 0.22 * spec["sc"], spec["chest_z"] + 0.08 * spec["H"]),
            "tail": (0.0, 0.44 * spec["sc"], 0.22 * spec["H"]),
            "parent": "Chest",
            "deform": True,
        }]

    arm_obj = _bind_and_prepare(
        mesh_obj, joints,
        extra_bones=extra_bones,
        weapon_spec=((wr.x, wr.y, wr.z), (wr.x, wr.y - 0.46 * spec["sc"], wr.z)),
        include_legs=True,
    )

    leg_lim_guarded = max(spec["leg_x"] + 0.14 * spec["sc"], spec["hip_hw"] + 0.08 * spec["sc"])
    if weapon_kind in ("greataxe", "halberd") and abs(wr.x) > 0.45:
        leg_lim_guarded = min(leg_lim_guarded, abs(wr.x) - 0.11)
    head_lim = (0.36 if weapon_kind == "greataxe" else (0.46 if heavy else 0.30)) * spec["sc"]
    arm_z_guarded = (
        max(spec["hips_z"] - 0.02 * spec["sc"], wr.z + 0.02 * spec["sc"])
        if robe_safe else (0.48 if name_key == "enemy_flesh_abomination" else max(spec["hips_z"] - 0.10 * spec["sc"], wr.z - 0.08 * spec["sc"]))
    )

    guard_cfg = {
        "neck_z": spec["neck_z"],
        "head_z": spec["head_z"][0],
        "head_max_x": head_lim,
        "hip_cut_z": (0.28 * target_h if robe_safe else spec["hips_z"] + 0.02 * spec["sc"]),
        "knee_z": spec["knee_z"],
        "foot_z": (0.02 if robe_safe else 0.13 * spec["sc"]),
        "ank_blend_z": (0.02 if robe_safe else 0.095 * spec["sc"]),
        "ball_y": spec["toe_y"] * 0.60,
        "foot_max_y": 0.16 * spec["sc"],
        "leg_x_lim": leg_lim_guarded,
        "arm_x_lim": (0.63 if name_key == "enemy_flesh_abomination" else max(spec["torso_hw"] + 0.14 * spec["sc"], abs(spec["sh_r"].x) + 0.05 * spec["sc"])),
        "arm_z_min": arm_z_guarded,
        "arm_elb_z": spec["arm_l"][2].z,
        "has_legs": True,
        "cape_name": "Cape" if has_cape else None,
        "special_fn": _build_adaptive_special_fn(spec, name_key=name_key, robe_safe=robe_safe, has_cape=has_cape, has_legs=True, weapon_kind=weapon_kind),
    }
    repaired = guard_sculpted_biped_weights(mesh_obj, arm_obj, guard_cfg)
    smoothed = _smooth_seam_weights(mesh_obj, arm_obj, iterations=(10 if robe_safe else 6), seam_thresh=0.22)
    bpy.ops.object.mode_set(mode='POSE')
    print(f"[OK] {name_key} rig bones={len(arm_obj.data.bones)} H={target_h:.2f} repaired_zero={repaired} seam_smooth={smoothed}")

    lookup = build_bone_lookup(arm_obj, BONE_MAP)
    is_boss = cfg.get("is_boss", False)
    bow_hold = (weapon_kind == "launcher")
    staff_hold = (weapon_kind == "staff")

    anim_standard_idle(
        arm_obj, lookup, (48 if is_boss or heavy else 40),
        heavy=heavy, cape=has_cape, bow_hold=bow_hold, bow_side="R",
        breath_z=(0.045 if heavy else 0.026), robe_safe=robe_safe, staff_hold=staff_hold,
    )
    generate_walk_action(
        arm_obj, lookup, "Walk",
        heavy=heavy, cape=has_cape, bow_hold=bow_hold, bow_side="R",
        short_step=robe_safe, staff_hold=staff_hold, robe_safe=robe_safe,
        sword_guard_arm=(not bow_hold and not staff_hold),
    )
    generate_run_action(
        arm_obj, lookup, "Run",
        heavy=heavy, cape=has_cape, bow_hold=bow_hold, bow_side="R",
        short_step=robe_safe, staff_hold=staff_hold, robe_safe=robe_safe,
        sword_guard_arm=(not bow_hold and not staff_hold),
    )
    generate_sword_attack_action(arm_obj, lookup, "Sword_Attack", heavy=heavy, cape=has_cape, robe_safe=robe_safe)

    atk_clips = cfg.get("extra_attacks", [])
    for clip in atk_clips:
        if clip == "Attack_Sword":
            generate_sword_attack_action(arm_obj, lookup, "Attack_Sword", heavy=heavy, cape=has_cape, robe_safe=robe_safe)
        elif clip == "Attack_Halberd":
            _anim_polearm_thrust(arm_obj, lookup, "Attack_Halberd", heavy=heavy, cape=has_cape)
        elif clip == "Attack_Slash":
            _anim_polearm_thrust(arm_obj, lookup, "Attack_Slash", heavy=heavy, cape=has_cape)
        elif clip == "Attack_Cast":
            _anim_cast_spell(arm_obj, lookup, robe_safe=robe_safe, cape=has_cape)
        elif clip in ("Attack_Smash", "Attack_Slam"):
            _anim_heavy_smash(arm_obj, lookup, clip, end_f=(34 if clip == "Attack_Slam" else 30), heavy=heavy, cape=has_cape)
        elif clip == "Attack_Bow":
            _anim_bow_draw(arm_obj, lookup)

    anim_standard_hit(arm_obj, lookup, 10, cape=has_cape, bow_hold=bow_hold, bow_side="R", robe_safe=robe_safe)
    anim_standard_death(arm_obj, lookup, (34 if is_boss else (28 if heavy else 24)), heavy=heavy, cape=has_cape, hips_z=spec["hips_z"], robe_safe=robe_safe)
    return arm_obj, mesh_obj


def process_floating_stalker(filepath):
    """Acechador Sombrío (15 huesos flotantes, sin piernas, Z=0.14m, Guadaña en Hand.R)."""
    target_h = 1.92
    mesh_obj = prepare_sculpted_enemy(filepath, "ShadowStalker_Mesh", target_h, z_base=0.14, center_mode="robe", metallic=0.12, roughness=0.62)
    spec = _measure_biped_spec(mesh_obj, target_h, z_base=0.14, heavy=False, robe_safe=True, has_legs=False, weapon_kind="scythe")
    joints = _make_joints(
        mesh_obj,
        hips_z=spec["hips_z"], spine_z=spec["spine_z"], chest_z=spec["chest_z"],
        neck_z=spec["neck_z"], head_z=spec["head_z"],
        arm_l=spec["arm_l"], arm_r=spec["arm_r"],
        legs=None, arm_pose="HANGING",
    )
    wr = spec["wrist_r"]
    arm_obj = _bind_and_prepare(
        mesh_obj, joints,
        weapon_spec=((wr.x, wr.y, wr.z), (wr.x, wr.y - 0.44 * spec["sc"], wr.z)),
        include_legs=False,
    )
    repaired = guard_sculpted_biped_weights(mesh_obj, arm_obj, {
        "neck_z": spec["neck_z"], "head_z": spec["head_z"][0], "head_max_x": 0.28 * spec["sc"],
        "hip_cut_z": 0.50, "knee_z": 0.45,
        "leg_x_lim": 0.30, "arm_x_lim": max(spec["torso_hw"] + 0.14 * spec["sc"], abs(spec["sh_r"].x) + 0.06 * spec["sc"]),
        "arm_z_min": max(0.78, wr.z - 0.06 * spec["sc"]), "arm_elb_z": spec["arm_l"][2].z,
        "has_legs": False,
        "special_fn": _build_adaptive_special_fn(spec, name_key="enemy_shadow_stalker", robe_safe=True, has_cape=False, has_legs=False, weapon_kind="scythe"),
    })
    smoothed = _smooth_seam_weights(mesh_obj, arm_obj, iterations=6, seam_thresh=0.22)
    bpy.ops.object.mode_set(mode='POSE')
    print(f"[OK] ShadowStalker rig bones={len(arm_obj.data.bones)} repaired_zero={repaired} seam_smooth={smoothed}")

    lookup = build_bone_lookup(arm_obj, BONE_MAP)
    act_i = begin_clean_action(arm_obj, "Idle", BIPED_FPS)
    prev_w = {}
    for f in list(range(1, 40, 2)) + [40]:
        t = 2.0 * math.pi * (f - 1) / 39.0
        h = 0.20 + math.sin(t) * 0.10
        sway = math.sin(t) * 6.0
        arm_lag = math.sin(t - 0.7) * 8.0
        reset_biped_pose(arm_obj)
        pose_bone(arm_obj, lookup, "Hips", rx_deg=4.0, ry_deg=sway * 0.5, rz_deg=math.sin(t) * 3.0, loc=(math.sin(t - 0.5) * 0.055, 0.0, h))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=3.0 + math.cos(t) * 2.5, ry_deg=sway * 0.4)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=3.0 + math.cos(t) * 3.0, rz_deg=-sway * 0.3)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-4.0 - math.cos(t - 0.5) * 4.0, rz_deg=-math.sin(t - 0.4) * 5.0)
        pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-12.0 + arm_lag, ry_deg=-4.0)
        pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-22.0 + arm_lag * 0.5)
        pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-16.0 - arm_lag * 0.6, ry_deg=4.0)
        pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-14.0)
        key_resolved_bones(arm_obj, lookup, f, prev_w)
    apply_bezier_curves(act_i, arm_obj, cyclic=True)
    finalize_action_and_nla(arm_obj, act_i, "Idle", 1, 40, push_nla=True)

    for cname, end_f, fwd_x, dz_amp in [("Walk", 30, 10.0, 0.055), ("Run", 18, 18.0, 0.11)]:
        act_m = begin_clean_action(arm_obj, cname, BIPED_FPS)
        prev_m = {}
        steps = [1, 5, 8, 12, 16, 20, 23, 27, 30] if end_f == 30 else [1, 4, 7, 10, 13, 16, 18]
        for f in steps:
            t = 2.0 * math.pi * (f - 1) / float(end_f - 1)
            dz = 0.20 + math.cos(2.0 * t) * dz_amp
            roll = math.sin(t) * (7.5 if end_f == 30 else 12.0)
            reset_biped_pose(arm_obj)
            pose_bone(arm_obj, lookup, "Hips", rx_deg=fwd_x, ry_deg=roll * 0.5, rz_deg=-roll * 0.4, loc=(math.sin(t) * 0.08, -0.06, dz))
            pose_bone(arm_obj, lookup, "Spine", rx_deg=5.0)
            pose_bone(arm_obj, lookup, "Chest", rx_deg=6.0, rz_deg=-roll * 0.4)
            pose_bone(arm_obj, lookup, "Head", rx_deg=-12.0, ry_deg=-roll * 0.5)
            pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-10.0 + math.sin(t - 0.5) * 8.0)
            pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-22.0)
            pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-22.0 - math.sin(t - 0.5) * 6.0)
            pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-14.0)
            key_resolved_bones(arm_obj, lookup, f, prev_m)
        apply_bezier_curves(act_m, arm_obj, cyclic=True)
        finalize_action_and_nla(arm_obj, act_m, cname, 1, end_f, push_nla=True)

    for cname, end_f, frames in [
        ("Attack_Scythe", 22, [
            (4,  0.24, -0.08,  0.08, -22.0, -76.0, -18.0, -8.0,  -34.0, -12.0),
            (7,  0.26, -0.12,  0.12, -32.0, -96.0, -24.0, -12.0, -38.0, -16.0),
            (10, 0.18,  0.06, -0.16,  28.0, -72.0,  18.0,  10.0, -10.0,  14.0),
            (12, 0.16,  0.12, -0.20,  38.0, -56.0,  26.0,  18.0,  -6.0,  18.0),
            (16, 0.20,  0.06, -0.10,  20.0, -32.0,  12.0,  10.0, -16.0,  10.0),
        ]),
        ("Sword_Attack", 24, [
            (7,  0.24,  0.0,  0.10, -28.0, -92.0, -22.0, -10.0, -34.0, -14.0),
            (10, 0.18,  0.0, -0.14,  28.0, -68.0,  16.0,  10.0, -12.0,  14.0),
            (13, 0.18,  0.0, -0.16,  34.0, -52.0,  22.0,  16.0,  -8.0,  16.0),
        ]),
    ]:
        poses = [(1, {"Hips": {"rx_deg": 4.0, "loc": (0.0, 0.0, 0.20)}})]
        for f, dz, dx, dy, rz_tot, ar_rx, ar_ry, ar_rz, fr_rx, hr_rz in frames:
            poses.append((f, {
                "Hips": {"rx_deg": (12.0 if f >= 10 else -6.0), "rz_deg": rz_tot * 0.45, "loc": (dx, dy, dz)},
                "Spine": {"rx_deg": (8.0 if f >= 10 else -5.0), "rz_deg": rz_tot * 0.25},
                "Chest": {"rx_deg": (10.0 if f >= 10 else -6.0), "rz_deg": rz_tot * 0.30},
                "Head": {"rx_deg": -6.0, "rz_deg": -rz_tot * 0.45},
                "Arm_R": {"rx_deg": ar_rx, "ry_deg": ar_ry, "rz_deg": ar_rz},
                "Forearm_R": {"rx_deg": fr_rx},
                "Hand_R": {"rz_deg": hr_rz},
                "Arm_L": {"rx_deg": (-24.0 if f < 10 else 16.0), "ry_deg": -22.0},
            }))
        poses.append((end_f, {"Hips": {"rx_deg": 4.0, "loc": (0.0, 0.0, 0.20)}}))
        _make_keyed_timeline(arm_obj, lookup, cname, end_f, poses, antic_end=7, impact_peak=10, follow_end=(12 if end_f == 22 else 13))

    _make_keyed_timeline(arm_obj, lookup, "Hit", 10, [
        (1, {"Hips": {"loc": (0.0, 0.0, 0.20)}}),
        (4, {"Hips": {"rx_deg": -16.0, "rz_deg": 14.0, "loc": (0.0, 0.12, 0.24)}, "Chest": {"rx_deg": -16.0}, "Head": {"rx_deg": -20.0}}),
        (10, {"Hips": {"loc": (0.0, 0.0, 0.20)}}),
    ])
    _make_keyed_timeline(arm_obj, lookup, "Death", 24, [
        (1, {"Hips": {"loc": (0.0, 0.0, 0.20)}}),
        (8, {"Hips": {"rx_deg": -18.0, "rz_deg": 12.0, "loc": (0.0, 0.08, 0.16)}, "Arm_R": {"rx_deg": -34.0}, "Arm_L": {"rx_deg": -34.0}}),
        (24, {"Hips": {"rx_deg": -72.0, "loc": (0.0, 0.18, -0.30)}, "Head": {"rx_deg": 18.0}}),
    ])
    return arm_obj, mesh_obj


# =============================================================================
# 4. CUADRÚPEDO SABUESO DE HUESO (`enemy_crypt_hound`, 19 huesos)
# =============================================================================

def _pose_q(arm_obj, bname, rx=0.0, ry=0.0, rz=0.0, loc=None):
    pb = arm_obj.pose.bones.get(bname)
    if pb is None:
        return
    pb.rotation_mode = 'XYZ'
    pb.rotation_euler = Euler((math.radians(rx), math.radians(ry), math.radians(rz)), 'XYZ')
    if loc is not None:
        pb.location = Vector(loc)


def _key_q(arm_obj, frame):
    for pb in arm_obj.pose.bones:
        pb.keyframe_insert(data_path="rotation_euler", frame=frame)
        if pb.name in ("Root", "Hips"):
            pb.keyframe_insert(data_path="location", frame=frame)


def process_crypt_hound(filepath):
    """Sabueso Esquelético Cuadrúpedo: rota +90° Z para mirar a -Y, rig de 19 huesos y marcha/embestida."""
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
    mesh_obj.name = "CryptHound_Mesh"

    # Rota +90 grados en Z (-X -> -Y frente!), normaliza altura a H=1.02m, z_base=0, centrado X/Y
    mesh_obj.rotation_euler = Euler((0.0, 0.0, math.pi * 0.5), 'XYZ')
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)

    bm = bmesh.new()
    bm.from_mesh(mesh_obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bm.verts.ensure_lookup_table()
    pts = [v.co.copy() for v in bm.verts]
    z0, z1 = min(p.z for p in pts), max(p.z for p in pts)
    sc = 1.02 / max(z1 - z0, 0.1)
    spts = [Vector((p.x * sc, p.y * sc, (p.z - z0) * sc)) for p in pts]
    cx = 0.5 * (min(p.x for p in spts) + max(p.x for p in spts))
    cy = 0.5 * (min(p.y for p in spts) + max(p.y for p in spts))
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
            for n in mat.node_tree.nodes:
                if n.type == 'BSDF_PRINCIPLED':
                    n.inputs["Metallic"].default_value = 0.14
                    n.inputs["Roughness"].default_value = 0.66

    # Medidas cuadrúpedas (frente -Y, cola +Y)
    vpts = [v.co.copy() for v in mesh_obj.data.vertices]
    y_min = min(p.y for p in vpts)
    y_max = max(p.y for p in vpts)
    paw_verts = [p for p in vpts if p.z < 0.14]
    f_l = _avg_pt([p for p in paw_verts if p.x > 0.03 and p.y < 0.0], (0.14, -0.28, 0.04))
    f_r = _avg_pt([p for p in paw_verts if p.x < -0.03 and p.y < 0.0], (-0.14, -0.28, 0.04))
    b_l = _avg_pt([p for p in paw_verts if p.x > 0.03 and p.y >= 0.0], (0.14, 0.34, 0.04))
    b_r = _avg_pt([p for p in paw_verts if p.x < -0.03 and p.y >= 0.0], (-0.14, 0.34, 0.04))

    arm_data = bpy.data.armatures.new("Armature_data")
    arm_obj = bpy.data.objects.new("Armature", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='EDIT')

    eb = arm_data.edit_bones
    def _mk(nm, hd, tl, par=None, conn=False):
        b = eb.new(nm)
        b.head = Vector(hd)
        b.tail = Vector(tl)
        if par:
            b.parent = eb[par]
            b.use_connect = conn
        b.use_deform = True
        return b

    pelvis_y = 0.5 * (b_l.y + b_r.y) * 0.88
    chest_y = 0.5 * (f_l.y + f_r.y) * 0.90
    mid_y = 0.5 * (pelvis_y + chest_y)
    sp_z = 0.58

    _mk("Root", (0.0, 0.0, 0.0), (0.0, 0.0, 0.20))
    _mk("Hips", (0.0, pelvis_y, sp_z), (0.0, mid_y, sp_z + 0.03), "Root", False)
    _mk("Spine", (0.0, mid_y, sp_z + 0.03), (0.0, chest_y, sp_z + 0.07), "Hips", True)
    _mk("Chest", (0.0, chest_y, sp_z + 0.07), (0.0, chest_y - 0.16, 0.72), "Spine", True)
    _mk("Neck", (0.0, chest_y - 0.16, 0.72), (0.0, chest_y - 0.26, 0.86), "Chest", True)
    _mk("Head", (0.0, chest_y - 0.26, 0.86), (0.0, y_min + 0.06, 0.82), "Neck", True)
    _mk("Tail", (0.0, pelvis_y + 0.06, sp_z + 0.02), (0.0, y_max, 0.48), "Hips", False)

    for side, p_f, p_b in [("L", f_l, b_l), ("R", f_r, b_r)]:
        _mk(f"FrontUpper.{side}", (p_f.x, chest_y, 0.58), (p_f.x, p_f.y + 0.02, 0.30), "Chest", False)
        _mk(f"FrontLower.{side}", (p_f.x, p_f.y + 0.02, 0.30), (p_f.x, p_f.y, 0.05), f"FrontUpper.{side}", True)
        _mk(f"FrontFoot.{side}", (p_f.x, p_f.y, 0.05), (p_f.x, p_f.y - 0.08, 0.01), f"FrontLower.{side}", True)
        _mk(f"BackUpper.{side}", (p_b.x, pelvis_y, 0.56), (p_b.x, p_b.y + 0.04, 0.29), "Hips", False)
        _mk(f"BackLower.{side}", (p_b.x, p_b.y + 0.04, 0.29), (p_b.x, p_b.y, 0.05), f"BackUpper.{side}", True)
        _mk(f"BackFoot.{side}", (p_b.x, p_b.y, 0.05), (p_b.x, p_b.y - 0.08, 0.01), f"BackLower.{side}", True)

    bpy.ops.object.mode_set(mode='OBJECT')
    repaired = bind_standard_armature(mesh_obj, arm_obj)
    print(f"[OK] CryptHound quadruped rig bones={len(arm_obj.data.bones)} repaired_zero={repaired}")

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='POSE')
    def _rst():
        for pb in arm_obj.pose.bones:
            pb.rotation_mode = 'XYZ'
            pb.rotation_euler = Euler((0.0, 0.0, 0.0), 'XYZ')
            pb.location = Vector((0.0, 0.0, 0.0))

    # Idle (1-36 loop)
    act_i = begin_clean_action(arm_obj, "Idle", BIPED_FPS)
    for f in [1, 10, 19, 28, 36]:
        t = 2.0 * math.pi * (f - 1) / 35.0
        _rst()
        _pose_q(arm_obj, "Hips", rx=math.sin(t) * 2.0, loc=(0.0, 0.0, math.sin(t) * 0.015))
        _pose_q(arm_obj, "Chest", rx=math.sin(t) * 3.0)
        _pose_q(arm_obj, "Head", rx=-4.0 + math.sin(t - 0.5) * 4.0, rz=math.sin(t * 0.5) * 6.0)
        _pose_q(arm_obj, "Tail", rx=math.cos(t) * 8.0, rz=math.sin(t * 2.0) * 14.0)
        _key_q(arm_obj, f)
    apply_bezier_curves(act_i, arm_obj, cyclic=True)
    finalize_action_and_nla(arm_obj, act_i, "Idle", 1, 36, push_nla=True)

    # Walk (1-24 diagonal trot) & Run (1-16 gallop)
    for cname, end_f, amp_leg, dz_amp in [("Walk", 24, 24.0, 0.03), ("Run", 16, 42.0, 0.07)]:
        act_g = begin_clean_action(arm_obj, cname, BIPED_FPS)
        f_list = [1, 4, 7, 10, 13, 16, 19, 22, 24] if end_f == 24 else [1, 3, 5, 7, 9, 11, 13, 15, 16]
        for f in f_list:
            t = 2.0 * math.pi * (f - 1) / float(end_f - 1)
            sw = math.sin(t)
            _rst()
            _pose_q(arm_obj, "Hips", rx=sw * 6.0, loc=(0.0, 0.0, abs(math.cos(t)) * dz_amp))
            _pose_q(arm_obj, "Spine", rx=-sw * 8.0)
            _pose_q(arm_obj, "Chest", rx=sw * 5.0)
            _pose_q(arm_obj, "Head", rx=-4.0 - sw * 4.0)
            _pose_q(arm_obj, "Tail", rx=-sw * 12.0, rz=math.cos(t) * 10.0)
            if end_f == 24:
                _pose_q(arm_obj, "FrontUpper.L", rx=sw * amp_leg)
                _pose_q(arm_obj, "BackUpper.R", rx=sw * amp_leg)
                _pose_q(arm_obj, "FrontUpper.R", rx=-sw * amp_leg)
                _pose_q(arm_obj, "BackUpper.L", rx=-sw * amp_leg)
            else:
                # Galope: patas delanteras y traseras en fase opuesta
                _pose_q(arm_obj, "FrontUpper.L", rx=sw * amp_leg)
                _pose_q(arm_obj, "FrontUpper.R", rx=math.sin(t + 0.35) * amp_leg)
                _pose_q(arm_obj, "BackUpper.L", rx=-sw * amp_leg)
                _pose_q(arm_obj, "BackUpper.R", rx=-math.sin(t + 0.35) * amp_leg)
            _key_q(arm_obj, f)
        apply_bezier_curves(act_g, arm_obj, cyclic=True)
        finalize_action_and_nla(arm_obj, act_g, cname, 1, end_f, push_nla=True)

    # Sword_Attack & Attack_Bite (1-20)
    for cname in ("Sword_Attack", "Attack_Bite"):
        act_a = begin_clean_action(arm_obj, cname, BIPED_FPS)
        for f, h_rx, dz, sp_rx, n_rx, hd_rx, fl, bl in [
            (1,   0.0,  0.00,  0.0,   0.0,  0.0,   0.0,   0.0),
            (6, -14.0, -0.10, -10.0, 14.0, 12.0, -28.0,  26.0),
            (10, 16.0,  0.08,  14.0,-18.0,-16.0,  36.0, -34.0),
            (13, 12.0,  0.03,  10.0,-10.0, -8.0,  22.0, -20.0),
            (20,  0.0,  0.00,  0.0,   0.0,  0.0,   0.0,   0.0),
        ]:
            _rst()
            _pose_q(arm_obj, "Hips", rx=h_rx, loc=(0.0, (0.06 if f == 6 else (-0.12 if f == 10 else 0.0)), dz))
            _pose_q(arm_obj, "Spine", rx=sp_rx)
            _pose_q(arm_obj, "Neck", rx=n_rx)
            _pose_q(arm_obj, "Head", rx=hd_rx)
            _pose_q(arm_obj, "FrontUpper.L", rx=fl)
            _pose_q(arm_obj, "FrontUpper.R", rx=fl)
            _pose_q(arm_obj, "BackUpper.L", rx=bl)
            _pose_q(arm_obj, "BackUpper.R", rx=bl)
            _key_q(arm_obj, f)
        apply_attack_curve_shaping(act_a, arm_obj, antic_end=6, impact_peak=10, follow_end=13)
        finalize_action_and_nla(arm_obj, act_a, cname, 1, 20, push_nla=True)

    # Hit (1-10) & Death (1-24)
    act_h = begin_clean_action(arm_obj, "Hit", BIPED_FPS)
    for f, rx, dz in [(1, 0.0, 0.0), (4, -18.0, -0.05), (10, 0.0, 0.0)]:
        _rst()
        _pose_q(arm_obj, "Hips", rx=rx, loc=(0.0, (0.06 if f == 4 else 0.0), dz))
        _pose_q(arm_obj, "Head", rx=rx * 0.8, rz=(16.0 if f == 4 else 0.0))
        _key_q(arm_obj, f)
    apply_bezier_curves(act_h, arm_obj, cyclic=False)
    finalize_action_and_nla(arm_obj, act_h, "Hit", 1, 10, push_nla=True)

    act_d = begin_clean_action(arm_obj, "Death", BIPED_FPS)
    for f, rx, ry, dz, l_rx in [
        (1,   0.0,  0.0,  0.00,  0.0),
        (7, -14.0, 12.0, -0.14, 24.0),
        (18,  8.0, 82.0, -0.36, 48.0),
        (24, 10.0, 88.0, -0.40, 52.0),
    ]:
        _rst()
        _pose_q(arm_obj, "Hips", rx=rx, ry=ry, loc=(0.0, 0.0, dz))
        _pose_q(arm_obj, "Head", rx=14.0 if f > 1 else 0.0)
        _pose_q(arm_obj, "FrontUpper.L", rx=l_rx)
        _pose_q(arm_obj, "FrontUpper.R", rx=-l_rx * 0.5)
        _pose_q(arm_obj, "BackUpper.L", rx=l_rx)
        _pose_q(arm_obj, "BackUpper.R", rx=-l_rx * 0.5)
        _key_q(arm_obj, f)
    apply_bezier_curves(act_d, arm_obj, cyclic=False)
    finalize_action_and_nla(arm_obj, act_d, "Death", 1, 24, push_nla=True)

    return arm_obj, mesh_obj


# =============================================================================
# 5. CATÁLOGO DE LOS 18 NUEVOS ENEMIGOS Y JEFES
# =============================================================================

MAZMORRAS_SPECS = {
    # Acto 1: Cripta
    "enemy_iron_halberdier":    {"height": 1.84, "weapon_kind": "halberd",  "extra_attacks": ["Attack_Halberd"], "metallic": 0.24, "roughness": 0.58},
    "enemy_jailer_acolyte":     {"height": 1.86, "weapon_kind": "mace",     "extra_attacks": ["Attack_Smash"],   "metallic": 0.20, "roughness": 0.62},
    # Acto 2: Catacumbas
    "enemy_plague_zombie":      {"height": 1.88, "weapon_kind": "sword",    "extra_attacks": ["Attack_Smash"],   "metallic": 0.04, "roughness": 0.78, "heavy": True},
    "enemy_blight_spitter":     {"height": 1.82, "weapon_kind": "launcher", "extra_attacks": ["Attack_Bow"],     "metallic": 0.12, "roughness": 0.68},
    "enemy_plague_priest":      {"height": 1.96, "weapon_kind": "staff",    "extra_attacks": ["Attack_Cast"],    "robe_safe": True, "metallic": 0.08, "roughness": 0.72},
    "boss_ossuary_lord":        {"height": 2.76, "weapon_kind": "greataxe", "extra_attacks": ["Attack_Slash", "Attack_Slam"], "heavy": True, "has_cape": True, "is_boss": True, "metallic": 0.20, "roughness": 0.56},
    # Acto 3: Claustro
    "enemy_ember_knight":       {"height": 1.90, "weapon_kind": "sword",    "extra_attacks": ["Attack_Sword"],   "metallic": 0.28, "roughness": 0.48},
    "enemy_pyre_acolyte":       {"height": 1.92, "weapon_kind": "staff",    "extra_attacks": ["Attack_Cast"],    "robe_safe": True, "metallic": 0.08, "roughness": 0.72},
    "enemy_cinder_golem":       {"height": 2.32, "weapon_kind": "smash",    "extra_attacks": ["Attack_Smash"],   "heavy": True, "metallic": 0.06, "roughness": 0.82},
    "boss_ash_warden":          {"height": 2.88, "weapon_kind": "greataxe", "extra_attacks": ["Attack_Slash", "Attack_Slam"], "heavy": True, "has_cape": True, "is_boss": True, "metallic": 0.30, "roughness": 0.48},
    # Acto 4: Abismo Carmesí
    "enemy_blood_cultist":      {"height": 1.80, "weapon_kind": "dagger",   "extra_attacks": ["Attack_Sword"],   "has_cape": True, "metallic": 0.12, "roughness": 0.64},
    "enemy_crimson_vampire":    {"height": 1.94, "weapon_kind": "sword",    "extra_attacks": ["Attack_Sword"],   "has_cape": True, "metallic": 0.26, "roughness": 0.50},
    "enemy_flesh_abomination":  {"height": 2.28, "weapon_kind": "greataxe", "extra_attacks": ["Attack_Smash"],   "heavy": True, "metallic": 0.08, "roughness": 0.72},
    "boss_crimson_executioner": {"height": 2.92, "weapon_kind": "greataxe", "extra_attacks": ["Attack_Slash", "Attack_Slam"], "heavy": True, "has_cape": True, "is_boss": True, "metallic": 0.28, "roughness": 0.48},
    # Acto 5 + Pesadilla
    "enemy_void_sentinel":      {"height": 2.02, "weapon_kind": "spear",    "extra_attacks": ["Attack_Halberd"], "metallic": 0.30, "roughness": 0.46},
    "enemy_abyss_mage":         {"height": 2.04, "weapon_kind": "staff",    "extra_attacks": ["Attack_Cast"],    "robe_safe": True, "has_cape": False, "metallic": 0.12, "roughness": 0.66},
}


def _render_preview_pose(arm_obj, mesh_obj, name, out_dir, atk_clip="Sword_Attack"):
    os.makedirs(out_dir, exist_ok=True)
    sc = bpy.context.scene
    world = bpy.data.worlds.new("PrevW")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.14, 0.15, 0.18, 1.0)
        bg.inputs[1].default_value = 1.15
    pts = [mesh_obj.matrix_world @ v.co for v in mesh_obj.data.vertices]
    h = max(0.8, max(p.z for p in pts) - min(p.z for p in pts))
    center = Vector((0.0, 0.0, 0.50 * h))
    dist = max(h * 1.9, max(max(p.x for p in pts) - min(p.x for p in pts), h) * 1.35)
    for ln, loc, eng in [
        ("Key", (-dist * 0.6, -dist * 1.0, center.z + dist * 0.6), 200.0 * h * h),
        ("Fill", (dist * 0.8, -dist * 0.7, center.z + dist * 0.3), 100.0 * h * h),
    ]:
        ld = bpy.data.lights.new(ln, type='AREA')
        ld.energy = eng
        ld.size = h
        lo = bpy.data.objects.new(ln, ld)
        lo.location = Vector(loc)
        lo.rotation_euler = (center - lo.location).to_track_quat('-Z', 'Y').to_euler()
        sc.collection.objects.link(lo)
    sc.render.engine = 'BLENDER_EEVEE'
    sc.render.resolution_x = 320
    sc.render.resolution_y = 320
    cd = bpy.data.cameras.new("Cam")
    cd.lens = 42.0
    co = bpy.data.objects.new("Cam", cd)
    co.location = Vector((-dist * 0.45, -dist * 1.15, center.z + dist * 0.22))
    co.rotation_euler = (center - co.location).to_track_quat('-Z', 'Y').to_euler()
    sc.collection.objects.link(co)
    sc.camera = co
    ad = arm_obj.animation_data
    ad.use_nla = True
    for tr in ad.nla_tracks:
        tr.mute = (tr.name != atk_clip)
    sc.frame_set(12 if atk_clip != "Attack_Bite" else 10)
    bpy.context.view_layer.update()
    sc.render.filepath = os.path.join(out_dir, f"{name}_atk.png")
    bpy.ops.render.render(write_still=True)


def _clean_for_export(arm_obj, mesh_obj):
    if bpy.context.mode != 'OBJECT':
        bpy.ops.object.mode_set(mode='OBJECT')
    for pb in arm_obj.pose.bones:
        pb.custom_shape = None
    for obj in list(bpy.data.objects):
        if obj not in (arm_obj, mesh_obj):
            bpy.data.objects.remove(obj, do_unlink=True)


def main():
    print("=== animate_mazmorras_enemies.py START ===")
    raw_dir = os.path.join(PROJECT_ROOT, "blender", "raw_glb", "characters")
    out_dir = os.path.join(PROJECT_ROOT, "assets", "models", "characters")
    preview_dir = os.environ.get("MAZMORRAS_PREVIEW_DIR", "")

    only_filter = [x.strip() for x in os.environ.get("ONLY_MODELS", "").split(",") if x.strip()]

    # 1) Cuadrúpedo: Sabueso de Hueso
    if not only_filter or "enemy_crypt_hound" in only_filter:
        src = os.path.join(raw_dir, "enemy_crypt_hound.glb")
        if os.path.exists(src):
            arm, mesh = process_crypt_hound(src)
            export_animated_glb(arm, mesh, os.path.join(out_dir, "enemy_crypt_hound_anim.glb"), def_bones_only=True)
            print(f"[EXPORTED] enemy_crypt_hound_anim.glb | bones={len(arm.data.bones)}")
            if preview_dir:
                _render_preview_pose(arm, mesh, "enemy_crypt_hound", preview_dir, "Attack_Bite")

    # 2) Flotante: Acechador Sombrío
    if not only_filter or "enemy_shadow_stalker" in only_filter:
        src = os.path.join(raw_dir, "enemy_shadow_stalker.glb")
        if os.path.exists(src):
            arm, mesh = process_floating_stalker(src)
            _clean_for_export(arm, mesh)
            export_animated_glb(arm, mesh, os.path.join(out_dir, "enemy_shadow_stalker_anim.glb"), def_bones_only=True)
            print(f"[EXPORTED] enemy_shadow_stalker_anim.glb | bones={len(arm.data.bones)}")
            if preview_dir:
                _render_preview_pose(arm, mesh, "enemy_shadow_stalker", preview_dir, "Attack_Scythe")

    # 3) 16 Bípedos
    for name, cfg in MAZMORRAS_SPECS.items():
        if only_filter and name not in only_filter:
            continue
        src = os.path.join(raw_dir, f"{name}.glb")
        if not os.path.exists(src):
            print(f"[SKIP] Missing {src}")
            continue
        arm, mesh = process_biped_enemy(src, name, cfg)
        out_path = os.path.join(out_dir, f"{name}_anim.glb")
        _clean_for_export(arm, mesh)
        export_animated_glb(arm, mesh, out_path, def_bones_only=True)
        tracks = [t.name for t in arm.animation_data.nla_tracks]
        print(f"[EXPORTED] {name}_anim.glb | bones={len(arm.data.bones)} | nla={tracks}")
        if preview_dir:
            atk = cfg.get("extra_attacks", ["Sword_Attack"])[0]
            _render_preview_pose(arm, mesh, name, preview_dir, atk)

    print("=== animate_mazmorras_enemies.py COMPLETE ===")


if __name__ == "__main__":
    main()
