extends OmniLight3D

@export var base_energy: float = 2.6
@export var flicker_amount: float = 0.45
@export var flicker_speed: float = 7.5

var _time_offset: float = 0.0
var _flame_node: Node3D = null
var _base_flame_scale: Vector3 = Vector3.ONE
var _ember_timer: float = 0.8


func _ready() -> void:
	_time_offset = randf_range(0.0, 100.0)
	_ember_timer = randf_range(0.5, 1.8)
	var parent_node: Node = get_parent()
	if parent_node != null:
		_flame_node = parent_node.get_node_or_null("Flame") as Node3D
		if _flame_node != null:
			_base_flame_scale = _flame_node.scale


func _process(delta: float) -> void:
	var t: float = Time.get_ticks_msec() * 0.001 * flicker_speed + _time_offset
	var wave: float = sin(t) * 0.6 + sin(t * 2.37) * 0.4
	light_energy = base_energy + wave * flicker_amount

	if _flame_node != null and is_instance_valid(_flame_node):
		var sx: float = 1.0 + sin(t * 1.4) * 0.14
		var sy: float = 1.0 + wave * 0.24
		_flame_node.scale = Vector3(_base_flame_scale.x * sx, _base_flame_scale.y * sy, _base_flame_scale.z * sx)
		_flame_node.rotation.z = sin(t * 1.9) * 0.12

	_ember_timer -= delta
	if _ember_timer <= 0.0:
		_ember_timer = randf_range(1.1, 2.4)
		VFX.spawn_rising_motes(global_position - Vector3(0.0, 0.35, 0.0), light_color.lightened(0.15), 1, 1.1)
