class_name DropPickup
extends Area3D

const GOLD_GLB: PackedScene = preload("res://assets/models/props/drop_coin_pouch.glb")
const LOOT_GLB: PackedScene = preload("res://assets/models/props/drop_loot_relic.glb")
const FLASK_GLB: PackedScene = preload("res://assets/models/props/drop_blood_flask.glb")
const CORE_GLB: PackedScene = preload("res://assets/models/props/drop_boss_core.glb")

@onready var visual_root: Node3D = $VisualRoot
@onready var glow_light: OmniLight3D = $GlowLight

var kind: String = "gold"  # "gold", "loot", "flask", "boss_core"
var loot_id: String = ""
var amount: int = 10

var _age: float = 0.0
var _vel: Vector3 = Vector3.ZERO
var _collected: bool = false
var _player: Node3D = null


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_vel = Vector3(randf_range(-2.2, 2.2), randf_range(3.6, 5.2), randf_range(-2.2, 2.2))


func configure(p_kind: String, p_loot_id: String = "", p_amount: int = 10) -> void:
	kind = p_kind
	loot_id = p_loot_id
	amount = p_amount

	for c: Node in visual_root.get_children():
		c.queue_free()

	var scene_to_spawn: PackedScene = GOLD_GLB
	var col: Color = Color(1.0, 0.80, 0.22, 1.0)
	match kind:
		"loot":
			scene_to_spawn = LOOT_GLB
			if loot_id == "cursed_ingot":
				col = Color(1.0, 0.56, 0.16, 1.0)
			elif loot_id == "abyss_shard":
				col = Color(0.76, 0.34, 1.0, 1.0)
			else:
				col = Color(0.36, 0.92, 0.56, 1.0)
		"flask":
			scene_to_spawn = FLASK_GLB
			col = Color(0.98, 0.18, 0.24, 1.0)
		"boss_core":
			scene_to_spawn = CORE_GLB
			col = Color(1.0, 0.22, 0.28, 1.0)
		_:
			scene_to_spawn = GOLD_GLB
			col = Color(1.0, 0.82, 0.24, 1.0)

	var inst: Node3D = scene_to_spawn.instantiate() as Node3D
	inst.scale = Vector3(1.15, 1.15, 1.15) if kind != "boss_core" else Vector3(1.25, 1.25, 1.25)
	visual_root.add_child(inst)
	glow_light.light_color = col


func _physics_process(delta: float) -> void:
	if _collected:
		return
	_age += delta

	if global_position.y > 0.08 or _vel.y > 0.0:
		_vel.y -= 15.0 * delta
		global_position += _vel * delta
		if global_position.y <= 0.08:
			global_position.y = 0.08
			_vel = Vector3.ZERO
	else:
		_vel = Vector3.ZERO

	visual_root.rotation.y += delta * 2.2
	visual_root.position.y = 0.08 + sin(_age * 4.0) * 0.06

	if _age < 0.28:
		return

	if _player == null or not is_instance_valid(_player):
		var players: Array[Node] = get_tree().get_nodes_in_group("player")
		if not players.is_empty() and players[0] is Node3D:
			_player = players[0] as Node3D

	if _player != null:
		var diff: Vector3 = _player.global_position - global_position
		diff.y = 0.0
		var d: float = diff.length()
		var mag_range: float = 7.5 if GameManager.lantern_floors_left > 0 else 3.4
		if d < 0.90:
			_collect()
		elif d < mag_range:
			var pull: float = lerpf(7.5, 16.0, 1.0 - (d / mag_range))
			global_position += diff.normalized() * pull * delta


func _on_body_entered(body: Node3D) -> void:
	if not _collected and _age >= 0.22 and body.is_in_group("player"):
		_collect()


func _collect() -> void:
	if _collected:
		return
	_collected = true
	match kind:
		"gold":
			GameManager.add_gold(amount)
			VFX.spawn_floating_text(global_position, "+%d ORO" % int(roundf(float(amount) * GameManager.gold_loot_mult)), Color(1.0, 0.86, 0.28, 1.0), false)
		"loot":
			GameManager.add_loot(loot_id, amount)
			var item: Dictionary = GameManager.LOOT_CATALOG.get(loot_id, {}) as Dictionary
			VFX.spawn_floating_text(global_position, "+%s" % str(item.get("title", "Botín")), Color(0.45, 0.96, 0.62, 1.0), false)
		"flask":
			if GameManager.add_flask(amount):
				VFX.spawn_floating_text(global_position, "+1 FRASCO [Q]", Color(1.0, 0.34, 0.42, 1.0), false)
			else:
				GameManager.add_gold(15)
				VFX.spawn_floating_text(global_position, "FRASCOS LLENOS (+15 ORO)", Color(1.0, 0.82, 0.30, 1.0), false)
		"boss_core":
			GameManager.add_boss_core(amount)
			VFX.spawn_floating_text(global_position, "+NÚCLEO GUARDIÁN", Color(1.0, 0.28, 0.36, 1.0), true)

	VFX.spawn_burst(global_position + Vector3(0.0, 0.3, 0.0), glow_light.light_color, 6, 1.2, 0.08)
	queue_free()
