"""
generate_biped_animations.py — Script técnico de animación para Blender 5.x (bpy).

Genera tres Actions independientes con curvas Bezier pulidas y `use_fake_user = True`
para exportación `.glb`/`.gltf` hacia Godot 4:
  - `Walk` (1–30 frames @ 30 FPS, bucle in-place)
  - `Run` (1–18 frames @ 30 FPS, bucle in-place con fase de vuelo)
  - `Sword_Attack` (1–24 frames @ 30 FPS: Anticipación 1–7, Impacto 8–12, Recuperación 13–24)

Uso dentro de Blender 5.x (Text Editor o CLI):
  1. Ajusta `ARMATURE_NAME` y `BONE_MAP` según los huesos de tu personaje.
  2. Ejecuta este script: creará las 3 Actions (`use_fake_user = True`) listas para exportar.
"""

import math
import bpy
from mathutils import Euler, Vector

try:
    from bpy_extras import anim_utils
except ImportError:
    anim_utils = None


# =============================================================================
# CONFIGURACIÓN PRINCIPAL (Ajusta aquí el nombre de tu Armature y tus huesos)
# =============================================================================

ARMATURE_NAME = "[NOMBRE_DE_TU_ARMATURE]"
FPS = 30
PUSH_TO_NLA = True          # Empuja también a NLA tracks (recomendado para glTF -> Godot)
SET_IDLE_GUARD_BASE = True  # Hace que la pose inicial/final de Sword_Attack sea guardia lista

# Diccionario de mapeo: clave estándar -> lista de posibles nombres reales en tu Armature
# (El primero que exista en el Armature será usado automáticamente).
BONE_MAP = {
    "Hips":        ["Hips", "hips", "Pelvis", "pelvis", "mixamorig:Hips"],
    "Spine":       ["Spine", "spine", "Spine1", "Torso", "mixamorig:Spine"],
    "Chest":       ["Chest", "chest", "Spine2", "UpperChest", "mixamorig:Spine2"],
    "Neck":        ["Neck", "neck", "mixamorig:Neck"],
    "Head":        ["Head", "head", "mixamorig:Head"],
    "Shoulder_L":  ["Shoulder.L", "Shoulder_L", "Clavicle_L", "clavicle.L", "mixamorig:LeftShoulder"],
    "Arm_L":       ["UpperArm.L", "Arm_L", "UpperArm_L", "Shoulder_L", "upper_arm.L", "mixamorig:LeftArm"],
    "Forearm_L":   ["LowerArm.L", "Forearm_L", "LowerArm_L", "Elbow_L", "forearm.L", "mixamorig:LeftForeArm"],
    "Hand_L":      ["Hand.L", "Hand_L", "hand.L", "mixamorig:LeftHand"],
    "Shoulder_R":  ["Shoulder.R", "Shoulder_R", "Clavicle_R", "clavicle.R", "mixamorig:RightShoulder"],
    "Arm_R":       ["UpperArm.R", "Arm_R", "UpperArm_R", "Shoulder_R", "upper_arm.R", "mixamorig:RightArm"],
    "Forearm_R":   ["LowerArm.R", "Forearm_R", "LowerArm_R", "Elbow_R", "forearm.R", "mixamorig:RightForeArm"],
    "Hand_R":      ["Hand.R", "Hand_R", "hand.R", "mixamorig:RightHand"],
    "Leg_L":       ["UpperLeg.L", "Leg_L", "Thigh_L", "Hip_L", "thigh.L", "mixamorig:LeftUpLeg"],
    "Shin_L":      ["LowerLeg.L", "Shin_L", "Calf_L", "Knee_L", "shin.L", "mixamorig:LeftLeg"],
    "Foot_L":      ["Foot.L", "Foot_L", "foot.L", "mixamorig:LeftFoot"],
    "Toe_L":       ["Toe.L", "Toe_L", "toe.L", "mixamorig:LeftToeBase"],
    "Leg_R":       ["UpperLeg.R", "Leg_R", "Thigh_R", "Hip_R", "thigh.R", "mixamorig:RightUpLeg"],
    "Shin_R":      ["LowerLeg.R", "Shin_R", "Calf_R", "Knee_R", "shin.R", "mixamorig:RightLeg"],
    "Foot_R":      ["Foot.R", "Foot_R", "foot.R", "mixamorig:RightFoot"],
    "Toe_R":       ["Toe.R", "Toe_R", "toe.R", "mixamorig:RightToeBase"],
    "IK_Foot_L":   ["IK_Foot.L", "IK_Foot_L"],
    "IK_Foot_R":   ["IK_Foot.R", "IK_Foot_R"],
    "Pole_Knee_L": ["Pole_Knee.L", "Pole_Knee_L"],
    "Pole_Knee_R": ["Pole_Knee.R", "Pole_Knee_R"],
    # Huesos secundarios opcionales (capas / alas / mochila)
    "Cape":        ["Cape", "Cloak", "cape"],
    "Wing_L":      ["Wing_L", "wing.L"],
    "Wing_R":      ["Wing_R", "wing.R"],
    "Pack":        ["Pack", "Backpack"],
    "Lantern":     ["Lantern"],
}


# =============================================================================
# UTILIDADES DE COMPATIBILIDAD BLENDER 5.x (SLOTTED ACTIONS + FCURVES + POSE)
# =============================================================================

def resolve_armature(preferred_name=ARMATURE_NAME):
    obj = bpy.data.objects.get(preferred_name)
    if obj and obj.type == 'ARMATURE':
        return obj
    if bpy.context.active_object and bpy.context.active_object.type == 'ARMATURE':
        return bpy.context.active_object
    for candidate in ("Armature", "armature", "HeroRig", "CharacterRig"):
        obj = bpy.data.objects.get(candidate)
        if obj and obj.type == 'ARMATURE':
            return obj
    for o in bpy.data.objects:
        if o.type == 'ARMATURE':
            return o
    raise RuntimeError(f"No se encontró ningún Armature llamado '{preferred_name}' en la escena.")


def build_bone_lookup(arm_obj, bone_map=None):
    mapping = bone_map or BONE_MAP
    resolved = {}
    for key, candidates in mapping.items():
        if isinstance(candidates, str):
            candidates = [candidates]
        for cand in candidates:
            if cand in arm_obj.pose.bones:
                resolved[key] = cand
                break
    return resolved


def get_action_fcurves(act, arm_obj):
    """Compatibilidad Blender 5.x (Slotted Channelbags) y Blender 4.x (legacy act.fcurves)."""
    if anim_utils is not None and arm_obj.animation_data and getattr(arm_obj.animation_data, "action_slot", None):
        cb = anim_utils.action_get_channelbag_for_slot(act, arm_obj.animation_data.action_slot)
        if cb is not None:
            return cb.fcurves
    if hasattr(act, "layers") and len(act.layers) > 0:
        for layer in act.layers:
            for strip in getattr(layer, "strips", []):
                for cb in getattr(strip, "channelbags", []):
                    return cb.fcurves
    return getattr(act, "fcurves", [])


def begin_clean_action(arm_obj, action_name, fps=FPS):
    scene = bpy.context.scene
    scene.render.fps = fps
    scene.render.fps_base = 1.0

    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()

    old = bpy.data.actions.get(action_name)
    if old is not None:
        bpy.data.actions.remove(old, do_unlink=True)

    act = bpy.data.actions.new(name=action_name)
    act.use_fake_user = True
    arm_obj.animation_data.action = act

    # Blender 5.x exige asignar/crear el slot del Action
    if hasattr(act, "slots"):
        slot = act.slots[0] if len(act.slots) > 0 else act.slots.new(id_type='OBJECT', name=arm_obj.name)
        arm_obj.animation_data.action_slot = slot

    reset_pose(arm_obj)
    return act


def finalize_action_and_nla(arm_obj, act, action_name, frame_start, frame_end, push_nla=PUSH_TO_NLA):
    act.use_fake_user = True
    if hasattr(act, "frame_range"):
        try:
            act.frame_range = (float(frame_start), float(frame_end))
            if hasattr(act, "use_frame_range"):
                act.use_frame_range = True
        except Exception:
            pass

    if push_nla and arm_obj.animation_data:
        ad = arm_obj.animation_data
        # Reemplazar track si ya existía con este nombre
        for tr in list(ad.nla_tracks):
            if tr.name == action_name:
                ad.nla_tracks.remove(tr)
        track = ad.nla_tracks.new()
        track.name = action_name
        strip = track.strips.new(action_name, int(frame_start), act)
        strip.name = action_name
        strip.action_frame_start = float(frame_start)
        strip.action_frame_end = float(frame_end)
        strip.frame_start = float(frame_start)
        strip.frame_end = float(frame_end)
        ad.action = None
        reset_pose(arm_obj)


def apply_bezier_curves(act, arm_obj, cyclic=True):
    """Aplica interpolación BEZIER suave (`AUTO_CLAMPED`) en locomoción y ciclos continuos."""
    for fc in get_action_fcurves(act, arm_obj):
        for kp in fc.keyframe_points:
            kp.interpolation = 'BEZIER'
            kp.handle_left_type = 'AUTO_CLAMPED'
            kp.handle_right_type = 'AUTO_CLAMPED'
        fc.update()


def apply_attack_curve_shaping(act, arm_obj, antic_end=7, impact_peak=10, follow_end=12):
    """
    Configura una curva cinética profesional para `Sword_Attack`:
      - Anticipación (1–7): Bezier suave (`AUTO_CLAMPED`) para cargar peso
      - Impacto (8–12): pico rápido / tangente agresiva (`VECTOR` al golpear + `AUTO_CLAMPED` al rebotar)
      - Recuperación (13–24): Bezier suave (`AUTO_CLAMPED`) hacia la guardia
    """
    for fc in get_action_fcurves(act, arm_obj):
        for kp in fc.keyframe_points:
            fr = round(kp.co.x)
            kp.interpolation = 'BEZIER'
            if antic_end <= fr <= impact_peak:
                # Látigo explosivo al liberar desde el frame de anticipación hacia el impacto
                kp.handle_left_type = 'AUTO_CLAMPED'
                kp.handle_right_type = 'VECTOR'
            elif impact_peak < fr <= follow_end:
                kp.handle_left_type = 'VECTOR'
                kp.handle_right_type = 'AUTO_CLAMPED'
            else:
                kp.handle_left_type = 'AUTO_CLAMPED'
                kp.handle_right_type = 'AUTO_CLAMPED'
        fc.update()


def reset_pose(arm_obj):
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_mode = 'XYZ'
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)


def pose_bone(arm_obj, lookup, key, rx_deg=0.0, ry_deg=0.0, rz_deg=0.0, loc=(0.0, 0.0, 0.0), scale=(1.0, 1.0, 1.0)):
    """
    Rota y traslada en espacio del personaje (Character-Space), independiente del roll interno:
      - Frente del personaje mirando hacia `-Y` en Blender (glTF estándar):
          rx_deg > 0: torso se inclina adelante / pierna va hacia atrás
          rx_deg < 0: torso se arquea atrás / brazo o pierna sube al frente
          ry_deg > 0: inclinación lateral derecha (-X) / eleva brazo derecho
          rz_deg > 0: giro / rotación hacia izquierda (+X)
    """
    bname = lookup.get(key)
    if not bname:
        return
    pb = arm_obj.pose.bones.get(bname)
    if pb is None:
        return
    r_world = Euler((math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)), 'XYZ').to_matrix()
    b_rest = pb.bone.matrix_local.to_3x3()
    m_local = b_rest.inverted() @ r_world @ b_rest
    pb.rotation_mode = 'XYZ'
    pb.rotation_euler = m_local.to_euler('XYZ')
    pb.location = b_rest.inverted() @ Vector(loc)
    pb.scale = Vector(scale)


def key_resolved_bones(arm_obj, lookup, frame, prev_eulers=None):
    keyed_bones = set(lookup.values())
    for pb in arm_obj.pose.bones:
        if pb.name in keyed_bones:
            if prev_eulers is not None and pb.rotation_mode == 'XYZ':
                cur = list(pb.rotation_euler)
                prev = prev_eulers.get(pb.name)
                if prev is not None:
                    for i in range(3):
                        while cur[i] - prev[i] > math.pi:
                            cur[i] -= 2.0 * math.pi
                        while cur[i] - prev[i] < -math.pi:
                            cur[i] += 2.0 * math.pi
                    pb.rotation_euler = Euler(cur, 'XYZ')
                prev_eulers[pb.name] = list(pb.rotation_euler)
            pb.keyframe_insert(data_path="location", frame=frame)
            pb.keyframe_insert(data_path="rotation_euler", frame=frame)
            pb.keyframe_insert(data_path="scale", frame=frame)


def has_active_leg_ik(arm_obj, lookup):
    """Devuelve True si el esqueleto tiene controles `IK_Foot` + restricciones IK activas en piernas."""
    if not ("IK_Foot_L" in lookup and "IK_Foot_R" in lookup):
        return False
    for key in ("Shin_L", "Shin_R"):
        bname = lookup.get(key)
        if not bname:
            return False
        pb = arm_obj.pose.bones.get(bname)
        if pb is None or not any(c.type == 'IK' and c.influence > 0.5 for c in pb.constraints):
            return False
    return True


def _measure_leg_length(arm_obj, lookup):
    ul = arm_obj.data.bones.get(lookup.get("Leg_L", ""))
    ll = arm_obj.data.bones.get(lookup.get("Shin_L", ""))
    if ul and ll:
        return max(0.35, ul.length + ll.length)
    return 0.76


def _ik_walk_foot_sample(phase01, step_len, lift_h, short_step=False):
    """
    Muestrea trayectoria periódica [0, 1) del pie IK sin deslizamiento en apoyo:
      0.00 = Contacto (talón), 0.13 = Planta plana, 0.25 = Passing, 0.38 = Despegue talón,
      0.50 = Empuje dedos, 0.63 = Elevación swing, 0.75 = Rodilla alta, 0.88 = Extensión ataque.
    Retorna (dy, dz, foot_rx_deg, toe_rx_deg).
    """
    p = phase01 % 1.0
    ang_s = 0.65 if short_step else 1.0
    anchors = [
        (0.00, -step_len * 0.92, lift_h * 0.08, -18.0 * ang_s,   4.0 * ang_s),
        (0.10, -step_len * 0.48, 0.0,             0.0,           0.0),
        (0.24,  0.0,             0.0,             0.0,           0.0),
        (0.36,  step_len * 0.54, lift_h * 0.34,  22.0 * ang_s, -18.0 * ang_s),
        (0.46,  step_len * 0.92, lift_h * 0.66,  32.0 * ang_s, -22.0 * ang_s),
        (0.62,  step_len * 0.28, lift_h * 1.00,  14.0 * ang_s,  -6.0 * ang_s),
        (0.76, -step_len * 0.24, lift_h * 1.15,  -6.0 * ang_s,   0.0),
        (0.89, -step_len * 0.80, lift_h * 0.58, -18.0 * ang_s,   4.0 * ang_s),
        (1.00, -step_len * 0.92, lift_h * 0.08, -18.0 * ang_s,   4.0 * ang_s),
    ]
    for i in range(len(anchors) - 1):
        p0, dy0, dz0, fr0, tr0 = anchors[i]
        p1, dy1, dz1, fr1, tr1 = anchors[i + 1]
        if p0 <= p <= p1 + 1e-6:
            u = 0.0 if (p1 - p0) < 1e-6 else max(0.0, min(1.0, (p - p0) / (p1 - p0)))
            # Suavizado coseno solo en oscilación aérea para apoyo lineal sin patinar
            if i >= 4:
                u = 0.5 - 0.5 * math.cos(math.pi * u)
            return (
                dy0 + (dy1 - dy0) * u,
                dz0 + (dz1 - dz0) * u,
                fr0 + (fr1 - fr0) * u,
                tr0 + (tr1 - tr0) * u,
            )
    return (-step_len * 0.90, lift_h * 0.12, -18.0 * ang_s, 4.0 * ang_s)


def _bow_arm_is_forward_at_rest(arm_obj, lookup, key="Arm_L"):
    b = arm_obj.data.bones.get(lookup.get(key, ""))
    if b is None or b.length < 1e-4:
        return False
    d = (b.tail_local - b.head_local).normalized()
    return d.y < -0.45 and d.z > -0.65


# =============================================================================
# 1. WALK — Ciclo en bucle in-place de 30 frames a 30 FPS
# =============================================================================

def generate_walk_action(arm_obj, lookup, action_name="Walk", heavy=False, short_step=False, bow_hold=False, bow_side="L", wings=False, cape=False, sword_guard_arm=False, staff_hold=False, robe_safe=False, push_nla=PUSH_TO_NLA):
    """
    Ciclo natural de caminata (30 frames @ 30 FPS):
      - Movimiento vertical (doble rebote por zancada) + desplazamiento lateral de cadera
      - En rigs con Leg IK conduce `IK_Foot.L/R`, `Pole_Knee.L/R` y `Toe.L/R` con planta firme
      - Contrapposto de torso, pecho, hombros (`Shoulder.L/R`) y estabilización cervical (`Neck` + `Head`)
    """
    act = begin_clean_action(arm_obj, action_name, FPS)
    use_ik = has_active_leg_ik(arm_obj, lookup)
    leg_len = _measure_leg_length(arm_obj, lookup)
    prev_eulers = {}

    step_ang = 18.0 if short_step else (28.0 if heavy else 36.0)
    arm_swing = 18.0 if short_step else (26.0 if heavy else 35.0)
    bob_amp = leg_len * (0.008 if robe_safe else (0.024 if short_step else (0.062 if heavy else (0.034 if use_ik else 0.044))))
    hip_base_z = 0.015 if robe_safe else (-leg_len * (0.045 if short_step else (0.105 if use_ik else 0.082)))
    step_len = leg_len * (0.18 if short_step else (0.28 if heavy else (0.43 if use_ik else 0.32)))
    lift_h = leg_len * (0.06 if short_step else (0.095 if heavy else (0.082 if use_ik else 0.115)))
    lat_shift = 0.032 if short_step else (0.062 if heavy else 0.042)
    hip_roll = 7.0 if heavy else 4.8
    spine_lean = 9.0 if heavy else 11.0
    knee_max = 18.0 if short_step else (40.0 if heavy else 50.0)

    # Puntos clave biomecánicos (1=Contacto Izq, 5=Caída, 8=Passing, 12=Punto Alto,
    # 16=Contacto Der, 20=Caída, 23=Passing, 27=Punto Alto, 30=Cierre exacto = Frame 1)
    keyframes = [1, 5, 8, 12, 16, 20, 23, 27, 30]
    span = 29.0

    for f in keyframes:
        p01 = (f - 1) / span
        t = 2.0 * math.pi * p01
        stride = math.cos(t)            # +1 pierna Izq adelante, -1 pierna Der adelante
        pass_w = math.sin(t)            # +1 apoyo Izq, -1 apoyo Der
        dbl_bob = -math.cos(2.0 * t - 1.65)  # Mínimo en Absorción (f=5/20), Máximo en High (f=12/27)
        arm_ov = math.cos(t - 0.35)     # Leve retraso elástico en brazos
        torso_ov = math.cos(t - 0.22)   # Contrapposto del torso
        head_ov = math.cos(t - 0.48)
        hip_z = hip_base_z + dbl_bob * bob_amp

        reset_pose(arm_obj)
        pose_bone(
            arm_obj, lookup, "Hips",
            rx_deg=(1.2 + math.sin(2.0 * t) * 0.8 if robe_safe else 3.5 + math.sin(2.0 * t) * 2.5),
            ry_deg=pass_w * (1.2 if robe_safe else hip_roll),
            rz_deg=stride * (9.5 if heavy else 7.5),
            loc=(pass_w * lat_shift, 0.0, hip_z),
        )
        pose_bone(
            arm_obj, lookup, "Spine",
            rx_deg=spine_lean * 0.55 + math.cos(2.0 * t) * 2.0,
            ry_deg=-pass_w * hip_roll * 0.75,
            rz_deg=-torso_ov * (8.5 if heavy else 7.0),
        )
        pose_bone(
            arm_obj, lookup, "Chest",
            rx_deg=spine_lean * 0.45 + math.cos(2.0 * t) * 1.0,
            ry_deg=-pass_w * hip_roll * 0.65,
            rz_deg=-torso_ov * (7.5 if heavy else 6.0),
        )
        pose_bone(
            arm_obj, lookup, "Neck",
            rx_deg=-spine_lean * 0.35,
            ry_deg=pass_w * 2.0,
            rz_deg=head_ov * 3.5,
        )
        pose_bone(
            arm_obj, lookup, "Head",
            rx_deg=-spine_lean * 0.40 - math.cos(2.0 * t) * 2.0,
            ry_deg=pass_w * 1.5,
            rz_deg=head_ov * 4.5,
        )

        if use_ik:
            l_dy, l_dz, l_frx, l_trx = _ik_walk_foot_sample(p01, step_len, lift_h, short_step)
            r_dy, r_dz, r_frx, r_trx = _ik_walk_foot_sample(p01 + 0.5, step_len, lift_h, short_step)
            pose_bone(arm_obj, lookup, "IK_Foot_L", rx_deg=l_frx, ry_deg=pass_w * 2.5, loc=(0.012, l_dy, l_dz))
            pose_bone(arm_obj, lookup, "IK_Foot_R", rx_deg=r_frx, ry_deg=pass_w * 2.5, loc=(-0.012, r_dy, r_dz))
            pose_bone(arm_obj, lookup, "Toe_L", rx_deg=l_trx)
            pose_bone(arm_obj, lookup, "Toe_R", rx_deg=r_trx)
            pose_bone(arm_obj, lookup, "Pole_Knee_L", loc=(0.025, l_dy * 0.65, l_dz * 0.7))
            pose_bone(arm_obj, lookup, "Pole_Knee_R", loc=(-0.025, r_dy * 0.65, r_dz * 0.7))
        else:
            # Fallback FK para esqueletos sin Leg IK
            l_lift = max(0.0, -pass_w) * (0.020 if short_step else 0.045)
            r_lift = max(0.0, pass_w) * (0.020 if short_step else 0.045)
            l_knee = 8.0 + max(0.0, -pass_w) * knee_max + max(0.0, stride) * 14.0
            r_knee = 8.0 + max(0.0, pass_w) * knee_max + max(0.0, -stride) * 14.0
            pose_bone(arm_obj, lookup, "Leg_L", rx_deg=-stride * step_ang - max(0.0, -pass_w) * 10.0, ry_deg=pass_w * 3.0, loc=(0.0, 0.0, l_lift))
            pose_bone(arm_obj, lookup, "Shin_L", rx_deg=l_knee)
            pose_bone(arm_obj, lookup, "Leg_R", rx_deg=stride * step_ang - max(0.0, pass_w) * 10.0, ry_deg=pass_w * 3.0, loc=(0.0, 0.0, r_lift))
            pose_bone(arm_obj, lookup, "Shin_R", rx_deg=r_knee)

        # Clavículas (`Shoulder`) + Balanceo opuesto de brazos, codos y muñecas (`Hand`)
        if bow_hold:
            if bow_side == "R":
                bow_fwd = _bow_arm_is_forward_at_rest(arm_obj, lookup, "Arm_R")
                pose_bone(arm_obj, lookup, "Shoulder_R", rz_deg=4.0, ry_deg=4.0)
                pose_bone(arm_obj, lookup, "Arm_R", rx_deg=(-16.0 if bow_fwd else -38.0) + dbl_bob * 4.0, ry_deg=8.0, rz_deg=-torso_ov * 4.0)
                pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=(-4.0 if bow_fwd else -12.0))
                pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=arm_ov * 3.0, rz_deg=-arm_ov * 5.0)
                pose_bone(arm_obj, lookup, "Arm_L", rx_deg=arm_ov * arm_swing * 0.70, ry_deg=-8.0 - max(0.0, arm_ov) * 6.0)
                pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-24.0 - max(0.0, arm_ov) * 16.0)
            else:
                bow_fwd = _bow_arm_is_forward_at_rest(arm_obj, lookup, "Arm_L")
                pose_bone(arm_obj, lookup, "Shoulder_L", rz_deg=-4.0, ry_deg=-4.0)
                pose_bone(arm_obj, lookup, "Arm_L", rx_deg=(-16.0 if bow_fwd else -52.0) + dbl_bob * 4.0, ry_deg=6.0, rz_deg=torso_ov * 4.0)
                pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=(-4.0 if bow_fwd else 8.0))
                pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=-arm_ov * 3.0, rz_deg=arm_ov * 5.0)
                pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-arm_ov * arm_swing * 0.70, ry_deg=8.0 + max(0.0, -arm_ov) * 6.0)
                pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-24.0 - max(0.0, -arm_ov) * 16.0)
        elif staff_hold:
            pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-2.0 - dbl_bob * 2.5, rz_deg=-arm_ov * 6.0)
            pose_bone(arm_obj, lookup, "Arm_L", rx_deg=arm_ov * arm_swing - 10.0, ry_deg=-7.0 - abs(arm_ov) * 5.0)
            pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-24.0 - max(0.0, -arm_ov) * 20.0)
            pose_bone(arm_obj, lookup, "Hand_L", rx_deg=arm_ov * 6.0)
            pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=2.0 + dbl_bob * 2.0, rz_deg=-arm_ov * 4.0)
            pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-arm_ov * 10.0 - 12.0, ry_deg=10.0)
            pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-10.0 - max(0.0, arm_ov) * 6.0)
            pose_bone(arm_obj, lookup, "Hand_R", rx_deg=8.0)
        else:
            pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-2.0 - dbl_bob * 2.5, rz_deg=-arm_ov * 6.0)
            pose_bone(arm_obj, lookup, "Arm_L", rx_deg=arm_ov * arm_swing - 6.0, ry_deg=-7.0 - abs(arm_ov) * 5.0)
            pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-22.0 - max(0.0, -arm_ov) * 24.0)
            pose_bone(arm_obj, lookup, "Hand_L", rx_deg=arm_ov * 6.0)

            r_bias = -20.0 if sword_guard_arm else -10.0
            r_mult = 0.65 if sword_guard_arm else 1.0
            pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=2.0 + dbl_bob * 2.5, rz_deg=-arm_ov * 5.0)
            pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-arm_ov * arm_swing * r_mult + r_bias, ry_deg=9.0 + abs(arm_ov) * 6.0)
            pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-14.0 - max(0.0, arm_ov) * 16.0)
            pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-arm_ov * 5.0, rz_deg=-4.0)

        if cape and "Cape" in lookup:
            cape_w = math.cos(2.0 * t - 0.85)
            cape_rx = (-2.0 if "Chest" in lookup else 16.0) + cape_w * 7.0
            pose_bone(arm_obj, lookup, "Cape", rx_deg=cape_rx, ry_deg=-pass_w * 7.0, rz_deg=-stride * 5.0)
        if wings and "Wing_L" in lookup and "Wing_R" in lookup:
            wp = math.cos(2.0 * t - 0.70)
            pose_bone(arm_obj, lookup, "Wing_L", rx_deg=8.0 + wp * 7.0, ry_deg=-8.0 - wp * 12.0, rz_deg=-4.0 - torso_ov * 6.0)
            pose_bone(arm_obj, lookup, "Wing_R", rx_deg=8.0 + wp * 7.0, ry_deg=8.0 + wp * 12.0, rz_deg=4.0 + torso_ov * 6.0)

        key_resolved_bones(arm_obj, lookup, f, prev_eulers)

    apply_bezier_curves(act, arm_obj, cyclic=True)
    finalize_action_and_nla(arm_obj, act, action_name, 1, 30, push_nla=push_nla)
    return act


# =============================================================================
# 2. RUN — Ciclo atlético en bucle in-place de 18 frames @ 30 FPS (con fase de vuelo)
# =============================================================================

def generate_run_action(arm_obj, lookup, action_name="Run", heavy=False, short_step=False, bow_hold=False, bow_side="L", wings=False, cape=False, sword_guard_arm=False, staff_hold=False, robe_safe=False, push_nla=PUSH_TO_NLA):
    """
    Ciclo dinámico de carrera (18 frames @ 30 FPS):
      - Cuerpo marcadamente inclinado hacia adelante (~20-26 grados)
      - Zancada amplia con mayor flexión de rodillas, hombros y codos bombeando
      - Fase de vuelo clara en frames 7 y 16 (cadera en su punto más alto, ambos pies IK en el aire)
    """
    act = begin_clean_action(arm_obj, action_name, FPS)
    use_ik = has_active_leg_ik(arm_obj, lookup)
    leg_len = _measure_leg_length(arm_obj, lookup)
    leg_scale = leg_len / 0.76
    prev_eulers = {}

    lean = 18.0 if heavy else 24.0
    stride_f = 22.0 if short_step else (42.0 if heavy else 50.0)
    stride_b = 18.0 if short_step else (34.0 if heavy else 42.0)
    arm_amp = 42.0 if heavy else 56.0
    flight_z = 0.085 if heavy else 0.105
    squash_z = -0.085 if heavy else -0.075

    # Fases exactas del ciclo de 18 frames:
    # (frame, z_hip, hip_rx, hip_rz, l_leg, l_shin, l_lift, r_leg, r_shin, r_lift, arm_phase, roll)
    beats = [
        # 1: Contacto Izq (pie izquierdo entra delante, derecho empuja atrás)
        (1,  -0.030,  8.0, -10.0, -stride_f * 0.85, 20.0, 0.01,  stride_b * 0.82, 28.0, 0.00,  0.85,  5.0),
        # 3: Amortiguación / Drive Izq (punto más bajo, rodilla absorbe impacto y derecha se recoge alta)
        (3,   squash_z, 10.0, -4.0, -18.0,           42.0, 0.00, -10.0,           82.0, 0.05,  0.30,  7.0),
        # 5: Despegue Izq (pierna izquierda extiende atrás impulsando el cuerpo al aire)
        (5,   0.020,  6.0,  6.0,   stride_b * 0.78,  14.0, 0.02, -stride_f * 0.86, 62.0, 0.06, -0.45,  2.0),
        # 7: FASE DE VUELO #1 (punto más alto del arco: ambos pies despegan del suelo!)
        (7,   flight_z, 4.0, 12.0, stride_b * 0.96,  58.0, 0.08, -stride_f * 1.00, 44.0, 0.08, -1.00, -4.0),
        # 10: Contacto Der (espejo exacto de frame 1)
        (10, -0.030,  8.0,  10.0,  stride_b * 0.82,  28.0, 0.00, -stride_f * 0.85, 20.0, 0.01, -0.85, -5.0),
        # 12: Amortiguación / Drive Der
        (12,  squash_z, 10.0, 4.0, -10.0,           82.0, 0.05, -18.0,           42.0, 0.00, -0.30, -7.0),
        # 14: Despegue Der
        (14,  0.020,  6.0, -6.0,  -stride_f * 0.86,  62.0, 0.06,  stride_b * 0.78, 14.0, 0.02,  0.45, -2.0),
        # 16: FASE DE VUELO #2 (segundo ápice aéreo)
        (16,  flight_z, 4.0, -12.0, -stride_f * 1.00, 44.0, 0.08, stride_b * 0.96, 58.0, 0.08,  1.00,  4.0),
        # 18: Cierre exacto en fase Contacto Izq para loop perfecto
        (18, -0.030,  8.0, -10.0, -stride_f * 0.85, 20.0, 0.01,  stride_b * 0.82, 28.0, 0.00,  0.85,  5.0),
    ]

    # Trayectoria IK aterrizada de carrera rápida sin flotación aérea (escalada a leg_len)
    run_s = 0.24 if short_step else (0.42 if heavy else 0.50)
    ik_run_beats = {
        1:  ((-run_s * 0.94, 0.008, -14.0,   4.0), ( run_s * 0.86, 0.034,  28.0, -22.0)),
        3:  ((-run_s * 0.30, 0.000,   0.0,   0.0), ( run_s * 0.10, 0.155,  22.0,  -8.0)),
        5:  (( run_s * 0.44, 0.014,  18.0, -16.0), (-run_s * 0.56, 0.115, -12.0,   0.0)),
        7:  (( run_s * 0.92, 0.044,  32.0, -20.0), (-run_s * 0.92, 0.018, -16.0,   4.0)),
        10: (( run_s * 0.86, 0.034,  28.0, -22.0), (-run_s * 0.94, 0.008, -14.0,   4.0)),
        12: (( run_s * 0.10, 0.155,  22.0,  -8.0), (-run_s * 0.30, 0.000,   0.0,   0.0)),
        14: ((-run_s * 0.56, 0.115, -12.0,   0.0), ( run_s * 0.44, 0.014,  18.0, -16.0)),
        16: ((-run_s * 0.92, 0.018, -16.0,   4.0), ( run_s * 0.92, 0.044,  32.0, -20.0)),
        18: ((-run_s * 0.94, 0.008, -14.0,   4.0), ( run_s * 0.86, 0.034,  28.0, -22.0)),
    }
    ik_hip_z = {1: -0.095, 3: -0.125, 5: -0.082, 7: -0.068, 10: -0.095, 12: -0.125, 14: -0.082, 16: -0.068, 18: -0.095}

    for f, hz, hrx, hrz, ll, ls, llf, rl, rs, rlf, ap, roll in beats:
        reset_pose(arm_obj)
        lat = roll * 0.007 * leg_scale
        hz_eff = (0.018 * leg_scale if robe_safe else (ik_hip_z[f] * leg_scale if use_ik else hz))
        hrx_eff = 1.5 if robe_safe else hrx
        roll_eff = roll * 0.25 if robe_safe else roll
        pose_bone(arm_obj, lookup, "Hips", rx_deg=hrx_eff, ry_deg=roll_eff, rz_deg=hrz, loc=(lat, -0.03 * leg_scale, hz_eff))
        pose_bone(arm_obj, lookup, "Spine", rx_deg=(lean + hrx * 0.2) * 0.55, ry_deg=-roll_eff * 0.80, rz_deg=-hrz * 0.85)
        pose_bone(arm_obj, lookup, "Chest", rx_deg=(lean + hrx * 0.2) * 0.45, ry_deg=-roll_eff * 0.70, rz_deg=-hrz * 0.75)
        pose_bone(arm_obj, lookup, "Neck", rx_deg=-(lean * 0.34), ry_deg=roll * 0.25, rz_deg=hrz * 0.40)
        pose_bone(arm_obj, lookup, "Head", rx_deg=-(lean * 0.40), ry_deg=roll * 0.20, rz_deg=hrz * 0.50)

        if use_ik:
            (ldy, ldz, lfrx, ltrx), (rdy, rdz, rfrx, rtrx) = ik_run_beats[f]
            pose_bone(arm_obj, lookup, "IK_Foot_L", rx_deg=lfrx, ry_deg=roll * 0.35, loc=(0.015 * leg_scale, ldy * leg_len, ldz * leg_len))
            pose_bone(arm_obj, lookup, "IK_Foot_R", rx_deg=rfrx, ry_deg=roll * 0.35, loc=(-0.015 * leg_scale, rdy * leg_len, rdz * leg_len))
            pose_bone(arm_obj, lookup, "Toe_L", rx_deg=ltrx)
            pose_bone(arm_obj, lookup, "Toe_R", rx_deg=rtrx)
            pose_bone(arm_obj, lookup, "Pole_Knee_L", loc=(0.035 * leg_scale, ldy * leg_len * 0.70, ldz * leg_len * 0.65))
            pose_bone(arm_obj, lookup, "Pole_Knee_R", loc=(-0.035 * leg_scale, rdy * leg_len * 0.70, rdz * leg_len * 0.65))
        else:
            pose_bone(arm_obj, lookup, "Leg_L", rx_deg=ll, ry_deg=roll * 0.4, loc=(0.0, 0.0, llf))
            pose_bone(arm_obj, lookup, "Shin_L", rx_deg=ls)
            pose_bone(arm_obj, lookup, "Leg_R", rx_deg=rl, ry_deg=roll * 0.4, loc=(0.0, 0.0, rlf))
            pose_bone(arm_obj, lookup, "Shin_R", rx_deg=rs)

        if bow_hold:
            if bow_side == "R":
                bow_fwd = _bow_arm_is_forward_at_rest(arm_obj, lookup, "Arm_R")
                pose_bone(arm_obj, lookup, "Shoulder_R", rz_deg=6.0)
                pose_bone(arm_obj, lookup, "Arm_R", rx_deg=(-24.0 if bow_fwd else -46.0) + ap * 6.0, ry_deg=8.0, rz_deg=-hrz * 0.5)
                pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=(-4.0 if bow_fwd else -10.0))
                pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=abs(ap) * 4.0, rz_deg=ap * 8.0)
                pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-ap * arm_amp * 0.65, ry_deg=-12.0)
                pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-54.0 - max(0.0, -ap) * 20.0)
            else:
                bow_fwd = _bow_arm_is_forward_at_rest(arm_obj, lookup, "Arm_L")
                pose_bone(arm_obj, lookup, "Shoulder_L", rz_deg=-6.0)
                pose_bone(arm_obj, lookup, "Arm_L", rx_deg=(-26.0 if bow_fwd else -58.0) - ap * 6.0, ry_deg=6.0, rz_deg=hrz * 0.5)
                pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=(-4.0 if bow_fwd else 6.0))
                pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=-abs(ap) * 4.0, rz_deg=-ap * 8.0)
                pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-ap * arm_amp * 0.65, ry_deg=12.0)
                pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-54.0 - max(0.0, ap) * 20.0)
        elif staff_hold:
            pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-4.0 - abs(ap) * 3.0, rz_deg=ap * 10.0)
            pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-ap * arm_amp - 8.0, ry_deg=-10.0 - abs(ap) * 8.0)
            pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-50.0 - max(0.0, ap) * 22.0)
            pose_bone(arm_obj, lookup, "Hand_L", rx_deg=-ap * 10.0)
            pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=4.0 + abs(ap) * 3.0, rz_deg=ap * 6.0)
            pose_bone(arm_obj, lookup, "Arm_R", rx_deg=ap * 14.0 - 16.0, ry_deg=12.0)
            pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-14.0)
            pose_bone(arm_obj, lookup, "Hand_R", rx_deg=14.0)
        else:
            # Hombros y codos flexionados bombeando con energía
            pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-4.0 - abs(ap) * 3.0, rz_deg=ap * 10.0)
            pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-ap * arm_amp - 8.0, ry_deg=-10.0 - abs(ap) * 8.0)
            pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-56.0 - max(0.0, ap) * 26.0)
            pose_bone(arm_obj, lookup, "Hand_L", rx_deg=-ap * 10.0)
            if sword_guard_arm:
                pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=4.0 + abs(ap) * 3.0, rz_deg=ap * 7.0)
                pose_bone(arm_obj, lookup, "Arm_R", rx_deg=ap * arm_amp * 0.68 - 22.0, ry_deg=16.0 + abs(ap) * 10.0, rz_deg=-10.0)
                pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-42.0 - max(0.0, -ap) * 20.0)
                pose_bone(arm_obj, lookup, "Hand_R", rx_deg=ap * 8.0, rz_deg=-6.0)
            else:
                pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=4.0 + abs(ap) * 3.0, rz_deg=ap * 10.0)
                pose_bone(arm_obj, lookup, "Arm_R", rx_deg=ap * arm_amp - 8.0, ry_deg=10.0 + abs(ap) * 8.0)
                pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-56.0 - max(0.0, -ap) * 26.0)
                pose_bone(arm_obj, lookup, "Hand_R", rx_deg=ap * 10.0)

        if cape and "Cape" in lookup:
            cape_base = 2.0 if "Chest" in lookup else 28.0
            pose_bone(arm_obj, lookup, "Cape", rx_deg=cape_base + (hz * 50.0), ry_deg=-roll * 1.1, rz_deg=-hrz * 0.5)
        if wings and "Wing_L" in lookup and "Wing_R" in lookup:
            pose_bone(arm_obj, lookup, "Wing_L", rx_deg=18.0, ry_deg=-16.0 - hz * 90.0, rz_deg=-12.0 - hrz * 0.4)
            pose_bone(arm_obj, lookup, "Wing_R", rx_deg=18.0, ry_deg=16.0 + hz * 90.0, rz_deg=12.0 + hrz * 0.4)

        key_resolved_bones(arm_obj, lookup, f, prev_eulers)

    apply_bezier_curves(act, arm_obj, cyclic=True)
    finalize_action_and_nla(arm_obj, act, action_name, 1, 18, push_nla=push_nla)
    return act


# =============================================================================
# 3. SWORD_ATTACK — Acción en 3 fases claras de 24 frames @ 30 FPS
# =============================================================================

def generate_sword_attack_action(arm_obj, lookup, action_name="Sword_Attack", heavy=False, wings=False, cape=False, robe_safe=False, push_nla=PUSH_TO_NLA):
    """
    Ataque con espada de 24 frames @ 30 FPS dividido en tres fases claras:
      - Anticipación (frames 1–7): brazo derecho hacia atrás/arriba y giro de torso cargando el golpe.
      - Impacto (frames 8–12): corte diagonal rápido arriba-derecha -> abajo-izquierda con inercia de cadera.
      - Recuperación (frames 13–24): regreso fluido a pose de guardia (`Idle`).
    """
    act = begin_clean_action(arm_obj, action_name, FPS)
    use_ik = has_active_leg_ik(arm_obj, lookup)
    leg_len = _measure_leg_length(arm_obj, lookup)
    leg_scale = leg_len / 0.76
    prev_eulers = {}
    torso_mult = 1.10 if heavy else 1.0

    def pose_legs_ik(l_loc, l_rx, l_toe, r_loc, r_rx, r_toe, pole_l=(0.04, -0.10, 0.0), pole_r=(-0.04, 0.08, 0.0)):
        pose_bone(arm_obj, lookup, "IK_Foot_L", rx_deg=l_rx, loc=(l_loc[0] * leg_scale, l_loc[1], l_loc[2] * leg_scale))
        pose_bone(arm_obj, lookup, "Toe_L", rx_deg=l_toe)
        pose_bone(arm_obj, lookup, "IK_Foot_R", rx_deg=r_rx, loc=(r_loc[0] * leg_scale, r_loc[1], r_loc[2] * leg_scale))
        pose_bone(arm_obj, lookup, "Toe_R", rx_deg=r_toe)
        pose_bone(arm_obj, lookup, "Pole_Knee_L", loc=(pole_l[0] * leg_scale, pole_l[1] * leg_scale, pole_l[2] * leg_scale))
        pose_bone(arm_obj, lookup, "Pole_Knee_R", loc=(pole_r[0] * leg_scale, pole_r[1] * leg_scale, pole_r[2] * leg_scale))

    def set_guard_pose():
        reset_pose(arm_obj)
        if SET_IDLE_GUARD_BASE:
            pose_bone(arm_obj, lookup, "Hips", rx_deg=(1.0 if robe_safe else 4.0), rz_deg=-6.0, loc=(0.0, 0.0, (0.015 if robe_safe else (-leg_len * 0.07 if use_ik else 0.0))))
            pose_bone(arm_obj, lookup, "Spine", rx_deg=3.0, rz_deg=4.0)
            pose_bone(arm_obj, lookup, "Chest", rx_deg=3.0, rz_deg=4.0)
            pose_bone(arm_obj, lookup, "Neck", rx_deg=-2.0)
            pose_bone(arm_obj, lookup, "Head", rx_deg=-3.0, rz_deg=0.0)
            if use_ik:
                pose_legs_ik((0.02, -leg_len * 0.14, 0.0), 0.0, 0.0, (-0.02, leg_len * 0.12, 0.0), 4.0, -4.0)
            else:
                pose_bone(arm_obj, lookup, "Leg_L", rx_deg=-10.0)
                pose_bone(arm_obj, lookup, "Shin_L", rx_deg=14.0)
                pose_bone(arm_obj, lookup, "Leg_R", rx_deg=8.0)
                pose_bone(arm_obj, lookup, "Shin_R", rx_deg=12.0)
            pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=4.0, rz_deg=-4.0)
            pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-18.0, ry_deg=10.0)
            pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-24.0)
            pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-6.0)
            pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-4.0, rz_deg=4.0)
            pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-14.0, ry_deg=-10.0)
            pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-24.0)
            if cape:
                pose_bone(arm_obj, lookup, "Cape", rx_deg=10.0)

    # Frame 1: Guardia Inicial
    set_guard_pose()
    key_resolved_bones(arm_obj, lookup, 1, prev_eulers)

    # --- FASE 1: ANTICIPACIÓN (Frames 1-7) ---
    # Frame 4: Inicio de carga girando torso a la derecha y elevando hombro/brazo arriba-derecha
    reset_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=(-1.0 if robe_safe else -2.0), rz_deg=-10.0 * torso_mult, loc=(-0.02, 0.03, (0.015 if robe_safe else (-0.08 if use_ik else -0.04))))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=-2.0, rz_deg=-8.0 * torso_mult)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=-3.0, rz_deg=-10.0 * torso_mult)
    pose_bone(arm_obj, lookup, "Neck", rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Head", rz_deg=16.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=14.0, rz_deg=-6.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-82.0, ry_deg=-20.0, rz_deg=-8.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-14.0)
    pose_bone(arm_obj, lookup, "Hand_R", rx_deg=10.0, ry_deg=-8.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-4.0, rz_deg=6.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-20.0, ry_deg=-18.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-28.0)
    if use_ik:
        pose_legs_ik((0.02, -leg_len * 0.16, 0.02), -6.0, 4.0, (-0.02, leg_len * 0.15, 0.0), 0.0, 0.0)
    else:
        pose_bone(arm_obj, lookup, "Leg_L", rx_deg=-16.0)
        pose_bone(arm_obj, lookup, "Shin_L", rx_deg=24.0)
        pose_bone(arm_obj, lookup, "Leg_R", rx_deg=14.0)
        pose_bone(arm_obj, lookup, "Shin_R", rx_deg=20.0)
    if cape:
        pose_bone(arm_obj, lookup, "Cape", rx_deg=8.0, ry_deg=10.0)
    key_resolved_bones(arm_obj, lookup, 4, prev_eulers)

    # Frame 7: Máxima Anticipación alta arriba-derecha abierta (silueta heroica sobre hombro)
    reset_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=(-1.5 if robe_safe else -4.0), ry_deg=(0.0 if robe_safe else -4.0), rz_deg=-14.0 * torso_mult, loc=(-0.03, 0.05, (0.020 if robe_safe else (-0.09 if use_ik else -0.07))))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=-4.0, ry_deg=-2.0, rz_deg=-10.0 * torso_mult)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=-5.0, ry_deg=-3.0, rz_deg=-12.0 * torso_mult)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=2.0, rz_deg=12.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=3.0, rz_deg=22.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=18.0, rz_deg=-8.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-126.0, ry_deg=-34.0, rz_deg=-10.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=8.0)
    pose_bone(arm_obj, lookup, "Hand_R", rx_deg=14.0, ry_deg=-10.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-6.0, rz_deg=8.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-24.0, ry_deg=-16.0, rz_deg=14.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-32.0)
    if use_ik:
        pose_legs_ik((0.02, -leg_len * 0.14, 0.04), -12.0, 6.0, (-0.02, leg_len * 0.18, 0.0), 0.0, 0.0)
    else:
        pose_bone(arm_obj, lookup, "Leg_L", rx_deg=-22.0, loc=(0.0, 0.0, 0.02))
        pose_bone(arm_obj, lookup, "Shin_L", rx_deg=32.0)
        pose_bone(arm_obj, lookup, "Leg_R", rx_deg=18.0)
        pose_bone(arm_obj, lookup, "Shin_R", rx_deg=24.0)
    if cape:
        pose_bone(arm_obj, lookup, "Cape", rx_deg=6.0, ry_deg=16.0)
    if wings:
        pose_bone(arm_obj, lookup, "Wing_L", rx_deg=16.0, ry_deg=-26.0, rz_deg=16.0)
        pose_bone(arm_obj, lookup, "Wing_R", rx_deg=16.0, ry_deg=26.0, rz_deg=-16.0)
    key_resolved_bones(arm_obj, lookup, 7, prev_eulers)

    # --- FASE 2: IMPACTO (Frames 8-12): Arriba-Derecha -> Abajo-Izquierda por delante ---
    # Frame 8: La cadera entra adelante-izquierda y el brazo inicia la bajada diagonal
    reset_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=(2.0 if robe_safe else 10.0), ry_deg=(1.0 if robe_safe else 4.0), rz_deg=8.0 * torso_mult, loc=(0.02, -0.07, (0.025 if robe_safe else (-0.10 if use_ik else -0.08))))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=6.0, ry_deg=2.0, rz_deg=6.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=7.0, ry_deg=2.0, rz_deg=6.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=-5.0, rz_deg=-8.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-8.0, rz_deg=-12.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=4.0, rz_deg=8.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-96.0, ry_deg=6.0, rz_deg=4.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-18.0)
    pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-8.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-6.0, rz_deg=-6.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=4.0, ry_deg=-24.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-26.0)
    if use_ik:
        pose_legs_ik((0.03, -leg_len * 0.24, 0.0), 0.0, 0.0, (-0.02, leg_len * 0.19, 0.02), 14.0, -12.0)
    else:
        pose_bone(arm_obj, lookup, "Leg_L", rx_deg=-28.0)
        pose_bone(arm_obj, lookup, "Shin_L", rx_deg=36.0)
        pose_bone(arm_obj, lookup, "Leg_R", rx_deg=20.0)
        pose_bone(arm_obj, lookup, "Shin_R", rx_deg=18.0)
    if cape:
        pose_bone(arm_obj, lookup, "Cape", rx_deg=-8.0, ry_deg=-6.0)
    key_resolved_bones(arm_obj, lookup, 8, prev_eulers)

    # Frame 10: PICO DE IMPACTO — tajo diagonal frontal rápido arriba-der -> abajo-izq!
    reset_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=(2.5 if robe_safe else 14.0), ry_deg=(1.5 if robe_safe else 6.0), rz_deg=16.0 * torso_mult, loc=(0.04, -0.11, (0.025 if robe_safe else (-0.11 if use_ik else -0.10))))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=9.0, ry_deg=4.0, rz_deg=12.0 * torso_mult)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=10.0, ry_deg=4.0, rz_deg=14.0 * torso_mult)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=-8.0, rz_deg=-16.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-12.0, rz_deg=-24.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=-8.0, rz_deg=12.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-64.0, ry_deg=-18.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-12.0, rz_deg=8.0)
    pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-24.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-8.0, rz_deg=-10.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=18.0, ry_deg=-28.0, rz_deg=18.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-22.0)
    if use_ik:
        pose_legs_ik((0.03, -leg_len * 0.25, 0.0), 0.0, 0.0, (-0.02, leg_len * 0.20, 0.04), 22.0, -18.0)
    else:
        pose_bone(arm_obj, lookup, "Leg_L", rx_deg=-32.0)
        pose_bone(arm_obj, lookup, "Shin_L", rx_deg=40.0)
        pose_bone(arm_obj, lookup, "Leg_R", rx_deg=26.0)
        pose_bone(arm_obj, lookup, "Shin_R", rx_deg=20.0)
    if cape:
        pose_bone(arm_obj, lookup, "Cape", rx_deg=-12.0, ry_deg=-16.0)
    if wings:
        pose_bone(arm_obj, lookup, "Wing_L", rx_deg=-10.0, ry_deg=14.0, rz_deg=-26.0)
        pose_bone(arm_obj, lookup, "Wing_R", rx_deg=-10.0, ry_deg=-14.0, rz_deg=26.0)
    key_resolved_bones(arm_obj, lookup, 10, prev_eulers)

    # Frame 12: Extensión final del golpe e inercia en cadera baja-izquierda
    reset_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=(2.0 if robe_safe else 12.0), ry_deg=(1.5 if robe_safe else 6.0), rz_deg=18.0 * torso_mult, loc=(0.05, -0.12, (0.022 if robe_safe else (-0.10 if use_ik else -0.09))))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=8.0, ry_deg=4.0, rz_deg=14.0 * torso_mult)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=10.0, ry_deg=4.0, rz_deg=16.0 * torso_mult)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=-7.0, rz_deg=-18.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-12.0, rz_deg=-26.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=-10.0, rz_deg=14.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-46.0, ry_deg=-22.0, rz_deg=14.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-10.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-18.0, rz_deg=12.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-8.0, rz_deg=-12.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=22.0, ry_deg=-30.0, rz_deg=20.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-20.0)
    if use_ik:
        pose_legs_ik((0.03, -leg_len * 0.25, 0.0), 0.0, 0.0, (-0.02, leg_len * 0.20, 0.04), 22.0, -18.0)
    else:
        pose_bone(arm_obj, lookup, "Leg_L", rx_deg=-32.0)
        pose_bone(arm_obj, lookup, "Shin_L", rx_deg=40.0)
        pose_bone(arm_obj, lookup, "Leg_R", rx_deg=24.0)
        pose_bone(arm_obj, lookup, "Shin_R", rx_deg=20.0)
    if cape:
        pose_bone(arm_obj, lookup, "Cape", rx_deg=-10.0, ry_deg=-18.0)
    key_resolved_bones(arm_obj, lookup, 12, prev_eulers)

    # --- FASE 3: RECUPERACIÓN (Frames 13-24) ---
    # Frame 16: Desaceleración e inicio del regreso fluido
    reset_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=(1.5 if robe_safe else 8.0), rz_deg=8.0 * torso_mult, loc=(0.02, -0.06, (0.018 if robe_safe else (-0.08 if use_ik else -0.05))))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=6.0, rz_deg=8.0 * torso_mult)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=6.0, rz_deg=10.0 * torso_mult)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=-4.0, rz_deg=-10.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-6.0, rz_deg=-14.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=-4.0, rz_deg=8.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-26.0, ry_deg=-10.0, rz_deg=10.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-18.0, rz_deg=6.0)
    pose_bone(arm_obj, lookup, "Hand_R", rx_deg=-10.0, rz_deg=6.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=8.0, ry_deg=-20.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-24.0)
    if use_ik:
        pose_legs_ik((0.02, -leg_len * 0.20, 0.0), 0.0, 0.0, (-0.02, leg_len * 0.16, 0.01), 10.0, -8.0)
    else:
        pose_bone(arm_obj, lookup, "Leg_L", rx_deg=-20.0)
        pose_bone(arm_obj, lookup, "Shin_L", rx_deg=26.0)
        pose_bone(arm_obj, lookup, "Leg_R", rx_deg=14.0)
        pose_bone(arm_obj, lookup, "Shin_R", rx_deg=16.0)
    if cape:
        pose_bone(arm_obj, lookup, "Cape", rx_deg=-2.0, ry_deg=-10.0)
    key_resolved_bones(arm_obj, lookup, 16, prev_eulers)

    # Frame 20: Asentando hacia la guardia
    reset_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=(1.2 if robe_safe else 5.0), rz_deg=-2.0, loc=(0.01, -0.02, (0.016 if robe_safe else (-0.06 if use_ik else -0.02))))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=4.0, rz_deg=4.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=4.0, rz_deg=5.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=-2.0, rz_deg=-3.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=-3.0, rz_deg=-4.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=2.0, rz_deg=-2.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=-20.0, ry_deg=6.0, rz_deg=2.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-22.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-8.0, ry_deg=-14.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-24.0)
    if use_ik:
        pose_legs_ik((0.02, -leg_len * 0.16, 0.0), 0.0, 0.0, (-0.02, leg_len * 0.13, 0.0), 4.0, -4.0)
    else:
        pose_bone(arm_obj, lookup, "Leg_L", rx_deg=-12.0)
        pose_bone(arm_obj, lookup, "Shin_L", rx_deg=18.0)
        pose_bone(arm_obj, lookup, "Leg_R", rx_deg=10.0)
        pose_bone(arm_obj, lookup, "Shin_R", rx_deg=14.0)
    if cape:
        pose_bone(arm_obj, lookup, "Cape", rx_deg=6.0, ry_deg=-4.0)
    key_resolved_bones(arm_obj, lookup, 20, prev_eulers)

    # Frame 24: Guardia Idle limpia
    set_guard_pose()
    key_resolved_bones(arm_obj, lookup, 24, prev_eulers)

    apply_attack_curve_shaping(act, arm_obj, antic_end=7, impact_peak=10, follow_end=12)
    finalize_action_and_nla(arm_obj, act, action_name, 1, 24, push_nla=push_nla)
    return act


# =============================================================================
# API DE ALTO NIVEL & EJECUCIÓN STANDALONE
# =============================================================================

def generate_all_for_armature(arm_obj, bone_map=None, push_nla=PUSH_TO_NLA):
    lookup = build_bone_lookup(arm_obj, bone_map)
    if "Hips" not in lookup or "Spine" not in lookup:
        raise RuntimeError(f"El Armature '{arm_obj.name}' no tiene los huesos mínimos 'Hips' y 'Spine' mapeados en BONE_MAP.")
    acts = [
        generate_walk_action(arm_obj, lookup, "Walk", push_nla=push_nla),
        generate_run_action(arm_obj, lookup, "Run", push_nla=push_nla),
        generate_sword_attack_action(arm_obj, lookup, "Sword_Attack", push_nla=push_nla),
    ]
    return acts


def main():
    arm_obj = resolve_armature(ARMATURE_NAME)
    acts = generate_all_for_armature(arm_obj, BONE_MAP, push_nla=PUSH_TO_NLA)
    print(f"[OK] Generadas {len(acts)} Actions (@ {FPS} FPS, fake_user=True) en '{arm_obj.name}': {[a.name for a in acts]}")


if __name__ == "__main__":
    main()
