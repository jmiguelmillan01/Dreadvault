class_name Player
extends CharacterBody3D

const GRAVITY: float = 24.0
const BASE_ATTACK_COOLDOWN: float = 0.34
const BASE_ATTACK_ACTIVE_TIME: float = 0.14
const DASH_DURATION: float = 0.19
const DASH_SPEED: float = 18.8
const HURT_IFRAMES: float = 0.35
const KNOCKBACK_FORCE: float = 9.0
const INPUT_BUFFER_WINDOW: float = 0.14
const PROJECTILE_SCENE: PackedScene = preload("res://scenes/combat/Projectile.tscn")

@onready var visual_root: Node3D = $VisualRoot
@onready var slash_mesh: MeshInstance3D = $VisualRoot/SlashArc
@onready var attack_hitbox: Area3D = $VisualRoot/AttackHitbox
@onready var attack_shape: CollisionShape3D = $VisualRoot/AttackHitbox/CollisionShape3D

var _hero_model: Node3D = null
var _tilt_pivot: Node3D = null
var _hero_base_pos: Vector3 = Vector3.ZERO
var _hero_base_rot_deg: Vector3 = Vector3.ZERO
var _weapon_pivot: Node3D = null
var _shield_pivot: Node3D = null
var _anim_player: AnimationPlayer = null
var _active_anim: String = ""
var _hand_socket: BoneAttachment3D = null
var _sword_node: Node3D = null
var _equipped_sword_id: String = ""
var _shield_aura: MeshInstance3D = null
var _facing_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _use_mouse_aim: bool = true
var _mouse_idle_timer: float = 0.0
var _combat_aim_timer: float = 0.0

var _is_attacking: bool = false
var _attack_in_windup: bool = false
var _attack_windup_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _attack_active_timer: float = 0.0
var _attack_buffer_timer: float = 0.0
var _combo_step: int = 0
var _combo_reset_timer: float = 0.0
var _attack_is_finisher: bool = false
var _pending_is_backhand: bool = false
var _pending_combo_dmg_mult: float = 1.0
var _pending_active_time: float = BASE_ATTACK_ACTIVE_TIME
var _pending_feel: Dictionary = {}
var _hit_enemies_this_swing: Array[Node] = []

var _is_dashing: bool = false
var _dash_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0
var _dash_buffer_timer: float = 0.0
var _dash_ghost_timer: float = 0.0
var _dash_dir: Vector3 = Vector3(0.0, 0.0, -1.0)

# Exaggerated procedural motion & pose override timers
var _walk_cycle: float = 0.0
var _step_sound_timer: float = 0.0
var _turn_dust_cooldown: float = 0.0
var _berserk_mote_timer: float = 0.0
var _action_pose_timer: float = 0.0
var _hurt_pose_timer: float = 0.0
var _invulnerable_timer: float = 0.0
var _knockback_velocity: Vector3 = Vector3.ZERO
var _flash_material: StandardMaterial3D
var _dash_material: StandardMaterial3D
var _shield_material: StandardMaterial3D
var _meshes: Array[MeshInstance3D] = []
var _audio_listener: AudioListener3D = null
var _action_tween: Tween = null
var _tilt_tween: Tween = null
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
		_tilt_pivot = Node3D.new()
		_tilt_pivot.name = "HeroTiltPivot"
		visual_root.add_child(_tilt_pivot)
		_hero_model.reparent(_tilt_pivot, true)
		_hero_base_pos = _hero_model.position
		_hero_base_rot_deg = _hero_model.rotation_degrees
	_weapon_pivot = visual_root.find_child("WeaponRight", true, false) as Node3D
	_shield_pivot = visual_root.find_child("ShieldLeft", true, false) as Node3D
	_anim_player = visual_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_configure_animation_player()
	_setup_weapon_socket()
	_collect_meshes(visual_root)
	_build_runic_shield_aura()
	_setup_slash_visual()
	if _tilt_pivot != null:
		var shadow: ContactShadow = ContactShadow.new()
		add_child(shadow)
		shadow.setup(_tilt_pivot, 0.66)
	_audio_listener = get_node_or_null("AudioListener3D") as AudioListener3D
	if _audio_listener != null:
		_audio_listener.make_current()
	attack_hitbox.body_entered.connect(_on_attack_hitbox_body_entered)
	GameManager.stats_changed.connect(_on_stats_changed)
	GameManager.economy_changed.connect(_sync_equipped_sword)
	GameManager.game_over_triggered.connect(_play_death_pose)
	GameManager.hero_leveled_up.connect(_on_hero_leveled_up)
	_sync_equipped_sword()
	_on_stats_changed()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		_use_mouse_aim = true
		_mouse_idle_timer = 0.0


func _physics_process(delta: float) -> void:
	if GameManager.is_game_over:
		return

	if _audio_listener != null:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			var cam_fwd: Vector3 = -cam.global_transform.basis.z
			cam_fwd.y = 0.0
			if cam_fwd.length_squared() > 0.001:
				cam_fwd = cam_fwd.normalized()
				_audio_listener.global_rotation = Vector3(0.0, atan2(-cam_fwd.x, -cam_fwd.z), 0.0)
	_update_timers(delta)
	var move_input: Vector3 = _get_camera_relative_input()

	if Input.is_action_just_pressed("use_flask") and GameManager.use_flask():
		VFX.spawn_ring(global_position, Color(0.95, 0.20, 0.26, 0.9), 2.2, 0.35)
		VFX.spawn_rising_motes(global_position, Color(0.32, 0.96, 0.56, 1.0), 10, 2.2)
		VFX.spawn_floating_text(global_position, "+FRASCO", Color(0.38, 0.98, 0.58, 1.0), true)
		_play_flask_gesture()

	if Input.is_action_just_pressed("use_gadget") and GameManager.use_fire_bomb():
		_throw_fire_bomb()

	if Input.is_action_just_pressed("dash"):
		_dash_buffer_timer = INPUT_BUFFER_WINDOW
	if Input.is_action_just_pressed("attack"):
		_attack_buffer_timer = INPUT_BUFFER_WINDOW

	if _dash_buffer_timer > 0.0 and _can_dash():
		_dash_buffer_timer = 0.0
		_attack_buffer_timer = 0.0
		_start_dash(move_input)

	if _attack_buffer_timer > 0.0 and _can_attack():
		_attack_buffer_timer = 0.0
		_start_attack()

	if _is_dashing:
		var progress: float = 1.0 - clampf(_dash_timer / DASH_DURATION, 0.0, 1.0)
		var speed_curve: float = lerpf(1.36, 0.58, progress * progress)
		velocity.x = _dash_dir.x * DASH_SPEED * speed_curve
		velocity.z = _dash_dir.z * DASH_SPEED * speed_curve
		_dash_ghost_timer -= delta
		if _dash_ghost_timer <= 0.0:
			_dash_ghost_timer = 0.042
			if _hero_model != null:
				VFX.spawn_silhouette(_hero_model, Color(0.30, 0.62, 1.0, 0.55), 0.30)
			else:
				VFX.spawn_dash_ghost(global_position, visual_root.rotation.y)
	else:
		# Crisp direction-change dust puff when reversing momentum sharply
		if _turn_dust_cooldown <= 0.0 and move_input.length_squared() > 0.1 and velocity.length() > 2.2:
			var vel_dir: Vector3 = Vector3(velocity.x, 0.0, velocity.z).normalized()
			if vel_dir.dot(move_input) < -0.35:
				_turn_dust_cooldown = 0.22
				VFX.spawn_dust(global_position, Color(0.55, 0.50, 0.45, 0.50), 3)
				if _tilt_pivot != null and _action_pose_timer <= 0.0:
					_tilt_pivot.scale = Vector3(1.10, 0.88, 1.10)

		var target_vel: Vector3 = move_input * GameManager.move_speed
		var accel_rate: float = 15.5 if move_input.length_squared() > 0.01 else 13.0
		velocity.x = lerpf(velocity.x, target_vel.x, clampf(delta * accel_rate, 0.0, 1.0)) + _knockback_velocity.x
		velocity.z = lerpf(velocity.z, target_vel.z, clampf(delta * accel_rate, 0.0, 1.0)) + _knockback_velocity.z
		_knockback_velocity = _knockback_velocity.move_toward(Vector3.ZERO, delta * 26.0)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	move_and_slide()
	_enforce_floor_safety_net()
	_update_aiming(move_input, delta)
	_update_procedural_motion(move_input, delta)

	if _is_attacking and not _attack_in_windup:
		_check_overlapping_enemies()


func reset_for_room(spawn_pos: Vector3) -> void:
	global_position = spawn_pos
	_last_safe_pos = spawn_pos
	velocity = Vector3.ZERO
	_knockback_velocity = Vector3.ZERO
	_is_dashing = false
	_cancel_attack()
	_dash_timer = 0.0
	_attack_buffer_timer = 0.0
	_dash_buffer_timer = 0.0
	_action_pose_timer = 0.0
	_hurt_pose_timer = 0.0
	_invulnerable_timer = 0.35
	collision_mask = 5
	_clear_material_override()
	if _hero_model != null:
		_hero_model.position = _hero_base_pos
		_hero_model.rotation_degrees = _hero_base_rot_deg
		_hero_model.scale = Vector3.ONE
	if _tilt_pivot != null:
		if _tilt_tween != null and _tilt_tween.is_running():
			_tilt_tween.kill()
		_tilt_pivot.position = Vector3.ZERO
		_tilt_pivot.rotation_degrees = Vector3.ZERO
		_tilt_pivot.scale = Vector3(1.24, 0.72, 1.24)
		var land_tw: Tween = create_tween()
		land_tw.tween_property(_tilt_pivot, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	if _anim_player != null:
		_play_skeletal_anim("Idle", 0.0, 1.0, true)
	_on_stats_changed()
	VFX.spawn_dust(spawn_pos, Color(0.55, 0.52, 0.48, 0.5), 5)


func is_invulnerable() -> bool:
	return _is_dashing or _invulnerable_timer > 0.0


func _enforce_floor_safety_net() -> void:
	if is_on_floor() and global_position.y >= -0.25 and global_position.y <= 0.50:
		_last_safe_pos = global_position
	# Prevent falling into the abyss across multi-room chambers and connecting bridges
	if global_position.y < -0.80:
		global_position = Vector3(_last_safe_pos.x, maxf(_last_safe_pos.y, 0.15), _last_safe_pos.z)
		velocity = Vector3.ZERO
		_knockback_velocity = Vector3.ZERO
		_is_dashing = false
		collision_mask = 5


func take_damage(amount: float, knockback_dir: Vector3) -> void:
	if is_invulnerable() or GameManager.is_game_over:
		return

	_invulnerable_timer = HURT_IFRAMES
	var shown_dmg: float = GameManager.get_mitigated_player_damage(amount)
	var took_hp_damage: bool = GameManager.damage_player(amount)
	if took_hp_damage:
		_knockback_velocity = Vector3(knockback_dir.x, 0.0, knockback_dir.z).normalized() * 8.5
		_hurt_pose_timer = 0.24
		GameManager.play_sfx("hurt", 0.08)
		GameManager.request_camera_shake(0.34, 0.20)
		_trigger_flash(_flash_material, 0.14)
		VFX.spawn_burst(global_position + Vector3(0.0, 0.9, 0.0), Color(0.92, 0.14, 0.14, 1.0), 10, 1.7, 0.13)
		VFX.spawn_floating_text(global_position, "-%d" % int(roundf(shown_dmg)), Color(1.0, 0.28, 0.24, 1.0), false)
		if _tilt_pivot != null:
			var local_kn: Vector3 = visual_root.global_transform.basis.inverse() * knockback_dir.normalized()
			var flinch_pitch: float = clampf(-local_kn.z * 22.0, -24.0, 24.0)
			var flinch_roll: float = clampf(local_kn.x * 22.0, -24.0, 24.0)
			if _tilt_tween != null and _tilt_tween.is_running():
				_tilt_tween.kill()
			_tilt_tween = create_tween()
			_tilt_tween.set_parallel(true)
			_tilt_pivot.rotation_degrees = Vector3(flinch_pitch, randf_range(-10.0, 10.0), flinch_roll)
			_tilt_pivot.scale = Vector3(1.22, 0.78, 1.22)
			_tilt_tween.tween_property(_tilt_pivot, "rotation_degrees", Vector3.ZERO, 0.24).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			_tilt_tween.tween_property(_tilt_pivot, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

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
		_shield_aura.visible = GameManager.room_shield_active or GameManager.ward_totems > 0


func _on_hero_leveled_up(new_level: int) -> void:
	if not is_inside_tree():
		return
	var gold_col: Color = Color(1.0, 0.84, 0.28, 1.0)
	VFX.spawn_ring(global_position, Color(1.0, 0.84, 0.28, 0.92), 4.2, 0.44)
	VFX.spawn_rising_motes(global_position, gold_col, 18, 2.8)
	VFX.spawn_floating_text(global_position + Vector3(0.0, 0.4, 0.0), "¡NIVEL %d!" % new_level, gold_col, true)
	GameManager.request_screen_flash(Color(1.0, 0.86, 0.34, 1.0), 0.26)
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not (node is Node3D):
			continue
		var en: Node3D = node as Node3D
		var diff: Vector3 = en.global_position - global_position
		diff.y = 0.0
		if diff.length() <= 3.6 and en.has_method("take_damage"):
			var push: Vector3 = diff.normalized() if diff.length() > 0.01 else _facing_dir
			en.call("take_damage", 6.0, push * 7.5)
	if _tilt_pivot != null:
		if _tilt_tween != null and _tilt_tween.is_running():
			_tilt_tween.kill()
		_tilt_tween = create_tween()
		_tilt_tween.set_parallel(true)
		_tilt_pivot.scale = Vector3(1.16, 0.88, 1.16)
		_tilt_tween.tween_property(_tilt_pivot, "scale", Vector3.ONE, 0.26).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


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
		if anim_name == "Idle" or anim_name == "Walk" or anim_name == "Run" or anim_name == "Dash":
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


func _play_death_pose() -> void:
	# The tree is paused on game over, so this animation explicitly keeps running while paused.
	_cancel_attack()
	if _hero_model == null:
		return
	if _action_tween != null and _action_tween.is_running():
		_action_tween.kill()
	if _tilt_tween != null and _tilt_tween.is_running():
		_tilt_tween.kill()
	if _tilt_pivot != null:
		_tilt_pivot.position = Vector3.ZERO
		_tilt_pivot.rotation_degrees = Vector3.ZERO
		_tilt_pivot.scale = Vector3.ONE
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
		if _tilt_pivot != null:
			if _tilt_tween != null and _tilt_tween.is_running():
				_tilt_tween.kill()
			_tilt_tween = create_tween()
			_tilt_tween.set_parallel(true)
			_tilt_tween.tween_property(_tilt_pivot, "rotation_degrees:x", -16.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_tilt_tween.tween_property(_tilt_pivot, "scale", Vector3(1.12, 0.86, 1.12), 0.08)
			_tilt_tween.chain().set_parallel(true)
			_tilt_tween.tween_property(_tilt_pivot, "rotation_degrees:x", 0.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_tilt_tween.tween_property(_tilt_pivot, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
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


func _play_flask_gesture() -> void:
	if _tilt_pivot == null or _is_attacking or _is_dashing:
		return
	_action_pose_timer = maxf(_action_pose_timer, 0.22)
	if _tilt_tween != null and _tilt_tween.is_running():
		_tilt_tween.kill()
	_tilt_tween = create_tween()
	_tilt_tween.set_parallel(true)
	_tilt_tween.tween_property(_tilt_pivot, "rotation_degrees:x", 15.0, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tilt_tween.tween_property(_tilt_pivot, "position:y", 0.12, 0.09)
	_tilt_tween.tween_property(_tilt_pivot, "scale", Vector3(0.92, 1.14, 0.92), 0.09)
	_tilt_tween.chain().set_parallel(true)
	_tilt_tween.tween_property(_tilt_pivot, "rotation_degrees:x", 0.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tilt_tween.tween_property(_tilt_pivot, "position:y", 0.0, 0.16)
	_tilt_tween.tween_property(_tilt_pivot, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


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
		_hero_model.scale = Vector3.ONE
		var skeletal_speed: float = Vector2(velocity.x, velocity.z).length()
		var lean_w: float = clampf(delta * 15.0, 0.0, 1.0)
		if _is_dashing:
			_play_skeletal_anim("Dash", 0.05, 1.45)
			if _tilt_pivot != null:
				var d_prog: float = 1.0 - clampf(_dash_timer / DASH_DURATION, 0.0, 1.0)
				_tilt_pivot.position.y = sin(d_prog * PI) * 0.14
				_tilt_pivot.rotation_degrees = _tilt_pivot.rotation_degrees.lerp(Vector3(-24.0, 0.0, 0.0), clampf(delta * 24.0, 0.0, 1.0))
				_tilt_pivot.scale = _tilt_pivot.scale.lerp(Vector3(0.84, 0.88, 1.24), clampf(delta * 24.0, 0.0, 1.0))
		elif _is_attacking or _hurt_pose_timer > 0.0:
			pass
		elif _action_pose_timer > 0.0 and not (skeletal_speed > 1.35 and move_input.length_squared() > 0.01):
			pass
		elif skeletal_speed > 0.55 and move_input.length_squared() > 0.01:
			_action_pose_timer = 0.0
			var local_vel_anim: Vector3 = visual_root.global_transform.basis.inverse() * velocity
			var moving_backward: bool = GameManager.control_mode != GameManager.CONTROL_MODE_HADES and local_vel_anim.z > 0.35 * maxf(GameManager.move_speed, 0.1)
			var use_run: bool = _anim_player.has_animation("Run") and skeletal_speed > 3.25 and not moving_backward
			var clip_len: float = 0.567 if use_run else 0.967
			var stride_speed_scale: float = 1.0
			if use_run:
				stride_speed_scale = clampf(skeletal_speed / 3.95, 0.78, 1.85)
				_play_skeletal_anim("Run", 0.11, stride_speed_scale)
			else:
				var walk_div: float = 1.50 if moving_backward else 1.32
				stride_speed_scale = clampf(skeletal_speed / walk_div, 0.75, 2.05)
				_play_skeletal_anim("Walk", 0.11, stride_speed_scale)
			# Sync footsteps & subtle lateral weight directly to ground contact without lifting feet off floor
			var stride_rate: float = (TAU / maxf(clip_len / stride_speed_scale, 0.22))
			var prev_sin: float = sin(_walk_cycle)
			_walk_cycle += delta * stride_rate
			var cur_sin: float = sin(_walk_cycle)
			if _tilt_pivot != null:
				var local_vel: Vector3 = visual_root.global_transform.basis.inverse() * velocity
				var spd_ref: float = maxf(GameManager.move_speed, 0.1)
				var lean_roll: float = -clampf(local_vel.x / spd_ref, -1.0, 1.0) * 3.5
				_tilt_pivot.position.y = lerpf(_tilt_pivot.position.y, 0.0, lean_w)
				_tilt_pivot.rotation_degrees = _tilt_pivot.rotation_degrees.lerp(Vector3(0.0, 0.0, lean_roll), lean_w)
				_tilt_pivot.scale = _tilt_pivot.scale.lerp(Vector3.ONE, lean_w)
			# Sync footsteps directly with walk stride crossings instead of blind timer drift
			_step_sound_timer = maxf(_step_sound_timer - delta, 0.0)
			if ((prev_sin < 0.0 and cur_sin >= 0.0) or (prev_sin > 0.0 and cur_sin <= 0.0)) and _step_sound_timer <= 0.0:
				_step_sound_timer = 0.18 if use_run else 0.24
				GameManager.play_sfx("footstep", 0.18)
				VFX.spawn_dust(global_position, Color(0.48, 0.44, 0.40, 0.45), 3)
		else:
			_play_skeletal_anim("Idle", 0.18, 1.0)
			if _tilt_pivot != null:
				var t_breath: float = sin(Time.get_ticks_msec() * 0.0042)
				_tilt_pivot.position.y = lerpf(_tilt_pivot.position.y, 0.0, lean_w)
				_tilt_pivot.rotation_degrees = _tilt_pivot.rotation_degrees.lerp(Vector3.ZERO, lean_w)
				_tilt_pivot.scale = _tilt_pivot.scale.lerp(Vector3(1.0 + t_breath * 0.015, 1.0 - t_breath * 0.015, 1.0 + t_breath * 0.015), lean_w)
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
	if _combat_aim_timer > 0.0:
		_combat_aim_timer = maxf(_combat_aim_timer - delta, 0.0)

	if _turn_dust_cooldown > 0.0:
		_turn_dust_cooldown = maxf(_turn_dust_cooldown - delta, 0.0)

	if _attack_buffer_timer > 0.0:
		_attack_buffer_timer = maxf(_attack_buffer_timer - delta, 0.0)

	if _dash_buffer_timer > 0.0:
		_dash_buffer_timer = maxf(_dash_buffer_timer - delta, 0.0)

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
		if _attack_in_windup:
			_attack_windup_timer -= delta
			if _attack_windup_timer <= 0.0:
				_release_attack_strike()
		else:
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
	if GameManager.control_mode == GameManager.CONTROL_MODE_CURSOR_DIRECT:
		var cursor_fwd: Vector3 = Vector3.ZERO
		if _use_mouse_aim:
			cursor_fwd = _get_mouse_aim_direction()
			if cursor_fwd.length_squared() < 0.001:
				cursor_fwd = Vector3(_facing_dir.x, 0.0, _facing_dir.z)
		if cursor_fwd.length_squared() < 0.001 and cam != null:
			cursor_fwd = -cam.global_transform.basis.z
			cursor_fwd.y = 0.0
		if cursor_fwd.length_squared() < 0.001:
			cursor_fwd = Vector3(0.0, 0.0, -1.0)
		cursor_fwd = cursor_fwd.normalized()
		var cursor_right: Vector3 = cursor_fwd.cross(Vector3.UP).normalized()
		return ((cursor_right * raw_x) + (cursor_fwd * -raw_y)).normalized()

	if cam == null:
		return Vector3(raw_x, 0.0, raw_y).normalized()

	var cam_basis: Basis = cam.global_transform.basis
	var cam_fwd: Vector3 = -cam_basis.z
	cam_fwd.y = 0.0
	cam_fwd = cam_fwd.normalized()

	var cam_right: Vector3 = cam_basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized()

	return ((cam_right * raw_x) + (cam_fwd * -raw_y)).normalized()


func _update_aiming(move_input: Vector3, delta: float) -> void:
	var desired_dir: Vector3 = _facing_dir

	if _is_dashing:
		desired_dir = _dash_dir
	elif GameManager.control_mode == GameManager.CONTROL_MODE_HADES:
		if _is_attacking or _combat_aim_timer > 0.0:
			if _use_mouse_aim:
				var atk_mouse_dir: Vector3 = _get_mouse_aim_direction()
				if atk_mouse_dir.length_squared() > 0.001:
					desired_dir = atk_mouse_dir
		elif move_input.length_squared() > 0.001:
			desired_dir = move_input
		elif _use_mouse_aim:
			var idle_mouse_dir: Vector3 = _get_mouse_aim_direction()
			if idle_mouse_dir.length_squared() > 0.001:
				desired_dir = idle_mouse_dir
	else:
		if _use_mouse_aim:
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
	if to_cursor.length_squared() < 0.04:
		return Vector3.ZERO
	return to_cursor.normalized()


func _can_attack() -> bool:
	return not _is_attacking and _attack_cooldown_timer <= 0.0 and not _is_dashing


func _get_weapon_feel(wid: String) -> Dictionary:
	match wid:
		"ash_greatsword", "sword_bone_cleaver":
			return {"windup": 0.130, "active": 1.24, "slash": 1.32, "squash": Vector3(1.14, 0.86, 1.14), "lean": -14.0}
		"spectral_saber", "sword_ember_katana":
			return {"windup": 0.064, "active": 0.88, "slash": 0.96, "squash": Vector3(1.05, 0.95, 1.05), "lean": -10.0}
		"crimson_vampire", "sword_plague_fang":
			return {"windup": 0.082, "active": 0.96, "slash": 1.08, "squash": Vector3(1.08, 0.92, 1.08), "lean": -12.0}
		"runic_storm", "sword_abyssal_edge", "sword_sovereign":
			return {"windup": 0.094, "active": 1.08, "slash": 1.22, "squash": Vector3(1.10, 0.90, 1.10), "lean": -13.0}
		_:
			return {"windup": 0.088, "active": 1.00, "slash": 1.00, "squash": Vector3(1.08, 0.92, 1.08), "lean": -11.0}


func _start_attack() -> void:
	var speed_mult: float = maxf(GameManager.attack_speed_mult, 0.5)
	var step: int = _combo_step
	var is_backhand: bool = (step == 1)
	var is_finisher: bool = (step == 2)
	_attack_is_finisher = is_finisher
	_pending_is_backhand = is_backhand
	_pending_combo_dmg_mult = 1.38 if is_finisher else (0.92 if is_backhand else 1.00)
	_pending_feel = _get_weapon_feel(GameManager.equipped_weapon_id)

	var windup_time: float = maxf(0.050, (float(_pending_feel["windup"]) * (1.22 if is_finisher else 1.0)) / sqrt(speed_mult))
	var active_time: float = maxf(0.095, (BASE_ATTACK_ACTIVE_TIME * float(_pending_feel["active"]) * (1.26 if is_finisher else 1.0)) / speed_mult)
	_pending_active_time = active_time
	_is_attacking = true
	_attack_in_windup = true
	_attack_windup_timer = windup_time
	_attack_active_timer = 0.0
	_attack_cooldown_timer = maxf(windup_time + active_time + 0.04, (BASE_ATTACK_COOLDOWN * (1.16 if is_finisher else 1.0)) / speed_mult)
	_action_pose_timer = windup_time + active_time + (0.16 if is_finisher else 0.11)
	_hit_enemies_this_swing.clear()

	# 3-hit combo: 0 Forehand Cleave -> 1 Agile Backhand -> 2 Heavy Spinning Finisher!
	_combo_step = (_combo_step + 1) % 3
	_combo_reset_timer = 0.96
	_combat_aim_timer = 0.42

	if _use_mouse_aim:
		var mouse_dir: Vector3 = _get_mouse_aim_direction()
		if mouse_dir.length_squared() > 0.001:
			_facing_dir = mouse_dir
			visual_root.rotation.y = atan2(-_facing_dir.x, -_facing_dir.z)

	# Start skeletal windup coil immediately so blade reaches release right when hitbox opens!
	var dir_sign: float = -1.0 if is_backhand else 1.0
	var atk_anim: String = "Attack_3" if is_finisher else ("Attack_2" if is_backhand else "Attack_1")
	if _anim_player != null and _anim_player.has_animation(atk_anim):
		_hero_model.position = _hero_base_pos
		_hero_model.rotation_degrees = _hero_base_rot_deg
		_hero_model.scale = Vector3.ONE
		var anim_len: float = maxf(_anim_player.get_animation(atk_anim).length, 0.25)
		var anim_speed: float = 1.0
		if is_finisher:
			# Attack_3 spans 0.70s: crouch f4 (0.10s), whirlwind f6..f14 (0.17..0.43s), recover f22 (0.70s)
			var strike_end: float = windup_time + active_time + 0.06
			anim_speed = clampf(0.45 / maxf(strike_end, 0.22), 1.05, 2.05)
		else:
			# Attack_1/2 span 0.50s: windup peak f4 (0.10s), impact sweep f8..f10 (0.23..0.30s)
			var hit_window: float = windup_time + active_time * 0.42
			anim_speed = clampf((anim_len * 0.36) / maxf(hit_window, 0.09), 1.05, 2.25)
		_play_skeletal_anim(atk_anim, 0.06, anim_speed, true)

	# Subtle anticipation coil-back on tilt pivot
	if _tilt_pivot != null:
		if _tilt_tween != null and _tilt_tween.is_running():
			_tilt_tween.kill()
		_tilt_tween = create_tween()
		_tilt_tween.set_parallel(true)
		_tilt_tween.tween_property(_tilt_pivot, "rotation_degrees", Vector3(9.0 if is_finisher else 7.0, -14.0 * dir_sign, -6.0 * dir_sign), windup_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tilt_tween.tween_property(_tilt_pivot, "scale", _pending_feel["squash"] as Vector3, windup_time)
		if is_finisher:
			_tilt_tween.tween_property(_tilt_pivot, "position:y", 0.06, windup_time)
	elif _hero_model != null:
		if _action_tween != null and _action_tween.is_running():
			_action_tween.kill()
		_action_tween = create_tween()
		_action_tween.set_parallel(true)
		_hero_model.rotation_degrees = Vector3(14.0, 48.0 * dir_sign, 18.0 * dir_sign)
		_hero_model.scale = _pending_feel["squash"] as Vector3


func _release_attack_strike() -> void:
	if not _is_attacking or not is_inside_tree():
		return
	_attack_in_windup = false
	_attack_active_timer = _pending_active_time
	var active_time: float = _pending_active_time
	var is_backhand: bool = _pending_is_backhand
	var is_finisher: bool = _attack_is_finisher
	var feel: Dictionary = _pending_feel
	var dir_sign: float = -1.0 if is_backhand else 1.0

	if _use_mouse_aim:
		var mouse_dir: Vector3 = _get_mouse_aim_direction()
		if mouse_dir.length_squared() > 0.001:
			_facing_dir = mouse_dir
			visual_root.rotation.y = atan2(-_facing_dir.x, -_facing_dir.z)
	_combat_aim_timer = maxf(_combat_aim_timer, 0.34)

	var slash_mult: float = float(feel.get("slash", 1.0))
	var rng: float = GameManager.attack_range_mult * (1.24 if is_finisher else 1.0) * lerpf(1.0, slash_mult, 0.45)
	attack_hitbox.scale = Vector3(rng, 1.0, rng)
	attack_hitbox.position = Vector3(0.0, 0.95, -1.25 * rng)
	slash_mesh.position = Vector3(0.0, 0.95, 0.0)

	var weapon: Dictionary = GameManager.get_equipped_weapon()
	var w_trail: Color = weapon.get("trail_color", Color(1.0, 0.92, 0.66, 1.0)) as Color
	var berserk_on: bool = GameManager.berserk_bonus > 0.0 and GameManager.current_health < GameManager.max_health * 0.45
	if _slash_mat != null:
		if berserk_on:
			_slash_mat.albedo_color = Color(1.0, 0.22, 0.16, 1.0)
		elif is_finisher and GameManager.equipped_weapon_id == "iron_sword":
			_slash_mat.albedo_color = Color(1.0, 0.78, 0.34, 1.0)
		else:
			_slash_mat.albedo_color = w_trail

	attack_shape.disabled = false
	attack_hitbox.monitoring = true
	slash_mesh.visible = true

	if is_finisher and bool(weapon.get("storm_wave", false)):
		_fire_storm_arc()
	if is_finisher and bool(weapon.get("ember_blast", false)):
		_trigger_ember_blast()
	if is_finisher and GameManager.equipped_weapon_id == "spectral_saber" and _hero_model != null:
		VFX.spawn_silhouette(_hero_model, Color(0.28, 0.92, 1.0, 0.48), 0.24)
	elif is_finisher and (GameManager.equipped_weapon_id == "ash_greatsword" or GameManager.equipped_weapon_id == "sword_bone_cleaver"):
		GameManager.request_camera_shake(0.14, 0.12)

	if is_finisher:
		GameManager.play_weapon_swing(GameManager.equipped_weapon_id, 2)
		VFX.spawn_burst(global_position + Vector3(0.0, 0.9, 0.0) + _facing_dir * 1.1, w_trail, 7, 1.8, 0.09)
	elif is_backhand:
		GameManager.play_weapon_swing(GameManager.equipped_weapon_id, 1)
	else:
		GameManager.play_weapon_swing(GameManager.equipped_weapon_id, 0)

	if _action_tween != null and _action_tween.is_running():
		_action_tween.kill()
	_action_tween = create_tween()
	_action_tween.set_parallel(true)

	# Sweeping crescent slash trail aligned strictly to blade release
	var mirror: float = -1.0 if is_backhand else 1.0
	var start_yaw: float = 128.0 if is_finisher else (84.0 * dir_sign)
	var end_yaw: float = -138.0 if is_finisher else (-84.0 * dir_sign)
	var roll_tilt: float = 4.0 if is_finisher else (22.0 * dir_sign)
	slash_mesh.rotation_degrees = Vector3(-14.0 if is_backhand else 10.0, start_yaw, roll_tilt)
	slash_mesh.scale = Vector3(0.95 * rng * mirror, 1.0, 0.95 * rng)
	_action_tween.tween_property(slash_mesh, "rotation_degrees:y", end_yaw, active_time + 0.04).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_action_tween.tween_property(slash_mesh, "scale", Vector3((1.34 if is_finisher else 1.18) * rng * mirror, 1.0, (1.34 if is_finisher else 1.18) * rng), active_time + 0.08)
	if _slash_mat != null:
		_slash_mat.albedo_color.a = 1.0
		_action_tween.tween_property(_slash_mat, "albedo_color:a", 0.0, 0.16).set_delay(active_time * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_slash_serial += 1
	var my_serial: int = _slash_serial
	get_tree().create_timer(active_time + 0.24, false).timeout.connect(func() -> void:
		if _slash_serial == my_serial and is_instance_valid(slash_mesh):
			slash_mesh.visible = false
	)

	# Additive snap-forward & follow-through recovery over skeletal anim
	if _tilt_pivot != null:
		if _tilt_tween != null and _tilt_tween.is_running():
			_tilt_tween.kill()
		_tilt_tween = create_tween()
		_tilt_tween.set_parallel(true)
		var lean_f: float = float(feel.get("lean", -12.0)) * (1.25 if is_finisher else 1.0)
		_tilt_tween.tween_property(_tilt_pivot, "rotation_degrees", Vector3(lean_f, 16.0 * dir_sign, 8.0 * dir_sign), active_time * 0.65).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_tilt_tween.tween_property(_tilt_pivot, "scale", Vector3(0.92, 1.08, 1.10), active_time * 0.65).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		if is_finisher:
			_tilt_tween.tween_property(_tilt_pivot, "position:y", 0.22, active_time * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tilt_tween.chain().set_parallel(true)
		_tilt_tween.tween_property(_tilt_pivot, "rotation_degrees", Vector3.ZERO, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tilt_tween.tween_property(_tilt_pivot, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_tilt_tween.tween_property(_tilt_pivot, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	if _anim_player == null and _hero_model != null:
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

	_check_overlapping_enemies()


func _cancel_attack() -> void:
	_is_attacking = false
	_attack_in_windup = false
	_attack_windup_timer = 0.0
	_attack_active_timer = 0.0
	attack_hitbox.monitoring = false
	attack_shape.disabled = true
	slash_mesh.visible = false


func _end_attack() -> void:
	_is_attacking = false
	_attack_in_windup = false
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
	if body.has_method("take_damage") and body.is_in_group("destructibles"):
		_hit_enemies_this_swing.append(body)
		body.call("take_damage", GameManager.attack_damage, _facing_dir)
		return
	if body.has_method("take_damage") and body.is_in_group("enemies"):
		_hit_enemies_this_swing.append(body)
		var knock_dir: Vector3 = (body.global_position - global_position)
		knock_dir.y = 0.0
		if knock_dir.length_squared() < 0.001:
			knock_dir = _facing_dir

		var dmg_info: Dictionary = GameManager.compute_player_attack_damage(_pending_combo_dmg_mult)
		var final_dmg: float = dmg_info["damage"] as float
		var is_crit: bool = dmg_info["is_crit"] as bool
		var weapon: Dictionary = GameManager.get_equipped_weapon()
		if body is Enemy:
			var enemy_ref: Enemy = body as Enemy
			var brute_mult: float = float(weapon.get("brute_mult", 1.0))
			if brute_mult > 1.0 and (enemy_ref.archetype == "brute" or enemy_ref.is_boss or enemy_ref.is_elite):
				final_dmg *= brute_mult
			var exec_mult: float = float(weapon.get("execute_mult", 1.0))
			if exec_mult > 1.0 and enemy_ref.current_health <= enemy_ref.max_health * 0.45:
				final_dmg *= exec_mult

		var w_knock: float = float(weapon.get("knockback_mult", 1.0))
		var knock_mult: float = (1.35 if _attack_is_finisher else 1.0) * w_knock
		body.call("take_damage", final_dmg, knock_dir.normalized() * KNOCKBACK_FORCE * knock_mult)
		var poison_dps: float = float(weapon.get("poison_dps", 0.0))
		if poison_dps > 0.0 and body.has_method("apply_poison"):
			body.call("apply_poison", maxf(poison_dps, GameManager.attack_damage * 0.28), 3.0)
		var streak_col: Color = Color(1.0, 0.84, 0.30, 1.0) if (is_crit or _attack_is_finisher) else (Color(1.0, 0.82, 0.35, 1.0) if GameManager.oil_floors_left > 0 else Color(1.0, 0.93, 0.78, 1.0))
		VFX.spawn_slash_hit(body.global_position, knock_dir, streak_col, is_crit or _attack_is_finisher)
		if is_crit:
			GameManager.play_sfx("sword_crit", 0.07)
			GameManager.play_sfx_pitched("impact_sub", 0.90, 0.05)
			GameManager.request_camera_shake(0.28, 0.16)
			GameManager.request_camera_punch(knock_dir.normalized(), 0.26)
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
			if _attack_is_finisher:
				GameManager.play_sfx_pitched("impact_sub", 0.98, 0.05)
			GameManager.request_camera_shake(0.16, 0.1)
			GameManager.request_camera_punch(knock_dir.normalized(), 0.18 if _attack_is_finisher else 0.11)
			GameManager.request_hitstop(0.035)
			VFX.spawn_floating_text(body.global_position, "%d" % int(roundf(final_dmg)), Color(0.96, 0.94, 0.88, 1.0), false)


func _can_dash() -> bool:
	return not _is_dashing and _dash_cooldown_timer <= 0.0


func _start_dash(move_input: Vector3) -> void:
	if _is_attacking:
		_cancel_attack()
	_is_dashing = true
	_dash_timer = DASH_DURATION
	_dash_ghost_timer = 0.0
	_action_pose_timer = 0.0
	_dash_cooldown_timer = GameManager.dash_cooldown
	_invulnerable_timer = maxf(_invulnerable_timer, DASH_DURATION + 0.08)
	_dash_dir = move_input.normalized() if move_input.length_squared() > 0.01 else _facing_dir.normalized()
	_facing_dir = _dash_dir
	visual_root.rotation.y = atan2(-_facing_dir.x, -_facing_dir.z)

	collision_mask = 1
	GameManager.play_sfx("dash", 0.08)
	GameManager.request_camera_punch(_dash_dir, 0.14)
	if _tilt_pivot != null and _tilt_tween != null and _tilt_tween.is_running():
		_tilt_tween.kill()
	_trigger_flash(_dash_material, DASH_DURATION)
	VFX.spawn_dust(global_position, Color(0.65, 0.72, 0.85, 0.6), 6)
	GameManager.update_dash_cooldown(0.0)

	if GameManager.dash_shockwave_damage > 0.0:
		_trigger_dash_shockwave(GameManager.dash_shockwave_damage)
	if GameManager.frost_floors_left > 0:
		_trigger_frost_wave()


func _end_dash() -> void:
	_is_dashing = false
	collision_mask = 5
	velocity.x *= 0.62
	velocity.z *= 0.62
	VFX.spawn_dust(global_position, Color(0.55, 0.52, 0.48, 0.5), 4)
	# Juicy squash-and-bounce landing out of dash on tilt pivot!
	var target_node: Node3D = _tilt_pivot if _tilt_pivot != null else _hero_model
	if target_node != null:
		if _tilt_tween != null and _tilt_tween.is_running():
			_tilt_tween.kill()
		target_node.scale = Vector3(1.26, 0.74, 1.26)
		target_node.position.y = 0.0
		var tw_land: Tween = create_tween()
		tw_land.set_parallel(true)
		tw_land.tween_property(target_node, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tw_land.tween_property(target_node, "rotation_degrees", Vector3.ZERO, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func get_camera_look_offset() -> Vector3:
	if GameManager.control_mode == GameManager.CONTROL_MODE_HADES:
		if _is_attacking or _combat_aim_timer > 0.0:
			var cmd: Vector3 = _get_mouse_aim_direction()
			if cmd.length_squared() > 0.01:
				return cmd
		var hv_h: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
		if hv_h.length() > 0.5:
			return (hv_h / maxf(GameManager.move_speed, 1.0)).limit_length(0.85)
		if _use_mouse_aim:
			var id_md: Vector3 = _get_mouse_aim_direction()
			if id_md.length_squared() > 0.01:
				return id_md * 0.65
		return _facing_dir * 0.45

	if _use_mouse_aim:
		var md: Vector3 = _get_mouse_aim_direction()
		if md.length_squared() > 0.01:
			return md
	var hv: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	if hv.length() > 0.5:
		return hv / maxf(GameManager.move_speed, 1.0)
	return _facing_dir * 0.45


func is_dashing_now() -> bool:
	return _is_dashing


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


func _setup_weapon_socket() -> void:
	if _hero_model == null:
		return
	var skel: Skeleton3D = _hero_model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return
	var socket_bone: String = ""
	for candidate: String in ["Weapon_R", "Hand_R", "Hand.R"]:
		if skel.find_bone(candidate) != -1:
			socket_bone = candidate
			break
	if socket_bone.is_empty():
		return
	_hand_socket = BoneAttachment3D.new()
	_hand_socket.name = "HandRSocket"
	_hand_socket.bone_name = socket_bone
	skel.add_child(_hand_socket)


func _sync_equipped_sword() -> void:
	if _hand_socket == null:
		return
	var target_id: String = GameManager.equipped_weapon_id
	if target_id == _equipped_sword_id and _sword_node != null and is_instance_valid(_sword_node):
		_sword_node.visible = false
		return
	_equipped_sword_id = target_id
	if _sword_node != null and is_instance_valid(_sword_node):
		_sword_node.queue_free()
		_sword_node = null

	var w: Dictionary = GameManager.get_equipped_weapon()
	var model_path: String = str(w.get("model", "res://assets/models/weapons/sword_iron.glb"))
	var used_fallback: bool = false
	if not ResourceLoader.exists(model_path):
		model_path = str(w.get("fallback_model", "res://assets/models/weapons/sword_iron.glb"))
		used_fallback = true
	if ResourceLoader.exists(model_path):
		var sc: PackedScene = load(model_path) as PackedScene
		if sc != null:
			_sword_node = sc.instantiate() as Node3D
			_hand_socket.add_child(_sword_node)
			if used_fallback and target_id != "iron_sword":
				_tint_sword_meshes(_sword_node, w.get("accent", Color.WHITE) as Color)
			# New sculpted knight already carries its integrated broadsword cleanly in Hand.R
			_sword_node.visible = false
	_meshes.clear()
	_collect_meshes(visual_root)


func _tint_sword_meshes(node: Node, accent: Color) -> void:
	for ch: Node in node.get_children():
		if ch is MeshInstance3D:
			var mi: MeshInstance3D = ch as MeshInstance3D
			var mat: StandardMaterial3D = StandardMaterial3D.new()
			mat.albedo_color = accent.darkened(0.22)
			mat.emission_enabled = true
			mat.emission = accent
			mat.emission_energy_multiplier = 0.45
			mi.material_override = mat
		_tint_sword_meshes(ch, accent)


func _trigger_ember_blast() -> void:
	var center: Vector3 = global_position + _facing_dir * 1.9
	var dmg: float = GameManager.attack_damage * 0.85
	var burn_dps: float = maxf(8.0, GameManager.attack_damage * 0.24)
	VFX.spawn_slam_impact(center, Color(1.0, 0.42, 0.14, 0.92), 2.8)
	VFX.spawn_burst(center + Vector3(0.0, 0.6, 0.0), Color(1.0, 0.55, 0.16, 1.0), 12, 2.2, 0.12)
	GameManager.request_camera_shake(0.18, 0.12)
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not (node is Node3D):
			continue
		var en: Node3D = node as Node3D
		var diff: Vector3 = en.global_position - center
		diff.y = 0.0
		if diff.length() <= 2.9:
			if en.has_method("take_damage"):
				var push: Vector3 = diff.normalized() if diff.length() > 0.01 else _facing_dir
				en.call("take_damage", dmg, push * 7.5)
				VFX.spawn_floating_text(en.global_position, "%d" % int(roundf(dmg)), Color(1.0, 0.50, 0.18, 1.0), false)
			if en.has_method("apply_burn"):
				en.call("apply_burn", burn_dps, 2.5)


func _trigger_frost_wave() -> void:
	var radius: float = 3.4
	var dmg: float = maxf(8.0, GameManager.attack_damage * 0.35)
	GameManager.play_sfx("shield_break", 0.12)
	VFX.spawn_ring(global_position, Color(0.36, 0.92, 1.0, 0.90), radius, 0.30)
	VFX.spawn_burst(global_position + Vector3(0.0, 0.4, 0.0), Color(0.55, 0.95, 1.0, 1.0), 12, 2.4, 0.11)
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not (node is Node3D):
			continue
		var en: Node3D = node as Node3D
		var diff: Vector3 = en.global_position - global_position
		diff.y = 0.0
		if diff.length() <= radius:
			if en.has_method("apply_chill"):
				en.call("apply_chill", 0.45, 3.2)
			if en.has_method("take_damage"):
				en.call("take_damage", dmg, Vector3.ZERO)


func _throw_fire_bomb() -> void:
	var parent_n: Node = get_parent()
	if parent_n == null:
		return
	_combat_aim_timer = 0.35
	if _use_mouse_aim:
		var md: Vector3 = _get_mouse_aim_direction()
		if md.length_squared() > 0.001:
			_facing_dir = md
			visual_root.rotation.y = atan2(-_facing_dir.x, -_facing_dir.z)
	play_interact_anim()
	GameManager.play_sfx("swing_heavy", 0.08)
	var target_pos: Vector3 = global_position + _facing_dir * 3.1
	target_pos.y = 0.25

	var orb: MeshInstance3D = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = 0.24
	sph.height = 0.48
	orb.mesh = sph
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.42, 0.12, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.32, 0.08, 1.0)
	mat.emission_energy_multiplier = 2.6
	orb.material_override = mat
	parent_n.add_child(orb)
	orb.global_position = global_position + Vector3(0.0, 1.15, 0.0) + _facing_dir * 0.6

	var start_p: Vector3 = orb.global_position
	var mid_p: Vector3 = (start_p + target_pos) * 0.5 + Vector3(0.0, 1.35, 0.0)
	var tw: Tween = orb.create_tween()
	tw.tween_property(orb, "global_position", mid_p, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(orb, "global_position", target_pos, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if is_instance_valid(orb):
			orb.queue_free()
		_detonate_fire_bomb(target_pos)
	)


func _detonate_fire_bomb(impact_pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var radius: float = 3.6
	var dmg: float = maxf(48.0, roundf(GameManager.attack_damage * 1.95))
	var burn_dps: float = maxf(11.0, GameManager.attack_damage * 0.32)
	GameManager.play_sfx_at("heavy_slam", impact_pos, 0.06)
	GameManager.request_camera_shake(0.32, 0.24)
	VFX.spawn_slam_impact(impact_pos, Color(1.0, 0.38, 0.12, 0.95), radius)
	VFX.spawn_burst(impact_pos + Vector3(0.0, 0.5, 0.0), Color(1.0, 0.56, 0.14, 1.0), 18, 2.8, 0.15)
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not (node is Node3D):
			continue
		var en: Node3D = node as Node3D
		var diff: Vector3 = en.global_position - impact_pos
		diff.y = 0.0
		if diff.length() <= radius:
			var push: Vector3 = diff.normalized() if diff.length() > 0.01 else _facing_dir
			if en.has_method("take_damage"):
				en.call("take_damage", dmg, push * 11.0)
				VFX.spawn_floating_text(en.global_position, "¡BOOM %d!" % int(roundf(dmg)), Color(1.0, 0.48, 0.18, 1.0), true)
			if en.has_method("apply_burn"):
				en.call("apply_burn", burn_dps, 3.0)
	for node: Node in get_tree().get_nodes_in_group("destructibles"):
		if node is Node3D and (node as Node3D).global_position.distance_to(impact_pos) <= radius and node.has_method("take_damage"):
			node.call("take_damage", dmg, Vector3.ZERO)


func _fire_storm_arc() -> void:
	var parent_n: Node = get_parent()
	if parent_n == null:
		return
	var proj: Projectile = PROJECTILE_SCENE.instantiate() as Projectile
	parent_n.add_child(proj)
	proj.global_position = global_position + Vector3(0.0, 0.95, 0.0) + _facing_dir * 1.15
	proj.configure(_facing_dir, 14.5, GameManager.attack_damage * 0.90, "storm_arc", true)
	GameManager.play_sfx_at("storm_wave", global_position, 0.08)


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
