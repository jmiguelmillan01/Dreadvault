class_name BloodShrine
extends Node3D

@onready var glow_light: OmniLight3D = $GlowLight
@onready var interact_area: Area3D = $InteractArea
@onready var prompt_label: Label3D = $PromptLabel

var _anim_player: AnimationPlayer = null
var _player_in_range: bool = false
var _is_used: bool = false
var _base_energy: float = 2.0
var _pulse_time: float = 0.0
var _droplet_timer: float = 0.4
var _ritual_ring: MeshInstance3D = null
var _ring_mat: StandardMaterial3D = null


func _ready() -> void:
	_anim_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim_player != null:
		if _anim_player.has_animation("Idle"):
			_anim_player.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
			_anim_player.play("Idle", 0.0, 1.0)
		if _anim_player.has_animation("Activate"):
			_anim_player.get_animation("Activate").loop_mode = Animation.LOOP_NONE
	prompt_label.visible = false
	_base_energy = glow_light.light_energy
	interact_area.body_entered.connect(_on_body_entered)
	interact_area.body_exited.connect(_on_body_exited)
	_build_ritual_ring()


func _process(delta: float) -> void:
	if _is_used:
		return
	_pulse_time += delta
	glow_light.light_energy = _base_energy + sin(_pulse_time * 3.2) * 0.45
	if _ritual_ring != null and _ring_mat != null:
		_ritual_ring.rotation.y += delta * 1.1
		_ring_mat.albedo_color.a = 0.36 + sin(_pulse_time * 3.0) * 0.14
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

	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Player:
		(players[0] as Player).play_interact_anim()

	GameManager.play_sfx_at("shrine_pact", global_position, 0.06)
	VFX.spawn_ring(global_position, Color(0.95, 0.10, 0.16, 0.9), 2.6, 0.45)
	VFX.spawn_burst(global_position + Vector3(0.0, 0.6, 0.0), Color(0.95, 0.14, 0.18, 1.0), 10, 1.5, 0.10)
	VFX.spawn_rising_motes(global_position + Vector3(0.0, 0.5, 0.0), Color(1.0, 0.20, 0.24, 1.0), 14, 2.6)

	if _anim_player != null and _anim_player.has_animation("Activate"):
		_anim_player.play("Activate", 0.06, 1.0)
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(glow_light, "light_energy", 0.35, 0.5)
	if _ring_mat != null:
		tw.tween_property(_ring_mat, "albedo_color:a", 0.0, 0.45)
	GameManager.request_shrine_selection()


func _build_ritual_ring() -> void:
	_ritual_ring = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 1.02
	torus.outer_radius = 1.12
	torus.rings = 24
	torus.ring_segments = 4
	_ritual_ring.mesh = torus
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ring_mat.albedo_color = Color(0.95, 0.14, 0.18, 0.42)
	_ritual_ring.material_override = _ring_mat
	_ritual_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ritual_ring.position = Vector3(0.0, 0.07, 0.0)
	_ritual_ring.scale = Vector3(1.0, 0.4, 1.0)
	add_child(_ritual_ring)
