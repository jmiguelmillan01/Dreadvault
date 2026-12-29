class_name Room
extends Node3D

const FLOOR_TILE_GLB: PackedScene = preload("res://assets/models/modular/floor_tile.glb")
const WALL_STRAIGHT_GLB: PackedScene = preload("res://assets/models/modular/wall_straight.glb")
const WALL_CORNER_GLB: PackedScene = preload("res://assets/models/modular/wall_corner.glb")
const DOORWAY_GLB: PackedScene = preload("res://assets/models/modular/doorway.glb")
const PILLAR_GLB: PackedScene = preload("res://assets/models/modular/pillar.glb")
const CORRIDOR_SEGMENT_GLB: PackedScene = preload("res://assets/models/modular/corridor_segment.glb")
const LOCKED_GATE_ARCH_GLB: PackedScene = preload("res://assets/models/modular/locked_gate_arch.glb")
const TORCH_SCONCE_GLB: PackedScene = preload("res://assets/models/props/torch_sconce.glb")
const SPIKE_TRAP_SCENE: PackedScene = preload("res://scenes/props/SpikeTrap.tscn")
const DESTRUCTIBLE_SCENE: PackedScene = preload("res://scenes/props/DestructibleProp.tscn")

const ENEMY_SKELETON_SCENE: PackedScene = preload("res://scenes/enemies/Enemy.tscn")
const ENEMY_ARCHER_SCENE: PackedScene = preload("res://scenes/enemies/EnemyArcher.tscn")
const ENEMY_NECRO_SCENE: PackedScene = preload("res://scenes/enemies/EnemyNecromancer.tscn")
const ENEMY_BRUTE_SCENE: PackedScene = preload("res://scenes/enemies/EnemyBrute.tscn")
const ENEMY_WRAITH_SCENE: PackedScene = preload("res://scenes/enemies/EnemyWraith.tscn")
const ENEMY_CRYPT_HOUND_SCENE: PackedScene = preload("res://scenes/enemies/EnemyCryptHound.tscn")
const ENEMY_IRON_HALBERDIER_SCENE: PackedScene = preload("res://scenes/enemies/EnemyIronHalberdier.tscn")
const ENEMY_JAILER_ACOLYTE_SCENE: PackedScene = preload("res://scenes/enemies/EnemyJailerAcolyte.tscn")
const ENEMY_PLAGUE_ZOMBIE_SCENE: PackedScene = preload("res://scenes/enemies/EnemyPlagueZombie.tscn")
const ENEMY_BLIGHT_SPITTER_SCENE: PackedScene = preload("res://scenes/enemies/EnemyBlightSpitter.tscn")
const ENEMY_PLAGUE_PRIEST_SCENE: PackedScene = preload("res://scenes/enemies/EnemyPlaguePriest.tscn")
const ENEMY_EMBER_KNIGHT_SCENE: PackedScene = preload("res://scenes/enemies/EnemyEmberKnight.tscn")
const ENEMY_PYRE_ACOLYTE_SCENE: PackedScene = preload("res://scenes/enemies/EnemyPyreAcolyte.tscn")
const ENEMY_CINDER_GOLEM_SCENE: PackedScene = preload("res://scenes/enemies/EnemyCinderGolem.tscn")
const ENEMY_BLOOD_CULTIST_SCENE: PackedScene = preload("res://scenes/enemies/EnemyBloodCultist.tscn")
const ENEMY_CRIMSON_VAMPIRE_SCENE: PackedScene = preload("res://scenes/enemies/EnemyCrimsonVampire.tscn")
const ENEMY_FLESH_ABOMINATION_SCENE: PackedScene = preload("res://scenes/enemies/EnemyFleshAbomination.tscn")
const ENEMY_VOID_SENTINEL_SCENE: PackedScene = preload("res://scenes/enemies/EnemyVoidSentinel.tscn")
const ENEMY_ABYSS_MAGE_SCENE: PackedScene = preload("res://scenes/enemies/EnemyAbyssMage.tscn")
const ENEMY_SHADOW_STALKER_SCENE: PackedScene = preload("res://scenes/enemies/EnemyShadowStalker.tscn")

const BOSS_WARDEN_SCENE: PackedScene = preload("res://scenes/enemies/BossWarden.tscn")
const BOSS_OSSUARY_LORD_SCENE: PackedScene = preload("res://scenes/enemies/BossOssuaryLord.tscn")
const BOSS_ASH_WARDEN_SCENE: PackedScene = preload("res://scenes/enemies/BossAshWarden.tscn")
const BOSS_CRIMSON_EXECUTIONER_SCENE: PackedScene = preload("res://scenes/enemies/BossCrimsonExecutioner.tscn")
const BOSS_DREADLORD_SCENE: PackedScene = preload("res://scenes/enemies/BossDreadlord.tscn")

const CHEST_NORMAL_SCENE: PackedScene = preload("res://scenes/props/Chest.tscn")
const CHEST_EPIC_SCENE: PackedScene = preload("res://scenes/props/ChestEpic.tscn")
const CHEST_GOLD_SCENE: PackedScene = preload("res://scenes/props/ChestGold.tscn")
const BLOOD_SHRINE_SCENE: PackedScene = preload("res://scenes/props/BloodShrine.tscn")

const CHAMBER_WALL_HALF: float = 11.5
const CHAMBER_SPACING_Z: float = 30.0
const TILE_GRID_COORDS: Array[int] = [-11, -9, -7, -5, -3, -1, 1, 3, 5, 7, 9, 11]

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

var total_chambers: int = 1
var current_chamber: int = 1

var _is_cleared: bool = false
var _player_at_exit: bool = false
var _alive_enemies: Array[Enemy] = []
var _chamber_enemies: Array[Array] = []
var _chamber_gates: Array[Dictionary] = []
var _chamber_activated: Array[bool] = []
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
		_ambient_mote_timer = randf_range(0.42, 0.80)
		var origin_p: Vector3 = _player_ref.global_position if (_player_ref != null and is_instance_valid(_player_ref)) else global_position
		var pos: Vector3 = Vector3(origin_p.x + randf_range(-9.5, 9.5), 0.1, origin_p.z + randf_range(-9.5, 9.5))
		VFX.spawn_rising_motes(pos, _biome_mote_color, 1, randf_range(1.6, 2.8))

	if exit_prompt.visible:
		_exit_prompt_time += delta
		exit_prompt.position.y = 2.6 + sin(_exit_prompt_time * 4.2) * 0.08
	if _portal_veil != null and _portal_veil.visible and _portal_mat != null:
		_portal_mat.albedo_color.a = 0.24 + sin(Time.get_ticks_msec() * 0.005) * 0.07


func _unhandled_input(event: InputEvent) -> void:
	if not _is_cleared or not _player_at_exit or GameManager.is_game_over or GameManager.is_choosing_upgrade or GameManager.is_choosing_shrine or GameManager.is_in_shop:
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
	_chamber_enemies.clear()
	_chamber_gates.clear()
	_chamber_activated.clear()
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
		GameManager.set_ambient_mode("boss")
		total_chambers = 1
		current_chamber = 1
		_chamber_enemies.append([])
		_chamber_activated.append(true)
		_spawn_boss_encounter(depth, biome, markers)
		_spawn_biome_hazards(depth, 0.0, 0)
	else:
		GameManager.set_ambient_mode("crypt")
		# Multi-room Campaign floors (Option A): 2 connected chambers early, 2-3 chambers from floor 11+
		total_chambers = 2 if depth <= 10 else (3 if depth >= 16 or (depth % 2 == 0) else 2)
		current_chamber = 1
		for c: int in range(total_chambers):
			_chamber_enemies.append([])
			_chamber_activated.append(c == 0)

		if total_chambers > 1:
			_build_connected_chambers(total_chambers, torch_col)

		_spawn_chamber_destructibles(0.0)
		_spawn_regular_chamber_wave(depth, 0, markers)
		_spawn_biome_hazards(depth, 0.0, 0)

		for c: int in range(1, total_chambers):
			var z_off: float = -CHAMBER_SPACING_Z * float(c)
			_spawn_chamber_destructibles(z_off)
			_spawn_regular_chamber_wave(depth, c, markers)
			_spawn_biome_hazards(depth, z_off, c)

		if GameManager.is_shrine_floor(depth):
			var shrine_z: float = -CHAMBER_SPACING_Z * float(total_chambers - 1) if total_chambers > 1 else 0.0
			_spawn_blood_shrine(Vector3(-6.4, 0.0, shrine_z + 6.4))

		var act_num: int = biome["act"] as int
		var biome_name: String = biome["name"] as String
		var nm_tag: String = " [PESADILLA]" if GameManager.nightmare_mode else ""
		GameManager.banner_requested.emit(
			"PISO %d — ACTO %d: %s%s" % [depth, act_num, biome_name.to_upper(), nm_tag],
			"Sector de %d cámaras conectadas — Despeja cada sello" % total_chambers
		)

	GameManager.chamber_changed.emit(current_chamber, total_chambers)
	GameManager.set_enemies_remaining(_alive_enemies.size())

	var grace: SceneTreeTimer = get_tree().create_timer(0.55, false)
	grace.timeout.connect(_activate_chamber_one)


func _build_connected_chambers(num_chambers: int, torch_col: Color) -> void:
	var last_idx: int = num_chambers - 1
	var final_z: float = -CHAMBER_SPACING_Z * float(last_idx)

	# Relocate final exit portal and final chest marker to the deepest chamber
	exit_door_root.position.z = final_z - CHAMBER_WALL_HALF
	chest_spawn.position.z = final_z

	for c: int in range(last_idx):
		var z_gate: float = -CHAMBER_WALL_HALF - CHAMBER_SPACING_Z * float(c)
		var z_corr: float = -CHAMBER_WALL_HALF - 3.5 - CHAMBER_SPACING_Z * float(c)
		var z_next: float = -CHAMBER_SPACING_Z * float(c + 1)

		# 1. Locked gate archway separating Chamber c -> Bridge -> Chamber c+1
		var arch_inst: Node3D = LOCKED_GATE_ARCH_GLB.instantiate() as Node3D
		arch_inst.position = Vector3(0.0, 0.0, z_gate)
		geometry_root.add_child(arch_inst)

		var gate_bars: Node3D = arch_inst.find_child("Portcullis", true, false) as Node3D
		var gate_body: StaticBody3D = StaticBody3D.new()
		gate_body.collision_layer = 1
		gate_body.collision_mask = 0
		gate_body.position = Vector3(0.0, 1.25, z_gate)
		var gate_col: CollisionShape3D = CollisionShape3D.new()
		var gate_box: BoxShape3D = BoxShape3D.new()
		gate_box.size = Vector3(2.4, 2.5, 0.6)
		gate_col.shape = gate_box
		gate_body.add_child(gate_col)
		geometry_root.add_child(gate_body)

		var gate_light: OmniLight3D = OmniLight3D.new()
		gate_light.position = Vector3(0.0, 2.3, z_gate + 0.6)
		gate_light.light_color = Color(0.95, 0.18, 0.18, 1.0)
		gate_light.light_energy = 1.6
		gate_light.omni_range = 7.0
		geometry_root.add_child(gate_light)

		_chamber_gates.append({
			"bars": gate_bars,
			"shape": gate_col,
			"light": gate_light,
			"unlocked": false,
		})

		# 2. Spacious Modular Stone Bridge Corridor (7.0m span overlapping both chambers safely)
		for seg_dz: float in [1.75, -1.75]:
			var corr_inst: Node3D = CORRIDOR_SEGMENT_GLB.instantiate() as Node3D
			corr_inst.position = Vector3(0.0, 0.0, z_corr + seg_dz)
			corr_inst.scale = Vector3(1.0, 1.0, 0.96)
			geometry_root.add_child(corr_inst)

		var corr_body: StaticBody3D = StaticBody3D.new()
		corr_body.collision_layer = 1
		corr_body.collision_mask = 0
		corr_body.position = Vector3(0.0, 0.0, z_corr)
		var cf_col: CollisionShape3D = CollisionShape3D.new()
		var cf_box: BoxShape3D = BoxShape3D.new()
		cf_box.size = Vector3(4.6, 1.2, 9.2)
		cf_col.shape = cf_box
		cf_col.position = Vector3(0.0, -0.6, 0.0)
		corr_body.add_child(cf_col)
		for sx: float in [-1.85, 1.85]:
			var side_col: CollisionShape3D = CollisionShape3D.new()
			var side_box: BoxShape3D = BoxShape3D.new()
			side_box.size = Vector3(0.75, 2.8, 8.6)
			side_col.shape = side_box
			side_col.position = Vector3(sx, 1.4, 0.0)
			corr_body.add_child(side_col)
		geometry_root.add_child(corr_body)

		# 3. Connected Chamber c+1 (24x24 geometry + collision + props + entry trigger)
		_build_subchamber_geometry(c + 1, z_next, c + 1 == last_idx, torch_col)


func _build_subchamber_geometry(chamber_idx: int, z_center: float, is_final: bool, torch_col: Color) -> void:
	var sub_body: StaticBody3D = StaticBody3D.new()
	sub_body.collision_layer = 1
	sub_body.collision_mask = 0
	geometry_root.add_child(sub_body)

	var floor_col: CollisionShape3D = CollisionShape3D.new()
	var f_box: BoxShape3D = BoxShape3D.new()
	f_box.size = Vector3(25.0, 1.2, 25.0)
	floor_col.shape = f_box
	floor_col.position = Vector3(0.0, -0.6, z_center)
	sub_body.add_child(floor_col)

	# Side walls East/West
	for sx: float in [-CHAMBER_WALL_HALF, CHAMBER_WALL_HALF]:
		var w_col: CollisionShape3D = CollisionShape3D.new()
		var w_box: BoxShape3D = BoxShape3D.new()
		w_box.size = Vector3(1.0, 2.5, 22.0)
		w_col.shape = w_box
		w_col.position = Vector3(sx, 1.25, z_center)
		sub_body.add_child(w_col)

	# South half walls (2m opening at X in [-1, 1] connecting to bridge)
	for sx: float in [-6.5, 6.5]:
		var s_col: CollisionShape3D = CollisionShape3D.new()
		var s_box: BoxShape3D = BoxShape3D.new()
		s_box.size = Vector3(11.0, 2.5, 1.0)
		s_col.shape = s_box
		s_col.position = Vector3(sx, 1.25, z_center + CHAMBER_WALL_HALF)
		sub_body.add_child(s_col)

	# North half walls (opening leads to next bridge or final exit portal)
	for sx: float in [-6.5, 6.5]:
		var n_col: CollisionShape3D = CollisionShape3D.new()
		var n_box: BoxShape3D = BoxShape3D.new()
		n_box.size = Vector3(11.0, 2.5, 1.0)
		n_col.shape = n_box
		n_col.position = Vector3(sx, 1.25, z_center - CHAMBER_WALL_HALF)
		sub_body.add_child(n_col)

	# Exit threshold safety floor pad on final chamber so dashes into exit arch never hit void
	if is_final:
		var pad_col: CollisionShape3D = CollisionShape3D.new()
		var pad_box: BoxShape3D = BoxShape3D.new()
		pad_box.size = Vector3(4.4, 1.2, 3.2)
		pad_col.shape = pad_box
		pad_col.position = Vector3(0.0, -0.6, z_center - CHAMBER_WALL_HALF - 0.8)
		sub_body.add_child(pad_col)

	# Visual floor tiles & spike traps across 24x24 grid
	var trap_slot: Vector2i = Vector2i(7 if chamber_idx % 2 == 1 else -7, -1)
	for gx: int in TILE_GRID_COORDS:
		for gz: int in TILE_GRID_COORDS:
			var cell: Vector2i = Vector2i(gx, gz)
			if cell == trap_slot:
				var trap: Node3D = SPIKE_TRAP_SCENE.instantiate() as Node3D
				trap.position = Vector3(float(gx), 0.0, z_center + float(gz))
				geometry_root.add_child(trap)
			else:
				var tile: Node3D = FLOOR_TILE_GLB.instantiate() as Node3D
				tile.position = Vector3(float(gx), -0.2, z_center + float(gz))
				tile.rotation.y = float(absi(gx * 5 + gz * 11) % 4) * (PI * 0.5)
				geometry_root.add_child(tile)

	# Corners & Perimeter Walls (24x24)
	for spec: Array in [
		[Vector3(-11.0, 0.0, z_center + 11.0), 0.0],
		[Vector3(11.0, 0.0, z_center + 11.0), PI * 0.5],
		[Vector3(11.0, 0.0, z_center - 11.0), PI],
		[Vector3(-11.0, 0.0, z_center - 11.0), -PI * 0.5],
	]:
		var corner: Node3D = WALL_CORNER_GLB.instantiate() as Node3D
		corner.position = spec[0] as Vector3
		corner.rotation.y = spec[1] as float
		geometry_root.add_child(corner)

	for wz: float in [-9.0, -7.0, -5.0, -3.0, -1.0, 1.0, 3.0, 5.0, 7.0, 9.0]:
		_spawn_wall(geometry_root, Vector3(CHAMBER_WALL_HALF, 0.0, z_center + wz), PI * 0.5)
		_spawn_wall(geometry_root, Vector3(-CHAMBER_WALL_HALF, 0.0, z_center + wz), -PI * 0.5)
	for wx: float in [-9.0, -7.0, -5.0, -3.0, 3.0, 5.0, 7.0, 9.0]:
		_spawn_wall(geometry_root, Vector3(wx, 0.0, z_center + CHAMBER_WALL_HALF), 0.0)
		_spawn_wall(geometry_root, Vector3(wx, 0.0, z_center - CHAMBER_WALL_HALF), PI)
	for wx: float in [-1.5, 1.5]:
		for z_face: Array in [[z_center + CHAMBER_WALL_HALF, 0.0], [z_center - CHAMBER_WALL_HALF, PI]]:
			var hw: Node3D = WALL_STRAIGHT_GLB.instantiate() as Node3D
			hw.position = Vector3(wx, 0.0, z_face[0] as float)
			hw.rotation.y = z_face[1] as float
			hw.scale = Vector3(0.5, 1.0, 1.0)
			geometry_root.add_child(hw)

	# Cover pillars in alternating chambers (spaced wide so ambient props have ample room)
	if not is_final or chamber_idx % 2 == 1:
		for px: float in [-6.2, 6.2]:
			var p_col: CollisionShape3D = CollisionShape3D.new()
			var p_box: BoxShape3D = BoxShape3D.new()
			p_box.size = Vector3(1.0, 2.5, 1.0)
			p_col.shape = p_box
			p_col.position = Vector3(px, 1.25, z_center)
			sub_body.add_child(p_col)
			var p_vis: Node3D = PILLAR_GLB.instantiate() as Node3D
			p_vis.position = Vector3(px, 0.0, z_center)
			geometry_root.add_child(p_vis)

	# Biome Torches inside subchamber
	for side_x: float in [-10.85, 10.85]:
		for tz: float in [-4.5, 4.5]:
			var sconce: Node3D = TORCH_SCONCE_GLB.instantiate() as Node3D
			var inward_x: float = 1.0 if side_x < 0.0 else -1.0
			sconce.position = Vector3(side_x, 1.9, z_center + tz)
			sconce.rotation.y = -PI * 0.5 if inward_x > 0.0 else PI * 0.5
			geometry_root.add_child(sconce)
			var l_node: OmniLight3D = OmniLight3D.new()
			l_node.position = Vector3(side_x + inward_x * 0.45, 2.45, z_center + tz)
			l_node.light_color = torch_col
			l_node.light_energy = 2.4
			l_node.omni_range = 13.5
			geometry_root.add_child(l_node)

	# Trigger Area when player crosses bridge into this chamber
	var trig: Area3D = Area3D.new()
	trig.collision_layer = 32
	trig.collision_mask = 2
	trig.position = Vector3(0.0, 1.0, z_center + 9.2)
	var trig_col: CollisionShape3D = CollisionShape3D.new()
	var trig_box: BoxShape3D = BoxShape3D.new()
	trig_box.size = Vector3(6.5, 2.4, 3.6)
	trig_col.shape = trig_box
	trig.add_child(trig_col)
	geometry_root.add_child(trig)
	trig.body_entered.connect(func(body: Node3D) -> void:
		if body.is_in_group("player"):
			_activate_subchamber(chamber_idx)
	)


func _spawn_chamber_destructibles(z_center: float) -> void:
	var slots: Array[Vector3] = [
		Vector3(-8.4, 0.0, z_center + 7.2),
		Vector3(8.4, 0.0, z_center + 7.2),
		Vector3(-8.4, 0.0, z_center - 7.4),
		Vector3(8.4, 0.0, z_center - 7.4),
		Vector3(-9.2, 0.0, z_center + 0.8),
		Vector3(9.2, 0.0, z_center + 0.8),
	]
	slots.shuffle()
	var count: int = randi_range(3, 5)
	for i: int in range(count):
		var prop: DestructibleProp = DESTRUCTIBLE_SCENE.instantiate() as DestructibleProp
		add_child(prop)
		prop.global_position = slots[i]
		prop.configure("urn" if randf() < 0.45 else "barrel")


func _spawn_boss_encounter(depth: int, biome: Dictionary, markers: Array[Marker3D]) -> void:
	var boss_name: String = biome["boss_name"] as String
	var act_num: int = clampi(int(biome.get("act", 1)), 1, 5)
	var boss_scene: PackedScene = BOSS_WARDEN_SCENE
	var add_pool: Array[PackedScene] = [ENEMY_IRON_HALBERDIER_SCENE, ENEMY_ARCHER_SCENE]
	match act_num:
		2:
			boss_scene = BOSS_OSSUARY_LORD_SCENE
			add_pool = [ENEMY_PLAGUE_ZOMBIE_SCENE, ENEMY_BLIGHT_SPITTER_SCENE]
		3:
			boss_scene = BOSS_ASH_WARDEN_SCENE
			add_pool = [ENEMY_EMBER_KNIGHT_SCENE, ENEMY_PYRE_ACOLYTE_SCENE]
		4:
			boss_scene = BOSS_CRIMSON_EXECUTIONER_SCENE
			add_pool = [ENEMY_BLOOD_CULTIST_SCENE, ENEMY_CRIMSON_VAMPIRE_SCENE]
		5:
			boss_scene = BOSS_DREADLORD_SCENE
			add_pool = [ENEMY_VOID_SENTINEL_SCENE, ENEMY_SHADOW_STALKER_SCENE]
		_:
			boss_scene = BOSS_WARDEN_SCENE
			add_pool = [ENEMY_IRON_HALBERDIER_SCENE, ENEMY_ARCHER_SCENE]

	var boss: Enemy = _spawn_enemy_instance(boss_scene, Vector3(0.0, 0.1, -6.2), depth, 0, boss_name, false)

	for i: int in range(mini(add_pool.size(), markers.size())):
		var pos: Vector3 = markers[i].global_position
		if pos.distance_to(boss.global_position) < 2.6:
			pos = Vector3(-6.4 if i == 0 else 6.4, 0.1, -5.0)
		_spawn_enemy_instance(add_pool[i], pos, depth, 0)

	GameManager.banner_requested.emit("PISO %d — JEFE: %s" % [depth, boss_name], "Derrota al Guardián para reclamar el Cofre Real")


func _spawn_regular_chamber_wave(depth: int, chamber_idx: int, markers: Array[Marker3D]) -> void:
	var z_off: float = -CHAMBER_SPACING_Z * float(chamber_idx)
	var base_count: int = clampi(3 + int(depth / 10), 3, 6)
	if chamber_idx == total_chambers - 1 and total_chambers > 1:
		base_count = mini(base_count + 1, 6)
	var pool: Array[PackedScene] = _get_enemy_pool_for_depth(depth)

	var elite_idx: int = -1
	var elite_chance: float = clampf(0.18 + float(depth) * 0.015 + (0.30 if GameManager.nightmare_mode else 0.0), 0.0, 0.92)
	if (depth >= 3 or GameManager.nightmare_mode) and (chamber_idx == total_chambers - 1 or randf() < elite_chance):
		elite_idx = base_count - 1

	var spawn_offsets: Array[Vector3] = [
		Vector3(-6.8, 0.1, z_off - 6.2),
		Vector3(6.8, 0.1, z_off - 6.2),
		Vector3(0.0, 0.1, z_off - 7.8),
		Vector3(-7.4, 0.1, z_off + 1.8),
		Vector3(7.4, 0.1, z_off + 1.8),
		Vector3(0.0, 0.1, z_off - 2.4),
	]
	if chamber_idx == 0 and markers.size() >= base_count:
		for i: int in range(base_count):
			spawn_offsets[i] = markers[i].global_position

	for i: int in range(base_count):
		var chosen_scene: PackedScene = pool[randi() % pool.size()]
		var make_elite: bool = (i == elite_idx)
		_spawn_enemy_instance(chosen_scene, spawn_offsets[i], depth, chamber_idx, "", make_elite)


func _get_enemy_pool_for_depth(depth: int) -> Array[PackedScene]:
	var act_num: int = clampi((depth - 1) / 10 + 1, 1, 5)
	var pool: Array[PackedScene] = []
	match act_num:
		1:
			if depth <= 2:
				pool = [ENEMY_SKELETON_SCENE, ENEMY_CRYPT_HOUND_SCENE]
			else:
				pool = [ENEMY_SKELETON_SCENE, ENEMY_CRYPT_HOUND_SCENE, ENEMY_ARCHER_SCENE, ENEMY_IRON_HALBERDIER_SCENE, ENEMY_JAILER_ACOLYTE_SCENE]
		2:
			pool = [ENEMY_PLAGUE_ZOMBIE_SCENE, ENEMY_BLIGHT_SPITTER_SCENE, ENEMY_PLAGUE_PRIEST_SCENE, ENEMY_NECRO_SCENE, ENEMY_CRYPT_HOUND_SCENE]
		3:
			pool = [ENEMY_EMBER_KNIGHT_SCENE, ENEMY_PYRE_ACOLYTE_SCENE, ENEMY_CINDER_GOLEM_SCENE, ENEMY_BRUTE_SCENE, ENEMY_ARCHER_SCENE]
		4:
			pool = [ENEMY_BLOOD_CULTIST_SCENE, ENEMY_CRIMSON_VAMPIRE_SCENE, ENEMY_FLESH_ABOMINATION_SCENE, ENEMY_WRAITH_SCENE, ENEMY_NECRO_SCENE]
		_:
			pool = [ENEMY_VOID_SENTINEL_SCENE, ENEMY_ABYSS_MAGE_SCENE, ENEMY_SHADOW_STALKER_SCENE, ENEMY_WRAITH_SCENE, ENEMY_CRIMSON_VAMPIRE_SCENE]
	if GameManager.nightmare_mode and not (ENEMY_SHADOW_STALKER_SCENE in pool):
		pool.append(ENEMY_SHADOW_STALKER_SCENE)
	return pool


func _spawn_enemy_instance(scene: PackedScene, pos: Vector3, depth: int, chamber_idx: int, boss_name_override: String = "", make_elite: bool = false) -> Enemy:
	var enemy: Enemy = scene.instantiate() as Enemy
	enemies_container.add_child(enemy)
	enemy.global_position = pos
	enemy.configure_for_depth(depth, _player_ref, boss_name_override, make_elite)
	enemy.set_meta("chamber_idx", chamber_idx)
	enemy.died.connect(_on_enemy_died)
	enemy.summon_requested.connect(_on_enemy_summon_requested)
	_alive_enemies.append(enemy)
	if chamber_idx >= 0 and chamber_idx < _chamber_enemies.size():
		(_chamber_enemies[chamber_idx] as Array).append(enemy)
	return enemy


func _on_enemy_summon_requested(spawn_pos: Vector3) -> void:
	if _is_cleared or _alive_enemies.size() >= 10 or _player_ref == null:
		return
	var c_idx: int = clampi(current_chamber - 1, 0, maxi(total_chambers - 1, 0))
	var z_off: float = -CHAMBER_SPACING_Z * float(c_idx)
	var clamped: Vector3 = Vector3(clampf(spawn_pos.x, -8.8, 8.8), 0.1, clampf(spawn_pos.z, z_off - 8.8, z_off + 8.8))
	var act_num: int = clampi((_current_depth - 1) / 10 + 1, 1, 5)
	var summon_scene: PackedScene = ENEMY_SKELETON_SCENE
	match act_num:
		2: summon_scene = ENEMY_PLAGUE_ZOMBIE_SCENE
		3: summon_scene = ENEMY_EMBER_KNIGHT_SCENE
		4: summon_scene = ENEMY_BLOOD_CULTIST_SCENE
		5: summon_scene = ENEMY_SHADOW_STALKER_SCENE
	var summoned: Enemy = _spawn_enemy_instance(summon_scene, clamped, _current_depth, c_idx)
	summoned.activate()
	GameManager.set_enemies_remaining(_alive_enemies.size())


func _spawn_blood_shrine(pos: Vector3 = Vector3(-6.4, 0.0, 6.4)) -> void:
	var shrine: Node3D = BLOOD_SHRINE_SCENE.instantiate() as Node3D
	add_child(shrine)
	shrine.position = pos


func _spawn_biome_hazards(depth: int, z_off: float, chamber_idx: int) -> void:
	var act_num: int = clampi((depth - 1) / 10 + 1, 1, 5)
	if act_num == 2:
		for spec: Array in [[Vector3(-4.8, 0.0, z_off - 4.0), 0.0], [Vector3(4.8, 0.0, z_off + 3.4), 2.1]]:
			var hz: BiomeHazard = BiomeHazard.new()
			add_child(hz)
			hz.global_position = spec[0] as Vector3
			hz.configure("poison_vent", depth, float(spec[1]))
	elif act_num == 3:
		for spec: Array in [[Vector3(-4.8, 0.0, z_off + 3.4), 0.6], [Vector3(4.8, 0.0, z_off - 4.0), 2.5]]:
			var hz: BiomeHazard = BiomeHazard.new()
			add_child(hz)
			hz.global_position = spec[0] as Vector3
			hz.configure("magma_fissure", depth, float(spec[1]))
	elif act_num == 4:
		var totem: BloodTotem = BloodTotem.new()
		add_child(totem)
		totem.global_position = Vector3(-4.4 if chamber_idx % 2 == 0 else 4.4, 0.0, z_off - 3.0)
		totem.configure(depth)
	elif act_num == 5:
		var ob: BiomeHazard = BiomeHazard.new()
		add_child(ob)
		ob.global_position = Vector3(6.8 if chamber_idx % 2 == 0 else -6.8, 0.0, z_off - 4.4)
		ob.configure("void_obelisk", depth, 0.8)

	# Nightmare Mode adds an active Void Obelisk pressure hazard in any combat act!
	if GameManager.nightmare_mode and act_num < 5 and chamber_idx == total_chambers - 1:
		var nm_ob: BiomeHazard = BiomeHazard.new()
		add_child(nm_ob)
		nm_ob.global_position = Vector3(-6.8, 0.0, z_off - 4.4)
		nm_ob.configure("void_obelisk", depth, 1.4)


func _activate_chamber_one() -> void:
	_activate_subchamber(0)


func _activate_subchamber(chamber_idx: int) -> void:
	if not is_inside_tree() or chamber_idx < 0 or chamber_idx >= _chamber_enemies.size():
		return
	current_chamber = maxi(current_chamber, chamber_idx + 1)
	GameManager.chamber_changed.emit(current_chamber, total_chambers)
	if not _chamber_activated[chamber_idx]:
		_chamber_activated[chamber_idx] = true
		if chamber_idx > 0:
			GameManager.banner_requested.emit("CÁMARA %d / %d" % [chamber_idx + 1, total_chambers], "Emboscada en las profundidades")
	for e_var: Variant in (_chamber_enemies[chamber_idx] as Array):
		if e_var is Enemy and is_instance_valid(e_var as Enemy):
			(e_var as Enemy).activate()


func _on_enemy_died(enemy: Enemy) -> void:
	_alive_enemies.erase(enemy)
	var c_idx: int = int(enemy.get_meta("chamber_idx", 0))
	if c_idx >= 0 and c_idx < _chamber_enemies.size():
		var arr: Array = _chamber_enemies[c_idx] as Array
		arr.erase(enemy)
		if arr.is_empty() and c_idx < _chamber_gates.size():
			_unlock_chamber_gate.call_deferred(c_idx)

	GameManager.set_enemies_remaining(_alive_enemies.size())
	if _alive_enemies.is_empty() and not _is_cleared:
		_is_cleared = true
		_clear_room.call_deferred()


func _unlock_chamber_gate(gate_idx: int) -> void:
	if gate_idx < 0 or gate_idx >= _chamber_gates.size():
		return
	var g: Dictionary = _chamber_gates[gate_idx]
	if bool(g.get("unlocked", false)):
		return
	g["unlocked"] = true
	var g_shape: CollisionShape3D = g["shape"] as CollisionShape3D
	if g_shape != null:
		g_shape.set_deferred("disabled", true)
	var g_bars: Node3D = g["bars"] as Node3D
	if g_bars != null:
		var tw_b: Tween = create_tween()
		tw_b.tween_property(g_bars, "position:y", g_bars.position.y + 2.55, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	var g_light: OmniLight3D = g["light"] as OmniLight3D
	if g_light != null:
		g_light.light_color = Color(0.28, 0.92, 0.56, 1.0)
	GameManager.play_sfx("gate_open", 0.05)
	GameManager.request_camera_shake(0.12, 0.22)
	GameManager.banner_requested.emit("SELLO DE CÁMARA ROTO", "Avanza por el puente hacia la Cámara %d" % [gate_idx + 2])


func _clear_room() -> void:
	_is_cleared = true
	_spawn_chest()
	_unlock_exit_door()
	GameManager.notify_room_cleared()


func _spawn_chest() -> void:
	var chest_scene: PackedScene = CHEST_NORMAL_SCENE
	if GameManager.is_epic_chest_floor(_current_depth):
		chest_scene = CHEST_EPIC_SCENE
	elif GameManager.is_gold_chest_floor(_current_depth):
		chest_scene = CHEST_GOLD_SCENE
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

	var tile_coords: Array[int] = TILE_GRID_COORDS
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
		[Vector3(-11.0, 0.0, 11.0), 0.0],
		[Vector3(11.0, 0.0, 11.0), PI * 0.5],
		[Vector3(11.0, 0.0, -11.0), PI],
		[Vector3(-11.0, 0.0, -11.0), -PI * 0.5],
	]
	for spec: Array in corner_specs:
		var corner: Node3D = WALL_CORNER_GLB.instantiate() as Node3D
		corner.position = spec[0] as Vector3
		corner.rotation.y = spec[1] as float
		visuals.add_child(corner)

	for wx: float in [-9.0, -7.0, -5.0, -3.0, -1.0, 1.0, 3.0, 5.0, 7.0, 9.0]:
		_spawn_wall(visuals, Vector3(wx, 0.0, CHAMBER_WALL_HALF), 0.0)
	for wz: float in [-9.0, -7.0, -5.0, -3.0, -1.0, 1.0, 3.0, 5.0, 7.0, 9.0]:
		_spawn_wall(visuals, Vector3(CHAMBER_WALL_HALF, 0.0, wz), PI * 0.5)
		_spawn_wall(visuals, Vector3(-CHAMBER_WALL_HALF, 0.0, wz), -PI * 0.5)
	for wx: float in [-9.0, -7.0, -5.0, -3.0, 3.0, 5.0, 7.0, 9.0]:
		_spawn_wall(visuals, Vector3(wx, 0.0, -CHAMBER_WALL_HALF), PI)
	for wx: float in [-1.5, 1.5]:
		var half_wall: Node3D = WALL_STRAIGHT_GLB.instantiate() as Node3D
		half_wall.position = Vector3(wx, 0.0, -CHAMBER_WALL_HALF)
		half_wall.rotation.y = PI
		half_wall.scale = Vector3(0.5, 1.0, 1.0)
		visuals.add_child(half_wall)

	# Safety floor collision pad under ExitDoor archway (prevents void falls when dashing toward exit)
	var exit_pad_body: StaticBody3D = StaticBody3D.new()
	exit_pad_body.collision_layer = 1
	exit_pad_body.collision_mask = 0
	var exit_pad_col: CollisionShape3D = CollisionShape3D.new()
	var exit_pad_box: BoxShape3D = BoxShape3D.new()
	exit_pad_box.size = Vector3(4.4, 1.2, 3.2)
	exit_pad_col.shape = exit_pad_box
	exit_pad_col.position = Vector3(0.0, -0.6, -CHAMBER_WALL_HALF - 0.8)
	exit_pad_body.add_child(exit_pad_col)
	visuals.add_child(exit_pad_body)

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
