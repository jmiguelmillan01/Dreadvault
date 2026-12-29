extends Room

const MERCHANT_SCENE: PackedScene = preload("res://scenes/props/MerchantNPC.tscn")
const CAMPFIRE_GLB: PackedScene = preload("res://assets/models/props/safe_campfire.glb")

const ALCHEMY_RACK_PATH: String = "res://assets/models/props/prop_alchemy_rack.glb"
const WEAPON_RACK_PATH: String = "res://assets/models/props/prop_weapon_rack.glb"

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

	var torch_col: Color = Color(1.0, 0.68, 0.34, 1.0)
	_biome_mote_color = Color(1.0, 0.72, 0.32, 0.55)
	_tint_torches(torch_col)

	var fire_model: Node3D = CAMPFIRE_GLB.instantiate() as Node3D
	campfire_anchor.add_child(fire_model)

	var merch: MerchantNPC = MERCHANT_SCENE.instantiate() as MerchantNPC
	merchant_anchor.add_child(merch)
	_spawn_shop_expansion_props()

	GameManager.set_ambient_mode("safe")
	GameManager.set_enemies_remaining(0)
	_unlock_exit_door()

	# Warm sanctuary rest heals 25% HP safely before continuing or challenging boss!
	GameManager.heal_player(GameManager.max_health * 0.25)
	var nm_note: String = " [MODO PESADILLA]" if GameManager.nightmare_mode else ""
	var sub_msg: String = "Prepárate antes del Guardián • [E] Tienda, Artilugios y Forja" if (depth % 10 == 9) else "Descansa en la hoguera y comercia con el Mercader [E]"
	GameManager.banner_requested.emit("PISO %d — SANTUARIO SEGURO%s" % [depth, nm_note], sub_msg)


func _spawn_shop_expansion_props() -> void:
	# 1) Estantería de Artilugios y Alquimia (flanco derecho del Mercader)
	var alc_root: Node3D = _load_or_build_prop(ALCHEMY_RACK_PATH, _build_placeholder_alchemy_rack)
	alc_root.position = Vector3(4.65, 0.0, -2.55)
	alc_root.rotation_degrees.y = -32.0
	add_child(alc_root)

	# 2) Expositor de Espadas del Mercader (flanco izquierdo-norte del puesto)
	var weap_root: Node3D = _load_or_build_prop(WEAPON_RACK_PATH, _build_placeholder_weapon_rack)
	weap_root.position = Vector3(4.95, 0.0, 0.25)
	weap_root.rotation_degrees.y = -72.0
	add_child(weap_root)


func _load_or_build_prop(glb_path: String, fallback_builder: Callable) -> Node3D:
	var holder: Node3D = Node3D.new()
	if ResourceLoader.exists(glb_path):
		var sc: PackedScene = load(glb_path) as PackedScene
		if sc != null:
			holder.add_child(sc.instantiate())
	else:
		fallback_builder.call(holder)

	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.5, 1.8, 0.8)
	cs.shape = box
	cs.position = Vector3(0.0, 0.9, 0.0)
	body.add_child(cs)
	holder.add_child(body)
	return holder


func _build_placeholder_alchemy_rack(root: Node3D) -> void:
	var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.22, 0.14, 0.09, 1.0)
	wood_mat.roughness = 0.88

	for x_post: float in [-0.62, 0.62]:
		var post: MeshInstance3D = MeshInstance3D.new()
		var pm: BoxMesh = BoxMesh.new()
		pm.size = Vector3(0.14, 1.9, 0.50)
		post.mesh = pm
		post.material_override = wood_mat
		post.position = Vector3(x_post, 0.95, 0.0)
		root.add_child(post)

	for sy: float in [0.45, 1.05, 1.65]:
		var plank: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(1.38, 0.08, 0.54)
		plank.mesh = bm
		plank.material_override = wood_mat
		plank.position = Vector3(0.0, sy, 0.0)
		root.add_child(plank)

	var flask_cols: Array[Color] = [
		Color(0.95, 0.24, 0.22, 1.0),
		Color(0.32, 0.88, 1.0, 1.0),
		Color(1.0, 0.68, 0.18, 1.0),
		Color(0.72, 0.34, 1.0, 1.0),
	]
	var offsets: Array[Vector3] = [
		Vector3(-0.34, 1.24, 0.04),
		Vector3(0.04, 1.24, -0.02),
		Vector3(0.36, 1.24, 0.04),
		Vector3(-0.20, 1.84, 0.0),
	]
	for i: int in range(offsets.size()):
		var flask: MeshInstance3D = MeshInstance3D.new()
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.06
		cyl.bottom_radius = 0.11
		cyl.height = 0.28
		cyl.radial_segments = 8
		flask.mesh = cyl
		var fmat: StandardMaterial3D = StandardMaterial3D.new()
		fmat.albedo_color = flask_cols[i]
		fmat.emission_enabled = true
		fmat.emission = flask_cols[i]
		fmat.emission_energy_multiplier = 1.4
		flask.material_override = fmat
		flask.position = offsets[i]
		root.add_child(flask)


func _build_placeholder_weapon_rack(root: Node3D) -> void:
	var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.20, 0.13, 0.09, 1.0)
	wood_mat.roughness = 0.90

	for x_post: float in [-0.55, 0.55]:
		var post: MeshInstance3D = MeshInstance3D.new()
		var pm: BoxMesh = BoxMesh.new()
		pm.size = Vector3(0.14, 1.35, 0.16)
		post.mesh = pm
		post.material_override = wood_mat
		post.position = Vector3(x_post, 0.675, 0.0)
		root.add_child(post)

	for ry: float in [0.22, 1.15]:
		var bar: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(1.26, 0.10, 0.22)
		bar.mesh = bm
		bar.material_override = wood_mat
		bar.position = Vector3(0.0, ry, 0.0)
		root.add_child(bar)

	var display_swords: Array[String] = [
		"res://assets/models/weapons/sword_iron.glb",
		"res://assets/models/weapons/sword_greatsword_ash.glb",
	]
	for idx: int in range(display_swords.size()):
		if ResourceLoader.exists(display_swords[idx]):
			var wsc: PackedScene = load(display_swords[idx]) as PackedScene
			if wsc != null:
				var sw: Node3D = wsc.instantiate() as Node3D
				sw.position = Vector3(-0.26 + float(idx) * 0.52, 0.28, 0.12)
				sw.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
				root.add_child(sw)


func _process(delta: float) -> void:
	super._process(delta)
	_fire_time += delta
	if campfire_light != null:
		campfire_light.light_energy = 2.4 + sin(_fire_time * 9.0) * 0.35 + sin(_fire_time * 15.0) * 0.15


func _get_trap_grid_slots() -> Array[Vector2i]:
	return []
