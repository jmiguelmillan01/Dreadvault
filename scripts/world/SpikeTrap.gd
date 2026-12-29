class_name SpikeTrap
extends Node3D

@export var trap_damage: float = 12.0
@export var damage_interval: float = 0.9

@onready var damage_area: Area3D = $DamageArea
@onready var trap_model: Node3D = $SpikeTrapModel

var _cooldown: float = 0.0
var _base_model_y: float = -0.18


func _ready() -> void:
	if trap_model != null:
		_base_model_y = trap_model.position.y


func _physics_process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(_cooldown - delta, 0.0)
		return
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Node3D and trap_model != null:
		var dist: float = (players[0] as Node3D).global_position.distance_to(global_position)
		if dist < 2.6:
			trap_model.position.y = _base_model_y + 0.04 + sin(Time.get_ticks_msec() * 0.045) * 0.015
		else:
			trap_model.position.y = lerpf(trap_model.position.y, _base_model_y, clampf(delta * 10.0, 0.0, 1.0))
	for body: Node3D in damage_area.get_overlapping_bodies():
		if body is Player:
			var player: Player = body as Player
			if not player.is_invulnerable():
				var push: Vector3 = player.global_position - global_position
				push.y = 0.0
				if push.length_squared() < 0.001:
					push = Vector3.BACK
				_snap_spikes()
				var scaled_dmg: float = trap_damage * (1.0 + float(maxi(GameManager.current_room_depth - 1, 0)) * 0.04)
				player.take_damage(scaled_dmg, push.normalized())
				_cooldown = damage_interval
				break


func _snap_spikes() -> void:
	GameManager.play_sfx_at("trap_snap", global_position, 0.12)
	VFX.spawn_burst(global_position, Color(0.95, 0.80, 0.50, 1.0), 6, 1.1, 0.08)
	if trap_model == null:
		return
	var tw: Tween = create_tween()
	tw.tween_property(trap_model, "position:y", _base_model_y + 0.22, 0.05).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.14)
	tw.tween_property(trap_model, "position:y", _base_model_y, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
