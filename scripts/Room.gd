class_name Room
extends Node3D

const FLOOR_TILE_GLB: PackedScene = preload("res://assets/models/modular/floor_tile.glb")
const WALL_STRAIGHT_GLB: PackedScene = preload("res://assets/models/modular/wall_straight.glb")
const WALL_CORNER_GLB: PackedScene = preload("res://assets/models/modular/wall_corner.glb")
const DOORWAY_GLB: PackedScene = preload("res://assets/models/modular/doorway.glb")
const PILLAR_GLB: PackedScene = preload("res://assets/models/modular/pillar.glb")
const TORCH_SCONCE_GLB: PackedScene = preload("res://assets/models/props/torch_sconce.glb")
const SPIKE_TRAP_SCENE: PackedScene = preload("res://scenes/SpikeTrap.tscn")

const ENEMY_SKELETON_SCENE: PackedScene = preload("res://scenes/Enemy.tscn")
const ENEMY_ARCHER_SCENE: PackedScene = preload("res://scenes/EnemyArcher.tscn")
const ENEMY_NECRO_SCENE: PackedScene = preload("res://scenes/EnemyNecromancer.tscn")
const ENEMY_BRUTE_SCENE: PackedScene = preload("res://scenes/EnemyBrute.tscn")
const ENEMY_WRAITH_SCENE: PackedScene = preload("res://scenes/EnemyWraith.tscn")
const BOSS_WARDEN_SCENE: PackedScene = preload("res://scenes/BossWarden.tscn")
const BOSS_DREADLORD_SCENE: PackedScene = preload("res://scenes/BossDreadlord.tscn")

const CHEST_NORMAL_SCENE: PackedScene = preload("res://scenes/Chest.tscn")
const CHEST_EPIC_SCENE: PackedScene = preload("res://scenes/ChestEpic.tscn")
const BLOOD_SHRINE_SCENE: PackedScene = preload("res://scenes/BloodShrine.tscn")

@export var room_title: String = "Cámara de la Cripta"

@onready var geometry_root: Node3D = $Geometry
@onready var exit_door_root: Node3D = $ExitDoor
@onready var torches_root: Node3D = $Torches
@onready var player_spawn: Marker3D = $PlayerSpawn
@onready var chest_spawn: Marker3D = $ChestSpawn
@onready var enemy_spawns: Node3D = $EnemySpawns
@onready var enemies_container: Node3D = $Enemies
@onready var portcullis: StaticBody3D = $ExitDoor/Portcullis
@onready var portcullis_shape: CollisionShape3D = $ExitDoor/Portcullis/CollisionShape3D
@onready var exit_light: OmniLight3D = $ExitDoor/ExitLight
@onready var exit_area: Area3D = $ExitDoor/ExitArea
@onready var exit_prompt: Label3D = $ExitDoor/PromptLabel

var _is_cleared: bool = false
var _player_at_exit: bool = false
var _alive_enemies: Array[Enemy] = []
var _glb_portcullis: Node3D = null
var _current_depth: int = 1
var _player_ref: Player = null
var _biome_mote_color: Color = Color(0.95, 0.62, 0.30, 0.55)
var _ambient_mote_timer: float = 0.45
var _exit_prompt_time: float = 0.0
var _portal_veil: MeshInstance3D = null
var _portal_mat: StandardMaterial3D = null


func _ready() -> void:
	_apply_modular_glb_assets()
	exit_prompt.visible = false
	exit_area.body_entered.connect(_on_exit_body_entered)
	exit_area.body_exited.connect(_on_exit_body_exited)
	_lock_exit_door()


func _process(delta: float) -> void:
	_ambient_mote_timer -= delta
	if _ambient_mote_timer <= 0.0:
		_ambient_mote_timer = randf_range(0.45, 0.85)
		var pos: Vector3 = global_position + Vector3(randf_range(-6.2, 6.2), 0.1, randf_range(-6.2, 6.2))
		VFX.spawn_rising_motes(pos, _biome_mote_color, 1, randf_range(1.6, 2.8))

	if exit_prompt.visible:
		_exit_prompt_time += delta
		exit_prompt.position.y = 2.6 + sin(_exit_prompt_time * 4.2) * 0.08
	if _portal_veil != null and _portal_veil.visible and _portal_mat != null:
		_portal_mat.albedo_color.a = 0.24 + sin(Time.get_ticks_msec() * 0.005) * 0.07


func _unhandled_input(event: InputEvent) -> void:
	if not _is_cleared or not _player_at_exit or GameManager.is_game_over or GameManager.is_choosing_upgrade or GameManager.is_choosing_shrine:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_player_at_exit = false
		exit_prompt.visible = false
		if _player_ref != null and is_instance_valid(_player_ref):
			_player_ref.play_interact_anim()
		GameManager.play_sfx("descend_portal", 0.04)
		GameManager.request_next_room()


func get_player_spawn_position() -> Vector3:
	return player_spawn.global_position


func start_room(depth: int, player_ref: Player) -> void:
	_current_depth = depth
	_player_ref = player_ref
	_is_cleared = false
	_alive_enemies.clear()
	_lock_exit_door()

	var biome: Dictionary = GameManager.get_biome_data(depth)
	var torch_col: Color = biome["torch_color"] as Color
	_biome_mote_color = Color(torch_col.r, torch_col.g, torch_col.b, 0.55)
	_tint_torches(torch_col)

	var markers: Array[Marker3D] = []
	for child: Node in enemy_spawns.get_children():
		if child is Marker3D:
			markers.append(child as Marker3D)
	markers.shuffle()

	if GameManager.is_boss_floor(depth):
		_spawn_boss_encounter(depth, biome, markers)
	else:
		_spawn_regular_wave(depth, biome, markers)
		if GameManager.is_shrine_floor(depth):
			_spawn_blood_shrine()

	GameManager.set_enemies_remaining(_alive_enemies.size())

	var grace: SceneTreeTimer = get_tree().create_timer(0.55, false)
	grace.timeout.connect(_activate_all_enemies)


func _spawn_boss_encounter(depth: int, biome: Dictionary, markers: Array[Marker3D]) -> void:
	var boss_name: String = biome["boss_name"] as String
	var boss_scene: PackedScene = BOSS_DREADLORD_SCENE if GameManager.is_final_boss_floor(depth) else BOSS_WARDEN_SCENE
	var boss: Enemy = _spawn_enemy_instance(boss_scene, Vector3(0.0, 0.1, -3.4), depth, boss_name)

	# Escort adds for extra boss fight intensity
	var add_pool: Array[PackedScene] = [ENEMY_SKELETON_SCENE]
	if depth >= 50:
		add_pool = [ENEMY_WRAITH_SCENE, ENEMY_WRAITH_SCENE]
	elif depth >= 40:
		add_pool = [ENEMY_BRUTE_SCENE, ENEMY_NECRO_SCENE]
	elif depth >= 30:
		add_pool = [ENEMY_WRAITH_SCENE, ENEMY_ARCHER_SCENE]
	elif depth >= 20:
		add_pool = [ENEMY_ARCHER_SCENE, ENEMY_NECRO_SCENE]
	else:
		add_pool = [ENEMY_SKELETON_SCENE, ENEMY_ARCHER_SCENE]

	for i: int in range(mini(add_pool.size(), markers.size())):
		var pos: Vector3 = markers[i].global_position
		if pos.distance_to(boss.global_position) < 2.0:
			pos.x = -4.2 if i == 0 else 4.2
		_spawn_enemy_instance(add_pool[i], pos, depth)

	GameManager.banner_requested.emit("PISO %d — JEFE: %s" % [depth, boss_name], "Derrota al Guardián para reclamar el Cofre Real")


func _spawn_regular_wave(depth: int, biome: Dictionary, markers: Array[Marker3D]) -> void:
	var wave_count: int = clampi(3 + int(depth / 7), 3, mini(6, markers.size()))
	var pool: Array[PackedScene] = _get_enemy_pool_for_depth(depth)

	for i: int in range(wave_count):
		var chosen_scene: PackedScene = pool[randi() % pool.size()]
		_spawn_enemy_instance(chosen_scene, markers[i].global_position, depth)

	var act_num: int = biome["act"] as int
	var biome_name: String = biome["name"] as String
	GameManager.banner_requested.emit("PISO %d — ACTO %d: %s" % [depth, act_num, biome_name.to_upper()], "Derrota a todos los enemigos para abrir el sello")


func _get_enemy_pool_for_depth(depth: int) -> Array[PackedScene]:
	if depth <= 2:
		return [ENEMY_SKELETON_SCENE]
	elif depth <= 10:
		return [ENEMY_SKELETON_SCENE, ENEMY_SKELETON_SCENE, ENEMY_ARCHER_SCENE]
	elif depth <= 15:
		return [ENEMY_SKELETON_SCENE, ENEMY_ARCHER_SCENE, ENEMY_NECRO_SCENE]
	elif depth <= 25:
		return [ENEMY_SKELETON_SCENE, ENEMY_ARCHER_SCENE, ENEMY_NECRO_SCENE, ENEMY_BRUTE_SCENE]
	else:
		return [ENEMY_SKELETON_SCENE, ENEMY_ARCHER_SCENE, ENEMY_NECRO_SCENE, ENEMY_BRUTE_SCENE, ENEMY_WRAITH_SCENE, ENEMY_WRAITH_SCENE]


func _spawn_enemy_instance(scene: PackedScene, pos: Vector3, depth: int, boss_name_override: String = "") -> Enemy:
	var enemy: Enemy = scene.instantiate() as Enemy
	enemies_container.add_child(enemy)
	enemy.global_position = pos
	enemy.configure_for_depth(depth, _player_ref, boss_name_override)
	enemy.died.connect(_on_enemy_died)
	enemy.summon_requested.connect(_on_enemy_summon_requested)
	_alive_enemies.append(enemy)
	return enemy


func _on_enemy_summon_requested(spawn_pos: Vector3) -> void:
	if _is_cleared or _alive_enemies.size() >= 7 or _player_ref == null:
		return
	var clamped: Vector3 = Vector3(clampf(spawn_pos.x, -5.8, 5.8), 0.1, clampf(spawn_pos.z, -5.8, 5.8))
	var summoned: Enemy = _spawn_enemy_instance(ENEMY_SKELETON_SCENE, clamped, _current_depth)
	summoned.activate()
	GameManager.set_enemies_remaining(_alive_enemies.size())


func _spawn_blood_shrine() -> void:
	var shrine: Node3D = BLOOD_SHRINE_SCENE.instantiate() as Node3D
	add_child(shrine)
	shrine.position = Vector3(-4.2, 0.0, 4.4)


func _activate_all_enemies() -> void:
	if not is_inside_tree():
		return
	for enemy: Enemy in _alive_enemies:
		if is_instance_valid(enemy):
			enemy.activate()


func _on_enemy_died(enemy: Enemy) -> void:
	_alive_enemies.erase(enemy)
	GameManager.set_enemies_remaining(_alive_enemies.size())
	if _alive_enemies.is_empty() and not _is_cleared:
		# Deferred: this runs inside a physics callback (sword hitbox), where changing collision shapes is illegal
		_is_cleared = true
		_clear_room.call_deferred()


func _clear_room() -> void:
	_is_cleared = true
	_spawn_chest()
	_unlock_exit_door()
	GameManager.notify_room_cleared()


func _spawn_chest() -> void:
	var chest_scene: PackedScene = CHEST_EPIC_SCENE if GameManager.is_epic_chest_floor(_current_depth) else CHEST_NORMAL_SCENE
	var chest: Chest = chest_scene.instantiate() as Chest
	add_child(chest)
	chest.global_position = chest_spawn.global_position


func _lock_exit_door() -> void:
	portcullis_shape.set_deferred("disabled", false)
	exit_light.light_color = Color(0.75, 0.14, 0.12, 1.0)
	exit_light.light_energy = 1.4
	exit_prompt.visible = false
	if _portal_veil != null:
		_portal_veil.visible = false


func _unlock_exit_door() -> void:
	portcullis_shape.set_deferred("disabled", true)
	var door_pos: Vector3 = exit_door_root.global_position
	GameManager.play_sfx("room_clear", 0.0)
	GameManager.request_camera_shake(0.14, 0.28)
	VFX.spawn_dust(door_pos + Vector3(-0.7, 0.0, 0.3), Color(0.55, 0.50, 0.45, 0.65), 3)
	VFX.spawn_dust(door_pos + Vector3(0.7, 0.0, 0.3), Color(0.55, 0.50, 0.45, 0.65), 3)
	VFX.spawn_ring(door_pos + Vector3(0.0, 0.0, 0.4), Color(0.28, 0.92, 0.64, 0.85), 2.4, 0.48)
	VFX.spawn_rising_motes(door_pos + Vector3(0.0, 0.2, 0.3), Color(0.32, 0.96, 0.68, 0.95), 12, 2.6)

	if _portal_veil == null:
		_portal_veil = MeshInstance3D.new()
		var qm: QuadMesh = QuadMesh.new()
		qm.size = Vector2(2.05, 2.65)
		_portal_veil.mesh = qm
		_portal_mat = StandardMaterial3D.new()
		_portal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_portal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_portal_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_portal_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_portal_mat.albedo_color = Color(0.22, 0.94, 0.64, 0.0)
		_portal_veil.material_override = _portal_mat
		_portal_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_portal_veil.position = Vector3(0.0, 1.35, 0.08)
		exit_door_root.add_child(_portal_veil)
	_portal_veil.visible = true

	var tw: Tween = create_tween()
	tw.set_parallel(true)
	if _glb_portcullis != null:
		tw.tween_property(_glb_portcullis, "position:y", _glb_portcullis.position.y + 2.55, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	else:
		tw.tween_property(portcullis, "position:y", portcullis.position.y + 2.55, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(exit_light, "light_color", Color(0.28, 0.88, 0.62, 1.0), 0.5)
	tw.tween_property(exit_light, "light_energy", 2.8, 0.5)

	if _player_at_exit:
		exit_prompt.visible = true


func _on_exit_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_at_exit = true
		if _is_cleared:
			exit_prompt.visible = true


func _on_exit_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_at_exit = false
		exit_prompt.visible = false


func _tint_torches(color: Color) -> void:
	var flame_mat: StandardMaterial3D = StandardMaterial3D.new()
	flame_mat.albedo_color = color.lightened(0.25)
	flame_mat.emission_enabled = true
	flame_mat.emission = color
	flame_mat.emission_energy_multiplier = 2.8
	for torch_node: Node in torches_root.get_children():
		var light_node: Node = torch_node.get_node_or_null("Light")
		if light_node is OmniLight3D:
			(light_node as OmniLight3D).light_color = color
		var flame_node: Node = torch_node.get_node_or_null("Flame")
		if flame_node is MeshInstance3D:
			(flame_node as MeshInstance3D).material_override = flame_mat


func _apply_modular_glb_assets() -> void:
	var visuals: Node3D = Node3D.new()
	visuals.name = "ModularVisuals"
	geometry_root.add_child(visuals)

	for child: Node in geometry_root.get_children():
		if child == visuals:
			continue
		if child.name == "CenterDais" and child is MeshInstance3D:
			(child as MeshInstance3D).visible = false
			continue
		var mesh_child: Node = child.get_node_or_null("MeshInstance3D")
		if mesh_child is MeshInstance3D:
			(mesh_child as MeshInstance3D).visible = false

		if child.name.begins_with("Pillar") and child is Node3D:
			var pillar_inst: Node3D = PILLAR_GLB.instantiate() as Node3D
			pillar_inst.position = Vector3(0.0, -1.25, 0.0)
			child.add_child(pillar_inst)

		if child.name.begins_with("WingWall") and child is Node3D:
			for sx: float in [-0.8, 0.8]:
				var wing_inst: Node3D = WALL_STRAIGHT_GLB.instantiate() as Node3D
				wing_inst.position = Vector3(sx, -1.25, 0.0)
				wing_inst.scale = Vector3(0.8, 1.0, 1.0)
				child.add_child(wing_inst)

	var trap_slots: Array[Vector2i] = _get_trap_grid_slots()

	var tile_coords: Array[int] = [-7, -5, -3, -1, 1, 3, 5, 7]
	for gx: int in tile_coords:
		for gz: int in tile_coords:
			var cell: Vector2i = Vector2i(gx, gz)
			if cell in trap_slots:
				var trap: Node3D = SPIKE_TRAP_SCENE.instantiate() as Node3D
				trap.position = Vector3(float(gx), 0.0, float(gz))
				visuals.add_child(trap)
			else:
				var tile: Node3D = FLOOR_TILE_GLB.instantiate() as Node3D
				tile.position = Vector3(float(gx), -0.2, float(gz))
				var rot_step: int = absi(gx * 7 + gz * 13) % 4
				tile.rotation.y = float(rot_step) * (PI * 0.5)
				visuals.add_child(tile)

	var corner_specs: Array[Array] = [
		[Vector3(-7.0, 0.0, 7.0), 0.0],
		[Vector3(7.0, 0.0, 7.0), PI * 0.5],
		[Vector3(7.0, 0.0, -7.0), PI],
		[Vector3(-7.0, 0.0, -7.0), -PI * 0.5],
	]
	for spec: Array in corner_specs:
		var corner: Node3D = WALL_CORNER_GLB.instantiate() as Node3D
		corner.position = spec[0] as Vector3
		corner.rotation.y = spec[1] as float
		visuals.add_child(corner)

	for wx: float in [-5.0, -3.0, -1.0, 1.0, 3.0, 5.0]:
		_spawn_wall(visuals, Vector3(wx, 0.0, 7.5), 0.0)
	for wz: float in [-5.0, -3.0, -1.0, 1.0, 3.0, 5.0]:
		_spawn_wall(visuals, Vector3(7.5, 0.0, wz), PI * 0.5)
		_spawn_wall(visuals, Vector3(-7.5, 0.0, wz), -PI * 0.5)
	for wx: float in [-5.0, -3.0, 3.0, 5.0]:
		_spawn_wall(visuals, Vector3(wx, 0.0, -7.5), PI)
	for wx: float in [-1.5, 1.5]:
		var half_wall: Node3D = WALL_STRAIGHT_GLB.instantiate() as Node3D
		half_wall.position = Vector3(wx, 0.0, -7.5)
		half_wall.rotation.y = PI
		half_wall.scale = Vector3(0.5, 1.0, 1.0)
		visuals.add_child(half_wall)

	for node_name: String in ["ArchLeft", "ArchRight", "ArchTop"]:
		var placeholder_arch: Node = exit_door_root.get_node_or_null(node_name)
		if placeholder_arch is MeshInstance3D:
			(placeholder_arch as MeshInstance3D).visible = false
	for bar: Node in portcullis.get_children():
		if bar is MeshInstance3D:
			(bar as MeshInstance3D).visible = false

	var doorway_inst: Node3D = DOORWAY_GLB.instantiate() as Node3D
	doorway_inst.name = "DoorwayModel"
	exit_door_root.add_child(doorway_inst)
	_glb_portcullis = doorway_inst.find_child("Portcullis", true, false) as Node3D

	for torch_node: Node in torches_root.get_children():
		if not (torch_node is Node3D):
			continue
		var t3d: Node3D = torch_node as Node3D
		var bracket: Node = t3d.get_node_or_null("Bracket")
		if bracket is MeshInstance3D:
			(bracket as MeshInstance3D).visible = false

		var sconce: Node3D = TORCH_SCONCE_GLB.instantiate() as Node3D
		var inward_x: float = 1.0 if t3d.position.x < 0.0 else -1.0
		sconce.rotation.y = -PI * 0.5 if inward_x > 0.0 else PI * 0.5
		t3d.add_child(sconce)

		var flame: Node = t3d.get_node_or_null("Flame")
		if flame is Node3D:
			(flame as Node3D).position = Vector3(inward_x * 0.36, 0.48, 0.0)
		var light_node: Node = t3d.get_node_or_null("Light")
		if light_node is Node3D:
			(light_node as Node3D).position = Vector3(inward_x * 0.44, 0.55, 0.0)


func _spawn_wall(parent_node: Node3D, pos: Vector3, rot_y: float) -> void:
	var wall: Node3D = WALL_STRAIGHT_GLB.instantiate() as Node3D
	wall.position = pos
	wall.rotation.y = rot_y
	parent_node.add_child(wall)


func _get_trap_grid_slots() -> Array[Vector2i]:
	if name == "RoomPillars":
		return [Vector2i(-5, 3), Vector2i(5, 3)]
	elif name == "RoomCross":
		return [Vector2i(-3, 3), Vector2i(3, 3)]
	return [Vector2i(5, 3)]
