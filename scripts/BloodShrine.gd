class_name BloodShrine
extends Node3D

@onready var glow_light: OmniLight3D = $GlowLight
@onready var interact_area: Area3D = $InteractArea
@onready var prompt_label: Label3D = $PromptLabel

var _player_in_range: bool = false
var _is_used: bool = false
var _base_energy: float = 2.0
var _pulse_time: float = 0.0
var _droplet_timer: float = 0.4


func _ready() -> void:
	prompt_label.visible = false
	_base_energy = glow_light.light_energy
	interact_area.body_entered.connect(_on_body_entered)
	interact_area.body_exited.connect(_on_body_exited)


func _process(delta: float) -> void:
	if _is_used:
		return
	_pulse_time += delta
	glow_light.light_energy = _base_energy + sin(_pulse_time * 3.2) * 0.45
	if prompt_label.visible:
		prompt_label.position.y = 2.1 + sin(_pulse_time * 4.5) * 0.07

	_droplet_timer -= delta
	if _droplet_timer <= 0.0:
		_droplet_timer = 0.48
		VFX.spawn_rising_motes(global_position + Vector3(0.0, 0.5, 0.0), Color(0.95, 0.12, 0.16, 0.9), 2, 1.6)


func _unhandled_input(event: InputEvent) -> void:
	if _is_used or not _player_in_range or GameManager.is_game_over or GameManager.is_choosing_upgrade or GameManager.is_choosing_shrine:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_activate_shrine()


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and not _is_used:
		_player_in_range = true
		prompt_label.visible = true


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = false
		prompt_label.visible = false


func _activate_shrine() -> void:
	_is_used = true
	_player_in_range = false
	prompt_label.visible = false

	GameManager.play_sfx("magic_cast", 0.06)
	VFX.spawn_ring(global_position, Color(0.95, 0.10, 0.16, 0.9), 2.6, 0.45)
	VFX.spawn_burst(global_position + Vector3(0.0, 0.6, 0.0), Color(0.95, 0.14, 0.18, 1.0), 10, 1.5, 0.10)
	VFX.spawn_rising_motes(global_position + Vector3(0.0, 0.5, 0.0), Color(1.0, 0.20, 0.24, 1.0), 14, 2.6)

	var tw: Tween = create_tween()
	tw.tween_property(glow_light, "light_energy", 0.35, 0.5)
	GameManager.request_shrine_selection()
