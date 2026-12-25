extends Node3D

@onready var camera_3d: Camera3D = $Camera3D
@onready var torch_light: OmniLight3D = $TorchLight
@onready var knight_anchor: Node3D = $KnightAnchor

var _knight_inst: Node3D = null
var _time_acc: float = 0.0
var _mode_btns: Array[Button] = []
var _mode_desc_lbl: Label = null
var _cam_btn: Button = null
var _rot_btn: Button = null
var _vol_lbl: Label = null
var _mute_btn: Button = null
var _campaign_lbl: Label = null


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameManager._set_ambient_ducked(false)
	GameManager.set_ambient_mode("crypt")

	_spawn_knight_showcase()
	_build_menu_ui()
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
		torch_light.light_energy = 2.6 + sin(_time_acc * 4.3) * 0.25 + sin(_time_acc * 9.1) * 0.12
	if camera_3d != null:
		var sway_x: float = 0.22 + sin(_time_acc * 0.45) * 0.06
		var sway_y: float = 1.78 + cos(_time_acc * 0.65) * 0.03
		camera_3d.position = Vector3(sway_x, sway_y, 4.15)
		camera_3d.look_at(Vector3(0.32, 0.96, 0.0), Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	if kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER:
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

	var bg_grad: ColorRect = ColorRect.new()
	bg_grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_grad.color = Color(0.02, 0.016, 0.03, 0.36)
	layer.add_child(bg_grad)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 44)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_right", 44)
	margin.add_theme_constant_override("margin_bottom", 28)
	layer.add_child(margin)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pstyle: StyleBoxFlat = StyleBoxFlat.new()
	pstyle.bg_color = Color(0.06, 0.052, 0.082, 0.90)
	pstyle.border_color = Color(0.76, 0.58, 0.28, 0.90)
	pstyle.set_border_width_all(2)
	pstyle.set_corner_radius_all(12)
	pstyle.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", pstyle)
	margin.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 11)
	panel.add_child(vb)

	var title: Label = Label.new()
	title.text = "DREADVAULT"
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color(0.98, 0.80, 0.36, 1.0))
	vb.add_child(title)

	var subtitle: Label = Label.new()
	subtitle.text = "CRIPTA DE LOS 50 PISOS  •  CAMPAÑA Y ARSENAL"
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", Color(0.76, 0.72, 0.66, 1.0))
	vb.add_child(subtitle)

	_campaign_lbl = Label.new()
	_campaign_lbl.add_theme_font_size_override("font_size", 13)
	_campaign_lbl.add_theme_color_override("font_color", Color(0.46, 0.88, 0.68, 1.0))
	vb.add_child(_campaign_lbl)

	var sep1: HSeparator = HSeparator.new()
	vb.add_child(sep1)

	var play_btn: Button = Button.new()
	play_btn.text = "INICIAR AVENTURA (PISO 1)"
	play_btn.custom_minimum_size = Vector2(0, 46)
	play_btn.focus_mode = Control.FOCUS_NONE
	play_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(play_btn, Color(0.96, 0.76, 0.30, 1.0), true, 16)
	play_btn.pressed.connect(func() -> void:
		_start_game(1, true)
	)
	vb.add_child(play_btn)

	if GameManager.highest_unlocked_act > 1:
		var act_row: HBoxContainer = HBoxContainer.new()
		act_row.add_theme_constant_override("separation", 8)
		vb.add_child(act_row)
		for act_n: int in range(2, GameManager.highest_unlocked_act + 1):
			var start_f: int = (act_n - 1) * 10 + 1
			var abtn: Button = Button.new()
			abtn.text = "Acto %d (P.%d)" % [act_n, start_f]
			abtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			abtn.custom_minimum_size = Vector2(0, 32)
			abtn.focus_mode = Control.FOCUS_NONE
			abtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			_style_btn(abtn, Color(0.42, 0.84, 0.96, 1.0), false, 12)
			var sf: int = start_f
			abtn.pressed.connect(func() -> void:
				_start_game(sf, true)
			)
			act_row.add_child(abtn)

	var sep2: HSeparator = HSeparator.new()
	vb.add_child(sep2)

	var mode_hdr: Label = Label.new()
	mode_hdr.text = "MODO DE MOVIMIENTO Y PUNTERÍA [M]"
	mode_hdr.add_theme_font_size_override("font_size", 13)
	mode_hdr.add_theme_color_override("font_color", Color(0.46, 0.86, 0.98, 1.0))
	vb.add_child(mode_hdr)

	var mode_row: HBoxContainer = HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 8)
	vb.add_child(mode_row)

	_mode_btns.clear()
	for i: int in range(GameManager.CONTROL_MODE_NAMES.size()):
		var m_idx: int = i
		var mb: Button = Button.new()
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
	_mode_desc_lbl.custom_minimum_size = Vector2(0, 36)
	_mode_desc_lbl.add_theme_font_size_override("font_size", 12)
	_mode_desc_lbl.add_theme_color_override("font_color", Color(0.86, 0.84, 0.78, 1.0))
	vb.add_child(_mode_desc_lbl)

	var opt_row: HBoxContainer = HBoxContainer.new()
	opt_row.add_theme_constant_override("separation", 8)
	vb.add_child(opt_row)

	_cam_btn = Button.new()
	_cam_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cam_btn.custom_minimum_size = Vector2(0, 32)
	_cam_btn.focus_mode = Control.FOCUS_NONE
	_cam_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(_cam_btn, Color(0.92, 0.76, 0.42, 1.0), false, 12)
	_cam_btn.pressed.connect(func() -> void:
		GameManager.camera_view_index = (GameManager.camera_view_index + 1) % GameManager.CAMERA_VIEW_NAMES.size()
		GameManager.save_campaign_progress()
		_refresh_ui()
	)
	opt_row.add_child(_cam_btn)

	_rot_btn = Button.new()
	_rot_btn.custom_minimum_size = Vector2(126, 32)
	_rot_btn.focus_mode = Control.FOCUS_NONE
	_rot_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(_rot_btn, Color(0.76, 0.64, 0.42, 1.0), false, 12)
	_rot_btn.pressed.connect(func() -> void:
		GameManager.camera_yaw_step = posmod(GameManager.camera_yaw_step + 1, 4)
		GameManager.save_campaign_progress()
		_refresh_ui()
	)
	opt_row.add_child(_rot_btn)

	var vol_row: HBoxContainer = HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 8)
	vb.add_child(vol_row)

	var vol_down: Button = Button.new()
	vol_down.text = "Vol -"
	vol_down.custom_minimum_size = Vector2(74, 30)
	vol_down.focus_mode = Control.FOCUS_NONE
	vol_down.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(vol_down, Color(0.72, 0.70, 0.80, 1.0), false, 12)
	vol_down.pressed.connect(func() -> void:
		GameManager.set_master_volume_percent(GameManager.master_volume_percent - 10)
	)
	vol_row.add_child(vol_down)

	_vol_lbl = Label.new()
	_vol_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vol_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vol_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_vol_lbl.add_theme_font_size_override("font_size", 13)
	vol_row.add_child(_vol_lbl)

	var vol_up: Button = Button.new()
	vol_up.text = "Vol +"
	vol_up.custom_minimum_size = Vector2(74, 30)
	vol_up.focus_mode = Control.FOCUS_NONE
	vol_up.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(vol_up, Color(0.72, 0.70, 0.80, 1.0), false, 12)
	vol_up.pressed.connect(func() -> void:
		GameManager.set_master_volume_percent(GameManager.master_volume_percent + 10)
	)
	vol_row.add_child(vol_up)

	_mute_btn = Button.new()
	_mute_btn.custom_minimum_size = Vector2(98, 30)
	_mute_btn.focus_mode = Control.FOCUS_NONE
	_mute_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(_mute_btn, Color(0.88, 0.44, 0.40, 1.0), false, 12)
	_mute_btn.pressed.connect(func() -> void:
		GameManager.set_master_volume_percent(100 if GameManager.master_volume_percent <= 0 else 0)
	)
	vol_row.add_child(_mute_btn)

	var sep3: HSeparator = HSeparator.new()
	vb.add_child(sep3)

	var hint_lbl: Label = Label.new()
	hint_lbl.text = "WASD: Mover  •  Clic/J: Atacar  •  Espacio: Dash  •  Q: Frasco  •  F/Der: Bomba  •  ESC: Pausa"
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_lbl.add_theme_font_size_override("font_size", 11)
	hint_lbl.add_theme_color_override("font_color", Color(0.68, 0.65, 0.58, 1.0))
	vb.add_child(hint_lbl)

	var quit_btn: Button = Button.new()
	quit_btn.text = "SALIR DEL JUEGO"
	quit_btn.custom_minimum_size = Vector2(0, 34)
	quit_btn.focus_mode = Control.FOCUS_NONE
	quit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(quit_btn, Color(0.68, 0.28, 0.30, 1.0), false, 13)
	quit_btn.pressed.connect(func() -> void:
		get_tree().quit()
	)
	vb.add_child(quit_btn)


func _refresh_ui() -> void:
	if _campaign_lbl != null:
		var w: Dictionary = GameManager.get_equipped_weapon()
		_campaign_lbl.text = "Acto desbloqueado: %d  •  Oro: %d  •  Arma: %s" % [
			GameManager.highest_unlocked_act,
			GameManager.gold,
			str(w.get("title", "Espada del Vigía")),
		]
	for i: int in range(_mode_btns.size()):
		var active: bool = (i == GameManager.control_mode)
		var btn: Button = _mode_btns[i]
		var rec: String = " ★" if i == GameManager.CONTROL_MODE_HADES else ""
		var prefix: String = "◆ " if active else ""
		btn.text = prefix + GameManager.CONTROL_MODE_NAMES[i] + rec
		_style_btn(btn, Color(0.96, 0.80, 0.34, 1.0) if active else Color(0.46, 0.80, 0.94, 1.0), active, 12)
	if _mode_desc_lbl != null:
		_mode_desc_lbl.text = GameManager.get_control_mode_desc()
	if _cam_btn != null:
		_cam_btn.text = "Cámara: %s [V]" % GameManager.get_camera_view_name()
	if _rot_btn != null:
		_rot_btn.text = "Giro: %d°" % (posmod(GameManager.camera_yaw_step, 4) * 90)
	if _vol_lbl != null:
		_vol_lbl.text = "Volumen: %d%%" % GameManager.master_volume_percent
	if _mute_btn != null:
		_mute_btn.text = "Activar" if GameManager.master_volume_percent <= 0 else "Silenciar"


func _start_game(start_floor: int, keep_gear: bool) -> void:
	GameManager.prepare_run_state(start_floor, keep_gear)
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


func _style_btn(btn: Button, accent: Color, highlighted: bool, font_size: int) -> void:
	var n: StyleBoxFlat = StyleBoxFlat.new()
	n.set_border_width_all(1)
	n.set_corner_radius_all(6)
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
