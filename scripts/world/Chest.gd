class_name Chest
extends Node3D

const DROP_PICKUP_SCENE: PackedScene = preload("res://scenes/props/DropPickup.tscn")

@export var is_epic: bool = false
@export var is_gold_chest: bool = false

@onready var visual_root: Node3D = $VisualRoot
@onready var glow_light: OmniLight3D = $GlowLight
@onready var interact_area: Area3D = $InteractArea
@onready var prompt_label: Label3D = $PromptLabel

var _lid_node: Node3D = null
var _anim_player: AnimationPlayer = null
var _player_in_range: bool = false
var _is_opened: bool = false
var _base_light_energy: float = 1.6
var _idle_time: float = 0.0
var _mote_timer: float = 0.4
var _loot_beam: MeshInstance3D = null
var _beam_mat: StandardMaterial3D = null


func _ready() -> void:
	_lid_node = visual_root.find_child("ChestLid", true, false) as Node3D
	_anim_player = visual_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim_player != null:
		for anim_name: String in _anim_player.get_animation_list():
			var anim: Animation = _anim_player.get_animation(anim_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_NONE
		if _anim_player.has_animation("Closed"):
			_anim_player.play("Closed", 0.0, 1.0)
	prompt_label.visible = false
	interact_area.body_entered.connect(_on_body_entered)
	interact_area.body_exited.connect(_on_body_exited)

	_base_light_energy = glow_light.light_energy
	_build_loot_beam()
	scale = Vector3(0.05, 0.05, 0.05)
	glow_light.light_energy = 0.0
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(glow_light, "light_energy", _base_light_energy, 0.4)

	var spawn_col: Color = Color(1.0, 0.82, 0.24, 0.88) if (is_epic or is_gold_chest) else Color(0.95, 0.72, 0.32, 0.75)
	VFX.spawn_ring(global_position, spawn_col, 2.2 if is_epic else 1.5, 0.36)
	VFX.spawn_rising_motes(global_position, spawn_col, 10 if is_epic else 6, 1.8)


func _process(delta: float) -> void:
	if _is_opened:
		return
	_idle_time += delta
	# Inviting magical pulse & subtle hover shimmer while unopened
	glow_light.light_energy = _base_light_energy + sin(_idle_time * 3.8) * 0.35
	visual_root.position.y = sin(_idle_time * 2.6) * 0.03
	if _loot_beam != null and _beam_mat != null:
		_beam_mat.albedo_color.a = (0.14 if is_epic else 0.08) + sin(_idle_time * 3.2) * 0.03
		_loot_beam.rotation.y += delta * 0.9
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

	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Player:
		(players[0] as Player).play_interact_anim()

	GameManager.play_sfx_at("chest_epic_open" if is_epic else "chest_open", global_position, 0.04)

	var fx_col: Color = Color(1.0, 0.78, 0.22, 1.0) if is_epic else Color(0.96, 0.76, 0.36, 1.0)
	VFX.spawn_ring(global_position, fx_col, 3.0 if is_epic else 2.0, 0.42)
	VFX.spawn_rising_motes(global_position, fx_col, 18 if is_epic else 10, 2.8 if is_epic else 2.0)
	VFX.spawn_burst(global_position, Color(1.0, 0.32, 0.24, 1.0) if is_epic else fx_col, 10 if is_epic else 6, 1.6, 0.11)
	if is_epic:
		GameManager.request_camera_shake(0.16, 0.18)

	var tw: Tween = create_tween()
	tw.set_parallel(true)
	if _anim_player != null and _anim_player.has_animation("Open"):
		_anim_player.play("Open", 0.04, 1.15)
	elif _lid_node != null:
		tw.tween_property(_lid_node, "rotation_degrees:x", 105.0, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _loot_beam != null and _beam_mat != null:
		tw.tween_property(_beam_mat, "albedo_color:a", 0.38, 0.14)
		tw.tween_property(_loot_beam, "scale", Vector3(1.6, 1.2, 1.6), 0.18)
	tw.tween_property(glow_light, "light_energy", 4.2 if is_epic else 3.4, 0.2)
	tw.chain().tween_property(glow_light, "light_energy", 0.35, 0.4)
	if _loot_beam != null and _beam_mat != null:
		tw.tween_property(_beam_mat, "albedo_color:a", 0.0, 0.28)

	if is_gold_chest:
		var depth_bonus: int = GameManager.current_room_depth * 3
		_spawn_gold_chest_drops(22 + depth_bonus)
		return
	var timer: SceneTreeTimer = get_tree().create_timer(0.28, false)
	timer.timeout.connect(func() -> void: GameManager.request_upgrade_selection(is_epic))


func _spawn_gold_chest_drops(gold_amt: int) -> void:
	var parent_n: Node = get_parent()
	if parent_n == null:
		return
	var d_gold: DropPickup = DROP_PICKUP_SCENE.instantiate() as DropPickup
	parent_n.add_child(d_gold)
	d_gold.global_position = global_position + Vector3(0.0, 0.3, 0.4)
	d_gold.configure("gold", "", gold_amt)

	var loot_keys: Array[String] = ["skeleton_skull", "archer_arrowhead", "necro_tome", "brute_plate", "wraith_essence"]
	var pick_id: String = loot_keys[randi() % mini(loot_keys.size(), 2 + int(GameManager.current_room_depth / 8))]
	var d_loot: DropPickup = DROP_PICKUP_SCENE.instantiate() as DropPickup
	parent_n.add_child(d_loot)
	d_loot.global_position = global_position + Vector3(-0.35, 0.3, 0.4)
	d_loot.configure("loot", pick_id, 1)

	var depth: int = GameManager.current_room_depth
	if depth >= 14 and randf() < 0.35:
		var d_ingot: DropPickup = DROP_PICKUP_SCENE.instantiate() as DropPickup
		parent_n.add_child(d_ingot)
		d_ingot.global_position = global_position + Vector3(0.0, 0.35, 0.55)
		d_ingot.configure("loot", "cursed_ingot", 1)
	if depth >= 31 and randf() < 0.40:
		var d_shard: DropPickup = DROP_PICKUP_SCENE.instantiate() as DropPickup
		parent_n.add_child(d_shard)
		d_shard.global_position = global_position + Vector3(-0.2, 0.35, 0.65)
		d_shard.configure("loot", "abyss_shard", 1)

	if GameManager.flask_charges < GameManager.MAX_FLASKS and randf() < 0.55:
		var d_flask: DropPickup = DROP_PICKUP_SCENE.instantiate() as DropPickup
		parent_n.add_child(d_flask)
		d_flask.global_position = global_position + Vector3(0.35, 0.3, 0.4)
		d_flask.configure("flask", "", 1)


func _build_loot_beam() -> void:
	_loot_beam = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.48 if is_epic else 0.34
	cyl.height = 3.2 if is_epic else 2.2
	cyl.radial_segments = 14
	_loot_beam.mesh = cyl
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.albedo_color = Color(1.0, 0.72, 0.22, 0.14) if is_epic else Color(0.95, 0.76, 0.38, 0.08)
	_loot_beam.material_override = _beam_mat
	_loot_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_loot_beam.position = Vector3(0.0, (cyl.height * 0.5) + 0.25, 0.0)
	add_child(_loot_beam)
