class_name Enemy
extends CharacterBody3D

signal died(enemy: Enemy)
signal summon_requested(spawn_pos: Vector3)

enum State { IDLE, CHASE, WINDUP, ATTACK, COOLDOWN, DEAD }

const GRAVITY: float = 24.0
const PROJECTILE_SCENE: PackedScene = preload("res://scenes/combat/Projectile.tscn")
const DROP_PICKUP_SCENE: PackedScene = preload("res://scenes/props/DropPickup.tscn")

@export var archetype: String = "skeleton"
@export var is_boss: bool = false
@export var is_elite: bool = false

@onready var visual_root: Node3D = $VisualRoot
@onready var hp_bar_fill: MeshInstance3D = $HealthBar3D/Fill
@onready var hp_bar_root: Node3D = $HealthBar3D

var max_health: float = 55.0
var current_health: float = 55.0
var attack_damage: float = 14.0
var move_speed: float = 3.4

var _attack_range: float = 1.95
var _hit_range: float = 2.25
var _preferred_min_dist: float = 0.0
var _windup_duration: float = 0.48
var _attack_duration: float = 0.20
var _cooldown_duration: float = 0.65
var _knockback_resist: float = 1.0
var _is_ranged: bool = false
var _aoe_radius: float = 0.0
var _phase_two: bool = false
var _attack_counter: int = 0
var _boss_title: String = ""

var _model_node: Node3D = null
var _tilt_pivot: Node3D = null
var _weapon_arm: Node3D = null
var _anim_player: AnimationPlayer = null
var _active_anim: String = ""
var _state: State = State.IDLE
var _state_timer: float = 0.0
var _target: Player = null
var _knockback_velocity: Vector3 = Vector3.ZERO
var _strafe_sign: float = 1.0
var _has_dealt_hit: bool = false

var _meshes: Array[MeshInstance3D] = []
var _flash_material: StandardMaterial3D
var _rim_windup_overlay: ShaderMaterial = null
var _rim_phase2_overlay: ShaderMaterial = null
var _rim_elite_overlay: ShaderMaterial = null
var _rim_chill_overlay: ShaderMaterial = null
var _is_flashing: bool = false

# Status effects from swords & gadgets
var _poison_timer: float = 0.0
var _poison_dps: float = 0.0
var _poison_tick: float = 0.0
var _burn_timer: float = 0.0
var _burn_dps: float = 0.0
var _burn_tick: float = 0.0
var _chill_timer: float = 0.0
var _chill_slow: float = 0.0
var _totem_buff_timer: float = 0.0
var _xp_reward: int = 18

# Exaggerated procedural animation & situational VFX state
var _anim_time: float = 0.0
var _base_model_y: float = 0.0
var _step_dust_timer: float = 0.0
var _ambient_fx_timer: float = 0.0
var _pose_lock_timer: float = 0.0
var _attack_recover_grace: float = 0.0
var _pose_tween: Tween = null
var _tilt_tween: Tween = null


func _ready() -> void:
	add_to_group("enemies")
	_anim_time = randf_range(0.0, TAU)
	_strafe_sign = -1.0 if randf() < 0.5 else 1.0
	for child: Node in visual_root.get_children():
		if child is Node3D:
			_model_node = child as Node3D
			break
	if _model_node == null:
		_model_node = visual_root
	if _model_node != visual_root:
		_tilt_pivot = Node3D.new()
		_tilt_pivot.name = "EnemyTiltPivot"
		visual_root.add_child(_tilt_pivot)
		_model_node.reparent(_tilt_pivot, true)
	_base_model_y = _model_node.position.y
	_weapon_arm = visual_root.find_child("WeaponArm", true, false) as Node3D
	_anim_player = visual_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_configure_animation_player()
	_collect_meshes(visual_root)

	var shadow: ContactShadow = ContactShadow.new()
	add_child(shadow)
	var heavy_shadow: bool = archetype in ["brute", "cinder_golem", "flesh_abomination", "plague_zombie"]
	shadow.setup(_tilt_pivot if _tilt_pivot != null else _model_node, 1.05 if is_boss else (0.82 if heavy_shadow else 0.58))

	_flash_material = StandardMaterial3D.new()
	_flash_material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	_flash_material.emission_enabled = true
	_flash_material.emission = Color(1.0, 1.0, 1.0, 1.0)
	_flash_material.emission_energy_multiplier = 2.0

	# Glowing Fresnel rim overlays preserve full armor/bone textures while clearly telegraphing danger!
	_rim_windup_overlay = VFX.create_rim_overlay(Color(1.0, 0.32, 0.08, 0.95), 2.7, 22.0, 1.75)
	_rim_phase2_overlay = VFX.create_rim_overlay(Color(1.0, 0.14, 0.18, 0.78), 3.0, 10.0, 1.45)
	_rim_elite_overlay = VFX.create_rim_overlay(Color(1.0, 0.78, 0.22, 0.85), 2.9, 9.0, 1.55)
	_rim_chill_overlay = VFX.create_rim_overlay(Color(0.32, 0.88, 1.0, 0.80), 2.6, 8.0, 1.35)

	_update_health_bar()


func configure_for_depth(depth: int, player_ref: Player, boss_name_override: String = "", make_elite: bool = false) -> void:
	_target = player_ref
	is_elite = make_elite and not is_boss
	var eff_depth: int = GameManager.get_effective_enemy_depth(depth)
	var f: float = float(maxi(eff_depth - 1, 0))
	var hp_scale: float = 1.0 + f * 0.14 + pow(f, 1.32) * 0.032
	var dmg_scale: float = (1.0 + f * 0.042) * GameManager.enemy_damage_mult
	var base_xp: int = 18

	match archetype:
		"archer":
			max_health = 40.0 * hp_scale
			attack_damage = 10.5 * dmg_scale
			move_speed = 3.2 + minf(f * 0.04, 1.2)
			base_xp = 16
			_is_ranged = true
			_attack_range = 8.8
			_preferred_min_dist = 4.6
			_windup_duration = 0.55
			_attack_duration = 0.18
			_cooldown_duration = 1.12
		"necromancer":
			max_health = 64.0 * hp_scale
			attack_damage = 13.0 * dmg_scale
			move_speed = 2.7 + minf(f * 0.03, 1.0)
			base_xp = 24
			_is_ranged = true
			_attack_range = 9.5
			_preferred_min_dist = 5.2
			_windup_duration = 0.50
			_attack_duration = 0.22
			_cooldown_duration = 1.38
		"brute":
			max_health = 118.0 * hp_scale
			attack_damage = 18.5 * dmg_scale
			move_speed = 2.5 + minf(f * 0.03, 1.1)
			base_xp = 38
			_attack_range = 2.5
			_hit_range = 3.2
			_aoe_radius = 3.1
			_windup_duration = 0.62
			_attack_duration = 0.24
			_cooldown_duration = 0.98
			_knockback_resist = 0.25
		"wraith":
			max_health = 52.0 * hp_scale
			attack_damage = 14.5 * dmg_scale
			move_speed = 5.0 + minf(f * 0.05, 1.8)
			base_xp = 26
			_attack_range = 2.4
			_hit_range = 2.65
			_windup_duration = 0.34
			_attack_duration = 0.20
			_cooldown_duration = 0.52
		"crypt_hound":
			max_health = 38.0 * hp_scale
			attack_damage = 11.0 * dmg_scale
			move_speed = 5.3 + minf(f * 0.05, 1.8)
			base_xp = 18
			_attack_range = 2.05
			_hit_range = 2.35
			_windup_duration = 0.28
			_attack_duration = 0.16
			_cooldown_duration = 0.48
		"iron_halberdier":
			max_health = 82.0 * hp_scale
			attack_damage = 15.0 * dmg_scale
			move_speed = 3.0 + minf(f * 0.03, 1.1)
			base_xp = 24
			_attack_range = 2.55
			_hit_range = 2.90
			_windup_duration = 0.44
			_attack_duration = 0.20
			_cooldown_duration = 0.72
			_knockback_resist = 0.45
		"jailer_acolyte":
			max_health = 70.0 * hp_scale
			attack_damage = 14.0 * dmg_scale
			move_speed = 3.25 + minf(f * 0.03, 1.2)
			base_xp = 22
			_attack_range = 2.15
			_hit_range = 2.45
			_windup_duration = 0.44
			_attack_duration = 0.20
			_cooldown_duration = 0.68
			_knockback_resist = 0.65
		"plague_zombie":
			max_health = 96.0 * hp_scale
			attack_damage = 15.5 * dmg_scale
			move_speed = 2.75 + minf(f * 0.03, 1.1)
			base_xp = 28
			_attack_range = 2.2
			_hit_range = 2.55
			_aoe_radius = 2.6
			_windup_duration = 0.56
			_attack_duration = 0.22
			_cooldown_duration = 0.88
			_knockback_resist = 0.35
		"blight_spitter":
			max_health = 46.0 * hp_scale
			attack_damage = 11.5 * dmg_scale
			move_speed = 3.4 + minf(f * 0.04, 1.2)
			base_xp = 22
			_is_ranged = true
			_attack_range = 9.2
			_preferred_min_dist = 4.8
			_windup_duration = 0.52
			_attack_duration = 0.18
			_cooldown_duration = 1.06
		"plague_priest":
			max_health = 68.0 * hp_scale
			attack_damage = 13.5 * dmg_scale
			move_speed = 2.8 + minf(f * 0.03, 1.0)
			base_xp = 28
			_is_ranged = true
			_attack_range = 9.6
			_preferred_min_dist = 5.4
			_windup_duration = 0.48
			_attack_duration = 0.22
			_cooldown_duration = 1.30
		"ember_knight":
			max_health = 78.0 * hp_scale
			attack_damage = 16.0 * dmg_scale
			move_speed = 3.8 + minf(f * 0.04, 1.4)
			base_xp = 28
			_attack_range = 2.15
			_hit_range = 2.45
			_windup_duration = 0.34
			_attack_duration = 0.18
			_cooldown_duration = 0.56
			_knockback_resist = 0.55
		"pyre_acolyte":
			max_health = 62.0 * hp_scale
			attack_damage = 14.0 * dmg_scale
			move_speed = 3.0 + minf(f * 0.03, 1.1)
			base_xp = 26
			_is_ranged = true
			_attack_range = 9.8
			_preferred_min_dist = 5.2
			_windup_duration = 0.46
			_attack_duration = 0.20
			_cooldown_duration = 1.18
		"cinder_golem":
			max_health = 136.0 * hp_scale
			attack_damage = 20.0 * dmg_scale
			move_speed = 2.45 + minf(f * 0.03, 1.0)
			base_xp = 42
			_attack_range = 2.65
			_hit_range = 3.35
			_aoe_radius = 3.35
			_windup_duration = 0.64
			_attack_duration = 0.24
			_cooldown_duration = 1.02
			_knockback_resist = 0.20
		"blood_cultist":
			max_health = 48.0 * hp_scale
			attack_damage = 14.0 * dmg_scale
			move_speed = 4.45 + minf(f * 0.04, 1.6)
			base_xp = 24
			_attack_range = 1.95
			_hit_range = 2.25
			_windup_duration = 0.30
			_attack_duration = 0.16
			_cooldown_duration = 0.50
		"crimson_vampire":
			max_health = 76.0 * hp_scale
			attack_damage = 16.5 * dmg_scale
			move_speed = 4.35 + minf(f * 0.04, 1.5)
			base_xp = 32
			_attack_range = 2.25
			_hit_range = 2.55
			_windup_duration = 0.32
			_attack_duration = 0.18
			_cooldown_duration = 0.54
			_knockback_resist = 0.65
		"flesh_abomination":
			max_health = 142.0 * hp_scale
			attack_damage = 21.0 * dmg_scale
			move_speed = 2.55 + minf(f * 0.03, 1.0)
			base_xp = 44
			_attack_range = 2.7
			_hit_range = 3.4
			_aoe_radius = 3.4
			_windup_duration = 0.62
			_attack_duration = 0.24
			_cooldown_duration = 0.96
			_knockback_resist = 0.18
		"void_sentinel":
			max_health = 104.0 * hp_scale
			attack_damage = 18.0 * dmg_scale
			move_speed = 3.4 + minf(f * 0.03, 1.2)
			base_xp = 36
			_attack_range = 2.65
			_hit_range = 2.95
			_windup_duration = 0.40
			_attack_duration = 0.20
			_cooldown_duration = 0.66
			_knockback_resist = 0.35
		"abyss_mage":
			max_health = 74.0 * hp_scale
			attack_damage = 15.5 * dmg_scale
			move_speed = 3.0 + minf(f * 0.03, 1.1)
			base_xp = 34
			_is_ranged = true
			_attack_range = 10.2
			_preferred_min_dist = 5.4
			_windup_duration = 0.45
			_attack_duration = 0.22
			_cooldown_duration = 1.16
		"shadow_stalker":
			max_health = 66.0 * hp_scale
			attack_damage = 17.0 * dmg_scale
			move_speed = 5.2 + minf(f * 0.05, 1.8)
			base_xp = 36
			_attack_range = 2.5
			_hit_range = 2.8
			_windup_duration = 0.31
			_attack_duration = 0.18
			_cooldown_duration = 0.48
		"boss_warden":
			is_boss = true
			var boss_act: float = float(maxi((eff_depth - 1) / 10, 0))
			max_health = 460.0 + f * 48.0 + pow(boss_act, 1.45) * 260.0
			attack_damage = 22.0 * dmg_scale
			move_speed = 3.6 + minf(f * 0.03, 1.4)
			base_xp = 140
			_attack_range = 3.2
			_hit_range = 3.8
			_aoe_radius = 3.6
			_windup_duration = 0.58
			_attack_duration = 0.24
			_cooldown_duration = 0.82
			_knockback_resist = 0.15
		"boss_ossuary_lord":
			is_boss = true
			var os_act: float = float(maxi((eff_depth - 1) / 10, 0))
			max_health = 520.0 + f * 52.0 + pow(os_act, 1.45) * 280.0
			attack_damage = 22.5 * dmg_scale
			move_speed = 3.55 + minf(f * 0.03, 1.35)
			base_xp = 180
			_attack_range = 3.3
			_hit_range = 3.9
			_aoe_radius = 3.8
			_windup_duration = 0.56
			_attack_duration = 0.24
			_cooldown_duration = 0.82
			_knockback_resist = 0.15
		"boss_ash_warden":
			is_boss = true
			var ash_act: float = float(maxi((eff_depth - 1) / 10, 0))
			max_health = 580.0 + f * 56.0 + pow(ash_act, 1.45) * 300.0
			attack_damage = 23.5 * dmg_scale
			move_speed = 3.65 + minf(f * 0.03, 1.4)
			base_xp = 230
			_attack_range = 3.45
			_hit_range = 4.05
			_aoe_radius = 4.0
			_windup_duration = 0.54
			_attack_duration = 0.24
			_cooldown_duration = 0.78
			_knockback_resist = 0.12
		"boss_crimson_executioner":
			is_boss = true
			var cr_act: float = float(maxi((eff_depth - 1) / 10, 0))
			max_health = 660.0 + f * 62.0 + pow(cr_act, 1.45) * 320.0
			attack_damage = 24.0 * dmg_scale
			move_speed = 3.85 + minf(f * 0.03, 1.45)
			base_xp = 280
			_attack_range = 3.55
			_hit_range = 4.15
			_aoe_radius = 4.1
			_windup_duration = 0.52
			_attack_duration = 0.24
			_cooldown_duration = 0.76
			_knockback_resist = 0.10
		"boss_dreadlord":
			is_boss = true
			max_health = 1750.0 + f * 68.0
			attack_damage = 24.5 * dmg_scale
			move_speed = 4.0 + minf(f * 0.02, 1.5)
			base_xp = 320
			_attack_range = 3.6
			_hit_range = 4.2
			_aoe_radius = 4.0
			_windup_duration = 0.50
			_attack_duration = 0.24
			_cooldown_duration = 0.76
			_knockback_resist = 0.10
		_:  # "skeleton"
			max_health = 56.0 * hp_scale
			attack_damage = 12.0 * dmg_scale
			move_speed = 3.4 + minf(f * 0.04, 1.5)
			base_xp = 18
			_attack_range = 1.95
			_hit_range = 2.25
			_windup_duration = 0.36
			_attack_duration = 0.18
			_cooldown_duration = 0.60

	if is_elite:
		max_health *= 1.50
		attack_damage *= 1.15
		move_speed *= 1.18
		visual_root.scale = Vector3(1.20, 1.20, 1.20)
		_refresh_overlay()

	if GameManager.nightmare_mode:
		max_health *= 1.25
		attack_damage *= 1.15
		move_speed *= 1.08

	var xp_val: float = float(base_xp) + float(eff_depth) * 1.4
	if is_elite:
		xp_val *= 1.65
	if GameManager.nightmare_mode:
		xp_val *= 1.65
	_xp_reward = int(roundf(xp_val))

	current_health = max_health
	_update_health_bar()

	if is_boss:
		_boss_title = boss_name_override if not boss_name_override.is_empty() else GameManager.get_biome_data(depth)["boss_name"] as String
		hp_bar_root.visible = false
		GameManager.notify_boss_spawned(_boss_title, max_health)

	_play_spawn_entrance()


func activate() -> void:
	if _state == State.IDLE:
		_state = State.CHASE


func _process(delta: float) -> void:
	if hp_bar_root != null and hp_bar_root.visible:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			hp_bar_root.global_basis = cam.global_transform.basis

	if _state == State.DEAD:
		return

	if _pose_lock_timer > 0.0:
		_pose_lock_timer = maxf(_pose_lock_timer - delta, 0.0)

	_update_procedural_motion(delta)
	_update_ambient_vfx(delta)


func _physics_process(delta: float) -> void:
	if _state == State.DEAD or GameManager.is_game_over:
		return

	_update_status_effects(delta)
	if _state == State.DEAD:
		return

	if _target == null or not is_instance_valid(_target):
		var players: Array[Node] = get_tree().get_nodes_in_group("player")
		if not players.is_empty() and players[0] is Player:
			_target = players[0] as Player
		else:
			return

	var to_player: Vector3 = _target.global_position - global_position
	to_player.y = 0.0
	var dist_to_player: float = to_player.length()
	var dir_to_player: Vector3 = to_player.normalized() if dist_to_player > 0.001 else Vector3.FORWARD
	var chill_move_mult: float = (1.0 - _chill_slow) if _chill_timer > 0.0 else 1.0
	var chill_action_rate: float = (1.0 - _chill_slow * 0.55) if _chill_timer > 0.0 else 1.0
	var totem_mult: float = 1.18 if _totem_buff_timer > 0.0 else 1.0

	match _state:
		State.IDLE:
			velocity.x = _knockback_velocity.x
			velocity.z = _knockback_velocity.z

		State.CHASE:
			var sep: Vector3 = _compute_separation()
			var tangent: Vector3 = Vector3(-dir_to_player.z, 0.0, dir_to_player.x) * _strafe_sign
			var desired_dir: Vector3 = dir_to_player
			var spd_factor: float = 1.0
			if _is_ranged and dist_to_player < _preferred_min_dist:
				desired_dir = (-dir_to_player + tangent * 0.45 + sep * 0.8).normalized()
			elif _is_ranged and dist_to_player <= _attack_range:
				desired_dir = (tangent * 0.72 + sep * 0.7).normalized()
				spd_factor = 0.62
			elif archetype == "wraith" or archetype == "shadow_stalker":
				var weave: Vector3 = tangent * sin(_anim_time * 1.45) * 0.58
				desired_dir = (dir_to_player + weave + sep * 0.65).normalized()
			else:
				desired_dir = (dir_to_player + sep * 0.65).normalized()

			var spd: float = move_speed * spd_factor * chill_move_mult * totem_mult * (1.22 if _phase_two else 1.0)
			velocity.x = lerpf(velocity.x, desired_dir.x * spd, clampf(delta * 12.0, 0.0, 1.0)) + _knockback_velocity.x
			velocity.z = lerpf(velocity.z, desired_dir.z * spd, clampf(delta * 12.0, 0.0, 1.0)) + _knockback_velocity.z
			_face_direction(dir_to_player, delta)

			var boss_ranged_ready: bool = is_boss and (_attack_counter % 2 == 1) and dist_to_player <= 11.0
			if dist_to_player <= _attack_range or boss_ranged_ready:
				_enter_windup()

		State.WINDUP:
			velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 10.0, 0.0, 1.0)) + _knockback_velocity.x
			velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 10.0, 0.0, 1.0)) + _knockback_velocity.z
			_face_direction(dir_to_player, delta * 0.75)
			_state_timer -= delta * chill_action_rate
			if _state_timer <= 0.0:
				_enter_attack(dir_to_player)

		State.ATTACK:
			_state_timer -= delta
			velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 14.0, 0.0, 1.0)) + _knockback_velocity.x
			velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 14.0, 0.0, 1.0)) + _knockback_velocity.z
			if not _has_dealt_hit and not _is_ranged:
				_check_melee_hit(dist_to_player, dir_to_player)
			if _state_timer <= 0.0:
				_enter_cooldown()

		State.COOLDOWN:
			_attack_recover_grace = maxf(_attack_recover_grace - delta, 0.0)
			var recover_ramp: float = 1.0 - clampf(_attack_recover_grace / 0.16, 0.0, 1.0)
			var cd_tangent: Vector3 = Vector3(-dir_to_player.z, 0.0, dir_to_player.x) * _strafe_sign
			var cd_dir: Vector3 = Vector3.ZERO
			var cd_spd: float = 0.0
			if _is_ranged:
				cd_dir = (-dir_to_player * 0.55 + cd_tangent).normalized() if dist_to_player < _preferred_min_dist * 0.8 else cd_tangent
				cd_spd = move_speed * 0.52 * chill_move_mult * recover_ramp
			elif archetype == "wraith" or archetype == "shadow_stalker" or archetype == "skeleton" or archetype == "blood_cultist" or archetype == "crimson_vampire":
				cd_dir = cd_tangent
				cd_spd = move_speed * 0.42 * chill_move_mult * recover_ramp
			velocity.x = lerpf(velocity.x, cd_dir.x * cd_spd, clampf(delta * 8.0, 0.0, 1.0)) + _knockback_velocity.x
			velocity.z = lerpf(velocity.z, cd_dir.z * cd_spd, clampf(delta * 8.0, 0.0, 1.0)) + _knockback_velocity.z
			_face_direction(dir_to_player, delta * 0.7)
			_state_timer -= delta * chill_action_rate
			if _state_timer <= 0.0:
				_state = State.CHASE

	_knockback_velocity = _knockback_velocity.move_toward(Vector3.ZERO, delta * 24.0)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	move_and_slide()


func take_damage(amount: float, knockback_impulse: Vector3) -> void:
	if _state == State.DEAD:
		return

	current_health = maxf(current_health - amount, 0.0)
	_knockback_velocity = Vector3(knockback_impulse.x, 0.0, knockback_impulse.z) * _knockback_resist
	_update_health_bar()
	_trigger_hit_flash()
	_trigger_hit_recoil(knockback_impulse)
	VFX.spawn_burst(global_position, _get_hit_spark_color(), 8, 1.7, 0.12)
	if current_health > 0.0:
		var spectral_hurt: bool = archetype in ["wraith", "shadow_stalker", "abyss_mage", "plague_priest"]
		GameManager.play_sfx_at("enemy_hurt_ghost" if spectral_hurt else "enemy_hurt_bone", global_position, 0.12)

	if is_boss:
		if not _phase_two and current_health > 0.0 and current_health <= max_health * 0.5:
			_trigger_boss_phase_two()
		GameManager.notify_boss_hp_changed(current_health, max_health, _phase_two)

	if _state == State.IDLE:
		_state = State.CHASE

	if current_health <= 0.0:
		_die(knockback_impulse)


func _play_spawn_entrance() -> void:
	if _model_node == null:
		return
	var ring_color: Color = Color(0.95, 0.16, 0.22, 0.85) if is_boss else Color(0.55, 0.25, 0.85, 0.72)
	var radius: float = 3.2 if is_boss else 1.6
	VFX.spawn_ring(global_position, ring_color, radius, 0.44 if is_boss else 0.32)
	VFX.spawn_rising_motes(global_position, ring_color.lightened(0.2), 14 if is_boss else 6, 2.2 if is_boss else 1.4)
	GameManager.play_sfx_at("enemy_spawn", global_position, 0.14)
	if is_boss:
		GameManager.play_sfx_at("boss_roar", global_position, 0.02)
		GameManager.request_camera_shake(0.30, 0.45)

	_pose_lock_timer = 0.40 if is_boss else 0.30
	if _anim_player != null:
		_model_node.scale = Vector3(0.15, 0.15, 0.15)
		_model_node.position.y = _base_model_y
		var start_anim: String = "Attack_Roar" if (is_boss and _anim_player.has_animation("Attack_Roar")) else "Idle"
		_play_skeletal_anim(start_anim, 0.0, 1.4 if start_anim == "Attack_Roar" else 1.0, true)
		var tw_skel: Tween = create_tween()
		tw_skel.tween_property(_model_node, "scale", Vector3.ONE, 0.36 if is_boss else 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	_model_node.scale = Vector3(0.08, 1.75, 0.08)
	_model_node.position.y = _base_model_y + (0.9 if is_boss else 0.45)
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(_model_node, "scale", Vector3.ONE, 0.38 if is_boss else 0.30).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_model_node, "position:y", _base_model_y, 0.30 if is_boss else 0.24).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _configure_animation_player() -> void:
	if _anim_player == null:
		return
	for anim_name: String in _anim_player.get_animation_list():
		var anim: Animation = _anim_player.get_animation(anim_name)
		if anim == null:
			continue
		if anim_name == "Idle" or anim_name == "Walk" or anim_name == "Run":
			anim.loop_mode = Animation.LOOP_LINEAR
		else:
			anim.loop_mode = Animation.LOOP_NONE
	_play_skeletal_anim("Idle", 0.0, 1.0, true)


func _play_skeletal_anim(anim_name: String, blend: float = 0.14, speed: float = 1.0, force_restart: bool = false) -> bool:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return false
	if not force_restart and _active_anim == anim_name and _anim_player.is_playing():
		_anim_player.speed_scale = speed
		return true
	_active_anim = anim_name
	_anim_player.speed_scale = speed
	_anim_player.play(anim_name, blend, 1.0)
	return true


func _get_next_attack_anim_info() -> Dictionary:
	var next_counter: int = _attack_counter + 1
	match archetype:
		"skeleton", "ember_knight", "blood_cultist", "crimson_vampire":
			return {"name": "Attack_Sword", "strike": 0.32}
		"archer", "blight_spitter":
			return {"name": "Attack_Bow", "strike": 0.58}
		"crypt_hound":
			return {"name": "Attack_Bite", "strike": 0.30}
		"iron_halberdier", "void_sentinel":
			return {"name": "Attack_Halberd", "strike": 0.42}
		"necromancer", "plague_priest", "pyre_acolyte", "abyss_mage":
			return {"name": "Attack_Cast", "strike": 0.44}
		"brute", "jailer_acolyte", "plague_zombie", "cinder_golem", "flesh_abomination":
			return {"name": "Attack_Smash", "strike": 0.56}
		"wraith", "shadow_stalker":
			return {"name": "Attack_Scythe", "strike": 0.35}
		"boss_warden", "boss_ossuary_lord", "boss_ash_warden", "boss_crimson_executioner":
			if (next_counter % 2) != 0:
				return {"name": "Attack_Slam", "strike": 0.58}
			return {"name": "Attack_Slash", "strike": 0.46}
		"boss_dreadlord":
			if (next_counter % 3) == 0:
				return {"name": "Attack_Roar", "strike": 0.37}
			return {"name": "Attack_Halberd", "strike": 0.48}
		_:
			return {"name": "", "strike": 0.5}


func _trigger_boss_phase_two() -> void:
	_phase_two = true
	_pose_lock_timer = 0.45
	GameManager.play_sfx_at("boss_phase2", global_position, 0.0)
	GameManager.request_camera_shake(0.45, 0.40)
	GameManager.request_hitstop(0.06)
	VFX.spawn_ring(global_position, Color(1.0, 0.22, 0.14, 0.9), 5.4, 0.50)
	VFX.spawn_burst(global_position, Color(1.0, 0.35, 0.15, 1.0), 20, 2.8, 0.17)
	VFX.spawn_rising_motes(global_position, Color(1.0, 0.45, 0.18, 1.0), 18, 3.2)
	GameManager.banner_requested.emit(_boss_title, "¡FASE II — FURIA DESATADA!")
	_refresh_overlay()

	if _anim_player != null:
		_pose_lock_timer = 0.85
		if _anim_player.has_animation("Attack_Roar"):
			_play_skeletal_anim("Attack_Roar", 0.08, 1.3, true)
		elif _anim_player.has_animation("Attack_Slam"):
			_play_skeletal_anim("Attack_Slam", 0.08, 1.3, true)
		return

	# Dramatic boss rage roar rear-back & swell!
	if _model_node != null:
		if _pose_tween != null and _pose_tween.is_running():
			_pose_tween.kill()
		_pose_tween = create_tween()
		_pose_tween.set_parallel(true)
		_pose_tween.tween_property(_model_node, "rotation_degrees:x", 32.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_pose_tween.tween_property(_model_node, "scale", Vector3(1.26, 1.26, 1.26), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_pose_tween.tween_property(_model_node, "position:y", _base_model_y + 0.55, 0.18)
		_pose_tween.chain().set_parallel(true)
		_pose_tween.tween_property(_model_node, "rotation_degrees:x", 0.0, 0.24).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_pose_tween.tween_property(_model_node, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_pose_tween.tween_property(_model_node, "position:y", _base_model_y, 0.20).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _update_procedural_motion(delta: float) -> void:
	if _model_node == null or _pose_lock_timer > 0.0:
		return

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var is_moving: bool = horiz_speed > 0.35 and _state == State.CHASE
	var speed_mult: float = 1.28 if _phase_two else 1.0

	if _anim_player != null:
		_anim_time += delta * (10.2 if is_moving else 3.8) * speed_mult
		var tilt_target_rot: Vector3 = Vector3.ZERO
		var tilt_target_scale: Vector3 = Vector3.ONE
		var tilt_target_y: float = 0.0
		var tilt_w: float = clampf(delta * 12.0, 0.0, 1.0)
		var anim_moving: bool = horiz_speed > 0.35 and (_state == State.CHASE or (_state == State.COOLDOWN and _attack_recover_grace <= 0.0))
		var active_clip_spd: float = 1.0
		var using_run_clip: bool = false
		if _state != State.WINDUP and _state != State.ATTACK:
			if anim_moving:
				var want_run: bool = false
				if _state == State.CHASE and _anim_player.has_animation("Run"):
					match archetype:
						"crypt_hound":
							want_run = horiz_speed > 2.35
						"wraith", "shadow_stalker", "blood_cultist", "crimson_vampire":
							want_run = horiz_speed > 3.2
						"skeleton", "ember_knight":
							want_run = horiz_speed > 2.85
						"boss_warden", "boss_ossuary_lord", "boss_ash_warden", "boss_crimson_executioner", "boss_dreadlord":
							want_run = _phase_two and horiz_speed > 4.0
						_:
							want_run = false
				if want_run:
					using_run_clip = true
					var run_ref: float = 3.85
					match archetype:
						"crypt_hound":
							run_ref = 3.90
						"archer", "blight_spitter":
							run_ref = 3.99
						"necromancer", "plague_priest", "pyre_acolyte", "abyss_mage":
							run_ref = 1.95
						"brute", "cinder_golem", "flesh_abomination", "plague_zombie":
							run_ref = 3.15
						"wraith", "shadow_stalker":
							run_ref = 4.65
						"boss_warden", "boss_ossuary_lord", "boss_ash_warden", "boss_crimson_executioner":
							run_ref = 4.49
						"boss_dreadlord":
							run_ref = 4.97
						_:
							run_ref = 3.85
					active_clip_spd = clampf(horiz_speed / run_ref, 0.82, 1.42)
					_play_skeletal_anim("Run", 0.16, active_clip_spd)
				else:
					var walk_ref: float = 1.50
					match archetype:
						"crypt_hound":
							walk_ref = 1.95
						"skeleton", "ember_knight", "blood_cultist", "crimson_vampire":
							walk_ref = 1.45
						"brute", "cinder_golem", "flesh_abomination", "plague_zombie", "iron_halberdier", "jailer_acolyte", "void_sentinel":
							walk_ref = 1.45
						"necromancer", "plague_priest", "pyre_acolyte", "abyss_mage":
							walk_ref = 1.55
						"archer", "blight_spitter":
							walk_ref = 1.70
						"boss_warden", "boss_ossuary_lord", "boss_ash_warden", "boss_crimson_executioner":
							walk_ref = 1.95
						"boss_dreadlord":
							walk_ref = 2.15
						"wraith", "shadow_stalker":
							walk_ref = 2.65
						_:
							walk_ref = 1.50
					active_clip_spd = clampf(horiz_speed / walk_ref, 0.78, 1.75)
					_play_skeletal_anim("Walk", 0.16, active_clip_spd)
			elif not (_state == State.COOLDOWN and _active_anim.begins_with("Attack_") and _anim_player.is_playing()):
				_play_skeletal_anim("Idle", 0.22, speed_mult)
		# Keep IK feet grounded on legged units; preserve spectral hover on Wraith / Shadow Stalker.
		if _tilt_pivot != null and _state != State.WINDUP and _state != State.ATTACK and (_tilt_tween == null or not _tilt_tween.is_running()):
			var local_v: Vector3 = visual_root.global_transform.basis.inverse() * velocity
			var roll_lean: float = -clampf(local_v.x / maxf(move_speed, 0.5), -1.0, 1.0) * 9.0
			if archetype == "wraith" or archetype == "shadow_stalker":
				tilt_target_y = 0.14 + sin(_anim_time * 1.1) * 0.09
				tilt_target_rot = Vector3(-12.0 if anim_moving else -4.0, 0.0, sin(_anim_time * 0.85) * 6.5 + roll_lean)
				tilt_target_scale = Vector3(0.97, 1.03, 1.0)
			elif anim_moving:
				tilt_target_y = 0.0
				tilt_target_rot = Vector3(0.0, 0.0, roll_lean * 0.45)
				tilt_target_scale = Vector3.ONE
			else:
				tilt_target_y = 0.0
				tilt_target_rot = Vector3.ZERO
				tilt_target_scale = Vector3.ONE
			_tilt_pivot.position.y = lerpf(_tilt_pivot.position.y, tilt_target_y, tilt_w)
			_tilt_pivot.rotation_degrees = _tilt_pivot.rotation_degrees.lerp(tilt_target_rot, tilt_w)
			_tilt_pivot.scale = _tilt_pivot.scale.lerp(tilt_target_scale, tilt_w)
		if is_moving:
			_step_dust_timer -= delta
			if _step_dust_timer <= 0.0:
				var step_interval: float = (0.285 if using_run_clip else 0.48) / maxf(active_clip_spd, 0.5)
				if archetype in ["brute", "cinder_golem", "flesh_abomination", "plague_zombie"] or is_boss:
					_step_dust_timer = step_interval
					GameManager.play_sfx_at("heavy_step", global_position, 0.10)
					VFX.spawn_dust(global_position, Color(0.48, 0.42, 0.38, 0.55), 3)
					if is_boss:
						GameManager.request_camera_shake(0.05, 0.08)
				elif archetype in ["skeleton", "archer", "crypt_hound", "iron_halberdier"]:
					_step_dust_timer = step_interval
					GameManager.play_sfx_at("bone_step", global_position, 0.14)
		return

	_anim_time += delta * (10.5 if is_moving else 3.8) * speed_mult

	var s: float = sin(_anim_time)
	var hop: float = absf(s)

	var target_y: float = _base_model_y
	var target_rot: Vector3 = Vector3.ZERO
	var target_scale: Vector3 = Vector3.ONE
	var target_arm_rot: Vector3 = Vector3.ZERO
	var animate_arm: bool = (_state != State.WINDUP and _state != State.ATTACK)

	match archetype:
		"wraith":
			target_y = _base_model_y + 0.32 + sin(_anim_time * 1.15) * 0.24
			target_rot.z = sin(_anim_time * 0.85) * 18.0
			target_rot.y = cos(_anim_time * 0.7) * 14.0
			target_rot.x = -28.0 if is_moving else -10.0
			target_scale = Vector3(0.94 + hop * 0.10, 1.06 - hop * 0.08, 1.0)
			target_arm_rot = Vector3(s * 34.0, 12.0, -s * 22.0)
		"necromancer":
			target_y = _base_model_y + 0.22 + sin(_anim_time * 0.95) * 0.18
			target_rot.z = sin(_anim_time * 0.7) * 14.0
			target_rot.y = sin(_anim_time * 0.5) * 12.0
			target_rot.x = -14.0 if is_moving else 0.0
			target_scale = Vector3(1.0 + s * 0.06, 1.0 - s * 0.06, 1.0)
			target_arm_rot = Vector3(-16.0 + sin(_anim_time * 1.1) * 26.0, 0.0, sin(_anim_time * 0.7) * 14.0)
		"brute":
			if is_moving:
				var bs: float = sin(_anim_time * 0.65)
				var bhop: float = absf(bs)
				target_y = _base_model_y + bhop * 0.30
				target_rot.z = bs * 20.0
				target_rot.y = -bs * 16.0
				target_rot.x = -16.0
				target_scale = Vector3(1.14 - bhop * 0.18, 0.86 + bhop * 0.24, 1.14 - bhop * 0.18)
				target_arm_rot = Vector3(bs * 38.0, 0.0, -bs * 16.0)
			else:
				target_y = _base_model_y + (s * 0.5 + 0.5) * 0.08
				target_scale = Vector3(1.0 + s * 0.06, 1.0 - s * 0.06, 1.0 + s * 0.04)
				target_arm_rot = Vector3(s * 14.0, 0.0, 0.0)
		"boss_warden", "boss_dreadlord":
			if is_moving:
				var ms: float = sin(_anim_time * 0.68)
				var mhop: float = absf(ms)
				target_y = _base_model_y + mhop * 0.32
				target_rot.z = ms * 16.0
				target_rot.y = -ms * 15.0
				target_rot.x = -16.0
				target_scale = Vector3(1.12 - mhop * 0.16, 0.88 + mhop * 0.22, 1.12 - mhop * 0.16)
				target_arm_rot = Vector3(ms * 36.0, 0.0, -ms * 14.0)
			else:
				target_y = _base_model_y + (s * 0.5 + 0.5) * 0.10
				target_rot.z = sin(_anim_time * 0.5) * 5.0
				target_scale = Vector3(1.0 + s * 0.06, 1.0 - s * 0.06, 1.0)
				target_arm_rot = Vector3(s * 15.0, 0.0, 0.0)
		_:  # skeleton / archer
			if is_moving:
				target_y = _base_model_y + hop * 0.26
				target_rot.z = s * 18.0
				target_rot.y = -s * 16.0
				target_rot.x = -16.0
				target_scale = Vector3(1.10 - hop * 0.15, 0.90 + hop * 0.22, 1.10 - hop * 0.15)
				target_arm_rot = Vector3(-s * 42.0, 0.0, s * 16.0)
			else:
				target_y = _base_model_y + (s * 0.5 + 0.5) * 0.07
				target_rot.z = sin(_anim_time * 0.6) * 6.0
				target_scale = Vector3(1.0 + s * 0.05, 1.0 - s * 0.05, 1.0)
				target_arm_rot = Vector3(s * 14.0, 0.0, 0.0)

	# During windup/attack, let windup & attack tweens keep dramatic poses intact
	if _state == State.WINDUP or _state == State.ATTACK:
		return

	var lerp_w: float = clampf(delta * 15.0, 0.0, 1.0)
	_model_node.position.y = lerpf(_model_node.position.y, target_y, lerp_w)
	_model_node.rotation_degrees = _model_node.rotation_degrees.lerp(target_rot, lerp_w)
	_model_node.scale = _model_node.scale.lerp(target_scale, lerp_w)
	if animate_arm and _weapon_arm != null:
		_weapon_arm.rotation_degrees = _weapon_arm.rotation_degrees.lerp(target_arm_rot, lerp_w)

	if is_moving:
		_step_dust_timer -= delta
		if _step_dust_timer <= 0.0:
			if archetype == "brute" or is_boss:
				_step_dust_timer = 0.34 if is_boss else 0.40
				GameManager.play_sfx_at("heavy_step", global_position, 0.10)
				VFX.spawn_dust(global_position, Color(0.48, 0.42, 0.38, 0.55), 3)
				if is_boss:
					GameManager.request_camera_shake(0.05, 0.08)
			elif archetype == "skeleton" or archetype == "archer":
				_step_dust_timer = 0.30
				GameManager.play_sfx_at("bone_step", global_position, 0.14)


func _update_ambient_vfx(delta: float) -> void:
	if archetype == "wraith" or archetype == "shadow_stalker":
		_ambient_fx_timer -= delta
		if _ambient_fx_timer <= 0.0:
			_ambient_fx_timer = 0.28
			var ghost_col: Color = Color(0.68, 0.34, 1.0, 0.85) if archetype == "shadow_stalker" else Color(0.35, 0.90, 1.0, 0.85)
			VFX.spawn_rising_motes(global_position, ghost_col, 2, 1.1)
	elif is_boss and _phase_two:
		_ambient_fx_timer -= delta
		if _ambient_fx_timer <= 0.0:
			_ambient_fx_timer = 0.26
			var ember_col: Color = Color(1.0, 0.22, 0.16, 0.95) if archetype in ["boss_dreadlord", "boss_crimson_executioner"] else (Color(0.34, 0.96, 0.44, 0.95) if archetype == "boss_ossuary_lord" else Color(1.0, 0.52, 0.14, 0.95))
			VFX.spawn_rising_motes(global_position, ember_col, 3, 2.2)


func _will_next_attack_slam() -> bool:
	var next_counter: int = _attack_counter + 1
	if archetype in ["brute", "plague_zombie", "cinder_golem", "flesh_abomination"]:
		return true
	if archetype in ["boss_warden", "boss_ossuary_lord", "boss_ash_warden", "boss_crimson_executioner"]:
		return (next_counter % 2) != 0
	if archetype == "boss_dreadlord":
		return (next_counter % 3) == 1
	return false


func _enter_windup() -> void:
	_state = State.WINDUP
	_state_timer = _windup_duration * (0.78 if _phase_two else 1.0)
	match archetype:
		"archer", "blight_spitter":
			GameManager.play_sfx_at("bow_draw", global_position, 0.08)
		"necromancer", "plague_priest", "pyre_acolyte", "abyss_mage":
			GameManager.play_sfx_at("necro_chant", global_position, 0.08)
		"brute", "plague_zombie", "cinder_golem", "flesh_abomination":
			GameManager.play_sfx_at("brute_windup", global_position, 0.07)
		"boss_warden", "boss_ossuary_lord", "boss_ash_warden", "boss_crimson_executioner", "boss_dreadlord":
			GameManager.play_sfx_at("boss_windup", global_position, 0.06)
		"wraith", "shadow_stalker":
			GameManager.play_sfx_at("wraith_swoosh", global_position, 0.10)
		_:
			GameManager.play_sfx_at("skeleton_rattle", global_position, 0.10)
	_refresh_overlay()

	var is_heavy_slam: bool = _aoe_radius > 0.0 and _will_next_attack_slam()
	var aim_dir: Vector3 = (_target.global_position - global_position) if (_target != null and is_instance_valid(_target)) else -visual_root.global_transform.basis.z
	aim_dir.y = 0.0
	if is_heavy_slam:
		VFX.spawn_telegraph_zone(global_position, _aoe_radius, _state_timer)
	elif is_boss:
		VFX.spawn_ring(global_position, Color(1.0, 0.36, 0.14, 0.85), 2.5, _state_timer)
		VFX.spawn_rising_motes(global_position, Color(1.0, 0.48, 0.16, 0.9), 5, 2.0)
	elif (archetype == "archer" or archetype == "blight_spitter") and aim_dir.length_squared() > 0.01:
		var aim_col: Color = Color(0.38, 1.0, 0.50, 0.52)
		VFX.spawn_aim_line(global_position, aim_dir, 9.5, aim_col, _state_timer)
	elif archetype in ["necromancer", "plague_priest", "pyre_acolyte", "abyss_mage"]:
		var cast_col: Color = Color(1.0, 0.48, 0.14, 0.78) if archetype == "pyre_acolyte" else (Color(0.74, 0.36, 1.0, 0.78) if archetype == "abyss_mage" else Color(0.24, 0.95, 0.45, 0.72))
		VFX.spawn_ring(global_position, cast_col, 1.8, _state_timer)
		VFX.spawn_rising_motes(global_position, cast_col, 4, 1.8)

	# Skeletal models play synchronized rigged attack animation; only Wraith/Shadow Stalker use additive hover/coil on tilt pivot.
	if _anim_player != null:
		if _tilt_pivot != null:
			if _tilt_tween != null and _tilt_tween.is_running():
				_tilt_tween.kill()
			if archetype == "wraith" or archetype == "shadow_stalker":
				_tilt_tween = create_tween()
				_tilt_tween.set_parallel(true)
				_tilt_tween.tween_property(_tilt_pivot, "rotation_degrees", Vector3(10.0, 0.0, -5.0), _state_timer * 0.88).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				_tilt_tween.tween_property(_tilt_pivot, "scale", Vector3(1.06, 0.94, 1.06), _state_timer * 0.88).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				_tilt_tween.tween_property(_tilt_pivot, "position:y", 0.10, _state_timer * 0.88)
			else:
				_tilt_pivot.position.y = 0.0
				_tilt_pivot.rotation_degrees = Vector3.ZERO
				_tilt_pivot.scale = Vector3.ONE
		var atk_info: Dictionary = _get_next_attack_anim_info()
		var atk_anim: String = str(atk_info["name"])
		var strike_sec: float = float(atk_info["strike"])
		var anim_speed: float = clampf(strike_sec / maxf(_state_timer, 0.15), 0.82, 1.48)
		if _play_skeletal_anim(atk_anim, 0.10, anim_speed, true):
			return

	# Exaggerated anticipation coil-back & squash for non-rigged procedural fallback!
	if _model_node != null:
		if _pose_tween != null and _pose_tween.is_running():
			_pose_tween.kill()
		_pose_tween = create_tween()
		_pose_tween.set_parallel(true)
		var dur: float = _state_timer * 0.88
		if archetype == "necromancer":
			_pose_tween.tween_property(_model_node, "position:y", _base_model_y + 0.68, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_pose_tween.tween_property(_model_node, "rotation_degrees", Vector3(26.0, 0.0, 0.0), dur)
			_pose_tween.tween_property(_model_node, "scale", Vector3(0.86, 1.26, 0.86), dur)
		elif archetype == "archer":
			_pose_tween.tween_property(_model_node, "rotation_degrees", Vector3(20.0, -28.0, 0.0), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_pose_tween.tween_property(_model_node, "scale", Vector3(0.92, 1.12, 0.92), dur)
		elif archetype == "wraith":
			_pose_tween.tween_property(_model_node, "position:y", _base_model_y + 0.06, dur)
			_pose_tween.tween_property(_model_node, "rotation_degrees", Vector3(32.0, -35.0, -16.0), dur)
			_pose_tween.tween_property(_model_node, "scale", Vector3(1.20, 0.78, 1.20), dur)
		elif is_heavy_slam:
			_pose_tween.tween_property(_model_node, "rotation_degrees", Vector3(34.0, 26.0, -14.0), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_pose_tween.tween_property(_model_node, "scale", Vector3(1.26, 0.74, 1.26), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			_pose_tween.tween_property(_model_node, "rotation_degrees", Vector3(26.0, 32.0, -12.0), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_pose_tween.tween_property(_model_node, "scale", Vector3(1.18, 0.82, 1.18), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	if _weapon_arm != null:
		var tw_a: Tween = create_tween()
		var raise_deg: float = 122.0 if is_heavy_slam else (105.0 if archetype == "necromancer" else (48.0 if archetype == "archer" else 96.0))
		tw_a.tween_property(_weapon_arm, "rotation_degrees", Vector3(raise_deg, 25.0, -18.0), _state_timer * 0.85).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _enter_attack(dir_to_player: Vector3) -> void:
	_state = State.ATTACK
	_state_timer = _attack_duration
	_has_dealt_hit = false
	_attack_counter += 1
	if not _is_flashing:
		_clear_material_override()
	_refresh_overlay()

	var is_slam_now: bool = (archetype == "brute") or (archetype == "boss_warden" and _attack_counter % 2 != 0) or (archetype == "boss_dreadlord" and _attack_counter % 3 == 1)

	if _anim_player != null and _tilt_pivot != null:
		if _tilt_tween != null and _tilt_tween.is_running():
			_tilt_tween.kill()
		if archetype == "wraith":
			_tilt_tween = create_tween()
			_tilt_tween.set_parallel(true)
			_tilt_tween.tween_property(_tilt_pivot, "rotation_degrees", Vector3(-16.0, 0.0, 6.0), _attack_duration * 0.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			_tilt_tween.tween_property(_tilt_pivot, "scale", Vector3(0.94, 1.06, 1.10), _attack_duration * 0.6)
			_tilt_tween.chain().set_parallel(true)
			_tilt_tween.tween_property(_tilt_pivot, "rotation_degrees", Vector3.ZERO, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_tilt_tween.tween_property(_tilt_pivot, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		else:
			_tilt_pivot.position.y = 0.0
			_tilt_pivot.rotation_degrees = Vector3.ZERO
			_tilt_pivot.scale = Vector3.ONE

	# Skeletal models rely on AnimationPlayer follow-through; procedural models run whole-body tweening.
	if _anim_player == null and _model_node != null:
		if _pose_tween != null and _pose_tween.is_running():
			_pose_tween.kill()
		_pose_tween = create_tween()
		_pose_tween.set_parallel(true)
		if archetype == "wraith":
			_pose_tween.tween_property(_model_node, "rotation_degrees:y", _model_node.rotation_degrees.y + 360.0, _attack_duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			_pose_tween.tween_property(_model_node, "rotation_degrees:x", -34.0, _attack_duration * 0.5)
			_pose_tween.tween_property(_model_node, "scale", Vector3(0.84, 1.24, 1.24), _attack_duration * 0.5)
		elif is_slam_now:
			var leap_h: float = 0.68 if is_boss else 0.48
			_model_node.position.y = _base_model_y + leap_h
			_pose_tween.tween_property(_model_node, "position:y", _base_model_y, _attack_duration * 0.85).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
			_pose_tween.tween_property(_model_node, "rotation_degrees", Vector3(-38.0, -34.0, 14.0), _attack_duration * 0.85).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			_pose_tween.tween_property(_model_node, "scale", Vector3(1.30, 0.72, 1.30), _attack_duration * 0.85).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		else:
			_pose_tween.tween_property(_model_node, "position:y", _base_model_y, _attack_duration * 0.7)
			_pose_tween.tween_property(_model_node, "rotation_degrees", Vector3(-32.0, -44.0, 14.0), _attack_duration * 0.8).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			_pose_tween.tween_property(_model_node, "scale", Vector3(0.84, 1.22, 1.22), _attack_duration * 0.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	if _anim_player == null and _weapon_arm != null:
		var tw_w: Tween = create_tween()
		var slam_deg: float = -98.0 if is_slam_now else -86.0
		tw_w.tween_property(_weapon_arm, "rotation_degrees", Vector3(slam_deg, -35.0, 22.0), _attack_duration * 0.75).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw_w.tween_property(_weapon_arm, "rotation_degrees", Vector3.ZERO, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	match archetype:
		"archer":
			_has_dealt_hit = true
			GameManager.play_sfx_at("arrow_shoot", global_position, 0.1)
			VFX.spawn_burst(global_position + Vector3(0.0, 0.8, 0.0) + dir_to_player * 0.5, Color(0.45, 0.96, 0.52, 1.0), 5, 0.8, 0.07)
			_fire_projectile(dir_to_player, 12.5, attack_damage, "arrow")
		"blight_spitter":
			_has_dealt_hit = true
			GameManager.play_sfx_at("arrow_shoot", global_position, 0.12)
			VFX.spawn_burst(global_position + Vector3(0.0, 0.85, 0.0) + dir_to_player * 0.5, Color(0.36, 0.96, 0.28, 1.0), 6, 0.9, 0.08)
			_fire_projectile(dir_to_player, 11.5, attack_damage, "poison_glob")
		"necromancer", "plague_priest", "pyre_acolyte", "abyss_mage":
			_has_dealt_hit = true
			GameManager.play_sfx_at("magic_cast", global_position, 0.1)
			var p_style: String = "spectral_orb"
			var c_col: Color = Color(0.28, 0.98, 0.48, 1.0)
			var p_spd: float = 9.5
			if archetype == "plague_priest":
				p_style = "poison_glob"
				c_col = Color(0.34, 0.96, 0.30, 1.0)
				p_spd = 9.8
			elif archetype == "pyre_acolyte":
				p_style = "ash_orb"
				c_col = Color(1.0, 0.48, 0.12, 1.0)
				p_spd = 10.6
			elif archetype == "abyss_mage":
				p_style = "void_bolt"
				c_col = Color(0.74, 0.36, 1.0, 1.0)
				p_spd = 11.0
			VFX.spawn_burst(global_position, c_col, 8, 1.3, 0.11)
			for angle_deg: float in [-18.0, 0.0, 18.0]:
				var spread_dir: Vector3 = dir_to_player.rotated(Vector3.UP, deg_to_rad(angle_deg))
				_fire_projectile(spread_dir, p_spd, attack_damage * 0.72, p_style)
			if _attack_counter % 3 == 0:
				var summon_pos: Vector3 = global_position + dir_to_player * 1.6
				VFX.spawn_summon_beam(summon_pos, c_col)
				summon_requested.emit(summon_pos)
		"boss_warden", "boss_ossuary_lord", "boss_ash_warden", "boss_crimson_executioner":
			var b_style: String = "warden_flame"
			var b_col: Color = Color(1.0, 0.50, 0.12, 1.0)
			if archetype == "boss_ossuary_lord":
				b_style = "poison_glob"
				b_col = Color(0.36, 0.96, 0.42, 1.0)
			elif archetype == "boss_crimson_executioner":
				b_style = "blood_bolt"
				b_col = Color(0.98, 0.16, 0.24, 1.0)
			if _attack_counter % 2 == 0:
				_has_dealt_hit = true
				GameManager.play_sfx_at("fire_volley", global_position, 0.08)
				VFX.spawn_ring(global_position, b_col, 2.8, 0.30)
				VFX.spawn_burst(global_position + Vector3(0.0, 1.1, 0.0), b_col, 10, 1.6, 0.12)
				var fan: Array[float] = []
				if _phase_two:
					fan.assign([-30.0, -15.0, 0.0, 15.0, 30.0])
				else:
					fan.assign([-22.0, 0.0, 22.0])
				for deg: float in fan:
					_fire_projectile(dir_to_player.rotated(Vector3.UP, deg_to_rad(deg)), 11.4, attack_damage * 0.72, b_style)
				if archetype == "boss_ossuary_lord" and _phase_two and _attack_counter % 4 == 0:
					var raise_pos: Vector3 = global_position + dir_to_player * 2.1
					VFX.spawn_summon_beam(raise_pos, b_col)
					summon_requested.emit(raise_pos)
			else:
				GameManager.play_sfx_at("boss_slam", global_position, 0.08)
				GameManager.request_camera_shake(0.32, 0.24)
				GameManager.request_camera_punch(Vector3(0.0, 0.0, 1.0), 0.24)
				VFX.spawn_slam_impact(global_position, b_col, _aoe_radius)
		"boss_dreadlord":
			var pattern: int = _attack_counter % 3
			if pattern == 0:
				_has_dealt_hit = true
				GameManager.play_sfx_at("fire_volley", global_position, 0.06)
				VFX.spawn_ring(global_position, Color(0.98, 0.14, 0.20, 0.92), 4.0, 0.36)
				VFX.spawn_burst(global_position + Vector3(0.0, 1.2, 0.0), Color(1.0, 0.18, 0.22, 1.0), 14, 2.0, 0.13)
				var rays: int = 10 if _phase_two else 8
				for i: int in range(rays):
					var ang: float = (float(i) / float(rays)) * TAU
					_fire_projectile(Vector3(cos(ang), 0.0, sin(ang)), 10.2, attack_damage * 0.72, "dread_crimson")
			elif pattern == 2:
				_has_dealt_hit = true
				GameManager.play_sfx_at("fire_volley", global_position, 0.08)
				VFX.spawn_burst(global_position + Vector3(0.0, 1.2, 0.0), Color(1.0, 0.18, 0.22, 1.0), 10, 1.6, 0.12)
				for deg: float in [-24.0, -12.0, 0.0, 12.0, 24.0]:
					_fire_projectile(dir_to_player.rotated(Vector3.UP, deg_to_rad(deg)), 12.0, attack_damage * 0.72, "dread_crimson")
				if _phase_two:
					var guard_pos: Vector3 = global_position + Vector3(randf_range(-2.5, 2.5), 0.0, randf_range(-2.5, 2.5))
					VFX.spawn_summon_beam(guard_pos, Color(0.98, 0.16, 0.22, 0.92))
					summon_requested.emit(guard_pos)
			else:
				GameManager.play_sfx_at("boss_slam", global_position, 0.06)
				GameManager.request_camera_shake(0.40, 0.28)
				GameManager.request_camera_punch(Vector3(0.0, 0.0, 1.0), 0.30)
				VFX.spawn_slam_impact(global_position, Color(0.98, 0.14, 0.18, 0.95), _aoe_radius)
		"brute", "plague_zombie", "cinder_golem", "flesh_abomination":
			GameManager.play_sfx_at("boss_slam", global_position, 0.1)
			GameManager.request_camera_shake(0.28, 0.20)
			GameManager.request_camera_punch(dir_to_player, 0.18)
			var slam_col: Color = Color(0.32, 0.92, 0.34, 0.88) if archetype == "plague_zombie" else (Color(0.96, 0.18, 0.22, 0.88) if archetype == "flesh_abomination" else Color(0.96, 0.44, 0.14, 0.90))
			VFX.spawn_slam_impact(global_position, slam_col, _aoe_radius)
		"wraith", "shadow_stalker":
			GameManager.play_sfx_at("wraith_swoosh", global_position, 0.12)
			var sw_col: Color = Color(0.70, 0.34, 1.0, 0.95) if archetype == "shadow_stalker" else Color(0.32, 0.94, 1.0, 0.95)
			VFX.spawn_enemy_slash(global_position, visual_root.rotation.y, sw_col, 2.35, -20.0)
		_:
			GameManager.play_sfx_at("sword_swing_2", global_position, 0.12)
			var m_col: Color = Color(1.0, 0.48, 0.16, 0.85) if archetype == "ember_knight" else (Color(0.96, 0.16, 0.26, 0.85) if archetype in ["blood_cultist", "crimson_vampire"] else (Color(0.72, 0.36, 1.0, 0.85) if archetype == "void_sentinel" else Color(0.95, 0.34, 0.22, 0.82)))
			VFX.spawn_enemy_slash(global_position, visual_root.rotation.y, m_col, 2.0 if _hit_range >= 2.6 else 1.85, 14.0)


func _enter_cooldown() -> void:
	_state = State.COOLDOWN
	_attack_recover_grace = 0.16
	_strafe_sign = -_strafe_sign if randf() < 0.65 else _strafe_sign
	_state_timer = _cooldown_duration * (0.72 if _phase_two else 1.0)
	if not _is_flashing:
		_clear_material_override()
	_refresh_overlay()
	if _anim_player == null and _model_node != null:
		if _pose_tween != null and _pose_tween.is_running():
			_pose_tween.kill()
		_pose_tween = create_tween()
		_pose_tween.set_parallel(true)
		_pose_tween.tween_property(_model_node, "rotation_degrees", Vector3.ZERO, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_pose_tween.tween_property(_model_node, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_pose_tween.tween_property(_model_node, "position:y", _base_model_y, 0.20)


func _fire_projectile(dir: Vector3, speed: float, dmg: float, style: String) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var proj: Projectile = PROJECTILE_SCENE.instantiate() as Projectile
	parent_node.add_child(proj)
	proj.global_position = global_position + Vector3(0.0, 1.15, 0.0) + dir.normalized() * 0.85
	proj.configure(dir, speed, dmg, style)


func _check_melee_hit(dist_to_player: float, dir_to_player: Vector3) -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var landed: bool = false
	if _aoe_radius > 0.0:
		if dist_to_player <= _aoe_radius:
			_has_dealt_hit = true
			_target.take_damage(attack_damage, dir_to_player)
			landed = true
	else:
		var forward: Vector3 = -visual_root.global_transform.basis.z
		forward.y = 0.0
		forward = forward.normalized()
		if dist_to_player <= _hit_range and forward.dot(dir_to_player) > 0.25:
			_has_dealt_hit = true
			_target.take_damage(attack_damage, dir_to_player)
			landed = true
	if landed and (archetype == "crimson_vampire" or archetype == "boss_crimson_executioner"):
		var drain: float = max_health * (0.12 if archetype == "crimson_vampire" else 0.04)
		current_health = minf(max_health, current_health + drain)
		_update_health_bar()
		if is_boss:
			GameManager.notify_boss_hp_changed(current_health, max_health, _phase_two)
		VFX.spawn_rising_motes(global_position, Color(0.98, 0.18, 0.26, 0.95), 4, 1.8)
		VFX.spawn_floating_text(global_position + Vector3(0.0, 1.1, 0.0), "+%d" % maxi(int(roundf(drain)), 1), Color(0.98, 0.28, 0.34, 1.0), false)


func _die(knockback_impulse: Vector3) -> void:
	_state = State.DEAD
	remove_from_group("enemies")
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	if hp_bar_root != null:
		hp_bar_root.visible = false

	if is_boss:
		GameManager.play_sfx_at("boss_die", global_position, 0.0)
		GameManager.request_camera_shake(0.55, 0.48)
		GameManager.request_hitstop(0.08)
		VFX.spawn_ring(global_position, Color(1.0, 0.32, 0.18, 0.95), 5.8, 0.55)
		VFX.spawn_ring(global_position, Color(1.0, 0.78, 0.30, 0.85), 3.6, 0.38)
		VFX.spawn_burst(global_position, Color(0.95, 0.25, 0.16, 1.0), 24, 3.0, 0.18)
		VFX.spawn_rising_motes(global_position, Color(1.0, 0.65, 0.24, 1.0), 22, 3.6)
	else:
		var die_sfx: String = "skeleton_die"
		if archetype in ["brute", "cinder_golem", "flesh_abomination", "iron_halberdier", "void_sentinel"]:
			die_sfx = "armor_die"
		elif archetype in ["wraith", "shadow_stalker", "abyss_mage", "plague_priest"]:
			die_sfx = "wraith_die"
		GameManager.play_sfx_at(die_sfx, global_position, 0.10)
		VFX.spawn_ring(global_position, _get_death_color(), 1.6, 0.28)
		VFX.spawn_burst(global_position, _get_death_color(), 12, 2.0, 0.14)
		VFX.spawn_dust(global_position, Color(0.45, 0.40, 0.38, 0.6), 4)
		if archetype == "plague_zombie":
			VFX.spawn_slam_impact(global_position, Color(0.32, 0.94, 0.34, 0.90), 2.8)
			if _target != null and is_instance_valid(_target):
				var gas_d: Vector3 = _target.global_position - global_position
				gas_d.y = 0.0
				if gas_d.length() <= 2.85:
					_target.take_damage(attack_damage * 0.65, gas_d.normalized() if gas_d.length_squared() > 0.01 else Vector3.FORWARD)

	GameManager.register_enemy_killed(is_boss)
	GameManager.add_hero_xp(_xp_reward)
	if is_boss or is_elite:
		VFX.spawn_floating_text(global_position + Vector3(0.0, 1.35, 0.0), "+%d XP" % _xp_reward, Color(0.84, 0.58, 1.0, 1.0), is_boss)
	_spawn_death_loot_drops()
	died.emit(self)

	# Play rigged Death animation cleanly on floor before sinking away, or tumble fallback!
	var push_vec: Vector3 = Vector3(knockback_impulse.x, 0.0, knockback_impulse.z)
	if push_vec.length_squared() < 0.01:
		push_vec = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))

	if _pose_tween != null and _pose_tween.is_running():
		_pose_tween.kill()

	if _anim_player != null and _play_skeletal_anim("Death", 0.06, 1.15, true):
		if _tilt_tween != null and _tilt_tween.is_running():
			_tilt_tween.kill()
		var collapse_hold: float = 1.25 if is_boss else 0.85
		var slide_vec: Vector3 = push_vec.normalized() * (0.95 if is_boss else 1.25)
		var skel_tw: Tween = create_tween()
		skel_tw.set_parallel(true)
		skel_tw.tween_property(self, "global_position", global_position + slide_vec, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if _tilt_pivot != null:
			skel_tw.tween_property(_tilt_pivot, "position", Vector3.ZERO, 0.22)
			skel_tw.tween_property(_tilt_pivot, "rotation_degrees", Vector3.ZERO, 0.22)
			skel_tw.tween_property(_tilt_pivot, "scale", Vector3.ONE, 0.18)
		if _model_node != null:
			skel_tw.tween_property(_model_node, "scale", Vector3(0.05, 0.05, 0.05), 0.32).set_delay(collapse_hold).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		skel_tw.chain().tween_callback(queue_free)
		return

	var tumble_dur: float = 0.50 if is_boss else 0.28
	push_vec = push_vec.normalized() * (1.8 if is_boss else 2.4)
	var die_tw: Tween = create_tween()
	die_tw.set_parallel(true)
	die_tw.tween_property(self, "global_position", global_position + push_vec, tumble_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _model_node != null:
		var side: float = -1.0 if randf() < 0.5 else 1.0
		die_tw.tween_property(_model_node, "rotation_degrees", Vector3(88.0, side * 145.0, side * 65.0), tumble_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		die_tw.tween_property(_model_node, "position:y", _base_model_y + 0.35, tumble_dur * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		die_tw.tween_property(_model_node, "scale", Vector3(0.05, 0.05, 0.05), tumble_dur * 0.65).set_delay(tumble_dur * 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	die_tw.chain().tween_callback(queue_free)


func _get_hit_spark_color() -> Color:
	match archetype:
		"wraith", "jailer_acolyte":
			return Color(0.42, 0.94, 1.0, 1.0)
		"necromancer", "plague_zombie", "blight_spitter", "plague_priest", "boss_ossuary_lord":
			return Color(0.34, 0.96, 0.44, 1.0)
		"ember_knight", "pyre_acolyte", "cinder_golem", "boss_ash_warden":
			return Color(1.0, 0.50, 0.16, 1.0)
		"blood_cultist", "crimson_vampire", "flesh_abomination", "boss_crimson_executioner", "boss_dreadlord":
			return Color(1.0, 0.22, 0.24, 1.0)
		"void_sentinel", "abyss_mage", "shadow_stalker":
			return Color(0.72, 0.36, 1.0, 1.0)
		_:
			return Color(0.88, 0.80, 0.66, 1.0)


func _get_death_color() -> Color:
	match archetype:
		"wraith":
			return Color(0.36, 0.90, 1.0, 0.9)
		"necromancer", "plague_zombie", "blight_spitter", "plague_priest", "boss_ossuary_lord":
			return Color(0.30, 0.95, 0.42, 0.9)
		"ember_knight", "pyre_acolyte", "cinder_golem", "boss_ash_warden":
			return Color(1.0, 0.42, 0.14, 0.9)
		"blood_cultist", "crimson_vampire", "flesh_abomination", "boss_crimson_executioner", "boss_dreadlord":
			return Color(0.92, 0.16, 0.22, 0.9)
		"void_sentinel", "abyss_mage", "shadow_stalker":
			return Color(0.68, 0.32, 0.98, 0.9)
		_:
			return Color(0.65, 0.16, 0.14, 0.9)


func _trigger_hit_recoil(knockback_impulse: Vector3 = Vector3.ZERO) -> void:
	if _model_node == null:
		return
	var local_kn: Vector3 = visual_root.global_transform.basis.inverse() * (knockback_impulse.normalized() if knockback_impulse.length_squared() > 0.01 else Vector3.BACK)
	var flinch_roll: float = clampf(-local_kn.x * 18.0, -20.0, 20.0)
	var flinch_pitch: float = clampf(-local_kn.z * 14.0, -16.0, 16.0)
	if _anim_player != null:
		# Additive hit squash/tilt ALWAYS runs even mid-attack without interrupting Enemy windups!
		if _tilt_pivot != null:
			if _tilt_tween != null and _tilt_tween.is_running():
				_tilt_tween.kill()
			_tilt_tween = create_tween()
			_tilt_tween.set_parallel(true)
			var sq: float = 0.88 if (archetype == "brute" or is_boss) else 0.78
			var ex: float = 1.12 if (archetype == "brute" or is_boss) else 1.22
			_tilt_pivot.scale = Vector3(ex, sq, ex)
			_tilt_pivot.rotation_degrees = Vector3(flinch_pitch, randf_range(-8.0, 8.0), flinch_roll)
			_tilt_tween.tween_property(_tilt_pivot, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			_tilt_tween.tween_property(_tilt_pivot, "rotation_degrees", Vector3.ZERO, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if _state != State.WINDUP and _state != State.ATTACK:
			_pose_lock_timer = 0.22
			_play_skeletal_anim("Hit", 0.05, 1.35, true)
		return
	if _pose_tween != null and _pose_tween.is_running():
		_pose_tween.kill()
	_pose_lock_timer = 0.18
	var side_roll: float = randf_range(-20.0, 20.0)
	if knockback_impulse.length_squared() > 0.01:
		side_roll = clampf(-local_kn.x * 26.0, -28.0, 28.0)
	_model_node.scale = Vector3(1.34, 0.68, 1.34)
	_model_node.rotation_degrees = Vector3(32.0, randf_range(-16.0, 16.0), side_roll)
	_model_node.position.y = _base_model_y + 0.18
	_pose_tween = create_tween()
	_pose_tween.set_parallel(true)
	_pose_tween.tween_property(_model_node, "scale", Vector3.ONE, 0.20).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_pose_tween.tween_property(_model_node, "rotation_degrees", Vector3.ZERO, 0.20).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_pose_tween.tween_property(_model_node, "position:y", _base_model_y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _weapon_arm != null and _state != State.WINDUP and _state != State.ATTACK:
		_weapon_arm.rotation_degrees.x = 48.0
		_pose_tween.tween_property(_weapon_arm, "rotation_degrees:x", 0.0, 0.20)


func _face_direction(dir: Vector3, delta: float) -> void:
	var target_yaw: float = atan2(-dir.x, -dir.z)
	visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf(delta * 10.0, 0.0, 1.0))


func _compute_separation() -> Vector3:
	var push: Vector3 = Vector3.ZERO
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node == self or not (node is Node3D):
			continue
		var other: Node3D = node as Node3D
		var diff: Vector3 = global_position - other.global_position
		diff.y = 0.0
		var dist: float = diff.length()
		if dist > 0.001 and dist < 1.5:
			push += diff.normalized() * (1.5 - dist)
	return push


func _update_health_bar() -> void:
	if hp_bar_fill == null or hp_bar_root == null:
		return
	if is_boss:
		hp_bar_root.visible = false
		return
	var ratio: float = clampf(current_health / maxf(max_health, 1.0), 0.0, 1.0)
	hp_bar_root.visible = ratio < 0.999 and ratio > 0.0
	hp_bar_fill.scale.x = maxf(ratio, 0.001)
	hp_bar_fill.position.x = -(1.0 - ratio) * 0.52


func _trigger_hit_flash() -> void:
	_is_flashing = true
	_apply_material_override(_flash_material)
	var timer: SceneTreeTimer = get_tree().create_timer(0.1, false)
	timer.timeout.connect(_on_hit_flash_end)


func _on_hit_flash_end() -> void:
	if not is_inside_tree():
		return
	_is_flashing = false
	_clear_material_override()
	_refresh_overlay()


func apply_poison(dps: float, duration: float) -> void:
	_poison_dps = maxf(_poison_dps, dps)
	_poison_timer = maxf(_poison_timer, duration)


func apply_burn(dps: float, duration: float) -> void:
	_burn_dps = maxf(_burn_dps, dps)
	_burn_timer = maxf(_burn_timer, duration)


func apply_chill(slow_ratio: float, duration: float) -> void:
	_chill_slow = maxf(_chill_slow, clampf(slow_ratio, 0.1, 0.65))
	var was_chilled: bool = _chill_timer > 0.0
	_chill_timer = maxf(_chill_timer, duration)
	if not was_chilled:
		_refresh_overlay()


func apply_blood_totem_buff() -> void:
	_totem_buff_timer = 1.25


func _update_status_effects(delta: float) -> void:
	if _totem_buff_timer > 0.0:
		_totem_buff_timer = maxf(_totem_buff_timer - delta, 0.0)
	if _chill_timer > 0.0:
		_chill_timer = maxf(_chill_timer - delta, 0.0)
		if _chill_timer <= 0.0:
			_chill_slow = 0.0
			_refresh_overlay()
	if _poison_timer > 0.0:
		_poison_timer = maxf(_poison_timer - delta, 0.0)
		_poison_tick += delta
		if _poison_tick >= 0.5:
			_poison_tick -= 0.5
			_apply_status_dot(_poison_dps * 0.5, Color(0.28, 0.96, 0.44, 1.0))
			if _state == State.DEAD:
				return
	if _burn_timer > 0.0:
		_burn_timer = maxf(_burn_timer - delta, 0.0)
		_burn_tick += delta
		if _burn_tick >= 0.5:
			_burn_tick -= 0.5
			_apply_status_dot(_burn_dps * 0.5, Color(1.0, 0.44, 0.14, 1.0))


func _apply_status_dot(dmg: float, col: Color) -> void:
	if _state == State.DEAD:
		return
	current_health = maxf(current_health - dmg, 0.0)
	_update_health_bar()
	VFX.spawn_rising_motes(global_position, col, 2, 1.1)
	VFX.spawn_floating_text(global_position, "%d" % maxi(int(roundf(dmg)), 1), col, false)
	if is_boss:
		if not _phase_two and current_health > 0.0 and current_health <= max_health * 0.5:
			_trigger_boss_phase_two()
		GameManager.notify_boss_hp_changed(current_health, max_health, _phase_two)
	if current_health <= 0.0:
		_die(Vector3.ZERO)


func _refresh_overlay() -> void:
	var target_ov: Material = null
	if _state == State.WINDUP:
		target_ov = _rim_windup_overlay
	elif is_boss and _phase_two:
		target_ov = _rim_phase2_overlay
	elif is_elite:
		target_ov = _rim_elite_overlay
	elif _chill_timer > 0.0:
		target_ov = _rim_chill_overlay
	for mesh: MeshInstance3D in _meshes:
		if is_instance_valid(mesh):
			mesh.material_overlay = target_ov


func _spawn_death_loot_drops() -> void:
	var container: Node = get_parent()
	if container != null and container.name == "Enemies" and container.get_parent() != null:
		container = container.get_parent()
	if container == null:
		return

	var depth: int = GameManager.current_room_depth
	var lantern_on: bool = GameManager.lantern_floors_left > 0
	var base_gold: int = randi_range(6, 12) + depth * 2
	if is_boss:
		for _i: int in range(3):
			_spawn_single_drop(container, "gold", "", randi_range(28, 46) + depth * 2)
		_spawn_single_drop(container, "boss_core", "boss_heart", 1)
		if depth >= 20:
			_spawn_single_drop(container, "loot", "cursed_ingot", 2 if depth >= 30 else 1)
		if depth >= 30:
			_spawn_single_drop(container, "loot", "abyss_shard", 2 if depth >= 40 else 1)
		_spawn_single_drop(container, "flask", "", 1)
		return

	if is_elite:
		base_gold = int(roundf(float(base_gold) * 1.85))
	_spawn_single_drop(container, "gold", "", base_gold)

	var loot_id: String = "skeleton_skull"
	match archetype:
		"archer", "blight_spitter":
			loot_id = "archer_arrowhead"
		"necromancer", "plague_priest", "pyre_acolyte", "abyss_mage":
			loot_id = "necro_tome"
		"brute", "iron_halberdier", "cinder_golem", "flesh_abomination", "void_sentinel":
			loot_id = "brute_plate"
		"wraith", "shadow_stalker", "crimson_vampire":
			loot_id = "wraith_essence"
		_:
			loot_id = "skeleton_skull"

	var drop_chance: float = 1.0 if (is_elite or lantern_on) else 0.62
	var extra_qty: int = 1 if lantern_on else 0
	if randf() < drop_chance:
		_spawn_single_drop(container, "loot", loot_id, (2 if is_elite else 1) + extra_qty)

	if (is_elite or GameManager.nightmare_mode) and (depth >= 6 or GameManager.nightmare_mode) and (depth >= 16 or randf() < 0.70):
		_spawn_single_drop(container, "loot", "cursed_ingot", 1 + extra_qty)

	if (depth >= 31 or GameManager.nightmare_mode) and (is_elite or randf() < (0.55 if lantern_on else 0.35)):
		_spawn_single_drop(container, "loot", "abyss_shard", 1 + (1 if is_elite else 0))

	var flask_chance: float = 0.22 if is_elite else 0.08
	if GameManager.flask_charges < GameManager.MAX_FLASKS and randf() < flask_chance:
		_spawn_single_drop(container, "flask", "", 1)


func _spawn_single_drop(container: Node, p_kind: String, p_loot_id: String, p_amount: int) -> void:
	var d: DropPickup = DROP_PICKUP_SCENE.instantiate() as DropPickup
	container.add_child(d)
	d.global_position = global_position + Vector3(randf_range(-0.35, 0.35), 0.35, randf_range(-0.35, 0.35))
	d.configure(p_kind, p_loot_id, p_amount)


func _apply_material_override(mat: StandardMaterial3D) -> void:
	for mesh: MeshInstance3D in _meshes:
		if is_instance_valid(mesh):
			mesh.material_override = mat


func _clear_material_override() -> void:
	for mesh: MeshInstance3D in _meshes:
		if is_instance_valid(mesh):
			mesh.material_override = null


func _collect_meshes(node: Node) -> void:
	for child: Node in node.get_children():
		if child is MeshInstance3D:
			_meshes.append(child as MeshInstance3D)
		_collect_meshes(child)
