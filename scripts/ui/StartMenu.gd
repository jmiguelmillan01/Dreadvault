extends Node3D

@onready var camera_3d: Camera3D = $Camera3D
@onready var torch_light: OmniLight3D = $TorchLight
@onready var sword_rim_light: OmniLight3D = $SwordRimLight
@onready var knight_anchor: Node3D = $KnightAnchor

var _knight_inst: Node3D = null
var _time_acc: float = 0.0

var _menu_margin: MarginContainer = null
var _menu_panel: PanelContainer = null
var _home_view: VBoxContainer = null
var _options_view: VBoxContainer = null
var _dungeons_view: VBoxContainer = null
var _menu_view_idx: int = 0
var _showing_options: bool = false

var _hero_weapon_lbl: Label = null
var _hero_stats_lbl: Label = null
var _hero_xp_lbl: Label = null
var _hero_xp_bar: ProgressBar = null
var _hero_weapon_icon: TextureRect = null
var _play_selected_btn: Button = null
var _dungeons_nav_btn: Button = null
var _continue_btn: Button = null
var _active_summary_lbl: Label = null

var _dng_hero_lbl: Label = null
var _dng_hero_xp_bar: ProgressBar = null
var _dng_cards: Array[PanelContainer] = []
var _dng_card_btns: Array[Button] = []
var _dng_card_badges: Array[Label] = []
var _dng_detail_lbl: Label = null
var _dng_loot_lbl: Label = null
var _nightmare_btn: Button = null
var _enter_dungeon_btn: Button = null
var _preview_act: int = 1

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

	_preview_act = clampi(GameManager.selected_dungeon_act, 1, GameManager.DUNGEONS.size())
	_spawn_knight_showcase()
	_build_menu_ui()
	_set_menu_view(0)
	_refresh_ui()

	GameManager.control_mode_changed.connect(func(_idx: int, _nm: String) -> void:
		_refresh_ui()
	)
	GameManager.master_volume_changed.connect(func(_pct: int) -> void:
		_refresh_ui()
	)
	GameManager.hero_progression_changed.connect(func(_lvl: int, _xp: int, _nxt: int) -> void:
		_refresh_ui()
	)
	GameManager.nightmare_mode_changed.connect(func(_enabled: bool) -> void:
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
	if kev.keycode == KEY_ESCAPE and _menu_view_idx != 0:
		_set_menu_view(0)
	elif (kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER) and _menu_view_idx != 1:
		_launch_selected_dungeon()
	elif kev.keycode == KEY_M:
		GameManager.cycle_control_mode(false)
	elif kev.keycode == KEY_V:
		GameManager.camera_view_index = (GameManager.camera_view_index + 1) % GameManager.CAMERA_VIEW_NAMES.size()
		GameManager.save_campaign_progress()
		_refresh_ui()


func _spawn_knight_showcase() -> void:
	if knight_anchor == null:
		return
	if _knight_inst != null and is_instance_valid(_knight_inst):
		knight_anchor.remove_child(_knight_inst)
		_knight_inst.queue_free()
		_knight_inst = null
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


func _build_menu_ui() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "MenuUI"
	add_child(layer)

	var bg_tint: ColorRect = ColorRect.new()
	bg_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_tint.color = Color(0.015, 0.012, 0.025, 0.24)
	layer.add_child(bg_tint)

	_menu_margin = MarginContainer.new()
	_menu_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_margin.add_theme_constant_override("margin_left", 52)
	_menu_margin.add_theme_constant_override("margin_top", 28)
	_menu_margin.add_theme_constant_override("margin_right", 44)
	_menu_margin.add_theme_constant_override("margin_bottom", 28)
	layer.add_child(_menu_margin)

	_menu_panel = PanelContainer.new()
	_menu_panel.custom_minimum_size = Vector2(512, 0)
	_menu_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_menu_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pstyle: StyleBoxFlat = StyleBoxFlat.new()
	pstyle.bg_color = Color(0.055, 0.048, 0.078, 0.93)
	pstyle.border_color = Color(0.76, 0.58, 0.28, 0.88)
	pstyle.set_border_width_all(2)
	pstyle.set_corner_radius_all(12)
	pstyle.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	pstyle.shadow_size = 18
	pstyle.content_margin_left = 26.0
	pstyle.content_margin_right = 26.0
	pstyle.content_margin_top = 20.0
	pstyle.content_margin_bottom = 20.0
	_menu_panel.add_theme_stylebox_override("panel", pstyle)
	_menu_margin.add_child(_menu_panel)

	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)
	_menu_panel.add_child(root_vb)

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

	var xp_hb: HBoxContainer = HBoxContainer.new()
	xp_hb.add_theme_constant_override("separation", 8)
	hero_col.add_child(xp_hb)

	_hero_xp_bar = ProgressBar.new()
	_hero_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_xp_bar.custom_minimum_size = Vector2(0, 8)
	_hero_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hero_xp_bar.show_percentage = false
	_style_volume_bar(_hero_xp_bar)
	xp_hb.add_child(_hero_xp_bar)

	_hero_xp_lbl = Label.new()
	_hero_xp_lbl.add_theme_font_size_override("font_size", 11)
	_hero_xp_lbl.add_theme_color_override("font_color", Color(0.95, 0.82, 0.42, 1.0))
	xp_hb.add_child(_hero_xp_lbl)

	# Primary Play Action
	_play_selected_btn = Button.new()
	_play_selected_btn.text = "EXPLORAR MAZMORRA (PISO 1)"
	_play_selected_btn.custom_minimum_size = Vector2(0, 46)
	_play_selected_btn.focus_mode = Control.FOCUS_NONE
	_play_selected_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(_play_selected_btn, Color(0.96, 0.78, 0.34, 1.0), true, 15)
	_play_selected_btn.pressed.connect(func() -> void:
		_launch_selected_dungeon()
	)
	_home_view.add_child(_play_selected_btn)

	_dungeons_nav_btn = Button.new()
	_dungeons_nav_btn.text = "ELEGIR MAZMORRA POR NIVEL"
	_dungeons_nav_btn.custom_minimum_size = Vector2(0, 40)
	_dungeons_nav_btn.focus_mode = Control.FOCUS_NONE
	_dungeons_nav_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(_dungeons_nav_btn, Color(0.88, 0.62, 0.30, 1.0), false, 14)
	_dungeons_nav_btn.pressed.connect(func() -> void:
		_preview_act = clampi(GameManager.selected_dungeon_act, 1, GameManager.DUNGEONS.size())
		_set_menu_view(2)
	)
	_home_view.add_child(_dungeons_nav_btn)

	_continue_btn = Button.new()
	_continue_btn.custom_minimum_size = Vector2(0, 38)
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

	# --- VIEW 2: Dungeon Selector by Hero Level ---
	_build_dungeons_view(root_vb)


func _build_dungeons_view(root_vb: VBoxContainer) -> void:
	_dungeons_view = VBoxContainer.new()
	_dungeons_view.add_theme_constant_override("separation", 8)
	root_vb.add_child(_dungeons_view)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 8)
	_dungeons_view.add_child(top_hb)

	var dng_title: Label = Label.new()
	dng_title.text = "MAZMORRAS POR NIVEL"
	dng_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dng_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dng_title.add_theme_font_size_override("font_size", 16)
	dng_title.add_theme_color_override("font_color", Color(0.96, 0.80, 0.42, 1.0))
	top_hb.add_child(dng_title)

	var dng_back_btn: Button = Button.new()
	dng_back_btn.text = "← Volver"
	dng_back_btn.custom_minimum_size = Vector2(94, 28)
	dng_back_btn.focus_mode = Control.FOCUS_NONE
	dng_back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(dng_back_btn, Color(0.84, 0.72, 0.46, 1.0), false, 12)
	dng_back_btn.pressed.connect(func() -> void:
		_set_menu_view(0)
	)
	top_hb.add_child(dng_back_btn)

	# Hero Level + XP banner inside Dungeon Selector
	var hero_strip: PanelContainer = _make_section_card(Color(0.56, 0.46, 0.28, 0.44), Color(0.036, 0.032, 0.058, 0.94), 8)
	_dungeons_view.add_child(hero_strip)

	var hs_hb: HBoxContainer = HBoxContainer.new()
	hs_hb.add_theme_constant_override("separation", 10)
	hero_strip.add_child(hs_hb)

	_dng_hero_lbl = Label.new()
	_dng_hero_lbl.add_theme_font_size_override("font_size", 12)
	_dng_hero_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.46, 1.0))
	hs_hb.add_child(_dng_hero_lbl)

	_dng_hero_xp_bar = ProgressBar.new()
	_dng_hero_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dng_hero_xp_bar.custom_minimum_size = Vector2(120, 9)
	_dng_hero_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dng_hero_xp_bar.show_percentage = false
	_style_volume_bar(_dng_hero_xp_bar)
	hs_hb.add_child(_dng_hero_xp_bar)

	# 5 Act / Dungeon Selection Cards
	var list_vb: VBoxContainer = VBoxContainer.new()
	list_vb.add_theme_constant_override("separation", 5)
	_dungeons_view.add_child(list_vb)

	_dng_cards.clear()
	_dng_card_btns.clear()
	_dng_card_badges.clear()

	for i: int in range(GameManager.DUNGEONS.size()):
		var d: Dictionary = GameManager.DUNGEONS[i]
		var act_num: int = int(d.get("act", i + 1))
		var accent: Color = d.get("accent", Color(0.84, 0.72, 0.44, 1.0))

		var card: PanelContainer = _make_section_card(Color(accent.r, accent.g, accent.b, 0.42), Color(0.04, 0.036, 0.064, 0.92), 6)
		list_vb.add_child(card)
		_dng_cards.append(card)

		var row_hb: HBoxContainer = HBoxContainer.new()
		row_hb.add_theme_constant_override("separation", 10)
		card.add_child(row_hb)

		var ico_box: PanelContainer = PanelContainer.new()
		ico_box.custom_minimum_size = Vector2(36, 36)
		var ist: StyleBoxFlat = StyleBoxFlat.new()
		ist.bg_color = Color(0.025, 0.022, 0.04, 1.0)
		ist.border_color = Color(accent.r, accent.g, accent.b, 0.58)
		ist.set_border_width_all(1)
		ist.set_corner_radius_all(6)
		ist.set_content_margin_all(3)
		ico_box.add_theme_stylebox_override("panel", ist)
		row_hb.add_child(ico_box)

		var tex: TextureRect = TextureRect.new()
		tex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var ip: String = str(d.get("icon", ""))
		var fp: String = str(d.get("fallback_icon", ""))
		if not ip.is_empty() and ResourceLoader.exists(ip):
			tex.texture = load(ip) as Texture2D
		elif not fp.is_empty() and ResourceLoader.exists(fp):
			tex.texture = load(fp) as Texture2D
		ico_box.add_child(tex)

		var text_vb: VBoxContainer = VBoxContainer.new()
		text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		text_vb.add_theme_constant_override("separation", 1)
		row_hb.add_child(text_vb)

		var title_line: HBoxContainer = HBoxContainer.new()
		title_line.add_theme_constant_override("separation", 8)
		text_vb.add_child(title_line)

		var nm_lbl: Label = Label.new()
		nm_lbl.text = "%d. %s" % [act_num, str(d.get("name", "Mazmorra"))]
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_lbl.add_theme_font_size_override("font_size", 13)
		nm_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84, 1.0))
		title_line.add_child(nm_lbl)

		var badge_lbl: Label = Label.new()
		badge_lbl.add_theme_font_size_override("font_size", 11)
		title_line.add_child(badge_lbl)
		_dng_card_badges.append(badge_lbl)

		var sub_lbl: Label = Label.new()
		sub_lbl.text = "Pisos %d-%d  •  %s  •  Jefe: %s" % [
			int(d.get("start_floor", 1)),
			int(d.get("end_floor", 10)),
			str(d.get("hazard_title", "Peligro")),
			str(d.get("boss_name", "Jefe")),
		]
		sub_lbl.add_theme_font_size_override("font_size", 11)
		sub_lbl.add_theme_color_override("font_color", Color(0.72, 0.72, 0.78, 1.0))
		text_vb.add_child(sub_lbl)

		var sel_btn: Button = Button.new()
		sel_btn.custom_minimum_size = Vector2(92, 30)
		sel_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sel_btn.focus_mode = Control.FOCUS_NONE
		sel_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		sel_btn.pressed.connect(func() -> void:
			_select_dungeon_act(act_num)
		)
		row_hb.add_child(sel_btn)
		_dng_card_btns.append(sel_btn)

	# Selected Dungeon Detail + Nightmare Toggle Card
	var detail_card: PanelContainer = _make_section_card(Color(0.68, 0.42, 0.88, 0.42), Color(0.038, 0.032, 0.062, 0.94), 9)
	_dungeons_view.add_child(detail_card)

	var det_hb: HBoxContainer = HBoxContainer.new()
	det_hb.add_theme_constant_override("separation", 10)
	detail_card.add_child(det_hb)

	var det_vb: VBoxContainer = VBoxContainer.new()
	det_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det_vb.add_theme_constant_override("separation", 2)
	det_hb.add_child(det_vb)

	_dng_detail_lbl = Label.new()
	_dng_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dng_detail_lbl.add_theme_font_size_override("font_size", 11)
	_dng_detail_lbl.add_theme_color_override("font_color", Color(0.86, 0.84, 0.82, 1.0))
	det_vb.add_child(_dng_detail_lbl)

	_dng_loot_lbl = Label.new()
	_dng_loot_lbl.add_theme_font_size_override("font_size", 11)
	_dng_loot_lbl.add_theme_color_override("font_color", Color(0.92, 0.78, 0.44, 1.0))
	det_vb.add_child(_dng_loot_lbl)

	_nightmare_btn = Button.new()
	_nightmare_btn.custom_minimum_size = Vector2(182, 36)
	_nightmare_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_nightmare_btn.focus_mode = Control.FOCUS_NONE
	_nightmare_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_nightmare_btn.pressed.connect(func() -> void:
		if GameManager.is_act_nightmare_unlocked(_preview_act):
			GameManager.set_nightmare_mode(not GameManager.nightmare_mode)
	)
	det_hb.add_child(_nightmare_btn)

	_enter_dungeon_btn = Button.new()
	_enter_dungeon_btn.custom_minimum_size = Vector2(0, 42)
	_enter_dungeon_btn.focus_mode = Control.FOCUS_NONE
	_enter_dungeon_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(_enter_dungeon_btn, Color(0.96, 0.78, 0.34, 1.0), true, 15)
	_enter_dungeon_btn.pressed.connect(func() -> void:
		_launch_preview_dungeon()
	)
	_dungeons_view.add_child(_enter_dungeon_btn)


func _select_dungeon_act(act_num: int) -> void:
	_preview_act = clampi(act_num, 1, GameManager.DUNGEONS.size())
	if _preview_act <= GameManager.highest_unlocked_act:
		GameManager.selected_dungeon_act = _preview_act
		if GameManager.nightmare_mode and not GameManager.is_act_nightmare_unlocked(_preview_act):
			GameManager.set_nightmare_mode(false)
			return
		GameManager.save_campaign_progress()
	_refresh_ui()


func _set_menu_view(view_idx: int) -> void:
	_menu_view_idx = clampi(view_idx, 0, 2)
	_showing_options = (_menu_view_idx == 1)
	if _home_view != null:
		_home_view.visible = (_menu_view_idx == 0)
	if _options_view != null:
		_options_view.visible = (_menu_view_idx == 1)
	if _dungeons_view != null:
		_dungeons_view.visible = (_menu_view_idx == 2)
	if _menu_panel != null:
		_menu_panel.custom_minimum_size.x = 636.0 if _menu_view_idx == 2 else 512.0
		var st: StyleBoxFlat = _menu_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if st != null:
			st.content_margin_top = 14.0 if _menu_view_idx == 2 else 20.0
			st.content_margin_bottom = 14.0 if _menu_view_idx == 2 else 20.0
	if _menu_margin != null:
		var vm: int = 14 if _menu_view_idx == 2 else 28
		_menu_margin.add_theme_constant_override("margin_top", vm)
		_menu_margin.add_theme_constant_override("margin_bottom", vm)
	_refresh_ui()


func _set_options_visible(show_opts: bool) -> void:
	_set_menu_view(1 if show_opts else 0)


func _refresh_ui() -> void:
	var w: Dictionary = GameManager.get_equipped_weapon()
	var weapon_name: String = str(w.get("title", "Espada del Vigía"))
	var xp_need: int = GameManager.get_xp_for_next_level()
	var xp_pct: float = 100.0 if GameManager.hero_level >= GameManager.MAX_HERO_LEVEL else clampf(float(GameManager.hero_xp) / maxf(float(xp_need), 1.0) * 100.0, 0.0, 100.0)

	if _hero_weapon_lbl != null:
		_hero_weapon_lbl.text = "Nv.%d  •  %s" % [GameManager.hero_level, weapon_name]
	if _hero_stats_lbl != null:
		var core_txt: String = "  •  Núcleos: %d" % GameManager.boss_cores if GameManager.boss_cores > 0 else ""
		_hero_stats_lbl.text = "HP %.0f  •  Ataque %.0f  •  Oro: %d%s" % [
			GameManager.max_health,
			GameManager.attack_damage,
			GameManager.gold,
			core_txt,
		]
	if _hero_xp_bar != null:
		_hero_xp_bar.value = xp_pct
	if _hero_xp_lbl != null:
		_hero_xp_lbl.text = "NV. MÁX" if GameManager.hero_level >= GameManager.MAX_HERO_LEVEL else "XP %d/%d" % [GameManager.hero_xp, xp_need]
	if _hero_weapon_icon != null:
		var ip: String = str(w.get("icon", ""))
		var fp: String = str(w.get("fallback_icon", ""))
		if not ip.is_empty() and ResourceLoader.exists(ip):
			_hero_weapon_icon.texture = load(ip) as Texture2D
		elif not fp.is_empty() and ResourceLoader.exists(fp):
			_hero_weapon_icon.texture = load(fp) as Texture2D

	var sel_act: int = clampi(GameManager.selected_dungeon_act, 1, GameManager.highest_unlocked_act)
	var sel_d: Dictionary = GameManager.get_dungeon_info(sel_act)
	var sel_nm_on: bool = GameManager.nightmare_mode and GameManager.is_act_nightmare_unlocked(sel_act)
	if _play_selected_btn != null:
		var nm_tag: String = " [PESADILLA]" if sel_nm_on else ""
		_play_selected_btn.text = "EXPLORAR: %s (PISO %d)%s" % [
			str(sel_d.get("name", "Cripta")).to_upper(),
			int(sel_d.get("start_floor", 1)),
			nm_tag,
		]

	if _continue_btn != null:
		var has_act_cp: bool = GameManager.highest_unlocked_act > 1
		_continue_btn.visible = has_act_cp and sel_act != GameManager.highest_unlocked_act
		if has_act_cp:
			var start_f: int = (GameManager.highest_unlocked_act - 1) * 10 + 1
			_continue_btn.text = "SALTO RÁPIDO A ACTO %d (PISO %d)" % [GameManager.highest_unlocked_act, start_f]

	if _dng_hero_lbl != null:
		_dng_hero_lbl.text = "Nivel Héroe: %d  •  XP %d/%d  •  Actos: %d/%d" % [
			GameManager.hero_level,
			GameManager.hero_xp,
			xp_need,
			GameManager.highest_unlocked_act,
			GameManager.DUNGEONS.size(),
		]
	if _dng_hero_xp_bar != null:
		_dng_hero_xp_bar.value = xp_pct

	for i: int in range(_dng_cards.size()):
		var d: Dictionary = GameManager.DUNGEONS[i]
		var act_num: int = int(d.get("act", i + 1))
		var min_lvl: int = int(d.get("min_level", 1))
		var max_lvl: int = int(d.get("max_rec_level", 10))
		var unlocked: bool = act_num <= GameManager.highest_unlocked_act
		var is_sel: bool = (act_num == _preview_act)
		var is_nm_ok: bool = GameManager.is_act_nightmare_unlocked(act_num)
		var accent: Color = d.get("accent", Color(0.84, 0.72, 0.44, 1.0))

		var st: StyleBoxFlat = _dng_cards[i].get_theme_stylebox("panel") as StyleBoxFlat
		if st != null:
			st.border_color = accent.lightened(0.22) if is_sel else (Color(accent.r, accent.g, accent.b, 0.34) if unlocked else Color(0.32, 0.30, 0.36, 0.40))
			st.bg_color = Color(accent.r * 0.14, accent.g * 0.12, accent.b * 0.18, 0.96) if is_sel else Color(0.038, 0.035, 0.060, 0.92 if unlocked else 0.68)
			st.set_border_width_all(2 if is_sel else 1)

		if i < _dng_card_badges.size():
			var bl: Label = _dng_card_badges[i]
			if not unlocked:
				bl.text = "BLOQUEADA (Nv.%d+)" % min_lvl
				bl.add_theme_color_override("font_color", Color(0.60, 0.56, 0.62, 1.0))
			elif GameManager.hero_level < min_lvl:
				bl.text = "¡PELIGRO! (Nv.%d-%d)" % [min_lvl, max_lvl]
				bl.add_theme_color_override("font_color", Color(0.98, 0.46, 0.34, 1.0))
			elif GameManager.hero_level > max_lvl:
				bl.text = "FÁCIL (Nv.%d-%d)" % [min_lvl, max_lvl]
				bl.add_theme_color_override("font_color", Color(0.56, 0.86, 0.96, 1.0))
			else:
				bl.text = "EQUILIBRADO (Nv.%d-%d)" % [min_lvl, max_lvl]
				bl.add_theme_color_override("font_color", Color(0.52, 0.92, 0.66, 1.0))

		if i < _dng_card_btns.size():
			var sb: Button = _dng_card_btns[i]
			if is_sel:
				sb.text = "✓ ACTIVA" if unlocked else "INSPECC."
				_style_btn(sb, accent, true, 11)
			elif not unlocked:
				sb.text = "Bloqueada"
				_style_btn(sb, Color(0.45, 0.42, 0.48, 1.0), false, 11)
			else:
				sb.text = "Pesadilla ✓" if is_nm_ok else "Elegir"
				_style_btn(sb, Color(0.84, 0.46, 0.96, 1.0) if is_nm_ok else accent, false, 11)

	var prev_d: Dictionary = GameManager.get_dungeon_info(_preview_act)
	var prev_unlocked: bool = _preview_act <= GameManager.highest_unlocked_act
	var prev_nm_unlocked: bool = GameManager.is_act_nightmare_unlocked(_preview_act)
	var prev_nm_on: bool = GameManager.nightmare_mode and prev_nm_unlocked
	if _dng_detail_lbl != null:
		_dng_detail_lbl.text = "%s: %s" % [str(prev_d.get("hazard_title", "Peligro")), str(prev_d.get("hazard_desc", ""))]
	if _dng_loot_lbl != null:
		_dng_loot_lbl.text = "Botín principal: %s  •  Modo Pesadilla: %s" % [
			str(prev_d.get("loot_hint", "Varios")),
			"ACTIVO (+65% XP, +45% Botín)" if prev_nm_on else ("Desbloqueado" if prev_nm_unlocked else "Derrota al jefe de este acto para desbloquear"),
		]
	if _nightmare_btn != null:
		_nightmare_btn.disabled = not prev_nm_unlocked
		if not prev_nm_unlocked:
			_nightmare_btn.text = "Pesadilla Bloqueada"
			_style_btn(_nightmare_btn, Color(0.45, 0.40, 0.48, 1.0), false, 12)
		elif GameManager.nightmare_mode:
			_nightmare_btn.text = "✓ MODO PESADILLA"
			_style_btn(_nightmare_btn, Color(0.92, 0.34, 0.96, 1.0), true, 12)
		else:
			_nightmare_btn.text = "Activar Pesadilla"
			_style_btn(_nightmare_btn, Color(0.76, 0.44, 0.90, 1.0), false, 12)

	if _enter_dungeon_btn != null:
		_enter_dungeon_btn.disabled = not prev_unlocked
		if not prev_unlocked:
			_enter_dungeon_btn.text = "MAZMORRA BLOQUEADA — SUPERA EL PISO %d" % ((_preview_act - 1) * 10)
			_style_btn(_enter_dungeon_btn, Color(0.48, 0.42, 0.46, 1.0), false, 13)
		else:
			var nm_sfx: String = " [MODO PESADILLA]" if prev_nm_on else ""
			_enter_dungeon_btn.text = "ENTRAR A %s (PISO %d)%s" % [
				str(prev_d.get("name", "Mazmorra")).to_upper(),
				int(prev_d.get("start_floor", 1)),
				nm_sfx,
			]
			_style_btn(_enter_dungeon_btn, prev_d.get("accent", Color(0.96, 0.78, 0.34, 1.0)), true, 14)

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


func _launch_selected_dungeon() -> void:
	var act_num: int = clampi(GameManager.selected_dungeon_act, 1, GameManager.highest_unlocked_act)
	var d: Dictionary = GameManager.get_dungeon_info(act_num)
	var start_f: int = int(d.get("start_floor", 1))
	var nm_flag: int = 1 if (GameManager.nightmare_mode and GameManager.is_act_nightmare_unlocked(act_num)) else 0
	_start_game(start_f, true, nm_flag)


func _launch_preview_dungeon() -> void:
	if _preview_act > GameManager.highest_unlocked_act:
		return
	var d: Dictionary = GameManager.get_dungeon_info(_preview_act)
	var start_f: int = int(d.get("start_floor", 1))
	var nm_flag: int = 1 if (GameManager.nightmare_mode and GameManager.is_act_nightmare_unlocked(_preview_act)) else 0
	_start_game(start_f, true, nm_flag)


func _start_game(start_floor: int, keep_gear: bool, p_nightmare: int = -1) -> void:
	GameManager.prepare_run_state(start_floor, keep_gear, p_nightmare)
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
