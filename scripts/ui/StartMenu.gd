extends Node3D

@onready var camera_3d: Camera3D = $Camera3D
@onready var torch_light: OmniLight3D = $TorchLight
@onready var sword_rim_light: OmniLight3D = $SwordRimLight
@onready var knight_anchor: Node3D = $KnightAnchor

var _knight_inst: Node3D = null
var _time_acc: float = 0.0

var _home_view: VBoxContainer = null
var _options_view: VBoxContainer = null
var _showing_options: bool = false

var _hero_weapon_lbl: Label = null
var _hero_stats_lbl: Label = null
var _hero_weapon_icon: TextureRect = null
var _continue_btn: Button = null
var _active_summary_lbl: Label = null

var _mode_btns: Array[Button] = []
var _mode_desc_lbl: Label = null
var _cam_btn: Button = null
var _rot_btn: Button = null
var _vol_bar: ProgressBar = null
var _vol_lbl: Label = null
var _mute_btn: Button = null


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameManager._set_ambient_ducked(false)
	GameManager.set_ambient_mode("crypt")

	_spawn_knight_showcase()
	_build_menu_ui()
	_set_options_visible(false)
	_refresh_ui()

	GameManager.control_mode_changed.connect(func(_idx: int, _nm: String) -> void:
		_refresh_ui()
	)
	GameManager.master_volume_changed.connect(func(_pct: int) -> void:
		_refresh_ui()
	)


func _process(delta: float) -> void:
	_time_acc += delta
	if torch_light != null:
		torch_light.light_energy = 2.95 + sin(_time_acc * 4.3) * 0.24 + sin(_time_acc * 9.1) * 0.12
	if sword_rim_light != null:
		sword_rim_light.light_energy = 2.05 + sin(_time_acc * 2.1) * 0.15
	if camera_3d != null:
		var sway_x: float = 0.16 + sin(_time_acc * 0.42) * 0.05
		var sway_y: float = 1.72 + cos(_time_acc * 0.62) * 0.03
		camera_3d.position = Vector3(sway_x, sway_y, 4.35)
		camera_3d.look_at(Vector3(0.24, 0.94, 0.0), Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	if kev.keycode == KEY_ESCAPE and _showing_options:
		_set_options_visible(false)
	elif (kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER) and not _showing_options:
		_start_game(1, true)
	elif kev.keycode == KEY_M:
		GameManager.cycle_control_mode(false)
	elif kev.keycode == KEY_V:
		GameManager.camera_view_index = (GameManager.camera_view_index + 1) % GameManager.CAMERA_VIEW_NAMES.size()
		GameManager.save_campaign_progress()
		_refresh_ui()


func _spawn_knight_showcase() -> void:
	if knight_anchor == null:
		return
	var hero_path: String = "res://assets/models/characters/hero_player_anim.glb"
	if not ResourceLoader.exists(hero_path):
		return
	var ps: PackedScene = load(hero_path) as PackedScene
	if ps == null:
		return
	_knight_inst = ps.instantiate() as Node3D
	knight_anchor.add_child(_knight_inst)

	var ap: AnimationPlayer = _knight_inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		if ap.has_animation("Idle"):
			var anim_idle: Animation = ap.get_animation("Idle")
			anim_idle.loop_mode = Animation.LOOP_LINEAR
			ap.play("Idle")
		elif ap.get_animation_list().size() > 0:
			ap.play(ap.get_animation_list()[0])

	var skel: Skeleton3D = _knight_inst.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel != null:
		var sock_bone: String = ""
		for candidate: String in ["Weapon_R", "Hand_R", "Hand.R"]:
			if skel.find_bone(candidate) != -1:
				sock_bone = candidate
				break
		if not sock_bone.is_empty():
			var sock: BoneAttachment3D = BoneAttachment3D.new()
			sock.bone_name = sock_bone
			skel.add_child(sock)
			var w: Dictionary = GameManager.get_equipped_weapon()
			var model_path: String = str(w.get("model", "res://assets/models/weapons/sword_iron.glb"))
			if not ResourceLoader.exists(model_path):
				model_path = str(w.get("fallback_model", "res://assets/models/weapons/sword_iron.glb"))
			if ResourceLoader.exists(model_path):
				var sw_ps: PackedScene = load(model_path) as PackedScene
				if sw_ps != null:
					sock.add_child(sw_ps.instantiate())


func _build_menu_ui() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "MenuUI"
	add_child(layer)

	var bg_tint: ColorRect = ColorRect.new()
	bg_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_tint.color = Color(0.015, 0.012, 0.025, 0.24)
	layer.add_child(bg_tint)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 52)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_right", 44)
	margin.add_theme_constant_override("margin_bottom", 28)
	layer.add_child(margin)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(512, 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pstyle: StyleBoxFlat = StyleBoxFlat.new()
	pstyle.bg_color = Color(0.055, 0.048, 0.078, 0.93)
	pstyle.border_color = Color(0.76, 0.58, 0.28, 0.88)
	pstyle.set_border_width_all(2)
	pstyle.set_corner_radius_all(12)
	pstyle.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	pstyle.shadow_size = 18
	pstyle.content_margin_left = 26.0
	pstyle.content_margin_right = 26.0
	pstyle.content_margin_top = 22.0
	pstyle.content_margin_bottom = 22.0
	panel.add_theme_stylebox_override("panel", pstyle)
	margin.add_child(panel)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 14)
	panel.add_child(root_vb)

	# --- Title Header (shared anchor for both views) ---
	var title_vb: VBoxContainer = VBoxContainer.new()
	title_vb.add_theme_constant_override("separation", 2)
	root_vb.add_child(title_vb)

	var eyebrow: Label = Label.new()
	eyebrow.text = "CRIPTA DE LOS 50 PISOS  •  ROGUELITE TÁCTICO"
	eyebrow.add_theme_font_size_override("font_size", 11)
	eyebrow.add_theme_color_override("font_color", Color(0.72, 0.64, 0.46, 1.0))
	title_vb.add_child(eyebrow)

	var title_lbl: Label = Label.new()
	title_lbl.text = "DREADVAULT"
	title_lbl.add_theme_font_size_override("font_size", 38)
	title_lbl.add_theme_color_override("font_color", Color(0.98, 0.83, 0.44, 1.0))
	title_vb.add_child(title_lbl)

	var header_line: ColorRect = ColorRect.new()
	header_line.custom_minimum_size = Vector2(0, 1)
	header_line.color = Color(0.76, 0.58, 0.28, 0.35)
	root_vb.add_child(header_line)

	# --- VIEW 0: Clean Home Menu ---
	_home_view = VBoxContainer.new()
	_home_view.add_theme_constant_override("separation", 12)
	root_vb.add_child(_home_view)

	# Hero Loadout Summary Card
	var hero_card: PanelContainer = _make_section_card(Color(0.56, 0.46, 0.28, 0.42), Color(0.036, 0.032, 0.054, 0.92), 12)
	_home_view.add_child(hero_card)

	var hero_hb: HBoxContainer = HBoxContainer.new()
	hero_hb.add_theme_constant_override("separation", 12)
	hero_card.add_child(hero_hb)

	var icon_frame: PanelContainer = PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(46, 46)
	var ic_st: StyleBoxFlat = StyleBoxFlat.new()
	ic_st.bg_color = Color(0.025, 0.022, 0.04, 1.0)
	ic_st.border_color = Color(0.78, 0.62, 0.30, 0.72)
	ic_st.set_border_width_all(1)
	ic_st.set_corner_radius_all(7)
	ic_st.set_content_margin_all(4)
	icon_frame.add_theme_stylebox_override("panel", ic_st)
	hero_hb.add_child(icon_frame)

	_hero_weapon_icon = TextureRect.new()
	_hero_weapon_icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_weapon_icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hero_weapon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_frame.add_child(_hero_weapon_icon)

	var hero_col: VBoxContainer = VBoxContainer.new()
	hero_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_col.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_col.add_theme_constant_override("separation", 2)
	hero_hb.add_child(hero_col)

	_hero_weapon_lbl = Label.new()
	_hero_weapon_lbl.add_theme_font_size_override("font_size", 14)
	_hero_weapon_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84, 1.0))
	hero_col.add_child(_hero_weapon_lbl)

	_hero_stats_lbl = Label.new()
	_hero_stats_lbl.add_theme_font_size_override("font_size", 12)
	_hero_stats_lbl.add_theme_color_override("font_color", Color(0.54, 0.86, 0.74, 1.0))
	hero_col.add_child(_hero_stats_lbl)

	# Primary Play Action
	var play_btn: Button = Button.new()
	play_btn.text = "INICIAR AVENTURA (PISO 1)"
	play_btn.custom_minimum_size = Vector2(0, 48)
	play_btn.focus_mode = Control.FOCUS_NONE
	play_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(play_btn, Color(0.96, 0.78, 0.34, 1.0), true, 16)
	play_btn.pressed.connect(func() -> void:
		_start_game(1, true)
	)
	_home_view.add_child(play_btn)

	_continue_btn = Button.new()
	_continue_btn.custom_minimum_size = Vector2(0, 40)
	_continue_btn.focus_mode = Control.FOCUS_NONE
	_continue_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(_continue_btn, Color(0.36, 0.86, 0.72, 1.0), false, 14)
	_continue_btn.pressed.connect(func() -> void:
		var start_f: int = (GameManager.highest_unlocked_act - 1) * 10 + 1
		_start_game(start_f, true)
	)
	_home_view.add_child(_continue_btn)

	# Active Config Status Strip (clickable to open Options)
	var summary_btn_card: PanelContainer = _make_section_card(Color(0.38, 0.68, 0.86, 0.36), Color(0.04, 0.042, 0.068, 0.90), 10)
	_home_view.add_child(summary_btn_card)

	var sum_hb: HBoxContainer = HBoxContainer.new()
	sum_hb.add_theme_constant_override("separation", 8)
	summary_btn_card.add_child(sum_hb)

	_active_summary_lbl = Label.new()
	_active_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_active_summary_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_active_summary_lbl.add_theme_font_size_override("font_size", 12)
	_active_summary_lbl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.96, 1.0))
	sum_hb.add_child(_active_summary_lbl)

	# Uniform Secondary Actions
	var opts_btn: Button = Button.new()
	opts_btn.text = "OPCIONES Y CONTROLES"
	opts_btn.custom_minimum_size = Vector2(0, 40)
	opts_btn.focus_mode = Control.FOCUS_NONE
	opts_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(opts_btn, Color(0.46, 0.80, 0.96, 1.0), false, 14)
	opts_btn.pressed.connect(func() -> void:
		_set_options_visible(true)
	)
	_home_view.add_child(opts_btn)

	var quit_btn: Button = Button.new()
	quit_btn.text = "SALIR DEL JUEGO"
	quit_btn.custom_minimum_size = Vector2(0, 38)
	quit_btn.focus_mode = Control.FOCUS_NONE
	quit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(quit_btn, Color(0.74, 0.32, 0.34, 1.0), false, 13)
	quit_btn.pressed.connect(func() -> void:
		get_tree().quit()
	)
	_home_view.add_child(quit_btn)

	var home_footer: Label = Label.new()
	home_footer.text = "ENTER: Iniciar   •   M: Cambiar control   •   V: Vista cámara   •   ESC en juego: Pausa"
	home_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	home_footer.add_theme_font_size_override("font_size", 11)
	home_footer.add_theme_color_override("font_color", Color(0.58, 0.56, 0.52, 1.0))
	_home_view.add_child(home_footer)

	# --- VIEW 1: Structured Options & Controls ---
	_options_view = VBoxContainer.new()
	_options_view.add_theme_constant_override("separation", 10)
	root_vb.add_child(_options_view)

	var opt_top: HBoxContainer = HBoxContainer.new()
	opt_top.add_theme_constant_override("separation", 8)
	_options_view.add_child(opt_top)

	var opt_title: Label = Label.new()
	opt_title.text = "OPCIONES Y CONTROLES"
	opt_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	opt_title.add_theme_font_size_override("font_size", 16)
	opt_title.add_theme_color_override("font_color", Color(0.94, 0.80, 0.44, 1.0))
	opt_top.add_child(opt_title)

	var back_top_btn: Button = Button.new()
	back_top_btn.text = "← Volver"
	back_top_btn.custom_minimum_size = Vector2(98, 30)
	back_top_btn.focus_mode = Control.FOCUS_NONE
	back_top_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(back_top_btn, Color(0.84, 0.72, 0.46, 1.0), false, 12)
	back_top_btn.pressed.connect(func() -> void:
		_set_options_visible(false)
	)
	opt_top.add_child(back_top_btn)

	# Section 1: Movement & Aiming Modes
	var mode_card: PanelContainer = _make_section_card(Color(0.36, 0.76, 0.92, 0.42), Color(0.036, 0.034, 0.056, 0.92), 12)
	_options_view.add_child(mode_card)

	var mode_vb: VBoxContainer = VBoxContainer.new()
	mode_vb.add_theme_constant_override("separation", 8)
	mode_card.add_child(mode_vb)

	var mode_hdr: Label = Label.new()
	mode_hdr.text = "MODO DE MOVIMIENTO Y PUNTERÍA [M]"
	mode_hdr.add_theme_font_size_override("font_size", 12)
	mode_hdr.add_theme_color_override("font_color", Color(0.46, 0.86, 0.98, 1.0))
	mode_vb.add_child(mode_hdr)

	var mode_row: HBoxContainer = HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 6)
	mode_vb.add_child(mode_row)

	_mode_btns.clear()
	for i: int in range(GameManager.CONTROL_MODE_NAMES.size()):
		var m_idx: int = i
		var mb: Button = Button.new()
		mb.text = GameManager.CONTROL_MODE_NAMES[i]
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size = Vector2(0, 34)
		mb.focus_mode = Control.FOCUS_NONE
		mb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mb.pressed.connect(func() -> void:
			GameManager.set_control_mode(m_idx, false)
		)
		mode_row.add_child(mb)
		_mode_btns.append(mb)

	_mode_desc_lbl = Label.new()
	_mode_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_desc_lbl.custom_minimum_size = Vector2(0, 34)
	_mode_desc_lbl.add_theme_font_size_override("font_size", 12)
	_mode_desc_lbl.add_theme_color_override("font_color", Color(0.84, 0.82, 0.78, 1.0))
	mode_vb.add_child(_mode_desc_lbl)

	# Section 2: Camera & Volume Bar
	var cam_card: PanelContainer = _make_section_card(Color(0.76, 0.58, 0.28, 0.40), Color(0.036, 0.034, 0.056, 0.92), 12)
	_options_view.add_child(cam_card)

	var cam_vb: VBoxContainer = VBoxContainer.new()
	cam_vb.add_theme_constant_override("separation", 8)
	cam_card.add_child(cam_vb)

	var cam_hdr: Label = Label.new()
	cam_hdr.text = "CÁMARA Y SONIDO"
	cam_hdr.add_theme_font_size_override("font_size", 12)
	cam_hdr.add_theme_color_override("font_color", Color(0.92, 0.76, 0.42, 1.0))
	cam_vb.add_child(cam_hdr)

	var cam_row: HBoxContainer = HBoxContainer.new()
	cam_row.add_theme_constant_override("separation", 8)
	cam_vb.add_child(cam_row)

	_cam_btn = Button.new()
	_cam_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cam_btn.size_flags_stretch_ratio = 1.65
	_cam_btn.custom_minimum_size = Vector2(0, 32)
	_cam_btn.focus_mode = Control.FOCUS_NONE
	_cam_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(_cam_btn, Color(0.92, 0.76, 0.42, 1.0), false, 12)
	_cam_btn.pressed.connect(func() -> void:
		GameManager.camera_view_index = (GameManager.camera_view_index + 1) % GameManager.CAMERA_VIEW_NAMES.size()
		GameManager.save_campaign_progress()
		_refresh_ui()
	)
	cam_row.add_child(_cam_btn)

	_rot_btn = Button.new()
	_rot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rot_btn.size_flags_stretch_ratio = 1.0
	_rot_btn.custom_minimum_size = Vector2(0, 32)
	_rot_btn.focus_mode = Control.FOCUS_NONE
	_rot_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(_rot_btn, Color(0.76, 0.64, 0.42, 1.0), false, 12)
	_rot_btn.pressed.connect(func() -> void:
		GameManager.camera_yaw_step = posmod(GameManager.camera_yaw_step + 1, 4)
		GameManager.save_campaign_progress()
		_refresh_ui()
	)
	cam_row.add_child(_rot_btn)

	var vol_row: HBoxContainer = HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 6)
	cam_vb.add_child(vol_row)

	var vol_tag: Label = Label.new()
	vol_tag.text = "Volumen"
	vol_tag.custom_minimum_size = Vector2(58, 0)
	vol_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vol_tag.add_theme_font_size_override("font_size", 12)
	vol_tag.add_theme_color_override("font_color", Color(0.84, 0.82, 0.78, 1.0))
	vol_row.add_child(vol_tag)

	var vol_down: Button = Button.new()
	vol_down.text = "-"
	vol_down.custom_minimum_size = Vector2(32, 30)
	vol_down.focus_mode = Control.FOCUS_NONE
	vol_down.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(vol_down, Color(0.72, 0.70, 0.80, 1.0), false, 13)
	vol_down.pressed.connect(func() -> void:
		GameManager.set_master_volume_percent(GameManager.master_volume_percent - 10)
	)
	vol_row.add_child(vol_down)

	_vol_bar = ProgressBar.new()
	_vol_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vol_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_vol_bar.custom_minimum_size = Vector2(0, 24)
	_vol_bar.min_value = 0.0
	_vol_bar.max_value = 100.0
	_vol_bar.show_percentage = false
	_style_volume_bar(_vol_bar)
	vol_row.add_child(_vol_bar)

	_vol_lbl = Label.new()
	_vol_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vol_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vol_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_vol_lbl.add_theme_font_size_override("font_size", 11)
	_vol_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90, 1.0))
	_vol_bar.add_child(_vol_lbl)

	var vol_up: Button = Button.new()
	vol_up.text = "+"
	vol_up.custom_minimum_size = Vector2(32, 30)
	vol_up.focus_mode = Control.FOCUS_NONE
	vol_up.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(vol_up, Color(0.72, 0.70, 0.80, 1.0), false, 13)
	vol_up.pressed.connect(func() -> void:
		GameManager.set_master_volume_percent(GameManager.master_volume_percent + 10)
	)
	vol_row.add_child(vol_up)

	_mute_btn = Button.new()
	_mute_btn.custom_minimum_size = Vector2(88, 30)
	_mute_btn.focus_mode = Control.FOCUS_NONE
	_mute_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(_mute_btn, Color(0.88, 0.44, 0.40, 1.0), false, 12)
	_mute_btn.pressed.connect(func() -> void:
		GameManager.set_master_volume_percent(100 if GameManager.master_volume_percent <= 0 else 0)
	)
	vol_row.add_child(_mute_btn)

	# Section 3: Keycaps Reference Grid
	var keys_card: PanelContainer = _make_section_card(Color(0.46, 0.44, 0.54, 0.36), Color(0.036, 0.034, 0.056, 0.92), 12)
	_options_view.add_child(keys_card)

	var keys_vb: VBoxContainer = VBoxContainer.new()
	keys_vb.add_theme_constant_override("separation", 6)
	keys_card.add_child(keys_vb)

	var keys_hdr: Label = Label.new()
	keys_hdr.text = "ATAJOS DE COMBATE"
	keys_hdr.add_theme_font_size_override("font_size", 12)
	keys_hdr.add_theme_color_override("font_color", Color(0.78, 0.75, 0.84, 1.0))
	keys_vb.add_child(keys_hdr)

	var keys_grid: GridContainer = GridContainer.new()
	keys_grid.columns = 2
	keys_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keys_grid.add_theme_constant_override("h_separation", 20)
	keys_grid.add_theme_constant_override("v_separation", 6)
	keys_vb.add_child(keys_grid)

	var bindings: Array = [
		["WASD", "Mover"],
		["F / Der.", "Bomba Fuego"],
		["Clic / J", "Atacar"],
		["E", "Cofre / Portal"],
		["Espacio", "Dash"],
		["M", "Modo Control"],
		["Q", "Frasco Sangre"],
		["V / Z / X", "Cámara y Giro"],
	]
	for pair: Array in bindings:
		keys_grid.add_child(_make_keycap_row(str(pair[0]), str(pair[1])))


func _set_options_visible(show_opts: bool) -> void:
	_showing_options = show_opts
	if _home_view != null:
		_home_view.visible = not show_opts
	if _options_view != null:
		_options_view.visible = show_opts


func _refresh_ui() -> void:
	var w: Dictionary = GameManager.get_equipped_weapon()
	var weapon_name: String = str(w.get("title", "Espada del Vigía"))

	if _hero_weapon_lbl != null:
		_hero_weapon_lbl.text = "Arma Equipada: %s" % weapon_name
	if _hero_stats_lbl != null:
		var core_txt: String = "  •  Núcleos: %d" % GameManager.boss_cores if GameManager.boss_cores > 0 else ""
		_hero_stats_lbl.text = "Acto desbloqueado: %d  •  Oro: %d%s" % [
			GameManager.highest_unlocked_act,
			GameManager.gold,
			core_txt,
		]
	if _hero_weapon_icon != null:
		var ip: String = str(w.get("icon", ""))
		var fp: String = str(w.get("fallback_icon", ""))
		if not ip.is_empty() and ResourceLoader.exists(ip):
			_hero_weapon_icon.texture = load(ip) as Texture2D
		elif not fp.is_empty() and ResourceLoader.exists(fp):
			_hero_weapon_icon.texture = load(fp) as Texture2D

	if _continue_btn != null:
		var has_act_cp: bool = GameManager.highest_unlocked_act > 1
		_continue_btn.visible = has_act_cp
		if has_act_cp:
			var start_f: int = (GameManager.highest_unlocked_act - 1) * 10 + 1
			_continue_btn.text = "CONTINUAR DESDE ACTO %d (PISO %d)" % [GameManager.highest_unlocked_act, start_f]

	if _active_summary_lbl != null:
		_active_summary_lbl.text = "Control: %s  •  Cámara: %s" % [
			GameManager.get_control_mode_name(),
			GameManager.get_camera_view_name(),
		]

	for i: int in range(_mode_btns.size()):
		var active: bool = (i == GameManager.control_mode)
		var btn: Button = _mode_btns[i]
		var prefix: String = "✓ " if active else ""
		btn.text = prefix + GameManager.CONTROL_MODE_NAMES[i]
		_style_btn(btn, Color(0.96, 0.80, 0.34, 1.0) if active else Color(0.46, 0.80, 0.94, 1.0), active, 12)
	if _mode_desc_lbl != null:
		_mode_desc_lbl.text = GameManager.get_control_mode_desc()
	if _cam_btn != null:
		_cam_btn.text = "Vista: %s [V]" % GameManager.get_camera_view_name()
	if _rot_btn != null:
		_rot_btn.text = "Giro: %d°" % (posmod(GameManager.camera_yaw_step, 4) * 90)
	if _vol_bar != null:
		_vol_bar.value = float(GameManager.master_volume_percent)
	if _vol_lbl != null:
		_vol_lbl.text = "%d%%" % GameManager.master_volume_percent
	if _mute_btn != null:
		_mute_btn.text = "Activar" if GameManager.master_volume_percent <= 0 else "Silenciar"


func _start_game(start_floor: int, keep_gear: bool) -> void:
	GameManager.prepare_run_state(start_floor, keep_gear)
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


func _make_section_card(border_col: Color, bg_col: Color, pad: int) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(pad)
	pc.add_theme_stylebox_override("panel", st)
	return pc


func _make_keycap_row(key_txt: String, desc_txt: String) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 8)

	var cap: PanelContainer = PanelContainer.new()
	cap.custom_minimum_size = Vector2(74, 22)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.11, 0.10, 0.16, 1.0)
	st.border_color = Color(0.56, 0.48, 0.34, 0.72)
	st.set_border_width_all(1)
	st.set_corner_radius_all(5)
	st.content_margin_left = 6.0
	st.content_margin_right = 6.0
	st.content_margin_top = 1.0
	st.content_margin_bottom = 1.0
	cap.add_theme_stylebox_override("panel", st)

	var kl: Label = Label.new()
	kl.text = key_txt
	kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kl.add_theme_font_size_override("font_size", 11)
	kl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.50, 1.0))
	cap.add_child(kl)
	hb.add_child(cap)

	var dl: Label = Label.new()
	dl.text = desc_txt
	dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dl.add_theme_font_size_override("font_size", 12)
	dl.add_theme_color_override("font_color", Color(0.84, 0.82, 0.78, 1.0))
	hb.add_child(dl)
	return hb


func _style_volume_bar(bar: ProgressBar) -> void:
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.075, 0.12, 1.0)
	bg.border_color = Color(0.46, 0.40, 0.32, 0.70)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(5)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = Color(0.80, 0.60, 0.24, 0.90)
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)


func _style_btn(btn: Button, accent: Color, highlighted: bool, font_size: int) -> void:
	var n: StyleBoxFlat = StyleBoxFlat.new()
	n.set_border_width_all(1)
	n.set_corner_radius_all(7)
	n.content_margin_left = 10.0
	n.content_margin_right = 10.0
	n.content_margin_top = 5.0
	n.content_margin_bottom = 5.0
	if highlighted:
		n.bg_color = Color(accent.r * 0.28, accent.g * 0.24, accent.b * 0.14, 0.95)
		n.border_color = accent
	else:
		n.bg_color = Color(accent.r * 0.18, accent.g * 0.16, accent.b * 0.22, 0.92)
		n.border_color = Color(accent.r, accent.g, accent.b, 0.72)

	var h: StyleBoxFlat = n.duplicate() as StyleBoxFlat
	h.bg_color = Color(accent.r * 0.36, accent.g * 0.30, accent.b * 0.32, 1.0)
	h.border_color = accent.lightened(0.25)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", h)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.92, 1.0))
