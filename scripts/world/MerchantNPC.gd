class_name MerchantNPC
extends Node3D

@onready var npc_model: Node3D = $MerchantModel
@onready var interact_area: Area3D = $InteractArea
@onready var prompt_label: Label3D = $PromptLabel
@onready var stall_light: OmniLight3D = $StallLight

var _anim_player: AnimationPlayer = null
var _player_in_range: bool = false
var _player_ref: Node3D = null
var _time: float = 0.0


func _ready() -> void:
	prompt_label.visible = false
	_anim_player = npc_model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim_player != null:
		if _anim_player.has_animation("Idle"):
			_anim_player.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
			_anim_player.play("Idle", 0.0, 1.0)
		for one: String in ["Wave", "Trade"]:
			if _anim_player.has_animation(one):
				_anim_player.get_animation(one).loop_mode = Animation.LOOP_NONE
		_anim_player.animation_finished.connect(_on_anim_finished)
	interact_area.body_entered.connect(_on_body_entered)
	interact_area.body_exited.connect(_on_body_exited)


func _process(delta: float) -> void:
	_time += delta
	if stall_light != null:
		stall_light.light_energy = 1.85 + sin(_time * 4.5) * 0.25
	if prompt_label.visible:
		prompt_label.position.y = 2.15 + sin(_time * 4.0) * 0.06
	if _player_in_range and _player_ref != null and is_instance_valid(_player_ref):
		var to_p: Vector3 = _player_ref.global_position - npc_model.global_position
		to_p.y = 0.0
		if to_p.length_squared() > 0.01:
			# npc_merchant_anim.glb faces +Z in glTF
			var yaw: float = atan2(to_p.x, to_p.z)
			npc_model.rotation.y = lerp_angle(npc_model.rotation.y, yaw, clampf(delta * 5.0, 0.0, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range or GameManager.is_game_over or GameManager.is_choosing_upgrade or GameManager.is_choosing_shrine or GameManager.is_in_shop:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if _anim_player != null and _anim_player.has_animation("Trade"):
			_anim_player.play("Trade", 0.08, 1.1)
		GameManager.play_sfx("coin_pickup", 0.05)
		GameManager.request_shop_open()


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = true
		_player_ref = body
		prompt_label.visible = true
		if _anim_player != null and _anim_player.has_animation("Wave"):
			_anim_player.play("Wave", 0.10, 1.1)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_range = false
		prompt_label.visible = false


func _on_anim_finished(anim_name: StringName) -> void:
	if str(anim_name) != "Idle" and _anim_player != null and _anim_player.has_animation("Idle"):
		_anim_player.play("Idle", 0.18, 1.0)
