"""
build_campaign_assets.py — Procedural Retro PS1 Low-Poly 3D Asset Builder & Rigger for Dreadvault Campaign.

Builds 16 campaign assets faithful to the reference art in imagenes/campana/models/:
- NPC + Shop: npc_merchant_anim.glb (rigged Idle/Wave/Trade), merchant_stall.glb, safe_campfire.glb
- 4 New Swords (grip at origin, blade +Z): sword_greatsword_ash.glb, sword_spectral_saber.glb,
  sword_crimson_vampire.glb, sword_runic_storm.glb
- Destructibles & Chests: prop_barrel.glb, prop_urn.glb, chest_gold_anim.glb (rigged Closed/Open)
- 4 Floor Drops: drop_coin_pouch.glb, drop_loot_relic.glb, drop_blood_flask.glb, drop_boss_core.glb
- Multi-Room Modular: corridor_segment.glb, locked_gate_arch.glb (ArchFrame + Portcullis)

Also saves a combined preview blend at blender/scenes/dreadvault_campaign_assets.blend.
"""

import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

from animate_expansion import (
    FPS,
    PROJECT_ROOT,
    begin_action,
    bind_with_auto_or_envelope,
    clear_scene,
    create_armature,
    export_animated_glb,
    guard_humanoid_weights,
    key_all_bones,
    pose_world,
    push_action_to_nla,
    repair_zero_weights_and_normalize,
    reset_pose,
    set_vertex_exclusive_weight,
    tag_int_attribute,
)
from generate_biped_animations import (
    BONE_MAP,
    apply_bezier_curves,
    build_bone_lookup,
    generate_all_for_armature,
)


# =============================================================================
# Retro PS1 Pixel-Art Material Factory & BMesh Helpers
# =============================================================================

_MAT_CACHE = {}


def reset_caches():
    _MAT_CACHE.clear()


def make_ps1_material(
    name,
    base_rgb,
    var_rgb=0.07,
    size=24,
    pattern="noise",
    accent_rgb=None,
    roughness=0.88,
    metallic=0.05,
    emission_rgb=None,
    emission_strength=0.0,
    seed=42,
):
    if name in _MAT_CACHE and bpy.data.materials.get(name):
        return _MAT_CACHE[name]

    img = bpy.data.images.new(f"ps1_{name}", width=size, height=size, alpha=False)
    rng = random.Random(seed)
    pixels = []
    for y in range(size):
        for x in range(size):
            n = (rng.random() - 0.5) * 2.0 * var_rgb
            r, g, b = base_rgb
            if pattern == "planks":
                seam = (x % 6 == 0) or (y == 0 or y == size - 1)
                n += -0.10 if seam else ((x // 6) % 2 - 0.5) * 0.04
            elif pattern == "bricks":
                row = y // 6
                off = 4 if (row % 2) else 0
                mortar = (y % 6 == 0) or ((x + off) % 8 == 0)
                n += -0.14 if mortar else 0.02
            elif pattern == "weave":
                n += 0.04 if ((x + y) % 2 == 0) else -0.04
            elif pattern == "rivets":
                if y in (size // 2 - 1, size // 2) and (x % 6 == 2):
                    n += 0.14
            elif pattern == "stripe" and accent_rgb is not None:
                if abs(x - size // 2) <= max(1, size // 8):
                    r, g, b = accent_rgb
            elif pattern == "crystal":
                edge = min(x, size - 1 - x, y, size - 1 - y)
                n += (0.12 if edge <= 2 else -0.04)

            pixels.extend([
                max(0.0, min(1.0, r + n)),
                max(0.0, min(1.0, g + n)),
                max(0.0, min(1.0, b + n)),
                1.0,
            ])
    img.pixels.foreach_set(pixels)
    img.pack()

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = 'Closest'

    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if emission_rgb is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission_rgb, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    _MAT_CACHE[name] = mat
    return mat


class PS1Builder:
    """Clean declarative BMesh builder supporting multi-material primitives and automatic box UVs."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.materials = []
        self._mat_to_idx = {}

    def mat_idx(self, mat):
        if mat.name not in self._mat_to_idx:
            self._mat_to_idx[mat.name] = len(self.materials)
            self.materials.append(mat)
        return self._mat_to_idx[mat.name]

    def _tag_faces(self, faces, mat):
        idx = self.mat_idx(mat)
        for f in faces:
            f.material_index = idx
            f.smooth = False

    def add_box(self, center, size, mat, rot_deg=(0.0, 0.0, 0.0), taper_top=(1.0, 1.0)):
        sx, sy, sz = size
        ret = bmesh.ops.create_cube(self.bm, size=1.0)
        verts = ret["verts"]
        for v in verts:
            tx = taper_top[0] if v.co.z > 0 else 1.0
            ty = taper_top[1] if v.co.z > 0 else 1.0
            v.co = Vector((v.co.x * sx * tx, v.co.y * sy * ty, v.co.z * sz))
        if any(abs(a) > 1e-4 for a in rot_deg):
            rmat = Euler([math.radians(a) for a in rot_deg], 'XYZ').to_matrix()
            bmesh.ops.rotate(self.bm, verts=verts, cent=(0.0, 0.0, 0.0), matrix=rmat)
        bmesh.ops.translate(self.bm, verts=verts, vec=Vector(center))
        faces = list({f for v in verts for f in v.link_faces})
        self._tag_faces(faces, mat)
        return verts

    def add_cone_frustum(self, base_center, height, r_bot, r_top, segs, mat, rot_deg=(0.0, 0.0, 0.0), cap_ends=True):
        ret = bmesh.ops.create_cone(
            self.bm,
            cap_ends=cap_ends,
            cap_tris=False,
            segments=segs,
            radius1=r_bot,
            radius2=max(0.001, r_top),
            depth=height,
        )
        verts = ret["verts"]
        bmesh.ops.translate(self.bm, verts=verts, vec=Vector((0.0, 0.0, height * 0.5)))
        if any(abs(a) > 1e-4 for a in rot_deg):
            rmat = Euler([math.radians(a) for a in rot_deg], 'XYZ').to_matrix()
            bmesh.ops.rotate(self.bm, verts=verts, cent=(0.0, 0.0, 0.0), matrix=rmat)
        bmesh.ops.translate(self.bm, verts=verts, vec=Vector(base_center))
        faces = list({f for v in verts for f in v.link_faces})
        self._tag_faces(faces, mat)
        return verts

    def add_profile_lathe(self, center, rings_zr, segs, mat, rot_deg=(0.0, 0.0, 0.0)):
        """Build a closed octagonal lathe solid from [(z, rx, ry), ...]."""
        ring_verts = []
        created = []
        for z, rx, ry in rings_zr:
            rv = []
            for i in range(segs):
                ang = (2.0 * math.pi * i) / segs + (math.pi / segs)
                v = self.bm.verts.new((math.cos(ang) * rx, math.sin(ang) * ry, z))
                rv.append(v)
                created.append(v)
            ring_verts.append(rv)
        faces = []
        for r_i in range(len(ring_verts) - 1):
            a, b = ring_verts[r_i], ring_verts[r_i + 1]
            for i in range(segs):
                ni = (i + 1) % segs
                faces.append(self.bm.faces.new((a[i], a[ni], b[ni], b[i])))
        if len(ring_verts[0]) >= 3:
            faces.append(self.bm.faces.new(list(reversed(ring_verts[0]))))
        if len(ring_verts[-1]) >= 3:
            faces.append(self.bm.faces.new(ring_verts[-1]))
        if any(abs(a) > 1e-4 for a in rot_deg):
            rmat = Euler([math.radians(a) for a in rot_deg], 'XYZ').to_matrix()
            bmesh.ops.rotate(self.bm, verts=created, cent=(0.0, 0.0, 0.0), matrix=rmat)
        bmesh.ops.translate(self.bm, verts=created, vec=Vector(center))
        self._tag_faces(faces, mat)
        return created

    def add_diamond_prism(self, center, rx, ry, h_bot, h_top, mat, rot_deg=(0.0, 0.0, 0.0)):
        """Build a crisp 4-sided bipyramid crystal/blade section."""
        c0 = self.bm.verts.new((0.0, 0.0, -h_bot))
        ring = [
            self.bm.verts.new((rx, 0.0, 0.0)),
            self.bm.verts.new((0.0, ry, 0.0)),
            self.bm.verts.new((-rx, 0.0, 0.0)),
            self.bm.verts.new((0.0, -ry, 0.0)),
        ]
        c1 = self.bm.verts.new((0.0, 0.0, h_top))
        verts = [c0, *ring, c1]
        faces = []
        for i in range(4):
            ni = (i + 1) % 4
            faces.append(self.bm.faces.new((c0, ring[ni], ring[i])))
            faces.append(self.bm.faces.new((ring[i], ring[ni], c1)))
        if any(abs(a) > 1e-4 for a in rot_deg):
            rmat = Euler([math.radians(a) for a in rot_deg], 'XYZ').to_matrix()
            bmesh.ops.rotate(self.bm, verts=verts, cent=(0.0, 0.0, 0.0), matrix=rmat)
        bmesh.ops.translate(self.bm, verts=verts, vec=Vector(center))
        self._tag_faces(faces, mat)
        return verts

    def to_object(self, uv_scale=0.65):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        uv_layer = self.bm.loops.layers.uv.verify()
        for f in self.bm.faces:
            n = f.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for loop in f.loops:
                co = loop.vert.co
                if az >= ax and az >= ay:
                    u, v = co.x * uv_scale, co.y * uv_scale
                elif ax >= ay:
                    u, v = co.y * uv_scale, co.z * uv_scale
                else:
                    u, v = co.x * uv_scale, co.z * uv_scale
                loop[uv_layer].uv = (u + 0.5, v + 0.5)

        mesh = bpy.data.meshes.new(self.name + "_Mesh")
        self.bm.to_mesh(mesh)
        self.bm.free()
        for m in self.materials:
            mesh.materials.append(m)
        for p in mesh.polygons:
            p.use_smooth = False
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        return obj


def export_static_glb(objs, out_path):
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_animations=False,
    )


# =============================================================================
# 1. NPC Merchant (Rigged: Idle, Wave, Trade) + Stall + Campfire
# =============================================================================

def build_npc_merchant():
    clear_scene()
    reset_caches()

    m_burgundy = make_ps1_material("MerchBurgundy", (0.29, 0.12, 0.14), 0.06, 24, "weave", seed=11)
    m_brown = make_ps1_material("MerchBrown", (0.24, 0.16, 0.11), 0.06, 24, "weave", seed=12)
    m_tan = make_ps1_material("MerchTan", (0.45, 0.34, 0.23), 0.05, 24, "weave", seed=13)
    m_brass = make_ps1_material("MerchBrass", (0.64, 0.49, 0.21), 0.06, 24, "noise", metallic=0.55, roughness=0.45, seed=14)
    m_leather = make_ps1_material("MerchLeather", (0.34, 0.21, 0.12), 0.06, 24, "noise", seed=15)
    m_scroll = make_ps1_material("MerchScroll", (0.76, 0.69, 0.56), 0.04, 16, "noise", seed=16)
    m_pot = make_ps1_material("MerchPot", (0.55, 0.31, 0.18), 0.06, 16, "noise", seed=17)
    m_iron = make_ps1_material("MerchIron", (0.22, 0.21, 0.23), 0.06, 24, "noise", metallic=0.65, roughness=0.55, seed=18)
    m_amber = make_ps1_material("MerchAmberGlow", (1.0, 0.72, 0.20), 0.03, 16, "crystal", roughness=0.35, emission_rgb=(1.0, 0.66, 0.16), emission_strength=2.6, seed=19)

    # Split build into body + pack + lantern so vertex masks bind 100% cleanly!
    b_body = PS1Builder("MerchBody")
    # Boots & legs (X=+/-0.13)
    for sx in (-1.0, 1.0):
        b_body.add_box((0.13 * sx, -0.02, 0.10), (0.14, 0.22, 0.20), m_brown)
        b_body.add_box((0.13 * sx, 0.00, 0.46), (0.13, 0.14, 0.56), m_iron)
    # Long burgundy split coat skirt + tan inner vest + belt
    b_body.add_box((0.0, 0.04, 0.68), (0.46, 0.34, 0.64), m_burgundy, taper_top=(0.82, 0.85))
    b_body.add_box((0.0, -0.14, 0.72), (0.22, 0.06, 0.62), m_tan)
    b_body.add_box((0.0, 0.00, 0.90), (0.44, 0.32, 0.08), m_leather)
    b_body.add_box((0.0, -0.17, 0.90), (0.09, 0.04, 0.09), m_brass)
    # Torso & fitted brown shoulder mantle (not oversized so arms swing cleanly)
    b_body.add_box((0.0, 0.01, 1.16), (0.40, 0.28, 0.44), m_burgundy, taper_top=(1.04, 0.95))
    b_body.add_cone_frustum((0.0, 0.01, 1.24), 0.17, 0.30, 0.18, 8, m_brown, rot_deg=(0, 0, 22.5))
    # Backpack straps over chest
    for sx in (-1.0, 1.0):
        b_body.add_box((0.14 * sx, -0.13, 1.18), (0.06, 0.05, 0.42), m_leather)
    # Arms angled out cleanly in A-pose (L: +X, R: -X, strictly |X| >= 0.24)
    for sx in (-1.0, 1.0):
        b_body.add_box((0.30 * sx, -0.02, 1.24), (0.14, 0.14, 0.25), m_burgundy, rot_deg=(0, -30.0 * sx, 0))
        b_body.add_box((0.41 * sx, -0.06, 1.04), (0.13, 0.13, 0.26), m_burgundy, rot_deg=(-12.0, -24.0 * sx, 0))
        b_body.add_box((0.45 * sx, -0.09, 0.93), (0.14, 0.14, 0.07), m_brown, rot_deg=(-12.0, -24.0 * sx, 0))
        b_body.add_box((0.47 * sx, -0.11, 0.85), (0.09, 0.09, 0.11), m_tan, rot_deg=(-12.0, -24.0 * sx, 0))
    # Head: compact cowl hood pushed back slightly so brass mask & amber eyes pop clearly!
    b_body.add_cone_frustum((0.0, 0.05, 1.43), 0.32, 0.16, 0.05, 7, m_brown, rot_deg=(-14.0, 0, 0))
    b_body.add_box((0.0, -0.07, 1.54), (0.18, 0.15, 0.22), m_brass, taper_top=(1.08, 0.92))
    b_body.add_box((0.0, -0.15, 1.50), (0.06, 0.06, 0.10), m_brass, rot_deg=(18.0, 0, 0))
    for sx in (-1.0, 1.0):
        b_body.add_box((0.05 * sx, -0.15, 1.57), (0.048, 0.035, 0.048), m_amber)
    body_obj = b_body.to_object(1.4)

    # Backpack + scroll + pot
    b_pack = PS1Builder("MerchPack")
    b_pack.add_box((0.0, 0.27, 1.24), (0.38, 0.24, 0.44), m_leather)
    b_pack.add_box((0.0, 0.28, 1.47), (0.40, 0.26, 0.07), m_brown)
    b_pack.add_cone_frustum((-0.24, 0.28, 1.55), 0.48, 0.075, 0.075, 8, m_scroll, rot_deg=(0, 90, 0))
    b_pack.add_profile_lathe((0.04, 0.26, 1.50), [(0.0, 0.06, 0.06), (0.06, 0.11, 0.11), (0.13, 0.11, 0.11), (0.17, 0.05, 0.05), (0.21, 0.07, 0.07)], 8, m_pot)
    pack_obj = b_pack.to_object(1.4)

    # Lantern on left hip (+X)
    b_lan = PS1Builder("MerchLantern")
    b_lan.add_box((0.25, -0.08, 0.87), (0.04, 0.04, 0.10), m_iron)
    b_lan.add_cone_frustum((0.25, -0.08, 0.68), 0.16, 0.065, 0.08, 6, m_amber)
    b_lan.add_box((0.25, -0.08, 0.84), (0.15, 0.15, 0.04), m_iron)
    b_lan.add_box((0.25, -0.08, 0.67), (0.14, 0.14, 0.03), m_iron)
    lan_obj = b_lan.to_object(1.8)

    tag_int_attribute(body_obj, "part_mask", lambda co: 0)
    tag_int_attribute(pack_obj, "part_mask", lambda co: 1)
    tag_int_attribute(lan_obj, "part_mask", lambda co: 2)

    bpy.ops.object.select_all(action='DESELECT')
    for m in (body_obj, pack_obj, lan_obj):
        m.select_set(True)
    bpy.context.view_layer.objects.active = body_obj
    bpy.ops.object.join()
    mesh_obj = bpy.context.active_object
    mesh_obj.name = "Merchant_Mesh"

    arm_obj = create_armature("Armature", [
        {"name": "Root",    "head": (0.0, 0.0, 0.0),     "tail": (0.0, 0.0, 0.30),    "parent": None, "deform": False},
        {"name": "Hips",    "head": (0.0, 0.0, 0.86),    "tail": (0.0, 0.0, 1.02),    "parent": "Root"},
        {"name": "Spine",   "head": (0.0, 0.0, 1.02),    "tail": (0.0, 0.0, 1.40),    "parent": "Hips"},
        {"name": "Head",    "head": (0.0, -0.02, 1.42),  "tail": (0.0, -0.04, 1.72),  "parent": "Spine"},
        {"name": "Arm_L",   "head": (0.24, -0.01, 1.28), "tail": (0.45, -0.11, 0.85), "parent": "Spine"},
        {"name": "Arm_R",   "head": (-0.24, -0.01, 1.28),"tail": (-0.45, -0.11, 0.85),"parent": "Spine"},
        {"name": "Pack",    "head": (0.0, 0.16, 1.24),   "tail": (0.0, 0.36, 1.44),   "parent": "Spine"},
        {"name": "Lantern", "head": (0.25, -0.08, 0.88), "tail": (0.25, -0.08, 0.64), "parent": "Hips"},
        {"name": "Leg_L",   "head": (0.13, 0.0, 0.84),   "tail": (0.13, 0.0, 0.05),   "parent": "Hips"},
        {"name": "Leg_R",   "head": (-0.13, 0.0, 0.84),  "tail": (-0.13, 0.0, 0.05),  "parent": "Hips"},
    ])
    bind_with_auto_or_envelope(mesh_obj, arm_obj, use_auto=False)

    # Deterministic anatomical box segmentation so hood/shawl/skirt never stretch with arms!
    head_v, spine_v, hips_v, arm_l_v, arm_r_v, leg_l_v, leg_r_v, pack_v, lan_v = [], [], [], [], [], [], [], [], []
    mask_data = mesh_obj.data.attributes["part_mask"].data
    for idx, v in enumerate(mesh_obj.data.vertices):
        m = mask_data[idx].value
        if m == 1:
            pack_v.append(idx)
        elif m == 2:
            lan_v.append(idx)
        elif v.co.z >= 1.38:
            head_v.append(idx)
        elif v.co.z >= 0.72 and v.co.x >= 0.225:
            arm_l_v.append(idx)
        elif v.co.z >= 0.72 and v.co.x <= -0.225:
            arm_r_v.append(idx)
        elif v.co.z >= 0.94:
            spine_v.append(idx)
        elif v.co.z >= 0.56:
            hips_v.append(idx)
        elif v.co.x >= 0.0:
            leg_l_v.append(idx)
        else:
            leg_r_v.append(idx)

    for vlist, bname in [
        (head_v, "Head"), (spine_v, "Spine"), (hips_v, "Hips"),
        (arm_l_v, "Arm_L"), (arm_r_v, "Arm_R"),
        (leg_l_v, "Leg_L"), (leg_r_v, "Leg_R"),
        (pack_v, "Pack"), (lan_v, "Lantern"),
    ]:
        set_vertex_exclusive_weight(mesh_obj, vlist, bname, 1.0)
    repair_zero_weights_and_normalize(mesh_obj, arm_obj, exclude_bones=["Root"])

    # Idle (1-48 loop): friendly breathing + curious head tilt + pack/lantern gentle sway
    act_i = begin_action(arm_obj, "Idle")
    for f in range(1, 49, 4):
        t = 2.0 * math.pi * (f - 1) / 48.0
        reset_pose(arm_obj)
        pose_world(arm_obj, "Hips", loc=(0.0, 0.0, math.sin(t) * 0.02))
        pose_world(arm_obj, "Spine", rx_deg=3.0 + math.sin(t) * 3.0, ry_deg=math.sin(t * 0.5) * 3.0)
        pose_world(arm_obj, "Head", rx_deg=math.sin(t) * 4.0, rz_deg=math.sin(t * 0.5) * 14.0)
        pose_world(arm_obj, "Arm_L", rx_deg=-6.0 + math.sin(t) * 4.0, ry_deg=-6.0)
        pose_world(arm_obj, "Arm_R", rx_deg=-8.0 - math.sin(t) * 4.0, ry_deg=6.0)
        pose_world(arm_obj, "Pack", rx_deg=math.cos(t) * 3.0)
        pose_world(arm_obj, "Lantern", ry_deg=math.sin(t) * 8.0, rx_deg=math.cos(t) * 5.0)
        key_all_bones(arm_obj, f)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Spine", rx_deg=3.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-6.0, ry_deg=-6.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-8.0, ry_deg=6.0)
    key_all_bones(arm_obj, 48)
    apply_bezier_curves(act_i, arm_obj, cyclic=True)
    push_action_to_nla(arm_obj, act_i, "Idle", 1, 48)

    # Wave (1-28): friendly beckoning wave with right hand + head nod
    act_w = begin_action(arm_obj, "Wave")
    key_all_bones(arm_obj, 1)
    for f, r_rx, r_ry, h_rx in [
        (7,  -95.0, 18.0, -8.0),
        (13, -112.0, -10.0, -4.0),
        (19, -95.0, 22.0, -8.0),
        (24, -105.0, 6.0, -4.0),
    ]:
        reset_pose(arm_obj)
        pose_world(arm_obj, "Spine", rx_deg=6.0, rz_deg=10.0)
        pose_world(arm_obj, "Head", rx_deg=h_rx, rz_deg=-10.0)
        pose_world(arm_obj, "Arm_R", rx_deg=r_rx, ry_deg=r_ry, rz_deg=-16.0)
        pose_world(arm_obj, "Arm_L", rx_deg=-12.0, ry_deg=-10.0)
        pose_world(arm_obj, "Pack", rx_deg=6.0)
        pose_world(arm_obj, "Lantern", ry_deg=10.0)
        key_all_bones(arm_obj, f)
    reset_pose(arm_obj)
    key_all_bones(arm_obj, 28)
    apply_bezier_curves(act_w, arm_obj, cyclic=False)
    push_action_to_nla(arm_obj, act_w, "Wave", 1, 28)

    # Trade (1-24): leans forward presenting wares
    act_t = begin_action(arm_obj, "Trade")
    key_all_bones(arm_obj, 1)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Spine", rx_deg=14.0)
    pose_world(arm_obj, "Head", rx_deg=-6.0)
    pose_world(arm_obj, "Arm_L", rx_deg=-48.0, ry_deg=14.0, rz_deg=-18.0)
    pose_world(arm_obj, "Arm_R", rx_deg=-52.0, ry_deg=-14.0, rz_deg=18.0)
    key_all_bones(arm_obj, 10)
    reset_pose(arm_obj)
    key_all_bones(arm_obj, 24)
    apply_bezier_curves(act_t, arm_obj, cyclic=False)
    push_action_to_nla(arm_obj, act_t, "Trade", 1, 24)

    # Also attach Walk (30f), Run (18f), Sword_Attack (24f) so all characters share complete biped set
    generate_all_for_armature(arm_obj, BONE_MAP, push_nla=True)

    out_path = os.path.join(PROJECT_ROOT, "assets", "models", "characters", "npc_merchant_anim.glb")
    export_animated_glb(arm_obj, mesh_obj, out_path)
    print(f"[OK] npc_merchant_anim.glb | bones={len(arm_obj.data.bones)}")
    return out_path


def build_merchant_stall():
    clear_scene()
    reset_caches()

    m_oak = make_ps1_material("StallOak", (0.31, 0.22, 0.14), 0.07, 24, "planks", seed=21)
    m_cloth = make_ps1_material("StallCloth", (0.44, 0.12, 0.14), 0.05, 24, "weave", seed=22)
    m_brass = make_ps1_material("StallBrass", (0.68, 0.54, 0.22), 0.06, 24, "noise", metallic=0.65, roughness=0.40, seed=23)
    m_gold = make_ps1_material("StallGold", (0.86, 0.68, 0.20), 0.05, 16, "noise", metallic=0.75, roughness=0.35, seed=24)
    m_iron = make_ps1_material("StallIron", (0.24, 0.24, 0.26), 0.06, 24, "noise", metallic=0.70, roughness=0.50, seed=25)
    m_ember = make_ps1_material("StallEmber", (1.0, 0.36, 0.08), 0.08, 16, "noise", emission_rgb=(1.0, 0.34, 0.08), emission_strength=2.4, seed=26)

    b = PS1Builder("MerchantStall")
    # Oak Table (X=[-0.85, 0.85], Y=[-0.42, 0.42], top Z=0.84)
    b.add_box((0.0, 0.0, 0.79), (1.72, 0.86, 0.10), m_oak)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            b.add_box((0.72 * sx, 0.32 * sy, 0.38), (0.14, 0.14, 0.76), m_oak)
        b.add_box((0.72 * sx, 0.0, 0.22), (0.10, 0.64, 0.10), m_oak)
    b.add_box((0.0, 0.0, 0.22), (1.42, 0.12, 0.12), m_oak)

    # Red cloth runner draped over top
    b.add_box((0.0, 0.0, 0.845), (0.88, 0.90, 0.025), m_cloth)
    b.add_box((0.0, -0.44, 0.72), (0.88, 0.03, 0.24), m_cloth)
    b.add_box((0.0, 0.44, 0.72), (0.88, 0.03, 0.24), m_cloth)

    # Brass Balance Scale on left side (X=0.45)
    b.add_cone_frustum((0.46, -0.05, 0.85), 0.05, 0.14, 0.11, 8, m_brass)
    b.add_box((0.46, -0.05, 1.07), (0.04, 0.04, 0.42), m_brass)
    b.add_box((0.46, -0.05, 1.24), (0.44, 0.03, 0.03), m_brass)
    for sx in (-1.0, 1.0):
        b.add_box((0.46 + 0.19 * sx, -0.05, 1.13), (0.015, 0.015, 0.22), m_brass)
        b.add_cone_frustum((0.46 + 0.19 * sx, -0.05, 0.99), 0.04, 0.05, 0.09, 8, m_brass)

    # Open wooden coin box on right side (X=-0.38)
    b.add_box((-0.38, -0.08, 0.91), (0.34, 0.24, 0.12), m_oak)
    b.add_box((-0.38, 0.05, 1.02), (0.34, 0.04, 0.18), m_oak, rot_deg=(-25.0, 0, 0))
    for cx, cy in [(-0.44, -0.09), (-0.33, -0.06), (-0.39, -0.12)]:
        b.add_cone_frustum((cx, cy, 0.96), 0.035, 0.055, 0.055, 8, m_gold)

    # Blacksmith Anvil + Coal Bucket beside table (X=-1.18, Y=-0.16)
    b.add_cone_frustum((-1.15, -0.12, 0.0), 0.34, 0.24, 0.20, 8, m_oak)
    b.add_box((-1.15, -0.12, 0.37), (0.30, 0.26, 0.08), m_iron)
    b.add_box((-1.15, -0.12, 0.48), (0.20, 0.16, 0.16), m_iron)
    b.add_box((-1.15, -0.12, 0.62), (0.44, 0.22, 0.14), m_iron)
    b.add_box((-0.84, -0.12, 0.63), (0.22, 0.18, 0.11), m_iron, taper_top=(0.45, 0.45), rot_deg=(0, -90, 0))

    b.add_cone_frustum((-1.32, 0.26, 0.0), 0.36, 0.17, 0.21, 8, m_iron)
    b.add_cone_frustum((-1.32, 0.26, 0.31), 0.06, 0.18, 0.14, 8, m_ember)

    obj = b.to_object(1.0)
    out_path = os.path.join(PROJECT_ROOT, "assets", "models", "props", "merchant_stall.glb")
    export_static_glb([obj], out_path)
    print(f"[OK] merchant_stall.glb")
    return out_path


def build_safe_campfire():
    clear_scene()
    reset_caches()

    m_stone = make_ps1_material("CampStone", (0.38, 0.38, 0.35), 0.09, 24, "bricks", seed=31)
    m_log = make_ps1_material("CampLog", (0.14, 0.10, 0.08), 0.07, 16, "planks", seed=32)
    m_ember = make_ps1_material("CampEmber", (1.0, 0.32, 0.06), 0.10, 16, "noise", emission_rgb=(1.0, 0.32, 0.06), emission_strength=2.8, seed=33)
    m_steel = make_ps1_material("CampSteel", (0.48, 0.49, 0.52), 0.07, 16, "noise", metallic=0.65, roughness=0.45, seed=34)
    m_guard = make_ps1_material("CampGuard", (0.34, 0.22, 0.14), 0.06, 16, "noise", seed=35)

    b = PS1Builder("SafeCampfire")
    for i in range(10):
        ang = (2.0 * math.pi * i) / 10.0
        px = math.cos(ang) * 0.62
        py = math.sin(ang) * 0.62
        b.add_box((px, py, 0.11), (0.30, 0.24, 0.22), m_stone, rot_deg=(0, 0, math.degrees(ang) + 90), taper_top=(0.86, 0.86))

    b.add_cone_frustum((0.0, 0.0, 0.01), 0.06, 0.48, 0.38, 10, m_ember)
    for rz, tilt in [(15, 22), (135, 24), (255, 20)]:
        b.add_cone_frustum((0.0, 0.0, 0.06), 0.58, 0.065, 0.055, 6, m_log, rot_deg=(tilt, 0, rz))

    # Knight sword planted upright at side of fire
    sx, sy = -0.34, 0.34
    b.add_box((sx, sy, 0.36), (0.08, 0.03, 0.72), m_steel, rot_deg=(6.0, -8.0, 12.0))
    b.add_box((sx - 0.06, sy - 0.02, 0.71), (0.28, 0.06, 0.06), m_guard, rot_deg=(6.0, -8.0, 12.0))
    b.add_box((sx - 0.08, sy - 0.04, 0.82), (0.055, 0.05, 0.18), m_log, rot_deg=(6.0, -8.0, 12.0))
    b.add_box((sx - 0.09, sy - 0.05, 0.92), (0.08, 0.07, 0.06), m_guard, rot_deg=(6.0, -8.0, 12.0))

    obj = b.to_object(1.0)
    out_path = os.path.join(PROJECT_ROOT, "assets", "models", "props", "safe_campfire.glb")
    export_static_glb([obj], out_path)
    print(f"[OK] safe_campfire.glb")
    return out_path


# =============================================================================
# 2. Four New Swappable Swords (grip at (0, 0, 0), crossguard along X, blade +Z)
# =============================================================================

def build_swords():
    out_dir = os.path.join(PROJECT_ROOT, "assets", "models", "weapons")
    paths = []

    # --- 1) Mandoble de Ceniza (sword_greatsword_ash.glb) ---
    clear_scene()
    reset_caches()
    m_ash_blade = make_ps1_material("AshBlade", (0.22, 0.21, 0.23), 0.06, 24, "noise", metallic=0.65, roughness=0.45, seed=41)
    m_ash_lava = make_ps1_material("AshLava", (1.0, 0.34, 0.06), 0.08, 16, "noise", emission_rgb=(1.0, 0.34, 0.06), emission_strength=3.0, seed=42)
    m_ash_grip = make_ps1_material("AshGrip", (0.20, 0.14, 0.10), 0.06, 16, "planks", seed=43)
    m_ash_iron = make_ps1_material("AshIron", (0.30, 0.24, 0.21), 0.06, 16, "noise", metallic=0.60, roughness=0.55, seed=44)

    b = PS1Builder("SwordAshGreatsword")
    b.add_diamond_prism((0.0, 0.0, -0.14), 0.055, 0.05, 0.04, 0.04, m_ash_iron)  # Pommel
    b.add_cone_frustum((0.0, 0.0, -0.11), 0.24, 0.032, 0.034, 6, m_ash_grip)    # Grip centered ~0
    b.add_box((0.0, 0.0, 0.14), (0.38, 0.07, 0.07), m_ash_iron)                  # Wide guard
    b.add_box((-0.18, 0.0, 0.11), (0.07, 0.06, 0.07), m_ash_iron, rot_deg=(0, 28, 0))
    b.add_box((0.18, 0.0, 0.11), (0.07, 0.06, 0.07), m_ash_iron, rot_deg=(0, -28, 0))
    # Broad heavy blade with serrated ricasso teeth & glowing magma spine
    b.add_box((0.0, 0.0, 0.64), (0.22, 0.045, 0.94), m_ash_blade)
    b.add_diamond_prism((0.0, 0.0, 1.11), 0.11, 0.024, 0.01, 0.22, m_ash_blade)
    b.add_box((0.0, 0.0, 0.62), (0.048, 0.055, 0.84), m_ash_lava)
    for tz in (0.25, 0.34):
        for sx in (-1.0, 1.0):
            b.add_box((0.125 * sx, 0.0, tz), (0.06, 0.04, 0.05), m_ash_iron, rot_deg=(0, -20 * sx, 0))

    p1 = os.path.join(out_dir, "sword_greatsword_ash.glb")
    export_static_glb([b.to_object(1.4)], p1)
    paths.append(p1)
    print("[OK] sword_greatsword_ash.glb")

    # --- 2) Sable Espectral (sword_spectral_saber.glb) ---
    clear_scene()
    reset_caches()
    m_spec_steel = make_ps1_material("SpecSteel", (0.52, 0.66, 0.72), 0.05, 24, "crystal", metallic=0.65, roughness=0.32, seed=45)
    m_spec_glow = make_ps1_material("SpecGlow", (0.24, 0.92, 1.0), 0.04, 16, "crystal", emission_rgb=(0.24, 0.92, 1.0), emission_strength=2.5, seed=46)
    m_spec_hilt = make_ps1_material("SpecHilt", (0.26, 0.28, 0.31), 0.05, 16, "noise", metallic=0.70, roughness=0.45, seed=47)
    m_spec_grip = make_ps1_material("SpecGrip", (0.22, 0.16, 0.12), 0.06, 16, "planks", seed=48)

    b = PS1Builder("SwordSpectralSaber")
    b.add_box((0.0, 0.0, -0.10), (0.05, 0.045, 0.045), m_spec_hilt)
    b.add_cone_frustum((0.0, 0.0, -0.09), 0.20, 0.026, 0.028, 6, m_spec_grip)
    # Crescent knuckle D-guard
    b.add_box((0.02, 0.0, 0.11), (0.18, 0.05, 0.04), m_spec_hilt)
    b.add_box((0.11, 0.0, 0.01), (0.035, 0.04, 0.18), m_spec_hilt, rot_deg=(0, 8, 0))
    b.add_box((0.06, 0.0, -0.09), (0.10, 0.04, 0.035), m_spec_hilt, rot_deg=(0, -18, 0))
    # Segmented curved cyan-edged blade (smooth overlapping taper)
    for seg_z, seg_x, seg_h, seg_ang in [
        (0.28, 0.000, 0.34, 0.0),
        (0.55, -0.018, 0.30, 8.0),
        (0.80, -0.056, 0.26, 16.0),
    ]:
        b.add_box((seg_x, 0.0, seg_z), (0.075, 0.024, seg_h), m_spec_steel, rot_deg=(0, seg_ang, 0))
        b.add_box((seg_x - 0.024, 0.0, seg_z), (0.032, 0.028, seg_h * 0.96), m_spec_glow, rot_deg=(0, seg_ang, 0))
    b.add_diamond_prism((-0.095, 0.0, 0.96), 0.036, 0.014, 0.02, 0.14, m_spec_glow, rot_deg=(0, 22.0, 0))

    p2 = os.path.join(out_dir, "sword_spectral_saber.glb")
    export_static_glb([b.to_object(1.6)], p2)
    paths.append(p2)
    print("[OK] sword_spectral_saber.glb")

    # --- 3) Hoja Vampírica Carmesí (sword_crimson_vampire.glb) ---
    clear_scene()
    reset_caches()
    m_vamp_blade = make_ps1_material("VampBlade", (0.20, 0.19, 0.21), 0.05, 24, "noise", metallic=0.72, roughness=0.38, seed=49)
    m_vamp_ruby = make_ps1_material("VampRuby", (0.94, 0.10, 0.16), 0.04, 16, "crystal", emission_rgb=(0.94, 0.10, 0.16), emission_strength=2.6, seed=50)
    m_vamp_grip = make_ps1_material("VampGrip", (0.36, 0.08, 0.10), 0.05, 16, "weave", seed=51)

    b = PS1Builder("SwordCrimsonVampire")
    b.add_diamond_prism((0.0, 0.0, -0.12), 0.05, 0.045, 0.05, 0.05, m_vamp_blade)
    b.add_cone_frustum((0.0, 0.0, -0.09), 0.21, 0.028, 0.030, 6, m_vamp_grip)
    # Bat-wing crossguard + glowing ruby gem
    b.add_box((0.0, 0.0, 0.13), (0.14, 0.06, 0.06), m_vamp_blade)
    for sx in (-1.0, 1.0):
        b.add_box((0.14 * sx, 0.0, 0.14), (0.18, 0.045, 0.09), m_vamp_blade, taper_top=(0.75, 0.8), rot_deg=(0, 18.0 * sx, 0))
    b.add_diamond_prism((0.0, 0.0, 0.135), 0.045, 0.042, 0.05, 0.05, m_vamp_ruby)
    # Blade + blood core vein
    b.add_box((0.0, 0.0, 0.56), (0.15, 0.034, 0.82), m_vamp_blade)
    b.add_diamond_prism((0.0, 0.0, 0.97), 0.075, 0.018, 0.01, 0.19, m_vamp_blade)
    b.add_box((0.0, 0.0, 0.56), (0.042, 0.042, 0.72), m_vamp_ruby)

    p3 = os.path.join(out_dir, "sword_crimson_vampire.glb")
    export_static_glb([b.to_object(1.5)], p3)
    paths.append(p3)
    print("[OK] sword_crimson_vampire.glb")

    # --- 4) Espada Rúnica de Tormenta (sword_runic_storm.glb) ---
    clear_scene()
    reset_caches()
    m_storm_blade = make_ps1_material("StormBlade", (0.28, 0.34, 0.44), 0.05, 24, "noise", metallic=0.72, roughness=0.35, seed=52)
    m_storm_rune = make_ps1_material("StormRune", (0.48, 0.12, 0.92), 0.04, 16, "crystal", emission_rgb=(0.52, 0.12, 0.96), emission_strength=1.4, seed=53)
    m_storm_gold = make_ps1_material("StormGold", (0.68, 0.54, 0.20), 0.05, 16, "noise", metallic=0.70, roughness=0.40, seed=54)
    m_storm_grip = make_ps1_material("StormGrip", (0.16, 0.16, 0.20), 0.05, 16, "weave", seed=55)

    b = PS1Builder("SwordRunicStorm")
    b.add_diamond_prism((0.0, 0.0, -0.12), 0.052, 0.048, 0.05, 0.05, m_storm_gold)
    b.add_cone_frustum((0.0, 0.0, -0.09), 0.21, 0.030, 0.032, 6, m_storm_grip)
    # Angular tarnished gold guard
    b.add_box((0.0, 0.0, 0.13), (0.34, 0.06, 0.065), m_storm_gold)
    for sx in (-1.0, 1.0):
        b.add_box((0.16 * sx, 0.0, 0.105), (0.07, 0.055, 0.08), m_storm_gold, rot_deg=(0, 26.0 * sx, 0))
    # Wide blue-steel blade + 3 glowing purple runes
    b.add_box((0.0, 0.0, 0.58), (0.18, 0.038, 0.84), m_storm_blade)
    b.add_diamond_prism((0.0, 0.0, 1.00), 0.09, 0.020, 0.01, 0.18, m_storm_blade)
    for rz in (0.32, 0.54, 0.76):
        b.add_diamond_prism((0.0, 0.0, rz), 0.052, 0.034, 0.08, 0.08, m_storm_rune)

    p4 = os.path.join(out_dir, "sword_runic_storm.glb")
    export_static_glb([b.to_object(1.5)], p4)
    paths.append(p4)
    print("[OK] sword_runic_storm.glb")
    return paths


# =============================================================================
# 3. Destructibles, Gold Chest (Rigged), Floor Drops & Modular Multi-Room Pieces
# =============================================================================

def build_destructibles_and_chest():
    out_dir = os.path.join(PROJECT_ROOT, "assets", "models", "props")
    paths = []

    # --- Prop Barrel (prop_barrel.glb) ---
    clear_scene()
    reset_caches()
    m_wood = make_ps1_material("BarrelWood", (0.30, 0.22, 0.15), 0.07, 24, "planks", seed=61)
    m_band = make_ps1_material("BarrelIron", (0.28, 0.26, 0.25), 0.06, 24, "rivets", metallic=0.65, roughness=0.55, seed=62)
    b = PS1Builder("PropBarrel")
    b.add_profile_lathe((0, 0, 0), [(0.0, 0.34, 0.34), (0.28, 0.41, 0.41), (0.54, 0.43, 0.43), (0.80, 0.40, 0.40), (1.02, 0.34, 0.34)], 10, m_wood)
    b.add_cone_frustum((0, 0, 0.20), 0.10, 0.415, 0.425, 10, m_band)
    b.add_cone_frustum((0, 0, 0.76), 0.10, 0.425, 0.415, 10, m_band)
    p = os.path.join(out_dir, "prop_barrel.glb")
    export_static_glb([b.to_object(1.4)], p)
    paths.append(p)
    print("[OK] prop_barrel.glb")

    # --- Prop Urn (prop_urn.glb) ---
    clear_scene()
    reset_caches()
    m_urn = make_ps1_material("UrnStone", (0.43, 0.40, 0.36), 0.08, 24, "noise", seed=63)
    m_gold = make_ps1_material("UrnGold", (0.64, 0.49, 0.18), 0.05, 16, "noise", metallic=0.60, roughness=0.45, seed=64)
    b = PS1Builder("PropUrn")
    b.add_profile_lathe((0, 0, 0), [
        (0.0, 0.24, 0.24), (0.09, 0.18, 0.18), (0.34, 0.35, 0.35),
        (0.62, 0.39, 0.39), (0.80, 0.22, 0.22), (0.94, 0.22, 0.22),
        (1.02, 0.28, 0.28), (1.05, 0.22, 0.22),
    ], 8, m_urn)
    b.add_cone_frustum((0, 0, 0.48), 0.09, 0.395, 0.405, 8, m_gold)
    for sx in (-1.0, 1.0):
        b.add_box((0.38 * sx, 0.0, 0.72), (0.14, 0.09, 0.18), m_urn, rot_deg=(0, -25.0 * sx, 0))
    p = os.path.join(out_dir, "prop_urn.glb")
    export_static_glb([b.to_object(1.4)], p)
    paths.append(p)
    print("[OK] prop_urn.glb")

    # --- Chest Gold Rigged (chest_gold_anim.glb: Closed + Open) ---
    clear_scene()
    reset_caches()
    m_cwood = make_ps1_material("ChestGoldWood", (0.27, 0.19, 0.13), 0.06, 24, "planks", seed=65)
    m_bronze = make_ps1_material("ChestBronze", (0.58, 0.46, 0.22), 0.06, 24, "rivets", metallic=0.65, roughness=0.45, seed=66)
    m_coin = make_ps1_material("ChestCoins", (1.0, 0.80, 0.22), 0.06, 16, "noise", metallic=0.80, roughness=0.25, emission_rgb=(0.75, 0.55, 0.08), emission_strength=0.95, seed=67)

    # Base + interior coin mound
    b_base = PS1Builder("ChestBase")
    b_base.add_box((0.0, 0.0, 0.24), (1.02, 0.68, 0.48), m_cwood)
    for sx in (-0.36, 0.36):
        b_base.add_box((sx, 0.0, 0.24), (0.09, 0.71, 0.50), m_bronze)
    b_base.add_box((0.0, -0.355, 0.36), (0.16, 0.05, 0.16), m_bronze)
    for cx in (-0.28, -0.10, 0.08, 0.26):
        for cy in (-0.12, 0.10):
            b_base.add_cone_frustum((cx, cy, 0.47), 0.06, 0.09, 0.09, 8, m_coin)
    base_obj = b_base.to_object(1.4)

    # Lid mesh pivoted at rear hinge Z=0.48, Y=+0.34
    b_lid = PS1Builder("ChestLid")
    b_lid.add_box((0.0, 0.0, 0.57), (1.04, 0.70, 0.18), m_cwood, taper_top=(0.94, 0.84))
    b_lid.add_box((0.0, 0.0, 0.69), (1.02, 0.44, 0.09), m_cwood, taper_top=(0.94, 0.70))
    for sx in (-0.36, 0.36):
        b_lid.add_box((sx, 0.0, 0.61), (0.10, 0.73, 0.24), m_bronze, taper_top=(0.94, 0.82))
    b_lid.add_box((0.0, -0.35, 0.50), (0.14, 0.05, 0.11), m_bronze)
    lid_obj = b_lid.to_object(1.4)

    tag_int_attribute(base_obj, "lid_mask", lambda co: 0)
    tag_int_attribute(lid_obj, "lid_mask", lambda co: 1)

    bpy.ops.object.select_all(action='DESELECT')
    base_obj.select_set(True)
    lid_obj.select_set(True)
    bpy.context.view_layer.objects.active = base_obj
    bpy.ops.object.join()
    mesh_obj = bpy.context.active_object
    mesh_obj.name = "ChestGold_Mesh"

    arm_obj = create_armature("Armature", [
        {"name": "Root", "head": (0.0, 0.0, 0.0), "tail": (0.0, 0.0, 0.25), "parent": None, "deform": False},
        {"name": "Base", "head": (0.0, 0.0, 0.24), "tail": (0.0, 0.0, 0.46), "parent": "Root"},
        {"name": "Lid",  "head": (0.0, 0.34, 0.48), "tail": (0.0, -0.32, 0.58), "parent": "Base"},
    ])
    bind_with_auto_or_envelope(mesh_obj, arm_obj, use_auto=False)
    lid_verts = [i for i, it in enumerate(mesh_obj.data.attributes["lid_mask"].data) if it.value == 1]
    base_verts = [i for i, it in enumerate(mesh_obj.data.attributes["lid_mask"].data) if it.value == 0]
    set_vertex_exclusive_weight(mesh_obj, lid_verts, "Lid", 1.0)
    set_vertex_exclusive_weight(mesh_obj, base_verts, "Base", 1.0)
    repair_zero_weights_and_normalize(mesh_obj, arm_obj, exclude_bones=["Root"])

    act_c = begin_action(arm_obj, "Closed")
    reset_pose(arm_obj)
    key_all_bones(arm_obj, 1)
    key_all_bones(arm_obj, 2)
    push_action_to_nla(arm_obj, act_c, "Closed", 1, 2)

    act_o = begin_action(arm_obj, "Open")
    reset_pose(arm_obj)
    key_all_bones(arm_obj, 1)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Lid", rx_deg=-102.0)
    key_all_bones(arm_obj, 12)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Lid", rx_deg=-88.0)
    key_all_bones(arm_obj, 16)
    reset_pose(arm_obj)
    pose_world(arm_obj, "Lid", rx_deg=-94.0)
    key_all_bones(arm_obj, 20)
    push_action_to_nla(arm_obj, act_o, "Open", 1, 20)

    p_chest = os.path.join(out_dir, "chest_gold_anim.glb")
    export_animated_glb(arm_obj, mesh_obj, p_chest)
    paths.append(p_chest)
    print("[OK] chest_gold_anim.glb")
    return paths


def build_floor_drops():
    out_dir = os.path.join(PROJECT_ROOT, "assets", "models", "props")
    paths = []

    # 1. drop_coin_pouch.glb (~0.5m crisp floor pickup)
    clear_scene()
    reset_caches()
    m_pouch = make_ps1_material("DropPouch", (0.42, 0.27, 0.16), 0.07, 16, "weave", seed=71)
    m_gold = make_ps1_material("DropGold", (0.95, 0.76, 0.20), 0.05, 16, "noise", metallic=0.80, roughness=0.28, emission_rgb=(0.50, 0.36, 0.04), emission_strength=0.55, seed=72)
    b = PS1Builder("DropCoinPouch")
    b.add_profile_lathe((0, 0, 0), [(0.0, 0.14, 0.14), (0.14, 0.20, 0.19), (0.28, 0.17, 0.16), (0.35, 0.07, 0.07), (0.44, 0.13, 0.12)], 8, m_pouch)
    b.add_cone_frustum((0, 0, 0.33), 0.04, 0.085, 0.085, 8, m_gold)
    b.add_cone_frustum((-0.14, -0.18, 0.11), 0.04, 0.10, 0.10, 8, m_gold, rot_deg=(72, 0, 18))
    b.add_cone_frustum((-0.24, -0.14, 0.10), 0.04, 0.10, 0.10, 8, m_gold, rot_deg=(68, 0, -14))
    p = os.path.join(out_dir, "drop_coin_pouch.glb")
    export_static_glb([b.to_object(2.0)], p)
    paths.append(p)
    print("[OK] drop_coin_pouch.glb")

    # 2. drop_loot_relic.glb
    clear_scene()
    reset_caches()
    m_sat = make_ps1_material("DropSatchel", (0.24, 0.18, 0.13), 0.06, 16, "weave", seed=73)
    m_amber = make_ps1_material("DropAmber", (0.94, 0.62, 0.18), 0.06, 16, "crystal", emission_rgb=(0.94, 0.56, 0.14), emission_strength=1.5, seed=74)
    m_gem = make_ps1_material("DropGemGreen", (0.22, 0.84, 0.48), 0.05, 16, "crystal", emission_rgb=(0.22, 0.84, 0.48), emission_strength=1.6, seed=75)
    b = PS1Builder("DropLootRelic")
    b.add_box((0.0, 0.0, 0.09), (0.34, 0.28, 0.18), m_sat, rot_deg=(0, 0, 15))
    b.add_diamond_prism((0.0, 0.0, 0.28), 0.11, 0.11, 0.04, 0.22, m_amber, rot_deg=(12, 18, 0))
    b.add_diamond_prism((0.12, -0.06, 0.22), 0.07, 0.07, 0.03, 0.16, m_gem, rot_deg=(-14, -22, 0))
    p = os.path.join(out_dir, "drop_loot_relic.glb")
    export_static_glb([b.to_object(2.0)], p)
    paths.append(p)
    print("[OK] drop_loot_relic.glb")

    # 3. drop_blood_flask.glb
    clear_scene()
    reset_caches()
    m_blood = make_ps1_material("DropFlaskBlood", (0.76, 0.04, 0.08), 0.05, 16, "crystal", roughness=0.22, emission_rgb=(0.82, 0.06, 0.10), emission_strength=0.80, seed=76)
    m_neck = make_ps1_material("DropFlaskIron", (0.28, 0.28, 0.30), 0.06, 16, "noise", metallic=0.65, roughness=0.50, seed=77)
    m_cork = make_ps1_material("DropFlaskCork", (0.58, 0.42, 0.25), 0.07, 16, "noise", seed=78)
    b = PS1Builder("DropBloodFlask")
    b.add_profile_lathe((0, 0, 0), [(0.0, 0.12, 0.12), (0.16, 0.19, 0.19), (0.30, 0.16, 0.16), (0.38, 0.08, 0.08)], 8, m_blood)
    b.add_cone_frustum((0, 0, 0.37), 0.07, 0.095, 0.095, 8, m_neck)
    b.add_cone_frustum((0, 0, 0.43), 0.08, 0.065, 0.075, 8, m_cork)
    p = os.path.join(out_dir, "drop_blood_flask.glb")
    export_static_glb([b.to_object(2.2)], p)
    paths.append(p)
    print("[OK] drop_blood_flask.glb")

    # 4. drop_boss_core.glb
    clear_scene()
    reset_caches()
    m_core = make_ps1_material("DropBossCoreRuby", (0.82, 0.05, 0.10), 0.05, 16, "crystal", emission_rgb=(0.88, 0.08, 0.12), emission_strength=0.95, seed=79)
    m_cage = make_ps1_material("DropBossCage", (0.32, 0.24, 0.20), 0.06, 16, "rivets", metallic=0.70, roughness=0.45, seed=80)
    b = PS1Builder("DropBossCore")
    b.add_diamond_prism((0, 0, 0.34), 0.16, 0.16, 0.22, 0.22, m_core)
    # Build clean 8-segment octagonal cage rings intersecting around the core
    r_ring = 0.245
    seg_len = 2.0 * r_ring * math.sin(math.pi / 8.0) + 0.03
    for rot_ring in [(0, 0, 0), (90, 0, 0), (0, 90, 0)]:
        rmat_ring = Euler([math.radians(a) for a in rot_ring], 'XYZ').to_matrix()
        for i in range(8):
            ang = (2.0 * math.pi * i) / 8.0
            lx = math.cos(ang) * r_ring
            ly = math.sin(ang) * r_ring
            v_loc = rmat_ring @ Vector((lx, ly, 0.0))
            seg_rot = (rmat_ring @ Matrix.Rotation(ang, 3, 'Z')).to_euler('XYZ')
            b.add_box(
                (v_loc.x, v_loc.y, 0.34 + v_loc.z),
                (0.036, seg_len, 0.042),
                m_cage,
                rot_deg=tuple(math.degrees(r) for r in seg_rot),
            )
    p = os.path.join(out_dir, "drop_boss_core.glb")
    export_static_glb([b.to_object(1.8)], p)
    paths.append(p)
    print("[OK] drop_boss_core.glb")
    return paths


def build_modular_corridor_and_gate():
    out_dir = os.path.join(PROJECT_ROOT, "assets", "models", "modular")
    paths = []

    # 1. corridor_segment.glb: exact 4m x 4m corridor with walkable top at Z=0.0, low side parapets
    clear_scene()
    reset_caches()
    m_floor = make_ps1_material("CorrFloor", (0.28, 0.26, 0.24), 0.06, 32, "bricks", seed=81)
    m_wall = make_ps1_material("CorrWall", (0.31, 0.30, 0.27), 0.07, 32, "bricks", seed=82)
    m_trim = make_ps1_material("CorrIron", (0.30, 0.24, 0.20), 0.05, 16, "rivets", metallic=0.55, roughness=0.55, seed=83)

    b = PS1Builder("CorridorSegment")
    b.add_box((0.0, 0.0, -0.10), (4.0, 4.0, 0.20), m_floor)
    for sx in (-1.0, 1.0):
        b.add_box((1.76 * sx, 0.0, 0.50), (0.48, 4.0, 1.00), m_wall)
        b.add_box((1.76 * sx, 0.0, 1.05), (0.54, 4.0, 0.12), m_trim)
        for sy in (-1.0, 1.0):
            b.add_box((1.76 * sx, 1.65 * sy, 0.72), (0.62, 0.62, 1.44), m_wall)
            b.add_box((1.76 * sx, 1.65 * sy, 1.49), (0.70, 0.70, 0.12), m_trim)
    p1 = os.path.join(out_dir, "corridor_segment.glb")
    export_static_glb([b.to_object(0.5)], p1)
    paths.append(p1)
    print("[OK] corridor_segment.glb")

    # 2. locked_gate_arch.glb: ArchFrame + separate Portcullis child/object for dynamic gate unlock!
    clear_scene()
    reset_caches()
    m_arch = make_ps1_material("GateStone", (0.31, 0.30, 0.28), 0.07, 32, "bricks", seed=84)
    m_rune = make_ps1_material("GateRuneRed", (0.98, 0.16, 0.16), 0.04, 16, "crystal", emission_rgb=(0.98, 0.16, 0.16), emission_strength=2.6, seed=85)
    m_bars = make_ps1_material("GateIronBars", (0.24, 0.20, 0.19), 0.06, 16, "noise", metallic=0.70, roughness=0.50, seed=86)

    bf = PS1Builder("ArchFrame")
    for sx in (-1.0, 1.0):
        bf.add_box((1.42 * sx, 0.0, 1.25), (0.76, 0.88, 2.50), m_arch)
        bf.add_box((1.42 * sx, 0.0, 0.10), (0.90, 1.02, 0.20), m_arch)
        bf.add_box((1.42 * sx, 0.0, 2.48), (0.90, 1.00, 0.24), m_arch)
    # Stepped arch crown + glowing diamond rune keystone
    bf.add_box((-0.78, 0.0, 2.75), (0.78, 0.78, 0.42), m_arch, rot_deg=(0, -24, 0))
    bf.add_box((0.78, 0.0, 2.75), (0.78, 0.78, 0.42), m_arch, rot_deg=(0, 24, 0))
    bf.add_box((0.0, 0.0, 2.95), (0.86, 0.84, 0.56), m_arch)
    bf.add_diamond_prism((0.0, 0.0, 2.95), 0.18, 0.46, 0.24, 0.24, m_rune)
    frame_obj = bf.to_object(0.5)

    bp = PS1Builder("Portcullis")
    for bx in (-0.82, -0.49, -0.16, 0.16, 0.49, 0.82):
        bp.add_box((bx, 0.0, 1.32), (0.08, 0.08, 2.56), m_bars)
    for bz in (0.45, 1.35, 2.25):
        bp.add_box((0.0, 0.0, bz), (2.10, 0.11, 0.10), m_bars)
    bars_obj = bp.to_object(1.0)

    p2 = os.path.join(out_dir, "locked_gate_arch.glb")
    export_static_glb([frame_obj, bars_obj], p2)
    paths.append(p2)
    print("[OK] locked_gate_arch.glb")
    return paths


# =============================================================================
# 4. Combined Showcase Scene (.blend) for Blender Inspection
# =============================================================================

def save_combined_showcase(glb_paths):
    clear_scene()
    x_cursor = -10.0
    for i, path in enumerate(glb_paths):
        if not os.path.isfile(path):
            continue
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=path)
        added = [o for o in bpy.data.objects if o not in before]
        roots = [o for o in added if o.parent is None]
        row = i // 6
        col = i % 6
        pos = Vector((-7.5 + col * 3.0, row * 3.5, 0.0))
        for r in roots:
            r.location += pos
    blend_out = os.path.join(PROJECT_ROOT, "blender", "scenes", "dreadvault_campaign_assets.blend")
    os.makedirs(os.path.dirname(blend_out), exist_ok=True)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=blend_out)
    print(f"[OK] Saved combined blend -> {blend_out}")


def main():
    print("=== build_campaign_assets.py START ===")
    all_glbs = []
    all_glbs.append(build_npc_merchant())
    all_glbs.append(build_merchant_stall())
    all_glbs.append(build_safe_campfire())
    all_glbs.extend(build_swords())
    all_glbs.extend(build_destructibles_and_chest())
    all_glbs.extend(build_floor_drops())
    all_glbs.extend(build_modular_corridor_and_gate())
    save_combined_showcase(all_glbs)
    print(f"=== build_campaign_assets.py COMPLETE ({len(all_glbs)} GLBs) ===")


if __name__ == "__main__":
    main()
