extends Node3D

const ROOM_SCENES: Array[PackedScene] = [
	preload("res://scenes/rooms/Room.tscn"),
	preload("res://scenes/rooms/RoomPillars.tscn"),
	preload("res://scenes/rooms/RoomCross.tscn")
]
const SAFE_ROOM_SCENE: PackedScene = preload("res://scenes/rooms/SafeRoom.tscn")

const CAMERA_FOLLOW_SPEED: float = 6.5
const BASE_CAMERA_YAW_DEG: float = 45.0
const MIN_CAMERA_ZOOM: float = 0.72
const MAX_CAMERA_ZOOM: float = 1.35
const CAMERA_ZOOM_STEP: float = 0.09
const CAMERA_PRESETS: Array[Dictionary] = [
	{"name": "Isométrica", "pitch_deg": 45.0, "dist": 17.10, "fov": 38.0, "ahead": 1.15},
	{"name": "Cenital", "pitch_deg": 70.0, "dist": 19.80, "fov": 42.0, "ahead": 0.85},
	{"name": "Cercana", "pitch_deg": 33.5, "dist": 12.40, "fov": 46.0, "ahead": 1.35},
]

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var dir_light: DirectionalLight3D = $DirectionalLight3D
@onready var room_container: Node3D = $RoomContainer
@onready var player: Player = $Player
@onready var camera_rig: Node3D = $CameraRig
@onready var camera_3d: Camera3D = $CameraRig/Camera3D

var _current_room: Room = null
var _last_room_index: int = -1
var _shake_intensity: float = 0.0
var _shake_timer: float = 0.0
var _shake_total: float = 0.1
var _hitstop_active: bool = false
var _fov_kick: float = 0.0
var _look_ahead: Vector3 = Vector3.ZERO
var _punch_offset: Vector3 = Vector3.ZERO
var _cam_base_pos: Vector3 = Vector3.ZERO

var _view_idx: int = 0
var _yaw_step: int = 0
var _zoom_factor: float = 1.0
var _cur_pitch_deg: float = 45.0
var _cur_yaw_deg: float = 45.0
var _cur_dist: float = 17.10
var _cur_fov: float = 38.0
var _cur_ahead: float = 1.15
var _smoothed_clear_dist: float = 17.10


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	_view_idx = clampi(GameManager.camera_view_index, 0, CAMERA_PRESETS.size() - 1)
	_yaw_step = GameManager.camera_yaw_step
	_zoom_factor = clampf(GameManager.camera_zoom_factor, MIN_CAMERA_ZOOM, MAX_CAMERA_ZOOM)
	var init_p: Dictionary = CAMERA_PRESETS[_view_idx]
	_cur_pitch_deg = float(init_p["pitch_deg"])
	_cur_yaw_deg = BASE_CAMERA_YAW_DEG + float(_yaw_step) * 90.0
	_cur_dist = float(init_p["dist"])
	_cur_fov = float(init_p["fov"])
	_cur_ahead = float(init_p["ahead"])
	_smoothed_clear_dist = _cur_dist * _zoom_factor

	GameManager.next_room_requested.connect(_load_next_room)
	GameManager.run_restarted.connect(_on_run_restarted)
	GameManager.camera_shake_requested.connect(_on_camera_shake)
	GameManager.camera_punch_requested.connect(_on_camera_punch)
	GameManager.hitstop_requested.connect(_on_hitstop)
	GameManager.camera_cycle_requested.connect(_cycle_camera_view)
	GameManager.camera_rotate_requested.connect(_rotate_camera_step)
	GameManager.camera_zoom_requested.connect(_adjust_camera_zoom)

	_start_new_run()
	_emit_camera_view_state()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or GameManager.is_game_over or GameManager.is_in_shop or GameManager.is_choosing_upgrade or GameManager.is_choosing_shrine:
		return
	if event.is_action_pressed("camera_view_next", false, true):
		_cycle_camera_view()
	elif event.is_action_pressed("camera_rotate_left", false, true):
		_rotate_camera_step(-1)
	elif event.is_action_pressed("camera_rotate_right", false, true):
		_rotate_camera_step(1)
	elif event.is_action_pressed("control_mode_next", false, true):
		GameManager.cycle_control_mode(true)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_adjust_camera_zoom(-CAMERA_ZOOM_STEP)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_adjust_camera_zoom(CAMERA_ZOOM_STEP)


func _process(delta: float) -> void:
	var preset: Dictionary = CAMERA_PRESETS[_view_idx]
	var target_pitch: float = float(preset["pitch_deg"])
	var target_yaw: float = BASE_CAMERA_YAW_DEG + float(_yaw_step) * 90.0
	var target_dist: float = float(preset["dist"])
	var target_fov: float = float(preset["fov"])
	var target_ahead_mult: float = float(preset["ahead"])

	var blend_w: float = clampf(delta * 9.0, 0.0, 1.0)
	_cur_pitch_deg = lerpf(_cur_pitch_deg, target_pitch, blend_w)
	_cur_yaw_deg = lerpf(_cur_yaw_deg, target_yaw, clampf(delta * 10.5, 0.0, 1.0))
	_cur_dist = lerpf(_cur_dist, target_dist * _zoom_factor, blend_w)
	_cur_fov = lerpf(_cur_fov, target_fov, blend_w)
	_cur_ahead = lerpf(_cur_ahead, target_ahead_mult, blend_w)

	var dash_fov: float = 0.0
	if is_instance_valid(player):
		var target_ahead: Vector3 = player.get_camera_look_offset() * _cur_ahead
		_look_ahead = _look_ahead.lerp(target_ahead, clampf(delta * 4.6, 0.0, 1.0))
		_cam_base_pos = _cam_base_pos.lerp(
			player.global_position + _look_ahead,
			clampf(delta * CAMERA_FOLLOW_SPEED, 0.0, 1.0)
		)
		camera_rig.global_position = _cam_base_pos + _punch_offset
		if player.is_dashing_now():
			dash_fov = -1.4

	_punch_offset = _punch_offset.lerp(Vector3.ZERO, clampf(delta * 16.0, 0.0, 1.0))
	_fov_kick = move_toward(_fov_kick, dash_fov, delta * 14.0)
	camera_3d.fov = _cur_fov - _fov_kick

	_apply_camera_transform(delta)

	if _shake_timer > 0.0:
		_shake_timer -= delta
		# Shake decays smoothly instead of cutting off, and resets so small hits never inherit a boss-sized shake
		var amp: float = _shake_intensity * clampf(_shake_timer / maxf(_shake_total, 0.05), 0.0, 1.0)
		camera_3d.h_offset = randf_range(-amp, amp)
		camera_3d.v_offset = randf_range(-amp, amp)
		if _shake_timer <= 0.0:
			_shake_intensity = 0.0
	else:
		camera_3d.h_offset = 0.0
		camera_3d.v_offset = 0.0


func _apply_camera_transform(delta: float, snap_clear: bool = false) -> void:
	var pitch_rad: float = deg_to_rad(_cur_pitch_deg)
	var yaw_rad: float = deg_to_rad(_cur_yaw_deg)
	var offset_dir: Vector3 = Vector3(
		sin(yaw_rad) * cos(pitch_rad),
		sin(pitch_rad),
		cos(yaw_rad) * cos(pitch_rad)
	).normalized()

	var desired_dist: float = _cur_dist
	if is_instance_valid(player) and get_world_3d() != null:
		var eye_pos: Vector3 = player.global_position + Vector3(0.0, 1.25, 0.0)
		var desired_world_pos: Vector3 = camera_rig.global_position + offset_dir * desired_dist
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye_pos, desired_world_pos, 1)
		query.hit_from_inside = false
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit["position"] as Vector3
			desired_dist = clampf(eye_pos.distance_to(hit_pos) - 0.35, 5.5, _cur_dist)

	if snap_clear:
		_smoothed_clear_dist = desired_dist
	else:
		var dist_speed: float = 18.0 if desired_dist < _smoothed_clear_dist else 7.5
		_smoothed_clear_dist = lerpf(_smoothed_clear_dist, desired_dist, clampf(delta * dist_speed, 0.0, 1.0))

	camera_3d.position = offset_dir * _smoothed_clear_dist
	camera_3d.look_at(camera_rig.global_position, Vector3.UP)

	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment
		env.fog_depth_begin = maxf(18.0, _smoothed_clear_dist + 4.5)
		env.fog_depth_end = maxf(36.0, _smoothed_clear_dist + 22.0)


func _cycle_camera_view() -> void:
	_view_idx = (_view_idx + 1) % CAMERA_PRESETS.size()
	GameManager.camera_view_index = _view_idx
	_emit_camera_view_state()


func _rotate_camera_step(step_delta: int) -> void:
	_yaw_step += step_delta
	GameManager.camera_yaw_step = _yaw_step
	_emit_camera_view_state()


func _adjust_camera_zoom(delta: float) -> void:
	var next_zoom: float = clampf(_zoom_factor + delta, MIN_CAMERA_ZOOM, MAX_CAMERA_ZOOM)
	if is_equal_approx(next_zoom, _zoom_factor):
		return
	_zoom_factor = next_zoom
	GameManager.camera_zoom_factor = _zoom_factor
	_emit_camera_view_state()


func _emit_camera_view_state() -> void:
	var preset_name: String = str(CAMERA_PRESETS[_view_idx]["name"])
	GameManager.camera_view_changed.emit(_view_idx, preset_name, _yaw_step, _zoom_factor)


func _start_new_run() -> void:
	_last_room_index = -1
	_load_room_index(0, GameManager.current_room_depth)


func _on_run_restarted() -> void:
	_start_new_run()


func _load_next_room() -> void:
	var depth: int = GameManager.current_room_depth
	if GameManager.is_merchant_floor(depth):
		_load_room_scene(SAFE_ROOM_SCENE, -1, depth)
		return
	if GameManager.is_boss_floor(depth):
		# Bosses always fight in the spacious Crypt Arena (index 0)
		_load_room_index(0, depth)
		return

	var candidates: Array[int] = []
	for i: int in range(ROOM_SCENES.size()):
		if i != _last_room_index or ROOM_SCENES.size() == 1:
			candidates.append(i)
	var picked: int = candidates[randi() % candidates.size()]
	_load_room_index(picked, depth)


func _load_room_index(room_index: int, depth: int) -> void:
	_load_room_scene(ROOM_SCENES[room_index], room_index, depth)


func _load_room_scene(scene_res: PackedScene, room_index: int, depth: int) -> void:
	if _current_room != null and is_instance_valid(_current_room):
		_current_room.queue_free()
		_current_room = null

	_apply_biome_atmosphere(depth)
	GameManager.on_room_entered()

	_last_room_index = room_index
	var next_room: Room = scene_res.instantiate() as Room
	room_container.add_child(next_room)
	_current_room = next_room

	var spawn_pos: Vector3 = next_room.get_player_spawn_position()
	player.reset_for_room(spawn_pos)
	_look_ahead = Vector3.ZERO
	_punch_offset = Vector3.ZERO
	_cam_base_pos = spawn_pos
	camera_rig.global_position = spawn_pos
	_apply_camera_transform(0.0, true)
	VFX.spawn_ring(spawn_pos, Color(0.75, 0.85, 1.0, 0.55), 1.6, 0.35)
	VFX.spawn_dust(spawn_pos, Color(0.55, 0.52, 0.48, 0.5), 4)

	next_room.start_room(depth, player)


func _apply_biome_atmosphere(depth: int) -> void:
	var biome: Dictionary = GameManager.get_biome_data(depth)
	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment
		env.fog_light_color = biome["fog_color"] as Color
		env.background_color = (biome["fog_color"] as Color).darkened(0.25)
		env.ambient_light_color = biome["ambient_color"] as Color
	if dir_light != null:
		dir_light.light_color = biome["dir_color"] as Color


func _on_camera_shake(intensity: float, duration: float) -> void:
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_timer = maxf(_shake_timer, duration)
	_shake_total = maxf(_shake_timer, 0.05)
	_fov_kick = maxf(_fov_kick, clampf(intensity * 7.5, 0.0, 3.6))


func _on_camera_punch(dir: Vector3, intensity: float) -> void:
	var flat_dir: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if flat_dir.length_squared() > 0.001:
		flat_dir = flat_dir.normalized()
		_punch_offset = (_punch_offset + flat_dir * intensity).limit_length(0.42)


func _on_hitstop(duration: float) -> void:
	if _hitstop_active or get_tree().paused:
		return
	_hitstop_active = true
	Engine.time_scale = 0.08
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
	_hitstop_active = false
