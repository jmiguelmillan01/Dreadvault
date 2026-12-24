extends Room

const MERCHANT_SCENE: PackedScene = preload("res://scenes/props/MerchantNPC.tscn")
const CAMPFIRE_GLB: PackedScene = preload("res://assets/models/props/safe_campfire.glb")

@onready var campfire_anchor: Node3D = $CampfireAnchor
@onready var campfire_light: OmniLight3D = $CampfireAnchor/CampfireLight
@onready var merchant_anchor: Node3D = $MerchantAnchor

var _fire_time: float = 0.0


func start_room(depth: int, player_ref: Player) -> void:
	_current_depth = depth
	_player_ref = player_ref
	_is_cleared = true
	_alive_enemies.clear()
	total_chambers = 1
	current_chamber = 1
	GameManager.chamber_changed.emit(1, 1)

	var biome: Dictionary = GameManager.get_biome_data(depth)
	var torch_col: Color = Color(1.0, 0.68, 0.34, 1.0)
	_biome_mote_color = Color(1.0, 0.72, 0.32, 0.55)
	_tint_torches(torch_col)

	var fire_model: Node3D = CAMPFIRE_GLB.instantiate() as Node3D
	campfire_anchor.add_child(fire_model)

	var merch: MerchantNPC = MERCHANT_SCENE.instantiate() as MerchantNPC
	merchant_anchor.add_child(merch)

	GameManager.set_ambient_mode("safe")
	GameManager.set_enemies_remaining(0)
	_unlock_exit_door()

	# Warm sanctuary rest heals 25% HP safely before continuing or challenging boss!
	GameManager.heal_player(GameManager.max_health * 0.25)
	var sub_msg: String = "Prepárate antes del Guardián • [E] Tienda y Forja" if (depth % 10 == 9) else "Descansa en la hoguera y comercia con el Mercader [E]"
	GameManager.banner_requested.emit("PISO %d — SANTUARIO SEGURO" % depth, sub_msg)


func _process(delta: float) -> void:
	super._process(delta)
	_fire_time += delta
	if campfire_light != null:
		campfire_light.light_energy = 2.4 + sin(_fire_time * 9.0) * 0.35 + sin(_fire_time * 15.0) * 0.15


func _get_trap_grid_slots() -> Array[Vector2i]:
	return []
