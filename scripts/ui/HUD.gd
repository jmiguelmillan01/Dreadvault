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
var _is_replace_modal: bool = false
var _banner_tween: Tween = null
var _flash_tween: Tween = null
var _transition_tween: Tween = null
var _target_hp: float = 100.0
var _target_boss_hp: float = 100.0
var _vignette_time: float = 0.0
var _banner_base_y: float = 74.0

var _campaign_strip: VBoxContainer = null
var _gold_lbl: Label = null
var _flask_lbl: Label = null
var _flask_icon_rect: TextureRect = null
var _loot_lbl: Label = null
var _weapon_lbl: Label = null
var _weapon_icon_rect: TextureRect = null
var _chamber_lbl: Label = null

var _shop_overlay: ColorRect = null
var _shop_content: VBoxContainer = null
var _shop_stock: Array[Dictionary] = []
var _shop_stock_floor: int = -1
var _shop_tab: int = 0
var _act_retry_box: HBoxContainer = null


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
	GameManager.economy_changed.connect(_refresh_stats)
	GameManager.room_changed.connect(_on_room_changed)
	GameManager.chamber_changed.connect(_on_chamber_changed)
	GameManager.enemies_count_changed.connect(_on_enemies_changed)
	GameManager.dash_cooldown_changed.connect(_on_dash_changed)
	GameManager.banner_requested.connect(_show_banner)
	GameManager.upgrade_selection_requested.connect(_show_upgrade_cards)
	GameManager.relic_replace_requested.connect(_show_relic_replace_cards)
	GameManager.shrine_selection_requested.connect(_show_shrine_cards)
	GameManager.shop_requested.connect(_open_shop_modal)
	GameManager.game_over_triggered.connect(_show_game_over)
	GameManager.victory_triggered.connect(_show_victory)
	GameManager.run_restarted.connect(_on_run_restarted)
	GameManager.boss_spawned.connect(_on_boss_spawned)
	GameManager.boss_hp_changed.connect(_on_boss_hp_changed)
	GameManager.boss_defeated.connect(_on_boss_defeated)
	GameManager.screen_flash_requested.connect(_on_screen_flash)

	_build_campaign_hud_widgets()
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

	if _shop_overlay != null and _shop_overlay.visible:
		if kev.keycode == KEY_ESCAPE:
			_close_shop_modal()
		elif kev.keycode == KEY_1:
			_shop_tab = 0
			_rebuild_shop_contents()
		elif kev.keycode == KEY_2:
			_shop_tab = 1
			_rebuild_shop_contents()
		elif kev.keycode == KEY_3:
			_shop_tab = 2
			_rebuild_shop_contents()
		return

	if upgrade_overlay.visible:
		if _is_replace_modal:
			if kev.keycode == KEY_ESCAPE:
				_on_cancel_shrine()
			return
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
	stats_label.text = "DMG: %.0f | VEL: %.1f | CRIT: %d%% | RELIQ: %d/%d" % [
		GameManager.attack_damage,
		GameManager.move_speed,
		int(roundf(GameManager.crit_chance * 100.0)),
		GameManager.active_relics.size(),
		GameManager.MAX_RELIC_SLOTS,
	]
	shield_label.visible = GameManager.room_shield_active

	if _gold_lbl != null:
		var core_txt: String = "  |  Núcleos: %d" % GameManager.boss_cores if GameManager.boss_cores > 0 else ""
		_gold_lbl.text = "ORO: %d%s" % [GameManager.gold, core_txt]
	if _flask_lbl != null:
		_flask_lbl.text = "FRASCO [Q]: %d/%d" % [GameManager.flask_charges, GameManager.MAX_FLASKS]
		_flask_lbl.modulate = Color(0.98, 0.45, 0.48, 1.0) if GameManager.flask_charges > 0 else Color(0.55, 0.50, 0.52, 1.0)
	if _loot_lbl != null:
		var cnt: int = GameManager.get_loot_total_count()
		var val: int = GameManager.get_loot_total_value()
		_loot_lbl.text = "Botín: %d obj (+%d Oro)" % [cnt, val] if cnt > 0 else "Botín: 0 obj"
		_loot_lbl.modulate = Color(0.45, 0.95, 0.60, 1.0) if cnt > 0 else Color(0.68, 0.64, 0.58, 1.0)
	if _weapon_lbl != null:
		var w: Dictionary = GameManager.get_equipped_weapon()
		var lvl: int = GameManager.get_weapon_level()
		var lvl_str: String = " +%d" % lvl if lvl > 0 else ""
		_weapon_lbl.text = "%s%s" % [str(w["title"]), lvl_str]
		var w_icon_p: String = str(w.get("icon", ""))
		if _weapon_icon_rect != null and not w_icon_p.is_empty() and ResourceLoader.exists(w_icon_p):
			_weapon_icon_rect.texture = load(w_icon_p) as Texture2D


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


func _on_chamber_changed(cur: int, total: int) -> void:
	if _chamber_lbl == null:
		return
	if GameManager.is_merchant_floor():
		_chamber_lbl.text = "SANTUARIO DEL MERCADER"
		_chamber_lbl.modulate = Color(1.0, 0.82, 0.36, 1.0)
	elif total > 1:
		_chamber_lbl.text = "CÁMARA %d / %d" % [cur, total]
		_chamber_lbl.modulate = Color(0.76, 0.86, 0.96, 1.0)
	else:
		_chamber_lbl.text = "CÁMARA ÚNICA"
		_chamber_lbl.modulate = Color(0.84, 0.72, 0.64, 1.0)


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
	_is_replace_modal = false
	_current_options = options
	cancel_button.visible = false
	modal_header.text = "RELIQUIA REAL" if is_epic else "ELIGE UNA RELIQUIA"
	modal_header.modulate = Color(1.0, 0.82, 0.30, 1.0) if is_epic else Color(0.95, 0.80, 0.48, 1.0)
	modal_subheader.visible = true
	modal_subheader.text = "Ranuras activas: %d / %d" % [GameManager.active_relics.size(), GameManager.MAX_RELIC_SLOTS]
	_populate_cards(options, false)
	upgrade_overlay.visible = true


func _show_relic_replace_cards(new_upgrade: Dictionary, active: Array[Dictionary]) -> void:
	_is_shrine_modal = false
	_is_replace_modal = true
	_current_options = active
	cancel_button.visible = true
	cancel_button.text = "Descartar nueva (+25 Oro) [ESC]"
	modal_header.text = "RANURAS LLENAS (%d/%d) — REEMPLAZAR POR: %s" % [active.size(), GameManager.MAX_RELIC_SLOTS, str(new_upgrade["title"]).to_upper()]
	modal_header.modulate = Color(1.0, 0.66, 0.26, 1.0)
	modal_subheader.visible = true
	modal_subheader.text = "Haz clic en una reliquia equipada para sustituirla"
	for child: Node in cards_container.get_children():
		child.queue_free()
	for i: int in range(active.size()):
		var opt: Dictionary = active[i]
		var btn: Button = _build_card(opt, i + 1, false, i)
		btn.custom_minimum_size = Vector2(180, 275)
		btn.pivot_offset = Vector2(90, 137)
		for conn: Dictionary in btn.pressed.get_connections():
			btn.pressed.disconnect(conn["callable"] as Callable)
		var idx: int = i
		btn.pressed.connect(func() -> void:
			upgrade_overlay.visible = false
			_is_replace_modal = false
			_current_options.clear()
			GameManager.replace_relic_at(idx)
		)
		cards_container.add_child(btn)
	upgrade_overlay.visible = true


func _show_shrine_cards(pacts: Array[Dictionary]) -> void:
	_is_shrine_modal = true
	_is_replace_modal = false
	_current_options = pacts
	cancel_button.visible = true
	cancel_button.text = "Rechazar Altar [ESC]"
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

	var art_frame: PanelContainer = _make_framed_icon(opt.get("icon", "") as String, 166, accent, 8)
	art_center.add_child(art_frame)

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
		stats_box.add_child(_make_stat_pill(str(stat_item), accent, 13, false))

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
	if _is_replace_modal:
		_is_replace_modal = false
		GameManager.discard_pending_relic()
	else:
		GameManager.cancel_shrine()


func _show_game_over() -> void:
	upgrade_overlay.visible = false
	victory_overlay.visible = false
	boss_bar_container.visible = false
	if _shop_overlay != null:
		_shop_overlay.visible = false
	var upgrades_count: int = GameManager.upgrades_collected.size()
	summary_label.text = "Piso alcanzado: %d / %d\nEnemigos derrotados: %d  |  Jefes vencidos: %d\nOro guardado: %d  |  Acto máximo: %d" % [
		GameManager.current_room_depth,
		GameManager.MAX_CAMPAIGN_FLOOR,
		GameManager.enemies_killed,
		GameManager.bosses_defeated,
		GameManager.gold,
		GameManager.highest_unlocked_act,
	]
	_refresh_act_retry_buttons()
	game_over_overlay.visible = true


func _show_victory() -> void:
	upgrade_overlay.visible = false
	boss_bar_container.visible = false
	if _shop_overlay != null:
		_shop_overlay.visible = false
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
	if _shop_overlay != null:
		_shop_overlay.visible = false
	GameManager.reset_run(1, true)


func _on_run_restarted() -> void:
	game_over_overlay.visible = false
	victory_overlay.visible = false
	upgrade_overlay.visible = false
	boss_bar_container.visible = false
	if _shop_overlay != null:
		_shop_overlay.visible = false
	_shop_stock_floor = -1
	_refresh_stats()
	hp_bar.value = _target_hp
	_play_floor_transition_reveal()


# =============================================================================
# Campaign HUD Widgets, Relic/Weapon/Merchant Shop UI & Act Checkpoints
# =============================================================================

func _build_campaign_hud_widgets() -> void:
	var top_left: VBoxContainer = $MarginContainer/TopLeft
	_campaign_strip = VBoxContainer.new()
	_campaign_strip.add_theme_constant_override("separation", 4)
	top_left.add_child(_campaign_strip)

	var row_gold: HBoxContainer = HBoxContainer.new()
	row_gold.add_theme_constant_override("separation", 14)
	_campaign_strip.add_child(row_gold)

	_gold_lbl = Label.new()
	_gold_lbl.add_theme_font_size_override("font_size", 14)
	_gold_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.30, 1.0))
	row_gold.add_child(_gold_lbl)

	var flask_row: HBoxContainer = HBoxContainer.new()
	flask_row.add_theme_constant_override("separation", 5)
	row_gold.add_child(flask_row)

	_flask_icon_rect = TextureRect.new()
	_flask_icon_rect.custom_minimum_size = Vector2(20, 20)
	_flask_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flask_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists("res://assets/icons/shop/icon_blood_flask.png"):
		_flask_icon_rect.texture = load("res://assets/icons/shop/icon_blood_flask.png") as Texture2D
	flask_row.add_child(_flask_icon_rect)

	_flask_lbl = Label.new()
	_flask_lbl.add_theme_font_size_override("font_size", 13)
	flask_row.add_child(_flask_lbl)

	_loot_lbl = Label.new()
	_loot_lbl.add_theme_font_size_override("font_size", 12)
	_campaign_strip.add_child(_loot_lbl)

	var w_row: HBoxContainer = HBoxContainer.new()
	w_row.add_theme_constant_override("separation", 6)
	_campaign_strip.add_child(w_row)

	_weapon_icon_rect = TextureRect.new()
	_weapon_icon_rect.custom_minimum_size = Vector2(22, 22)
	_weapon_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_weapon_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	w_row.add_child(_weapon_icon_rect)

	_weapon_lbl = Label.new()
	_weapon_lbl.add_theme_font_size_override("font_size", 13)
	_weapon_lbl.add_theme_color_override("font_color", Color(0.92, 0.88, 0.82, 1.0))
	w_row.add_child(_weapon_lbl)

	var top_right: VBoxContainer = $MarginContainer/TopRight
	_chamber_lbl = Label.new()
	_chamber_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_chamber_lbl.add_theme_font_size_override("font_size", 13)
	top_right.add_child(_chamber_lbl)

	var go_vbox: VBoxContainer = $GameOverOverlay/CenterBox/Panel/VBox
	_act_retry_box = HBoxContainer.new()
	_act_retry_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_act_retry_box.add_theme_constant_override("separation", 8)
	go_vbox.add_child(_act_retry_box)


func _refresh_act_retry_buttons() -> void:
	if _act_retry_box == null:
		return
	for c: Node in _act_retry_box.get_children():
		c.queue_free()
	if GameManager.highest_unlocked_act <= 1:
		return
	for act_n: int in range(2, GameManager.highest_unlocked_act + 1):
		var start_f: int = (act_n - 1) * 10 + 1
		var btn: Button = Button.new()
		btn.text = "Acto %d (Piso %d)" % [act_n, start_f]
		btn.focus_mode = Control.FOCUS_NONE
		var sf: int = start_f
		btn.pressed.connect(func() -> void:
			game_over_overlay.visible = false
			GameManager.reset_run(sf, true)
		)
		_act_retry_box.add_child(btn)


func _make_framed_icon(icon_path: String, box_size: int, accent: Color, corner_r: int = 8) -> PanelContainer:
	var art_frame: PanelContainer = PanelContainer.new()
	art_frame.custom_minimum_size = Vector2(box_size, box_size)
	art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_style: StyleBoxFlat = StyleBoxFlat.new()
	frame_style.bg_color = Color(0.03, 0.025, 0.045, 1.0)
	frame_style.border_color = accent.lightened(0.08)
	frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(corner_r)
	frame_style.shadow_color = Color(accent.r, accent.g, accent.b, 0.32)
	frame_style.shadow_size = 7
	frame_style.set_content_margin_all(5)
	art_frame.add_theme_stylebox_override("panel", frame_style)

	var icon_rect: TextureRect = TextureRect.new()
	icon_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icon_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		icon_rect.texture = load(icon_path) as Texture2D
	art_frame.add_child(icon_rect)
	return art_frame


func _make_stat_pill(text: String, accent: Color, font_size: int = 13, auto_negative_red: bool = false) -> PanelContainer:
	var tone: Color = Color(0.95, 0.36, 0.38, 1.0) if (auto_negative_red and text.begins_with("-")) else accent
	var pill: PanelContainer = PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill_style: StyleBoxFlat = StyleBoxFlat.new()
	pill_style.bg_color = Color(tone.r, tone.g, tone.b, 0.16)
	pill_style.border_color = Color(tone.r, tone.g, tone.b, 0.56)
	pill_style.set_border_width_all(1)
	pill_style.set_corner_radius_all(11)
	pill_style.content_margin_left = 9.0
	pill_style.content_margin_right = 9.0
	pill_style.content_margin_top = 3.0
	pill_style.content_margin_bottom = 3.0
	pill.add_theme_stylebox_override("panel", pill_style)

	var stat_lbl: Label = Label.new()
	stat_lbl.text = text
	stat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stat_lbl.add_theme_font_size_override("font_size", font_size)
	stat_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.92, 1.0))
	pill.add_child(stat_lbl)
	return pill


func _open_shop_modal() -> void:
	if _shop_overlay == null:
		_create_shop_overlay()
	if _shop_stock_floor != GameManager.current_room_depth:
		_shop_stock_floor = GameManager.current_room_depth
		_shop_stock = GameManager.roll_shop_relics()
		_shop_tab = 0
	_rebuild_shop_contents()
	_shop_overlay.visible = true


func _close_shop_modal() -> void:
	if _shop_overlay != null:
		_shop_overlay.visible = false
	GameManager.close_shop()


func _create_shop_overlay() -> void:
	_shop_overlay = ColorRect.new()
	_shop_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shop_overlay.color = Color(0.02, 0.015, 0.03, 0.86)
	_shop_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_shop_overlay)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shop_overlay.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(1040, 616)
	var pstyle: StyleBoxFlat = StyleBoxFlat.new()
	pstyle.bg_color = Color(0.055, 0.048, 0.08, 0.985)
	pstyle.border_color = Color(0.76, 0.56, 0.24, 1.0)
	pstyle.set_border_width_all(2)
	pstyle.set_corner_radius_all(12)
	pstyle.shadow_color = Color(0.0, 0.0, 0.0, 0.72)
	pstyle.shadow_size = 24
	pstyle.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", pstyle)
	center.add_child(panel)

	_shop_content = VBoxContainer.new()
	_shop_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shop_content.add_theme_constant_override("separation", 10)
	panel.add_child(_shop_content)


func _rebuild_shop_contents() -> void:
	if _shop_content == null:
		return
	for c: Node in _shop_content.get_children():
		c.queue_free()

	# --- 1. Header Bar: Title + Visual Wallet Pills + Quick Sell + Close ---
	var header: HBoxContainer = HBoxContainer.new()
	header.custom_minimum_size = Vector2(0, 40)
	header.add_theme_constant_override("separation", 10)
	_shop_content.add_child(header)

	var h_title: Label = Label.new()
	h_title.text = "MERCADER ERRANTE"
	h_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h_title.add_theme_font_size_override("font_size", 22)
	h_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.34, 1.0))
	header.add_child(h_title)

	header.add_child(_make_wallet_pill("ORO: %d" % GameManager.gold, "", Color(1.0, 0.80, 0.28, 1.0)))
	header.add_child(_make_wallet_pill(
		"×%d" % GameManager.boss_cores,
		"res://assets/icons/loot/loot_boss_heart.png",
		Color(0.92, 0.32, 0.42, 1.0) if GameManager.boss_cores > 0 else Color(0.46, 0.42, 0.48, 1.0)
	))
	header.add_child(_make_wallet_pill(
		"%d/%d" % [GameManager.flask_charges, GameManager.MAX_FLASKS],
		"res://assets/icons/shop/icon_blood_flask.png",
		Color(0.92, 0.24, 0.28, 1.0)
	))

	var sell_val: int = GameManager.get_loot_total_value()
	if sell_val > 0:
		var q_sell: Button = Button.new()
		q_sell.text = "Vender Botín (+%d)" % sell_val
		q_sell.custom_minimum_size = Vector2(0, 34)
		q_sell.focus_mode = Control.FOCUS_NONE
		q_sell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_style_shop_btn(q_sell, Color(0.26, 0.84, 0.48, 1.0), false, false)
		q_sell.pressed.connect(func() -> void:
			if GameManager.sell_all_loot() > 0:
				_rebuild_shop_contents()
		)
		header.add_child(q_sell)

	var close_btn: Button = Button.new()
	close_btn.text = "Cerrar [ESC]"
	close_btn.custom_minimum_size = Vector2(108, 34)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(close_btn, Color(0.72, 0.42, 0.42, 1.0), false, false)
	close_btn.pressed.connect(_close_shop_modal)
	header.add_child(close_btn)

	# --- 2. Thin Gold Divider & Visual Category Tabs ---
	var sep: HSeparator = HSeparator.new()
	var sep_st: StyleBoxLine = StyleBoxLine.new()
	sep_st.color = Color(0.76, 0.56, 0.24, 0.30)
	sep_st.thickness = 1
	sep.add_theme_stylebox_override("separator", sep_st)
	_shop_content.add_child(sep)

	var tabs_bar: HBoxContainer = HBoxContainer.new()
	tabs_bar.custom_minimum_size = Vector2(0, 42)
	tabs_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs_bar.add_theme_constant_override("separation", 12)
	_shop_content.add_child(tabs_bar)

	var cur_w: Dictionary = GameManager.get_equipped_weapon()
	tabs_bar.add_child(_make_shop_tab_btn("ESPADAS Y FORJA", str(cur_w["icon"]), 0, Color(1.0, 0.78, 0.30, 1.0)))
	tabs_bar.add_child(_make_shop_tab_btn(
		"RELIQUIAS  %d/%d" % [GameManager.active_relics.size(), GameManager.MAX_RELIC_SLOTS],
		"res://assets/icons/relics/runic_shield.png",
		1,
		Color(0.42, 0.78, 1.0, 1.0)
	))
	var loot_cnt: int = GameManager.get_loot_total_count()
	var loot_tab_lbl: String = "BOTÍN  ×%d" % loot_cnt if loot_cnt > 0 else "BOTÍN"
	tabs_bar.add_child(_make_shop_tab_btn(loot_tab_lbl, "res://assets/icons/loot/loot_skeleton_skull.png", 2, Color(0.42, 0.90, 0.56, 1.0)))

	# --- 3. Active Tab Body ---
	var body: VBoxContainer = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	_shop_content.add_child(body)

	if _shop_tab == 0:
		_build_shop_weapons_tab(body)
	elif _shop_tab == 1:
		_build_shop_relics_tab(body)
	else:
		_build_shop_loot_tab(body)


func _make_wallet_pill(text: String, icon_path: String, accent: Color) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.custom_minimum_size = Vector2(0, 34)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.09, 0.08, 0.13, 0.96)
	st.border_color = Color(accent.r, accent.g, accent.b, 0.55)
	st.set_border_width_all(1)
	st.set_corner_radius_all(16)
	st.content_margin_left = 12.0
	st.content_margin_right = 12.0
	st.content_margin_top = 4.0
	st.content_margin_bottom = 4.0
	p.add_theme_stylebox_override("panel", st)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 6)
	p.add_child(hb)

	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		var tr: TextureRect = TextureRect.new()
		tr.custom_minimum_size = Vector2(20, 20)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = load(icon_path) as Texture2D
		hb.add_child(tr)

	var lbl: Label = Label.new()
	lbl.text = text
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", accent.lightened(0.20))
	hb.add_child(lbl)
	return p


func _make_shop_tab_btn(title: String, icon_path: String, tab_idx: int, accent: Color) -> Button:
	var active: bool = (_shop_tab == tab_idx)
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(236, 40)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(accent.r * 0.22, accent.g * 0.20, accent.b * 0.22, 0.98) if active else Color(0.09, 0.08, 0.12, 0.92)
	st.border_color = accent if active else Color(0.32, 0.28, 0.38, 0.72)
	st.set_border_width_all(2 if active else 1)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(0)

	var hst: StyleBoxFlat = st.duplicate() as StyleBoxFlat
	hst.bg_color = Color(accent.r * 0.28, accent.g * 0.24, accent.b * 0.28, 1.0)
	hst.border_color = accent.lightened(0.20)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hst)
	btn.add_theme_stylebox_override("pressed", hst)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 8)
	btn.add_child(hb)

	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		var ic: TextureRect = TextureRect.new()
		ic.custom_minimum_size = Vector2(22, 22)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.texture = load(icon_path) as Texture2D
		hb.add_child(ic)

	var lbl: Label = Label.new()
	lbl.text = title
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88, 1.0) if active else Color(0.76, 0.72, 0.68, 1.0))
	hb.add_child(lbl)

	btn.pressed.connect(func() -> void:
		_shop_tab = tab_idx
		_rebuild_shop_contents()
	)
	return btn


func _build_shop_weapons_tab(body: VBoxContainer) -> void:
	# Top Action Duo: Blacksmith Forge + Blood Flask
	var duo_row: HBoxContainer = HBoxContainer.new()
	duo_row.add_theme_constant_override("separation", 16)
	body.add_child(duo_row)

	var w_cur: Dictionary = GameManager.get_equipped_weapon()
	var w_lvl: int = GameManager.get_weapon_level()
	var f_cost: Dictionary = GameManager.get_weapon_forge_cost()
	var f_maxed: bool = bool(f_cost["maxed"])
	var f_g: int = int(f_cost["gold"])
	var f_c: int = int(f_cost["cores"])
	var f_btn: String = "MÁXIMO" if f_maxed else ("FORJAR  %d ORO" % f_g if f_c <= 0 else "FORJAR  %d + %d ◆" % [f_g, f_c])
	var f_dis: bool = f_maxed or GameManager.gold < f_g or GameManager.boss_cores < f_c
	var f_pills: Array[String] = ["+%d → +%d" % [w_lvl, w_lvl + 1], "+12% DAÑO"]
	if f_maxed:
		f_pills = ["NIVEL +%d" % w_lvl, "POTENCIA MÁX"]
	var forge_card: PanelContainer = _make_shop_duo_card(
		"Forja: %s" % str(w_cur["title"]),
		f_pills,
		"res://assets/icons/shop/icon_whetstone_forge.png",
		Color(1.0, 0.68, 0.24, 1.0),
		f_btn,
		f_dis,
		func() -> void:
			GameManager.upgrade_equipped_weapon()
			_rebuild_shop_contents()
	)
	duo_row.add_child(forge_card)

	var flask_full: bool = GameManager.flask_charges >= GameManager.MAX_FLASKS
	var flask_dis: bool = flask_full or GameManager.gold < GameManager.FLASK_COST
	var flask_card: PanelContainer = _make_shop_duo_card(
		"Frasco de Sangre [Q]",
		["+38% VIDA", "CARGAS %d/%d" % [GameManager.flask_charges, GameManager.MAX_FLASKS]],
		"res://assets/icons/shop/icon_blood_flask.png",
		Color(0.92, 0.24, 0.30, 1.0),
		"LLENO" if flask_full else "COMPRAR  %d ORO" % GameManager.FLASK_COST,
		flask_dis,
		func() -> void:
			GameManager.buy_flask()
			_rebuild_shop_contents()
	)
	duo_row.add_child(flask_card)

	# Bottom Row: 5 Tall Framed Sword Cards
	var swords_row: HBoxContainer = HBoxContainer.new()
	swords_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	swords_row.add_theme_constant_override("separation", 12)
	body.add_child(swords_row)

	for wid: String in GameManager.WEAPON_ORDER:
		swords_row.add_child(_make_shop_sword_card(wid))


func _make_shop_duo_card(title: String, pills: Array[String], icon_path: String, accent: Color, btn_txt: String, disabled: bool, on_click: Callable) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.custom_minimum_size = Vector2(0, 96)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.085, 0.072, 0.115, 0.97)
	st.border_color = accent.darkened(0.14)
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.content_margin_left = 14.0
	st.content_margin_right = 14.0
	st.content_margin_top = 12.0
	st.content_margin_bottom = 12.0
	pc.add_theme_stylebox_override("panel", st)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	pc.add_child(hb)

	hb.add_child(_make_framed_icon(icon_path, 70, accent, 8))

	var mid: VBoxContainer = VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 6)
	hb.add_child(mid)

	var tl: Label = Label.new()
	tl.text = title
	tl.add_theme_font_size_override("font_size", 15)
	tl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 1.0))
	mid.add_child(tl)

	var pills_row: HBoxContainer = HBoxContainer.new()
	pills_row.add_theme_constant_override("separation", 6)
	mid.add_child(pills_row)
	for ptxt: String in pills:
		pills_row.add_child(_make_stat_pill(ptxt, accent, 12, false))

	var act_btn: Button = Button.new()
	act_btn.text = btn_txt
	act_btn.disabled = disabled
	act_btn.custom_minimum_size = Vector2(158, 42)
	act_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	act_btn.focus_mode = Control.FOCUS_NONE
	act_btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	_style_shop_btn(act_btn, accent, disabled, false)
	act_btn.pressed.connect(on_click)
	hb.add_child(act_btn)
	return pc


func _make_shop_sword_card(wid: String) -> PanelContainer:
	var w: Dictionary = GameManager.WEAPONS[wid] as Dictionary
	var accent: Color = w["accent"] as Color
	var owned: bool = bool(GameManager.owned_weapons.get(wid, false))
	var equipped: bool = (GameManager.equipped_weapon_id == wid)
	var w_lvl: int = GameManager.get_weapon_level(wid)
	var g_req: int = int(w["price"])
	var c_req: int = int(w.get("core_cost", 0))
	var dis: bool = equipped or (not owned and (GameManager.gold < g_req or GameManager.boss_cores < c_req))

	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.custom_minimum_size = Vector2(186, 336)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.11, 0.095, 0.14, 0.99) if equipped else Color(0.08, 0.068, 0.108, 0.97)
	st.border_color = accent.lightened(0.22) if equipped else accent.darkened(0.18)
	st.set_border_width_all(3 if equipped else 2)
	st.set_corner_radius_all(10)
	st.shadow_color = Color(accent.r, accent.g, accent.b, 0.35 if equipped else 0.14)
	st.shadow_size = 12 if equipped else 6
	st.set_content_margin_all(10)
	pc.add_theme_stylebox_override("panel", st)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	pc.add_child(vb)

	# Top status badge
	var tag_row: HBoxContainer = HBoxContainer.new()
	tag_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(tag_row)
	var status_txt: String = "EQUIPADA" if equipped else ("EN POSESIÓN" if owned else _get_weapon_tag(wid))
	var status_col: Color = Color(1.0, 0.82, 0.30, 1.0) if equipped else (Color(0.42, 0.88, 0.64, 1.0) if owned else accent)
	tag_row.add_child(_make_stat_pill(status_txt, status_col, 11, false))

	# Framed artwork (106x106)
	var art_c: CenterContainer = CenterContainer.new()
	vb.add_child(art_c)
	art_c.add_child(_make_framed_icon(str(w["icon"]), 106, accent, 8))

	# Short Weapon Name (+forge level if > 0)
	var tl: Label = Label.new()
	var lvl_suf: String = " +%d" % w_lvl if w_lvl > 0 else ""
	tl.text = "%s%s" % [str(w["title"]), lvl_suf]
	tl.custom_minimum_size = Vector2(0, 38)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD
	tl.add_theme_font_size_override("font_size", 14)
	tl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 1.0))
	vb.add_child(tl)

	# Ultra-concise stat pills
	var pbox: VBoxContainer = VBoxContainer.new()
	pbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pbox.alignment = BoxContainer.ALIGNMENT_CENTER
	pbox.add_theme_constant_override("separation", 4)
	vb.add_child(pbox)
	for ptxt: String in _get_weapon_shop_pills(wid):
		pbox.add_child(_make_stat_pill(ptxt, accent, 11, true))

	# Action Button
	var b_txt: String = "EQUIPADA" if equipped else ("EQUIPAR" if owned else ("%d ORO" % g_req if c_req <= 0 else "%d ORO + %d ◆" % [g_req, c_req]))
	var b: Button = Button.new()
	b.text = b_txt
	b.disabled = dis
	b.custom_minimum_size = Vector2(0, 36)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_ARROW if dis else Control.CURSOR_POINTING_HAND
	_style_shop_btn(b, Color(0.32, 0.86, 0.62, 1.0) if (owned and not equipped) else accent, dis, equipped)
	b.pressed.connect(func() -> void:
		GameManager.buy_or_equip_weapon(wid)
		_rebuild_shop_contents()
	)
	vb.add_child(b)
	return pc


func _build_shop_relics_tab(body: VBoxContainer) -> void:
	var slots_full: bool = GameManager.active_relics.size() >= GameManager.MAX_RELIC_SLOTS
	var top_c: CenterContainer = CenterContainer.new()
	body.add_child(top_c)
	top_c.add_child(_make_stat_pill(
		"RANURAS ACTIVAS: %d / %d" % [GameManager.active_relics.size(), GameManager.MAX_RELIC_SLOTS],
		Color(0.96, 0.36, 0.38, 1.0) if slots_full else Color(0.42, 0.78, 1.0, 1.0),
		13,
		false
	))

	var rel_row: HBoxContainer = HBoxContainer.new()
	rel_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rel_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rel_row.add_theme_constant_override("separation", 24)
	body.add_child(rel_row)

	for u: Dictionary in _shop_stock:
		rel_row.add_child(_make_shop_relic_card(u))


func _make_shop_relic_card(u: Dictionary) -> PanelContainer:
	var uid: String = str(u["id"])
	var accent: Color = u["accent"] as Color
	var owned_rel: bool = false
	for act_r: Dictionary in GameManager.active_relics:
		if str(act_r.get("id", "")) == uid:
			owned_rel = true
			break
	var price: int = GameManager.get_relic_shop_price(str(u["rarity"]))
	var full_slots: bool = GameManager.active_relics.size() >= GameManager.MAX_RELIC_SLOTS
	var dis: bool = owned_rel or full_slots or GameManager.gold < price
	var btn_label: String = "ADQUIRIDA" if owned_rel else ("RANURAS LLENAS" if full_slots else "COMPRAR • %d ORO" % price)

	var pc: PanelContainer = PanelContainer.new()
	pc.custom_minimum_size = Vector2(278, 396)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.065, 0.105, 0.98)
	st.border_color = accent.darkened(0.12)
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.shadow_color = Color(accent.r, accent.g, accent.b, 0.20)
	st.shadow_size = 10
	st.set_content_margin_all(14)
	pc.add_theme_stylebox_override("panel", st)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	pc.add_child(vb)

	# Rarity badge row
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(top_bar)
	top_bar.add_child(_make_stat_pill(str(u["rarity"]), accent, 12, false))

	# Large Framed Artwork (148x148)
	var art_c: CenterContainer = CenterContainer.new()
	vb.add_child(art_c)
	art_c.add_child(_make_framed_icon(str(u["icon"]), 148, accent, 8))

	# Relic Title
	var tl: Label = Label.new()
	tl.text = str(u["title"])
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD
	tl.add_theme_font_size_override("font_size", 17)
	tl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86, 1.0))
	vb.add_child(tl)

	# Concise Stat Pills
	var sbox: VBoxContainer = VBoxContainer.new()
	sbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sbox.alignment = BoxContainer.ALIGNMENT_CENTER
	sbox.add_theme_constant_override("separation", 4)
	vb.add_child(sbox)
	var raw_stats: Variant = u.get("stats", [])
	var stat_list: Array = raw_stats as Array if raw_stats is Array else []
	for stat_item: Variant in stat_list:
		sbox.add_child(_make_stat_pill(str(stat_item), accent, 12, true))

	# Buy Button
	var b: Button = Button.new()
	b.text = btn_label
	b.disabled = dis
	b.custom_minimum_size = Vector2(0, 40)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_ARROW if dis else Control.CURSOR_POINTING_HAND
	_style_shop_btn(b, accent, dis, owned_rel)
	b.pressed.connect(func() -> void:
		GameManager.buy_shop_relic(uid, price)
		_rebuild_shop_contents()
	)
	vb.add_child(b)
	return pc


func _build_shop_loot_tab(body: VBoxContainer) -> void:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 14)
	body.add_child(grid)

	var catalog_order: Array[String] = ["skeleton_skull", "archer_arrowhead", "necro_tome", "brute_plate", "wraith_essence", "boss_heart"]
	for lid: String in catalog_order:
		if not GameManager.LOOT_CATALOG.has(lid):
			continue
		var item: Dictionary = GameManager.LOOT_CATALOG[lid] as Dictionary
		var is_core: bool = (lid == "boss_heart")
		var qty: int = GameManager.boss_cores if is_core else int(GameManager.loot_bag.get(lid, 0))
		grid.add_child(_make_shop_loot_card(item, qty, is_core))

	var sell_val: int = GameManager.get_loot_total_value()
	var sell_wrap: CenterContainer = CenterContainer.new()
	body.add_child(sell_wrap)

	var sell_all_btn: Button = Button.new()
	sell_all_btn.text = "VENDER TODO EL BOTÍN (+%d ORO)" % sell_val if sell_val > 0 else "SIN BOTÍN EN LA BOLSA"
	sell_all_btn.disabled = sell_val <= 0
	sell_all_btn.custom_minimum_size = Vector2(360, 46)
	sell_all_btn.focus_mode = Control.FOCUS_NONE
	sell_all_btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if sell_val <= 0 else Control.CURSOR_POINTING_HAND
	_style_shop_btn(sell_all_btn, Color(0.32, 0.88, 0.52, 1.0), sell_val <= 0, false)
	sell_all_btn.pressed.connect(func() -> void:
		if GameManager.sell_all_loot() > 0:
			_rebuild_shop_contents()
	)
	sell_wrap.add_child(sell_all_btn)


func _make_shop_loot_card(item: Dictionary, qty: int, is_core: bool) -> PanelContainer:
	var unit_val: int = int(item["value"])
	var has_qty: bool = qty > 0
	var accent: Color = (Color(0.95, 0.34, 0.44, 1.0) if is_core else Color(0.96, 0.78, 0.32, 1.0)) if has_qty else Color(0.42, 0.40, 0.46, 1.0)

	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.custom_minimum_size = Vector2(0, 160)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.09, 0.08, 0.125, 0.98) if has_qty else Color(0.06, 0.055, 0.08, 0.75)
	st.border_color = accent.darkened(0.10) if has_qty else Color(0.24, 0.22, 0.28, 0.65)
	st.set_border_width_all(2 if has_qty else 1)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(12)
	pc.add_theme_stylebox_override("panel", st)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.modulate = Color.WHITE if has_qty else Color(0.68, 0.66, 0.72, 0.72)
	pc.add_child(hb)

	var frame_c: CenterContainer = CenterContainer.new()
	hb.add_child(frame_c)
	frame_c.add_child(_make_framed_icon(str(item.get("icon", "")), 88, accent, 8))

	var col: VBoxContainer = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 7)
	hb.add_child(col)

	var tl: Label = Label.new()
	tl.text = str(item["title"])
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD
	tl.add_theme_font_size_override("font_size", 15)
	tl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86, 1.0))
	col.add_child(tl)

	var pills_row: HBoxContainer = HBoxContainer.new()
	pills_row.add_theme_constant_override("separation", 6)
	col.add_child(pills_row)
	pills_row.add_child(_make_stat_pill("×%d" % qty, accent, 12, false))
	pills_row.add_child(_make_stat_pill("%d ORO c/u" % unit_val, Color(0.78, 0.72, 0.56, 1.0), 11, false))

	if is_core:
		var cbtn: Button = Button.new()
		cbtn.text = "Vender 1 (+%d Oro)" % unit_val
		cbtn.disabled = qty <= 0
		cbtn.custom_minimum_size = Vector2(0, 30)
		cbtn.focus_mode = Control.FOCUS_NONE
		cbtn.mouse_default_cursor_shape = Control.CURSOR_ARROW if qty <= 0 else Control.CURSOR_POINTING_HAND
		_style_shop_btn(cbtn, accent, qty <= 0, false)
		cbtn.pressed.connect(func() -> void:
			GameManager.sell_boss_core()
			_rebuild_shop_contents()
		)
		col.add_child(cbtn)
	elif has_qty:
		var tot_row: HBoxContainer = HBoxContainer.new()
		col.add_child(tot_row)
		tot_row.add_child(_make_stat_pill("VALOR: +%d ORO" % (qty * unit_val), Color(0.36, 0.88, 0.54, 1.0), 11, false))

	return pc


func _get_weapon_tag(wid: String) -> String:
	match wid:
		"iron_sword":
			return "CLÁSICA"
		"ash_greatsword":
			return "PESADA"
		"spectral_saber":
			return "ÁGIL"
		"crimson_vampire":
			return "VAMPÍRICA"
		"runic_storm":
			return "MÍTICA"
	return "ARMA"


func _get_weapon_shop_pills(wid: String) -> Array[String]:
	match wid:
		"iron_sword":
			return ["EQUILIBRADA", "COMBO ×3"]
		"ash_greatsword":
			return ["+45% DAÑO", "+38% ALCANCE", "-18% VEL."]
		"spectral_saber":
			return ["+36% VEL.", "+18% CRÍTICO", "DASH -15% CD"]
		"crimson_vampire":
			return ["+18% DAÑO", "+ROBO VIDA", "-15% VIDA MÁX"]
		"runic_storm":
			return ["+30% DAÑO", "+20% ALCANCE", "RAYO GIRAR"]
	return []


func _style_shop_btn(btn: Button, accent: Color, disabled: bool, highlighted: bool) -> void:
	var n: StyleBoxFlat = StyleBoxFlat.new()
	n.set_border_width_all(1)
	n.set_corner_radius_all(6)
	n.content_margin_left = 10.0
	n.content_margin_right = 10.0
	n.content_margin_top = 4.0
	n.content_margin_bottom = 4.0

	if highlighted:
		n.bg_color = Color(accent.r * 0.24, accent.g * 0.22, accent.b * 0.14, 0.92)
		n.border_color = accent
	elif disabled:
		n.bg_color = Color(0.11, 0.10, 0.14, 0.65)
		n.border_color = Color(0.28, 0.26, 0.34, 0.55)
	else:
		n.bg_color = Color(accent.r * 0.20, accent.g * 0.18, accent.b * 0.22, 0.95)
		n.border_color = Color(accent.r, accent.g, accent.b, 0.78)

	var h: StyleBoxFlat = n.duplicate() as StyleBoxFlat
	h.bg_color = Color(accent.r * 0.34, accent.g * 0.30, accent.b * 0.34, 1.0)
	h.border_color = accent.lightened(0.25)

	var d: StyleBoxFlat = n.duplicate() as StyleBoxFlat
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", h)
	btn.add_theme_stylebox_override("disabled", d)
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.92, 1.0))
	btn.add_theme_color_override("font_disabled_color", accent.lightened(0.22) if highlighted else Color(0.55, 0.52, 0.58, 0.90))
