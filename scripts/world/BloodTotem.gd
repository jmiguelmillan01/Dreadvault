class_name BloodTotem
extends StaticBody3D

const DROP_PICKUP_SCENE: PackedScene = preload("res://scenes/props/DropPickup.tscn")

var max_hp: float = 70.0
var current_hp: float = 70.0
var _eff_depth: int = 31
var _aura_timer: float = 0.4
var _crystal_node: Node3D = null
var _destroyed: bool = false


func configure(p_depth: int = 31) -> void:
	_eff_depth = GameManager.get_effective_enemy_depth(p_depth)
	max_hp = roundf(35.0 + float(_eff_depth) * 3.8)
	current_hp = max_hp


func _ready() -> void:
	add_to_group("destructibles")
	collision_layer = 1
	collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = 0.55
	cyl.height = 2.4
	cs.shape = cyl
	cs.position = Vector3(0.0, 1.2, 0.0)
	add_child(cs)
	_build_visuals()


func _build_visuals() -> void:
	var glb_path: String = "res://assets/models/props/prop_crimson_totem.glb"
	if ResourceLoader.exists(glb_path):
		var sc: PackedScene = load(glb_path) as PackedScene
		if sc != null:
			var inst: Node3D = sc.instantiate() as Node3D
			add_child(inst)
	else:
		var rock_mat: StandardMaterial3D = StandardMaterial3D.new()
		rock_mat.albedo_color = Color(0.14, 0.08, 0.10, 1.0)
		rock_mat.roughness = 0.78
		var pillar: MeshInstance3D = MeshInstance3D.new()
		var pm: CylinderMesh = CylinderMesh.new()
		pm.top_radius = 0.28
		pm.bottom_radius = 0.48
		pm.height = 1.9
		pm.radial_segments = 6
		pillar.mesh = pm
		pillar.material_override = rock_mat
		pillar.position = Vector3(0.0, 0.95, 0.0)
		add_child(pillar)

		_crystal_node = Node3D.new()
		_crystal_node.position = Vector3(0.0, 2.25, 0.0)
		add_child(_crystal_node)
		var gem_mat: StandardMaterial3D = StandardMaterial3D.new()
		gem_mat.albedo_color = Color(0.98, 0.16, 0.22, 1.0)
		gem_mat.emission_enabled = true
		gem_mat.emission = Color(1.0, 0.12, 0.18, 1.0)
		gem_mat.emission_energy_multiplier = 2.8
		var gem: MeshInstance3D = MeshInstance3D.new()
		var gm: CylinderMesh = CylinderMesh.new()
		gm.top_radius = 0.02
		gm.bottom_radius = 0.24
		gm.height = 0.65
		gm.radial_segments = 6
		gem.mesh = gm
		gem.material_override = gem_mat
		_crystal_node.add_child(gem)

	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = Color(0.98, 0.18, 0.24, 1.0)
	light.light_energy = 2.2
	light.omni_range = 7.5
	light.position = Vector3(0.0, 1.9, 0.0)
	add_child(light)


func _process(delta: float) -> void:
	if _destroyed or GameManager.is_game_over:
		return
	if _crystal_node != null:
		_crystal_node.rotation.y += delta * 2.2
		_crystal_node.position.y = 2.25 + sin(Time.get_ticks_msec() * 0.005) * 0.09
	if GameManager.enemies_remaining <= 0:
		return

	_aura_timer -= delta
	if _aura_timer <= 0.0:
		_aura_timer = 0.95
		var buffed_any: bool = false
		for en_var: Variant in get_tree().get_nodes_in_group("enemies"):
			if not (en_var is Node3D):
				continue
			var en: Node3D = en_var as Node3D
			var d: float = Vector2(en.global_position.x - global_position.x, en.global_position.z - global_position.z).length()
			if d <= 7.5 and en.has_method("apply_blood_totem_buff"):
				en.call("apply_blood_totem_buff")
				buffed_any = true
		if buffed_any:
			VFX.spawn_ring(global_position, Color(0.98, 0.18, 0.24, 0.45), 6.2, 0.45)


func take_damage(amount: float, _knockback: Vector3 = Vector3.ZERO) -> void:
	if _destroyed:
		return
	current_hp = maxf(current_hp - amount, 0.0)
	GameManager.play_sfx_at("sword_hit_armor", global_position, 0.10)
	VFX.spawn_burst(global_position + Vector3(0.0, 1.1, 0.0), Color(0.98, 0.22, 0.26, 1.0), 8, 1.6, 0.10)
	VFX.spawn_floating_text(global_position + Vector3(0.0, 0.9, 0.0), "%d" % int(roundf(amount)), Color(1.0, 0.42, 0.44, 1.0), false)
	if current_hp <= 0.0:
		_shatter()


func _shatter() -> void:
	_destroyed = true
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	GameManager.play_sfx_at("armor_die", global_position, 0.08)
	GameManager.request_camera_shake(0.24, 0.20)
	VFX.spawn_ring(global_position, Color(0.98, 0.20, 0.26, 0.95), 5.0, 0.42)
	VFX.spawn_burst(global_position + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.28, 0.30, 1.0), 20, 2.6, 0.15)
	VFX.spawn_floating_text(global_position, "¡TÓTEM ROTO!", Color(1.0, 0.72, 0.36, 1.0), true)

	var blast_dmg: float = 18.0 + float(_eff_depth) * 1.4
	for en_var: Variant in get_tree().get_nodes_in_group("enemies"):
		if not (en_var is Node3D):
			continue
		var en: Node3D = en_var as Node3D
		var diff: Vector3 = en.global_position - global_position
		diff.y = 0.0
		if diff.length() <= 6.0 and en.has_method("take_damage"):
			en.call("take_damage", blast_dmg, diff.normalized() * 8.0)

	var xp_bonus: int = 24 + _eff_depth * 2
	GameManager.add_hero_xp(xp_bonus)
	var parent_n: Node = get_parent()
	if parent_n != null:
		var d: DropPickup = DROP_PICKUP_SCENE.instantiate() as DropPickup
		parent_n.add_child(d)
		d.global_position = global_position + Vector3(0.0, 0.3, 0.0)
		d.configure("gold", "", 18 + _eff_depth * 2)
	queue_free()
