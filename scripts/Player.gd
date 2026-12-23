class_name Player
extends CharacterBody3D

const GRAVITY: float = 24.0
const BASE_ATTACK_COOLDOWN: float = 0.34
const BASE_ATTACK_ACTIVE_TIME: float = 0.14
const DASH_DURATION: float = 0.19
const DASH_SPEED: float = 18.8
const HURT_IFRAMES: float = 0.35
const KNOCKBACK_FORCE: float = 9.0

@onready var visual_root: Node3D = $VisualRoot
@onready var slash_mesh: MeshInstance3D = $VisualRoot/SlashArc
@onready var attack_hitbox: Area3D = $VisualRoot/AttackHitbox
@onready var attack_shape: CollisionShape3D = $VisualRoot/AttackHitbox/CollisionShape3D

var _hero_model: Node3D = null
var _hero_base_pos: Vector3 = Vector3.ZERO
var _hero_base_rot_deg: Vector3 = Vector3.ZERO
var _weapon_pivot: Node3D = null
var _shield_pivot: Node3D = null
var _anim_player: AnimationPlayer = null
var _active_anim: String = ""
var _shield_aura: MeshInstance3D = null
var _facing_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _use_mouse_aim: bool = true
var _mouse_idle_timer: float = 0.0

var _is_attacking: bool = false
var _attack_cooldown_timer: float = 0.0
var _attack_active_timer: float = 0.0
var _combo_step: int = 0
var _combo_reset_timer: float = 0.0
var _attack_is_finisher: bool = false
var _hit_enemies_this_swing: Array[Node] = []

var _is_dashing: bool = false
var _dash_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0
var _dash_ghost_timer: float = 0.0
var _dash_dir: Vector3 = Vector3(0.0, 0.0, -1.0)

# Exaggerated procedural motion & pose override timers
var _walk_cycle: float = 0.0
var _step_sound_timer: float = 0.0
var _berserk_mote_timer: float = 0.0
var _action_pose_timer: float = 0.0
var _hurt_pose_timer: float = 0.0
var _invulnerable_timer: float = 0.0
var _knockback_velocity: Vector3 = Vector3.ZERO
var _flash_material: StandardMaterial3D
var _dash_material: StandardMaterial3D
var _shield_material: StandardMaterial3D
var _meshes: Array[MeshInstance3D] = []
var _action_tween: Tween = null
var _slash_mat: StandardMaterial3D = null
var _slash_serial: int = 0
var _heartbeat_timer: float = 0.0
var _last_safe_pos: Vector3 = Vector3(0.0, 0.1, 5.2)


func _ready() -> void:
	add_to_group("player")
	attack_hitbox.monitoring = false
	attack_shape.disabled = true
	slash_mesh.visible = false

	_flash_material = StandardMaterial3D.new()
	_flash_material.albedo_color = Color(1.0, 0.35, 0.25, 1.0)
	_flash_material.emission_enabled = true
	_flash_material.emission = Color(1.0, 0.25, 0.18, 1.0)
	_flash_material.emission_energy_multiplier = 1.6

	_dash_material = StandardMaterial3D.new()
	_dash_material.albedo_color = Color(0.55, 0.72, 0.9, 0.75)
	_dash_material.emission_enabled = true
	_dash_material.emission = Color(0.35, 0.55, 0.8, 1.0)
	_dash_material.emission_energy_multiplier = 1.2

	_shield_material = StandardMaterial3D.new()
	_shield_material.albedo_color = Color(0.35, 0.88, 1.0, 1.0)
	_shield_material.emission_enabled = true
	_shield_material.emission = Color(0.35, 0.88, 1.0, 1.0)
	_shield_material.emission_energy_multiplier = 1.8

	_hero_model = visual_root.get_node_or_null("HeroModel") as Node3D
	if _hero_model != null:
		_hero_base_pos = _hero_model.position
		_hero_base_rot_deg = _hero_model.rotation_degrees
	_weapon_pivot = visual_root.find_child("WeaponRight", true, false) as Node3D
	_shield_pivot = visual_root.find_child("ShieldLeft", true, false) as Node3D
	_anim_player = visual_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_configure_animation_player()
	_collect_meshes(visual_root)
	_build_runic_shield_aura()
	_setup_slash_visual()
	if _hero_model != null:
		var shadow: ContactShadow = ContactShadow.new()
		add_child(shadow)
		shadow.setup(_hero_model, 0.66)
	attack_hitbox.body_entered.connect(_on_attack_hitbox_body_entered)
	GameManager.stats_changed.connect(_on_stats_changed)
	GameManager.game_over_triggered.connect(_play_death_pose)
	_on_stats_changed()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_use_mouse_aim = true
		_mouse_idle_timer = 0.0


func _physics_process(delta: float) -> void:
	if GameManager.is_game_over:
		return

	_update_timers(delta)
	var move_input: Vector3 = _get_camera_relative_input()

	if Input.is_action_just_pressed("dash") and _can_dash():
		_start_dash(move_input)

	if Input.is_action_just_pressed("attack") and _can_attack():
		_start_attack()

	if _is_dashing:
		velocity.x = _dash_dir.x * DASH_SPEED
		velocity.z = _dash_dir.z * DASH_SPEED
		_dash_ghost_timer -= delta
		if _dash_ghost_timer <= 0.0:
			_dash_ghost_timer = 0.048
			if _hero_model != null:
				VFX.spawn_silhouette(_hero_model, Color(0.30, 0.62, 1.0, 0.55), 0.30)
			else:
				VFX.spawn_dash_ghost(global_position, visual_root.rotation.y)
	else:
		var target_vel: Vector3 = move_input * GameManager.move_speed
		velocity.x = lerpf(velocity.x, target_vel.x, clampf(delta * 16.0, 0.0, 1.0)) + _knockback_velocity.x
		velocity.z = lerpf(velocity.z, target_vel.z, clampf(delta * 16.0, 0.0, 1.0)) + _knockback_velocity.z
		_knockback_velocity = _knockback_velocity.move_toward(Vector3.ZERO, delta * 26.0)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	move_and_slide()
	_enforce_floor_safety_net()
	_update_aiming(move_input, delta)
	_update_procedural_motion(move_input, delta)

	if _is_attacking:
		_check_overlapping_enemies()


func reset_for_room(spawn_pos: Vector3) -> void:
	global_position = spawn_pos
	_last_safe_pos = spawn_pos
	velocity = Vector3.ZERO
	_knockback_velocity = Vector3.ZERO
	_is_dashing = false
	_is_attacking = false
	_dash_timer = 0.0
	_attack_active_timer = 0.0
	_action_pose_timer = 0.0
	_hurt_pose_timer = 0.0
	_invulnerable_timer = 0.35
	collision_mask = 5
	attack_hitbox.monitoring = false
	attack_shape.disabled = true
	slash_mesh.visible = false
	_clear_material_override()
	if _hero_model != null:
		_hero_model.position = _hero_base_pos
		_hero_model.rotation_degrees = _hero_base_rot_deg
		_hero_model.scale = Vector3(1.24, 0.72, 1.24)
		var land_tw: Tween = create_tween()
		land_tw.tween_property(_hero_model, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	if _anim_player != null:
		_play_skeletal_anim("Idle", 0.0, 1.0, true)
	_on_stats_changed()
	VFX.spawn_dust(spawn_pos, Color(0.55, 0.52, 0.48, 0.5), 5)


func is_invulnerable() -> bool:
	return _is_dashing or _invulnerable_timer > 0.0


func _enforce_floor_safety_net() -> void:
	if is_on_floor() and global_position.y >= -0.25 and absf(global_position.x) <= 6.75 and global_position.z >= -6.9 and global_position.z <= 6.75:
		_last_safe_pos = global_position
	# Prevent falling into the abyss on any floor during dash, door entry, or wall corner collisions
	if global_position.y < -0.6 or absf(global_position.x) > 7.45 or global_position.z > 7.45 or global_position.z < -7.55:
		global_position = Vector3(clampf(_last_safe_pos.x, -6.5, 6.5), maxf(_last_safe_pos.y, 0.15), clampf(_last_safe_pos.z, -6.6, 6.5))
		velocity = Vector3.ZERO
		_knockback_velocity = Vector3.ZERO
		_is_dashing = false
		collision_mask = 5


func take_damage(amount: float, knockback_dir: Vector3) -> void:
	if is_invulnerable() or GameManager.is_game_over:
		return

	_invulnerable_timer = HURT_IFRAMES
	var took_hp_damage: bool = GameManager.damage_player(amount)
	if took_hp_damage:
		_knockback_velocity = Vector3(knockback_dir.x, 0.0, knockback_dir.z).normalized() * 8.5
		_hurt_pose_timer = 0.24
		GameManager.play_sfx("hurt", 0.08)
		GameManager.request_camera_shake(0.34, 0.20)
		_trigger_flash(_flash_material, 0.14)
		VFX.spawn_burst(global_position + Vector3(0.0, 0.9, 0.0), Color(0.92, 0.14, 0.14, 1.0), 10, 1.7, 0.13)
		VFX.spawn_floating_text(global_position, "-%d" % int(roundf(amount * (1.0 - minf(GameManager.damage_reduction, 0.65)))), Color(1.0, 0.28, 0.24, 1.0), false)
		if _anim_player != null and _anim_player.has_animation("Hit"):
			if not _is_attacking and not _is_dashing:
				_play_skeletal_anim("Hit", 0.04, 1.35, true)
		elif _hero_model != null:
			if _action_tween != null and _action_tween.is_running():
				_action_tween.kill()
			_action_tween = create_tween()
			_action_tween.set_parallel(true)
			_hero_model.rotation_degrees = Vector3(34.0, 0.0, randf_range(-18.0, 18.0))
			_hero_model.scale = Vector3(1.28, 0.72, 1.28)
			_hero_model.position.y = 0.18
			_action_tween.tween_property(_hero_model, "rotation_degrees", Vector3.ZERO, 0.24).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			_action_tween.tween_property(_hero_model, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			_action_tween.tween_property(_hero_model, "position:y", 0.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			if _weapon_pivot != null:
				_weapon_pivot.rotation_degrees = Vector3(45.0, 40.0, -35.0)
				_action_tween.tween_property(_weapon_pivot, "rotation_degrees", Vector3.ZERO, 0.24)
			if _shield_pivot != null:
				_shield_pivot.rotation_degrees = Vector3(35.0, -45.0, 35.0)
				_action_tween.tween_property(_shield_pivot, "rotation_degrees", Vector3.ZERO, 0.24)
	else:
		# Absorbed by Runic Shield!
		GameManager.request_camera_shake(0.20, 0.14)
		_trigger_flash(_shield_material, 0.18)
		VFX.spawn_burst(global_position + Vector3(0.0, 1.0, 0.0), Color(0.32, 0.92, 1.0, 1.0), 14, 2.2, 0.14)
		VFX.spawn_ring(global_position, Color(0.32, 0.92, 1.0, 0.85), 2.6, 0.32)
		VFX.spawn_floating_text(global_position, "ESCUDO!", Color(0.42, 0.96, 1.0, 1.0), true)
		if _shield_pivot != null:
			var tw_s: Tween = create_tween()
			_shield_pivot.rotation_degrees = Vector3(-20.0, -55.0, 0.0)
			tw_s.tween_property(_shield_pivot, "rotation_degrees", Vector3.ZERO, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_stats_changed() -> void:
	if _shield_aura != null:
		_shield_aura.visible = GameManager.room_shield_active


func _build_runic_shield_aura() -> void:
	_shield_aura = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.68
	torus.outer_radius = 0.78
	torus.rings = 18
	torus.ring_segments = 6
	_shield_aura.mesh = torus
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.32, 0.88, 1.0, 0.55)
	_shield_aura.material_override = mat
	_shield_aura.position = Vector3(0.0, 0.95, 0.0)
	_shield_aura.visible = false
	add_child(_shield_aura)


func _configure_animation_player() -> void:
	if _anim_player == null:
		return
	# Keep Death playing cleanly even when SceneTree is paused on Game Over
	_anim_player.process_mode = Node.PROCESS_MODE_ALWAYS
	for anim_name: String in _anim_player.get_animation_list():
		var anim: Animation = _anim_player.get_animation(anim_name)
		if anim == null:
			continue
		if anim_name == "Idle" or anim_name == "Walk" or anim_name == "Dash":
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
	_anim_player.play(anim_name, blend, speed)
	return true


func _play_death_pose() -> void:
	# The tree is paused on game over, so this animation explicitly keeps running while paused.
	if _hero_model == null:
		return
	if _action_tween != null and _action_tween.is_running():
		_action_tween.kill()
	VFX.spawn_burst(global_position + Vector3(0.0, 0.9, 0.0), Color(0.85, 0.10, 0.12, 1.0), 16, 2.4, 0.14)
	if _anim_player != null and _play_skeletal_anim("Death", 0.06, 1.15, true):
		_hero_model.position = _hero_base_pos
		_hero_model.rotation_degrees = _hero_base_rot_deg
		_hero_model.scale = Vector3.ONE
		return
	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(_hero_model, "rotation_degrees", Vector3(-86.0, 0.0, 14.0), 0.60).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_hero_model, "position:y", 0.05, 0.60)
	tw.tween_property(_hero_model, "scale", Vector3.ONE, 0.30)
	if _weapon_pivot != null:
		tw.tween_property(_weapon_pivot, "rotation_degrees", Vector3(70.0, 50.0, 40.0), 0.5)
	if _shield_pivot != null:
		tw.tween_property(_shield_pivot, "rotation_degrees", Vector3(40.0, -60.0, 30.0), 0.5)


func _setup_slash_visual() -> void:
	_slash_mat = StandardMaterial3D.new()
	_slash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_slash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_slash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_slash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_slash_mat.vertex_color_use_as_albedo = true
	_slash_mat.albedo_color = Color(1.0, 0.92, 0.66, 1.0)
	slash_mesh.mesh = _build_slash_arc_mesh()
	slash_mesh.material_override = _slash_mat
	slash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_slash_arc_mesh() -> ArrayMesh:
	var segs: int = 32
	var verts: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()
	var idx: PackedInt32Array = PackedInt32Array()
	var a0: float = deg_to_rad(-68.0)
	var a1: float = deg_to_rad(68.0)
	var r_out: float = 2.15
	for i: int in range(segs + 1):
		var s: float = float(i) / float(segs)
		var ang: float = lerpf(a0, a1, s)
		var width: float = lerpf(0.06, 0.72, pow(s, 0.75))
		var d: Vector3 = Vector3(sin(ang), 0.0, -cos(ang))
		verts.append(d * r_out)
		verts.append(d * (r_out - width))
		# Razor-bright outer blade edge feathering smoothly to transparent inner trail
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
	var arr_mesh: ArrayMesh = ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return arr_mesh


func play_interact_anim() -> void:
	if _hero_model == null or _action_pose_timer > 0.0:
		return
	_action_pose_timer = 0.24
	if _anim_player != null:
		var tw_anim: Tween = create_tween()
		tw_anim.tween_property(_hero_model, "scale", Vector3(1.12, 0.86, 1.12), 0.08)
		tw_anim.tween_property(_hero_model, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		return
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(_hero_model, "rotation_degrees:x", -22.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_hero_model, "scale", Vector3(1.14, 0.86, 1.14), 0.09)
	tw.chain().set_parallel(true)
	tw.tween_property(_hero_model, "rotation_degrees:x", 0.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_hero_model, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	if _weapon_pivot != null:
		var tw_w: Tween = create_tween()
		tw_w.tween_property(_weapon_pivot, "rotation_degrees", Vector3(36.0, 0.0, -18.0), 0.10)
		tw_w.tween_property(_weapon_pivot, "rotation_degrees", Vector3.ZERO, 0.14)


func _update_procedural_motion(move_input: Vector3, delta: float) -> void:
	if _shield_aura != null and _shield_aura.visible:
		_shield_aura.rotation.y += delta * 2.6
		_shield_aura.position.y = 0.95 + sin(Time.get_ticks_msec() * 0.005) * 0.14

	# Berserk Fury glowing red ember cue when below 50% HP
	if GameManager.berserk_bonus > 0.0 and GameManager.current_health < GameManager.max_health * 0.5:
		_berserk_mote_timer -= delta
		if _berserk_mote_timer <= 0.0:
			_berserk_mote_timer = 0.20
			VFX.spawn_rising_motes(global_position, Color(1.0, 0.20, 0.14, 0.9), 2, 1.6)

	# Low-HP heartbeat that matches the pulsing red vignette
	var hp_ratio: float = GameManager.current_health / maxf(GameManager.max_health, 1.0)
	if hp_ratio < 0.30 and GameManager.current_health > 0.0:
		_heartbeat_timer -= delta
		if _heartbeat_timer <= 0.0:
			_heartbeat_timer = lerpf(0.55, 0.95, clampf(hp_ratio / 0.30, 0.0, 1.0))
			GameManager.play_sfx("heartbeat", 0.02)

	if _hero_model == null:
		return

	if _anim_player != null:
		_hero_model.position = _hero_base_pos
		_hero_model.rotation_degrees = _hero_base_rot_deg
		var skeletal_speed: float = Vector2(velocity.x, velocity.z).length()
		if _is_dashing:
			_play_skeletal_anim("Dash", 0.06, 1.35)
		elif _is_attacking or _action_pose_timer > 0.0 or _hurt_pose_timer > 0.0:
			pass
		elif skeletal_speed > 0.55 and move_input.length_squared() > 0.01:
			_play_skeletal_anim("Walk", 0.10, clampf(skeletal_speed / 5.2, 0.85, 1.75))
			_step_sound_timer -= delta
			if _step_sound_timer <= 0.0:
				_step_sound_timer = clampf(0.28 / (GameManager.move_speed / 6.0), 0.15, 0.30)
				GameManager.play_sfx("footstep", 0.18)
				VFX.spawn_dust(global_position, Color(0.48, 0.44, 0.40, 0.45), 3)
		else:
			_play_skeletal_anim("Idle", 0.18, 1.0)
		return

	# Let explosive attack / hurt tweens drive the body unobstructed while active
	if _action_pose_timer > 0.0 or _hurt_pose_timer > 0.0:
		return

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var lerp_fast: float = clampf(delta * 18.0, 0.0, 1.0)
	var lerp_med: float = clampf(delta * 13.0, 0.0, 1.0)

	if _is_dashing:
		# Extreme aerodynamic dash dive & battering-ram shield pose
		_hero_model.position.y = lerpf(_hero_model.position.y, 0.22, lerp_fast)
		_hero_model.rotation_degrees.x = lerpf(_hero_model.rotation_degrees.x, -42.0, lerp_fast)
		_hero_model.rotation_degrees.y = lerpf(_hero_model.rotation_degrees.y, -22.0, lerp_fast)
		_hero_model.rotation_degrees.z = lerpf(_hero_model.rotation_degrees.z, 0.0, lerp_fast)
		_hero_model.scale = _hero_model.scale.lerp(Vector3(0.76, 0.80, 1.40), lerp_fast)
		if _weapon_pivot != null:
			_weapon_pivot.rotation_degrees = _weapon_pivot.rotation_degrees.lerp(Vector3(-72.0, 30.0, -25.0), lerp_fast)
		if _shield_pivot != null:
			_shield_pivot.rotation_degrees = _shield_pivot.rotation_degrees.lerp(Vector3(-18.0, -52.0, 15.0), lerp_fast)
	elif horiz_speed > 0.55 and move_input.length_squared() > 0.01:
		# Athletic weighted stride: snappy foot plant, bold shoulder/hip sway, directional lean & arm pump
		var stride_freq: float = 12.6 * (GameManager.move_speed / 6.0)
		_walk_cycle += delta * stride_freq
		var s: float = sin(_walk_cycle)
		var hop: float = pow(absf(s), 0.72)
		var bob: float = hop * 0.17
		var sway_roll: float = s * 16.5
		var torso_twist: float = -s * 14.0
		var stretch_y: float = 0.90 + hop * 0.18
		var squash_xz: float = 1.07 - hop * 0.10

		_hero_model.position.y = lerpf(_hero_model.position.y, bob, lerp_fast)
		var local_vel: Vector3 = visual_root.global_transform.basis.inverse() * velocity
		var spd_ref: float = maxf(GameManager.move_speed, 0.1)
		var lean_pitch: float = clampf(local_vel.z / spd_ref, -1.0, 0.55) * 20.0
		var lean_roll: float = -clampf(local_vel.x / spd_ref, -1.0, 1.0) * 15.0
		_hero_model.rotation_degrees.x = lerpf(_hero_model.rotation_degrees.x, lean_pitch, lerp_med)
		_hero_model.rotation_degrees.y = lerpf(_hero_model.rotation_degrees.y, torso_twist, lerp_fast)
		_hero_model.rotation_degrees.z = lerpf(_hero_model.rotation_degrees.z, sway_roll + lean_roll, lerp_fast)
		_hero_model.scale = _hero_model.scale.lerp(Vector3(squash_xz, stretch_y, squash_xz), lerp_fast)

		if _weapon_pivot != null:
			_weapon_pivot.rotation_degrees = _weapon_pivot.rotation_degrees.lerp(Vector3(-s * 42.0 - 8.0, 14.0, -s * 16.0), lerp_fast)
		if _shield_pivot != null:
			_shield_pivot.rotation_degrees = _shield_pivot.rotation_degrees.lerp(Vector3(s * 36.0 - 8.0, -18.0, s * 14.0), lerp_fast)

		_step_sound_timer -= delta
		if _step_sound_timer <= 0.0:
			_step_sound_timer = clampf(0.28 / (GameManager.move_speed / 6.0), 0.15, 0.30)
			GameManager.play_sfx("footstep", 0.18)
			VFX.spawn_dust(global_position, Color(0.48, 0.44, 0.40, 0.45), 3)
	else:
		# Lively combat-ready breathing stance (visible even from isometric height!)
		var t: float = Time.get_ticks_msec() * 0.0042
		var breath: float = sin(t)
		_hero_model.position.y = lerpf(_hero_model.position.y, (breath * 0.5 + 0.5) * 0.075, lerp_med)
		_hero_model.rotation_degrees.x = lerpf(_hero_model.rotation_degrees.x, -4.0 + breath * 3.5, lerp_med)
		_hero_model.rotation_degrees.y = lerpf(_hero_model.rotation_degrees.y, sin(t * 0.5) * 5.0, lerp_med)
		_hero_model.rotation_degrees.z = lerpf(_hero_model.rotation_degrees.z, sin(t * 0.5) * 3.5, lerp_med)
		_hero_model.scale = _hero_model.scale.lerp(Vector3(1.0 + breath * 0.05, 1.0 - breath * 0.05, 1.0 + breath * 0.03), lerp_med)

		if _weapon_pivot != null:
			_weapon_pivot.rotation_degrees = _weapon_pivot.rotation_degrees.lerp(Vector3(8.0 + breath * 10.0, 10.0, -6.0), lerp_med)
		if _shield_pivot != null:
			_shield_pivot.rotation_degrees = _shield_pivot.rotation_degrees.lerp(Vector3(-6.0 - breath * 8.0, -12.0, 6.0), lerp_med)


func _update_timers(delta: float) -> void:
	_mouse_idle_timer += delta
	if _mouse_idle_timer > 2.5:
		_use_mouse_aim = false

	if _action_pose_timer > 0.0:
		_action_pose_timer = maxf(_action_pose_timer - delta, 0.0)

	if _hurt_pose_timer > 0.0:
		_hurt_pose_timer = maxf(_hurt_pose_timer - delta, 0.0)

	if _combo_reset_timer > 0.0:
		_combo_reset_timer -= delta
		if _combo_reset_timer <= 0.0:
			_combo_step = 0

	if _invulnerable_timer > 0.0:
		_invulnerable_timer = maxf(_invulnerable_timer - delta, 0.0)

	if _attack_cooldown_timer > 0.0:
		_attack_cooldown_timer = maxf(_attack_cooldown_timer - delta, 0.0)

	if _is_attacking:
		_attack_active_timer -= delta
		if _attack_active_timer <= 0.0:
			_end_attack()

	if _is_dashing:
		_dash_timer -= delta
		if _dash_timer <= 0.0:
			_end_dash()

	if _dash_cooldown_timer > 0.0:
		_dash_cooldown_timer = maxf(_dash_cooldown_timer - delta, 0.0)
		var cd: float = maxf(GameManager.dash_cooldown, 0.1)
		GameManager.update_dash_cooldown(1.0 - (_dash_cooldown_timer / cd))
	else:
		GameManager.update_dash_cooldown(1.0)


func _get_camera_relative_input() -> Vector3:
	var raw_x: float = Input.get_axis("move_left", "move_right")
	var raw_y: float = Input.get_axis("move_up", "move_down")
	if is_zero_approx(raw_x) and is_zero_approx(raw_y):
		return Vector3.ZERO

	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return Vector3(raw_x, 0.0, raw_y).normalized()

	var cam_basis: Basis = cam.global_transform.basis
	var forward: Vector3 = -cam_basis.z
	forward.y = 0.0
	forward = forward.normalized()

	var right: Vector3 = cam_basis.x
	right.y = 0.0
	right = right.normalized()

	var move_dir: Vector3 = (right * raw_x) + (forward * -raw_y)
	return move_dir.normalized()


func _update_aiming(move_input: Vector3, delta: float) -> void:
	var desired_dir: Vector3 = _facing_dir

	if _is_dashing:
		desired_dir = _dash_dir
	elif _use_mouse_aim:
		var mouse_dir: Vector3 = _get_mouse_aim_direction()
		if mouse_dir.length_squared() > 0.001:
			desired_dir = mouse_dir
	elif move_input.length_squared() > 0.001:
		desired_dir = move_input

	_facing_dir = desired_dir.normalized()
	var target_yaw: float = atan2(-_facing_dir.x, -_facing_dir.z)
	visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf(delta * 22.0, 0.0, 1.0))


func _get_mouse_aim_direction() -> Vector3:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return Vector3.ZERO
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var ray_origin: Vector3 = cam.project_ray_origin(mouse_pos)
	var ray_normal: Vector3 = cam.project_ray_normal(mouse_pos)
	var ground_plane: Plane = Plane(Vector3.UP, global_position.y)
	var hit_point: Variant = ground_plane.intersects_ray(ray_origin, ray_normal)
	if hit_point == null:
		return Vector3.ZERO
	var to_cursor: Vector3 = (hit_point as Vector3) - global_position
	to_cursor.y = 0.0
	if to_cursor.length_squared() < 0.01:
		return Vector3.ZERO
	return to_cursor.normalized()


func _can_attack() -> bool:
	return not _is_attacking and _attack_cooldown_timer <= 0.0 and not _is_dashing


func _start_attack() -> void:
	var speed_mult: float = maxf(GameManager.attack_speed_mult, 0.5)
	var step: int = _combo_step
	var is_backhand: bool = (step == 1)
	var is_finisher: bool = (step == 2)
	_attack_is_finisher = is_finisher

	var active_time: float = maxf(0.085, (BASE_ATTACK_ACTIVE_TIME * (1.28 if is_finisher else 1.0)) / speed_mult)
	_is_attacking = true
	_attack_active_timer = active_time
	_attack_cooldown_timer = maxf(0.14, (BASE_ATTACK_COOLDOWN * (1.16 if is_finisher else 1.0)) / speed_mult)
	_action_pose_timer = active_time + (0.20 if is_finisher else 0.14)
	_hit_enemies_this_swing.clear()

	# 3-hit combo: 0 Forehand Cleave -> 1 Agile Backhand -> 2 Heavy Spinning Finisher!
	_combo_step = (_combo_step + 1) % 3
	_combo_reset_timer = 0.85

	if _use_mouse_aim:
		var mouse_dir: Vector3 = _get_mouse_aim_direction()
		if mouse_dir.length_squared() > 0.001:
			_facing_dir = mouse_dir
			visual_root.rotation.y = atan2(-_facing_dir.x, -_facing_dir.z)

	# Forward combat lunge impulse (stronger on combo finisher!)
	_knockback_velocity += _facing_dir * (7.5 if is_finisher else (5.8 if is_backhand else 4.8))

	var rng: float = GameManager.attack_range_mult * (1.22 if is_finisher else 1.0)
	attack_hitbox.scale = Vector3(rng, 1.0, rng)
	attack_hitbox.position = Vector3(0.0, 0.95, -1.25 * rng)
	slash_mesh.position = Vector3(0.0, 0.95, 0.0)

	# Tint slash arc crimson when Berserk is active, fiery gold on finisher, warm steel-gold otherwise
	var berserk_on: bool = GameManager.berserk_bonus > 0.0 and GameManager.current_health < GameManager.max_health * 0.5
	if _slash_mat != null:
		if berserk_on:
			_slash_mat.albedo_color = Color(1.0, 0.22, 0.16, 1.0)
		elif is_finisher:
			_slash_mat.albedo_color = Color(1.0, 0.78, 0.34, 1.0)
		else:
			_slash_mat.albedo_color = Color(1.0, 0.92, 0.66, 1.0)

	attack_shape.disabled = false
	attack_hitbox.monitoring = true
	slash_mesh.visible = true

	if is_finisher:
		GameManager.play_sfx("sword_swing_3", 0.06)
		VFX.spawn_burst(global_position + Vector3(0.0, 0.9, 0.0) + _facing_dir * 1.1, Color(1.0, 0.82, 0.35, 1.0), 7, 1.8, 0.09)
		VFX.spawn_dust(global_position, Color(0.55, 0.50, 0.44, 0.5), 3)
	elif is_backhand:
		GameManager.play_sfx("sword_swing_2", 0.08)
	else:
		GameManager.play_sfx("sword_swing_1", 0.08)

	var dir_sign: float = -1.0 if is_backhand else 1.0
	if _action_tween != null and _action_tween.is_running():
		_action_tween.kill()
	_action_tween = create_tween()
	_action_tween.set_parallel(true)

	# Diagonal sweeping crescent trail (full 240-deg horizontal cleave on step 2!)
	var mirror: float = -1.0 if is_backhand else 1.0
	var start_yaw: float = 125.0 if is_finisher else (82.0 * dir_sign)
	var end_yaw: float = -135.0 if is_finisher else (-82.0 * dir_sign)
	var roll_tilt: float = 4.0 if is_finisher else (22.0 * dir_sign)
	slash_mesh.rotation_degrees = Vector3(-14.0 if is_backhand else 10.0, start_yaw, roll_tilt)
	slash_mesh.scale = Vector3(0.92 * rng * mirror, 1.0, 0.92 * rng)
	_action_tween.tween_property(slash_mesh, "rotation_degrees:y", end_yaw, active_time + 0.04).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(slash_mesh, "scale", Vector3((1.30 if is_finisher else 1.16) * rng * mirror, 1.0, (1.30 if is_finisher else 1.16) * rng), active_time + 0.08)
	if _slash_mat != null:
		_slash_mat.albedo_color.a = 1.0
		_action_tween.tween_property(_slash_mat, "albedo_color:a", 0.0, 0.16).set_delay(active_time * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_slash_serial += 1
	var my_serial: int = _slash_serial
	get_tree().create_timer(active_time + 0.24, false).timeout.connect(func() -> void:
		if _slash_serial == my_serial and is_instance_valid(slash_mesh):
			slash_mesh.visible = false
	)

	# Skeletal attack animation synchronized with hitbox active window, or procedural fallback
	var atk_anim: String = "Attack_3" if is_finisher else ("Attack_2" if is_backhand else "Attack_1")
	if _anim_player != null and _anim_player.has_animation(atk_anim):
		_hero_model.position = _hero_base_pos
		_hero_model.rotation_degrees = _hero_base_rot_deg
		_hero_model.scale = Vector3.ONE
		var anim_len: float = maxf(_anim_player.get_animation(atk_anim).length, 0.25)
		var target_play_time: float = maxf(_action_pose_timer + 0.04, 0.24)
		var anim_speed: float = clampf(anim_len / target_play_time, 1.35, 3.2)
		_play_skeletal_anim(atk_anim, 0.04, anim_speed, true)
	elif _hero_model != null:
		if is_finisher:
			_hero_model.rotation_degrees = Vector3(18.0, 85.0, 12.0)
			_hero_model.scale = Vector3(0.84, 1.24, 0.86)
			_hero_model.position.y = 0.34
			_action_tween.tween_property(_hero_model, "rotation_degrees", Vector3(-30.0, -275.0, -14.0), active_time + 0.04).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			_action_tween.tween_property(_hero_model, "scale", Vector3(1.26, 0.78, 1.26), active_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_action_tween.tween_property(_hero_model, "position:y", 0.0, active_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_action_tween.chain().set_parallel(true)
			_action_tween.tween_property(_hero_model, "rotation_degrees", Vector3.ZERO, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_action_tween.tween_property(_hero_model, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		else:
			_hero_model.rotation_degrees = Vector3(14.0, 48.0 * dir_sign, 18.0 * dir_sign)
			_hero_model.scale = Vector3(0.86, 1.18, 0.90)
			_hero_model.position.y = 0.20 if is_backhand else 0.12
			_action_tween.tween_property(_hero_model, "rotation_degrees", Vector3(-26.0, -54.0 * dir_sign, -20.0 * dir_sign), active_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			_action_tween.tween_property(_hero_model, "scale", Vector3(1.22, 0.82, 1.24), active_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_action_tween.tween_property(_hero_model, "position:y", 0.0, active_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_action_tween.chain().set_parallel(true)
			_action_tween.tween_property(_hero_model, "rotation_degrees", Vector3.ZERO, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_action_tween.tween_property(_hero_model, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	if _weapon_pivot != null:
		_weapon_pivot.rotation_degrees = Vector3(64.0 if is_finisher else 58.0, 102.0 * dir_sign, 36.0 * dir_sign)
		var tw_w: Tween = create_tween()
		tw_w.tween_property(_weapon_pivot, "rotation_degrees", Vector3(-56.0, -112.0 * dir_sign, -38.0 * dir_sign), active_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw_w.tween_property(_weapon_pivot, "rotation_degrees", Vector3.ZERO, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if _shield_pivot != null:
		_shield_pivot.rotation_degrees = Vector3(-18.0, -50.0 * dir_sign, -22.0 * dir_sign)
		var tw_sh: Tween = create_tween()
		tw_sh.tween_property(_shield_pivot, "rotation_degrees", Vector3(24.0, 56.0 * dir_sign, 26.0 * dir_sign), active_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw_sh.tween_property(_shield_pivot, "rotation_degrees", Vector3.ZERO, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _end_attack() -> void:
	_is_attacking = false
	attack_hitbox.monitoring = false
	attack_shape.disabled = true


func _on_attack_hitbox_body_entered(body: Node3D) -> void:
	if _is_attacking:
		_try_hit_body(body)


func _check_overlapping_enemies() -> void:
	for body: Node3D in attack_hitbox.get_overlapping_bodies():
		_try_hit_body(body)


func _try_hit_body(body: Node3D) -> void:
	if body in _hit_enemies_this_swing:
		return
	if body.has_method("take_damage") and body.is_in_group("enemies"):
		_hit_enemies_this_swing.append(body)
		var knock_dir: Vector3 = (body.global_position - global_position)
		knock_dir.y = 0.0
		if knock_dir.length_squared() < 0.001:
			knock_dir = _facing_dir

		var dmg_info: Dictionary = GameManager.compute_player_attack_damage()
		var final_dmg: float = dmg_info["damage"] as float
		var is_crit: bool = dmg_info["is_crit"] as bool

		var knock_mult: float = 1.35 if _attack_is_finisher else 1.0
		body.call("take_damage", final_dmg, knock_dir.normalized() * KNOCKBACK_FORCE * knock_mult)
		var streak_col: Color = Color(1.0, 0.84, 0.30, 1.0) if (is_crit or _attack_is_finisher) else Color(1.0, 0.93, 0.78, 1.0)
		VFX.spawn_slash_hit(body.global_position, knock_dir, streak_col, is_crit or _attack_is_finisher)
		if is_crit:
			GameManager.play_sfx("sword_crit", 0.07)
			GameManager.request_camera_shake(0.28, 0.16)
			GameManager.request_hitstop(0.055)
			VFX.spawn_burst(body.global_position + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.82, 0.22, 1.0), 14, 2.2, 0.15)
			VFX.spawn_floating_text(body.global_position, "¡CRIT %d!" % int(roundf(final_dmg)), Color(1.0, 0.84, 0.22, 1.0), true)
		else:
			var hit_sfx: String = "sword_hit_bone"
			if body is Enemy:
				var arch: String = (body as Enemy).archetype
				if arch == "brute" or arch == "boss_warden" or arch == "boss_dreadlord":
					hit_sfx = "sword_hit_armor"
				elif arch == "wraith":
					hit_sfx = "sword_hit_ghost"
			GameManager.play_sfx(hit_sfx, 0.09)
			GameManager.request_camera_shake(0.16, 0.1)
			GameManager.request_hitstop(0.035)
			VFX.spawn_floating_text(body.global_position, "%d" % int(roundf(final_dmg)), Color(0.96, 0.94, 0.88, 1.0), false)


func _can_dash() -> bool:
	return not _is_dashing and _dash_cooldown_timer <= 0.0


func _start_dash(move_input: Vector3) -> void:
	_is_dashing = true
	_dash_timer = DASH_DURATION
	_dash_ghost_timer = 0.0
	_action_pose_timer = 0.0
	_dash_cooldown_timer = GameManager.dash_cooldown
	_invulnerable_timer = maxf(_invulnerable_timer, DASH_DURATION + 0.08)
	_dash_dir = move_input.normalized() if move_input.length_squared() > 0.01 else _facing_dir.normalized()

	collision_mask = 1
	GameManager.play_sfx("dash", 0.08)
	_trigger_flash(_dash_material, DASH_DURATION)
	VFX.spawn_dust(global_position, Color(0.65, 0.72, 0.85, 0.6), 6)
	GameManager.update_dash_cooldown(0.0)

	if GameManager.dash_shockwave_damage > 0.0:
		_trigger_dash_shockwave(GameManager.dash_shockwave_damage)


func _end_dash() -> void:
	_is_dashing = false
	collision_mask = 5
	VFX.spawn_dust(global_position, Color(0.55, 0.52, 0.48, 0.5), 4)
	# Juicy squash-and-bounce landing out of dash!
	if _hero_model != null:
		_hero_model.scale = Vector3(1.28, 0.74, 1.28)
		_hero_model.position.y = 0.0
		var tw_land: Tween = create_tween()
		tw_land.tween_property(_hero_model, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _trigger_dash_shockwave(shock_dmg: float) -> void:
	var radius: float = 3.8
	GameManager.play_sfx("dash_shockwave", 0.08)
	VFX.spawn_ring(global_position, Color(0.78, 0.40, 1.0, 0.85), radius, 0.28)
	VFX.spawn_burst(global_position + Vector3(0.0, 0.4, 0.0), Color(0.78, 0.42, 1.0, 1.0), 10, 2.2, 0.13)
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not (node is Node3D):
			continue
		var enemy_node: Node3D = node as Node3D
		var diff: Vector3 = enemy_node.global_position - global_position
		diff.y = 0.0
		if diff.length() <= radius and enemy_node.has_method("take_damage"):
			var push: Vector3 = diff.normalized() if diff.length() > 0.01 else _dash_dir
			enemy_node.call("take_damage", shock_dmg, push * 9.0)
			VFX.spawn_floating_text(enemy_node.global_position, "%d" % int(roundf(shock_dmg)), Color(0.84, 0.52, 1.0, 1.0), false)


func _collect_meshes(node: Node) -> void:
	for child: Node in node.get_children():
		if child is MeshInstance3D and child != slash_mesh:
			_meshes.append(child as MeshInstance3D)
		_collect_meshes(child)


func _trigger_flash(mat: StandardMaterial3D, duration: float) -> void:
	for mesh: MeshInstance3D in _meshes:
		mesh.material_override = mat
	var timer: SceneTreeTimer = get_tree().create_timer(duration, false)
	timer.timeout.connect(_clear_material_override)


func _clear_material_override() -> void:
	if not is_inside_tree():
		return
	for mesh: MeshInstance3D in _meshes:
		if is_instance_valid(mesh):
			mesh.material_override = null
