"""
animate_expansion.py — Blender 4.x / 5.x Batch Rigging & NLA Animation Exporter for Dreadvault Expansion.

Processes all 8 expansion `.glb` models, cleans geometry (`Merge by Distance`),
centers at `(0, 0, 0)` with base at `Z = 0`, orients facing `-Y`, applies transforms,
builds custom rigs (`ARMATURE_AUTO` with `ARMATURE_ENVELOPE` fallback + rigid weapon/part weights),
bakes 24 FPS Actions onto `animation_data.nla_tracks`, and exports `<name>_anim.glb`.

Usage:
    blender --background --python animate_expansion.py
"""

import math
import os
import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

FPS = 24
MERGE_DISTANCE = 0.0004


def resolve_project_root():
    if "__file__" in globals():
        cur = os.path.dirname(os.path.abspath(__file__))
        for _ in range(4):
            if os.path.isfile(os.path.join(cur, "project.godot")):
                return cur
            cur = os.path.dirname(cur)
    default_root = r"c:\proyectos\Dreadvault"
    if os.path.isdir(default_root):
        return default_root
    return os.getcwd()


PROJECT_ROOT = resolve_project_root()

ASSETS = [
    ("enemy_archer", os.path.join(PROJECT_ROOT, "blender", "raw_glb", "characters", "enemy_archer.glb"), "characters"),
    ("enemy_necromancer", os.path.join(PROJECT_ROOT, "blender", "raw_glb", "characters", "enemy_necromancer.glb"), "characters"),
    ("enemy_brute", os.path.join(PROJECT_ROOT, "blender", "raw_glb", "characters", "enemy_brute.glb"), "characters"),
    ("enemy_wraith", os.path.join(PROJECT_ROOT, "blender", "raw_glb", "characters", "enemy_wraith.glb"), "characters"),
    ("boss_warden", os.path.join(PROJECT_ROOT, "blender", "raw_glb", "characters", "boss_warden.glb"), "characters"),
    ("boss_dreadlord", os.path.join(PROJECT_ROOT, "blender", "raw_glb", "characters", "boss_dreadlord.glb"), "characters"),
    ("chest_epic", os.path.join(PROJECT_ROOT, "blender", "raw_glb", "props", "chest_epic.glb"), "props"),
    ("blood_shrine", os.path.join(PROJECT_ROOT, "blender", "raw_glb", "props", "blood_shrine.glb"), "props"),
]


# =============================================================================
# Scene Preparation & Geometry Cleanup
# =============================================================================

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.render.fps_base = 1.0
    scene.frame_start = 1
    return scene


def import_and_prepare_meshes(filepath):
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=filepath)
    scene = bpy.context.scene

    # Bake parent/empty hierarchy into meshes and remove empties
    meshes = [o for o in list(scene.objects) if o.type == 'MESH']
    for m in meshes:
        mw = m.matrix_world.copy()
        m.parent = None
        m.matrix_world = mw
        m.rotation_mode = 'XYZ'

    for o in list(scene.objects):
        if o.type != 'MESH':
            bpy.data.objects.remove(o, do_unlink=True)

    bpy.ops.object.select_all(action='DESELECT')
    for m in meshes:
        m.select_set(True)
    if meshes:
        bpy.context.view_layer.objects.active = meshes[0]
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Geometry cleanup: Merge by Distance via bmesh (safe headless without 3D view)
    for m in meshes:
        bm = bmesh.new()
        bm.from_mesh(m.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=MERGE_DISTANCE)
        bm.to_mesh(m.data)
        bm.free()
        m.data.update()

    # Rotate 180 deg around Z in bmesh so +Y (imported glTF forward) becomes Blender -Y forward
    rot_z_180 = Matrix.Rotation(math.pi, 3, 'Z')
    for m in meshes:
        bm = bmesh.new()
        bm.from_mesh(m.data)
        bmesh.ops.rotate(bm, cent=(0.0, 0.0, 0.0), matrix=rot_z_180, verts=bm.verts)
        bm.to_mesh(m.data)
        bm.free()
        m.data.update()

    # Compute grounding Z shift across all meshes, keeping X=0 symmetry axis centered
    all_min_z = 1e9
    body_objs = [m for m in meshes if "weapon" not in m.name.lower() and "lid" not in m.name.lower()]
    ref_objs = body_objs if body_objs else meshes
    min_y_ref, max_y_ref = 1e9, -1e9
    for m in meshes:
        for v in m.data.vertices:
            if v.co.z < all_min_z:
                all_min_z = v.co.z
    for m in ref_objs:
        for v in m.data.vertices:
            if v.co.y < min_y_ref:
                min_y_ref = v.co.y
            if v.co.y > max_y_ref:
                max_y_ref = v.co.y

    # Only shift Y minimally if torso center is substantially away from 0, preserve exact X=0 symmetry
    y_shift = -0.5 * (min_y_ref + max_y_ref) if abs(min_y_ref + max_y_ref) > 0.25 else 0.0
    z_shift = -all_min_z

    for m in meshes:
        m.location = (0.0, y_shift, z_shift)
    bpy.ops.object.select_all(action='DESELECT')
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    return meshes


def tag_int_attribute(mesh_obj, attr_name, value_fn):
    """Stores a POINT integer vertex attribute before join() so part masks survive object merging."""
    mesh = mesh_obj.data
    if attr_name in mesh.attributes:
        mesh.attributes.remove(mesh.attributes[attr_name])
    attr = mesh.attributes.new(name=attr_name, type='INT', domain='POINT')
    vals = [value_fn(v.co) for v in mesh.vertices]
    attr.data.foreach_set("value", vals)


def tag_material_group(mesh_obj, mat_substrings):
    """Returns set of vertex indices belonging to faces whose material name contains any substring."""
    vset = set()
    mats = mesh_obj.data.materials
    for poly in mesh_obj.data.polygons:
        if poly.material_index < len(mats) and mats[poly.material_index] is not None:
            mname = mats[poly.material_index].name.lower()
            if any(sub.lower() in mname for sub in mat_substrings):
                for vi in poly.vertices:
                    vset.add(vi)
    return vset


def join_meshes(meshes, joined_name):
    if len(meshes) == 1:
        meshes[0].name = joined_name
        return meshes[0]
    bpy.ops.object.select_all(action='DESELECT')
    # Prefer body mesh as active target
    meshes_sorted = sorted(meshes, key=lambda o: ("weapon" in o.name.lower() or "lid" in o.name.lower(), o.name))
    for m in meshes_sorted:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes_sorted[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = joined_name
    return joined


# =============================================================================
# Armature Construction, Auto-Weighting & Weight Safeguards
# =============================================================================

def create_armature(name, bone_specs, roll_target=Vector((0.0, -1.0, 0.0))):
    """
    bone_specs: list of dicts:
        {"name": str, "head": (x,y,z), "tail": (x,y,z), "parent": str|None, "deform": bool}
    """
    arm_data = bpy.data.armatures.new(name + "_Data")
    arm_obj = bpy.data.objects.new(name, arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.select_all(action='DESELECT')
    arm_obj.select_set(True)

    bpy.ops.object.mode_set(mode='EDIT')
    ebones = arm_data.edit_bones
    created = {}
    for spec in bone_specs:
        eb = ebones.new(spec["name"])
        eb.head = Vector(spec["head"])
        eb.tail = Vector(spec["tail"])
        eb.use_deform = spec.get("deform", True)
        eb.use_connect = False
        r_dir = Vector(spec.get("roll_target", roll_target))
        if (eb.tail - eb.head).normalized().cross(r_dir).length > 1e-4:
            eb.align_roll(r_dir)
        else:
            eb.align_roll(Vector((0.0, 0.0, 1.0)))
        created[spec["name"]] = eb

    for spec in bone_specs:
        p = spec.get("parent")
        if p and p in created:
            created[spec["name"]].parent = created[p]

    bpy.ops.object.mode_set(mode='OBJECT')
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = 'XYZ'
    return arm_obj


def _point_seg_dist(pt, a, b):
    ab = b - a
    len2 = ab.length_squared
    if len2 < 1e-8:
        return (pt - a).length
    t = max(0.0, min(1.0, (pt - a).dot(ab) / len2))
    proj = a + ab * t
    return (pt - proj).length


def bind_with_auto_or_envelope(mesh_obj, arm_obj, use_auto=True):
    bpy.ops.object.select_all(action='DESELECT')
    mesh_obj.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    success = False
    if use_auto:
        try:
            bpy.ops.object.parent_set(type='ARMATURE_AUTO')
            # Count how many vertices actually received weights
            weighted = 0
            for v in mesh_obj.data.vertices:
                if sum(g.weight for g in v.groups) > 1e-4:
                    weighted += 1
            if weighted >= len(mesh_obj.data.vertices) * 0.45:
                success = True
        except Exception:
            success = False

    if not success:
        # Clean modifiers/groups and fall back to ARMATURE_ENVELOPE
        mesh_obj.parent = None
        for mod in list(mesh_obj.modifiers):
            if mod.type == 'ARMATURE':
                mesh_obj.modifiers.remove(mod)
        mesh_obj.vertex_groups.clear()
        bpy.ops.object.select_all(action='DESELECT')
        mesh_obj.select_set(True)
        arm_obj.select_set(True)
        bpy.context.view_layer.objects.active = arm_obj
        bpy.ops.object.parent_set(type='ARMATURE_ENVELOPE')


def get_vg(mesh_obj, name):
    vg = mesh_obj.vertex_groups.get(name)
    if vg is None:
        vg = mesh_obj.vertex_groups.new(name=name)
    return vg


def set_vertex_exclusive_weight(mesh_obj, vert_indices, bone_name, weight=1.0):
    if not vert_indices:
        return
    target_vg = get_vg(mesh_obj, bone_name)
    vlist = list(vert_indices)
    for vg in mesh_obj.vertex_groups:
        if vg != target_vg:
            vg.remove(vlist)
    target_vg.add(vlist, weight, 'REPLACE')


def guard_humanoid_weights(mesh_obj, arm_obj, inner_hip_x=0.35, arm_cut_z=1.20, wing_or_cape_bones=None):
    """Prevents ARMATURE_AUTO/ENVELOPE bleed from attaching hip tassets/legs/torso to Arm_L/Arm_R/Head."""
    protected = set(wing_or_cape_bones or [])
    arm_attr = mesh_obj.data.attributes.get("arm_mask")
    vg_arm_l = mesh_obj.vertex_groups.get("Arm_L")
    vg_fore_l = mesh_obj.vertex_groups.get("Forearm_L")
    vg_arm_r = mesh_obj.vertex_groups.get("Arm_R")
    vg_fore_r = mesh_obj.vertex_groups.get("Forearm_R")
    vg_head = mesh_obj.vertex_groups.get("Head")
    vg_root = mesh_obj.vertex_groups.get("Root")

    # Never keep weights on non-deforming character Root
    if vg_root is not None:
        mesh_obj.vertex_groups.remove(vg_root)

    torso_leg_segs = [
        (b.name, b.head_local.copy(), b.tail_local.copy())
        for b in arm_obj.data.bones
        if b.use_deform and b.name in ("Hips", "Spine", "Leg_L", "Leg_R", "Shin_L", "Shin_R")
    ]

    for v in mesh_obj.data.vertices:
        if arm_attr and arm_attr.data[v.index].value == 1:
            continue
        if any(mesh_obj.vertex_groups[g.group].name in protected and g.weight > 0.8 for g in v.groups):
            continue
        if v.co.z < arm_cut_z and abs(v.co.x) <= inner_hip_x:
            for vg in (vg_arm_l, vg_fore_l, vg_arm_r, vg_fore_r, vg_head):
                if vg is not None:
                    try:
                        vg.remove([v.index])
                    except RuntimeError:
                        pass
            if sum(g.weight for g in v.groups) < 1e-4 and torso_leg_segs:
                best_name = min(torso_leg_segs, key=lambda s: _point_seg_dist(v.co, s[1], s[2]))[0]
                get_vg(mesh_obj, best_name).add([v.index], 1.0, 'REPLACE')


def split_arm_with_rigid_islands(mesh_obj, vert_indices, upper_bone, fore_bone, elbow_co, fore_dir):
    """Splits a joined WeaponArm/Shield mesh at elbow_co so weapons stay 100% rigid on fore_bone."""
    vset = set(vert_indices)
    if not vset:
        return
    elbow = Vector(elbow_co)
    fdir = Vector(fore_dir).normalized()

    # Collect rigid weapon material vertex indices that must NEVER deform across elbow
    rigid_mats = {"steel", "blade", "iron", "wood", "gold", "glow", "leather", "crimson"}
    rigid_verts = set()
    mats = mesh_obj.data.materials
    for poly in mesh_obj.data.polygons:
        if poly.material_index < len(mats) and mats[poly.material_index] is not None:
            mn = mats[poly.material_index].name.lower()
            if any(sub in mn for sub in rigid_mats):
                for vi in poly.vertices:
                    if vi in vset:
                        rigid_verts.add(vi)

    # Connected islands within vset
    adj = {vi: [] for vi in vset}
    for edge in mesh_obj.data.edges:
        a, b = edge.vertices[0], edge.vertices[1]
        if a in vset and b in vset:
            adj[a].append(b)
            adj[b].append(a)

    visited = set()
    vg_up = get_vg(mesh_obj, upper_bone)
    vg_fore = get_vg(mesh_obj, fore_bone)
    all_vgs = list(mesh_obj.vertex_groups)

    def clear_others(vis):
        vlist = list(vis)
        for vg in all_vgs:
            if vg != vg_up and vg != vg_fore:
                vg.remove(vlist)

    for start in vset:
        if start in visited:
            continue
        stack = [start]
        visited.add(start)
        isl = []
        while stack:
            cur = stack.pop()
            isl.append(cur)
            for nb in adj[cur]:
                if nb not in visited:
                    visited.add(nb)
                    stack.append(nb)

        projs = [(mesh_obj.data.vertices[vi].co - elbow).dot(fdir) for vi in isl]
        min_p, max_p = min(projs), max(projs)
        has_rigid = any(vi in rigid_verts for vi in isl)

        # Rigid weapon part, forearm box, or piece clearly past elbow -> 100% Forearm!
        if max_p > 0.14 or (min_p > -0.04 and max_p >= 0.0) or (has_rigid and max_p > -0.02):
            set_vertex_exclusive_weight(mesh_obj, isl, fore_bone, 1.0)
        elif max_p < 0.03 and not has_rigid:
            set_vertex_exclusive_weight(mesh_obj, isl, upper_bone, 1.0)
        else:
            # Continuous tube spanning upper-arm -> elbow -> forearm: blend tightly over +-0.055 around elbow!
            clear_others(isl)
            for vi, p in zip(isl, projs):
                if p <= -0.055:
                    vg_up.add([vi], 1.0, 'REPLACE')
                    vg_fore.remove([vi])
                elif p >= 0.055:
                    vg_fore.add([vi], 1.0, 'REPLACE')
                    vg_up.remove([vi])
                else:
                    w_fore = (p + 0.055) / 0.11
                    vg_fore.add([vi], w_fore, 'REPLACE')
                    vg_up.add([vi], 1.0 - w_fore, 'REPLACE')


def clamp_leg_knees(mesh_obj, knee_z, leg_top_z=1.05, blend_band=0.055, min_x=0.05, max_y=0.14):
    """Ensures thigh Leg_L/R stays above knee_z and lower Shin_L/R + boots stay cleanly below knee_z."""
    vg_ll = mesh_obj.vertex_groups.get("Leg_L")
    vg_sl = mesh_obj.vertex_groups.get("Shin_L")
    vg_lr = mesh_obj.vertex_groups.get("Leg_R")
    vg_sr = mesh_obj.vertex_groups.get("Shin_R")
    arm_attr = mesh_obj.data.attributes.get("arm_mask")
    for v in mesh_obj.data.vertices:
        if arm_attr and arm_attr.data[v.index].value == 1:
            continue
        co = v.co
        if abs(co.x) < min_x or co.z > leg_top_z or co.y > max_y:
            continue
        is_left = co.x > 0.0
        vg_up = vg_ll if is_left else vg_lr
        vg_dn = vg_sl if is_left else vg_sr
        if vg_up is None or vg_dn is None:
            continue
        dz = co.z - knee_z
        leg_sum = 0.0
        for g in v.groups:
            if g.group in (vg_up.index, vg_dn.index):
                leg_sum += g.weight
        if leg_sum < 0.25:
            continue
        if dz < -blend_band:
            vg_dn.add([v.index], leg_sum, 'REPLACE')
            vg_up.remove([v.index])
        elif dz > blend_band:
            vg_up.add([v.index], leg_sum, 'REPLACE')
            vg_dn.remove([v.index])


def repair_zero_weights_and_normalize(mesh_obj, arm_obj, exclude_bones=None):
    exclude = set(exclude_bones or [])
    bones = [b for b in arm_obj.data.bones if b.use_deform and b.name not in exclude]
    segs = [(b.name, b.head_local.copy(), b.tail_local.copy()) for b in bones]
    for v in mesh_obj.data.vertices:
        total = sum(g.weight for g in v.groups)
        if total < 1e-4 and segs:
            best_name = min(segs, key=lambda s: _point_seg_dist(v.co, s[1], s[2]))[0]
            get_vg(mesh_obj, best_name).add([v.index], 1.0, 'REPLACE')
    # Normalize via Blender operator (fast & exact)
    bpy.ops.object.select_all(action='DESELECT')
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_obj
    bpy.ops.object.mode_set(mode='WEIGHT_PAINT')
    bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL', limit=4)
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)
    bpy.ops.object.mode_set(mode='OBJECT')


# =============================================================================
# Pose-Space World Rotation Helper + Action / NLA Utilities
# =============================================================================

def pose_world(arm_obj, bone_name, rx_deg=0.0, ry_deg=0.0, rz_deg=0.0, loc=(0.0, 0.0, 0.0), scale=(1.0, 1.0, 1.0)):
    """
    Sets PoseBone transform using intuitive World/Character-space rotations:
      rx_deg: +X = Upper body pitches FORWARD (-Y); hanging limb swings BACKWARD (+Y), -rx = limb swings FORWARD (-Y)
      ry_deg: +Y = Tilts toward RIGHT (-X) / raises Arm_R outward
      rz_deg: +Z = Twists toward LEFT (+X)
    """
    pb = arm_obj.pose.bones.get(bone_name)
    if pb is None:
        return
    r_world = Euler((math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)), 'XYZ').to_matrix()
    b_rest = pb.bone.matrix_local.to_3x3()
    m_local = b_rest.inverted() @ r_world @ b_rest
    pb.rotation_mode = 'XYZ'
    pb.rotation_euler = m_local.to_euler('XYZ')
    # Convert world translation delta into pose bone local space
    pb.location = b_rest.inverted() @ Vector(loc)
    pb.scale = Vector(scale)


def key_all_bones(arm_obj, frame):
    # Do NOT call frame_set() here — frame_set() resets unkeyed bones back to frame's existing pose!
    for pb in arm_obj.pose.bones:
        pb.keyframe_insert(data_path="location", frame=frame)
        pb.keyframe_insert(data_path="rotation_euler", frame=frame)
        pb.keyframe_insert(data_path="scale", frame=frame)


def reset_pose(arm_obj):
    for pb in arm_obj.pose.bones:
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_mode = 'XYZ'
        pb.rotation_euler = (0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)


def begin_action(arm_obj, action_name):
    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()
    act = bpy.data.actions.new(name=action_name)
    arm_obj.animation_data.action = act
    # Blender 4.4+ / 5.x slotted action compatibility
    if hasattr(act, "slots") and len(act.slots) == 0:
        slot = act.slots.new(id_type='OBJECT', name=arm_obj.name)
        arm_obj.animation_data.action_slot = slot
    reset_pose(arm_obj)
    return act


def push_action_to_nla(arm_obj, act, action_name, frame_start=1, frame_end=None):
    if frame_end is not None and hasattr(act, "frame_range"):
        try:
            act.frame_range = (frame_start, frame_end)
            if hasattr(act, "use_frame_range"):
                act.use_frame_range = True
        except Exception:
            pass
    ad = arm_obj.animation_data
    track = ad.nla_tracks.new()
    track.name = action_name
    strip = track.strips.new(action_name, int(frame_start), act)
    strip.name = action_name
    if frame_end is not None:
        strip.action_frame_start = float(frame_start)
        strip.action_frame_end = float(frame_end)
        strip.frame_start = float(frame_start)
        strip.frame_end = float(frame_end)
    ad.action = None
    reset_pose(arm_obj)


# =============================================================================
# Shared Humanoid Animation Builders
# =============================================================================

def anim_humanoid_idle(arm_obj, end_frame=40, heavy=False, cape_bone=None, wings=False, bow_hold=False, breath_z=0.025):
    act = begin_action(arm_obj, "Idle")
    chest_p = 6.0 if heavy else 4.0
    sway_x = 0.032 if heavy else 0.022
    leg_stance = 7.0 if heavy else 5.5
    arm_r_idle = (-14.0, -6.0, 0.0) if bow_hold else (-12.0, 8.0, 0.0)
    arm_l_idle = (-44.0 if bow_hold else -10.0, 8.0 if bow_hold else -8.0, 0.0)

    span = max(end_frame - 1, 1)
    frames = list(range(1, end_frame, 2))
    if frames[-1] != end_frame:
        frames.append(end_frame)

    for f in frames:
        t = 2.0 * math.pi * (f - 1) / span
        # Multi-harmonic periodic signals + overlapping phase delays so joints never lock together!
        b_hips = 0.5 - 0.5 * math.cos(t)
        b_spine = 0.5 - 0.5 * math.cos(t - 0.45)
        b_head = 0.5 - 0.5 * math.cos(t - 0.90)
        b_arms = 0.5 - 0.5 * math.cos(t - 0.70)
        sway = math.sin(t)
        sway_lag = math.sin(t - 0.65)
        head_scan = math.sin(t * 1.0 - 0.35) * 6.5 + math.sin(t * 2.0) * 1.8

        reset_pose(arm_obj)
        hip_dz = (b_hips * 2.0 - 1.0) * breath_z * 0.65
        pose_world(
            arm_obj, "Hips",
            rx_deg=(b_hips - 0.5) * 3.5,
            ry_deg=sway * (3.2 if heavy else 2.2),
            rz_deg=sway * (4.0 if heavy else 3.0),
            loc=(sway * sway_x, 0.0, hip_dz),
        )
        pose_world(
            arm_obj, "Spine",
            rx_deg=chest_p + (b_spine - 0.5) * (9.5 if heavy else 7.5),
            ry_deg=-sway_lag * 3.5,
            rz_deg=-sway * 5.0,
        )
        pose_world(
            arm_obj, "Head",
            rx_deg=-chest_p * 0.5 - (b_head - 0.5) * 7.0,
            ry_deg=sway_lag * 2.5,
            rz_deg=head_scan,
        )
        # Subtle weight-shift on braced stance legs with slight athletic knee bend!
        pose_world(arm_obj, "Leg_L", rx_deg=-leg_stance - 4.0 + b_hips * 3.0, ry_deg=-2.5)
        pose_world(arm_obj, "Shin_L", rx_deg=14.0 - b_hips * 4.0)
        pose_world(arm_obj, "Leg_R", rx_deg=leg_stance - 4.0 - b_hips * 3.0, ry_deg=2.5)
        pose_world(arm_obj, "Shin_R", rx_deg=10.0 + b_hips * 4.0)
        pose_world(
            arm_obj, "Arm_R",
            rx_deg=arm_r_idle[0] + (b_arms - 0.5) * (10.0 if heavy else 8.0),
            ry_deg=arm_r_idle[1] + sway_lag * 3.5,
            rz_deg=-sway * 3.0,
        )
        pose_world(
            arm_obj, "Forearm_R",
            rx_deg=-10.0 + (b_head - 0.5) * 8.0,
        )
        pose_world(
            arm_obj, "Arm_L",
            rx_deg=arm_l_idle[0] + (b_arms - 0.5) * (6.0 if bow_hold else 9.0),
            ry_deg=arm_l_idle[1] - sway_lag * 3.5,
            rz_deg=sway * 3.0,
        )
        pose_world(
            arm_obj, "Forearm_L",
            rx_deg=6.0 if bow_hold else (-22.0 + (b_head - 0.5) * 7.0),
        )
        if cape_bone:
            b_cape = math.sin(t - 1.15)
            pose_world(arm_obj, cape_bone, rx_deg=9.0 + (b_spine - 0.5) * 9.0 + abs(b_cape) * 4.0, ry_deg=b_cape * 6.5)
        if wings:
            b_wing = 0.5 - 0.5 * math.cos(t - 0.85)
            flap_2 = math.sin(t * 2.0 - 0.4) * 3.5
            pose_world(arm_obj, "Wing_L", rx_deg=4.0 + b_wing * 8.0, ry_deg=-4.0 - b_wing * 20.0 + flap_2, rz_deg=-4.0 - b_wing * 10.0)
            pose_world(arm_obj, "Wing_R", rx_deg=4.0 + b_wing * 8.0, ry_deg=4.0 + b_wing * 20.0 - flap_2, rz_deg=4.0 + b_wing * 10.0)
        key_all_bones(arm_obj, f)
    push_action_to_nla(arm_obj, act, "Idle", 1, end_frame)


def anim_humanoid_walk(arm_obj, end_frame=24, heavy=False, short_step=False, cape_bone=None, wings=False, bow_hold=False):
    act = begin_action(arm_obj, "Walk")
    step_ang = 20.0 if short_step else (30.0 if heavy else 38.0)
    arm_swing = 20.0 if short_step else (28.0 if heavy else 36.0)
    bob_h = 0.030 if short_step else (0.080 if heavy else 0.065)
    roll = 8.0 if heavy else 5.0
    lean = 12.0 if heavy else 14.0
    lat_shift = 0.035 if short_step else (0.075 if heavy else 0.045)

    span = max(end_frame - 1, 1)
    frames = list(range(1, end_frame, 2))
    if frames[-1] != end_frame:
        frames.append(end_frame)

    for f in frames:
        t = 2.0 * math.pi * (f - 1) / span
        stride = math.cos(t)           # +1 when L leg full forward, -1 when R leg full forward
        pass_wave = math.sin(t)        # +1 on L stance mid-support, -1 on R stance
        double_bob = -math.cos(2.0 * t)  # -1 at contacts, +1 at mid-passing
        arm_phase = math.cos(t - 0.42)   # Arms lag behind leg stride naturally
        spine_lag = math.cos(t - 0.25)
        head_lag = math.cos(t - 0.55)

        reset_pose(arm_obj)
        pose_world(
            arm_obj, "Hips",
            rx_deg=4.0 + math.sin(2.0 * t) * 3.0,
            ry_deg=pass_wave * roll * 0.75,
            rz_deg=stride * (10.0 if heavy else 8.0),
            loc=(pass_wave * lat_shift, 0.0, -0.045 + double_bob * bob_h * 0.65),
        )
        pose_world(
            arm_obj, "Spine",
            rx_deg=lean + math.cos(2.0 * t) * 3.5,
            ry_deg=-pass_wave * roll * 1.15,
            rz_deg=-spine_lag * (14.0 if heavy else 11.0),
        )
        pose_world(
            arm_obj, "Head",
            rx_deg=-8.0 - math.cos(2.0 * t) * 3.0,
            ry_deg=pass_wave * 3.0,
            rz_deg=head_lag * 6.0,
        )
        # Articulated knee bend on passing swing + athletic absorption on stance!
        knee_bend = 16.0 if short_step else (38.0 if heavy else 48.0)
        l_lift = max(0.0, -pass_wave) * (0.025 if short_step else 0.045)
        r_lift = max(0.0, pass_wave) * (0.025 if short_step else 0.045)
        l_knee = 10.0 + max(0.0, -pass_wave) * knee_bend + max(0.0, stride) * 10.0
        r_knee = 10.0 + max(0.0, pass_wave) * knee_bend + max(0.0, -stride) * 10.0
        pose_world(arm_obj, "Leg_L", rx_deg=-stride * step_ang - max(0.0, -pass_wave) * 12.0, ry_deg=pass_wave * 3.5, loc=(0.0, 0.0, l_lift))
        pose_world(arm_obj, "Shin_L", rx_deg=l_knee)
        pose_world(arm_obj, "Leg_R", rx_deg=stride * step_ang - max(0.0, pass_wave) * 12.0, ry_deg=pass_wave * 3.5, loc=(0.0, 0.0, r_lift))
        pose_world(arm_obj, "Shin_R", rx_deg=r_knee)

        if bow_hold:
            pose_world(arm_obj, "Arm_L", rx_deg=-48.0 + double_bob * 4.0, ry_deg=6.0, rz_deg=spine_lag * 5.0)
            pose_world(arm_obj, "Forearm_L", rx_deg=8.0)
            pose_world(arm_obj, "Arm_R", rx_deg=-arm_phase * arm_swing * 0.75, ry_deg=6.0 + max(0.0, -arm_phase) * 8.0)
            pose_world(arm_obj, "Forearm_R", rx_deg=-26.0 - max(0.0, -arm_phase) * 18.0)
        else:
            pose_world(arm_obj, "Arm_L", rx_deg=arm_phase * arm_swing - 6.0, ry_deg=-7.0 - abs(arm_phase) * 6.0)
            pose_world(arm_obj, "Forearm_L", rx_deg=-24.0 - max(0.0, -arm_phase) * 24.0)
            pose_world(arm_obj, "Arm_R", rx_deg=-arm_phase * arm_swing - 12.0, ry_deg=7.0 + abs(arm_phase) * 6.0)
            pose_world(arm_obj, "Forearm_R", rx_deg=-12.0 - max(0.0, arm_phase) * 16.0)

        if cape_bone:
            cape_wave = math.cos(2.0 * t - 0.85)
            pose_world(arm_obj, cape_bone, rx_deg=20.0 + cape_wave * 9.0, ry_deg=-pass_wave * 8.0, rz_deg=-stride * 5.0)
        if wings:
            wing_pump = math.cos(2.0 * t - 0.70)
            pose_world(arm_obj, "Wing_L", rx_deg=10.0 + wing_pump * 7.0, ry_deg=-10.0 - wing_pump * 12.0, rz_deg=-4.0 - spine_lag * 6.0)
            pose_world(arm_obj, "Wing_R", rx_deg=10.0 + wing_pump * 7.0, ry_deg=10.0 + wing_pump * 12.0, rz_deg=4.0 + spine_lag * 6.0)
        key_all_bones(arm_obj, f)

    push_action_to_nla(arm_obj, act, "Walk", 1, end_frame)


def anim_hit(arm_obj, end_frame=10, cape_bone=None, wings=False, has_hips=True):
    act = begin_action(arm_obj, "Hit")
    key_all_bones(arm_obj, 1)

    # Frame 3: sudden chest whip back (head lags at frame 4!)
    reset_pose(arm_obj)
    if has_hips:
        pose_world(arm_obj, "Hips", rx_deg=-14.0, rz_deg=8.0, loc=(0.04, 0.08, -0.05))
        pose_world(arm_obj, "Shin_L", rx_deg=22.0)
        pose_world(arm_obj, "Shin_R", rx_deg=18.0)
    pose_world(arm_obj, "Spine", rx_deg=-34.0, ry_deg=10.0, rz_deg=18.0)
    pose_world(arm_obj, "Head", rx_deg=-8.0, rz_deg=4.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-44.0, ry_deg=-30.0, rz_deg=22.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-32.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-36.0, ry_deg=30.0, rz_deg=-22.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-26.0)
    if cape_bone:
        pose_world(arm_obj, cape_bone, rx_deg=18.0, ry_deg=10.0)
    if wings:
        pose_world(arm_obj, "Wing_L", ry_deg=-28.0, rz_deg=-14.0)
        pose_world(arm_obj, "Wing_R", ry_deg=28.0, rz_deg=14.0)
    key_all_bones(arm_obj, 3)

    # Frame 5: head whips back late while torso starts springing forward!
    reset_pose(arm_obj)
    if has_hips:
        pose_world(arm_obj, "Hips", rx_deg=-4.0, loc=(0.0, 0.03, -0.02))
    pose_world(arm_obj, "Spine", rx_deg=-12.0, ry_deg=4.0, rz_deg=6.0)
    pose_world(arm_obj, "Head", rx_deg=-28.0, rz_deg=14.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-26.0, ry_deg=-16.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-20.0, ry_deg=18.0)
    if cape_bone:
        pose_world(arm_obj, cape_bone, rx_deg=32.0, ry_deg=-8.0)
    if wings:
        pose_world(arm_obj, "Wing_L", ry_deg=-14.0, rz_deg=10.0)
        pose_world(arm_obj, "Wing_R", ry_deg=14.0, rz_deg=-10.0)
    key_all_bones(arm_obj, 5)

    # Frame 7: slight forward counter-recoil overshoot before settling
    reset_pose(arm_obj)
    if has_hips:
        pose_world(arm_obj, "Hips", rx_deg=4.0, loc=(0.0, -0.02, -0.01))
    pose_world(arm_obj, "Spine", rx_deg=8.0, rz_deg=-5.0)
    pose_world(arm_obj, "Head", rx_deg=6.0, rz_deg=-6.0)
    if cape_bone:
        pose_world(arm_obj, cape_bone, rx_deg=12.0)
    key_all_bones(arm_obj, 7)

    reset_pose(arm_obj)
    key_all_bones(arm_obj, end_frame)
    push_action_to_nla(arm_obj, act, "Hit", 1, end_frame)


def anim_death_collapse(arm_obj, end_frame=24, heavy=False, cape_bone=None, wings=False, hips_z=0.90):
    act = begin_action(arm_obj, "Death")
    key_all_bones(arm_obj, 1)

    buckle = max(4, round(end_frame * 0.22))
    recoil = max(buckle + 3, round(end_frame * 0.44))
    impact = max(recoil + 4, round(end_frame * 0.76))
    bounce = max(impact + 2, round(end_frame * 0.88))

    # Stage 1: knees buckle and torso folds in shock
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=16.0, rz_deg=-8.0, loc=(0.0, 0.02, -hips_z * 0.22))
    pose_world(arm_obj, "Spine", rx_deg=22.0, rz_deg=-10.0)
    pose_world(arm_obj, "Head", rx_deg=24.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-34.0)
    pose_world(arm_obj, "Shin_L", rx_deg=54.0)
    pose_world(arm_obj, "Leg_R", rx_deg=-22.0)
    pose_world(arm_obj, "Shin_R", rx_deg=44.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-24.0, ry_deg=-22.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-36.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-20.0, ry_deg=22.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-30.0)
    if wings:
        pose_world(arm_obj, "Wing_L", ry_deg=-18.0)
        pose_world(arm_obj, "Wing_R", ry_deg=18.0)
    key_all_bones(arm_obj, buckle)

    # Stage 2: stagger toppling backward
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=-32.0, rz_deg=10.0 if heavy else -12.0, loc=(0.0, 0.16, -hips_z * 0.26))
    pose_world(arm_obj, "Spine", rx_deg=-28.0, rz_deg=14.0)
    pose_world(arm_obj, "Head", rx_deg=-32.0, rz_deg=10.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-26.0, ry_deg=-10.0)
    pose_world(arm_obj, "Leg_R", rx_deg=-12.0, ry_deg=10.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-52.0, ry_deg=-38.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-44.0, ry_deg=38.0)
    if cape_bone:
        pose_world(arm_obj, cape_bone, rx_deg=30.0)
    if wings:
        pose_world(arm_obj, "Wing_L", ry_deg=-32.0, rz_deg=-12.0)
        pose_world(arm_obj, "Wing_R", ry_deg=32.0, rz_deg=12.0)
    key_all_bones(arm_obj, recoil)

    # Stage 3: slam onto ground Z=0
    drop_z = -(hips_z - 0.16)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=-88.0, rz_deg=14.0 if heavy else -16.0, loc=(0.0, 0.38, drop_z))
    pose_world(arm_obj, "Spine", rx_deg=-10.0)
    pose_world(arm_obj, "Head", rx_deg=-14.0, rz_deg=20.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-18.0, ry_deg=-14.0)
    pose_world(arm_obj, "Leg_R", rx_deg=-6.0, ry_deg=14.0)
    pose_world(arm_obj, "Arm_L", rx_deg=8.0, ry_deg=-32.0)
    pose_world(arm_obj, "Arm_R", rx_deg=16.0, ry_deg=28.0)
    if cape_bone:
        pose_world(arm_obj, cape_bone, rx_deg=22.0)
    if wings:
        pose_world(arm_obj, "Wing_L", ry_deg=16.0, rz_deg=-20.0)
        pose_world(arm_obj, "Wing_R", ry_deg=-16.0, rz_deg=20.0)
    key_all_bones(arm_obj, impact)

    # Stage 4: torso rebound & delayed limb/wing flop settle
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=-82.0, rz_deg=14.0 if heavy else -16.0, loc=(0.0, 0.38, drop_z + 0.04))
    pose_world(arm_obj, "Head", rx_deg=-2.0, rz_deg=24.0)
    pose_world(arm_obj, "Arm_L", rx_deg=22.0, ry_deg=-44.0)
    pose_world(arm_obj, "Arm_R", rx_deg=28.0, ry_deg=42.0)
    if wings:
        pose_world(arm_obj, "Wing_L", ry_deg=28.0, rz_deg=-30.0)
        pose_world(arm_obj, "Wing_R", ry_deg=-28.0, rz_deg=30.0)
    key_all_bones(arm_obj, bounce)

    pose_world(arm_obj, "Hips", rx_deg=-88.0, rz_deg=14.0 if heavy else -16.0, loc=(0.0, 0.39, drop_z - 0.02))
    pose_world(arm_obj, "Head", rx_deg=-10.0, rz_deg=22.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-14.0, ry_deg=-10.0)
    pose_world(arm_obj, "Shin_L", rx_deg=18.0)
    pose_world(arm_obj, "Leg_R", rx_deg=-6.0, ry_deg=10.0)
    pose_world(arm_obj, "Shin_R", rx_deg=12.0)
    pose_world(arm_obj, "Arm_L", rx_deg=34.0, ry_deg=-54.0, rz_deg=14.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-18.0)
    pose_world(arm_obj, "Arm_R", rx_deg=48.0, ry_deg=56.0, rz_deg=-16.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=24.0)
    if cape_bone:
        pose_world(arm_obj, cape_bone, rx_deg=8.0)
    key_all_bones(arm_obj, end_frame)
    push_action_to_nla(arm_obj, act, "Death", 1, end_frame)


# =============================================================================
# Per-Asset Rig & Animation Profiles
# =============================================================================

def process_enemy_archer(filepath):
    meshes = import_and_prepare_meshes(filepath)
    body_obj = [m for m in meshes if "weapon" not in m.name.lower()][0]
    wep_obj = [m for m in meshes if "weapon" in m.name.lower()][0]

    # Mark WeaponArm vertices (1) vs Body vertices (0) & Quiver back vertices (2)
    tag_int_attribute(body_obj, "arm_mask", lambda co: 0)
    tag_int_attribute(wep_obj, "arm_mask", lambda co: 1)
    quiver_raw = tag_material_group(body_obj, ["Wood", "Leather", "IronRust"])
    tag_int_attribute(
        body_obj,
        "quiver_mask",
        lambda co: 1 if (co.y > 0.08 and co.z > 0.95 and co.x < -0.10) else 0,
    )
    tag_int_attribute(wep_obj, "quiver_mask", lambda co: 0)

    mesh_obj = join_meshes(meshes, "Archer_Mesh")

    arm_obj = create_armature("Armature", [
        {"name": "Root",      "head": (0.0, 0.0, 0.0),      "tail": (0.0, 0.0, 0.35),      "parent": None, "deform": False},
        {"name": "Hips",      "head": (0.0, 0.0, 0.86),     "tail": (0.0, 0.0, 1.04),      "parent": "Root"},
        {"name": "Spine",     "head": (0.0, 0.0, 1.04),     "tail": (0.0, 0.0, 1.48),      "parent": "Hips"},
        {"name": "Head",      "head": (0.0, 0.0, 1.50),     "tail": (0.0, 0.0, 1.94),      "parent": "Spine"},
        {"name": "Arm_L",     "head": (0.24, 0.0, 1.34),    "tail": (0.28, -0.22, 1.29),   "parent": "Spine"},
        {"name": "Forearm_L", "head": (0.28, -0.22, 1.29),  "tail": (0.32, -0.46, 1.20),   "parent": "Arm_L"},
        {"name": "Arm_R",     "head": (-0.25, 0.0, 1.34),   "tail": (-0.30, -0.04, 1.06),  "parent": "Spine"},
        {"name": "Forearm_R", "head": (-0.30, -0.04, 1.06), "tail": (-0.36, -0.10, 0.74),  "parent": "Arm_R"},
        {"name": "Leg_L",     "head": (0.11, -0.02, 0.86),  "tail": (0.14, -0.02, 0.48),   "parent": "Hips"},
        {"name": "Shin_L",    "head": (0.14, -0.02, 0.48),  "tail": (0.14, -0.02, 0.04),   "parent": "Leg_L"},
        {"name": "Leg_R",     "head": (-0.11, -0.02, 0.86), "tail": (-0.14, -0.02, 0.48),  "parent": "Hips"},
        {"name": "Shin_R",    "head": (-0.14, -0.02, 0.48), "tail": (-0.14, -0.02, 0.04),  "parent": "Leg_R"},
    ])
    bind_with_auto_or_envelope(mesh_obj, arm_obj, use_auto=True)

    # Protect bow arm (`WeaponArm`) splitting upper vs forearm+bow, back quiver -> Spine
    arm_verts = [i for i, item in enumerate(mesh_obj.data.attributes["arm_mask"].data) if item.value == 1]
    split_arm_with_rigid_islands(mesh_obj, arm_verts, "Arm_L", "Forearm_L", (0.28, -0.22, 1.29), (0.04, -1.0, -0.1))
    quiver_verts = [i for i, item in enumerate(mesh_obj.data.attributes["quiver_mask"].data) if item.value == 1]
    set_vertex_exclusive_weight(mesh_obj, quiver_verts, "Spine", 1.0)
    # Keep Archer ribcage & sternum solid with Spine so ribs never stretch open during torso twist
    rib_verts = [
        i for i, v in enumerate(mesh_obj.data.vertices)
        if mesh_obj.data.attributes["arm_mask"].data[i].value == 0
        and 0.96 <= v.co.z <= 1.48
        and abs(v.co.x) <= 0.20
    ]
    set_vertex_exclusive_weight(mesh_obj, rib_verts, "Spine", 1.0)
    guard_humanoid_weights(mesh_obj, arm_obj, inner_hip_x=0.22, arm_cut_z=1.12)
    clamp_leg_knees(mesh_obj, knee_z=0.48, leg_top_z=0.92, blend_band=0.045)
    repair_zero_weights_and_normalize(mesh_obj, arm_obj, exclude_bones=["Root"])

    anim_humanoid_idle(arm_obj, 40, heavy=False, bow_hold=True)
    anim_humanoid_walk(arm_obj, 24, heavy=False, bow_hold=True)

    # Attack_Bow (1-28): agile dip & side-pivot, articulated elbow bend draws bowstring to cheek, snap loose & recoil
    act = begin_action(arm_obj, "Attack_Bow")
    key_all_bones(arm_obj, 1)

    # Anticipation squat & turn side-on (f=5): right forearm folds toward bowstring
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rz_deg=-12.0, loc=(0.0, 0.03, -0.08))
    pose_world(arm_obj, "Spine", rx_deg=10.0, rz_deg=-14.0)
    pose_world(arm_obj, "Head", rx_deg=-4.0, rz_deg=22.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-26.0, ry_deg=8.0, rz_deg=10.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=8.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-52.0, ry_deg=10.0, rz_deg=38.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-44.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-24.0)
    pose_world(arm_obj, "Shin_L", rx_deg=36.0)
    pose_world(arm_obj, "Leg_R", rx_deg=-10.0)
    pose_world(arm_obj, "Shin_R", rx_deg=28.0)
    key_all_bones(arm_obj, 5)

    # Aim & full draw (f=12 -> f=18) elbow bends deeply bringing draw hand cleanly toward cheek!
    for f, pull_extra, qv in [(12, 0.0, 0.0), (15, 5.0, 1.5), (18, 8.0, -1.5)]:
        reset_pose(arm_obj)
        pose_world(arm_obj, "Hips", rz_deg=-20.0, loc=(0.0, 0.02, -0.05))
        pose_world(arm_obj, "Spine", rx_deg=2.0, rz_deg=-24.0 + qv * 0.6)
        pose_world(arm_obj, "Head", rx_deg=-4.0, rz_deg=34.0)
        pose_world(arm_obj, "Arm_L", rx_deg=-38.0 + qv, ry_deg=6.0, rz_deg=18.0)
        pose_world(arm_obj, "Forearm_L", rx_deg=12.0)
        pose_world(arm_obj, "Arm_R", rx_deg=-64.0 - pull_extra * 0.4, ry_deg=48.0 + pull_extra, rz_deg=20.0)
        pose_world(arm_obj, "Forearm_R", rx_deg=-64.0 - pull_extra * 0.8, ry_deg=18.0, rz_deg=-10.0)
        pose_world(arm_obj, "Leg_L", rx_deg=-22.0)
        pose_world(arm_obj, "Shin_L", rx_deg=32.0)
        pose_world(arm_obj, "Leg_R", rx_deg=12.0)
        pose_world(arm_obj, "Shin_R", rx_deg=16.0)
        key_all_bones(arm_obj, f)

    # Explosive 2-frame loose release + forearm whip snap (f=20 -> f=23)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rz_deg=-12.0, loc=(0.0, 0.01, 0.02))
    pose_world(arm_obj, "Spine", rx_deg=-10.0, rz_deg=-10.0)
    pose_world(arm_obj, "Head", rx_deg=6.0, rz_deg=14.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-16.0, ry_deg=-6.0, rz_deg=8.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-8.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-42.0, ry_deg=68.0, rz_deg=-22.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=14.0, ry_deg=18.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-14.0)
    pose_world(arm_obj, "Shin_L", rx_deg=14.0)
    pose_world(arm_obj, "Leg_R", rx_deg=10.0)
    pose_world(arm_obj, "Shin_R", rx_deg=10.0)
    key_all_bones(arm_obj, 20)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Spine", rx_deg=-4.0, rz_deg=-4.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-24.0, rz_deg=4.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-28.0, ry_deg=34.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-12.0)
    key_all_bones(arm_obj, 23)

    reset_pose(arm_obj)
    key_all_bones(arm_obj, 28)
    push_action_to_nla(arm_obj, act, "Attack_Bow", 1, 28)

    anim_hit(arm_obj, 10)
    anim_death_collapse(arm_obj, 24, heavy=False, hips_z=0.86)
    return arm_obj, mesh_obj


def process_enemy_necromancer(filepath):
    meshes = import_and_prepare_meshes(filepath)
    body_obj = [m for m in meshes if "weapon" not in m.name.lower()][0]
    wep_obj = [m for m in meshes if "weapon" in m.name.lower()][0]
    tag_int_attribute(body_obj, "arm_mask", lambda co: 0)
    tag_int_attribute(wep_obj, "arm_mask", lambda co: 1)
    mesh_obj = join_meshes(meshes, "Necromancer_Mesh")

    arm_obj = create_armature("Armature", [
        {"name": "Root",      "head": (0.0, 0.0, 0.0),      "tail": (0.0, 0.0, 0.35),      "parent": None, "deform": False},
        {"name": "Hips",      "head": (0.0, 0.0, 0.80),     "tail": (0.0, 0.0, 1.00),      "parent": "Root"},
        {"name": "Spine",     "head": (0.0, 0.0, 1.00),     "tail": (0.0, 0.0, 1.48),      "parent": "Hips"},
        {"name": "Head",      "head": (0.0, 0.0, 1.50),     "tail": (0.0, 0.0, 2.02),      "parent": "Spine"},
        {"name": "Arm_L",     "head": (0.28, 0.0, 1.36),    "tail": (0.40, -0.04, 1.05),   "parent": "Spine"},
        {"name": "Forearm_L", "head": (0.40, -0.04, 1.05),  "tail": (0.50, -0.12, 0.76),   "parent": "Arm_L"},
        {"name": "Arm_R",     "head": (-0.28, 0.0, 1.34),   "tail": (-0.42, -0.12, 1.08),  "parent": "Spine"},
        {"name": "Forearm_R", "head": (-0.42, -0.12, 1.08), "tail": (-0.50, -0.28, 0.94),  "parent": "Arm_R"},
        {"name": "Leg_L",     "head": (0.13, 0.0, 0.78),    "tail": (0.13, 0.0, 0.42),     "parent": "Hips"},
        {"name": "Shin_L",    "head": (0.13, 0.0, 0.42),    "tail": (0.13, 0.0, 0.06),     "parent": "Leg_L"},
        {"name": "Leg_R",     "head": (-0.13, 0.0, 0.78),   "tail": (-0.13, 0.0, 0.42),    "parent": "Hips"},
        {"name": "Shin_R",    "head": (-0.13, 0.0, 0.42),   "tail": (-0.13, 0.0, 0.06),    "parent": "Leg_R"},
    ])
    bind_with_auto_or_envelope(mesh_obj, arm_obj, use_auto=True)
    arm_verts = [i for i, item in enumerate(mesh_obj.data.attributes["arm_mask"].data) if item.value == 1]
    split_arm_with_rigid_islands(mesh_obj, arm_verts, "Arm_R", "Forearm_R", (-0.42, -0.12, 1.08), (-0.3, -0.7, -0.5))
    guard_humanoid_weights(mesh_obj, arm_obj, inner_hip_x=0.25, arm_cut_z=1.10)
    repair_zero_weights_and_normalize(mesh_obj, arm_obj, exclude_bones=["Root"])

    anim_humanoid_idle(arm_obj, 40, heavy=False, breath_z=0.04)
    anim_humanoid_walk(arm_obj, 24, heavy=False, short_step=True)

    # Attack_Cast (1-24): crouch gather -> levitate overhead charge -> snappy whip cast -> settle
    act = begin_action(arm_obj, "Attack_Cast")
    key_all_bones(arm_obj, 1)

    # Low crouch anticipation (f=4)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=10.0, rz_deg=-10.0, loc=(0.0, 0.04, -0.07))
    pose_world(arm_obj, "Spine", rx_deg=18.0, rz_deg=-12.0)
    pose_world(arm_obj, "Head", rx_deg=-8.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-26.0, ry_deg=10.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-34.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-22.0, ry_deg=-12.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-38.0)
    pose_world(arm_obj, "Shin_L", rx_deg=26.0)
    pose_world(arm_obj, "Shin_R", rx_deg=26.0)
    key_all_bones(arm_obj, 4)

    # Rise levitating up throwing staff high & chest arched back (f=10 -> f=12 hold power)
    for f, dz, pitch in [(10, 0.18, -20.0), (12, 0.21, -24.0)]:
        reset_pose(arm_obj)
        pose_world(arm_obj, "Hips", rx_deg=-8.0, rz_deg=-16.0, loc=(0.0, 0.06, dz))
        pose_world(arm_obj, "Spine", rx_deg=pitch, rz_deg=-14.0)
        pose_world(arm_obj, "Head", rx_deg=-16.0, rz_deg=10.0)
        pose_world(arm_obj, "Arm_R", rx_deg=-110.0, ry_deg=18.0, rz_deg=-14.0)
        pose_world(arm_obj, "Forearm_R", rx_deg=-30.0)
        pose_world(arm_obj, "Arm_L", rx_deg=-48.0, ry_deg=-34.0)
        pose_world(arm_obj, "Forearm_L", rx_deg=-48.0)
        pose_world(arm_obj, "Shin_L", rx_deg=20.0)
        pose_world(arm_obj, "Shin_R", rx_deg=16.0)
        key_all_bones(arm_obj, f)

    # 3-frame snap thrust forward (f=15 + f=16 head/arm whip extension!)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=12.0, rz_deg=18.0, loc=(0.0, -0.10, 0.02))
    pose_world(arm_obj, "Spine", rx_deg=30.0, rz_deg=20.0)
    pose_world(arm_obj, "Head", rx_deg=4.0, rz_deg=-10.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-52.0, ry_deg=6.0, rz_deg=22.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=34.0, rz_deg=12.0)
    pose_world(arm_obj, "Arm_L", rx_deg=18.0, ry_deg=-36.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-20.0)
    key_all_bones(arm_obj, 15)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=8.0, rz_deg=12.0, loc=(0.0, -0.06, 0.0))
    pose_world(arm_obj, "Spine", rx_deg=22.0, rz_deg=14.0)
    pose_world(arm_obj, "Head", rx_deg=16.0, rz_deg=-12.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-40.0, ry_deg=12.0, rz_deg=26.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=40.0, rz_deg=16.0)
    pose_world(arm_obj, "Arm_L", rx_deg=26.0, ry_deg=-28.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-16.0)
    key_all_bones(arm_obj, 17)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", loc=(0.0, 0.0, -0.02))
    pose_world(arm_obj, "Spine", rx_deg=-4.0)
    key_all_bones(arm_obj, 20)

    reset_pose(arm_obj)
    key_all_bones(arm_obj, 24)
    push_action_to_nla(arm_obj, act, "Attack_Cast", 1, 24)

    anim_hit(arm_obj, 10)
    anim_death_collapse(arm_obj, 24, heavy=False, hips_z=0.80)
    return arm_obj, mesh_obj


def process_enemy_brute(filepath):
    meshes = import_and_prepare_meshes(filepath)
    body_obj = [m for m in meshes if "weapon" not in m.name.lower()][0]
    wep_obj = [m for m in meshes if "weapon" in m.name.lower()][0]
    tag_int_attribute(body_obj, "arm_mask", lambda co: 0)
    tag_int_attribute(wep_obj, "arm_mask", lambda co: 1)
    mesh_obj = join_meshes(meshes, "Brute_Mesh")

    arm_obj = create_armature("Armature", [
        {"name": "Root",      "head": (0.0, 0.0, 0.0),      "tail": (0.0, 0.0, 0.35),      "parent": None, "deform": False},
        {"name": "Hips",      "head": (0.0, 0.0, 0.84),     "tail": (0.0, 0.0, 1.06),      "parent": "Root"},
        {"name": "Spine",     "head": (0.0, 0.0, 1.06),     "tail": (0.0, 0.0, 1.66),      "parent": "Hips"},
        {"name": "Head",      "head": (0.0, 0.0, 1.68),     "tail": (0.0, 0.0, 2.04),      "parent": "Spine"},
        {"name": "Arm_L",     "head": (0.50, 0.0, 1.48),    "tail": (0.64, -0.08, 1.06),   "parent": "Spine"},
        {"name": "Forearm_L", "head": (0.64, -0.08, 1.06),  "tail": (0.72, -0.16, 0.72),   "parent": "Arm_L"},
        {"name": "Arm_R",     "head": (-0.50, 0.0, 1.48),   "tail": (-0.64, -0.12, 1.06),  "parent": "Spine"},
        {"name": "Forearm_R", "head": (-0.64, -0.12, 1.06), "tail": (-0.72, -0.45, 0.86),  "parent": "Arm_R"},
        {"name": "Leg_L",     "head": (0.21, 0.0, 0.82),    "tail": (0.25, 0.0, 0.46),     "parent": "Hips"},
        {"name": "Shin_L",    "head": (0.25, 0.0, 0.46),    "tail": (0.25, 0.0, 0.05),     "parent": "Leg_L"},
        {"name": "Leg_R",     "head": (-0.21, 0.0, 0.82),   "tail": (-0.25, 0.0, 0.46),    "parent": "Hips"},
        {"name": "Shin_R",    "head": (-0.25, 0.0, 0.46),   "tail": (-0.25, 0.0, 0.05),    "parent": "Leg_R"},
    ])
    bind_with_auto_or_envelope(mesh_obj, arm_obj, use_auto=True)
    arm_verts = [i for i, item in enumerate(mesh_obj.data.attributes["arm_mask"].data) if item.value == 1]
    split_arm_with_rigid_islands(mesh_obj, arm_verts, "Arm_R", "Forearm_R", (-0.64, -0.12, 1.06), (-0.2, -0.9, -0.4))
    guard_humanoid_weights(mesh_obj, arm_obj, inner_hip_x=0.40, arm_cut_z=1.22)
    clamp_leg_knees(mesh_obj, knee_z=0.46, leg_top_z=0.95, blend_band=0.065)
    repair_zero_weights_and_normalize(mesh_obj, arm_obj, exclude_bones=["Root"])

    anim_humanoid_idle(arm_obj, 48, heavy=True, breath_z=0.045)
    anim_humanoid_walk(arm_obj, 32, heavy=True)

    # Attack_Smash (1-30): heavy squat dip -> slow looming hoist -> 3-frame earthshatter smash -> ground shudder -> wrench up
    act = begin_action(arm_obj, "Attack_Smash")
    key_all_bones(arm_obj, 1)

    # Anticipation squat before hoisting heavy maul (f=5)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=12.0, rz_deg=-10.0, loc=(0.0, 0.04, -0.12))
    pose_world(arm_obj, "Spine", rx_deg=14.0, rz_deg=-12.0)
    pose_world(arm_obj, "Head", rx_deg=-8.0)
    pose_world(arm_obj, "Arm_R", rx_deg=18.0, ry_deg=14.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-34.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-18.0, ry_deg=-18.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-38.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-26.0)
    pose_world(arm_obj, "Shin_L", rx_deg=42.0)
    pose_world(arm_obj, "Leg_R", rx_deg=-12.0)
    pose_world(arm_obj, "Shin_R", rx_deg=34.0)
    key_all_bones(arm_obj, 5)

    # Heavy looming windup & apex hang (f=12 -> f=15)
    for f, rx_b, dz in [(12, -24.0, 0.02), (15, -30.0, 0.05)]:
        reset_pose(arm_obj)
        pose_world(arm_obj, "Hips", rx_deg=-12.0, rz_deg=-16.0, loc=(-0.06, 0.08, dz))
        pose_world(arm_obj, "Spine", rx_deg=rx_b, ry_deg=-6.0, rz_deg=-20.0)
        pose_world(arm_obj, "Head", rx_deg=-14.0, rz_deg=16.0)
        pose_world(arm_obj, "Arm_R", rx_deg=-102.0, ry_deg=22.0, rz_deg=-22.0)
        pose_world(arm_obj, "Forearm_R", rx_deg=-44.0)
        pose_world(arm_obj, "Arm_L", rx_deg=-32.0, ry_deg=-32.0)
        pose_world(arm_obj, "Forearm_L", rx_deg=-46.0)
        pose_world(arm_obj, "Leg_L", rx_deg=-22.0, loc=(0.0, 0.0, 0.06))
        pose_world(arm_obj, "Shin_L", rx_deg=36.0)
        pose_world(arm_obj, "Leg_R", rx_deg=22.0)
        pose_world(arm_obj, "Shin_R", rx_deg=14.0)
        key_all_bones(arm_obj, f)

    # 3-frame crushing slam: Spine leads at f=17, maul whips straight forward at f=18!
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=14.0, rz_deg=12.0, loc=(0.0, -0.14, -0.06))
    pose_world(arm_obj, "Spine", rx_deg=34.0, rz_deg=16.0)
    pose_world(arm_obj, "Head", rx_deg=0.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-26.0, ry_deg=4.0, rz_deg=8.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=24.0)
    pose_world(arm_obj, "Arm_L", rx_deg=20.0, ry_deg=-26.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-26.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-28.0)
    pose_world(arm_obj, "Shin_L", rx_deg=38.0)
    pose_world(arm_obj, "Leg_R", rx_deg=22.0)
    pose_world(arm_obj, "Shin_R", rx_deg=20.0)
    key_all_bones(arm_obj, 17)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=18.0, rz_deg=16.0, loc=(0.04, -0.20, -0.16))
    pose_world(arm_obj, "Spine", rx_deg=44.0, rz_deg=20.0)
    pose_world(arm_obj, "Head", rx_deg=20.0, rz_deg=-12.0)
    pose_world(arm_obj, "Arm_R", rx_deg=22.0, ry_deg=-8.0, rz_deg=16.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=42.0)
    pose_world(arm_obj, "Arm_L", rx_deg=36.0, ry_deg=-22.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-20.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-34.0)
    pose_world(arm_obj, "Shin_L", rx_deg=44.0)
    pose_world(arm_obj, "Leg_R", rx_deg=18.0)
    pose_world(arm_obj, "Shin_R", rx_deg=28.0)
    key_all_bones(arm_obj, 18)

    # Impact shudder bounce (f=21 -> f=24 wrench free)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=15.0, rz_deg=12.0, loc=(0.02, -0.16, -0.11))
    pose_world(arm_obj, "Spine", rx_deg=36.0, rz_deg=14.0)
    pose_world(arm_obj, "Head", rx_deg=12.0, rz_deg=-8.0)
    pose_world(arm_obj, "Arm_R", rx_deg=14.0, ry_deg=-4.0, rz_deg=12.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=28.0)
    pose_world(arm_obj, "Arm_L", rx_deg=26.0, ry_deg=-18.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-26.0)
    pose_world(arm_obj, "Shin_L", rx_deg=34.0)
    pose_world(arm_obj, "Leg_R", rx_deg=20.0)
    pose_world(arm_obj, "Shin_R", rx_deg=20.0)
    key_all_bones(arm_obj, 21)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=6.0, loc=(0.0, -0.06, -0.05))
    pose_world(arm_obj, "Spine", rx_deg=14.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-10.0, ry_deg=6.0)
    key_all_bones(arm_obj, 25)

    reset_pose(arm_obj)
    key_all_bones(arm_obj, 30)
    push_action_to_nla(arm_obj, act, "Attack_Smash", 1, 30)

    anim_hit(arm_obj, 10)
    anim_death_collapse(arm_obj, 28, heavy=True, hips_z=0.84)
    return arm_obj, mesh_obj


def process_enemy_wraith(filepath):
    meshes = import_and_prepare_meshes(filepath)
    body_obj = [m for m in meshes if "weapon" not in m.name.lower()][0]
    wep_obj = [m for m in meshes if "weapon" in m.name.lower()][0]
    tag_int_attribute(body_obj, "arm_mask", lambda co: 0)
    tag_int_attribute(wep_obj, "arm_mask", lambda co: 1)
    mesh_obj = join_meshes(meshes, "Wraith_Mesh")

    # No leg bones for Wraith: Root -> Spine -> Head, Arm_L->Forearm_L, Arm_R->Forearm_R
    arm_obj = create_armature("Armature", [
        {"name": "Root",      "head": (0.0, 0.0, 0.0),      "tail": (0.0, 0.0, 0.45),      "parent": None, "deform": False},
        {"name": "Spine",     "head": (0.0, 0.0, 0.72),     "tail": (0.0, 0.0, 1.38),      "parent": "Root"},
        {"name": "Head",      "head": (0.0, 0.0, 1.40),     "tail": (0.0, 0.0, 1.88),      "parent": "Spine"},
        {"name": "Arm_L",     "head": (0.28, 0.0, 1.32),    "tail": (0.38, -0.06, 0.98),   "parent": "Spine"},
        {"name": "Forearm_L", "head": (0.38, -0.06, 0.98),  "tail": (0.48, -0.14, 0.72),   "parent": "Arm_L"},
        {"name": "Arm_R",     "head": (-0.28, 0.0, 1.32),   "tail": (-0.38, -0.12, 0.98),  "parent": "Spine"},
        {"name": "Forearm_R", "head": (-0.38, -0.12, 0.98), "tail": (-0.46, -0.45, 0.76),  "parent": "Arm_R"},
    ])
    bind_with_auto_or_envelope(mesh_obj, arm_obj, use_auto=True)
    arm_verts = [i for i, item in enumerate(mesh_obj.data.attributes["arm_mask"].data) if item.value == 1]
    split_arm_with_rigid_islands(mesh_obj, arm_verts, "Arm_R", "Forearm_R", (-0.38, -0.12, 0.98), (-0.2, -0.9, -0.4))
    # Keep cloak tail attached to Spine so the whole floating torso glides without pinning at Z=0
    cloak_tail = [i for i, v in enumerate(mesh_obj.data.vertices) if mesh_obj.data.attributes["arm_mask"].data[i].value == 0 and v.co.z < 1.32 and abs(v.co.x) < 0.24]
    set_vertex_exclusive_weight(mesh_obj, cloak_tail, "Spine", 1.0)
    guard_humanoid_weights(mesh_obj, arm_obj, inner_hip_x=0.22, arm_cut_z=1.12)
    repair_zero_weights_and_normalize(mesh_obj, arm_obj, exclude_bones=["Root"])

    # Idle (1-40 loop): figure-8 ethereal hover with undulating elbow & scythe arm drag
    act = begin_action(arm_obj, "Idle")
    span = 39
    frames = list(range(1, 40, 2)) + [40]
    for f in frames:
        t = 2.0 * math.pi * (f - 1) / span
        h = 0.24 + math.sin(t) * 0.12
        sx = math.sin(t * 1.0 - 0.5) * 0.06
        sway = math.sin(t) * 6.5
        arm_lag = math.sin(t - 0.75) * 8.0
        reset_pose(arm_obj)
        pose_world(arm_obj, "Spine", rx_deg=5.0 + math.cos(t) * 4.5, ry_deg=sway, rz_deg=math.sin(t) * 4.0, loc=(sx, 0.0, h))
        pose_world(arm_obj, "Head", rx_deg=-5.0 - math.cos(t - 0.5) * 4.0, ry_deg=-sway * 0.55, rz_deg=-math.sin(t - 0.4) * 5.0)
        pose_world(arm_obj, "Arm_L", rx_deg=-12.0 + arm_lag, ry_deg=-10.0 - sway)
        pose_world(arm_obj, "Forearm_L", rx_deg=-24.0 + arm_lag * 0.6)
        pose_world(arm_obj, "Arm_R", rx_deg=-8.0 - arm_lag, ry_deg=10.0 - sway)
        pose_world(arm_obj, "Forearm_R", rx_deg=-12.0 - arm_lag * 0.6)
        key_all_bones(arm_obj, f)
    push_action_to_nla(arm_obj, act, "Idle", 1, 40)

    # Walk (1-24 loop): fast forward-leaning serpentine spectral glide
    act_w = begin_action(arm_obj, "Walk")
    span_w = 23
    frames_w = list(range(1, 24, 2)) + [24]
    for f in frames_w:
        t = 2.0 * math.pi * (f - 1) / span_w
        dz = 0.26 + math.cos(2.0 * t) * 0.075
        weave_x = math.sin(t) * 0.11
        roll = math.sin(t) * 10.0
        lag = math.sin(t - 0.55)
        reset_pose(arm_obj)
        pose_world(arm_obj, "Spine", rx_deg=26.0 + math.cos(2.0 * t) * 4.0, ry_deg=roll, rz_deg=-roll * 0.9, loc=(weave_x, -0.06, dz))
        pose_world(arm_obj, "Head", rx_deg=-20.0, ry_deg=-roll * 0.6, rz_deg=lag * 7.0)
        pose_world(arm_obj, "Arm_L", rx_deg=26.0 + lag * 10.0, ry_deg=-16.0 - abs(lag) * 8.0)
        pose_world(arm_obj, "Forearm_L", rx_deg=-28.0 + lag * 8.0)
        pose_world(arm_obj, "Arm_R", rx_deg=18.0 - lag * 10.0, ry_deg=14.0 + abs(lag) * 8.0)
        pose_world(arm_obj, "Forearm_R", rx_deg=-14.0 - lag * 8.0)
        key_all_bones(arm_obj, f)
    push_action_to_nla(arm_obj, act_w, "Walk", 1, 24)

    # Attack_Scythe (1-22): pull back elbow coiled -> explosive 4-frame lunge + elbow whip slash -> overshoot -> settle
    act_a = begin_action(arm_obj, "Attack_Scythe")
    reset_pose(arm_obj)
    pose_world(arm_obj, "Spine", rx_deg=6.0, loc=(0.0, 0.0, 0.22))
    key_all_bones(arm_obj, 1)

    # Coil right back (f=4 -> f=7)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Spine", rx_deg=-12.0, ry_deg=-10.0, rz_deg=-28.0, loc=(-0.10, 0.10, 0.28))
    pose_world(arm_obj, "Head", rz_deg=20.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-16.0, ry_deg=28.0, rz_deg=-42.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-40.0, rz_deg=-16.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-26.0, ry_deg=-24.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-36.0)
    key_all_bones(arm_obj, 4)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Spine", rx_deg=-20.0, ry_deg=-14.0, rz_deg=-42.0, loc=(-0.14, 0.14, 0.30))
    pose_world(arm_obj, "Head", rx_deg=-6.0, rz_deg=32.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-22.0, ry_deg=36.0, rz_deg=-64.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-48.0, rz_deg=-20.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-38.0, ry_deg=-30.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-42.0)
    key_all_bones(arm_obj, 7)

    # Fast 4-frame whip cut forward across body (f=10 Spine -> f=12 Scythe/Forearm whip!)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Spine", rx_deg=28.0, ry_deg=12.0, rz_deg=34.0, loc=(0.06, -0.18, 0.20))
    pose_world(arm_obj, "Head", rx_deg=-10.0, rz_deg=-18.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-22.0, ry_deg=6.0, rz_deg=36.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=30.0, rz_deg=20.0)
    pose_world(arm_obj, "Arm_L", rx_deg=14.0, ry_deg=-28.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-22.0)
    key_all_bones(arm_obj, 10)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Spine", rx_deg=34.0, ry_deg=16.0, rz_deg=56.0, loc=(0.14, -0.24, 0.18))
    pose_world(arm_obj, "Head", rx_deg=-18.0, rz_deg=-38.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-28.0, ry_deg=-16.0, rz_deg=76.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=42.0, rz_deg=26.0)
    pose_world(arm_obj, "Arm_L", rx_deg=28.0, ry_deg=-38.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-18.0)
    key_all_bones(arm_obj, 12)

    # Follow-through drift bounce (f=16)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Spine", rx_deg=20.0, rz_deg=32.0, loc=(0.08, -0.14, 0.22))
    pose_world(arm_obj, "Head", rx_deg=-10.0, rz_deg=-20.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-18.0, ry_deg=-8.0, rz_deg=54.0)
    pose_world(arm_obj, "Arm_L", rx_deg=10.0, ry_deg=-24.0)
    key_all_bones(arm_obj, 16)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Spine", rx_deg=6.0, loc=(0.0, 0.0, 0.18))
    key_all_bones(arm_obj, 22)
    push_action_to_nla(arm_obj, act_a, "Attack_Scythe", 1, 22)

    anim_hit(arm_obj, 10, has_hips=False)

    # Death (1-24): spiral shrink/sink down to Z=0
    act_d = begin_action(arm_obj, "Death")
    reset_pose(arm_obj)
    pose_world(arm_obj, "Spine", loc=(0.0, 0.0, 0.18))
    key_all_bones(arm_obj, 1)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Spine", rx_deg=-24.0, rz_deg=110.0, loc=(0.0, 0.0, -0.10), scale=(0.82, 0.82, 0.82))
    pose_world(arm_obj, "Arm_L", ry_deg=-35.0)
    pose_world(arm_obj, "Arm_R", ry_deg=35.0)
    key_all_bones(arm_obj, 10)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Spine", rx_deg=20.0, rz_deg=260.0, loc=(0.0, 0.0, -0.68), scale=(0.15, 0.15, 0.15))
    key_all_bones(arm_obj, 24)
    push_action_to_nla(arm_obj, act_d, "Death", 1, 24)

    return arm_obj, mesh_obj


def process_boss_warden(filepath):
    meshes = import_and_prepare_meshes(filepath)
    body_obj = [m for m in meshes if "weapon" not in m.name.lower()][0]
    wep_obj = [m for m in meshes if "weapon" in m.name.lower()][0]
    tag_int_attribute(body_obj, "arm_mask", lambda co: 0)
    tag_int_attribute(wep_obj, "arm_mask", lambda co: 1)
    cape_verts_raw = tag_material_group(body_obj, ["CrimsonCape"])
    tag_int_attribute(
        body_obj,
        "cape_mask",
        lambda co: 1 if co.y > 0.14 else 0,
    )
    tag_int_attribute(wep_obj, "cape_mask", lambda co: 0)
    mesh_obj = join_meshes(meshes, "Warden_Mesh")

    arm_obj = create_armature("Armature", [
        {"name": "Root",      "head": (0.0, 0.0, 0.0),      "tail": (0.0, 0.0, 0.45),      "parent": None, "deform": False},
        {"name": "Hips",      "head": (0.0, 0.0, 1.18),     "tail": (0.0, 0.0, 1.42),      "parent": "Root"},
        {"name": "Spine",     "head": (0.0, 0.0, 1.42),     "tail": (0.0, 0.0, 2.14),      "parent": "Hips"},
        {"name": "Head",      "head": (0.0, 0.0, 2.18),     "tail": (0.0, 0.0, 2.82),      "parent": "Spine"},
        {"name": "Arm_L",     "head": (0.56, 0.0, 1.92),    "tail": (0.68, -0.10, 1.40),   "parent": "Spine"},
        {"name": "Forearm_L", "head": (0.68, -0.10, 1.40),  "tail": (0.78, -0.24, 1.02),   "parent": "Arm_L"},
        {"name": "Arm_R",     "head": (-0.56, 0.0, 1.92),   "tail": (-0.66, -0.16, 1.40),  "parent": "Spine"},
        {"name": "Forearm_R", "head": (-0.66, -0.16, 1.40), "tail": (-0.76, -0.58, 1.18),  "parent": "Arm_R"},
        {"name": "Cape",      "head": (0.0, 0.22, 1.98),    "tail": (0.0, 0.48, 0.40),     "parent": "Spine"},
        {"name": "Leg_L",     "head": (0.23, 0.0, 1.15),    "tail": (0.27, -0.04, 0.68),   "parent": "Hips"},
        {"name": "Shin_L",    "head": (0.27, -0.04, 0.68),  "tail": (0.27, -0.04, 0.06),   "parent": "Leg_L"},
        {"name": "Leg_R",     "head": (-0.23, 0.0, 1.15),   "tail": (-0.27, -0.04, 0.68),  "parent": "Hips"},
        {"name": "Shin_R",    "head": (-0.27, -0.04, 0.68), "tail": (-0.27, -0.04, 0.06),  "parent": "Leg_R"},
    ])
    bind_with_auto_or_envelope(mesh_obj, arm_obj, use_auto=True)
    arm_verts = [i for i, item in enumerate(mesh_obj.data.attributes["arm_mask"].data) if item.value == 1]
    split_arm_with_rigid_islands(mesh_obj, arm_verts, "Arm_R", "Forearm_R", (-0.66, -0.16, 1.40), (-0.2, -0.9, -0.35))
    cape_verts = [i for i in cape_verts_raw if mesh_obj.data.attributes["cape_mask"].data[i].value == 1]
    set_vertex_exclusive_weight(mesh_obj, cape_verts, "Cape", 1.0)
    guard_humanoid_weights(mesh_obj, arm_obj, inner_hip_x=0.47, arm_cut_z=1.55, wing_or_cape_bones=["Cape"])
    clamp_leg_knees(mesh_obj, knee_z=0.68, leg_top_z=1.28, blend_band=0.075, max_y=0.08)
    repair_zero_weights_and_normalize(mesh_obj, arm_obj, exclude_bones=["Root"])

    anim_humanoid_idle(arm_obj, 48, heavy=True, cape_bone="Cape", breath_z=0.05)
    anim_humanoid_walk(arm_obj, 30, heavy=True, cape_bone="Cape")

    # Attack_Slash (1-28): dip gather -> deep rear elbow coil -> 4-frame greatsword whip cleave -> settle
    act_s = begin_action(arm_obj, "Attack_Slash")
    key_all_bones(arm_obj, 1)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=8.0, rz_deg=-18.0, loc=(-0.05, 0.04, -0.10))
    pose_world(arm_obj, "Spine", rx_deg=12.0, rz_deg=-26.0)
    pose_world(arm_obj, "Head", rz_deg=18.0)
    pose_world(arm_obj, "Arm_R", rx_deg=10.0, ry_deg=16.0, rz_deg=-28.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-32.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-16.0, ry_deg=-18.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-32.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-18.0)
    pose_world(arm_obj, "Shin_L", rx_deg=30.0)
    pose_world(arm_obj, "Shin_R", rx_deg=26.0)
    pose_world(arm_obj, "Cape", rx_deg=16.0, ry_deg=10.0)
    key_all_bones(arm_obj, 4)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=-10.0, rz_deg=-30.0, loc=(-0.10, 0.08, -0.06))
    pose_world(arm_obj, "Spine", rx_deg=-14.0, rz_deg=-42.0)
    pose_world(arm_obj, "Head", rx_deg=-6.0, rz_deg=34.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-34.0, ry_deg=26.0, rz_deg=-54.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-44.0, rz_deg=-14.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-28.0, ry_deg=-28.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-40.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-24.0)
    pose_world(arm_obj, "Shin_L", rx_deg=36.0)
    pose_world(arm_obj, "Leg_R", rx_deg=14.0)
    pose_world(arm_obj, "Shin_R", rx_deg=20.0)
    pose_world(arm_obj, "Cape", rx_deg=28.0, ry_deg=20.0)
    key_all_bones(arm_obj, 10)

    # Torso drives slash at f=14, greatsword & forearm whip out at f=16!
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=14.0, rz_deg=26.0, loc=(0.06, -0.18, -0.12))
    pose_world(arm_obj, "Spine", rx_deg=26.0, rz_deg=44.0)
    pose_world(arm_obj, "Head", rx_deg=-8.0, rz_deg=-24.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-20.0, ry_deg=0.0, rz_deg=44.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=32.0, rz_deg=20.0)
    pose_world(arm_obj, "Arm_L", rx_deg=18.0, ry_deg=-28.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-24.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-30.0)
    pose_world(arm_obj, "Shin_L", rx_deg=38.0)
    pose_world(arm_obj, "Leg_R", rx_deg=22.0)
    pose_world(arm_obj, "Shin_R", rx_deg=18.0)
    pose_world(arm_obj, "Cape", rx_deg=34.0, ry_deg=-10.0)
    key_all_bones(arm_obj, 14)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=14.0, rz_deg=32.0, loc=(0.10, -0.22, -0.10))
    pose_world(arm_obj, "Spine", rx_deg=26.0, rz_deg=50.0)
    pose_world(arm_obj, "Head", rx_deg=-14.0, rz_deg=-38.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-18.0, ry_deg=-16.0, rz_deg=76.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=42.0, rz_deg=26.0)
    pose_world(arm_obj, "Arm_L", rx_deg=26.0, ry_deg=-34.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-18.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-32.0)
    pose_world(arm_obj, "Shin_L", rx_deg=40.0)
    pose_world(arm_obj, "Leg_R", rx_deg=24.0)
    pose_world(arm_obj, "Shin_R", rx_deg=20.0)
    pose_world(arm_obj, "Cape", rx_deg=26.0, ry_deg=-22.0)
    key_all_bones(arm_obj, 16)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=8.0, rz_deg=18.0, loc=(0.04, -0.10, -0.05))
    pose_world(arm_obj, "Spine", rx_deg=12.0, rz_deg=24.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-10.0, rz_deg=48.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=16.0)
    pose_world(arm_obj, "Cape", rx_deg=18.0, ry_deg=-14.0)
    key_all_bones(arm_obj, 21)

    reset_pose(arm_obj)
    key_all_bones(arm_obj, 28)
    push_action_to_nla(arm_obj, act_s, "Attack_Slash", 1, 28)

    # Attack_Slam (1-34): heavy knee crouch -> towering overhead lift -> 4-frame forearm cleave down -> recover
    act_l = begin_action(arm_obj, "Attack_Slam")
    key_all_bones(arm_obj, 1)

    # Gather squat (f=5)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=14.0, loc=(0.0, 0.04, -0.14))
    pose_world(arm_obj, "Spine", rx_deg=16.0)
    pose_world(arm_obj, "Arm_R", rx_deg=16.0, ry_deg=14.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-34.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-20.0, ry_deg=-14.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-40.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-26.0)
    pose_world(arm_obj, "Shin_L", rx_deg=44.0)
    pose_world(arm_obj, "Leg_R", rx_deg=-14.0)
    pose_world(arm_obj, "Shin_R", rx_deg=34.0)
    pose_world(arm_obj, "Cape", rx_deg=10.0)
    key_all_bones(arm_obj, 5)

    # Towering overhead arch & apex hold (f=12 -> f=15)
    for f, dz, pitch in [(12, 0.10, -24.0), (15, 0.14, -30.0)]:
        reset_pose(arm_obj)
        pose_world(arm_obj, "Hips", rx_deg=-14.0, loc=(0.0, 0.10, dz))
        pose_world(arm_obj, "Spine", rx_deg=pitch)
        pose_world(arm_obj, "Head", rx_deg=-16.0)
        pose_world(arm_obj, "Arm_R", rx_deg=-108.0, ry_deg=18.0)
        pose_world(arm_obj, "Forearm_R", rx_deg=-44.0)
        pose_world(arm_obj, "Arm_L", rx_deg=-52.0, ry_deg=-24.0)
        pose_world(arm_obj, "Forearm_L", rx_deg=-48.0)
        pose_world(arm_obj, "Leg_L", rx_deg=-22.0, loc=(0.0, 0.0, 0.06))
        pose_world(arm_obj, "Shin_L", rx_deg=32.0)
        pose_world(arm_obj, "Cape", rx_deg=22.0)
        key_all_bones(arm_obj, f)

    # 4-frame earthshattering cleave down (f=18 -> f=20 impact -> f=22 follow-through)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=14.0, loc=(0.0, -0.14, -0.08))
    pose_world(arm_obj, "Spine", rx_deg=32.0)
    pose_world(arm_obj, "Head", rx_deg=4.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-24.0, ry_deg=0.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=24.0)
    pose_world(arm_obj, "Arm_L", rx_deg=14.0, ry_deg=-20.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-28.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-28.0)
    pose_world(arm_obj, "Shin_L", rx_deg=38.0)
    pose_world(arm_obj, "Leg_R", rx_deg=22.0)
    pose_world(arm_obj, "Shin_R", rx_deg=18.0)
    pose_world(arm_obj, "Cape", rx_deg=10.0)
    key_all_bones(arm_obj, 18)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=20.0, loc=(0.0, -0.22, -0.20))
    pose_world(arm_obj, "Spine", rx_deg=42.0)
    pose_world(arm_obj, "Head", rx_deg=20.0)
    pose_world(arm_obj, "Arm_R", rx_deg=28.0, ry_deg=-6.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=42.0)
    pose_world(arm_obj, "Arm_L", rx_deg=32.0, ry_deg=-24.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-18.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-34.0)
    pose_world(arm_obj, "Shin_L", rx_deg=46.0)
    pose_world(arm_obj, "Leg_R", rx_deg=18.0)
    pose_world(arm_obj, "Shin_R", rx_deg=26.0)
    pose_world(arm_obj, "Cape", rx_deg=12.0)
    key_all_bones(arm_obj, 20)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=16.0, loc=(0.0, -0.20, -0.15))
    pose_world(arm_obj, "Spine", rx_deg=36.0)
    pose_world(arm_obj, "Head", rx_deg=14.0)
    pose_world(arm_obj, "Arm_R", rx_deg=20.0, ry_deg=-4.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=30.0)
    pose_world(arm_obj, "Arm_L", rx_deg=24.0, ry_deg=-18.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-28.0)
    pose_world(arm_obj, "Shin_L", rx_deg=38.0)
    pose_world(arm_obj, "Leg_R", rx_deg=20.0)
    pose_world(arm_obj, "Shin_R", rx_deg=22.0)
    pose_world(arm_obj, "Cape", rx_deg=16.0)
    key_all_bones(arm_obj, 22)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=8.0, loc=(0.0, -0.08, -0.06))
    pose_world(arm_obj, "Spine", rx_deg=16.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-8.0)
    pose_world(arm_obj, "Cape", rx_deg=16.0)
    key_all_bones(arm_obj, 28)

    reset_pose(arm_obj)
    key_all_bones(arm_obj, 34)
    push_action_to_nla(arm_obj, act_l, "Attack_Slam", 1, 34)

    anim_hit(arm_obj, 10, cape_bone="Cape")
    anim_death_collapse(arm_obj, 36, heavy=True, cape_bone="Cape", hips_z=1.18)
    return arm_obj, mesh_obj


def process_boss_dreadlord(filepath):
    meshes = import_and_prepare_meshes(filepath)
    body_obj = [m for m in meshes if "weapon" not in m.name.lower()][0]
    wep_obj = [m for m in meshes if "weapon" in m.name.lower()][0]
    tag_int_attribute(body_obj, "arm_mask", lambda co: 0)
    tag_int_attribute(wep_obj, "arm_mask", lambda co: 1)
    wing_raw = tag_material_group(body_obj, ["WingBone", "WingMem"])
    tag_int_attribute(
        body_obj,
        "wing_side",
        lambda co: 1 if co.x > 0.28 else (-1 if co.x < -0.28 else 0),
    )
    tag_int_attribute(wep_obj, "wing_side", lambda co: 0)
    mesh_obj = join_meshes(meshes, "Dreadlord_Mesh")

    arm_obj = create_armature("Armature", [
        {"name": "Root",      "head": (0.0, 0.0, 0.0),      "tail": (0.0, 0.0, 0.50),      "parent": None, "deform": False},
        {"name": "Hips",      "head": (0.0, 0.0, 1.30),     "tail": (0.0, 0.0, 1.56),      "parent": "Root"},
        {"name": "Spine",     "head": (0.0, 0.0, 1.56),     "tail": (0.0, 0.0, 2.28),      "parent": "Hips"},
        {"name": "Head",      "head": (0.0, 0.0, 2.32),     "tail": (0.0, 0.0, 2.86),      "parent": "Spine"},
        {"name": "Arm_L",     "head": (0.62, 0.0, 2.08),    "tail": (0.72, -0.10, 1.50),   "parent": "Spine"},
        {"name": "Forearm_L", "head": (0.72, -0.10, 1.50),  "tail": (0.80, -0.22, 1.15),   "parent": "Arm_L"},
        {"name": "Arm_R",     "head": (-0.60, 0.0, 2.08),   "tail": (-0.70, -0.16, 1.50),  "parent": "Spine"},
        {"name": "Forearm_R", "head": (-0.70, -0.16, 1.50), "tail": (-0.78, -0.55, 1.30),  "parent": "Arm_R"},
        {"name": "Wing_L",    "head": (0.28, 0.26, 2.15),   "tail": (2.05, 0.46, 2.40),    "parent": "Spine", "roll_target": (0.0, 0.0, 1.0)},
        {"name": "Wing_R",    "head": (-0.28, 0.26, 2.15),  "tail": (-2.05, 0.46, 2.40),   "parent": "Spine", "roll_target": (0.0, 0.0, 1.0)},
        {"name": "Leg_L",     "head": (0.25, 0.0, 1.28),    "tail": (0.28, -0.02, 0.76),   "parent": "Hips"},
        {"name": "Shin_L",    "head": (0.28, -0.02, 0.76),  "tail": (0.28, -0.02, 0.06),   "parent": "Leg_L"},
        {"name": "Leg_R",     "head": (-0.25, 0.0, 1.28),   "tail": (-0.28, -0.02, 0.76),  "parent": "Hips"},
        {"name": "Shin_R",    "head": (-0.28, -0.02, 0.76), "tail": (-0.28, -0.02, 0.06),  "parent": "Leg_R"},
    ])
    bind_with_auto_or_envelope(mesh_obj, arm_obj, use_auto=True)
    arm_verts = [i for i, item in enumerate(mesh_obj.data.attributes["arm_mask"].data) if item.value == 1]
    split_arm_with_rigid_islands(mesh_obj, arm_verts, "Arm_R", "Forearm_R", (-0.70, -0.16, 1.50), (-0.2, -0.9, -0.35))
    wing_l = [i for i in wing_raw if mesh_obj.data.attributes["wing_side"].data[i].value == 1]
    wing_r = [i for i in wing_raw if mesh_obj.data.attributes["wing_side"].data[i].value == -1]
    set_vertex_exclusive_weight(mesh_obj, wing_l, "Wing_L", 1.0)
    set_vertex_exclusive_weight(mesh_obj, wing_r, "Wing_R", 1.0)
    guard_humanoid_weights(mesh_obj, arm_obj, inner_hip_x=0.52, arm_cut_z=1.65, wing_or_cape_bones=["Wing_L", "Wing_R"])
    clamp_leg_knees(mesh_obj, knee_z=0.76, leg_top_z=1.39, blend_band=0.075, max_y=0.18)
    repair_zero_weights_and_normalize(mesh_obj, arm_obj, exclude_bones=["Root"])

    anim_humanoid_idle(arm_obj, 48, heavy=True, wings=True, breath_z=0.055)
    anim_humanoid_walk(arm_obj, 30, heavy=True, wings=True)

    # Attack_Halberd (1-28): crouch windup -> wide rear elbow coil -> lunging halberd whip sweep -> settle
    act_h = begin_action(arm_obj, "Attack_Halberd")
    key_all_bones(arm_obj, 1)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=8.0, rz_deg=-18.0, loc=(-0.06, 0.05, -0.12))
    pose_world(arm_obj, "Spine", rx_deg=12.0, rz_deg=-24.0)
    pose_world(arm_obj, "Head", rz_deg=18.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-14.0, ry_deg=16.0, rz_deg=-24.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-34.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-18.0, ry_deg=-16.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-34.0)
    pose_world(arm_obj, "Shin_L", rx_deg=32.0)
    pose_world(arm_obj, "Shin_R", rx_deg=28.0)
    pose_world(arm_obj, "Wing_L", ry_deg=-20.0, rz_deg=-14.0)
    pose_world(arm_obj, "Wing_R", ry_deg=20.0, rz_deg=14.0)
    key_all_bones(arm_obj, 4)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=-12.0, rz_deg=-32.0, loc=(-0.12, 0.12, -0.06))
    pose_world(arm_obj, "Spine", rx_deg=-20.0, rz_deg=-40.0)
    pose_world(arm_obj, "Head", rx_deg=-8.0, rz_deg=32.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-46.0, ry_deg=26.0, rz_deg=-48.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-46.0, rz_deg=-18.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-32.0, ry_deg=-28.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-44.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-24.0)
    pose_world(arm_obj, "Shin_L", rx_deg=38.0)
    pose_world(arm_obj, "Leg_R", rx_deg=18.0)
    pose_world(arm_obj, "Shin_R", rx_deg=18.0)
    pose_world(arm_obj, "Wing_L", rx_deg=16.0, ry_deg=-28.0, rz_deg=20.0)
    pose_world(arm_obj, "Wing_R", rx_deg=16.0, ry_deg=28.0, rz_deg=-20.0)
    key_all_bones(arm_obj, 10)

    # Lunging whip cleave + forearm extension + wing snap (f=14 -> f=16!)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=16.0, rz_deg=28.0, loc=(0.06, -0.22, -0.12))
    pose_world(arm_obj, "Spine", rx_deg=28.0, rz_deg=44.0)
    pose_world(arm_obj, "Head", rx_deg=-6.0, rz_deg=-24.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-26.0, ry_deg=4.0, rz_deg=42.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=34.0, rz_deg=22.0)
    pose_world(arm_obj, "Arm_L", rx_deg=18.0, ry_deg=-28.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-26.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-32.0)
    pose_world(arm_obj, "Shin_L", rx_deg=40.0)
    pose_world(arm_obj, "Leg_R", rx_deg=24.0)
    pose_world(arm_obj, "Shin_R", rx_deg=20.0)
    pose_world(arm_obj, "Wing_L", rx_deg=-10.0, ry_deg=10.0, rz_deg=-24.0)
    pose_world(arm_obj, "Wing_R", rx_deg=-10.0, ry_deg=-10.0, rz_deg=24.0)
    key_all_bones(arm_obj, 14)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=18.0, rz_deg=34.0, loc=(0.12, -0.26, -0.10))
    pose_world(arm_obj, "Spine", rx_deg=30.0, rz_deg=52.0)
    pose_world(arm_obj, "Head", rx_deg=-16.0, rz_deg=-40.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-24.0, ry_deg=-16.0, rz_deg=74.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=44.0, rz_deg=28.0)
    pose_world(arm_obj, "Arm_L", rx_deg=28.0, ry_deg=-34.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-20.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-34.0)
    pose_world(arm_obj, "Shin_L", rx_deg=42.0)
    pose_world(arm_obj, "Leg_R", rx_deg=26.0)
    pose_world(arm_obj, "Shin_R", rx_deg=22.0)
    pose_world(arm_obj, "Wing_L", rx_deg=-12.0, ry_deg=18.0, rz_deg=-32.0)
    pose_world(arm_obj, "Wing_R", rx_deg=-12.0, ry_deg=-18.0, rz_deg=32.0)
    key_all_bones(arm_obj, 16)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=10.0, rz_deg=18.0, loc=(0.04, -0.10, -0.05))
    pose_world(arm_obj, "Spine", rx_deg=14.0, rz_deg=22.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-12.0, rz_deg=44.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=14.0)
    pose_world(arm_obj, "Wing_L", ry_deg=-12.0)
    pose_world(arm_obj, "Wing_R", ry_deg=12.0)
    key_all_bones(arm_obj, 21)

    reset_pose(arm_obj)
    key_all_bones(arm_obj, 28)
    push_action_to_nla(arm_obj, act_h, "Attack_Halberd", 1, 28)

    # Attack_Roar (1-32): predatory folded crouch -> explosive high-arch wing flare + pulsing bellow -> weighty settle
    act_r = begin_action(arm_obj, "Attack_Roar")
    key_all_bones(arm_obj, 1)

    # Deep folded predatory crouch (f=6)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=12.0, loc=(0.0, 0.02, -0.18))
    pose_world(arm_obj, "Spine", rx_deg=22.0)
    pose_world(arm_obj, "Head", rx_deg=18.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-36.0, ry_deg=-14.0)
    pose_world(arm_obj, "Forearm_R", rx_deg=-46.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-36.0, ry_deg=14.0)
    pose_world(arm_obj, "Forearm_L", rx_deg=-48.0)
    pose_world(arm_obj, "Leg_L", rx_deg=-26.0)
    pose_world(arm_obj, "Shin_L", rx_deg=44.0)
    pose_world(arm_obj, "Leg_R", rx_deg=-18.0)
    pose_world(arm_obj, "Shin_R", rx_deg=38.0)
    pose_world(arm_obj, "Wing_L", ry_deg=24.0, rz_deg=-26.0)
    pose_world(arm_obj, "Wing_R", ry_deg=-24.0, rz_deg=26.0)
    key_all_bones(arm_obj, 6)

    # Explosive burst open + pulsing roar beats across frames 11..23!
    for f, shake, wing_lift, dz in [
        (11, -3.0, -40.0, 0.09),
        (14, 5.0, -34.0, 0.06),
        (17, -5.0, -42.0, 0.08),
        (20, 4.0, -35.0, 0.05),
        (23, -2.0, -38.0, 0.07),
    ]:
        reset_pose(arm_obj)
        pose_world(arm_obj, "Hips", rx_deg=-12.0, loc=(0.0, 0.05, dz))
        pose_world(arm_obj, "Spine", rx_deg=-22.0, ry_deg=shake * 0.6, rz_deg=shake)
        pose_world(arm_obj, "Head", rx_deg=-24.0, rz_deg=-shake * 1.2)
        pose_world(arm_obj, "Arm_R", rx_deg=-68.0, ry_deg=48.0, rz_deg=-28.0)
        pose_world(arm_obj, "Forearm_R", rx_deg=24.0)
        pose_world(arm_obj, "Arm_L", rx_deg=-68.0, ry_deg=-48.0, rz_deg=28.0)
        pose_world(arm_obj, "Forearm_L", rx_deg=-28.0)
        pose_world(arm_obj, "Shin_L", rx_deg=14.0)
        pose_world(arm_obj, "Shin_R", rx_deg=14.0)
        pose_world(arm_obj, "Wing_L", rx_deg=34.0, ry_deg=wing_lift, rz_deg=20.0, scale=(1.10, 1.10, 1.10))
        pose_world(arm_obj, "Wing_R", rx_deg=34.0, ry_deg=-wing_lift, rz_deg=-20.0, scale=(1.10, 1.10, 1.10))
        key_all_bones(arm_obj, f)

    reset_pose(arm_obj)
    pose_world(arm_obj, "Hips", rx_deg=-4.0, loc=(0.0, 0.0, -0.02))
    pose_world(arm_obj, "Wing_L", ry_deg=-14.0)
    pose_world(arm_obj, "Wing_R", ry_deg=14.0)
    key_all_bones(arm_obj, 27)

    reset_pose(arm_obj)
    key_all_bones(arm_obj, 32)
    push_action_to_nla(arm_obj, act_r, "Attack_Roar", 1, 32)

    anim_hit(arm_obj, 10, wings=True)
    anim_death_collapse(arm_obj, 40, heavy=True, wings=True, hips_z=1.30)
    return arm_obj, mesh_obj


def process_chest_epic(filepath):
    meshes = import_and_prepare_meshes(filepath)
    base_obj = [m for m in meshes if "lid" not in m.name.lower()][0]
    lid_obj = [m for m in meshes if "lid" in m.name.lower()][0]
    tag_int_attribute(base_obj, "lid_mask", lambda co: 0)
    tag_int_attribute(lid_obj, "lid_mask", lambda co: 1)

    # Rear hinge Y of the lid after -Y flip (hinge is max_y of ChestLid)
    lid_max_y = max(v.co.y for v in lid_obj.data.vertices)
    lid_min_y = min(v.co.y for v in lid_obj.data.vertices)
    lid_min_z = min(v.co.z for v in lid_obj.data.vertices)

    mesh_obj = join_meshes(meshes, "ChestEpic_Mesh")

    # Simple prop armature (no humanoid bones) with Lid at the rear hinge!
    # With Lid pointing -Y and roll_target=+Z, +rotation_euler.x rotates front edge (-Y) UP (+Z) & BACK!
    arm_obj = create_armature("Armature", [
        {"name": "Root", "head": (0.0, 0.0, 0.0),               "tail": (0.0, 0.0, 0.35),              "parent": None,   "roll_target": (0.0, -1.0, 0.0)},
        {"name": "Lid",  "head": (0.0, lid_max_y - 0.02, lid_min_z), "tail": (0.0, lid_min_y, lid_min_z), "parent": "Root", "roll_target": (0.0, 0.0, 1.0)},
    ])

    base_verts = [i for i, item in enumerate(mesh_obj.data.attributes["lid_mask"].data) if item.value == 0]
    lid_verts = [i for i, item in enumerate(mesh_obj.data.attributes["lid_mask"].data) if item.value == 1]
    set_vertex_exclusive_weight(mesh_obj, base_verts, "Root", 1.0)
    set_vertex_exclusive_weight(mesh_obj, lid_verts, "Lid", 1.0)
    mesh_obj.parent = arm_obj
    mod = mesh_obj.modifiers.new("Armature", 'ARMATURE')
    mod.object = arm_obj

    # Closed (1-2)
    act_c = begin_action(arm_obj, "Closed")
    key_all_bones(arm_obj, 1)
    key_all_bones(arm_obj, 2)
    push_action_to_nla(arm_obj, act_c, "Closed", 1, 2)

    # Open (1-20): squash anticipation lock-pop -> springy hinge swing up to ~108 deg -> damped bounce settle to 100 deg!
    act_o = begin_action(arm_obj, "Open")
    pb_lid = arm_obj.pose.bones["Lid"]
    pb_lid.rotation_mode = 'XYZ'
    for f, deg, r_dz, r_sc in [
        (1,  0.0,   0.0,   (1.0, 1.0, 1.0)),
        (3, -3.0,  -0.02,  (1.06, 1.06, 0.88)),
        (7, 54.0,   0.05,  (0.95, 0.95, 1.08)),
        (11, 110.0, 0.02,  (1.04, 1.04, 0.94)),
        (14, 91.0, -0.01,  (1.02, 1.02, 0.96)),
        (17, 103.0, 0.0,   (0.99, 0.99, 1.02)),
        (20, 100.0, 0.0,   (1.0, 1.0, 1.0)),
    ]:
        reset_pose(arm_obj)
        pose_world(arm_obj, "Root", loc=(0.0, 0.0, r_dz), scale=r_sc)
        pb_lid.rotation_euler = (math.radians(deg), 0.0, 0.0)
        key_all_bones(arm_obj, f)
    push_action_to_nla(arm_obj, act_o, "Open", 1, 20)

    return arm_obj, mesh_obj


def process_blood_shrine(filepath):
    meshes = import_and_prepare_meshes(filepath)
    mesh_obj = join_meshes(meshes, "BloodShrine_Mesh")
    blood_verts = tag_material_group(mesh_obj, ["BloodPool"])
    stone_verts = set(range(len(mesh_obj.data.vertices))) - blood_verts

    arm_obj = create_armature("Armature", [
        {"name": "Root",         "head": (0.0, 0.0, 0.0),  "tail": (0.0, 0.0, 0.80), "parent": None},
        {"name": "Blood_Liquid", "head": (0.0, 0.0, 1.42), "tail": (0.0, 0.0, 1.56), "parent": "Root"},
    ])
    set_vertex_exclusive_weight(mesh_obj, stone_verts, "Root", 1.0)
    set_vertex_exclusive_weight(mesh_obj, blood_verts, "Blood_Liquid", 1.0)
    mesh_obj.parent = arm_obj
    mod = mesh_obj.modifiers.new("Armature", 'ARMATURE')
    mod.object = arm_obj

    # Idle (1-40 loop): smooth vertical float & rhythmic chalice liquid pulse inside rim (no X/Y clip)
    act_i = begin_action(arm_obj, "Idle")
    span_i = 39
    for f in list(range(1, 40, 2)) + [40]:
        t = 2.0 * math.pi * (f - 1) / span_i
        p = 0.5 - 0.5 * math.cos(t)
        reset_pose(arm_obj)
        pose_world(
            arm_obj, "Blood_Liquid",
            loc=(0.0, 0.0, p * 0.045),
            scale=(1.0, 1.0, 1.0 + p * 0.14),
        )
        key_all_bones(arm_obj, f)
    push_action_to_nla(arm_obj, act_i, "Idle", 1, 40)

    # Activate (1-20): altar vibration & mystical vertical blood surge out the top rim (no outer clipping)
    act_a = begin_action(arm_obj, "Activate")
    key_all_bones(arm_obj, 1)
    for f, rx, ry, dz, liq_dz, liq_sz in [
        (3,  2.5, -2.0,  0.025, 0.02, 1.06),
        (6, -3.0,  2.8,  0.065, 0.05, 1.14),
        (9,  2.6, -2.6,  0.085, 0.07, 1.20),
        (12,-2.0,  2.0,  0.060, 0.05, 1.12),
        (15, 1.2, -1.0,  0.030, 0.02, 1.05),
    ]:
        reset_pose(arm_obj)
        pose_world(arm_obj, "Root", rx_deg=rx, ry_deg=ry, loc=(0.0, 0.0, dz))
        pose_world(arm_obj, "Blood_Liquid", loc=(0.0, 0.0, liq_dz), scale=(1.0, 1.0, liq_sz))
        key_all_bones(arm_obj, f)
    reset_pose(arm_obj)
    key_all_bones(arm_obj, 20)
    push_action_to_nla(arm_obj, act_a, "Activate", 1, 20)

    return arm_obj, mesh_obj


# =============================================================================
# Dispatcher & GLB Export
# =============================================================================

PROCESSORS = {
    "enemy_archer": process_enemy_archer,
    "enemy_necromancer": process_enemy_necromancer,
    "enemy_brute": process_enemy_brute,
    "enemy_wraith": process_enemy_wraith,
    "boss_warden": process_boss_warden,
    "boss_dreadlord": process_boss_dreadlord,
    "chest_epic": process_chest_epic,
    "blood_shrine": process_blood_shrine,
}


def export_animated_glb(arm_obj, mesh_obj, out_path):
    bpy.ops.object.select_all(action='DESELECT')
    arm_obj.select_set(True)
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_animations=True,
        export_nla_strips=True,
        export_skins=True,
        export_anim_slide_to_zero=True,
        export_apply=False,
    )


def main():
    print("=== animate_expansion.py START ===")
    exported = []
    for name, src_path, out_subdir in ASSETS:
        if not os.path.exists(src_path):
            print(f"[SKIP] Missing source GLB: {src_path}")
            continue
        arm_obj, mesh_obj = PROCESSORS[name](src_path)
        out_path = os.path.join(PROJECT_ROOT, "assets", "models", out_subdir, f"{name}_anim.glb")
        export_animated_glb(arm_obj, mesh_obj, out_path)
        tracks = [t.name for t in arm_obj.animation_data.nla_tracks]
        print(f"[OK] {name}_anim.glb | bones={len(arm_obj.data.bones)} | nla_tracks={tracks}")
        exported.append(out_path)
    print(f"=== animate_expansion.py COMPLETE ({len(exported)}/8 exported) ===")


if __name__ == "__main__":
    main()
