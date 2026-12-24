"""
build_shop_expansion_assets.py — Procedural Retro PS1 Low-Poly 3D Builder for Dreadvault Option D Shop Expansion.

Builds 7 detailed PS1 low-poly assets matching reference concepts in imagenes/campana/models/:
- 5 New Act 2-5 Swords (grip at (0, 0, 0), blade +Z):
  sword_plague_fang.glb, sword_bone_cleaver.glb, sword_ember_katana.glb,
  sword_abyssal_edge.glb, sword_sovereign.glb
- 2 SafeRoom Shop Display Props (base at Z=0, front -Y):
  prop_alchemy_rack.glb, prop_weapon_rack.glb

Also saves blender/scenes/dreadvault_shop_expansion.blend and renders a studio preview sheet.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

from animate_expansion import PROJECT_ROOT, clear_scene
from build_campaign_assets import PS1Builder, export_static_glb, make_ps1_material, reset_caches


# =============================================================================
# 1. Five New Act 2-5 Swords (grip at (0,0,0), crossguard along X, blade +Z)
# =============================================================================

def build_plague_fang(out_dir):
    clear_scene()
    reset_caches()
    m_metal = make_ps1_material("PlagueMetal", (0.26, 0.29, 0.22), 0.08, 24, "noise", metallic=0.60, roughness=0.52, seed=101)
    m_rust = make_ps1_material("PlaguePatina", (0.21, 0.25, 0.15), 0.07, 16, "noise", metallic=0.45, roughness=0.62, seed=102)
    m_glow = make_ps1_material("PlagueVenom", (0.04, 0.92, 0.22), 0.04, 16, "crystal", emission_rgb=(0.04, 0.92, 0.22), emission_strength=1.75, seed=103)
    m_bone = make_ps1_material("PlagueBone", (0.56, 0.50, 0.38), 0.06, 24, "noise", roughness=0.78, seed=104)
    m_grip = make_ps1_material("PlagueGrip", (0.22, 0.19, 0.16), 0.06, 16, "planks", seed=105)

    b = PS1Builder("SwordPlagueFang")
    # Pommel, wrapped grip, bone collar
    b.add_cone_frustum((0.0, 0.0, -0.17), 0.07, 0.045, 0.058, 8, m_metal)
    b.add_cone_frustum((0.0, 0.0, -0.10), 0.22, 0.028, 0.032, 8, m_grip)
    b.add_box((0.0, 0.0, 0.105), (0.09, 0.07, 0.04), m_metal)
    # Chunky bone crossguard with flared condyle knobs on left/right ends
    b.add_box((0.0, 0.0, 0.145), (0.32, 0.065, 0.065), m_bone)
    for sx in (-1.0, 1.0):
        b.add_box((0.175 * sx, 0.0, 0.168), (0.075, 0.075, 0.055), m_bone, rot_deg=(0, -14.0 * sx, 0))
        b.add_box((0.175 * sx, 0.0, 0.122), (0.075, 0.075, 0.055), m_bone, rot_deg=(0, 14.0 * sx, 0))

    # Jagged notched plague blade chunks + beveled emerald spine channel
    blade_sections = [
        # (z, width, half_thk, height, x_off)
        (0.26, 0.19, 0.024, 0.18, 0.0),
        (0.41, 0.15, 0.023, 0.14, 0.008),
        (0.56, 0.20, 0.023, 0.18, -0.006),
        (0.72, 0.16, 0.022, 0.16, 0.006),
        (0.87, 0.18, 0.021, 0.16, -0.004),
        (1.01, 0.14, 0.019, 0.14, 0.0),
    ]
    for zc, w, thk, h, xo in blade_sections:
        b.add_box((xo, 0.0, zc), (w, thk * 2.0, h), m_metal)
        # Jagged triangular fang tooth protruding out alternating sides
        side = 1.0 if int(zc * 10) % 2 == 0 else -1.0
        b.add_diamond_prism((xo + (w * 0.50) * side, 0.0, zc + 0.02), 0.045, thk * 0.9, 0.055, 0.055, m_rust, rot_deg=(0, 18.0 * side, 0))

    b.add_diamond_prism((0.0, 0.0, 1.08), 0.085, 0.020, 0.02, 0.22, m_metal)
    # Recessed / raised toxic glowing emerald poison groove along center
    b.add_box((0.0, 0.0, 0.60), (0.042, 0.054, 0.80), m_glow)
    b.add_diamond_prism((0.0, 0.0, 0.22), 0.036, 0.032, 0.04, 0.06, m_glow)

    out_path = os.path.join(out_dir, "sword_plague_fang.glb")
    export_static_glb([b.to_object(1.5)], out_path)
    print("[OK] sword_plague_fang.glb")
    return out_path


def build_bone_cleaver(out_dir):
    clear_scene()
    reset_caches()
    m_steel = make_ps1_material("CleaverSteel", (0.28, 0.27, 0.28), 0.07, 24, "noise", metallic=0.70, roughness=0.45, seed=111)
    m_rust = make_ps1_material("CleaverRust", (0.34, 0.19, 0.12), 0.07, 16, "rivets", metallic=0.55, roughness=0.58, seed=112)
    m_bone = make_ps1_material("CleaverBone", (0.72, 0.64, 0.48), 0.06, 24, "noise", roughness=0.72, seed=113)
    m_grip = make_ps1_material("CleaverGrip", (0.22, 0.15, 0.11), 0.06, 16, "planks", seed=114)

    b = PS1Builder("SwordBoneCleaver")
    # Spiked dark iron pommel (just like concept!)
    b.add_cone_frustum((0.0, 0.0, -0.18), 0.07, 0.046, 0.058, 8, m_steel)
    b.add_diamond_prism((0.0, 0.0, -0.19), 0.045, 0.045, 0.06, 0.02, m_steel)
    for sx in (-1.0, 1.0):
        b.add_diamond_prism((0.068 * sx, 0.0, -0.15), 0.022, 0.022, 0.02, 0.045, m_steel, rot_deg=(0, 90.0 * sx, 0))
    # Two-handed grip & heavy bolted crossguard
    b.add_cone_frustum((0.0, 0.0, -0.11), 0.24, 0.032, 0.034, 8, m_grip)
    b.add_box((0.0, 0.0, 0.14), (0.42, 0.085, 0.075), m_steel)
    for sx in (-0.17, 0.17):
        b.add_box((sx, 0.0, 0.14), (0.07, 0.095, 0.085), m_rust)
        b.add_box((sx, -0.048, 0.14), (0.028, 0.02, 0.028), m_steel)

    # Massive broad cleaver butcher steel plate built as seamless sloped wedge prism
    cleaver_rings = [
        # (z,   x_spine, x_edge, half_thk)
        (0.175, -0.04,   0.15,   0.022),
        (0.55,  -0.05,   0.175,  0.022),
        (0.95,  -0.075,  0.195,  0.020),
        (1.16,  -0.050,  0.060,  0.015),
        (1.24,   0.005,  0.025,  0.008),
    ]
    c_rings = []
    for rz, xs, xe, ht in cleaver_rings:
        xm = (xs + xe) * 0.5
        rv = [
            b.bm.verts.new((xs,  0.0, rz)),
            b.bm.verts.new((xm, -ht,  rz)),
            b.bm.verts.new((xe,  0.0, rz)),
            b.bm.verts.new((xm,  ht,  rz)),
        ]
        c_rings.append(rv)
    c_faces = []
    for r_i in range(len(c_rings) - 1):
        r0, r1 = c_rings[r_i], c_rings[r_i + 1]
        for k in range(4):
            nk = (k + 1) % 4
            c_faces.append(b.bm.faces.new((r0[k], r0[nk], r1[nk], r1[k])))
    c_faces.append(b.bm.faces.new(list(reversed(c_rings[0]))))
    c_faces.append(b.bm.faces.new(c_rings[-1]))
    b._tag_faces(c_faces, m_steel)
    # Battle-worn edge notch bar
    b.add_box((0.15, 0.0, 0.42), (0.04, 0.044, 0.045), m_rust)

    # Curved spine of 6 chunky bone vertebrae bolted to back of blade (X < 0)
    vert_coords = [
        (-0.072, 0.25, 4.0),
        (-0.078, 0.39, 6.0),
        (-0.086, 0.53, 8.0),
        (-0.098, 0.67, 10.0),
        (-0.112, 0.81, 13.0),
        (-0.130, 0.96, 16.0),
    ]
    for vx, vz, vang in vert_coords:
        b.add_box((vx, 0.0, vz), (0.11, 0.095, 0.11), m_bone, rot_deg=(0, -vang, 0))
        b.add_box((vx - 0.052, 0.0, vz), (0.06, 0.062, 0.055), m_bone, rot_deg=(0, -vang - 12.0, 0))

    # 3 heavy iron clamp straps + bolt studs fastening vertebrae to cleaver plate
    for sz, sx in [(0.44, -0.02), (0.68, -0.03), (0.90, -0.048)]:
        b.add_box((sx, 0.0, sz), (0.16, 0.066, 0.055), m_rust, rot_deg=(0, 8.0, 0))
        for sy in (-1.0, 1.0):
            b.add_box((sx + 0.045, 0.036 * sy, sz), (0.03, 0.018, 0.03), m_steel)

    out_path = os.path.join(out_dir, "sword_bone_cleaver.glb")
    export_static_glb([b.to_object(1.4)], out_path)
    print("[OK] sword_bone_cleaver.glb")
    return out_path


def build_ember_katana(out_dir):
    clear_scene()
    reset_caches()
    m_steel = make_ps1_material("EmberBlackSteel", (0.15, 0.15, 0.17), 0.05, 24, "noise", metallic=0.72, roughness=0.36, seed=121)
    m_glow = make_ps1_material("EmberMoltenEdge", (1.0, 0.24, 0.03), 0.04, 16, "crystal", emission_rgb=(1.0, 0.22, 0.02), emission_strength=1.95, seed=122)
    m_bronze = make_ps1_material("EmberBronze", (0.52, 0.38, 0.17), 0.06, 16, "noise", metallic=0.68, roughness=0.42, seed=123)
    m_grip = make_ps1_material("EmberCordGrip", (0.12, 0.11, 0.12), 0.05, 16, "weave", seed=124)

    b = PS1Builder("SwordEmberKatana")
    # Pommel cap, long wrapped tsuka hilt, fuchi collar, compact octagonal tsuba disk guard
    b.add_cone_frustum((0.0, 0.0, -0.17), 0.045, 0.034, 0.038, 8, m_bronze)
    b.add_cone_frustum((0.0, 0.0, -0.125), 0.24, 0.025, 0.028, 8, m_grip)
    b.add_cone_frustum((0.0, 0.0, 0.11), 0.035, 0.032, 0.034, 8, m_bronze)
    b.add_cone_frustum((0.0, 0.0, 0.145), 0.032, 0.105, 0.105, 8, m_bronze)  # Tsuba disk
    b.add_box((0.0, 0.0, 0.185), (0.072, 0.032, 0.05), m_bronze)            # Habaki collar

    # Smooth continuous BMesh curved blade + seamless glowing molten cutting edge (ZERO stair-steps!)
    # Curve gently sweeps toward +X spine with molten cutting edge on -X front edge!
    profile = [
        # (z,    x_mid,  half_w, half_thk)
        (0.19,   0.000,  0.038,  0.015),
        (0.42,   0.003,  0.037,  0.014),
        (0.66,   0.014,  0.035,  0.013),
        (0.88,   0.038,  0.033,  0.012),
        (1.08,   0.078,  0.028,  0.010),
        (1.22,   0.124,  0.020,  0.008),
    ]
    steel_rings = []
    glow_rings = []
    for rz, xm, hw, ht in profile:
        # Cross section: x_back(+hw) -> x_ridge(+0.05*hw) -> x_edge(-hw)
        v_back_a = b.bm.verts.new((xm + hw,        0.0, rz))
        v_rib_fn = b.bm.verts.new((xm + hw * 0.05, -ht, rz))
        v_rib_bk = b.bm.verts.new((xm + hw * 0.05,  ht, rz))
        v_mid_a  = b.bm.verts.new((xm - hw * 0.35, 0.0, rz))
        steel_rings.append([v_back_a, v_rib_fn, v_mid_a, v_rib_bk])

        g_back = b.bm.verts.new((xm - hw * 0.15,  0.0,      rz))
        g_fn   = b.bm.verts.new((xm - hw * 0.45, -ht * 0.85, rz))
        g_edge = b.bm.verts.new((xm - hw * 1.12,  0.0,      rz))
        g_bk   = b.bm.verts.new((xm - hw * 0.45,  ht * 0.85, rz))
        glow_rings.append([g_back, g_fn, g_edge, g_bk])

    def _loft_rings(rings, mat):
        faces = []
        for idx_r in range(len(rings) - 1):
            a, c = rings[idx_r], rings[idx_r + 1]
            for k in range(4):
                nk = (k + 1) % 4
                faces.append(b.bm.faces.new((a[k], a[nk], c[nk], c[k])))
        faces.append(b.bm.faces.new(list(reversed(rings[0]))))
        faces.append(b.bm.faces.new(rings[-1]))
        b._tag_faces(faces, mat)

    _loft_rings(steel_rings, m_steel)
    _loft_rings(glow_rings, m_glow)

    # Sharp tapered molten kissaki point extending smoothly from (0.124, 0, 1.22) -> (0.175, 0, 1.36)
    s_tip = b.bm.verts.new((0.180, 0.0, 1.35))
    s_base = steel_rings[-1]
    s_cap = [b.bm.faces.new((s_base[k], s_base[(k + 1) % 4], s_tip)) for k in range(4)]
    b._tag_faces(s_cap, m_steel)

    g_tip = b.bm.verts.new((0.172, 0.0, 1.37))
    g_base = glow_rings[-1]
    g_cap = [b.bm.faces.new((g_base[k], g_base[(k + 1) % 4], g_tip)) for k in range(4)]
    b._tag_faces(g_cap, m_glow)

    out_path = os.path.join(out_dir, "sword_ember_katana.glb")
    export_static_glb([b.to_object(1.6)], out_path)
    print("[OK] sword_ember_katana.glb")
    return out_path


def build_abyssal_edge(out_dir):
    clear_scene()
    reset_caches()
    m_obsidian = make_ps1_material("AbyssObsidian", (0.11, 0.10, 0.14), 0.06, 24, "crystal", metallic=0.35, roughness=0.30, seed=131)
    m_violet = make_ps1_material("AbyssVoidGlow", (0.58, 0.08, 0.98), 0.04, 16, "crystal", emission_rgb=(0.58, 0.08, 0.98), emission_strength=1.95, seed=132)
    m_iron = make_ps1_material("AbyssDarkIron", (0.22, 0.21, 0.24), 0.06, 24, "noise", metallic=0.72, roughness=0.48, seed=133)
    m_grip = make_ps1_material("AbyssGrip", (0.16, 0.15, 0.17), 0.05, 16, "weave", seed=134)

    b = PS1Builder("SwordAbyssalEdge")
    b.add_diamond_prism((0.0, 0.0, -0.15), 0.050, 0.048, 0.05, 0.05, m_iron)
    b.add_cone_frustum((0.0, 0.0, -0.11), 0.22, 0.030, 0.032, 8, m_grip)

    # Spiky bat-wing gothic crossguard
    b.add_diamond_prism((0.0, 0.0, 0.145), 0.085, 0.065, 0.055, 0.055, m_iron)
    for sx in (-1.0, 1.0):
        b.add_box((0.14 * sx, 0.0, 0.165), (0.18, 0.050, 0.065), m_iron, rot_deg=(0, -18.0 * sx, 0))
        b.add_diamond_prism((0.23 * sx, 0.0, 0.21), 0.042, 0.028, 0.02, 0.10, m_iron, rot_deg=(0, 38.0 * sx, 0))
        b.add_diamond_prism((0.17 * sx, 0.0, 0.12), 0.028, 0.024, 0.02, 0.065, m_iron, rot_deg=(0, 118.0 * sx, 0))

    # Jagged obsidian crystal lower/mid torso
    for zc, w, h, rot in [
        (0.32, 0.17, 0.24,  5.0),
        (0.52, 0.20, 0.24, -6.0),
        (0.72, 0.18, 0.24,  5.0),
        (0.88, 0.16, 0.16, -4.0),
    ]:
        b.add_box((0.0, 0.0, zc), (w, 0.044, h), m_obsidian, rot_deg=(0, rot, 0))
        b.add_diamond_prism((0.0, 0.0, zc), w * 0.54, 0.032, h * 0.45, h * 0.45, m_obsidian)

    # Signature Split Double-Point Fork Tip (Z = 0.92..1.30)
    for sx in (-1.0, 1.0):
        b.add_box((0.058 * sx, 0.0, 1.04), (0.072, 0.036, 0.20), m_obsidian, rot_deg=(0, 4.0 * sx, 0))
        b.add_diamond_prism((0.060 * sx, 0.0, 1.14), 0.036, 0.018, 0.02, 0.19, m_obsidian, rot_deg=(0, -3.0 * sx, 0))

    # Zigzag glowing violet void cracks running up the obsidian crystal
    for zc, xo, rot in [(0.28, -0.02, 22.0), (0.44, 0.02, -24.0), (0.60, -0.02, 24.0), (0.76, 0.02, -22.0), (0.90, 0.0, 16.0)]:
        b.add_box((xo, 0.0, zc), (0.032, 0.052, 0.20), m_violet, rot_deg=(0, rot, 0))
    for sx in (-1.0, 1.0):
        b.add_box((0.052 * sx, 0.0, 1.06), (0.020, 0.042, 0.16), m_violet)

    out_path = os.path.join(out_dir, "sword_abyssal_edge.glb")
    export_static_glb([b.to_object(1.5)], out_path)
    print("[OK] sword_abyssal_edge.glb")
    return out_path


def build_sovereign(out_dir):
    clear_scene()
    reset_caches()
    m_steel = make_ps1_material("SovSteel", (0.34, 0.36, 0.40), 0.05, 24, "noise", metallic=0.76, roughness=0.32, seed=141)
    m_gold = make_ps1_material("SovGold", (0.68, 0.52, 0.18), 0.05, 24, "noise", metallic=0.78, roughness=0.34, seed=142)
    m_ruby = make_ps1_material("SovCrimsonRuby", (0.98, 0.06, 0.10), 0.04, 16, "crystal", emission_rgb=(0.98, 0.05, 0.08), emission_strength=1.85, seed=143)
    m_grip = make_ps1_material("SovVelvetGrip", (0.14, 0.12, 0.13), 0.04, 16, "weave", seed=144)

    b = PS1Builder("SwordSovereign")
    # Faceted gold & dark-steel royal pommel + velvet grip
    b.add_cone_frustum((0.0, 0.0, -0.18), 0.075, 0.048, 0.062, 8, m_gold)
    b.add_diamond_prism((0.0, 0.0, -0.19), 0.048, 0.048, 0.04, 0.02, m_gold)
    b.add_cone_frustum((0.0, 0.0, -0.115), 0.23, 0.031, 0.034, 8, m_grip)

    # Crown-shaped antique gold & black iron crossguard
    b.add_box((0.0, 0.0, 0.135), (0.44, 0.072, 0.058), m_steel)
    b.add_box((0.0, 0.0, 0.110), (0.38, 0.080, 0.036), m_gold)
    for cx, cz, ch in [(-0.20, 0.185, 0.095), (-0.11, 0.185, 0.075), (0.0, 0.190, 0.090), (0.11, 0.185, 0.075), (0.20, 0.185, 0.095)]:
        b.add_diamond_prism((cx, 0.0, cz), 0.030, 0.032, 0.02, ch, m_gold)

    # Split lower wing ricasso cradling floating glowing Crimson Ruby Core (Z = 0.20..0.48)
    for sx in (-1.0, 1.0):
        b.add_box((0.11 * sx, 0.0, 0.34), (0.085, 0.042, 0.28), m_steel)
        b.add_diamond_prism((0.145 * sx, 0.0, 0.35), 0.048, 0.022, 0.07, 0.09, m_steel)
    b.add_diamond_prism((0.0, 0.0, 0.34), 0.068, 0.055, 0.095, 0.095, m_ruby)  # Floating core gem

    # Upper monumental broadsword split blade halves (with dark fuller groove) + broad point
    for sx in (-1.0, 1.0):
        b.add_box((0.065 * sx, 0.0, 0.80), (0.082, 0.038, 0.68), m_steel)
    b.add_box((0.0, 0.0, 0.78), (0.042, 0.024, 0.62), m_grip)  # Recessed dark central slot behind halves
    b.add_diamond_prism((0.0, 0.0, 1.13), 0.112, 0.022, 0.02, 0.26, m_steel)

    out_path = os.path.join(out_dir, "sword_sovereign.glb")
    export_static_glb([b.to_object(1.4)], out_path)
    print("[OK] sword_sovereign.glb")
    return out_path


# =============================================================================
# 2. Two Shop Expansion 3D Props (base Z=0, front -Y)
# =============================================================================

def build_alchemy_rack(out_dir):
    clear_scene()
    reset_caches()
    m_oak = make_ps1_material("AlcRackOak", (0.24, 0.17, 0.12), 0.06, 24, "planks", seed=151)
    m_dark_oak = make_ps1_material("AlcRackDark", (0.16, 0.11, 0.08), 0.05, 24, "planks", seed=152)
    m_red_pot = make_ps1_material("AlcRedPot", (0.92, 0.08, 0.14), 0.04, 16, "crystal", roughness=0.22, emission_rgb=(0.90, 0.06, 0.12), emission_strength=1.35, seed=153)
    m_cyan_pot = make_ps1_material("AlcCyanPot", (0.08, 0.78, 0.96), 0.04, 16, "crystal", roughness=0.22, emission_rgb=(0.08, 0.74, 0.94), emission_strength=1.35, seed=154)
    m_iron = make_ps1_material("AlcIron", (0.22, 0.21, 0.23), 0.06, 16, "noise", metallic=0.68, roughness=0.52, seed=155)
    m_brass = make_ps1_material("AlcBrass", (0.64, 0.48, 0.20), 0.05, 16, "noise", metallic=0.68, roughness=0.40, seed=156)
    m_fuse = make_ps1_material("AlcFuseGlow", (1.0, 0.48, 0.10), 0.05, 16, "noise", emission_rgb=(1.0, 0.44, 0.08), emission_strength=2.6, seed=157)
    m_scroll = make_ps1_material("AlcScroll", (0.76, 0.67, 0.50), 0.05, 16, "weave", seed=158)

    b = PS1Builder("PropAlchemyRack")
    # 4 corner pillars + back plank wall + 3 shelves
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            b.add_box((0.54 * sx, 0.24 * sy, 0.88), (0.12, 0.12, 1.76), m_oak)
    b.add_box((0.0, 0.26, 0.90), (1.14, 0.06, 1.62), m_dark_oak)
    for sz in (0.22, 0.84, 1.44):
        b.add_box((0.0, 0.0, sz), (1.14, 0.54, 0.07), m_oak)

    # Arched gothic wooden roof crest (matching Gothic_merchant_alchemy_shelf_ca_4bba8873.jpg)
    for ang, ox, oz in [(-32.0, -0.32, 1.84), (-12.0, -0.11, 1.94), (12.0, 0.11, 1.94), (32.0, 0.32, 1.84)]:
        b.add_box((ox, 0.0, oz), (0.34, 0.58, 0.09), m_oak, rot_deg=(0, ang, 0))
    b.add_box((0.0, 0.24, 1.78), (0.94, 0.08, 0.28), m_dark_oak)

    # Top shelf (Z=1.475): Glowing Crimson Flask + Glowing Cyan Flask + Grey Stone Vial + Tome
    b.add_profile_lathe((-0.30, -0.02, 1.475), [(0.0, 0.08, 0.08), (0.10, 0.13, 0.13), (0.22, 0.06, 0.06), (0.27, 0.07, 0.07)], 8, m_red_pot)
    b.add_cone_frustum((-0.30, -0.02, 1.73), 0.05, 0.045, 0.05, 8, m_brass)
    b.add_profile_lathe((0.04, -0.06, 1.475), [(0.0, 0.08, 0.08), (0.11, 0.12, 0.12), (0.23, 0.05, 0.05), (0.28, 0.06, 0.06)], 8, m_cyan_pot)
    b.add_cone_frustum((0.04, -0.06, 1.74), 0.05, 0.04, 0.045, 8, m_brass)
    b.add_box((0.32, 0.02, 1.54), (0.22, 0.26, 0.13), m_iron)

    # Middle shelf (Z=0.875): Rolled Parchment Scroll + Cyan Potion + Red Vial
    b.add_cone_frustum((-0.36, -0.05, 0.945), 0.44, 0.075, 0.075, 8, m_scroll, rot_deg=(0, 90, 0))
    b.add_cone_frustum((-0.14, -0.05, 0.945), 0.05, 0.082, 0.082, 8, m_red_pot, rot_deg=(0, 90, 0))
    b.add_profile_lathe((0.28, -0.03, 0.875), [(0.0, 0.07, 0.07), (0.10, 0.11, 0.11), (0.20, 0.05, 0.05), (0.25, 0.06, 0.06)], 8, m_red_pot)

    # Bottom shelf (Z=0.255): Chunky Iron Firebomb Grenade with lit fuse + Cyan Flask + Reagent Boxes
    b.add_profile_lathe((-0.24, -0.04, 0.255), [(0.0, 0.11, 0.11), (0.14, 0.17, 0.17), (0.28, 0.11, 0.11)], 8, m_iron)
    b.add_cone_frustum((-0.24, -0.04, 0.40), 0.06, 0.165, 0.165, 8, m_brass)
    b.add_cone_frustum((-0.24, -0.04, 0.52), 0.06, 0.055, 0.065, 8, m_iron)
    b.add_diamond_prism((-0.24, -0.04, 0.62), 0.04, 0.04, 0.03, 0.07, m_fuse)
    b.add_profile_lathe((0.18, -0.02, 0.255), [(0.0, 0.075, 0.075), (0.12, 0.115, 0.115), (0.22, 0.055, 0.055)], 8, m_cyan_pot)
    b.add_box((0.38, -0.06, 0.31), (0.16, 0.16, 0.11), m_oak)

    out_path = os.path.join(out_dir, "prop_alchemy_rack.glb")
    export_static_glb([b.to_object(1.1)], out_path)
    print("[OK] prop_alchemy_rack.glb")
    return out_path


def build_weapon_rack(out_dir):
    clear_scene()
    reset_caches()
    m_oak = make_ps1_material("WRackOak", (0.27, 0.19, 0.13), 0.06, 24, "planks", seed=161)
    m_iron = make_ps1_material("WRackIron", (0.37, 0.35, 0.34), 0.07, 24, "rivets", metallic=0.68, roughness=0.45, seed=162)
    m_steel = make_ps1_material("WRackSteel", (0.52, 0.54, 0.58), 0.05, 16, "noise", metallic=0.75, roughness=0.35, seed=163)
    m_grip = make_ps1_material("WRackGrip", (0.22, 0.15, 0.11), 0.06, 16, "planks", seed=164)

    b = PS1Builder("PropWeaponRack")
    # Vertical side uprights + diagonal A-frame skids + rusted iron brackets
    for sx in (-1.0, 1.0):
        b.add_box((0.62 * sx, 0.0, 0.72), (0.14, 0.14, 1.44), m_oak)
        b.add_box((0.62 * sx, 0.0, 0.07), (0.18, 0.62, 0.14), m_oak)
        b.add_box((0.62 * sx, -0.15, 0.44), (0.11, 0.11, 0.64), m_oak, rot_deg=(24.0, 0, 0))
        b.add_box((0.62 * sx, 0.15, 0.44), (0.11, 0.11, 0.64), m_oak, rot_deg=(-24.0, 0, 0))
        # Iron corner brackets on upright joints
        b.add_box((0.62 * sx, 0.0, 1.12), (0.165, 0.165, 0.14), m_iron)
        b.add_box((0.62 * sx, 0.0, 0.22), (0.165, 0.165, 0.14), m_iron)

    # Lower slotted support trough & upper slotted beam
    b.add_box((0.0, 0.0, 0.22), (1.36, 0.22, 0.10), m_oak)
    b.add_box((0.0, 0.0, 1.12), (1.36, 0.18, 0.12), m_oak)

    # 2 Upright Broadswords slotted into the rack (tip down inside trough, guards resting at Z=1.18)
    for sw_x in (-0.30, 0.14):
        b.add_box((sw_x, 0.0, 0.72), (0.12, 0.032, 0.90), m_steel)
        b.add_diamond_prism((sw_x, 0.0, 0.27), 0.060, 0.018, 0.10, 0.02, m_steel)
        b.add_box((sw_x, 0.0, 1.18), (0.30, 0.065, 0.06), m_iron)
        b.add_cone_frustum((sw_x, 0.0, 1.21), 0.20, 0.028, 0.028, 6, m_grip)
        b.add_box((sw_x, 0.0, 1.44), (0.065, 0.055, 0.065), m_iron)

    # Leaning Round Oak & Iron-Bossed Shield at front-right base (Y < 0 is front)
    sh_pos = (0.36, -0.22, 0.36)
    sh_rot = (74.0, 0.0, -18.0)
    b.add_cone_frustum(sh_pos, 0.05, 0.35, 0.35, 10, m_oak, rot_deg=sh_rot)
    b.add_cone_frustum((0.36, -0.21, 0.36), 0.035, 0.365, 0.365, 10, m_iron, rot_deg=sh_rot)
    b.add_cone_frustum((0.36, -0.24, 0.36), 0.075, 0.11, 0.03, 8, m_steel, rot_deg=sh_rot)

    out_path = os.path.join(out_dir, "prop_weapon_rack.glb")
    export_static_glb([b.to_object(1.1)], out_path)
    print("[OK] prop_weapon_rack.glb")
    return out_path


# =============================================================================
# 3. Showcase Blend + Studio Preview Render
# =============================================================================

def save_showcase_and_render(glb_paths, render_out):
    clear_scene()
    scene = bpy.context.scene
    for eng in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE', 'CYCLES'):
        try:
            scene.render.engine = eng
            break
        except Exception:
            continue
    scene.render.resolution_x = 1400
    scene.render.resolution_y = 700
    if scene.world is None:
        scene.world = bpy.data.worlds.new("PreviewWorld")
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.14, 0.135, 0.17, 1.0)
        bg.inputs[1].default_value = 1.2

    # Place 5 swords along X = -5.6 .. -0.4 (lifted Z+0.35), 2 props clearly centered on X = +1.8, +4.2 (3/4 angled)
    for i, path in enumerate(glb_paths):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=path)
        added = [o for o in bpy.data.objects if o not in before]
        roots = [o for o in added if o.parent is None]
        if i < 5:
            pos = Vector((-5.2 + i * 1.25, 0.0, 0.35))
        else:
            pos = Vector((1.7 + (i - 5) * 2.25, 0.0, 0.0))
        for r in roots:
            r.location += pos
            if i >= 5:
                r.rotation_euler.z = math.radians(-26.0)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 38.0
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = Vector((-0.6, -13.6, 2.7))
    cam.rotation_euler = (math.radians(82.0), 0.0, 0.0)
    scene.camera = cam

    for lpos, energy, col in [
        ((-3.0, -7.0, 5.0), 450.0, (1.0, 0.92, 0.82)),
        ((4.5, -6.0, 4.5), 350.0, (0.75, 0.84, 1.0)),
    ]:
        ldata = bpy.data.lights.new("Light", type='POINT')
        ldata.energy = energy
        ldata.color = col
        lobj = bpy.data.objects.new("Light", ldata)
        lobj.location = Vector(lpos)
        scene.collection.objects.link(lobj)

    blend_out = os.path.join(PROJECT_ROOT, "blender", "scenes", "dreadvault_shop_expansion.blend")
    os.makedirs(os.path.dirname(blend_out), exist_ok=True)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=blend_out)
    print(f"[OK] Saved combined blend -> {blend_out}")

    os.makedirs(os.path.dirname(render_out), exist_ok=True)
    scene.render.filepath = render_out
    bpy.ops.render.render(write_still=True)
    print(f"[OK] Rendered preview -> {render_out}")


def main():
    weapons_dir = os.path.join(PROJECT_ROOT, "assets", "models", "weapons")
    props_dir = os.path.join(PROJECT_ROOT, "assets", "models", "props")
    glbs = [
        build_plague_fang(weapons_dir),
        build_bone_cleaver(weapons_dir),
        build_ember_katana(weapons_dir),
        build_abyssal_edge(weapons_dir),
        build_sovereign(weapons_dir),
        build_alchemy_rack(props_dir),
        build_weapon_rack(props_dir),
    ]
    preview_png = os.path.join(PROJECT_ROOT, "blender", "scenes", "shop_expansion_preview.png")
    save_showcase_and_render(glbs, preview_png)
    print(f"=== build_shop_expansion_assets.py COMPLETE ({len(glbs)} GLBs) ===")


if __name__ == "__main__":
    main()
