class_name BiomeHazard
extends Node3D

@export var kind: String = "poison_vent"  # "poison_vent", "magma_fissure", "void_obelisk"

var _cycle_timer: float = 0.0
var _cycle_period: float = 4.8
var _warn_duration: float = 1.25
var _active_duration: float = 1.35
var _phase: int = 0  # 0 idle, 1 telegraph, 2 erupting
var _target_pos: Vector3 = Vector3.ZERO
var _eff_depth: int = 1

var _crystal_node: Node3D = null
var _glow_light: OmniLight3D = null
var _glow_mat: StandardMaterial3D = null
var _tick_accum: float = 0.0


func configure(p_kind: String, p_depth: int = 1, phase_offset: float = 0.0) -> void:
	kind = p_kind
	_eff_depth = maxi(p_depth, 1)
	_cycle_timer = phase_offset
	if is_inside_tree():
		_rebuild_visuals()


func _ready() -> void:
	if kind == "magma_fissure":
		_cycle_period = 4.5
		_warn_duration = 1.25
		_active_duration = 0.90
	elif kind == "void_obelisk":
		_cycle_period = 4.4 if GameManager.nightmare_mode else 5.6
		_warn_duration = 1.35
		_active_duration = 0.35
	else:
		_cycle_period = 4.8
		_warn_duration = 1.15
		_active_duration = 1.45
	_rebuild_visuals()


func _rebuild_visuals() -> void:
	for ch: Node in get_children():
		ch.queue_free()
	_crystal_node = null
	_glow_light = null
	_glow_mat = null

	var glb_map: Dictionary = {
		"poison_vent": "res://assets/models/props/prop_poison_vent_tile.glb",
		"magma_fissure": "res://assets/models/props/prop_magma_vent_tile.glb",
		"void_obelisk": "res://assets/models/props/prop_void_obelisk.glb",
	}
	var glb_path: String = str(glb_map.get(kind, ""))
	if not glb_path.is_empty() and ResourceLoader.exists(glb_path):
		var sc: PackedScene = load(glb_path) as PackedScene
		if sc != null:
			var inst: Node3D = sc.instantiate() as Node3D
			add_child(inst)
			_crystal_node = inst
	else:
		_build_procedural_mesh()

	_glow_light = OmniLight3D.new()
	_glow_light.omni_range = 5.0
	_glow_light.position = Vector3(0.0, 1.8 if kind == "void_obelisk" else 0.45, 0.0)
	match kind:
		"magma_fissure":
			_glow_light.light_color = Color(1.0, 0.44, 0.14, 1.0)
			_glow_light.light_energy = 1.2
		"void_obelisk":
			_glow_light.light_color = Color(0.76, 0.34, 1.0, 1.0)
			_glow_light.light_energy = 1.5
		_:
			_glow_light.light_color = Color(0.28, 0.96, 0.44, 1.0)
			_glow_light.light_energy = 1.1
	add_child(_glow_light)

	if kind == "void_obelisk":
		var sb: StaticBody3D = StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bx: BoxShape3D = BoxShape3D.new()
		bx.size = Vector3(0.95, 2.4, 0.95)
		cs.shape = bx
		cs.position = Vector3(0.0, 1.2, 0.0)
		sb.add_child(cs)
		add_child(sb)


func _build_procedural_mesh() -> void:
	if kind == "void_obelisk":
		var base_mat: StandardMaterial3D = StandardMaterial3D.new()
		base_mat.albedo_color = Color(0.11, 0.09, 0.15, 1.0)
		base_mat.roughness = 0.68
		var shaft: MeshInstance3D = MeshInstance3D.new()
		var sm: CylinderMesh = CylinderMesh.new()
		sm.top_radius = 0.24
		sm.bottom_radius = 0.44
		sm.height = 1.75
		sm.radial_segments = 6
		shaft.mesh = sm
		shaft.material_override = base_mat
		shaft.position = Vector3(0.0, 0.88, 0.0)
		add_child(shaft)

		var gem_mat: StandardMaterial3D = StandardMaterial3D.new()
		gem_mat.albedo_color = Color(0.76, 0.34, 1.0, 1.0)
		gem_mat.emission_enabled = true
		gem_mat.emission = Color(0.72, 0.28, 1.0, 1.0)
		gem_mat.emission_energy_multiplier = 2.4
		_glow_mat = gem_mat

		_crystal_node = Node3D.new()
		_crystal_node.position = Vector3(0.0, 2.15, 0.0)
		add_child(_crystal_node)
		var crystal: MeshInstance3D = MeshInstance3D.new()
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = 0.02
		cm.bottom_radius = 0.22
		cm.height = 0.58
		cm.radial_segments = 6
		crystal.mesh = cm
		crystal.material_override = gem_mat
		_crystal_node.add_child(crystal)
		return

	var tile_mat: StandardMaterial3D = StandardMaterial3D.new()
	tile_mat.albedo_color = Color(0.14, 0.14, 0.16, 1.0)
	tile_mat.roughness = 0.90
	var slab: MeshInstance3D = MeshInstance3D.new()
	var bx: BoxMesh = BoxMesh.new()
	bx.size = Vector3(1.9, 0.08, 1.9)
	slab.mesh = bx
	slab.material_override = tile_mat
	slab.position = Vector3(0.0, 0.01, 0.0)
	add_child(slab)

	var is_magma: bool = (kind == "magma_fissure")
	var col: Color = Color(1.0, 0.42, 0.12, 1.0) if is_magma else Color(0.28, 0.96, 0.44, 1.0)
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = col
	_glow_mat.emission_enabled = true
	_glow_mat.emission = col
	_glow_mat.emission_energy_multiplier = 1.6

	var vent: MeshInstance3D = MeshInstance3D.new()
	var vm: BoxMesh = BoxMesh.new()
	vm.size = Vector3(1.25, 0.05, 1.25)
	vent.mesh = vm
	vent.material_override = _glow_mat
	vent.position = Vector3(0.0, 0.04, 0.0)
	add_child(vent)


func _process(delta: float) -> void:
	if _crystal_node != null and kind == "void_obelisk":
		_crystal_node.rotation.y += delta * 1.8
		_crystal_node.position.y = 2.15 + sin(Time.get_ticks_msec() * 0.004) * 0.08

	if GameManager.is_game_over or GameManager.enemies_remaining <= 0:
		return

	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if players.is_empty() or not (players[0] is Node3D):
		return
	var player: Node3D = players[0] as Node3D
	var dist_to_player: float = Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
	if dist_to_player > 13.5:
		return

	_cycle_timer += delta
	match _phase:
		0:
			if _cycle_timer >= _cycle_period:
				_cycle_timer = 0.0
				_enter_telegraph(player)
		1:
			if _cycle_timer >= _warn_duration:
				_cycle_timer = 0.0
				_enter_active()
		2:
			_tick_accum += delta
			if _tick_accum >= 0.45:
				_tick_accum -= 0.45
				_apply_hazard_pulse()
			if _cycle_timer >= _active_duration:
				_cycle_timer = 0.0
				_phase = 0
				if _glow_light != null:
					_glow_light.light_energy = 1.2
				if _glow_mat != null:
					_glow_mat.emission_energy_multiplier = 1.6


func _enter_telegraph(player: Node3D) -> void:
	_phase = 1
	_target_pos = player.global_position if kind == "void_obelisk" else global_position
	var col: Color = Color(0.76, 0.34, 1.0, 0.90) if kind == "void_obelisk" else (Color(1.0, 0.42, 0.14, 0.90) if kind == "magma_fissure" else Color(0.28, 0.96, 0.44, 0.85))
	var radius: float = 2.0 if kind == "void_obelisk" else (2.3 if kind == "magma_fissure" else 2.15)
	VFX.spawn_telegraph_zone(_target_pos, radius, _warn_duration)
	VFX.spawn_rising_motes(_target_pos, col, 6, 1.6)
	if _glow_light != null:
		_glow_light.light_energy = 3.2
	if _glow_mat != null:
		_glow_mat.emission_energy_multiplier = 3.4


func _enter_active() -> void:
	_phase = 2
	_tick_accum = 0.45
	var pos: Vector3 = _target_pos if kind == "void_obelisk" else global_position
	if kind == "magma_fissure":
		GameManager.play_sfx_at("heavy_slam", pos, 0.12)
		VFX.spawn_slam_impact(pos, Color(1.0, 0.42, 0.14, 0.95), 2.3)
		VFX.spawn_burst(pos + Vector3(0.0, 0.4, 0.0), Color(1.0, 0.56, 0.18, 1.0), 12, 2.2, 0.12)
	elif kind == "void_obelisk":
		GameManager.play_sfx_at("magic_impact", pos, 0.10)
		VFX.spawn_slam_impact(pos, Color(0.76, 0.34, 1.0, 0.95), 2.0)
		VFX.spawn_burst(pos + Vector3(0.0, 0.5, 0.0), Color(0.82, 0.44, 1.0, 1.0), 14, 2.4, 0.12)
	else:
		GameManager.play_sfx_at("magic_cast", pos, 0.12)
		VFX.spawn_ring(pos, Color(0.28, 0.96, 0.44, 0.88), 2.25, 0.45)
		VFX.spawn_rising_motes(pos, Color(0.32, 0.98, 0.48, 0.95), 10, 1.8)
	_apply_hazard_pulse()


func _apply_hazard_pulse() -> void:
	var pos: Vector3 = _target_pos if kind == "void_obelisk" else global_position
	var radius: float = 2.0 if kind == "void_obelisk" else (2.3 if kind == "magma_fissure" else 2.15)
	var depth_ref: int = GameManager.get_effective_enemy_depth(_eff_depth)
	var hit_dmg: float = (9.0 + float(depth_ref) * 0.65) if kind == "poison_vent" else (14.0 + float(depth_ref) * 0.85)

	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Node3D:
		var p: Node3D = players[0] as Node3D
		var d: float = Vector2(p.global_position.x - pos.x, p.global_position.z - pos.z).length()
		if d <= radius and p.has_method("take_damage"):
			var push: Vector3 = Vector3(p.global_position.x - pos.x, 0.0, p.global_position.z - pos.z)
			if push.length_squared() < 0.01:
				push = Vector3.BACK
			p.call("take_damage", hit_dmg, push.normalized())

	# Enemies knocked or lured onto hazards also take elemental status & chip damage!
	for en_var: Variant in get_tree().get_nodes_in_group("enemies"):
		if not (en_var is Node3D):
			continue
		var en: Node3D = en_var as Node3D
		var de: float = Vector2(en.global_position.x - pos.x, en.global_position.z - pos.z).length()
		if de <= radius + 0.25:
			if kind == "poison_vent":
				if en.has_method("apply_poison"):
					en.call("apply_poison", 10.0 + float(depth_ref) * 0.7, 2.5)
				if en.has_method("apply_chill"):
					en.call("apply_chill", 0.25, 2.0)
			elif kind == "magma_fissure" and en.has_method("apply_burn"):
				en.call("apply_burn", 14.0 + float(depth_ref) * 0.9, 2.5)
			if en.has_method("take_damage"):
				en.call("take_damage", hit_dmg * 0.85, Vector3.ZERO)
