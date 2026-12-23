extends CanvasLayer

@onready var low_hp_vignette: ColorRect = $LowHPVignette
@onready var screen_flash_rect: ColorRect = $ScreenFlashRect
@onready var transition_rect: ColorRect = $TransitionRect

@onready var hp_bar: ProgressBar = $MarginContainer/TopLeft/HPBar
@onready var hp_label: Label = $MarginContainer/TopLeft/HPBar/HPLabel
@onready var dash_bar: ProgressBar = $MarginContainer/TopLeft/DashBar
@onready var dash_label: Label = $MarginContainer/TopLeft/DashBar/DashLabel
@onready var stats_label: Label = $MarginContainer/TopLeft/StatsLabel
@onready var shield_label: Label = $MarginContainer/TopLeft/ShieldLabel

@onready var room_label: Label = $MarginContainer/TopRight/RoomLabel
@onready var biome_label: Label = $MarginContainer/TopRight/BiomeLabel
@onready var enemies_label: Label = $MarginContainer/TopRight/EnemiesLabel

@onready var boss_bar_container: VBoxContainer = $BossBarContainer
@onready var boss_name_label: Label = $BossBarContainer/BossNameLabel
@onready var boss_hp_bar: ProgressBar = $BossBarContainer/BossHPBar

@onready var banner_panel: PanelContainer = $BannerPanel
@onready var banner_title: Label = $BannerPanel/VBox/BannerTitle
@onready var banner_subtitle: Label = $BannerPanel/VBox/BannerSubtitle

@onready var upgrade_overlay: ColorRect = $UpgradeOverlay
@onready var modal_header: Label = $UpgradeOverlay/CenterBox/VBox/Header
@onready var modal_subheader: Label = $UpgradeOverlay/CenterBox/VBox/SubHeader
@onready var cards_container: HBoxContainer = $UpgradeOverlay/CenterBox/VBox/CardsContainer
@onready var cancel_button: Button = $UpgradeOverlay/CenterBox/VBox/CancelButton

@onready var game_over_overlay: ColorRect = $GameOverOverlay
@onready var summary_label: Label = $GameOverOverlay/CenterBox/Panel/VBox/SummaryLabel
@onready var restart_button: Button = $GameOverOverlay/CenterBox/Panel/VBox/RestartButton

@onready var victory_overlay: ColorRect = $VictoryOverlay
@onready var victory_summary: Label = $VictoryOverlay/CenterBox/Panel/VBox/SummaryLabel
@onready var endless_button: Button = $VictoryOverlay/CenterBox/Panel/VBox/ButtonsRow/EndlessButton
@onready var new_run_button: Button = $VictoryOverlay/CenterBox/Panel/VBox/ButtonsRow/NewRunButton

var _current_options: Array[Dictionary] = []
var _is_shrine_modal: bool = false
var _banner_tween: Tween = null
var _flash_tween: Tween = null
var _transition_tween: Tween = null
var _target_hp: float = 100.0
var _target_boss_hp: float = 100.0
var _vignette_time: float = 0.0
var _banner_base_y: float = 74.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	upgrade_overlay.visible = false
	game_over_overlay.visible = false
	victory_overlay.visible = false
	boss_bar_container.visible = false
	banner_panel.modulate.a = 0.0
	_banner_base_y = banner_panel.position.y

	restart_button.pressed.connect(_on_restart_pressed)
	new_run_button.pressed.connect(_on_restart_pressed)
	endless_button.pressed.connect(_on_endless_pressed)
	cancel_button.pressed.connect(_on_cancel_shrine)

	GameManager.stats_changed.connect(_refresh_stats)
	GameManager.room_changed.connect(_on_room_changed)
	GameManager.enemies_count_changed.connect(_on_enemies_changed)
	GameManager.dash_cooldown_changed.connect(_on_dash_changed)
	GameManager.banner_requested.connect(_show_banner)
	GameManager.upgrade_selection_requested.connect(_show_upgrade_cards)
	GameManager.shrine_selection_requested.connect(_show_shrine_cards)
	GameManager.game_over_triggered.connect(_show_game_over)
	GameManager.victory_triggered.connect(_show_victory)
	GameManager.run_restarted.connect(_on_run_restarted)
	GameManager.boss_spawned.connect(_on_boss_spawned)
	GameManager.boss_hp_changed.connect(_on_boss_hp_changed)
	GameManager.boss_defeated.connect(_on_boss_defeated)
	GameManager.screen_flash_requested.connect(_on_screen_flash)

	_refresh_stats()
	hp_bar.value = _target_hp
	_on_room_changed(GameManager.current_room_depth)
	_on_enemies_changed(GameManager.enemies_remaining)


func _process(delta: float) -> void:
	# Smooth trailing interpolation for HP & Boss HP bars
	var smooth_w: float = clampf(delta * 10.0, 0.0, 1.0)
	hp_bar.value = lerpf(hp_bar.value, _target_hp, smooth_w)
	if boss_bar_container.visible:
		boss_hp_bar.value = lerpf(boss_hp_bar.value, _target_boss_hp, smooth_w)

	# Low HP danger heartbeat vignette (< 30% HP)
	var hp_ratio: float = GameManager.current_health / maxf(GameManager.max_health, 1.0)
	if hp_ratio < 0.30 and not GameManager.is_game_over and GameManager.current_health > 0.0:
		_vignette_time += delta * 5.2
		var danger_strength: float = (0.30 - hp_ratio) / 0.30
		var pulse_a: float = (0.09 + (sin(_vignette_time) * 0.5 + 0.5) * 0.14) * clampf(danger_strength + 0.35, 0.35, 1.0)
		low_hp_vignette.color.a = lerpf(low_hp_vignette.color.a, pulse_a, clampf(delta * 8.0, 0.0, 1.0))
		hp_label.modulate = Color(1.0, 0.65 + sin(_vignette_time) * 0.25, 0.65 + sin(_vignette_time) * 0.25, 1.0)
	else:
		low_hp_vignette.color.a = lerpf(low_hp_vignette.color.a, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		hp_label.modulate = Color.WHITE


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return

	if upgrade_overlay.visible:
		if kev.keycode == KEY_1 and _current_options.size() >= 1:
			_pick_option(_current_options[0]["id"] as String)
		elif kev.keycode == KEY_2 and _current_options.size() >= 2:
			_pick_option(_current_options[1]["id"] as String)
		elif kev.keycode == KEY_3 and _current_options.size() >= 3:
			_pick_option(_current_options[2]["id"] as String)
		elif kev.keycode == KEY_ESCAPE and _is_shrine_modal:
			_on_cancel_shrine()
	elif (game_over_overlay.visible or victory_overlay.visible) and kev.keycode == KEY_R:
		_on_restart_pressed()


func _refresh_stats() -> void:
	hp_bar.max_value = GameManager.max_health
	_target_hp = GameManager.current_health
	hp_label.text = "VIDA  %d / %d" % [int(roundf(GameManager.current_health)), int(roundf(GameManager.max_health))]
	stats_label.text = "DMG: %.0f | VEL: %.1f | CRIT: %d%% | ROBO: +%.0f" % [
		GameManager.attack_damage,
		GameManager.move_speed,
		int(roundf(GameManager.crit_chance * 100.0)),
		GameManager.lifesteal_on_kill
	]
	shield_label.visible = GameManager.room_shield_active


func _on_screen_flash(color: Color, intensity: float) -> void:
	if screen_flash_rect == null:
		return
	if _flash_tween != null and _flash_tween.is_running():
		_flash_tween.kill()
	screen_flash_rect.color = Color(color.r, color.g, color.b, clampf(intensity, 0.0, 0.65))
	_flash_tween = create_tween()
	_flash_tween.tween_property(screen_flash_rect, "color:a", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _play_floor_transition_reveal() -> void:
	if transition_rect == null:
		return
	if _transition_tween != null and _transition_tween.is_running():
		_transition_tween.kill()
	transition_rect.color = Color(0.02, 0.015, 0.03, 0.85)
	_transition_tween = create_tween()
	_transition_tween.tween_property(transition_rect, "color:a", 0.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_room_changed(depth: int) -> void:
	if depth <= GameManager.MAX_CAMPAIGN_FLOOR:
		room_label.text = "PISO %d / %d" % [depth, GameManager.MAX_CAMPAIGN_FLOOR]
	else:
		room_label.text = "PISO %d (INFINITO)" % depth
	var biome: Dictionary = GameManager.get_biome_data(depth)
	biome_label.text = "Acto %d — %s" % [biome["act"] as int, biome["name"] as String]
	_play_floor_transition_reveal()


func _on_enemies_changed(remaining: int) -> void:
	if remaining > 0:
		enemies_label.text = "ENEMIGOS: %d" % remaining
		enemies_label.modulate = Color(0.92, 0.36, 0.28, 1.0)
	else:
		enemies_label.text = "PUERTA DESBLOQUEADA"
		enemies_label.modulate = Color(0.36, 0.88, 0.62, 1.0)


func _on_dash_changed(ready_ratio: float) -> void:
	dash_bar.value = ready_ratio * 100.0
	dash_label.text = "DASH LISTO [ESPACIO]" if ready_ratio >= 0.999 else "RECARGANDO DASH..."


func _on_boss_spawned(boss_name: String, max_hp: float) -> void:
	boss_name_label.text = boss_name
	boss_hp_bar.max_value = max_hp
	boss_hp_bar.value = max_hp
	_target_boss_hp = max_hp
	boss_bar_container.visible = true


func _on_boss_hp_changed(current_hp: float, max_hp: float, phase_two: bool) -> void:
	boss_hp_bar.max_value = max_hp
	_target_boss_hp = current_hp
	if phase_two and not boss_name_label.text.ends_with(" [FASE II]"):
		boss_name_label.text += " [FASE II]"


func _on_boss_defeated() -> void:
	boss_bar_container.visible = false


func _show_banner(title: String, subtitle: String) -> void:
	banner_title.text = title
	banner_subtitle.text = subtitle
	if _banner_tween != null and _banner_tween.is_running():
		_banner_tween.kill()
	banner_panel.modulate.a = 0.0
	banner_panel.position.y = _banner_base_y - 16.0
	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(banner_panel, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_property(banner_panel, "position:y", _banner_base_y, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.chain().tween_interval(2.3)
	_banner_tween.chain().tween_property(banner_panel, "modulate:a", 0.0, 0.45)


func _show_upgrade_cards(options: Array[Dictionary], is_epic: bool) -> void:
	_is_shrine_modal = false
	_current_options = options
	cancel_button.visible = false
	modal_header.text = "RELIQUIA REAL" if is_epic else "ELIGE UNA RELIQUIA"
	modal_header.modulate = Color(1.0, 0.82, 0.30, 1.0) if is_epic else Color(0.95, 0.80, 0.48, 1.0)
	modal_subheader.visible = false
	_populate_cards(options, false)
	upgrade_overlay.visible = true


func _show_shrine_cards(pacts: Array[Dictionary]) -> void:
	_is_shrine_modal = true
	_current_options = pacts
	cancel_button.visible = true
	modal_header.text = "ALTAR DE SANGRE"
	modal_header.modulate = Color(1.0, 0.32, 0.32, 1.0)
	modal_subheader.visible = false
	_populate_cards(pacts, true)
	upgrade_overlay.visible = true


func _populate_cards(options: Array[Dictionary], is_shrine: bool) -> void:
	for child: Node in cards_container.get_children():
		child.queue_free()

	for i: int in range(options.size()):
		var opt: Dictionary = options[i]
		var card: Button = _build_card(opt, i + 1, is_shrine, i)
		cards_container.add_child(card)


func _build_card(opt: Dictionary, hotkey_num: int, is_shrine: bool, index: int) -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(248, 336)
	btn.pivot_offset = Vector2(124.0, 168.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var accent: Color = opt["accent"] as Color
	var normal_style: StyleBoxFlat = StyleBoxFlat.new()
	normal_style.bg_color = Color(0.08, 0.065, 0.105, 0.97)
	normal_style.border_color = accent.darkened(0.12)
	normal_style.set_border_width_all(2)
	normal_style.set_corner_radius_all(10)
	normal_style.shadow_color = Color(accent.r, accent.g, accent.b, 0.22)
	normal_style.shadow_size = 10
	normal_style.set_content_margin_all(0)

	var hover_style: StyleBoxFlat = normal_style.duplicate() as StyleBoxFlat
	hover_style.bg_color = Color(0.14, 0.11, 0.18, 0.99)
	hover_style.border_color = accent.lightened(0.28)
	hover_style.set_border_width_all(3)
	hover_style.shadow_color = Color(accent.r, accent.g, accent.b, 0.55)
	hover_style.shadow_size = 18

	btn.add_theme_stylebox_override("normal", normal_style)
	btn.add_theme_stylebox_override("hover", hover_style)
	btn.add_theme_stylebox_override("pressed", hover_style)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	btn.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	# --- Top bar: hotkey pill + rarity/cost pill ---
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_bar)

	var key_badge: PanelContainer = PanelContainer.new()
	key_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key_style: StyleBoxFlat = StyleBoxFlat.new()
	key_style.bg_color = Color(accent.r, accent.g, accent.b, 0.24)
	key_style.border_color = accent
	key_style.set_border_width_all(1)
	key_style.set_corner_radius_all(5)
	key_style.set_content_margin_all(4)
	key_style.content_margin_left = 8.0
	key_style.content_margin_right = 8.0
	key_badge.add_theme_stylebox_override("panel", key_style)
	top_bar.add_child(key_badge)

	var key_lbl: Label = Label.new()
	key_lbl.text = "%d" % hotkey_num
	key_lbl.add_theme_font_size_override("font_size", 13)
	key_lbl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.90, 1.0))
	key_badge.add_child(key_lbl)

	var badge_text: String = (opt["cost"] as String) if is_shrine else (opt["rarity"] as String)
	var tag_lbl: Label = Label.new()
	tag_lbl.text = badge_text
	tag_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag_lbl.add_theme_font_size_override("font_size", 12)
	tag_lbl.add_theme_color_override("font_color", accent.lightened(0.22))
	top_bar.add_child(tag_lbl)

	# --- Framed square relic artwork ---
	var art_center: CenterContainer = CenterContainer.new()
	art_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(art_center)

	var art_frame: PanelContainer = PanelContainer.new()
	art_frame.custom_minimum_size = Vector2(166, 166)
	art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_style: StyleBoxFlat = StyleBoxFlat.new()
	frame_style.bg_color = Color(0.03, 0.025, 0.045, 1.0)
	frame_style.border_color = accent.lightened(0.08)
	frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(8)
	frame_style.shadow_color = Color(accent.r, accent.g, accent.b, 0.35)
	frame_style.shadow_size = 8
	frame_style.set_content_margin_all(4)
	art_frame.add_theme_stylebox_override("panel", frame_style)
	art_center.add_child(art_frame)

	var icon_rect: TextureRect = TextureRect.new()
	icon_rect.custom_minimum_size = Vector2(154, 154)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon_path: String = opt.get("icon", "") as String
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		icon_rect.texture = load(icon_path) as Texture2D
	art_frame.add_child(icon_rect)

	# --- Relic Title ---
	var title_lbl: Label = Label.new()
	title_lbl.text = opt["title"] as String
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86, 1.0))
	vbox.add_child(title_lbl)

	# --- Compact visual stat pills ---
	var stats_box: VBoxContainer = VBoxContainer.new()
	stats_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_box.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_box.add_theme_constant_override("separation", 5)
	vbox.add_child(stats_box)

	var raw_stats: Variant = opt.get("stats", [])
	var stat_list: Array = raw_stats as Array if raw_stats is Array else []
	for stat_item: Variant in stat_list:
		var pill: PanelContainer = PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pill_style: StyleBoxFlat = StyleBoxFlat.new()
		pill_style.bg_color = Color(accent.r, accent.g, accent.b, 0.16)
		pill_style.border_color = Color(accent.r, accent.g, accent.b, 0.55)
		pill_style.set_border_width_all(1)
		pill_style.set_corner_radius_all(12)
		pill_style.content_margin_left = 10.0
		pill_style.content_margin_right = 10.0
		pill_style.content_margin_top = 4.0
		pill_style.content_margin_bottom = 4.0
		pill.add_theme_stylebox_override("panel", pill_style)
		stats_box.add_child(pill)

		var stat_lbl: Label = Label.new()
		stat_lbl.text = str(stat_item)
		stat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stat_lbl.add_theme_font_size_override("font_size", 13)
		stat_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.92, 1.0))
		pill.add_child(stat_lbl)

	# --- Hover lift & staggered pop-in animation (works while paused) ---
	btn.mouse_entered.connect(func() -> void:
		GameManager.play_sfx("card_hover", 0.06)
		var tw_h: Tween = btn.create_tween()
		tw_h.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw_h.tween_property(btn, "scale", Vector2(1.06, 1.06), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)
	btn.mouse_exited.connect(func() -> void:
		var tw_e: Tween = btn.create_tween()
		tw_e.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw_e.tween_property(btn, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)

	btn.scale = Vector2(0.84, 0.84)
	btn.modulate.a = 0.0
	var tw_in: Tween = btn.create_tween()
	tw_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_in.set_parallel(true)
	tw_in.tween_property(btn, "scale", Vector2.ONE, 0.24).set_delay(float(index) * 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(btn, "modulate:a", 1.0, 0.20).set_delay(float(index) * 0.06)

	var opt_id: String = opt["id"] as String
	btn.pressed.connect(func() -> void: _pick_option(opt_id))
	return btn


func _pick_option(opt_id: String) -> void:
	upgrade_overlay.visible = false
	_current_options.clear()
	if _is_shrine_modal:
		GameManager.apply_shrine_pact(opt_id)
	else:
		GameManager.apply_upgrade(opt_id)


func _on_cancel_shrine() -> void:
	upgrade_overlay.visible = false
	_current_options.clear()
	GameManager.cancel_shrine()


func _show_game_over() -> void:
	upgrade_overlay.visible = false
	victory_overlay.visible = false
	boss_bar_container.visible = false
	var upgrades_count: int = GameManager.upgrades_collected.size()
	summary_label.text = "Piso alcanzado: %d / %d\nEnemigos derrotados: %d  |  Jefes vencidos: %d\nReliquias recolectadas: %d" % [
		GameManager.current_room_depth,
		GameManager.MAX_CAMPAIGN_FLOOR,
		GameManager.enemies_killed,
		GameManager.bosses_defeated,
		upgrades_count
	]
	game_over_overlay.visible = true


func _show_victory() -> void:
	upgrade_overlay.visible = false
	boss_bar_container.visible = false
	victory_summary.text = "¡El Soberano del Piso 50 ha caído!\nEnemigos derrotados: %d  |  Jefes vencidos: %d\nReliquias obtenidas: %d" % [
		GameManager.enemies_killed,
		GameManager.bosses_defeated,
		GameManager.upgrades_collected.size()
	]
	victory_overlay.visible = true


func _on_endless_pressed() -> void:
	victory_overlay.visible = false
	GameManager.continue_endless_mode()


func _on_restart_pressed() -> void:
	game_over_overlay.visible = false
	victory_overlay.visible = false
	upgrade_overlay.visible = false
	boss_bar_container.visible = false
	GameManager.reset_run()


func _on_run_restarted() -> void:
	game_over_overlay.visible = false
	victory_overlay.visible = false
	upgrade_overlay.visible = false
	boss_bar_container.visible = false
	_refresh_stats()
	hp_bar.value = _target_hp
	_play_floor_transition_reveal()
