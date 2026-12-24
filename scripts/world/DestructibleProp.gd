class_name DestructibleProp
extends StaticBody3D

const BARREL_GLB: PackedScene = preload("res://assets/models/props/prop_barrel.glb")
const URN_GLB: PackedScene = preload("res://assets/models/props/prop_urn.glb")
const DROP_PICKUP_SCENE: PackedScene = preload("res://scenes/props/DropPickup.tscn")

@export var variant: String = "barrel"  # "barrel" or "urn"

@onready var visual_root: Node3D = $VisualRoot

var _broken: bool = false


func _ready() -> void:
	add_to_group("destructibles")
	_apply_variant(variant)


func configure(p_variant: String) -> void:
	variant = p_variant
	if is_inside_tree():
		_apply_variant(variant)


func _apply_variant(p_variant: String) -> void:
	for c: Node in visual_root.get_children():
		c.queue_free()
	var sc: PackedScene = URN_GLB if p_variant == "urn" else BARREL_GLB
	var inst: Node3D = sc.instantiate() as Node3D
	visual_root.add_child(inst)


func take_damage(_amount: float, _knockback: Vector3 = Vector3.ZERO) -> void:
	if _broken:
		return
	_broken = true
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)

	var col: Color = Color(0.55, 0.50, 0.44, 1.0) if variant == "urn" else Color(0.54, 0.36, 0.20, 1.0)
	GameManager.play_sfx_at("urn_break" if variant == "urn" else "barrel_break", global_position, 0.14)
	VFX.spawn_burst(global_position + Vector3(0.0, 0.5, 0.0), col, 12, 2.0, 0.12)
	VFX.spawn_dust(global_position, col, 4)

	var parent_n: Node = get_parent()
	if parent_n != null:
		var roll: float = randf()
		if roll < 0.55:
			var d_g: DropPickup = DROP_PICKUP_SCENE.instantiate() as DropPickup
			parent_n.add_child(d_g)
			d_g.global_position = global_position + Vector3(0.0, 0.25, 0.0)
			d_g.configure("gold", "", randi_range(6, 14) + GameManager.current_room_depth)
		elif roll < 0.78:
			var d_l: DropPickup = DROP_PICKUP_SCENE.instantiate() as DropPickup
			parent_n.add_child(d_l)
			d_l.global_position = global_position + Vector3(0.0, 0.25, 0.0)
			d_l.configure("loot", "skeleton_skull" if randf() < 0.6 else "archer_arrowhead", 1)
		elif roll < 0.88 and GameManager.flask_charges < GameManager.MAX_FLASKS:
			var d_f: DropPickup = DROP_PICKUP_SCENE.instantiate() as DropPickup
			parent_n.add_child(d_f)
			d_f.global_position = global_position + Vector3(0.0, 0.25, 0.0)
			d_f.configure("flask", "", 1)

	queue_free()
