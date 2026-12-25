"""
auto_rig_character.py — Auto-Rigger Técnico para Personajes Low-Poly (Blender 4.x / 5.x -> Godot 4)

Construye un Armature limpio, simétrico (.L / .R) y proporcional al bounding box de cualquier
personaje low-poly, con bone roll consistente para Pose Mirror, skinning automático limpio
(límite de 4 pesos por vértice para glTF/Godot), hueso `Weapon_R` en la mano derecha e IK
opcional en piernas sin desplazamiento de pies ni inversión de rodillas.

Uso rápido en Blender (Text Editor o CLI):
  1. Cambia `MESH_OBJECT_NAME` por el nombre exacto de tu objeto malla.
  2. (Opcional) Ajusta `ARM_POSE`, `FACING_DIRECTION`, `CREATE_IK_CONSTRAINTS`, `CREATE_WEAPON_BONE`.
  3. Ejecuta el script.
"""

import math
import bmesh
import bpy
from mathutils import Vector

# =============================================================================
# CONFIGURACIÓN PRINCIPAL (Ajusta el nombre de tu personaje y opciones aquí)
# =============================================================================

MESH_OBJECT_NAME = "[NOMBRE_DEL_OBJETO_MALLA]"
ARMATURE_NAME = "Armature"

# Dirección hacia la que mira el frente del personaje en Blender ("-Y" = estándar glTF/Godot, "+Y" = inverso)
FACING_DIRECTION = "-Y"

# Prepara la malla antes de emparentar
APPLY_SCALE_AND_ROTATION = True
CENTER_XY_AND_GROUND_Z0 = True     # Centra en X/Y (0,0) y apoya la base exacta de los pies en Z=0
AUTO_JOIN_CHILD_MESHES = False     # True si tu modelo viene en varias sub-mallas seleccionadas o hijas
MERGE_CLOSE_VERTICES = False       # True solo si tu malla tiene caras sueltas que causen fallo de Heat Weighting
MERGE_DISTANCE = 0.0002

# Pose de brazos del modelo original:
#   "AUTO"    -> Detecta T-Pose, A-Pose o Brazos Caídos analizando vértices laterales
#   "T_POSE"  -> Brazos horizontales
#   "A_POSE"  -> Brazos inclinados ~40 grados hacia abajo
#   "HANGING" -> Brazos casi verticales a los costados
ARM_POSE = "AUTO"

# Muestreo inteligente de ancho de torso/caderas (evita que alas o armas largas ensanchen hombros/caderas)
USE_SLICE_PROPORTIONS = True

# Nomenclatura simétrica (.L / .R recomendada para Pose -> Copy / Paste X-Flipped Pose en Blender)
SIDE_LEFT_SUFFIX = ".L"
SIDE_RIGHT_SUFFIX = ".R"

# Hueso extra para equipar armas en Godot (BoneAttachment3D) o emparentar objetos en Blender
CREATE_WEAPON_BONE = True
WEAPON_BONE_NAME = "Weapon_R"

# Vinculación (Skinning): "AUTO" (ARMATURE_AUTO con fallback Envelope + limpieza), "ENVELOPE", "EMPTY_GROUPS"
SKIN_METHOD = "AUTO"
MAX_WEIGHTS_PER_VERTEX = 4         # Estándar glTF 2.0 / Godot 4

# Controles IK para animar sin deslizamiento de pies (brazos quedan en FK limpia para cortes de espada)
CREATE_LEG_IK = True
CREATE_ARM_IK = False              # Mantener False por defecto para animar arcos de espada en FK limpia
SHOW_BONE_AXES = False             # Cambia a True si quieres inspeccionar visualmente los ejes locales

# Proporciones base relativas a la altura total `H` (puedes afinarlas si tu personaje es muy cabezón/chibi)
PROPORTIONS = {
    "hips_z":        0.50,
    "spine_z":       0.59,
    "chest_z":       0.71,
    "neck_z":        0.81,
    "head_z":        0.86,
    "head_top_z":    1.00,
    "knee_z":        0.27,
    "ankle_z":       0.06,
    "foot_len_y":    0.10,
    "toe_len_y":     0.055,
    "leg_x":         0.088,
    "shoulder_root": 0.032,
    "shoulder_tip":  0.145,
    "upper_arm_len": 0.165,
    "lower_arm_len": 0.155,
    "hand_len":      0.065,
}


# =============================================================================
# UTILIDADES DE PREPARACIÓN DE MALLA Y ANÁLISIS DE PROPORCIONES
# =============================================================================

def _deselect_all():
    bpy.ops.object.select_all(action='DESELECT')


def _ensure_object_mode():
    if bpy.context.object and bpy.context.object.mode != 'OBJECT':
        bpy.ops.object.mode_set(mode='OBJECT')


def resolve_target_mesh(name=MESH_OBJECT_NAME):
    obj = bpy.data.objects.get(name)
    if obj and obj.type == 'MESH':
        return obj
    if name == "[NOMBRE_DEL_OBJETO_MALLA]":
        act = bpy.context.active_object
        if act and act.type == 'MESH':
            return act
        meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
        if len(meshes) == 1:
            return meshes[0]
    raise RuntimeError(
        f"No se encontró el objeto MESH '{name}'. Cambia MESH_OBJECT_NAME por el nombre exacto de tu malla."
    )


def prepare_mesh_object(mesh_obj):
    _ensure_object_mode()
    if AUTO_JOIN_CHILD_MESHES:
        parts = [mesh_obj] + [c for c in mesh_obj.children_recursive if c.type == 'MESH']
        if len(parts) > 1:
            _deselect_all()
            for p in parts:
                p.parent = None
                p.select_set(True)
            bpy.context.view_layer.objects.active = mesh_obj
            bpy.ops.object.join()
            mesh_obj = bpy.context.active_object

    # Desvincular Armature previo si re-rigeamos el mismo modelo
    for mod in list(mesh_obj.modifiers):
        if mod.type == 'ARMATURE':
            mesh_obj.modifiers.remove(mod)
    if mesh_obj.parent and mesh_obj.parent.type == 'ARMATURE':
        mw = mesh_obj.matrix_world.copy()
        mesh_obj.parent = None
        mesh_obj.matrix_world = mw
    mesh_obj.vertex_groups.clear()

    if APPLY_SCALE_AND_ROTATION:
        _deselect_all()
        mesh_obj.select_set(True)
        bpy.context.view_layer.objects.active = mesh_obj
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    if CENTER_XY_AND_GROUND_Z0:
        mw = mesh_obj.matrix_world
        world_cos = [mw @ v.co for v in mesh_obj.data.vertices]
        if world_cos:
            min_x = min(c.x for c in world_cos)
            max_x = max(c.x for c in world_cos)
            min_y = min(c.y for c in world_cos)
            max_y = max(c.y for c in world_cos)
            min_z = min(c.z for c in world_cos)
            mesh_obj.location.x -= (min_x + max_x) * 0.5
            mesh_obj.location.y -= (min_y + max_y) * 0.5
            mesh_obj.location.z -= min_z
        _deselect_all()
        mesh_obj.select_set(True)
        bpy.context.view_layer.objects.active = mesh_obj
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)

    if MERGE_CLOSE_VERTICES:
        bm = bmesh.new()
        bm.from_mesh(mesh_obj.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=MERGE_DISTANCE)
        bm.to_mesh(mesh_obj.data)
        bm.free()
        mesh_obj.data.update()

    return mesh_obj


def _symmetric_band_half_width(verts_world, z_lo, z_hi, max_clamp, min_clamp):
    """Calcula semiancho simétrico ignorando extremos asimétricos (armas/capas)."""
    band = [v for v in verts_world if z_lo <= v.z <= z_hi]
    if len(band) < 8:
        return None
    left_xs = sorted([v.x for v in band if v.x > 0.01])
    right_xs = sorted([-v.x for v in band if v.x < -0.01])
    if len(left_xs) < 3 or len(right_xs) < 3:
        return None
    # Tomamos percentil 88 en ambos lados y el mínimo simétrico para evitar picos de armas/alas
    lx = left_xs[min(len(left_xs) - 1, int(len(left_xs) * 0.88))]
    rx = right_xs[min(len(right_xs) - 1, int(len(right_xs) * 0.88))]
    sym = min(lx, rx)
    return max(min_clamp, min(max_clamp, sym))


def _detect_arm_pose(verts_world, z0, height, shoulder_x):
    if ARM_POSE != "AUTO":
        return ARM_POSE
    # Revisar primero la banda media (brazos/antebrazos) por debajo de las hombreras para evitar falsos A-Pose en armaduras anchas
    mid_arm = [v for v in verts_world if abs(v.x) > shoulder_x * 1.18 and (z0 + 0.36 * height) <= v.z <= (z0 + 0.65 * height)]
    top_arm = [v for v in verts_world if abs(v.x) > shoulder_x * 1.48 and (z0 + 0.65 * height) <= v.z <= (z0 + 0.84 * height)]
    if len(top_arm) >= 8:
        return "T_POSE"
    if len(mid_arm) < 6:
        return "HANGING"
    outer = sorted(mid_arm, key=lambda v: abs(v.x), reverse=True)[:max(4, len(mid_arm) // 6)]
    avg_x = sum(abs(v.x) for v in outer) / len(outer)
    avg_z = sum((v.z - z0) / height for v in outer) / len(outer)
    dx = max(0.02, (avg_x - shoulder_x) / height)
    dz = PROPORTIONS["chest_z"] - avg_z
    slope_deg = math.degrees(math.atan2(dz, dx))
    if slope_deg < 22.0:
        return "T_POSE"
    if slope_deg < 54.0:
        return "A_POSE"
    return "HANGING"


def compute_joint_layout(mesh_obj):
    mw = mesh_obj.matrix_world
    verts = [mw @ v.co for v in mesh_obj.data.vertices]
    if not verts:
        raise RuntimeError(f"La malla '{mesh_obj.name}' no tiene vértices.")

    xs = [v.x for v in verts]
    ys = [v.y for v in verts]
    zs = [v.z for v in verts]
    z0, z1 = min(zs), max(zs)
    height = max(0.1, z1 - z0)
    cx = (min(xs) + max(xs)) * 0.5
    fwd = -1.0 if FACING_DIRECTION.strip() == "-Y" else 1.0

    # Altura base de articulaciones desde la caja delimitadora
    hips_z = z0 + PROPORTIONS["hips_z"] * height
    spine_z = z0 + PROPORTIONS["spine_z"] * height
    chest_z = z0 + PROPORTIONS["chest_z"] * height
    neck_z = z0 + PROPORTIONS["neck_z"] * height
    head_z = z0 + PROPORTIONS["head_z"] * height
    head_top = z0 + PROPORTIONS["head_top_z"] * height
    knee_z = z0 + PROPORTIONS["knee_z"] * height
    ankle_z = z0 + PROPORTIONS["ankle_z"] * height

    # Anchura proporcional (combinando ratios con rebanadas simétricas del torso y piernas)
    leg_x = PROPORTIONS["leg_x"] * height
    sh_root_x = PROPORTIONS["shoulder_root"] * height
    sh_tip_x = PROPORTIONS["shoulder_tip"] * height

    if USE_SLICE_PROPORTIONS:
        hip_half = _symmetric_band_half_width(
            verts, z0 + 0.44 * height, z0 + 0.56 * height, 0.24 * height, 0.08 * height
        )
        if hip_half is not None:
            leg_x = max(0.068 * height, min(0.135 * height, hip_half * 0.46))

        chest_half = _symmetric_band_half_width(
            verts, z0 + 0.68 * height, z0 + 0.80 * height, 0.34 * height, 0.11 * height
        )
        if chest_half is not None:
            sh_tip_x = max(0.11 * height, min(0.26 * height, chest_half * 0.72))

    # Centro Y de torso y pies dentro del bounding box real
    torso_band = [v for v in verts if (z0 + 0.48 * height) <= v.z <= (z0 + 0.80 * height) and abs(v.x - cx) < sh_tip_x * 0.9]
    body_y = (sum(v.y for v in torso_band) / len(torso_band)) if torso_band else (min(ys) + max(ys)) * 0.5

    # Pre-flexión anatómica sutil (rodilla adelante, codo atrás) para IK limpia y deformación natural
    knee_fwd_y = body_y + fwd * (0.018 * height)
    foot_ball_y = body_y + fwd * (PROPORTIONS["foot_len_y"] * height)
    toe_tip_y = foot_ball_y + fwd * (PROPORTIONS["toe_len_y"] * height)

    # Brazos según ARM_POSE detectado (T_POSE, A_POSE o HANGING)
    arm_pose = _detect_arm_pose(verts, z0, height, sh_tip_x)
    u_len = PROPORTIONS["upper_arm_len"] * height
    l_len = PROPORTIONS["lower_arm_len"] * height
    h_len = PROPORTIONS["hand_len"] * height

    if arm_pose == "T_POSE":
        drop_deg = 4.0
    elif arm_pose == "A_POSE":
        drop_deg = 42.0
    else:  # "HANGING" (típico en personajes low-poly estilizados)
        drop_deg = 74.0

    ang = math.radians(drop_deg)
    ux = math.cos(ang)
    uz = -math.sin(ang)
    elbow_back_y = body_y - fwd * (0.018 * height)
    wrist_fwd_y = body_y + fwd * (0.014 * height)

    def _side_sign(side):
        return 1.0 if side == "L" else -1.0

    joints = {
        "meta": {
            "height": height,
            "z0": z0,
            "body_y": body_y,
            "cx": cx,
            "fwd": fwd,
            "arm_pose": arm_pose,
            "leg_x": leg_x,
            "knee_z": knee_z,
        },
        # Columna central (Root en el suelo 0,0,0)
        "Root":  (Vector((0.0, 0.0, 0.0)),            Vector((0.0, 0.0, 0.24 * height))),
        "Hips":  (Vector((cx, body_y, hips_z)),       Vector((cx, body_y, spine_z))),
        "Spine": (Vector((cx, body_y, spine_z)),      Vector((cx, body_y, chest_z))),
        "Chest": (Vector((cx, body_y, chest_z)),      Vector((cx, body_y, neck_z))),
        "Neck":  (Vector((cx, body_y, neck_z)),       Vector((cx, body_y, head_z))),
        "Head":  (Vector((cx, body_y, head_z)),       Vector((cx, body_y, head_top))),
    }

    for side in ("L", "R"):
        sx = _side_sign(side)
        sh_head = Vector((cx + sx * sh_root_x, body_y, chest_z + 0.012 * height))
        sh_tail = Vector((cx + sx * sh_tip_x, body_y, chest_z + 0.008 * height))
        elb_pos = Vector((sh_tail.x + sx * ux * u_len, elbow_back_y, sh_tail.z + uz * u_len))
        wri_pos = Vector((elb_pos.x + sx * ux * l_len * 0.92, wrist_fwd_y, elb_pos.z + uz * l_len))
        hnd_end = Vector((wri_pos.x + sx * ux * h_len * 0.85, wrist_fwd_y + fwd * (0.015 * height), wri_pos.z + uz * h_len))

        joints[f"Shoulder_{side}"] = (sh_head, sh_tail)
        joints[f"UpperArm_{side}"] = (sh_tail.copy(), elb_pos)
        joints[f"LowerArm_{side}"] = (elb_pos.copy(), wri_pos)
        joints[f"Hand_{side}"]     = (wri_pos.copy(), hnd_end)

        hip_l_x = cx + sx * leg_x
        hip_head = Vector((hip_l_x, body_y, hips_z - 0.015 * height))
        knee_pos = Vector((hip_l_x, knee_fwd_y, knee_z))
        ank_pos  = Vector((hip_l_x, body_y, ankle_z))
        ball_pos = Vector((hip_l_x, foot_ball_y, z0 + 0.012 * height))
        toe_end  = Vector((hip_l_x, toe_tip_y, z0 + 0.010 * height))

        joints[f"UpperLeg_{side}"] = (hip_head, knee_pos)
        joints[f"LowerLeg_{side}"] = (knee_pos.copy(), ank_pos)
        joints[f"Foot_{side}"]     = (ank_pos.copy(), ball_pos)
        joints[f"Toe_{side}"]      = (ball_pos.copy(), toe_end)

    return joints


# =============================================================================
# CONSTRUCCIÓN DEL ARMATURE, BONE ROLL SIMÉTRICO E IK
# =============================================================================

def _bone_name(base, side=None):
    if side is None:
        return base
    suffix = SIDE_LEFT_SUFFIX if side == "L" else SIDE_RIGHT_SUFFIX
    return f"{base}{suffix}"


def _align_bone_roll(eb, target_z_vec):
    eb.align_roll(target_z_vec.normalized())


def _compute_pole_angle(arm_obj, upper_name, lower_name, pole_name):
    """Calcula el pole_angle exacto para que la cadena IK tenga 0.000 de salto en pose de reposo."""
    upper_b = arm_obj.data.bones[upper_name]
    lower_b = arm_obj.data.bones[lower_name]
    pole_b = arm_obj.data.bones[pole_name]

    chain_dir = (lower_b.tail_local - upper_b.head_local).normalized()
    pole_vec = (pole_b.head_local - upper_b.head_local)
    pole_proj = (pole_vec - chain_dir * pole_vec.dot(chain_dir)).normalized()

    b_mat = upper_b.matrix_local.to_3x3()
    x_axis = b_mat.col[0].normalized()
    y_axis = b_mat.col[1].normalized()

    x_proj = (x_axis - chain_dir * x_axis.dot(chain_dir)).normalized()
    dot_v = max(-1.0, min(1.0, x_proj.dot(pole_proj)))
    det_v = y_axis.dot(x_proj.cross(pole_proj))
    return math.atan2(det_v, dot_v)


def build_armature(joints, name=ARMATURE_NAME, extra_bones=None, weapon_spec=None, include_legs=True):
    old = bpy.data.objects.get(name)
    if old and old.type == 'ARMATURE':
        bpy.data.objects.remove(old, do_unlink=True)

    arm_data = bpy.data.armatures.new(name)
    arm_data.display_type = 'OCTAHEDRAL'
    arm_data.show_axes = SHOW_BONE_AXES
    arm_obj = bpy.data.objects.new(name, arm_data)
    bpy.context.collection.objects.link(arm_obj)
    arm_obj.show_in_front = True

    _deselect_all()
    bpy.context.view_layer.objects.active = arm_obj
    arm_obj.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')

    ebs = arm_data.edit_bones
    meta = joints["meta"]
    height = meta["height"]
    fwd = meta["fwd"]
    fwd_vec = Vector((0.0, fwd, 0.0))
    back_vec = Vector((0.0, -fwd, 0.0))
    up_vec = Vector((0.0, 0.0, 1.0))

    def add_bone(bname, head, tail, parent_name=None, connected=False, deform=True, roll_ref=back_vec):
        eb = ebs.new(bname)
        eb.head = head
        eb.tail = tail
        eb.use_deform = deform
        if parent_name:
            eb.parent = ebs[parent_name]
            eb.use_connect = connected
        _align_bone_roll(eb, roll_ref)
        return eb

    # 1. Columna vertebral (Root en el suelo 0,0,0)
    # Root inicia con deform=False para no absorber pesos de los pies durante el skinning;
    # al ser padre de Hips (que sí deforma), glTF exporta Root automáticamente para Godot.
    add_bone("Root",  *joints["Root"],  parent_name=None,    connected=False, deform=False, roll_ref=fwd_vec)
    add_bone("Hips",  *joints["Hips"],  parent_name="Root",  connected=False, deform=True,  roll_ref=fwd_vec)
    add_bone("Spine", *joints["Spine"], parent_name="Hips",  connected=True,  deform=True,  roll_ref=fwd_vec)
    add_bone("Chest", *joints["Chest"], parent_name="Spine", connected=True,  deform=True,  roll_ref=fwd_vec)
    add_bone("Neck",  *joints["Neck"],  parent_name="Chest", connected=True,  deform=True,  roll_ref=fwd_vec)
    add_bone("Head",  *joints["Head"],  parent_name="Neck",  connected=True,  deform=True,  roll_ref=fwd_vec)

    # 2. Brazos y Piernas simétricos (.L / .R) con Bone Roll consistente para Pose Mirror
    # Eje +Z local alineado coherentemente para que Pose -> Copy / Paste X-Flipped sea exacto.
    for side in ("L", "R"):
        arm_roll = up_vec if meta["arm_pose"] == "T_POSE" else back_vec
        sh_name = _bone_name("Shoulder", side)
        ua_name = _bone_name("UpperArm", side)
        la_name = _bone_name("LowerArm", side)
        hd_name = _bone_name("Hand", side)

        add_bone(sh_name, *joints[f"Shoulder_{side}"], parent_name="Chest", connected=False, deform=True, roll_ref=up_vec)
        add_bone(ua_name, *joints[f"UpperArm_{side}"], parent_name=sh_name, connected=True,  deform=True, roll_ref=arm_roll)
        add_bone(la_name, *joints[f"LowerArm_{side}"], parent_name=ua_name, connected=True,  deform=True, roll_ref=arm_roll)
        add_bone(hd_name, *joints[f"Hand_{side}"],     parent_name=la_name, connected=True,  deform=True, roll_ref=arm_roll)

        if include_legs:
            ul_name = _bone_name("UpperLeg", side)
            ll_name = _bone_name("LowerLeg", side)
            ft_name = _bone_name("Foot", side)
            te_name = _bone_name("Toe", side)

            add_bone(ul_name, *joints[f"UpperLeg_{side}"], parent_name="Hips",  connected=False, deform=True, roll_ref=fwd_vec)
            add_bone(ll_name, *joints[f"LowerLeg_{side}"], parent_name=ul_name, connected=True,  deform=True, roll_ref=fwd_vec)
            add_bone(ft_name, *joints[f"Foot_{side}"],     parent_name=ll_name, connected=True,  deform=True, roll_ref=up_vec)
            add_bone(te_name, *joints[f"Toe_{side}"],      parent_name=ft_name, connected=True,  deform=True, roll_ref=up_vec)

    # 3. Hueso extra opcional `Weapon_R` emparentado a Hand.R para equipar espadas/armas
    # Mantiene deform=False durante skinning (y se activa después si quieres forzar exportación `export_def_bones`)
    if CREATE_WEAPON_BONE:
        hand_r_name = _bone_name("Hand", "R")
        if weapon_spec is not None:
            w_head, w_tail = Vector(weapon_spec[0]), Vector(weapon_spec[1])
        else:
            hr_head, hr_tail = joints["Hand_R"]
            w_head = hr_head.lerp(hr_tail, 0.55)
            w_tail = w_head + Vector((0.0, fwd * 0.22 * height, 0.06 * height))
        add_bone(
            WEAPON_BONE_NAME,
            w_head,
            w_tail,
            parent_name=hand_r_name,
            connected=False,
            deform=False,
            roll_ref=up_vec,
        )

    if extra_bones:
        for xb in extra_bones:
            add_bone(
                xb["name"],
                Vector(xb["head"]),
                Vector(xb["tail"]),
                parent_name=xb.get("parent"),
                connected=bool(xb.get("connected", False)),
                deform=bool(xb.get("deform", True)),
                roll_ref=Vector(xb.get("roll_ref", back_vec)),
            )

    # Ajustar radios de envolvente proporcionales a la altura (evita mezcla entre piernas o capa)
    for eb in ebs:
        is_leg = ("Leg" in eb.name or "Foot" in eb.name or "Toe" in eb.name)
        is_arm = ("Arm" in eb.name or "Hand" in eb.name or "Shoulder" in eb.name)
        if is_leg:
            eb.head_radius = 0.032 * height
            eb.tail_radius = 0.025 * height
            eb.envelope_distance = 0.042 * height
        elif is_arm:
            eb.head_radius = 0.028 * height
            eb.tail_radius = 0.022 * height
            eb.envelope_distance = 0.045 * height
        else:
            eb.head_radius = 0.075 * height
            eb.tail_radius = 0.065 * height
            eb.envelope_distance = 0.165 * height

    # 4. Controles IK opcionales (no deformadores para exportación limpia a Godot)
    ik_pairs = []
    if CREATE_LEG_IK and include_legs:
        for side in ("L", "R"):
            sx = 1.0 if side == "L" else -1.0
            ft_head, ft_tail = joints[f"Foot_{side}"]
            knee_pos = joints[f"LowerLeg_{side}"][0]

            ik_name = _bone_name("IK_Foot", side)
            pole_name = _bone_name("Pole_Knee", side)
            # IK_Foot con la misma orientación de Foot para poder usar Copy Rotation sin salto
            add_bone(ik_name, ft_head.copy(), ft_tail.copy(), parent_name="Root", connected=False, deform=False, roll_ref=up_vec)

            pole_h = Vector((meta["cx"] + sx * meta["leg_x"], meta["body_y"] + fwd * (0.42 * height), knee_pos.z))
            pole_t = pole_h + Vector((0.0, fwd * (0.12 * height), 0.0))
            add_bone(pole_name, pole_h, pole_t, parent_name="Root", connected=False, deform=False, roll_ref=up_vec)
            ik_pairs.append((_bone_name("UpperLeg", side), _bone_name("LowerLeg", side), _bone_name("Foot", side), ik_name, pole_name, True))

    if CREATE_ARM_IK:
        for side in ("L", "R"):
            hd_head, hd_tail = joints[f"Hand_{side}"]
            elb_pos = joints[f"LowerArm_{side}"][0]

            ik_name = _bone_name("IK_Hand", side)
            pole_name = _bone_name("Pole_Elbow", side)
            add_bone(ik_name, hd_head.copy(), hd_tail.copy(), parent_name="Root", connected=False, deform=False, roll_ref=back_vec)

            pole_h = Vector((elb_pos.x, elb_pos.y - fwd * (0.36 * height), elb_pos.z))
            pole_t = pole_h - Vector((0.0, fwd * (0.12 * height), 0.0))
            add_bone(pole_name, pole_h, pole_t, parent_name="Root", connected=False, deform=False, roll_ref=up_vec)
            ik_pairs.append((_bone_name("UpperArm", side), _bone_name("LowerArm", side), _bone_name("Hand", side), ik_name, pole_name, False))

    bpy.ops.object.mode_set(mode='OBJECT')

    # Configurar restricciones IK en Pose Mode (con ángulo de polo auto-calibrado)
    if ik_pairs:
        bpy.ops.object.mode_set(mode='POSE')
        for upper_n, lower_n, end_n, ik_n, pole_n, copy_rot in ik_pairs:
            pb_lower = arm_obj.pose.bones[lower_n]
            c_ik = pb_lower.constraints.new('IK')
            c_ik.name = "IK_Chain"
            c_ik.target = arm_obj
            c_ik.subtarget = ik_n
            c_ik.pole_target = arm_obj
            c_ik.pole_subtarget = pole_n
            c_ik.chain_count = 2
            base_ang = _compute_pole_angle(arm_obj, upper_n, lower_n, pole_n)
            # Verificar en vivo el signo exacto que deja 0 desplazamiento en la rodilla/codo en reposo
            best_ang = base_ang
            best_err = 1e9
            b_lower_rest = arm_obj.data.bones[lower_n].head_local
            for cand in (base_ang, -base_ang, base_ang + math.pi, -base_ang + math.pi):
                c_ik.pole_angle = cand
                bpy.context.view_layer.update()
                err = (pb_lower.head - b_lower_rest).length
                if err < best_err:
                    best_err = err
                    best_ang = cand
            c_ik.pole_angle = best_ang

            if copy_rot:
                pb_end = arm_obj.pose.bones[end_n]
                c_rot = pb_end.constraints.new('COPY_ROTATION')
                c_rot.name = "IK_Foot_Align"
                c_rot.target = arm_obj
                c_rot.subtarget = ik_n
                c_rot.target_space = 'WORLD'
                c_rot.owner_space = 'WORLD'

        # Garantizar simetría exacta de Pose Mirror en el viewport si el animador la activa
        arm_obj.pose.use_mirror_x = True
        bpy.ops.object.mode_set(mode='OBJECT')

    return arm_obj


# =============================================================================
# VINCULACIÓN (SKINNING) LIMPIA PARA GODOT
# =============================================================================

def _repair_zero_weights_and_clamp(mesh_obj, arm_obj):
    exclude = {"Root", WEAPON_BONE_NAME}
    deform_bones = [b for b in arm_obj.data.bones if b.use_deform and b.name not in exclude]
    body_bones = deform_bones or list(arm_obj.data.bones)
    segs = [(b.name, b.head_local.copy(), b.tail_local.copy()) for b in body_bones]

    def _point_seg_dist(p, a, b):
        ab = b - a
        denom = ab.length_squared
        if denom < 1e-8:
            return (p - a).length
        t = max(0.0, min(1.0, (p - a).dot(ab) / denom))
        return (p - (a + ab * t)).length

    def _get_vg(bname):
        vg = mesh_obj.vertex_groups.get(bname)
        return vg if vg is not None else mesh_obj.vertex_groups.new(name=bname)

    repaired = 0
    for v in mesh_obj.data.vertices:
        total = sum(g.weight for g in v.groups)
        if total < 1e-4 and segs:
            best_name = min(segs, key=lambda s: _point_seg_dist(v.co, s[1], s[2]))[0]
            _get_vg(best_name).add([v.index], 1.0, 'REPLACE')
            repaired += 1

    _deselect_all()
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_obj
    bpy.ops.object.mode_set(mode='WEIGHT_PAINT')
    bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL', limit=MAX_WEIGHTS_PER_VERTEX)
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    return repaired


def _try_heat_skinning_with_welded_proxy(mesh_obj, arm_obj):
    """Calcula Automatic Weights en copia soldada si la malla low-poly tiene caras sueltas y transfiere pesos sin alterar UVs ni aristas."""
    proxy = mesh_obj.copy()
    proxy.data = mesh_obj.data.copy()
    bpy.context.collection.objects.link(proxy)
    proxy.vertex_groups.clear()

    bm = bmesh.new()
    bm.from_mesh(proxy.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bm.to_mesh(proxy.data)
    bm.free()
    proxy.data.update()

    _deselect_all()
    proxy.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    ok = False
    try:
        bpy.ops.object.parent_set(type='ARMATURE_AUTO')
        weighted = sum(1 for v in proxy.data.vertices if sum(g.weight for g in v.groups) > 1e-4)
        ok = weighted >= len(proxy.data.vertices) * 0.55
    except Exception:
        ok = False

    if ok:
        # Transferir grupos de vértices por vértice más cercano desde proxy -> mesh_obj
        for vg in proxy.vertex_groups:
            if mesh_obj.vertex_groups.get(vg.name) is None:
                mesh_obj.vertex_groups.new(name=vg.name)
        from mathutils import kdtree
        kd = kdtree.KDTree(len(proxy.data.vertices))
        for idx, v in enumerate(proxy.data.vertices):
            kd.insert(v.co, idx)
        kd.balance()
        proxy_vg_names = [vg.name for vg in proxy.vertex_groups]
        for v in mesh_obj.data.vertices:
            _co, p_idx, _dist = kd.find(v.co)
            pv = proxy.data.vertices[p_idx]
            for g in pv.groups:
                if g.weight > 1e-5:
                    mesh_obj.vertex_groups[proxy_vg_names[g.group]].add([v.index], g.weight, 'REPLACE')
        # Vincular mesh_obj al Armature manteniendo los pesos recién transferidos
        _deselect_all()
        mesh_obj.select_set(True)
        arm_obj.select_set(True)
        bpy.context.view_layer.objects.active = arm_obj
        bpy.ops.object.parent_set(type='ARMATURE')

    bpy.data.objects.remove(proxy, do_unlink=True)
    return ok


def bind_mesh_to_armature(mesh_obj, arm_obj):
    _ensure_object_mode()
    _deselect_all()
    mesh_obj.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    method_used = SKIN_METHOD
    if SKIN_METHOD == "AUTO":
        auto_ok = False
        try:
            bpy.ops.object.parent_set(type='ARMATURE_AUTO')
            weighted_count = sum(1 for v in mesh_obj.data.vertices if sum(g.weight for g in v.groups) > 1e-4)
            if weighted_count >= len(mesh_obj.data.vertices) * 0.55:
                auto_ok = True
        except Exception:
            auto_ok = False

        if not auto_ok:
            mesh_obj.vertex_groups.clear()
            if _try_heat_skinning_with_welded_proxy(mesh_obj, arm_obj):
                method_used = "AUTO (welded heat proxy)"
            else:
                mesh_obj.vertex_groups.clear()
                _deselect_all()
                mesh_obj.select_set(True)
                arm_obj.select_set(True)
                bpy.context.view_layer.objects.active = arm_obj
                bpy.ops.object.parent_set(type='ARMATURE_ENVELOPE')
                method_used = "ENVELOPE (fallback)"
    elif SKIN_METHOD == "ENVELOPE":
        bpy.ops.object.parent_set(type='ARMATURE_ENVELOPE')
    else:
        bpy.ops.object.parent_set(type='ARMATURE_NAME')

    # Limpiar grupos accidentales en Root/Weapon_R; activar use_deform después para que glTF `export_def_bones` conserve Root y Weapon_R
    for ctrl_name in ("Root", WEAPON_BONE_NAME):
        cg = mesh_obj.vertex_groups.get(ctrl_name)
        if cg is not None:
            mesh_obj.vertex_groups.remove(cg)
    if "Root" in arm_obj.data.bones:
        arm_obj.data.bones["Root"].use_deform = True
    if CREATE_WEAPON_BONE and WEAPON_BONE_NAME in arm_obj.data.bones:
        arm_obj.data.bones[WEAPON_BONE_NAME].use_deform = True

    repaired = 0
    if SKIN_METHOD != "EMPTY_GROUPS":
        repaired = _repair_zero_weights_and_clamp(mesh_obj, arm_obj)

    for mod in mesh_obj.modifiers:
        if mod.type == 'ARMATURE':
            mod.object = arm_obj
            mod.use_deform_preserve_volume = False  # Lineal para compatibilidad exacta con Godot 4

    # Dejar el Armature seleccionado en Pose Mode listo para empezar a animar
    _deselect_all()
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='POSE')
    return method_used, repaired


# =============================================================================
# EJECUCIÓN PRINCIPAL
# =============================================================================

def rig_character(mesh_name=MESH_OBJECT_NAME):
    mesh_obj = resolve_target_mesh(mesh_name)
    mesh_obj = prepare_mesh_object(mesh_obj)
    joints = compute_joint_layout(mesh_obj)
    arm_obj = build_armature(joints, ARMATURE_NAME)
    skin_mode, repaired = bind_mesh_to_armature(mesh_obj, arm_obj)

    meta = joints["meta"]
    print(
        f"[OK] Rigged '{mesh_obj.name}' -> '{arm_obj.name}' | bones={len(arm_obj.data.bones)} "
        f"| H={meta['height']:.2f}m | pose_brazos={meta['arm_pose']} | skin={skin_mode} "
        f"| vertices_reparados={repaired} | leg_IK={CREATE_LEG_IK} | weapon_bone={CREATE_WEAPON_BONE}"
    )
    return arm_obj, mesh_obj


if __name__ == "__main__":
    rig_character(MESH_OBJECT_NAME)
