extends Node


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
	tw.tween_property(lbl, "scale", Vector3(1.25, 1.25, 1.25) if is_big else Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "global_position", target_pos, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.35).set_delay(0.38)
	tw.chain().tween_callback(lbl.queue_free)


func spawn_burst(world_pos: Vector3, color: Color, count: int = 8, spread: float = 1.6, shard_size: float = 0.13) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null:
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
	if root_node == null:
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
	if root_node == null:
		return
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.78
	torus.outer_radius = 1.0
	torus.rings = 16
	torus.ring_segments = 6
	ring.mesh = torus

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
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


func spawn_telegraph_zone(world_pos: Vector3, radius: float, duration: float) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null:
		return
	var disc: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 0.03
	cyl.radial_segments = 20
	disc.mesh = cyl

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.16, 0.10, 0.12)
	disc.material_override = mat
	root_node.add_child(disc)
	disc.global_position = Vector3(world_pos.x, 0.06, world_pos.z)
	disc.scale = Vector3(0.2, 1.0, 0.2)

	var tw: Tween = disc.create_tween()
	tw.set_parallel(true)
	tw.tween_property(disc, "scale", Vector3(radius, 1.0, radius), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.42, duration)
	tw.chain().tween_callback(disc.queue_free)


func spawn_dash_ghost(world_pos: Vector3, yaw: float) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null:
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


func spawn_rising_motes(world_pos: Vector3, color: Color, count: int = 12, height: float = 2.4) -> void:
	var root_node: Node = _get_fx_parent()
	if root_node == null:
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
