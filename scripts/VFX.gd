extends Node

# Particle budget guards: skip low-priority ambient FX when the scene is crowded.
const CROWD_LOW: int = 760
const CROWD_HIGH: int = 1100

var _rim_shader: Shader = null


func _ready() -> void:
	_rim_shader = Shader.new()
	_rim_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;

uniform vec4 rim_color : source_color = vec4(1.0, 0.25, 0.08, 1.0);
uniform float rim_power : hint_range(0.5, 6.0) = 2.1;
uniform float pulse_speed : hint_range(0.0, 30.0) = 18.0;
uniform float intensity : hint_range(0.0, 4.0) = 1.4;

void fragment() {
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, rim_power);
	float pulse = 0.72 + 0.28 * sin(TIME * pulse_speed);
	ALBEDO = rim_color.rgb * intensity;
	ALPHA = clamp((fresnel * 0.95 + 0.02) * pulse * rim_color.a, 0.0, 1.0);
}
"""


func create_rim_overlay(color: Color, rim_power: float = 2.8, pulse_speed: float = 18.0, intensity: float = 1.55) -> ShaderMaterial:
	var smat: ShaderMaterial = ShaderMaterial.new()
	smat.shader = _rim_shader
	smat.set_shader_parameter("rim_color", color)
	smat.set_shader_parameter("rim_power", rim_power)
	smat.set_shader_parameter("pulse_speed", pulse_speed)
	smat.set_shader_parameter("intensity", intensity)
	return smat


func _is_crowded(low_priority: bool) -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return true
	return tree.get_node_count() > (CROWD_LOW if low_priority else CROWD_HIGH)


func spawn_floating_text(world_pos: Vector3, text: String, color: Color = Color.WHITE, is_big: bool = false) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null:
		return
	var lbl: Label3D = Label3D.new()
	lbl.text = text
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = color
	lbl.font_size = 56 if is_big else 40
	lbl.outline_size = 12 if is_big else 8
	lbl.pixel_size = 0.0085
	root_node.add_child(lbl)
	lbl.global_position = world_pos + Vector3(randf_range(-0.3, 0.3), 1.65, randf_range(-0.3, 0.3))
	lbl.scale = Vector3(0.4, 0.4, 0.4)

	var target_pos: Vector3 = lbl.global_position + Vector3(randf_range(-0.45, 0.45), 1.35 if is_big else 0.95, randf_range(-0.45, 0.45))
	var tw: Tween = lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "scale", Vector3(1.4, 1.4, 1.4) if is_big else Vector3(1.05, 1.05, 1.05), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "global_position", target_pos, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.35).set_delay(0.38)
	tw.chain().tween_callback(lbl.queue_free)


func spawn_burst(world_pos: Vector3, color: Color, count: int = 8, spread: float = 1.6, shard_size: float = 0.13) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null or _is_crowded(false):
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(shard_size, shard_size, shard_size)

	for i: int in range(count):
		var shard: MeshInstance3D = MeshInstance3D.new()
		shard.mesh = box
		shard.material_override = mat
		root_node.add_child(shard)
		shard.global_position = world_pos + Vector3(randf_range(-0.22, 0.22), randf_range(0.2, 0.9), randf_range(-0.22, 0.22))
		shard.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var peak: Vector3 = shard.global_position + Vector3(randf_range(-spread, spread), randf_range(0.35, 1.35), randf_range(-spread, spread))
		var end_pos: Vector3 = Vector3(peak.x + randf_range(-0.3, 0.3), maxf(0.06, world_pos.y), peak.z + randf_range(-0.3, 0.3))
		var dur: float = randf_range(0.24, 0.42)
		var tw: Tween = shard.create_tween()
		tw.set_parallel(true)
		tw.tween_property(shard, "global_position", peak, dur * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(shard, "rotation", shard.rotation + Vector3(4.0, 5.0, 3.0), dur)
		tw.chain().set_parallel(true)
		tw.tween_property(shard, "global_position", end_pos, dur * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(shard, "scale", Vector3.ZERO, dur * 0.55)
		tw.chain().tween_callback(shard.queue_free)


func spawn_dust(world_pos: Vector3, color: Color = Color(0.52, 0.48, 0.44, 0.55), count: int = 4) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null or _is_crowded(true):
		return
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 0.14
	sph.height = 0.24
	sph.radial_segments = 6
	sph.rings = 4

	for i: int in range(count):
		var puff: MeshInstance3D = MeshInstance3D.new()
		puff.mesh = sph
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color
		puff.material_override = mat
		root_node.add_child(puff)
		puff.global_position = world_pos + Vector3(randf_range(-0.22, 0.22), 0.1, randf_range(-0.22, 0.22))
		puff.scale = Vector3(0.45, 0.35, 0.45)
		var target: Vector3 = puff.global_position + Vector3(randf_range(-0.55, 0.55), randf_range(0.25, 0.65), randf_range(-0.55, 0.55))
		var tw: Tween = puff.create_tween()
		tw.set_parallel(true)
		tw.tween_property(puff, "global_position", target, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(puff, "scale", Vector3(1.5, 1.2, 1.5), 0.34)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.34)
		tw.chain().tween_callback(puff.queue_free)


func spawn_ring(world_pos: Vector3, color: Color, max_radius: float = 2.8, duration: float = 0.32) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null or _is_crowded(false):
		return
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.78
	torus.outer_radius = 1.0
	torus.rings = 20
	torus.ring_segments = 6
	ring.mesh = torus

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = color
	ring.material_override = mat
	root_node.add_child(ring)
	ring.global_position = Vector3(world_pos.x, 0.12, world_pos.z)
	ring.scale = Vector3(0.25, 0.35, 0.25)

	var tw: Tween = ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(max_radius, 0.25, max_radius), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, duration)
	tw.chain().tween_callback(ring.queue_free)


func spawn_slam_impact(world_pos: Vector3, color: Color, radius: float = 3.2) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null:
		return
	# Scorching ground flash disc + expanding double shockwave + rock/ember debris
	var disc: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 0.03
	cyl.radial_segments = 24
	disc.mesh = cyl
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color.r, color.g, color.b, 0.55)
	disc.material_override = mat
	root_node.add_child(disc)
	disc.global_position = Vector3(world_pos.x, 0.08, world_pos.z)
	disc.scale = Vector3(radius * 0.45, 1.0, radius * 0.45)

	var tw: Tween = disc.create_tween()
	tw.set_parallel(true)
	tw.tween_property(disc, "scale", Vector3(radius * 1.05, 1.0, radius * 1.05), 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.36).set_delay(0.06)
	tw.chain().tween_callback(disc.queue_free)

	spawn_ring(world_pos, color, radius * 1.15, 0.34)
	spawn_ring(world_pos, Color(1.0, 0.85, 0.55, 0.7), radius * 0.75, 0.24)
	spawn_burst(world_pos, color, 12, radius * 0.65, 0.14)
	spawn_dust(world_pos, Color(0.55, 0.46, 0.40, 0.65), 6)


func spawn_enemy_slash(world_pos: Vector3, yaw: float, color: Color, radius: float = 1.9, tilt_deg: float = 12.0) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null or _is_crowded(false):
		return
	var slash: MeshInstance3D = MeshInstance3D.new()
	var segs: int = 18
	var verts: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()
	var idx: PackedInt32Array = PackedInt32Array()
	var a0: float = deg_to_rad(-55.0)
	var a1: float = deg_to_rad(55.0)
	for i: int in range(segs + 1):
		var s: float = float(i) / float(segs)
		var ang: float = lerpf(a0, a1, s)
		var width: float = lerpf(0.04, 0.52, pow(s, 0.75))
		var d: Vector3 = Vector3(sin(ang), 0.0, -cos(ang))
		verts.append(d * radius)
		verts.append(d * (radius - width))
		var a: float = pow(s, 1.5)
		cols.append(Color(1.0, 1.0, 1.0, a))
		cols.append(Color(1.0, 1.0, 1.0, 0.0))
	for i: int in range(segs):
		var b: int = i * 2
		idx.append(b)
		idx.append(b + 1)
		idx.append(b + 2)
		idx.append(b + 1)
		idx.append(b + 3)
		idx.append(b + 2)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var am: ArrayMesh = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	slash.mesh = am

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = color
	slash.material_override = mat
	slash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_node.add_child(slash)
	slash.global_position = world_pos + Vector3(0.0, 1.05, 0.0)
	slash.rotation_degrees = Vector3(0.0, rad_to_deg(yaw) + 62.0, tilt_deg)

	var tw: Tween = slash.create_tween()
	tw.set_parallel(true)
	tw.tween_property(slash, "rotation_degrees:y", rad_to_deg(yaw) - 62.0, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.14).set_delay(0.06)
	tw.chain().tween_callback(slash.queue_free)


func spawn_aim_line(start_pos: Vector3, dir: Vector3, length: float, color: Color, duration: float) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null or _is_crowded(false):
		return
	var flat: Vector3 = Vector3(dir.x, 0.0, dir.z).normalized()
	if flat.length_squared() < 0.001:
		return
	var actual_len: float = length
	var origin: Vector3 = Vector3(start_pos.x, 1.15, start_pos.z) + flat * 0.5
	if root_node is Node3D:
		var space: PhysicsDirectSpaceState3D = (root_node as Node3D).get_world_3d().direct_space_state
		if space != null:
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + flat * length, 1)
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				actual_len = clampf(origin.distance_to(hit["position"] as Vector3), 0.5, length)
	var line: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.05, 0.03, actual_len)
	line.mesh = box
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = color
	line.material_override = mat
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_node.add_child(line)
	line.global_position = origin + flat * (actual_len * 0.5)
	line.rotation.y = atan2(-flat.x, -flat.z)

	var tw: Tween = line.create_tween()
	tw.set_parallel(true)
	tw.tween_property(line, "scale:x", 0.25, maxf(duration, 0.1))
	tw.tween_property(mat, "albedo_color:a", 0.75, maxf(duration * 0.85, 0.08))
	tw.chain().tween_property(mat, "albedo_color:a", 0.0, 0.08)
	tw.chain().tween_callback(line.queue_free)


func spawn_summon_beam(world_pos: Vector3, color: Color) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null:
		return
	var beam: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.28
	cyl.bottom_radius = 0.48
	cyl.height = 5.5
	cyl.radial_segments = 14
	beam.mesh = cyl
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color.r, color.g, color.b, 0.78)
	beam.material_override = mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_node.add_child(beam)
	beam.global_position = Vector3(world_pos.x, 2.75, world_pos.z)
	beam.scale = Vector3(0.3, 1.0, 0.3)

	var tw: Tween = beam.create_tween()
	tw.set_parallel(true)
	tw.tween_property(beam, "scale", Vector3(1.25, 1.0, 1.25), 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.42).set_delay(0.10)
	tw.chain().tween_callback(beam.queue_free)
	spawn_ring(world_pos, color, 2.0, 0.42)


func spawn_telegraph_zone(world_pos: Vector3, radius: float, duration: float) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null:
		return
	var base_pos: Vector3 = Vector3(world_pos.x, 0.06, world_pos.z)

	var edge: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.94
	torus.outer_radius = 1.0
	torus.rings = 40
	torus.ring_segments = 4
	edge.mesh = torus
	var edge_mat: StandardMaterial3D = StandardMaterial3D.new()
	edge_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	edge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge_mat.albedo_color = Color(1.0, 0.30, 0.14, 0.35)
	edge.material_override = edge_mat
	root_node.add_child(edge)
	edge.global_position = base_pos + Vector3(0.0, 0.03, 0.0)
	edge.scale = Vector3(radius, 0.5, radius)

	var disc: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 0.03
	cyl.radial_segments = 28
	disc.mesh = cyl
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.16, 0.10, 0.10)
	disc.material_override = mat
	root_node.add_child(disc)
	disc.global_position = base_pos
	disc.scale = Vector3(0.15, 1.0, 0.15)

	var dur: float = maxf(duration, 0.1)
	var tw: Tween = disc.create_tween()
	tw.set_parallel(true)
	tw.tween_property(disc, "scale", Vector3(radius, 1.0, radius), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(mat, "albedo_color:a", 0.30, dur)
	tw.tween_property(edge_mat, "albedo_color:a", 0.95, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().set_parallel(true)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.12)
	tw.tween_property(edge_mat, "albedo_color:a", 0.0, 0.12)
	tw.chain().tween_callback(disc.queue_free)
	tw.tween_callback(edge.queue_free)


func spawn_dash_ghost(world_pos: Vector3, yaw: float) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null or _is_crowded(true):
		return
	var ghost: MeshInstance3D = MeshInstance3D.new()
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = 0.36
	cap.height = 1.55
	ghost.mesh = cap

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.45, 0.72, 1.0, 0.45)
	ghost.material_override = mat
	root_node.add_child(ghost)
	ghost.global_position = world_pos + Vector3(0.0, 0.85, 0.0)
	ghost.rotation.y = yaw

	var tw: Tween = ghost.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.24)
	tw.tween_property(ghost, "scale", Vector3(0.85, 1.05, 0.85), 0.24)
	tw.chain().tween_callback(ghost.queue_free)


func spawn_silhouette(source: Node3D, color: Color, duration: float = 0.26) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null or source == null or not is_instance_valid(source) or _is_crowded(true):
		return
	var ghost: Node3D = source.duplicate() as Node3D
	if ghost == null:
		return
	root_node.add_child(ghost)
	ghost.global_transform = source.global_transform

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ghostify(ghost, mat)

	var tw: Tween = ghost.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mat, "albedo_color:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ghost, "scale", ghost.scale * 0.9, duration)
	tw.chain().tween_callback(ghost.queue_free)


func _ghostify(node: Node, mat: StandardMaterial3D) -> void:
	for child: Node in node.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_override = mat
		_ghostify(child, mat)


func spawn_slash_hit(world_pos: Vector3, hit_dir: Vector3, color: Color, big: bool = false) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null or _is_crowded(false):
		return
	var flat_dir: Vector3 = Vector3(hit_dir.x, 0.0, hit_dir.z)
	if flat_dir.length_squared() < 0.001:
		flat_dir = Vector3.FORWARD
	flat_dir = flat_dir.normalized()
	var yaw: float = atan2(-flat_dir.x, -flat_dir.z)
	var center: Vector3 = world_pos + Vector3(0.0, 1.0, 0.0)

	var streak_count: int = 3 if big else 2
	for i: int in range(streak_count):
		var streak: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(1.0, 0.045, 0.08)
		streak.mesh = box
		var smat: StandardMaterial3D = StandardMaterial3D.new()
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		smat.albedo_color = color.lightened(0.35 if i == 0 else 0.0)
		streak.material_override = smat
		root_node.add_child(streak)
		streak.global_position = center
		streak.rotation = Vector3(0.0, yaw + randf_range(-0.25, 0.25), (-0.9 + 0.9 * float(i)) + randf_range(-0.2, 0.2))
		streak.scale = Vector3(0.25, 1.0, 1.0)
		var length: float = (3.1 if big else 2.2) * (1.0 - 0.18 * float(i))
		var tws: Tween = streak.create_tween()
		tws.set_parallel(true)
		tws.tween_property(streak, "scale", Vector3(length, 1.0, 1.0), 0.09).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tws.tween_property(smat, "albedo_color:a", 0.0, 0.16).set_delay(0.03)
		tws.chain().tween_callback(streak.queue_free)

	var core: MeshInstance3D = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 0.22
	sph.height = 0.44
	sph.radial_segments = 10
	sph.rings = 6
	core.mesh = sph
	var cmat: StandardMaterial3D = StandardMaterial3D.new()
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cmat.albedo_color = Color(1.0, 0.95, 0.80, 0.9)
	core.material_override = cmat
	root_node.add_child(core)
	core.global_position = center
	core.scale = Vector3(0.5, 0.5, 0.5)
	var twc: Tween = core.create_tween()
	twc.set_parallel(true)
	twc.tween_property(core, "scale", Vector3(2.4, 2.4, 2.4) if big else Vector3(1.7, 1.7, 1.7), 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	twc.tween_property(cmat, "albedo_color:a", 0.0, 0.12)
	twc.chain().tween_callback(core.queue_free)


func spawn_rising_motes(world_pos: Vector3, color: Color, count: int = 12, height: float = 2.4) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null or _is_crowded(count <= 3):
		return
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.09, 0.09, 0.09)

	for i: int in range(count):
		var mote: MeshInstance3D = MeshInstance3D.new()
		mote.mesh = box
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = color
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 2.4
		mote.material_override = mat
		root_node.add_child(mote)
		mote.global_position = world_pos + Vector3(randf_range(-0.6, 0.6), randf_range(0.2, 0.8), randf_range(-0.6, 0.6))
		var dur: float = randf_range(0.55, 1.05)
		var end_pos: Vector3 = mote.global_position + Vector3(randf_range(-0.4, 0.4), height + randf_range(-0.4, 0.5), randf_range(-0.4, 0.4))
		var tw: Tween = mote.create_tween()
		tw.set_parallel(true)
		tw.tween_property(mote, "global_position", end_pos, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(mote, "rotation", Vector3(3.0, 4.0, 2.0), dur)
		tw.tween_property(mat, "albedo_color:a", 0.0, dur * 0.5).set_delay(dur * 0.5)
		tw.chain().tween_callback(mote.queue_free)


func _get_fx_parent() -> Node:
	var tree: SceneTree = get_tree()
	if tree == null or tree.current_scene == null:
		return null
	return tree.current_scene
