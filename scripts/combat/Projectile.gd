class_name Projectile
extends Area3D

@onready var mesh_instance: MeshInstance3D = $MeshInstance3D
@onready var light_3d: OmniLight3D = $OmniLight3D

var _direction: Vector3 = Vector3.FORWARD
var _speed: float = 11.0
var _damage: float = 12.0
var _lifetime: float = 3.2
var _style: String = "arrow"
var _from_player: bool = false
var _pierce_hits: Array[Node] = []
var _trail_color: Color = Color(0.42, 0.95, 0.52, 1.0)
var _trail_timer: float = 0.0
var _spin_time: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func configure(dir: Vector3, speed: float, damage: float, style: String = "arrow", from_player: bool = false) -> void:
	_direction = Vector3(dir.x, 0.0, dir.z).normalized()
	_speed = speed
	_damage = damage
	_style = style
	_from_player = from_player
	collision_mask = 5 if from_player else 3
	rotation.y = atan2(-_direction.x, -_direction.z)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	var sphere_styles: Dictionary = {
		"spectral_orb": {"r": 0.24, "c": Color(0.32, 0.98, 0.48, 1.0), "e": 2.8, "le": 1.8},
		"poison_glob":  {"r": 0.24, "c": Color(0.34, 0.96, 0.28, 1.0), "e": 2.8, "le": 1.8},
		"warden_flame": {"r": 0.28, "c": Color(1.0, 0.52, 0.12, 1.0), "e": 3.2, "le": 2.2},
		"ash_orb":      {"r": 0.22, "c": Color(1.0, 0.46, 0.10, 1.0), "e": 3.0, "le": 1.9},
		"blood_bolt":   {"r": 0.23, "c": Color(0.96, 0.14, 0.22, 1.0), "e": 3.0, "le": 2.0},
		"void_bolt":    {"r": 0.25, "c": Color(0.72, 0.34, 1.0, 1.0),  "e": 3.1, "le": 2.1},
		"dread_crimson":{"r": 0.30, "c": Color(0.95, 0.10, 0.14, 1.0), "e": 3.4, "le": 2.4},
	}
	if style == "storm_arc":
		var arc_box: BoxMesh = BoxMesh.new()
		arc_box.size = Vector3(1.55, 0.14, 0.34)
		mesh_instance.mesh = arc_box
		_lifetime = 0.72
		_trail_color = Color(0.72, 0.34, 1.0, 0.95)
		mat.albedo_color = Color(0.76, 0.38, 1.0, 1.0)
		mat.emission_enabled = true
		mat.emission = Color(0.68, 0.24, 1.0, 1.0)
		mat.emission_energy_multiplier = 3.0
		light_3d.light_color = Color(0.72, 0.34, 1.0, 1.0)
		light_3d.light_energy = 2.0
	elif style == "arrow":
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.08, 0.08, 0.75)
		mesh_instance.mesh = box
		_trail_color = Color(0.48, 0.96, 0.56, 0.9)
		mat.albedo_color = Color(0.75, 0.56, 0.34, 1.0)
		mat.emission_enabled = true
		mat.emission = Color(0.42, 0.95, 0.52, 1.0)
		mat.emission_energy_multiplier = 0.8
		light_3d.light_color = Color(0.42, 0.95, 0.52, 1.0)
		light_3d.light_energy = 0.7
	else:
		var spec: Dictionary = sphere_styles.get(style, sphere_styles["dread_crimson"]) as Dictionary
		var r: float = float(spec["r"])
		var col: Color = spec["c"] as Color
		var sph: SphereMesh = SphereMesh.new()
		sph.radius = r
		sph.height = r * 2.0
		mesh_instance.mesh = sph
		_trail_color = Color(col.r, col.g, col.b, 0.95)
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = float(spec["e"])
		light_3d.light_color = col
		light_3d.light_energy = float(spec["le"])

	mesh_instance.material_override = mat


func _physics_process(delta: float) -> void:
	global_position += _direction * _speed * delta
	_spin_time += delta
	_lifetime -= delta

	# Spin & pulse energy orbs; spin arrow lightly around forward axis
	if _style == "arrow":
		mesh_instance.rotation.z += delta * 10.0
	elif _style == "storm_arc":
		var pulse_s: float = 1.0 + sin(_spin_time * 22.0) * 0.10
		mesh_instance.scale = Vector3(pulse_s, 1.0, pulse_s)
	else:
		mesh_instance.rotation.x += delta * 5.5
		mesh_instance.rotation.y += delta * 8.5
		var pulse: float = 1.0 + sin(_spin_time * 18.0) * 0.12
		mesh_instance.scale = Vector3(pulse, pulse, pulse)

	# Trailing spark particle
	_trail_timer -= delta
	if _trail_timer <= 0.0:
		_trail_timer = 0.075 if _style != "arrow" else 0.11
		_spawn_trail_spark()

	if _lifetime <= 0.0:
		queue_free()


func _spawn_trail_spark() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var spark: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	var sz: float = 0.06 if _style == "arrow" else 0.10
	box.size = Vector3(sz, sz, sz)
	spark.mesh = box
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = _trail_color
	spark.material_override = mat
	parent_node.add_child(spark)
	spark.global_position = global_position + Vector3(randf_range(-0.08, 0.08), randf_range(-0.08, 0.08), randf_range(-0.08, 0.08))
	var tw: Tween = spark.create_tween()
	tw.set_parallel(true)
	tw.tween_property(spark, "scale", Vector3.ZERO, 0.20)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.20)
	tw.chain().tween_callback(spark.queue_free)


func _on_body_entered(body: Node3D) -> void:
	if _from_player:
		if body in _pierce_hits:
			return
		if body.is_in_group("enemies") or body.is_in_group("destructibles"):
			if body.has_method("take_damage"):
				_pierce_hits.append(body)
				body.call("take_damage", _damage, _direction * 4.5)
				VFX.spawn_burst(body.global_position + Vector3(0.0, 0.8, 0.0), _trail_color, 5, 1.4, 0.09)
				GameManager.play_sfx_at("magic_impact", body.global_position, 0.12)
		elif body is StaticBody3D:
			_impact_and_free()
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.call("take_damage", _damage, _direction)
		_impact_and_free()
	elif body is StaticBody3D:
		_impact_and_free()


func _impact_and_free() -> void:
	GameManager.play_sfx_at("arrow_hit" if _style == "arrow" else "magic_impact", global_position, 0.12)
	VFX.spawn_burst(global_position - Vector3(0.0, 0.55, 0.0), _trail_color, 6, 1.1, 0.09)
	queue_free()
