class_name Chest
extends Node3D

@export var is_epic: bool = false

@onready var visual_root: Node3D = $VisualRoot
@onready var glow_light: OmniLight3D = $GlowLight
@onready var interact_area: Area3D = $InteractArea
@onready var prompt_label: Label3D = $PromptLabel

var _lid_node: Node3D = null
var _player_in_range: bool = false
var _is_opened: bool = false
var _base_light_energy: float = 1.6
var _idle_time: float = 0.0
var _mote_timer: float = 0.4


func _ready() -> void:
	_lid_node = visual_root.find_child("ChestLid", true, false) as Node3D
	prompt_label.visible = false
	interact_area.body_entered.connect(_on_body_entered)
	interact_area.body_exited.connect(_on_body_exited)

	_base_light_energy = glow_light.light_energy
	scale = Vector3(0.05, 0.05, 0.05)
	glow_light.light_energy = 0.0
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(glow_light, "light_energy", _base_light_energy, 0.4)

	var spawn_col: Color = Color(1.0, 0.78, 0.24, 0.85) if is_epic else Color(0.95, 0.72, 0.32, 0.75)
	VFX.spawn_ring(global_position, spawn_col, 2.2 if is_epic else 1.5, 0.36)
	VFX.spawn_rising_motes(global_position, spawn_col, 10 if is_epic else 6, 1.8)


func _process(delta: float) -> void:
	if _is_opened:
		return
	_idle_time += delta
	# Inviting magical pulse & subtle hover shimmer while unopened
	glow_light.light_energy = _base_light_energy + sin(_idle_time * 3.8) * 0.35
	visual_root.position.y = sin(_idle_time * 2.6) * 0.03
	if prompt_label.visible:
		prompt_label.position.y = 1.55 + sin(_idle_time * 4.5) * 0.07

	_mote_timer -= delta
	if _mote_timer <= 0.0:
		_mote_timer = 0.55 if is_epic else 0.85
		var col: Color = Color(1.0, 0.82, 0.25, 0.9) if is_epic else Color(0.95, 0.74, 0.36, 0.85)
		VFX.spawn_rising_motes(global_position, col, 2 if is_epic else 1, 1.4)


func _unhandled_input(event: InputEvent) -> void:
	if _is_opened or not _player_in_range or GameManager.is_game_over or GameManager.is_choosing_upgrade or GameManager.is_choosing_shrine:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_open_chest()


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and not _is_opened:
		_player_in_range = true
		prompt_label.visible = true


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = false
		prompt_label.visible = false


func _open_chest() -> void:
	_is_opened = true
	_player_in_range = false
	prompt_label.visible = false
	visual_root.position.y = 0.0

	GameManager.play_sfx("chest_epic_open" if is_epic else "chest_open", 0.04)

	var fx_col: Color = Color(1.0, 0.78, 0.22, 1.0) if is_epic else Color(0.96, 0.76, 0.36, 1.0)
	VFX.spawn_ring(global_position, fx_col, 3.0 if is_epic else 2.0, 0.42)
	VFX.spawn_rising_motes(global_position, fx_col, 18 if is_epic else 10, 2.8 if is_epic else 2.0)
	VFX.spawn_burst(global_position, Color(1.0, 0.32, 0.24, 1.0) if is_epic else fx_col, 10 if is_epic else 6, 1.6, 0.11)
	if is_epic:
		GameManager.request_camera_shake(0.16, 0.18)

	var tw: Tween = create_tween()
	tw.set_parallel(true)
	if _lid_node != null:
		tw.tween_property(_lid_node, "rotation_degrees:x", 105.0, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(glow_light, "light_energy", 4.2 if is_epic else 3.4, 0.2)
	tw.chain().tween_property(glow_light, "light_energy", 0.35, 0.4)

	var timer: SceneTreeTimer = get_tree().create_timer(0.28, false)
	timer.timeout.connect(func() -> void: GameManager.request_upgrade_selection(is_epic))
