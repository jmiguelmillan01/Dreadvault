"""
build_hero_knight.py — Hand-crafted 3D Dark Fantasy Knight Builder & Painterly Texture Baker for Dreadvault.

Faithfully constructs the armored knight from concept art (imagenes/mvp/Dark_knight_holding_sword_and_1db4891d.jpg):
- Armet/close-helm with sagittal crest, brow peak, genuine open/recessed horizontal eye slit,
  and 4 distinct vertical breather slits between 5 vertical faceplate bars
- Draped crimson neck scarf with horizontal crescent pleats, asymmetric jagged points, and subtle battle nick
- Full domed 3-tier steel pauldrons wrapping cleanly over shoulders with upright neck-guards, raised crests, and rivets
- Faceted V-tapered cuirass, overlapping abdominal fauld lames, brown leather belt + pewter buckle + tasset straps
- Stepped 2-lame curved hip tassets with dark border trims & rivets over armored pelvis
- Padded olive-brown sleeves with steel bicep bands, sculpted elbow couters, flared vambraces, articulated gauntlets
- Tapered thighs with front cuisses, winged poleyn knee guards, keeled greaves, and 3-lame segmented sabatons at Z=0
- Long draped tattered crimson cape with deep vertical pleats, jagged hem, and clean small battle tears
- Curved riveted heater shield on left forearm with diagonal battle scratches & rust
- Notched double-edged broadsword in right gauntlet (grip at (-0.44, -0.21, 0.86) pointing -Y for raw export)

Bakes Cycles procedural hand-painted textures (AO cavity shadows, Bevel edge wear, targeted rust patina,
battle scratches, cloth fold shading) cleanly onto per-material non-overlapping UVs, packs them into the scene,
exports `blender/raw_glb/characters/hero_player.glb`, and builds `blender/scenes/hero_knight_model.blend`.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))


def resolve_project_root():
    cur = HERE
    for _ in range(4):
        if os.path.isfile(os.path.join(cur, "project.godot")):
            return cur
        cur = os.path.dirname(cur)
    default_root = r"c:\proyectos\Dreadvault"
    return default_root if os.path.isdir(default_root) else os.getcwd()


PROJECT_ROOT = resolve_project_root()

# Material names preserved for Dreadvault's animate_core_characters.py pipeline
MAT_ARMOR = "MatHeroArmor"
MAT_CLOAK = "MatCrimsonCloak"
MAT_RUST = "MatIronRusted"
MAT_LEATHER = "MatLeatherDark"
MAT_GOLD = "MatGoldMuted"
MAT_BLADE = "MatBladeSteel"

ALL_MAT_NAMES = [MAT_ARMOR, MAT_CLOAK, MAT_RUST, MAT_LEATHER, MAT_GOLD, MAT_BLADE]


# =============================================================================
# BMesh Organic & Armored Geometry Builder
# =============================================================================

class KnightMeshBuilder:
    """Builds clean, watertight, smooth-shaded/creased armor and cloth parts in BMesh."""

    def __init__(self, name, materials):
        self.name = name
        self.bm = bmesh.new()
        self.materials = materials
        self.mat_idx = {m.name: i for i, m in enumerate(materials)}
        self.cavity_layer = self.bm.verts.layers.float.new("cavity_mask")
        self.grime_layer = self.bm.verts.layers.float.new("grime_mask")
        self.sleeve_layer = self.bm.verts.layers.float.new("sleeve_mask")
        self.sword_layer = self.bm.verts.layers.float.new("sword_mask")

    def _tag_verts_faces(self, verts, faces, mat_name, smooth=True, cavity=0.0, grime=0.0, sleeve=0.0, sword=0.0):
        idx = self.mat_idx[mat_name]
        for f in faces:
            f.material_index = idx
            f.smooth = smooth
        for v in verts:
            v[self.cavity_layer] = max(v[self.cavity_layer], cavity)
            v[self.grime_layer] = max(v[self.grime_layer], grime)
            v[self.sleeve_layer] = max(v[self.sleeve_layer], sleeve)
            v[self.sword_layer] = max(v[self.sword_layer], sword)

    def add_loft(self, rings, mat_name, closed_caps=(True, True), smooth=True, cavity=0.0, grime=0.0, sleeve=0.0, sword=0.0):
        n_rings = len(rings)
        n_pts = len(rings[0])
        v_rings = []
        all_verts = []
        for ring in rings:
            vr = [self.bm.verts.new(Vector(p)) for p in ring]
            v_rings.append(vr)
            all_verts.extend(vr)

        faces = []
        for r_i in range(n_rings - 1):
            a, b = v_rings[r_i], v_rings[r_i + 1]
            for i in range(n_pts):
                ni = (i + 1) % n_pts
                try:
                    faces.append(self.bm.faces.new((a[i], a[ni], b[ni], b[i])))
                except ValueError:
                    pass

        if closed_caps[0] and n_pts >= 3:
            try:
                faces.append(self.bm.faces.new(list(reversed(v_rings[0]))))
            except ValueError:
                pass
        if closed_caps[1] and n_pts >= 3:
            try:
                faces.append(self.bm.faces.new(v_rings[-1]))
            except ValueError:
                pass

        self._tag_verts_faces(all_verts, faces, mat_name, smooth, cavity, grime, sleeve, sword)
        return all_verts, faces

    def add_thick_shell(self, grid_points, thickness, mat_name, smooth=True, cavity=0.0, grime=0.0, sword=0.0, normal_sign=1.0, skip_quads=None):
        rows = len(grid_points)
        cols = len(grid_points[0])
        skip_set = set(skip_quads or ())
        front_grid = [[None] * cols for _ in range(rows)]
        back_grid = [[None] * cols for _ in range(rows)]

        normals = [[Vector((0, -1, 0))] * cols for _ in range(rows)]
        for r in range(rows):
            for c in range(cols):
                p = grid_points[r][c]
                if p is None:
                    continue
                p_u0 = Vector(grid_points[r][max(0, c - 1)] or p)
                p_u1 = Vector(grid_points[r][min(cols - 1, c + 1)] or p)
                p_v0 = Vector(grid_points[max(0, r - 1)][c] or p)
                p_v1 = Vector(grid_points[min(rows - 1, r + 1)][c] or p)
                du = p_u1 - p_u0
                dv = p_v1 - p_v0
                n = du.cross(dv) * normal_sign
                if n.length < 1e-6:
                    n = Vector((0.0, -1.0, 0.0))
                else:
                    n.normalize()
                normals[r][c] = n

        all_verts = []
        for r in range(rows):
            for c in range(cols):
                p = grid_points[r][c]
                if p is None:
                    continue
                pv = Vector(p)
                n = normals[r][c]
                vf = self.bm.verts.new(pv + n * (thickness * 0.5))
                vb = self.bm.verts.new(pv - n * (thickness * 0.5))
                front_grid[r][c] = vf
                back_grid[r][c] = vb
                all_verts.extend([vf, vb])

        def _valid_quad(r, c):
            return (
                0 <= r < rows - 1
                and 0 <= c < cols - 1
                and (r, c) not in skip_set
                and front_grid[r][c] is not None
                and front_grid[r][c + 1] is not None
                and front_grid[r + 1][c + 1] is not None
                and front_grid[r + 1][c] is not None
            )

        faces = []
        for r in range(rows - 1):
            for c in range(cols - 1):
                if not _valid_quad(r, c):
                    continue
                f00, f01 = front_grid[r][c], front_grid[r][c + 1]
                f11, f10 = front_grid[r + 1][c + 1], front_grid[r + 1][c]
                b00, b01 = back_grid[r][c], back_grid[r][c + 1]
                b11, b10 = back_grid[r + 1][c + 1], back_grid[r + 1][c]
                faces.append(self.bm.faces.new((f00, f01, f11, f10)))
                faces.append(self.bm.faces.new((b00, b10, b11, b01)))

                if not _valid_quad(r - 1, c):
                    faces.append(self.bm.faces.new((f00, b00, b01, f01)))
                if not _valid_quad(r + 1, c):
                    faces.append(self.bm.faces.new((f10, f11, b11, b10)))
                if not _valid_quad(r, c - 1):
                    faces.append(self.bm.faces.new((f00, f10, b10, b00)))
                if not _valid_quad(r, c + 1):
                    faces.append(self.bm.faces.new((f01, b01, b11, f11)))

        self._tag_verts_faces(all_verts, faces, mat_name, smooth, cavity, grime, 0.0, sword)
        return all_verts, faces

    def add_box(self, center, size, mat_name, rot_deg=(0.0, 0.0, 0.0), taper=(1.0, 1.0), bevel_width=0.0, smooth=False, cavity=0.0, grime=0.0, sleeve=0.0, sword=0.0):
        sx, sy, sz = size
        ret = bmesh.ops.create_cube(self.bm, size=1.0)
        verts = ret["verts"]
        for v in verts:
            tx = taper[0] if v.co.z > 0 else 1.0
            ty = taper[1] if v.co.z > 0 else 1.0
            v.co = Vector((v.co.x * sx * tx, v.co.y * sy * ty, v.co.z * sz))
        if bevel_width > 0.0:
            edges = list({e for v in verts for e in v.link_edges})
            bev = bmesh.ops.bevel(self.bm, geom=edges, offset=bevel_width, segments=1, affect='EDGES', clamp_overlap=True)
            verts = list(dict.fromkeys([v for v in list(bev["verts"]) + verts if v.is_valid]))
        if any(abs(a) > 1e-4 for a in rot_deg):
            rmat = Euler([math.radians(a) for a in rot_deg], 'XYZ').to_matrix()
            bmesh.ops.rotate(self.bm, verts=verts, cent=(0.0, 0.0, 0.0), matrix=rmat)
        bmesh.ops.translate(self.bm, verts=verts, vec=Vector(center))
        faces = list({f for v in verts for f in v.link_faces})
        self._tag_verts_faces(verts, faces, mat_name, smooth, cavity, grime, sleeve, sword)
        return verts, faces

    def add_rivet(self, pos, normal_dir, radius, mat_name=MAT_RUST, sword=0.0):
        ret = bmesh.ops.create_icosphere(self.bm, subdivisions=1, radius=radius)
        verts = ret["verts"]
        for v in verts:
            v.co.z *= 0.65
        n = Vector(normal_dir).normalized()
        q = Vector((0.0, 0.0, 1.0)).rotation_difference(n)
        bmesh.ops.rotate(self.bm, verts=verts, cent=(0.0, 0.0, 0.0), matrix=q.to_matrix())
        bmesh.ops.translate(self.bm, verts=verts, vec=Vector(pos))
        faces = list({f for v in verts for f in v.link_faces})
        self._tag_verts_faces(verts, faces, mat_name, True, 0.0, 0.0, 0.0, sword)
        return verts

    def add_cylinder_limb(self, p0, p1, r0, r1, segs, rings, mat_name, profile_fn=None, rot_offset=0.0, smooth=True, cavity=0.0, sleeve=0.0, sword=0.0):
        a = Vector(p0)
        b = Vector(p1)
        axis = b - a
        length = axis.length
        if length < 1e-5:
            return [], []
        z_dir = axis.normalized()
        ref = Vector((0.0, -1.0, 0.0)) if abs(z_dir.y) < 0.9 else Vector((1.0, 0.0, 0.0))
        x_dir = ref.cross(z_dir).normalized()
        y_dir = z_dir.cross(x_dir).normalized()

        ring_pts = []
        for ri in range(rings):
            t = ri / max(1, rings - 1)
            c = a.lerp(b, t)
            r = r0 + (r1 - r0) * t
            if profile_fn is not None:
                rx, ry = profile_fn(t, r)
            else:
                rx, ry = r, r
            pts = []
            for si in range(segs):
                ang = (2.0 * math.pi * si) / segs + rot_offset
                offset = x_dir * (math.cos(ang) * rx) + y_dir * (math.sin(ang) * ry)
                pts.append(tuple(c + offset))
            ring_pts.append(pts)

        return self.add_loft(ring_pts, mat_name, closed_caps=(True, True), smooth=smooth, cavity=cavity, sleeve=sleeve, sword=sword)

    def finalize_object(self):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        mesh = bpy.data.meshes.new(self.name + "_Mesh")
        self.bm.to_mesh(mesh)
        self.bm.free()
        for m in self.materials:
            mesh.materials.append(m)
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        return obj


# =============================================================================
# Part Builders (Facing -Y, +X Left, -X Right, Z=0 Ground)
# =============================================================================

def _build_helmet(b: KnightMeshBuilder):
    """
    Armet close-helm with:
    - Inner dark shadow core (so visor eye slit & 4 breather slots show genuine black interior!)
    - Sculpted upper cranium + sagittal crest fin + projecting V-brow peak
    - Sculpted pointed bevor/faceplate constructed from 5 vertical slotted armored ribs (creating 4 crisp breather slots!)
    """
    cx, cy = 0.0, -0.015
    segs = 14

    # 0. Recessed Pitch-Dark Inner Helmet Shadow Core (cavity=1.0)
    core_rings = []
    for z, y_off, rx, ry in [
        (1.485, -0.028, 0.068, 0.095),
        (1.555, -0.020, 0.082, 0.106),
        (1.615, -0.016, 0.085, 0.106),
        (1.665, -0.010, 0.075, 0.098),
    ]:
        ring = []
        for i in range(segs):
            ang = (2.0 * math.pi * i) / segs
            ring.append((cx + math.sin(ang) * rx, cy + y_off - math.cos(ang) * ry, z))
        core_rings.append(ring)
    b.add_loft(core_rings, MAT_RUST, closed_caps=(True, True), smooth=True, cavity=1.0)

    # 1. Upper Helmet Dome + Visor Brow Peak (Z = 1.602 .. 1.765)
    dome_profile = [
        # (z,     y_off,  rx,    ry_f,  ry_b,  brow_jut)
        (1.602, -0.012, 0.098, 0.128, 0.114, 0.028),  # Visor brow rim overhanging eye slit!
        (1.622, -0.010, 0.100, 0.125, 0.118, 0.020),
        (1.668, -0.004, 0.096, 0.114, 0.122, 0.008),
        (1.724,  0.006, 0.076, 0.092, 0.102, 0.004),
        (1.762,  0.014, 0.036, 0.048, 0.052, 0.002),
    ]
    dome_rings = []
    for z, y_off, rx, ry_f, ry_b, brow_jut in dome_profile:
        ring = []
        for i in range(segs):
            ang = (2.0 * math.pi * i) / segs
            sx = math.sin(ang)
            fy = math.cos(ang)
            x = cx + sx * rx
            ry = ry_f if fy >= 0.0 else ry_b
            y = cy + y_off - fy * ry
            z_mod = z
            if fy > 0.20:
                f_pow = ((fy - 0.20) / 0.80) ** 1.25
                y -= brow_jut * f_pow
                if z < 1.63:
                    z_mod -= 0.010 * f_pow
            ring.append((x, y, z_mod))
        dome_rings.append(ring)
    b.add_loft(dome_rings, MAT_ARMOR, closed_caps=(True, True), smooth=True)

    # 2. Back Skull & Nape Plate (wraps behind cheeks down to neck Z=1.47)
    back_grid = []
    for r, (z, rx, ry_b) in enumerate([
        (1.620, 0.098, 0.115),
        (1.560, 0.094, 0.108),
        (1.500, 0.084, 0.096),
        (1.468, 0.068, 0.080),
    ]):
        row = []
        for c in range(7):
            ang = math.radians(78.0 + c * 34.0)
            x = cx + math.sin(ang) * rx
            y = cy - math.cos(ang) * ry_b
            row.append((x, y, z))
        back_grid.append(row)
    b.add_thick_shell(back_grid, 0.016, MAT_ARMOR, smooth=True, normal_sign=1.0)

    # 3. Lower Faceplate Cheek Wings bridging smoothly from ear roundels into faceplate
    for sx in (-1.0, 1.0):
        cheek_grid = []
        for r, (z, rx, ry_f) in enumerate([
            (1.592, 0.096, 0.128),
            (1.545, 0.088, 0.128),
            (1.495, 0.074, 0.122),
            (1.468, 0.048, 0.112),
        ]):
            row = []
            for ang_deg in [36.0, 58.0, 82.0]:
                ang = math.radians(ang_deg)
                x = cx + sx * math.sin(ang) * rx
                y = cy - 0.016 - math.cos(ang) * ry_f
                row.append((x, y, z))
            cheek_grid.append(row)
        b.add_thick_shell(cheek_grid, 0.016, MAT_ARMOR, smooth=True, normal_sign=sx)

    # 4. Sculpted Pointed Bevor Faceplate with 4 Inset Vertical Breather Slits
    rim_top = [
        [(-0.080, -0.106, 1.595), (-0.040, -0.144, 1.591), (0.0, -0.160, 1.587), (0.040, -0.144, 1.591), (0.080, -0.106, 1.595)],
        [(-0.080, -0.106, 1.576), (-0.040, -0.144, 1.573), (0.0, -0.160, 1.569), (0.040, -0.144, 1.573), (0.080, -0.106, 1.576)],
    ]
    b.add_thick_shell(rim_top, 0.015, MAT_ARMOR, smooth=False)

    # Solid pointed chin plate rising up to Z=1.522 so vertical slits stay cleanly inset!
    chin_bot = [
        [(-0.072, -0.106, 1.522), (-0.036, -0.136, 1.512), (0.0, -0.152, 1.504), (0.036, -0.136, 1.512), (0.072, -0.106, 1.522)],
        [(-0.054, -0.100, 1.490), (-0.025, -0.128, 1.474), (0.0, -0.144, 1.462), (0.025, -0.128, 1.474), (0.054, -0.100, 1.490)],
    ]
    b.add_thick_shell(chin_bot, 0.016, MAT_ARMOR, smooth=False)

    bar_specs = [
        ( 0.000, -0.154, 1.542, 0.020, 0.078,   0.0),
        (-0.026, -0.146, 1.544, 0.018, 0.076,  16.0),
        ( 0.026, -0.146, 1.544, 0.018, 0.076, -16.0),
        (-0.053, -0.126, 1.548, 0.024, 0.074,  34.0),
        ( 0.053, -0.126, 1.548, 0.024, 0.074, -34.0),
    ]
    for bx, by, bz, bw, bh, rz in bar_specs:
        b.add_box(
            (bx, by, bz),
            (bw, 0.015, bh),
            MAT_ARMOR,
            rot_deg=(11.0, 0.0, rz),
            bevel_width=0.0025,
            smooth=False,
        )

    # 5. Sagittal Crest Ridge Fin tapering smoothly down into the brow point
    crest_pts = [
        (0.0, -0.154, 1.608),
        (0.0, -0.136, 1.668),
        (0.0, -0.080, 1.742),
        (0.0, -0.006, 1.780),
        (0.0,  0.070, 1.756),
        (0.0,  0.114, 1.690),
        (0.0,  0.118, 1.595),
        (0.0,  0.100, 1.505),
    ]
    crest_rings = []
    for idx, (px, py, pz) in enumerate(crest_pts):
        notch = -0.004 if idx in (2, 4) else 0.0
        ext = 0.005 if idx == 0 else (0.017 + notch)
        n_dir = Vector((0.0, py, pz - 1.61)).normalized()
        top_p = Vector((px, py, pz)) + n_dir * ext
        base_p = Vector((px, py, pz)) - n_dir * 0.022
        crest_rings.append([
            (base_p.x - 0.012, base_p.y, base_p.z),
            (top_p.x - 0.005, top_p.y, top_p.z),
            (top_p.x + 0.005, top_p.y, top_p.z),
            (base_p.x + 0.012, base_p.y, base_p.z),
        ])
    b.add_loft(crest_rings, MAT_ARMOR, closed_caps=(True, True), smooth=False)

    # 6. Cheek Pivot Roundels + Dark Gorget Neck Sleeve
    for sx in (-1.0, 1.0):
        b.add_cylinder_limb(
            (sx * 0.095, -0.012, 1.572),
            (sx * 0.108, -0.012, 1.572),
            0.024, 0.020, 8, 2, MAT_RUST, smooth=False,
        )
    b.add_cylinder_limb((0.0, -0.005, 1.40), (0.0, -0.01, 1.51), 0.068, 0.064, 12, 3, MAT_RUST, smooth=True, cavity=0.6)


def _build_crimson_scarf(b: KnightMeshBuilder):
    """Unified draped crimson neck cowl + pleated chest scarf with subtle jagged hem (no awkward square hole)."""
    segs = 20
    # 1. Thick neck-collar cowl with layered crescent folds
    collar_rings = []
    for r_i, (z, rx, ry_f, ry_b, y_c) in enumerate([
        (1.365, 0.168, 0.158, 0.145, -0.005),
        (1.408, 0.175, 0.166, 0.152, -0.010),
        (1.452, 0.158, 0.152, 0.142, -0.010),
        (1.488, 0.118, 0.115, 0.112, -0.006),
    ]):
        ring = []
        for i in range(segs):
            ang = (2.0 * math.pi * i) / segs
            sx, fy = math.sin(ang), math.cos(ang)
            fold = 0.008 * math.sin(ang * 6.0 + r_i * 0.8)
            ry = ry_f if fy >= 0 else ry_b
            x = sx * (rx + fold)
            y = y_c - fy * (ry + fold)
            if fy > 0.25 and r_i in (1, 2):
                y -= 0.015 * fy
            ring.append((x, y, z))
        collar_rings.append(ring)
    b.add_loft(collar_rings, MAT_CLOAK, closed_caps=(True, True), smooth=True)

    # 2. Draped front chest bib strictly proud in front of cuirass keel (zero steel poke-through!)
    cols = 13
    rows = 6
    xs = [-0.175 + 0.350 * (c / (cols - 1)) for c in range(cols)]
    bot_zs = [1.318, 1.275, 1.300, 1.232, 1.276, 1.206, 1.252, 1.216, 1.270, 1.236, 1.294, 1.262, 1.322]
    grid = []
    for r in range(rows):
        t = r / (rows - 1)
        row_pts = []
        for c in range(cols):
            u = (c / (cols - 1)) * 2.0 - 1.0
            x = xs[c] * (0.94 + 0.06 * t)
            z_top = 1.438 - 0.030 * (u ** 2)
            z = z_top * (1.0 - t) + bot_zs[c] * t
            # Breastplate front keel reaches ~ -0.184 around center chest; stay -0.020..-0.035 in front of it!
            chest_surface = -0.182 + 0.072 * (u ** 2)
            crescent_drape = -0.018 - 0.012 * math.sin(t * math.pi) * (1.0 - 0.4 * u ** 2)
            pleat = 0.006 * math.cos(c * 1.55) * math.sin(t * math.pi * 0.85)
            y = chest_surface + crescent_drape + pleat
            row_pts.append((x, y, z))
        grid.append(row_pts)
    b.add_thick_shell(grid, 0.014, MAT_CLOAK, smooth=True, normal_sign=1.0)


def _build_torso_belt_pelvis(b: KnightMeshBuilder):
    """Sculpted V-tapered breastplate, overlapping abdominal lames, leather belt + pewter buckle + straps, pelvis."""
    segs = 18
    # 1. Breastplate (Chest)
    chest_rings = [
        (1.115, 0.172, 0.132, 0.118, 0.020),
        (1.195, 0.198, 0.150, 0.132, 0.026),
        (1.290, 0.222, 0.158, 0.138, 0.024),
        (1.375, 0.205, 0.138, 0.125, 0.012),
        (1.418, 0.145, 0.112, 0.105, 0.005),
    ]
    rings = []
    for z, rx, ry_f, ry_b, keel in chest_rings:
        ring = []
        for i in range(segs):
            ang = (2.0 * math.pi * i) / segs
            sx, fy = math.sin(ang), math.cos(ang)
            x = sx * rx
            ry = ry_f if fy >= 0.0 else ry_b
            y = -fy * ry
            if fy > 0.3:
                y -= keel * ((fy - 0.3) / 0.7) ** 1.3
            z_mod = z - (0.028 * ((fy - 0.4) / 0.6) if (z < 1.13 and fy > 0.4) else 0.0)
            ring.append((x, y, z_mod))
        rings.append(ring)
    b.add_loft(rings, MAT_ARMOR, closed_caps=(True, True), smooth=True)

    # 2. Overlapping Abdominal Fauld Lames
    for z_bot, z_top, rx_b, rx_t, ry_f, ry_b in [
        (1.032, 1.125, 0.162, 0.174, 0.130, 0.114),
        (0.942, 1.040, 0.166, 0.164, 0.128, 0.112),
    ]:
        lame_rings = []
        for z, rx, s in [(z_bot, rx_b, 1.02), (z_top, rx_t, 0.98)]:
            ring = []
            for i in range(segs):
                ang = (2.0 * math.pi * i) / segs
                sx, fy = math.sin(ang), math.cos(ang)
                ry = (ry_f if fy >= 0.0 else ry_b) * s
                y = -fy * ry - (0.012 * max(0.0, fy))
                z_dip = z - (0.016 * max(0.0, fy) if z == z_bot else 0.0)
                ring.append((sx * rx * s, y, z_dip))
            lame_rings.append(ring)
        b.add_loft(lame_rings, MAT_ARMOR, closed_caps=(True, True), smooth=True)

    # 3. Leather Belt + Pewter/Brass Buckle + 4 Straps
    belt_rings = []
    for z in (0.888, 0.954):
        ring = []
        for i in range(segs):
            ang = (2.0 * math.pi * i) / segs
            sx, fy = math.sin(ang), math.cos(ang)
            y = -fy * (0.136 if fy >= 0 else 0.120)
            z_dip = z - 0.012 * max(0.0, fy)
            ring.append((sx * 0.178, y, z_dip))
        belt_rings.append(ring)
    b.add_loft(belt_rings, MAT_LEATHER, closed_caps=(True, True), smooth=False)

    b.add_box((0.0, -0.144, 0.912), (0.072, 0.022, 0.072), MAT_GOLD, bevel_width=0.005, smooth=False)
    b.add_box((0.0, -0.150, 0.912), (0.036, 0.016, 0.042), MAT_LEATHER, smooth=False)
    b.add_box((-0.010, -0.155, 0.912), (0.026, 0.012, 0.010), MAT_GOLD, smooth=False)

    for sx in (-1.0, 1.0):
        for x_off, rot_z in [(0.095, -10.0), (0.165, -26.0)]:
            x = sx * x_off
            y = -0.126 + 0.035 * (x_off / 0.18)
            b.add_box((x, y, 0.855), (0.026, 0.022, 0.095), MAT_LEATHER, rot_deg=(8.0, 0.0, rot_z * sx), smooth=False)
            b.add_rivet((x, y - 0.012, 0.875), (0.0, -1.0, 0.0), 0.008, MAT_GOLD)

    # 4. Dark Armored Pelvis
    pelvis_rings = [
        (0.715, 0.065, 0.085, 0.085),
        (0.790, 0.138, 0.118, 0.112),
        (0.892, 0.162, 0.124, 0.115),
    ]
    p_rings = []
    for z, rx, ry_f, ry_b in pelvis_rings:
        ring = []
        for i in range(segs):
            ang = (2.0 * math.pi * i) / segs
            sx, fy = math.sin(ang), math.cos(ang)
            y = -fy * (ry_f if fy >= 0 else ry_b)
            ring.append((sx * rx, y, z))
        p_rings.append(ring)
    b.add_loft(p_rings, MAT_RUST, closed_caps=(True, True), smooth=True)


def _build_pauldrons(b: KnightMeshBuilder):
    """
    Full heavy layered steel pauldrons wrapping cleanly around front, outer, and back of the shoulder:
    1. Upright curved inner neck-guard (haute-piece) hugging the crimson scarf
    2. Full spherical-bell main dome covering X=0.18..0.46, Z=1.22..1.43 so the sleeve top sits cleanly inside
    3. Lower overlapping flared shoulder band wrapping front, outer, and back around upper arm (Z=1.15..1.25)
    """
    for sx in (-1.0, 1.0):
        # 1. Upright Inner Neck-Guard Ridge (Haute-Piece)
        hp_grid = []
        for z, inset in [(1.355, 0.0), (1.425, 0.008), (1.462, 0.018)]:
            row = []
            for theta in [-1.05, -0.52, 0.0, 0.52, 1.05]:
                x = sx * (0.196 + inset + 0.012 * math.cos(theta))
                y = math.sin(theta) * 0.125
                z_peak = z - 0.030 * (theta ** 2)
                row.append((x, y, z_peak))
            hp_grid.append(row)
        b.add_thick_shell(hp_grid, 0.018, MAT_ARMOR, smooth=True, normal_sign=-sx)

        # 2. Full Domed Shoulder Shell wrapping all the way around front (-Y) -> outer (sx*X) -> back (+Y)
        sh_cx, sh_cy, sh_cz = sx * 0.295, 0.0, 1.300
        cap_grid = []
        r_count, c_count = 6, 11
        for r in range(r_count):
            phi = 0.005 + (r / (r_count - 1)) * 2.055  # 0.005 (closed top crown!) -> 2.06 (lower skirt)
            row = []
            for c in range(c_count):
                # Azimuth around shoulder: -130 deg (front-inner) -> 0 deg (outer) -> +130 deg (back-inner)
                theta = math.radians(-130.0 + (c / (c_count - 1)) * 260.0)
                flare = 0.018 if r == r_count - 1 else 0.0
                rad_xy = 0.160 + flare
                rad_z = 0.138
                dx = math.sin(phi) * math.cos(theta) * rad_xy
                dy = math.sin(phi) * math.sin(theta) * (rad_xy * 0.94)
                dz = math.cos(phi) * rad_z
                ridge = 0.012 * max(0.0, 1.0 - abs(theta) * 1.2) * math.sin(min(math.pi, phi))
                px = sh_cx + sx * (dx + ridge * math.sin(phi * 0.7))
                py = sh_cy + dy
                pz = sh_cz + dz + ridge * max(0.0, math.cos(phi * 0.6))
                row.append((px, py, pz))
            cap_grid.append(row)
        b.add_thick_shell(cap_grid, 0.018, MAT_ARMOR, smooth=True, normal_sign=sx)

        # Rivets along front, outer, and back rim of main dome
        for c_i in (1, 3, 5, 7, 9):
            rp = Vector(cap_grid[-1][c_i])
            theta = math.radians(-130.0 + (c_i / (c_count - 1)) * 260.0)
            n_out = Vector((sx * math.cos(theta), math.sin(theta), 0.18)).normalized()
            b.add_rivet(rp + n_out * 0.011 + Vector((0.0, 0.0, 0.018)), n_out, 0.0085, MAT_RUST)

        # 3. Lower Flared Articulated Lame wrapping front-outer-back around upper bicep (Z = 1.15 .. 1.25)
        lame_grid = []
        for r, (z_val, rad_xy) in enumerate([(1.248, 0.138), (1.168, 0.156)]):
            row = []
            for c in range(c_count):
                theta = math.radians(-122.0 + (c / (c_count - 1)) * 244.0)
                px = sx * 0.308 + sx * math.cos(theta) * rad_xy
                py = math.sin(theta) * (rad_xy * 0.88) - 0.008
                pz = z_val - 0.014 * (1.0 - abs(math.cos(theta)))
                row.append((px, py, pz))
            lame_grid.append(row)
        b.add_thick_shell(lame_grid, 0.015, MAT_ARMOR, smooth=True, normal_sign=sx)


def _build_tassets(b: KnightMeshBuilder):
    """Curved 2-lame armored hip tassets with distinct stepped plate overlap, dark border trim, and rivets."""
    for sx in (-1.0, 1.0):
        # Upper and lower stepped tasset plates hugging outer-front thighs
        for lame_i, (z_top, z_bot, r_top, r_bot, out_off, mat_rim) in enumerate([
            (0.882, 0.778, 0.172, 0.190, 0.006, MAT_RUST),
            (0.790, 0.654, 0.184, 0.206, 0.000, MAT_RUST),
        ]):
            grid = []
            for r, (z, rad) in enumerate([(z_top, r_top), (z_bot, r_bot)]):
                row = []
                for c in range(5):
                    ang = math.radians(24.0 + c * 22.0)  # 24 -> 112 deg
                    x = sx * (0.042 + math.sin(ang) * (rad + out_off))
                    y = -math.cos(ang) * ((rad + out_off) * 0.80) - 0.016
                    z_corner = z - (0.016 if (r == 1 and c in (1, 2)) else 0.0)
                    row.append((x, y, z_corner))
                grid.append(row)
            b.add_thick_shell(grid, 0.015, MAT_ARMOR, smooth=False, normal_sign=sx)
            # Bottom dark iron border lip on lower lame
            if lame_i == 1:
                trim_grid = [
                    [tuple(Vector(p) + Vector((0.0, 0.0, 0.020))) for p in grid[1]],
                    [tuple(Vector(p) + Vector((sx * 0.003, -0.003, 0.0))) for p in grid[1]],
                ]
                b.add_thick_shell(trim_grid, 0.018, mat_rim, smooth=False, normal_sign=sx)
            for c_r in (0, 4):
                p = Vector(grid[1][c_r])
                n = Vector((sx * 0.7, -0.7, 0.0)).normalized()
                b.add_rivet(p + n * 0.010 + Vector((0, 0, 0.020)), n, 0.0075, MAT_RUST)


def _build_arm_and_gauntlet(b: KnightMeshBuilder, sx: float):
    """Padded olive sleeve + bicep band + contoured elbow couter + flared vambrace + articulated gauntlet."""
    sh = Vector((sx * 0.295, 0.0, 1.32))
    el = Vector((sx * 0.395, -0.05, 1.03))
    wr = Vector((sx * 0.440, -0.20, 0.86))

    # 1. Padded Olive-Brown Under-Sleeve (tucked cleanly under pauldron dome)
    b.add_cylinder_limb(sh, el, 0.068, 0.058, 12, 5, MAT_LEATHER, smooth=True, sleeve=1.0)

    # Curved steel bicep band + leather strap hugging sleeve snugly
    b.add_cylinder_limb(sh.lerp(el, 0.45), sh.lerp(el, 0.62), 0.068, 0.066, 12, 2, MAT_ARMOR, smooth=True)
    b.add_cylinder_limb(sh.lerp(el, 0.61), sh.lerp(el, 0.69), 0.065, 0.064, 12, 2, MAT_LEATHER, smooth=False, sleeve=1.0)

    # 2. Compact Cupped Elbow Couter hugging outer-back elbow cleanly
    b.add_box(
        (el.x + sx * 0.022, el.y + 0.024, el.z),
        (0.068, 0.072, 0.078),
        MAT_ARMOR,
        rot_deg=(18.0, -12.0 * sx, -18.0 * sx),
        taper=(0.78, 0.78),
        bevel_width=0.014,
        smooth=True,
    )

    # 3. Flared Steel Vambrace
    def vambrace_prof(t, r):
        if t < 0.16:
            flare = 1.25 - t * 1.45
        elif t > 0.88:
            flare = 0.94 + (t - 0.88) * 1.0
        else:
            flare = 1.0
        return (r * flare * 1.05, r * flare * 0.96)

    b.add_cylinder_limb(
        el.lerp(wr, 0.04),
        wr,
        0.068,
        0.054,
        12,
        5,
        MAT_ARMOR,
        profile_fn=vambrace_prof,
        smooth=True,
    )
    b.add_cylinder_limb(el.lerp(wr, 0.88), wr, 0.058, 0.056, 12, 2, MAT_RUST, smooth=False)

    # 4. Articulated Armored Gauntlet Fist wrapping grip at (sx*0.440, -0.210, 0.858)
    palm_c = Vector((sx * 0.440, -0.210, 0.858))
    b.add_box(
        (palm_c.x + sx * 0.036, palm_c.y - 0.008, palm_c.z + 0.008),
        (0.036, 0.082, 0.066),
        MAT_ARMOR,
        rot_deg=(-12.0, 10.0 * sx, 8.0 * sx),
        bevel_width=0.009,
        smooth=True,
    )
    b.add_box(
        (palm_c.x + sx * 0.008, palm_c.y - 0.025, palm_c.z - 0.032),
        (0.068, 0.078, 0.042),
        MAT_ARMOR,
        rot_deg=(-14.0, 0.0, 0.0),
        bevel_width=0.008,
        smooth=True,
    )
    b.add_box(
        (palm_c.x - sx * 0.024, palm_c.y - 0.012, palm_c.z - 0.008),
        (0.028, 0.068, 0.046),
        MAT_RUST,
        rot_deg=(-10.0, 0.0, 0.0),
        bevel_width=0.006,
        smooth=True,
    )
    b.add_box(
        (palm_c.x - sx * 0.006, palm_c.y - 0.026, palm_c.z + 0.032),
        (0.042, 0.056, 0.028),
        MAT_ARMOR,
        rot_deg=(-20.0, -14.0 * sx, -12.0 * sx),
        bevel_width=0.006,
        smooth=True,
    )


def _build_legs_and_boots(b: KnightMeshBuilder):
    """Thigh cuisses, winged poleyn knees, keeled greaves, and segmented sabaton boots flat at Z=0."""
    for sx in (-1.0, 1.0):
        hip = Vector((sx * 0.155, 0.0, 0.85))
        knee = Vector((sx * 0.155, -0.025, 0.49))
        ankle = Vector((sx * 0.155, 0.0, 0.11))

        # 1. Thigh under-padding + spherical knee joint sphere + curved front steel cuisse
        b.add_cylinder_limb(hip, knee - Vector((0, 0, 0.035)), 0.082, 0.066, 12, 5, MAT_RUST, smooth=True)
        b.add_rivet(knee, (0.0, -1.0, 0.0), 0.066, MAT_RUST)
        cuisse_grid = []
        for z, rad in [(0.78, 0.078), (0.63, 0.074), (0.485, 0.065)]:
            row = []
            for c in range(5):
                ang = math.radians(-58.0 + c * 29.0)
                px = sx * 0.155 + math.sin(ang) * rad
                py = -0.012 - math.cos(ang) * rad * 0.98
                row.append((px, py, z))
            cuisse_grid.append(row)
        b.add_thick_shell(cuisse_grid, 0.013, MAT_ARMOR, smooth=True, normal_sign=1.0)

        # 2. Poleyn Knee Guard (domed pentagonal cap + central ridge + outer side wing)
        b.add_box(
            (sx * 0.155, -0.082, 0.492),
            (0.112, 0.074, 0.128),
            MAT_ARMOR,
            taper=(0.76, 0.78),
            bevel_width=0.018,
            smooth=True,
        )
        b.add_box(
            (sx * 0.155, -0.112, 0.494),
            (0.036, 0.035, 0.110),
            MAT_ARMOR,
            rot_deg=(10.0, 0.0, 0.0),
            taper=(0.65, 0.70),
            bevel_width=0.008,
            smooth=False,
        )
        b.add_box(
            (sx * 0.215, -0.040, 0.490),
            (0.038, 0.098, 0.104),
            MAT_ARMOR,
            rot_deg=(0.0, 12.0 * sx, 14.0 * sx),
            bevel_width=0.012,
            smooth=True,
        )

        # 3. Tapered Greaves (Shin Armor smoothly meeting knee joint ball)
        def greave_prof(t, r):
            knee_tuck = 0.92 + 0.08 * min(1.0, t / 0.16)
            calf = 1.0 + 0.14 * math.sin(t * math.pi)
            return (r * knee_tuck * calf * 0.94, r * knee_tuck * calf * 1.06)

        b.add_cylinder_limb(
            knee,
            ankle,
            0.074,
            0.056,
            12,
            6,
            MAT_ARMOR,
            profile_fn=greave_prof,
            smooth=True,
        )
        b.add_box(
            (sx * 0.155, -0.068, 0.295),
            (0.032, 0.038, 0.310),
            MAT_ARMOR,
            rot_deg=(-4.0, 0.0, 0.0),
            taper=(0.82, 0.88),
            bevel_width=0.008,
            smooth=False,
        )

        # 4. Segmented Sabatons flat at Z = 0.00
        b.add_box(
            (sx * 0.155, -0.058, 0.013),
            (0.118, 0.268, 0.026),
            MAT_RUST,
            taper=(0.94, 0.96),
            bevel_width=0.006,
            smooth=False,
            grime=0.8,
        )
        b.add_box(
            (sx * 0.155, 0.015, 0.068),
            (0.114, 0.130, 0.095),
            MAT_ARMOR,
            bevel_width=0.012,
            smooth=True,
            grime=0.4,
        )
        for lame_y, lame_z, lame_w, lame_l, lame_h, rx in [
            (-0.042, 0.078, 0.112, 0.068, 0.078, 22.0),
            (-0.096, 0.058, 0.110, 0.072, 0.066, 14.0),
            (-0.152, 0.040, 0.102, 0.082, 0.054, 6.0),
        ]:
            b.add_box(
                (sx * 0.155, lame_y, lame_z),
                (lame_w, lame_l, lame_h),
                MAT_ARMOR,
                rot_deg=(rx, 0.0, 0.0),
                taper=(0.86, 0.88),
                bevel_width=0.012,
                smooth=True,
                grime=0.5,
            )


def _build_tattered_cape(b: KnightMeshBuilder):
    """Long crimson cape with deep vertical pleats, jagged asymmetric hem, and small realistic 1-quad slits."""
    cols = 17
    rows = 14
    bot_zs = [
        0.295, 0.220, 0.280, 0.335, 0.210, 0.265,
        0.315, 0.245, 0.290, 0.200, 0.270, 0.325,
        0.230, 0.285, 0.340, 0.240, 0.305,
    ]

    grid = []
    for r in range(rows):
        t = r / (rows - 1)
        row_pts = []
        half_w = 0.215 + t * 0.225
        for c in range(cols):
            u = (c / (cols - 1)) * 2.0 - 1.0
            x = u * half_w
            z_top = 1.385 - 0.025 * (u ** 2)
            z = z_top * (1.0 - t) + bot_zs[c] * t
            base_y = 0.155 + t * 0.175 - 0.042 * (u ** 2) * (1.0 - 0.35 * t)
            fold = 0.026 * math.sin(c * 1.45 + 0.4) * (0.30 + 0.70 * t)
            y = base_y + fold
            row_pts.append((x, y, z))
        grid.append(row_pts)

    # Punch 2 small delicate slit holes near bottom corners (1 quad each)
    skip_quads = {(11, 12), (10, 3)}
    all_verts, _ = b.add_thick_shell(grid, 0.012, MAT_CLOAK, smooth=True, normal_sign=-1.0, skip_quads=skip_quads)
    for v in all_verts:
        if v.co.z < 0.60:
            v[b.grime_layer] = max(0.0, min(1.0, (0.60 - v.co.z) / 0.42))


def _build_shield(b: KnightMeshBuilder):
    """Curved medieval heater shield with raised riveted border and leather/wood forearm grip on +X left arm."""
    s_center = Vector((0.525, -0.145, 0.915))
    s_rot = Euler((math.radians(-6.0), math.radians(10.0), math.radians(-50.0)), 'XYZ').to_matrix()

    def to_world(lx, ly, lz):
        p = s_rot @ Vector((lx, ly, lz)) + s_center
        return (p.x, p.y, p.z)

    rows, cols = 7, 7
    zs = [0.30, 0.21, 0.10, -0.02, -0.14, -0.24, -0.32]
    half_widths = [0.225, 0.235, 0.222, 0.195, 0.145, 0.082, 0.014]
    plate_grid = []
    for r in range(rows):
        z = zs[r]
        hw = half_widths[r]
        row = []
        for c in range(cols):
            u = (c / (cols - 1)) * 2.0 - 1.0
            x = u * hw
            z_arch = z + (0.024 * (1.0 - u ** 2) if r == 0 else 0.0)
            y_curve = 0.058 * (u ** 2) - 0.015
            row.append(to_world(x, y_curve, z_arch))
        plate_grid.append(row)
    b.add_thick_shell(plate_grid, 0.020, MAT_ARMOR, smooth=True, normal_sign=1.0)

    rim_rings = []
    perim = [
        (-0.228, 0.305), (-0.115, 0.322), (0.0, 0.328), (0.115, 0.322), (0.228, 0.305),
        (0.240, 0.210), (0.226, 0.100), (0.198, -0.020), (0.148, -0.140), (0.085, -0.245),
        (0.0, -0.332),
        (-0.085, -0.245), (-0.148, -0.140), (-0.198, -0.020), (-0.226, 0.100), (-0.240, 0.210),
    ]
    for thickness_off, scale_out in [(0.008, 0.84), (-0.014, 1.02)]:
        ring = []
        for px, pz in perim:
            sx = px * scale_out
            sz = pz * (0.92 if scale_out < 1.0 else 1.02)
            u = sx / 0.240
            sy = 0.058 * (u ** 2) - 0.015 - thickness_off
            ring.append(to_world(sx, sy, sz))
        rim_rings.append(ring)

    inner_r, outer_r = rim_rings[0], rim_rings[1]
    n_p = len(inner_r)
    for idx in range(n_p):
        nidx = (idx + 1) % n_p
        seg_grid = [
            [inner_r[idx], inner_r[nidx]],
            [outer_r[idx], outer_r[nidx]],
        ]
        b.add_thick_shell(seg_grid, 0.018, MAT_RUST, smooth=False, normal_sign=1.0)

    rivet_locs = [
        (-0.20, 0.28), (-0.10, 0.30), (0.0, 0.305), (0.10, 0.30), (0.20, 0.28),
        (0.205, 0.12), (0.165, -0.04), (0.105, -0.18), (0.0, -0.295),
        (-0.105, -0.18), (-0.165, -0.04), (-0.205, 0.12),
    ]
    n_world = s_rot @ Vector((0.0, -1.0, 0.0))
    for rx, rz in rivet_locs:
        u = rx / 0.240
        ry = 0.058 * (u ** 2) - 0.025
        b.add_rivet(to_world(rx, ry, rz), n_world, 0.0085, MAT_RUST)

    grip_p = Vector((0.442, -0.208, 0.860))
    b.add_cylinder_limb(grip_p - Vector((0, 0, 0.095)), grip_p + Vector((0, 0, 0.095)), 0.018, 0.018, 8, 2, MAT_LEATHER, smooth=False)
    shield_inner = Vector(to_world(-0.04, 0.008, -0.02))
    b.add_cylinder_limb(grip_p, shield_inner, 0.015, 0.018, 6, 2, MAT_LEATHER, smooth=False)
    strap_pos = Vector((0.448, -0.120, 0.945))
    b.add_box(strap_pos, (0.088, 0.048, 0.032), MAT_LEATHER, rot_deg=(0.0, 0.0, -25.0), smooth=False)


def _build_broadsword(b: KnightMeshBuilder):
    """
    Medieval notched broadsword held in Right Gauntlet:
      Grip center exact at (-0.440, -0.210, 0.860), pointing forward along -Y
      so animate_core_characters.py extracts sword_iron.glb cleanly (+Z upright).
    """
    gx, gy, gz = -0.440, -0.210, 0.860

    # 1. Flared Steel Wedge Pommel
    pom_rings = [
        [(gx - 0.016, gy + 0.138, gz - 0.014), (gx + 0.016, gy + 0.138, gz - 0.014),
         (gx + 0.016, gy + 0.138, gz + 0.014), (gx - 0.016, gy + 0.138, gz + 0.014)],
        [(gx - 0.030, gy + 0.105, gz - 0.020), (gx + 0.030, gy + 0.105, gz - 0.020),
         (gx + 0.030, gy + 0.105, gz + 0.020), (gx - 0.030, gy + 0.105, gz + 0.020)],
        [(gx - 0.016, gy + 0.078, gz - 0.015), (gx + 0.016, gy + 0.078, gz - 0.015),
         (gx + 0.016, gy + 0.078, gz + 0.015), (gx - 0.016, gy + 0.078, gz + 0.015)],
    ]
    b.add_loft(pom_rings, MAT_GOLD, closed_caps=(True, True), smooth=False, sword=1.0)

    # 2. Ribbed Brown Leather Grip
    b.add_cylinder_limb(
        (gx, gy + 0.080, gz),
        (gx, gy - 0.075, gz),
        0.019, 0.021, 8, 5, MAT_LEATHER, smooth=True, sword=1.0,
    )
    for ring_y in (gy + 0.04, gy, gy - 0.04):
        b.add_cylinder_limb((gx, ring_y + 0.005, gz), (gx, ring_y - 0.005, gz), 0.023, 0.023, 8, 2, MAT_GOLD, smooth=False, sword=1.0)

    # 3. Sleek Medieval Crossguard with flared tips
    guard_y = gy - 0.095  # -0.305
    b.add_box((gx, guard_y, gz), (0.255, 0.028, 0.026), MAT_GOLD, bevel_width=0.004, smooth=False, sword=1.0)
    for sx in (-1.0, 1.0):
        b.add_box((gx + sx * 0.128, guard_y, gz), (0.026, 0.036, 0.034), MAT_GOLD, bevel_width=0.004, smooth=False, sword=1.0)

    # 4. Broad Double-Edged Blade with Diamond Ridge + Real Battle Notches
    blade_profile = [
        (-0.108, 0.050, 0.014, 0.000, 0.000),
        (-0.275, 0.048, 0.013, 0.000, 0.000),
        (-0.310, 0.048, 0.013, 0.018, 0.000),
        (-0.345, 0.046, 0.013, 0.000, 0.000),
        (-0.560, 0.044, 0.012, 0.000, 0.000),
        (-0.595, 0.043, 0.012, 0.000, 0.016),
        (-0.630, 0.042, 0.012, 0.000, 0.000),
        (-0.820, 0.039, 0.011, 0.015, 0.000),
        (-0.850, 0.038, 0.010, 0.000, 0.000),
        (-0.960, 0.034, 0.009, 0.000, 0.000),
        (-1.100, 0.002, 0.002, 0.000, 0.000),
    ]
    blade_rings = []
    for y_off, hwx, htz, nl, nr in blade_profile:
        yy = gy + y_off
        blade_rings.append([
            (gx - hwx + nl, yy, gz),
            (gx,            yy, gz + htz),
            (gx + hwx - nr, yy, gz),
            (gx,            yy, gz - htz),
        ])
    b.add_loft(blade_rings, MAT_BLADE, closed_caps=(True, True), smooth=False, sword=1.0)


# =============================================================================
# Cycles Painterly Shader & UV-Baked Texture Pipeline
# =============================================================================

def _create_painterly_bake_material(name, config):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    emit.inputs["Strength"].default_value = 1.0
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    geom = nt.nodes.new("ShaderNodeNewGeometry")

    # 1. Painterly two-octave mottled base color
    noise_low = nt.nodes.new("ShaderNodeTexNoise")
    noise_low.inputs["Scale"].default_value = config["noise_scale"]
    noise_low.inputs["Detail"].default_value = 8.0
    noise_low.inputs["Roughness"].default_value = 0.68
    nt.links.new(tex_coord.outputs["Object"], noise_low.inputs["Vector"])

    noise_fine = nt.nodes.new("ShaderNodeTexNoise")
    noise_fine.inputs["Scale"].default_value = config["noise_scale"] * 3.2
    noise_fine.inputs["Detail"].default_value = 5.0
    noise_fine.inputs["Roughness"].default_value = 0.72
    nt.links.new(tex_coord.outputs["Object"], noise_fine.inputs["Vector"])

    mix_noise = nt.nodes.new("ShaderNodeMath")
    mix_noise.operation = 'MULTIPLY_ADD'
    mix_noise.inputs[1].default_value = 0.55
    nt.links.new(noise_low.outputs["Fac"], mix_noise.inputs[0])

    fine_scale = nt.nodes.new("ShaderNodeMath")
    fine_scale.operation = 'MULTIPLY'
    fine_scale.inputs[1].default_value = 0.45
    nt.links.new(noise_fine.outputs["Fac"], fine_scale.inputs[0])
    nt.links.new(fine_scale.outputs["Value"], mix_noise.inputs[2])

    mix_base = nt.nodes.new("ShaderNodeMix")
    mix_base.data_type = 'RGBA'
    mix_base.inputs["A"].default_value = (*config["base_dark"], 1.0)
    mix_base.inputs["B"].default_value = (*config["base_light"], 1.0)
    nt.links.new(mix_noise.outputs["Value"], mix_base.inputs["Factor"])
    cur_col = mix_base.outputs["Result"]

    # 2. Strong Ambient Occlusion cavity darkening
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 16
    ao.inputs["Distance"].default_value = config["ao_dist"]
    nt.links.new(cur_col, ao.inputs["Color"])

    ao_ramp = nt.nodes.new("ShaderNodeValToRGB")
    ao_ramp.color_ramp.elements[0].position = 0.22
    ao_ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    ao_ramp.color_ramp.elements[1].position = 0.88
    ao_ramp.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
    nt.links.new(ao.outputs["AO"], ao_ramp.inputs["Fac"])

    mix_ao = nt.nodes.new("ShaderNodeMix")
    mix_ao.data_type = 'RGBA'
    mix_ao.inputs["A"].default_value = (*config["cavity_color"], 1.0)
    nt.links.new(ao_ramp.outputs["Color"], mix_ao.inputs["Factor"])
    nt.links.new(cur_col, mix_ao.inputs["B"])
    cur_col = mix_ao.outputs["Result"]

    # 3. Crisp Bevel Edge Highlights
    if config.get("edge_amount", 0.0) > 0.0:
        bevel = nt.nodes.new("ShaderNodeBevel")
        bevel.samples = 4
        bevel.inputs["Radius"].default_value = config.get("bevel_radius", 0.015)

        dot_n = nt.nodes.new("ShaderNodeVectorMath")
        dot_n.operation = 'DOT_PRODUCT'
        nt.links.new(geom.outputs["Normal"], dot_n.inputs[0])
        nt.links.new(bevel.outputs["Normal"], dot_n.inputs[1])

        inv_dot = nt.nodes.new("ShaderNodeMath")
        inv_dot.operation = 'SUBTRACT'
        inv_dot.inputs[0].default_value = 1.0
        nt.links.new(dot_n.outputs["Value"], inv_dot.inputs[1])

        edge_ramp = nt.nodes.new("ShaderNodeValToRGB")
        edge_ramp.color_ramp.elements[0].position = 0.012
        edge_ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
        edge_ramp.color_ramp.elements[1].position = 0.20
        edge_ramp.color_ramp.elements[1].color = (config["edge_amount"], config["edge_amount"], config["edge_amount"], 1.0)
        nt.links.new(inv_dot.outputs["Value"], edge_ramp.inputs["Fac"])

        mix_edge = nt.nodes.new("ShaderNodeMix")
        mix_edge.data_type = 'RGBA'
        mix_edge.inputs["B"].default_value = (*config["edge_color"], 1.0)
        nt.links.new(edge_ramp.outputs["Color"], mix_edge.inputs["Factor"])
        nt.links.new(cur_col, mix_edge.inputs["A"])
        cur_col = mix_edge.outputs["Result"]

    # 4. Prominent Targeted Rust Patina
    if config.get("rust_amount", 0.0) > 0.0:
        noise_rust = nt.nodes.new("ShaderNodeTexNoise")
        noise_rust.inputs["Scale"].default_value = 13.0
        noise_rust.inputs["Detail"].default_value = 8.0
        noise_rust.inputs["Roughness"].default_value = 0.72
        nt.links.new(tex_coord.outputs["Object"], noise_rust.inputs["Vector"])

        inv_ao = nt.nodes.new("ShaderNodeMath")
        inv_ao.operation = 'SUBTRACT'
        inv_ao.inputs[0].default_value = 1.0
        nt.links.new(ao.outputs["AO"], inv_ao.inputs[1])

        rust_mix_val = nt.nodes.new("ShaderNodeMath")
        rust_mix_val.operation = 'ADD'
        nt.links.new(noise_rust.outputs["Fac"], rust_mix_val.inputs[0])

        ao_boost = nt.nodes.new("ShaderNodeMath")
        ao_boost.operation = 'MULTIPLY'
        ao_boost.inputs[1].default_value = 0.50
        nt.links.new(inv_ao.outputs["Value"], ao_boost.inputs[0])
        nt.links.new(ao_boost.outputs["Value"], rust_mix_val.inputs[1])

        rust_ramp = nt.nodes.new("ShaderNodeValToRGB")
        rust_ramp.color_ramp.elements[0].position = 0.62
        rust_ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
        rust_ramp.color_ramp.elements[1].position = 0.84
        rust_ramp.color_ramp.elements[1].color = (config["rust_amount"], config["rust_amount"], config["rust_amount"], 1.0)
        nt.links.new(rust_mix_val.outputs["Value"], rust_ramp.inputs["Fac"])

        mix_rust = nt.nodes.new("ShaderNodeMix")
        mix_rust.data_type = 'RGBA'
        mix_rust.inputs["B"].default_value = (*config["rust_color"], 1.0)
        nt.links.new(rust_ramp.outputs["Color"], mix_rust.inputs["Factor"])
        nt.links.new(cur_col, mix_rust.inputs["A"])
        cur_col = mix_rust.outputs["Result"]

    # 5. Diagonal Battle Scratches
    if config.get("scratch_amount", 0.0) > 0.0:
        mapping = nt.nodes.new("ShaderNodeMapping")
        mapping.inputs["Rotation"].default_value = (0.35, 0.72, 0.25)
        mapping.inputs["Scale"].default_value = (3.5, 48.0, 4.0)
        nt.links.new(tex_coord.outputs["Object"], mapping.inputs["Vector"])

        n_scratch = nt.nodes.new("ShaderNodeTexNoise")
        n_scratch.inputs["Scale"].default_value = 7.5
        n_scratch.inputs["Detail"].default_value = 4.0
        nt.links.new(mapping.outputs["Vector"], n_scratch.inputs["Vector"])

        n_mask = nt.nodes.new("ShaderNodeTexNoise")
        n_mask.inputs["Scale"].default_value = 5.0
        n_mask.inputs["Detail"].default_value = 2.0
        nt.links.new(tex_coord.outputs["Object"], n_mask.inputs["Vector"])

        sc_ramp = nt.nodes.new("ShaderNodeValToRGB")
        sc_ramp.color_ramp.elements[0].position = 0.69
        sc_ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
        sc_ramp.color_ramp.elements[1].position = 0.76
        sc_ramp.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
        nt.links.new(n_scratch.outputs["Fac"], sc_ramp.inputs["Fac"])

        mk_ramp = nt.nodes.new("ShaderNodeValToRGB")
        mk_ramp.color_ramp.elements[0].position = 0.50
        mk_ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
        mk_ramp.color_ramp.elements[1].position = 0.68
        mk_ramp.color_ramp.elements[1].color = (config["scratch_amount"], config["scratch_amount"], config["scratch_amount"], 1.0)
        nt.links.new(n_mask.outputs["Fac"], mk_ramp.inputs["Fac"])

        sc_mul = nt.nodes.new("ShaderNodeMath")
        sc_mul.operation = 'MULTIPLY'
        nt.links.new(sc_ramp.outputs["Color"], sc_mul.inputs[0])
        nt.links.new(mk_ramp.outputs["Color"], sc_mul.inputs[1])

        mix_sc = nt.nodes.new("ShaderNodeMix")
        mix_sc.data_type = 'RGBA'
        mix_sc.inputs["B"].default_value = (*config["scratch_color"], 1.0)
        nt.links.new(sc_mul.outputs["Value"], mix_sc.inputs["Factor"])
        nt.links.new(cur_col, mix_sc.inputs["A"])
        cur_col = mix_sc.outputs["Result"]

    # 6. Grime attribute darkening
    attr_grime = nt.nodes.new("ShaderNodeAttribute")
    attr_grime.attribute_name = "grime_mask"
    mix_grime = nt.nodes.new("ShaderNodeMix")
    mix_grime.data_type = 'RGBA'
    mix_grime.inputs["B"].default_value = (0.045, 0.028, 0.024, 1.0)
    nt.links.new(attr_grime.outputs["Fac"], mix_grime.inputs["Factor"])
    nt.links.new(cur_col, mix_grime.inputs["A"])
    cur_col = mix_grime.outputs["Result"]

    # 7. Sleeve attribute tint
    if name == MAT_LEATHER:
        attr_slv = nt.nodes.new("ShaderNodeAttribute")
        attr_slv.attribute_name = "sleeve_mask"
        mix_slv = nt.nodes.new("ShaderNodeMix")
        mix_slv.data_type = 'RGBA'
        mix_slv.inputs["B"].default_value = (0.068, 0.066, 0.045, 1.0)
        nt.links.new(attr_slv.outputs["Fac"], mix_slv.inputs["Factor"])
        nt.links.new(cur_col, mix_slv.inputs["A"])
        cur_col = mix_slv.outputs["Result"]

    # 8. Cavity mask override (pitch-dark helmet interior behind visor & breather slots)
    attr_cav = nt.nodes.new("ShaderNodeAttribute")
    attr_cav.attribute_name = "cavity_mask"
    mix_cav = nt.nodes.new("ShaderNodeMix")
    mix_cav.data_type = 'RGBA'
    mix_cav.inputs["B"].default_value = (0.005, 0.005, 0.006, 1.0)
    nt.links.new(attr_cav.outputs["Fac"], mix_cav.inputs["Factor"])
    nt.links.new(cur_col, mix_cav.inputs["A"])
    cur_col = mix_cav.outputs["Result"]

    nt.links.new(cur_col, emit.inputs["Color"])
    return mat


SHADER_CONFIGS = {
    MAT_ARMOR: {
        "res": 1024,
        "base_dark": (0.042, 0.047, 0.056),
        "base_light": (0.145, 0.158, 0.176),
        "cavity_color": (0.010, 0.011, 0.013),
        "edge_color": (0.410, 0.440, 0.475),
        "edge_amount": 0.84,
        "bevel_radius": 0.016,
        "rust_color": (0.215, 0.075, 0.028),
        "rust_amount": 0.82,
        "scratch_color": (0.480, 0.510, 0.545),
        "scratch_amount": 0.85,
        "noise_scale": 20.0,
        "ao_dist": 0.24,
        "roughness": 0.70,
        "metallic": 0.40,
    },
    MAT_CLOAK: {
        "res": 1024,
        "base_dark": (0.165, 0.030, 0.032),
        "base_light": (0.360, 0.068, 0.070),
        "cavity_color": (0.045, 0.010, 0.011),
        "edge_color": (0.440, 0.105, 0.100),
        "edge_amount": 0.45,
        "bevel_radius": 0.012,
        "rust_amount": 0.0,
        "scratch_amount": 0.0,
        "noise_scale": 24.0,
        "ao_dist": 0.26,
        "roughness": 0.94,
        "metallic": 0.0,
    },
    MAT_RUST: {
        "res": 512,
        "base_dark": (0.022, 0.022, 0.026),
        "base_light": (0.056, 0.054, 0.058),
        "cavity_color": (0.008, 0.008, 0.010),
        "edge_color": (0.145, 0.140, 0.150),
        "edge_amount": 0.36,
        "bevel_radius": 0.014,
        "rust_color": (0.150, 0.055, 0.024),
        "rust_amount": 0.16,
        "scratch_amount": 0.0,
        "noise_scale": 22.0,
        "ao_dist": 0.18,
        "roughness": 0.80,
        "metallic": 0.28,
    },
    MAT_LEATHER: {
        "res": 512,
        "base_dark": (0.068, 0.040, 0.025),
        "base_light": (0.145, 0.088, 0.052),
        "cavity_color": (0.020, 0.012, 0.008),
        "edge_color": (0.215, 0.140, 0.088),
        "edge_amount": 0.45,
        "bevel_radius": 0.010,
        "rust_amount": 0.0,
        "scratch_amount": 0.0,
        "noise_scale": 24.0,
        "ao_dist": 0.16,
        "roughness": 0.84,
        "metallic": 0.04,
    },
    MAT_GOLD: {
        "res": 512,
        "base_dark": (0.115, 0.092, 0.068),
        "base_light": (0.245, 0.205, 0.155),
        "cavity_color": (0.032, 0.026, 0.020),
        "edge_color": (0.440, 0.390, 0.310),
        "edge_amount": 0.62,
        "bevel_radius": 0.010,
        "rust_color": (0.160, 0.072, 0.032),
        "rust_amount": 0.38,
        "scratch_amount": 0.0,
        "noise_scale": 20.0,
        "ao_dist": 0.14,
        "roughness": 0.56,
        "metallic": 0.58,
    },
    MAT_BLADE: {
        "res": 512,
        "base_dark": (0.120, 0.132, 0.148),
        "base_light": (0.260, 0.280, 0.305),
        "cavity_color": (0.030, 0.034, 0.042),
        "edge_color": (0.680, 0.715, 0.750),
        "edge_amount": 0.88,
        "bevel_radius": 0.012,
        "rust_color": (0.170, 0.068, 0.030),
        "rust_amount": 0.28,
        "scratch_color": (0.580, 0.610, 0.640),
        "scratch_amount": 0.62,
        "noise_scale": 22.0,
        "ao_dist": 0.14,
        "roughness": 0.44,
        "metallic": 0.72,
    },
}


def unwrap_and_bake_textures(joined_obj, materials):
    """Unwraps each material slot independently to [0,1] and bakes lossless painterly EMIT maps via Cycles."""
    bpy.context.view_layer.objects.active = joined_obj
    bpy.ops.object.select_all(action='DESELECT')
    joined_obj.select_set(True)

    bpy.ops.object.mode_set(mode='EDIT')
    for idx in range(len(materials)):
        bpy.ops.mesh.select_all(action='DESELECT')
        joined_obj.active_material_index = idx
        bpy.ops.object.material_slot_select()
        bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.025)
    bpy.ops.object.mode_set(mode='OBJECT')

    baked_images = {}
    for mat in materials:
        cfg = SHADER_CONFIGS[mat.name]
        res = cfg["res"]
        img = bpy.data.images.new(f"tex_{mat.name}", width=res, height=res, alpha=False)
        img.colorspace_settings.name = 'sRGB'
        nt = mat.node_tree
        tex_node = nt.nodes.new("ShaderNodeTexImage")
        tex_node.image = img
        tex_node.select = True
        nt.nodes.active = tex_node
        baked_images[mat.name] = img

    scene = bpy.context.scene
    prev_engine = scene.render.engine
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 16
    scene.render.bake.margin = 4
    bpy.ops.object.bake(type='EMIT', use_clear=True)
    scene.render.engine = prev_engine

    for mat in materials:
        img = baked_images[mat.name]
        img.pack()
        cfg = SHADER_CONFIGS[mat.name]
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        tex.interpolation = 'Linear'
        bsdf.inputs["Roughness"].default_value = cfg["roughness"]
        bsdf.inputs["Metallic"].default_value = cfg["metallic"]
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])


# =============================================================================
# Mesh Splitting & Assembly
# =============================================================================

def _split_by_part_id(joined_obj):
    part_names = {0: "KnightBody", 1: "ShieldLeft", 2: "WeaponRight"}
    results = {}

    bm_src = bmesh.new()
    bm_src.from_mesh(joined_obj.data)

    for pid, pname in part_names.items():
        bm = bm_src.copy()
        p_lay = bm.verts.layers.int.get("part_id")
        to_del = [f for f in bm.faces if any(v[p_lay] != pid for v in f.verts)]
        if to_del:
            bmesh.ops.delete(bm, geom=to_del, context='FACES')
        for v in [v for v in bm.verts if not v.link_faces]:
            bm.verts.remove(v)
        used_mats = sorted({f.material_index for f in bm.faces})
        remap = {old_i: new_i for new_i, old_i in enumerate(used_mats)}
        for f in bm.faces:
            f.material_index = remap[f.material_index]

        mesh = bpy.data.meshes.new(pname + "_Mesh")
        bm.to_mesh(mesh)
        bm.free()
        for old_i in used_mats:
            mesh.materials.append(joined_obj.data.materials[old_i])
        obj = bpy.data.objects.new(pname, mesh)
        bpy.context.collection.objects.link(obj)
        results[pname] = obj

    bm_src.free()
    bpy.data.objects.remove(joined_obj, do_unlink=True)
    return results


def build_knight_raw_parts():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials = [_create_painterly_bake_material(name, SHADER_CONFIGS[name]) for name in ALL_MAT_NAMES]

    b_body = KnightMeshBuilder("KnightBody", materials)
    _build_helmet(b_body)
    _build_crimson_scarf(b_body)
    _build_torso_belt_pelvis(b_body)
    _build_pauldrons(b_body)
    _build_tassets(b_body)
    _build_arm_and_gauntlet(b_body, sx=1.0)
    _build_legs_and_boots(b_body)
    _build_tattered_cape(b_body)
    obj_body = b_body.finalize_object()

    b_shield = KnightMeshBuilder("ShieldLeft", materials)
    _build_shield(b_shield)
    obj_shield = b_shield.finalize_object()

    b_wep = KnightMeshBuilder("WeaponRight", materials)
    _build_arm_and_gauntlet(b_wep, sx=-1.0)
    _build_broadsword(b_wep)
    obj_wep = b_wep.finalize_object()

    for obj, pid in [(obj_body, 0), (obj_shield, 1), (obj_wep, 2)]:
        attr = obj.data.attributes.new(name="part_id", type='INT', domain='POINT')
        attr.data.foreach_set("value", [pid] * len(obj.data.vertices))

    bpy.ops.object.select_all(action='DESELECT')
    for o in (obj_body, obj_shield, obj_wep):
        o.select_set(True)
    bpy.context.view_layer.objects.active = obj_body
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = "HeroKnight_BakeTemp"

    unwrap_and_bake_textures(joined, materials)
    return _split_by_part_id(joined)


def export_raw_hero_glb(parts, out_path):
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    rot_z_180 = Matrix.Rotation(math.pi, 3, 'Z')
    copies = []
    for pname in ("KnightBody", "ShieldLeft", "WeaponRight"):
        src = parts[pname]
        cp = src.copy()
        cp.data = src.data.copy()
        cp.name = pname
        bpy.context.collection.objects.link(cp)
        bm = bmesh.new()
        bm.from_mesh(cp.data)
        bmesh.ops.rotate(bm, cent=(0.0, 0.0, 0.0), matrix=rot_z_180, verts=bm.verts)
        bm.to_mesh(cp.data)
        bm.free()
        cp.data.update()
        copies.append(cp)

    bpy.ops.object.select_all(action='DESELECT')
    for cp in copies:
        cp.select_set(True)
    bpy.context.view_layer.objects.active = copies[0]
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_animations=False,
    )
    for cp in copies:
        bpy.data.objects.remove(cp, do_unlink=True)
    print(f"[OK] Exported raw hero_player.glb -> {out_path}")


def create_rigged_showcase_and_glbs(raw_glb_path, anim_glb_path, blend_path):
    """Runs Dreadvault's rigger/animator, exports hero_player_anim.glb & sword_iron.glb, and saves rigged hero_knight_model.blend."""
    if HERE not in sys.path:
        sys.path.insert(0, HERE)
    from animate_expansion import export_animated_glb
    from animate_core_characters import process_hero_player
    from generate_biped_animations import (
        BONE_MAP,
        begin_clean_action,
        build_bone_lookup,
        key_resolved_bones,
        pose_bone,
        reset_pose as reset_biped_pose,
    )

    arm_obj, mesh_obj = process_hero_player(raw_glb_path)
    export_animated_glb(arm_obj, mesh_obj, anim_glb_path, def_bones_only=True)
    tracks = [t.name for t in arm_obj.animation_data.nla_tracks]
    print(f"[OK] Exported {anim_glb_path} | bones={len(arm_obj.data.bones)} | nla_tracks={tracks}")

    # Attach Sword_Iron cleanly via SwordSocket_Weapon_R inside right gauntlet palm
    sword_glb_path = os.path.join(PROJECT_ROOT, "assets", "models", "weapons", "sword_iron.glb")
    bpy.ops.import_scene.gltf(filepath=sword_glb_path)
    sword_obj = [o for o in bpy.context.scene.objects if o.type == 'MESH' and o != mesh_obj][0]
    sword_obj.name = "Sword_Iron"

    sock = bpy.data.objects.new("SwordSocket_Weapon_R", None)
    sock.empty_display_size = 0.08
    bpy.context.collection.objects.link(sock)
    sock.parent = arm_obj
    sock.parent_type = 'BONE'
    sock.parent_bone = "Weapon_R"
    sock.location = (0.0, -arm_obj.data.bones["Weapon_R"].length, 0.0)
    sock.rotation_euler = (0.0, 0.0, 0.0)

    sword_obj.parent = sock
    sword_obj.rotation_mode = 'XYZ'
    sword_obj.location = (0.0, 0.0, 0.0)
    sword_obj.rotation_euler = (math.radians(-90.0), math.radians(-22.0), 0.0)

    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 960

    world = bpy.data.worlds.new("DarkStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.025, 0.025, 0.028, 1.0)
        bg.inputs[1].default_value = 1.0

    def add_light(name, ltype, loc, rot_deg, energy, color=(1.0, 1.0, 1.0), size=2.0):
        ld = bpy.data.lights.new(name, type=ltype)
        ld.energy = energy
        ld.color = color
        if ltype == 'AREA':
            ld.size = size
        lo = bpy.data.objects.new(name, ld)
        lo.location = loc
        lo.rotation_euler = [math.radians(a) for a in rot_deg]
        scene.collection.objects.link(lo)
        return lo

    add_light("KeyLight", 'AREA', (-2.4, -2.6, 2.7), (52.0, 0.0, -40.0), 190.0, (1.0, 0.96, 0.92), 2.4)
    add_light("FillLight", 'AREA', (2.6, -1.8, 1.5), (68.0, 0.0, 52.0), 85.0, (0.76, 0.82, 0.95), 2.8)
    add_light("BackLight", 'AREA', (0.4, 3.0, 2.0), (-60.0, 0.0, 180.0), 140.0, (0.98, 0.92, 0.86), 2.4)

    cam_data = bpy.data.cameras.new("ConceptCam")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("ConceptCam", cam_data)
    cam_obj.location = Vector((-2.15, -3.85, 1.25))
    direction = Vector((0.0, -0.05, 0.88)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    # Apply Concept_Pose matching imagenes/mvp/Dark_knight_holding_sword_and_1db4891d.jpg
    arm_obj.animation_data.use_nla = False
    lookup = build_bone_lookup(arm_obj, BONE_MAP)
    begin_clean_action(arm_obj, "Concept_Pose", 30)
    reset_biped_pose(arm_obj)
    pose_bone(arm_obj, lookup, "Hips", rx_deg=2.0, rz_deg=-6.0, loc=(0.0, 0.0, -0.03))
    pose_bone(arm_obj, lookup, "Spine", rx_deg=2.0, rz_deg=2.0)
    pose_bone(arm_obj, lookup, "Chest", rx_deg=2.0, rz_deg=2.0)
    pose_bone(arm_obj, lookup, "Neck", rx_deg=-2.0)
    pose_bone(arm_obj, lookup, "Head", rx_deg=2.0, rz_deg=-4.0)
    pose_bone(arm_obj, lookup, "Shoulder_R", ry_deg=4.0, rz_deg=-4.0)
    pose_bone(arm_obj, lookup, "Arm_R", rx_deg=12.0, ry_deg=18.0)
    pose_bone(arm_obj, lookup, "Forearm_R", rx_deg=-10.0)
    pose_bone(arm_obj, lookup, "Hand_R", rx_deg=48.0, ry_deg=-20.0, rz_deg=-24.0)
    pose_bone(arm_obj, lookup, "Shoulder_L", ry_deg=-4.0, rz_deg=4.0)
    pose_bone(arm_obj, lookup, "Arm_L", rx_deg=-4.0, ry_deg=-14.0, rz_deg=4.0)
    pose_bone(arm_obj, lookup, "Forearm_L", rx_deg=-16.0, ry_deg=-8.0)
    pose_bone(arm_obj, lookup, "Cape", rx_deg=8.0)
    pose_bone(arm_obj, lookup, "IK_Foot_L", loc=(0.03, -0.04, 0.0), rz_deg=8.0)
    pose_bone(arm_obj, lookup, "IK_Foot_R", loc=(-0.03, 0.05, 0.0), rz_deg=-6.0)
    key_resolved_bones(arm_obj, lookup, 1, {})
    scene.frame_set(1)
    bpy.context.view_layer.update()

    os.makedirs(os.path.dirname(blend_path), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"[OK] Saved rigged hero_knight_model.blend -> {blend_path}")


def main():
    parts = build_knight_raw_parts()
    raw_glb = os.path.join(PROJECT_ROOT, "blender", "raw_glb", "characters", "hero_player.glb")
    export_raw_hero_glb(parts, raw_glb)

    anim_glb = os.path.join(PROJECT_ROOT, "assets", "models", "characters", "hero_player_anim.glb")
    blend_path = os.path.join(PROJECT_ROOT, "blender", "scenes", "hero_knight_model.blend")
    create_rigged_showcase_and_glbs(raw_glb, anim_glb, blend_path)


if __name__ == "__main__":
    main()
