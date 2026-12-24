extends Node3D

const ROOM_SCENES: Array[PackedScene] = [
	preload("res://scenes/rooms/Room.tscn"),
	preload("res://scenes/rooms/RoomPillars.tscn"),
	preload("res://scenes/rooms/RoomCross.tscn")
]
const SAFE_ROOM_SCENE: PackedScene = preload("res://scenes/rooms/SafeRoom.tscn")

const CAMERA_FOLLOW_SPEED: float = 6.5

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var dir_light: DirectionalLight3D = $DirectionalLight3D
@onready var room_container: Node3D = $RoomContainer
@onready var player: Player = $Player
@onready var camera_rig: Node3D = $CameraRig
@onready var camera_3d: Camera3D = $CameraRig/Camera3D

var _current_room: Room = null
var _last_room_index: int = -1
var _base_camera_local_pos: Vector3 = Vector3.ZERO
var _shake_intensity: float = 0.0
var _shake_timer: float = 0.0
var _shake_total: float = 0.1
var _hitstop_active: bool = false
var _base_fov: float = 38.0
var _fov_kick: float = 0.0
var _look_ahead: Vector3 = Vector3.ZERO
var _punch_offset: Vector3 = Vector3.ZERO
var _cam_base_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	_base_camera_local_pos = camera_3d.position * 0.90
	_base_fov = camera_3d.fov

	GameManager.next_room_requested.connect(_load_next_room)
	GameManager.run_restarted.connect(_on_run_restarted)
	GameManager.camera_shake_requested.connect(_on_camera_shake)
	GameManager.camera_punch_requested.connect(_on_camera_punch)
	GameManager.hitstop_requested.connect(_on_hitstop)

	_start_new_run()


func _process(delta: float) -> void:
	var dash_fov: float = 0.0
	if is_instance_valid(player):
		var target_ahead: Vector3 = player.get_camera_look_offset() * 1.15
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
	camera_3d.fov = _base_fov - _fov_kick

	if _shake_timer > 0.0:
		_shake_timer -= delta
		# Shake decays smoothly instead of cutting off, and resets so small hits never inherit a boss-sized shake
		var amp: float = _shake_intensity * clampf(_shake_timer / maxf(_shake_total, 0.05), 0.0, 1.0)
		camera_3d.position = _base_camera_local_pos + Vector3(
			randf_range(-amp, amp),
			randf_range(-amp, amp),
			0.0
		)
		if _shake_timer <= 0.0:
			_shake_intensity = 0.0
	else:
		camera_3d.position = _base_camera_local_pos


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
