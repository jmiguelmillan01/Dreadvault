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
@onready var modal_vbox: VBoxContainer = $UpgradeOverlay/CenterBox/VBox
@onready var modal_header: Label = $UpgradeOverlay/CenterBox/VBox/Header
@onready var modal_subheader: Label = $UpgradeOverlay/CenterBox/VBox/SubHeader
@onready var cards_container: HBoxContainer = $UpgradeOverlay/CenterBox/VBox/CardsContainer
@onready var bottom_action_bar: MarginContainer = $UpgradeOverlay/CenterBox/VBox/BottomActionBar
@onready var cancel_button: Button = $UpgradeOverlay/CenterBox/VBox/BottomActionBar/CancelButton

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
var _incoming_relic_panel: PanelContainer = null
var _banner_tween: Tween = null
var _flash_tween: Tween = null
var _transition_tween: Tween = null
var _target_hp: float = 100.0
var _target_boss_hp: float = 100.0
var _vignette_time: float = 0.0
var _banner_base_y: float = 74.0

var _xp_row: HBoxContainer = null
var _lvl_badge_lbl: Label = null
var _xp_bar: ProgressBar = null
var _xp_lbl: Label = null
var _stats_collapsed: bool = false
var _stats_collapsed_btn: Button = null

var _econ_panel: PanelContainer = null
var _gold_lbl: Label = null
var _cores_lbl: Label = null
var _loot_lbl: Label = null
var _nightmare_lbl: Label = null
var _chamber_lbl: Label = null

var _bottom_left_dock: VBoxContainer = null
var _weapon_slot_panel: PanelContainer = null
var _weapon_icon_rect: TextureRect = null
var _weapon_lvl_badge: PanelContainer = null
var _weapon_lvl_lbl: Label = null
var _weapon_lbl: Label = null
var _flask_slot_panel: PanelContainer = null
var _flask_icon_rect: TextureRect = null
var _flask_lbl: Label = null
var _gadget_hud_lbl: Label = null
var _gadget_chips_row: HBoxContainer = null

var _shop_overlay: ColorRect = null
var _shop_content: VBoxContainer = null
var _shop_stock: Array[Dictionary] = []
var _shop_gadgets: Array[Dictionary] = []
var _shop_stock_floor: int = -1
var _shop_tab: int = 0
var _act_retry_box: HBoxContainer = null
var _camera_pill_panel: PanelContainer = null
var _camera_view_btn: Button = null
var _camera_badge_tween: Tween = null
var _bottom_right_dock: VBoxContainer = null
var _control_pill_panel: PanelContainer = null
var _control_mode_btn: Button = null
var _control_badge_tween: Tween = null
var _pause_hud_btn: Button = null
var _pause_overlay: ColorRect = null
var _pause_tab: int = 0
var _pause_tab_btns: Array[Button] = []
var _pause_tab_game_vb: VBoxContainer = null
var _pause_tab_opts_vb: VBoxContainer = null
var _pause_summary_lbl: Label = null
var _pause_weapon_lbl: Label = null
var _pause_weapon_icon: TextureRect = null
var _pause_gold_lbl: Label = null
var _pause_relics_lbl: Label = null
var _pause_active_cfg_lbl: Label = null
var _pause_mode_btns: Array[Button] = []
var _pause_mode_desc_lbl: Label = null
var _pause_cam_btn: Button = null
var _pause_rot_btn: Button = null
var _pause_vol_bar: ProgressBar = null
var _pause_vol_lbl: Label = null
var _pause_mute_btn: Button = null
var _pause_hid_boss_bar: bool = false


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
	GameManager.camera_view_changed.connect(_on_camera_view_changed)
	GameManager.control_mode_changed.connect(_on_control_mode_changed)
	GameManager.master_volume_changed.connect(_on_master_volume_changed)
	GameManager.hero_progression_changed.connect(_on_hero_progression_changed)
	GameManager.nightmare_mode_changed.connect(_on_nightmare_changed)

	_build_campaign_hud_widgets()
	_on_camera_view_changed(GameManager.camera_view_index, GameManager.get_camera_view_name(), GameManager.camera_yaw_step, GameManager.camera_zoom_factor)
	_on_control_mode_changed(GameManager.control_mode, GameManager.get_control_mode_name())
	_refresh_stats()
	_on_hero_progression_changed(GameManager.hero_level, GameManager.hero_xp, GameManager.get_xp_for_next_level())
	_on_nightmare_changed(GameManager.nightmare_mode)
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
		elif kev.keycode == KEY_4:
			_shop_tab = 3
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
		return

	if game_over_overlay.visible or victory_overlay.visible:
		if kev.keycode == KEY_R:
			_on_restart_pressed()
		return

	if _pause_overlay != null and _pause_overlay.visible:
		if kev.keycode == KEY_ESCAPE:
			_close_pause_menu()
		elif kev.keycode == KEY_M:
			GameManager.cycle_control_mode(false)
		elif kev.keycode == KEY_V:
			GameManager.camera_cycle_requested.emit()
		return

	if kev.keycode == KEY_ESCAPE:
		_open_pause_menu()
	elif kev.keycode == KEY_TAB:
		_toggle_stats_collapsed()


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
	shield_label.visible = GameManager.room_shield_active or GameManager.ward_totems > 0
	if GameManager.room_shield_active and GameManager.ward_totems > 0:
		shield_label.text = "ESCUDO RÚNICO + TÓTEM ×%d" % GameManager.ward_totems
	elif GameManager.ward_totems > 0:
		shield_label.text = "TÓTEM ESCUDO ×%d" % GameManager.ward_totems
	else:
		shield_label.text = "ESCUDO RÚNICO ACTIVO"

	if _gold_lbl != null:
		_gold_lbl.text = "ORO: %d" % GameManager.gold
	if _cores_lbl != null:
		_cores_lbl.text = "Núcleos: %d" % GameManager.boss_cores
		_cores_lbl.modulate = Color(0.98, 0.42, 0.56, 1.0) if GameManager.boss_cores > 0 else Color(0.58, 0.55, 0.62, 0.85)
	if _flask_lbl != null:
		_flask_lbl.text = "%d/%d" % [GameManager.flask_charges, GameManager.MAX_FLASKS]
		_flask_lbl.modulate = Color(1.0, 0.82, 0.84, 1.0) if GameManager.flask_charges > 0 else Color(0.60, 0.54, 0.58, 0.85)
	if _flask_slot_panel != null:
		var fst: StyleBoxFlat = _flask_slot_panel.get_theme_stylebox("panel") as StyleBoxFlat
		if fst != null:
			fst.border_color = Color(0.92, 0.30, 0.38, 0.92) if GameManager.flask_charges > 0 else Color(0.42, 0.38, 0.44, 0.58)
	if _loot_lbl != null:
		var cnt: int = GameManager.get_loot_total_count()
		var val: int = GameManager.get_loot_total_value()
		_loot_lbl.text = "Botín: %d obj (+%d Oro)" % [cnt, val] if cnt > 0 else "Botín: 0 obj"
		_loot_lbl.modulate = Color(0.45, 0.95, 0.60, 1.0) if cnt > 0 else Color(0.68, 0.64, 0.58, 0.88)
	if _weapon_lbl != null:
		var w: Dictionary = GameManager.get_equipped_weapon()
		var lvl: int = GameManager.get_weapon_level()
		var lvl_str: String = " +%d" % lvl if lvl > 0 else ""
		_weapon_lbl.text = "%s%s" % [str(w["title"]), lvl_str]
		if _weapon_icon_rect != null:
			_weapon_icon_rect.texture = _resolve_texture(str(w.get("icon", "")), str(w.get("fallback_icon", "")))
		if _weapon_lvl_badge != null and _weapon_lvl_lbl != null:
			_weapon_lvl_badge.visible = lvl > 0
			_weapon_lvl_lbl.text = "+%d" % lvl
		if _weapon_slot_panel != null:
			var wst: StyleBoxFlat = _weapon_slot_panel.get_theme_stylebox("panel") as StyleBoxFlat
			if wst != null:
				var w_col: Color = w.get("accent", Color(0.92, 0.74, 0.34, 1.0)) as Color
				wst.border_color = w_col.lightened(0.12)
				wst.shadow_color = Color(w_col.r, w_col.g, w_col.b, 0.35)
	_refresh_secondary_status_chips()
	_on_hero_progression_changed(GameManager.hero_level, GameManager.hero_xp, GameManager.get_xp_for_next_level())
	_on_nightmare_changed(GameManager.nightmare_mode)


func _refresh_secondary_status_chips() -> void:
	var g_parts: Array[String] = []
	if _gadget_chips_row != null:
		for ch: Node in _gadget_chips_row.get_children():
			ch.queue_free()

	var specs: Array[Array] = []
	if GameManager.fire_bombs > 0:
		var s: String = "Bomba [F]: %d/%d" % [GameManager.fire_bombs, GameManager.MAX_FIRE_BOMBS]
		g_parts.append(s)
		specs.append([s, "res://assets/icons/gadgets/gadget_fire_flask.png", Color(1.0, 0.56, 0.24, 1.0)])
	if GameManager.oil_floors_left > 0:
		var s: String = "Aceite (%dp)" % GameManager.oil_floors_left
		g_parts.append(s)
		specs.append([s, "res://assets/icons/gadgets/gadget_whetstone_oil.png", Color(0.96, 0.74, 0.32, 1.0)])
	if GameManager.frost_floors_left > 0:
		var s: String = "Escarcha (%dp)" % GameManager.frost_floors_left
		g_parts.append(s)
		specs.append([s, "res://assets/icons/gadgets/gadget_frost_charm.png", Color(0.46, 0.86, 1.0, 1.0)])
	if GameManager.lantern_floors_left > 0:
		var s: String = "Linterna (%dp)" % GameManager.lantern_floors_left
		g_parts.append(s)
		specs.append([s, "res://assets/icons/gadgets/gadget_soul_lantern.png", Color(1.0, 0.76, 0.34, 1.0)])
	if GameManager.smuggler_seals > 0:
		var s: String = "Sello ×%d" % GameManager.smuggler_seals
		g_parts.append(s)
		specs.append([s, "res://assets/icons/gadgets/gadget_merchant_seal.png", Color(0.96, 0.72, 0.36, 1.0)])

	if _gadget_chips_row != null:
		_gadget_chips_row.visible = not specs.is_empty()
		for sp: Array in specs:
			_gadget_chips_row.add_child(_make_hud_mini_chip(str(sp[0]), str(sp[1]), sp[2] as Color))
	if _gadget_hud_lbl != null:
		_gadget_hud_lbl.visible = false
		_gadget_hud_lbl.text = " • ".join(g_parts)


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
	_on_nightmare_changed(GameManager.nightmare_mode)
	_play_floor_transition_reveal()


func _on_hero_progression_changed(lvl: int, cur_xp: int, need_xp: int) -> void:
	if _lvl_badge_lbl != null:
		_lvl_badge_lbl.text = "NV.%d" % lvl
	if _xp_bar != null:
		if lvl >= GameManager.MAX_HERO_LEVEL:
			_xp_bar.max_value = 100.0
			_xp_bar.value = 100.0
		else:
			_xp_bar.max_value = float(maxi(need_xp, 1))
			_xp_bar.value = float(clampi(cur_xp, 0, need_xp))
	if _xp_lbl != null:
		_xp_lbl.text = "MÁX" if lvl >= GameManager.MAX_HERO_LEVEL else "%d / %d XP" % [cur_xp, need_xp]


func _on_nightmare_changed(enabled: bool) -> void:
	if _nightmare_lbl != null:
		_nightmare_lbl.visible = enabled
		_nightmare_lbl.text = "MODO PESADILLA (Nv. %d+)" % GameManager.get_effective_enemy_depth()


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
	_current_options = options.duplicate()
	if _banner_tween != null and _banner_tween.is_running():
		_banner_tween.kill()
	banner_panel.modulate.a = 0.0
	if _incoming_relic_panel != null:
		_incoming_relic_panel.visible = false
	modal_vbox.add_theme_constant_override("separation", 18)
	cards_container.add_theme_constant_override("separation", 20)
	bottom_action_bar.visible = false
	cancel_button.visible = false
	modal_header.add_theme_font_size_override("font_size", 28)
	modal_header.text = "RELIQUIA REAL" if is_epic else "ELIGE UNA RELIQUIA"
	modal_header.modulate = Color(1.0, 0.82, 0.30, 1.0) if is_epic else Color(0.95, 0.80, 0.48, 1.0)
	modal_subheader.visible = true
	modal_subheader.text = "Ranuras activas: %d / %d" % [GameManager.active_relics.size(), GameManager.MAX_RELIC_SLOTS]
	_populate_cards(options, false)
	upgrade_overlay.visible = true


func _show_relic_replace_cards(new_upgrade: Dictionary, active: Array[Dictionary]) -> void:
	_is_shrine_modal = false
	_is_replace_modal = true
	_current_options = active.duplicate()
	if _banner_tween != null and _banner_tween.is_running():
		_banner_tween.kill()
	banner_panel.modulate.a = 0.0
	modal_vbox.add_theme_constant_override("separation", 10)
	cards_container.add_theme_constant_override("separation", 10)
	bottom_action_bar.visible = true
	bottom_action_bar.add_theme_constant_override("margin_top", 14)
	cancel_button.visible = true
	cancel_button.text = "Descartar nueva (+25 Oro) [ESC]"
	modal_header.add_theme_font_size_override("font_size", 24)
	modal_header.text = "RANURAS LLENAS (%d/%d) — REEMPLAZAR RELIQUIA" % [active.size(), GameManager.MAX_RELIC_SLOTS]
	modal_header.modulate = Color(1.0, 0.66, 0.26, 1.0)
	_ensure_incoming_relic_card(new_upgrade)
	modal_subheader.visible = true
	modal_subheader.text = "Haz clic en una reliquia equipada para sustituirla"
	for child: Node in cards_container.get_children():
		child.queue_free()

	var built_btns: Array[Button] = []
	var max_card_h: float = 296.0
	for i: int in range(active.size()):
		var opt: Dictionary = active[i]
		var btn: Button = _build_card(opt, i + 1, false, i, true)
		for conn: Dictionary in btn.pressed.get_connections():
			btn.pressed.disconnect(conn["callable"] as Callable)
		var idx: int = i
		btn.pressed.connect(func() -> void:
			upgrade_overlay.visible = false
			_is_replace_modal = false
			_current_options.clear()
			if _incoming_relic_panel != null:
				_incoming_relic_panel.visible = false
			GameManager.replace_relic_at(idx)
		)
		max_card_h = maxf(max_card_h, btn.custom_minimum_size.y)
		built_btns.append(btn)
		cards_container.add_child(btn)

	for btn: Button in built_btns:
		btn.custom_minimum_size.y = max_card_h
		btn.pivot_offset = Vector2(btn.custom_minimum_size.x * 0.5, max_card_h * 0.5)

	upgrade_overlay.visible = true


func _ensure_incoming_relic_card(new_upgrade: Dictionary) -> void:
	if _incoming_relic_panel == null:
		_incoming_relic_panel = PanelContainer.new()
		_incoming_relic_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_incoming_relic_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		modal_vbox.add_child(_incoming_relic_panel)
		modal_vbox.move_child(_incoming_relic_panel, modal_header.get_index() + 1)

	for ch: Node in _incoming_relic_panel.get_children():
		ch.queue_free()

	var accent: Color = new_upgrade.get("accent", Color(0.95, 0.78, 0.36, 1.0)) as Color
	var pst: StyleBoxFlat = StyleBoxFlat.new()
	pst.bg_color = Color(0.08, 0.068, 0.115, 0.96)
	pst.border_color = accent.lightened(0.14)
	pst.set_border_width_all(2)
	pst.set_corner_radius_all(9)
	pst.shadow_color = Color(accent.r, accent.g, accent.b, 0.28)
	pst.shadow_size = 10
	pst.content_margin_left = 14.0
	pst.content_margin_right = 16.0
	pst.content_margin_top = 8.0
	pst.content_margin_bottom = 8.0
	_incoming_relic_panel.add_theme_stylebox_override("panel", pst)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_incoming_relic_panel.add_child(hb)

	var art: PanelContainer = _make_framed_icon(str(new_upgrade.get("icon", "")), 52, accent, 7)
	hb.add_child(art)

	var col: VBoxContainer = VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(col)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 8)
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top_hb)

	top_hb.add_child(_make_stat_pill("NUEVA", Color(0.32, 0.88, 0.62, 1.0), 10, false))

	var r_pill: PanelContainer = _make_stat_pill(str(new_upgrade.get("rarity", "")).to_upper(), accent, 10, false)
	top_hb.add_child(r_pill)

	var t_lbl: Label = Label.new()
	t_lbl.text = str(new_upgrade.get("title", "Reliquia"))
	t_lbl.add_theme_font_size_override("font_size", 16)
	t_lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86, 1.0))
	top_hb.add_child(t_lbl)

	var stats_hb: HBoxContainer = HBoxContainer.new()
	stats_hb.add_theme_constant_override("separation", 6)
	stats_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(stats_hb)

	var raw_stats: Variant = new_upgrade.get("stats", [])
	var stat_list: Array = raw_stats as Array if raw_stats is Array else []
	for stat_item: Variant in stat_list:
		stats_hb.add_child(_make_stat_pill(str(stat_item), accent, 11, false))

	_incoming_relic_panel.visible = true


func _show_shrine_cards(pacts: Array[Dictionary]) -> void:
	_is_shrine_modal = true
	_is_replace_modal = false
	_current_options = pacts.duplicate()
	if _banner_tween != null and _banner_tween.is_running():
		_banner_tween.kill()
	banner_panel.modulate.a = 0.0
	if _incoming_relic_panel != null:
		_incoming_relic_panel.visible = false
	modal_vbox.add_theme_constant_override("separation", 18)
	cards_container.add_theme_constant_override("separation", 20)
	bottom_action_bar.visible = true
	bottom_action_bar.add_theme_constant_override("margin_top", 10)
	cancel_button.visible = true
	cancel_button.text = "Rechazar Altar [ESC]"
	modal_header.add_theme_font_size_override("font_size", 28)
	modal_header.text = "ALTAR DE SANGRE"
	modal_header.modulate = Color(1.0, 0.32, 0.32, 1.0)
	modal_subheader.visible = false
	_populate_cards(pacts, true)
	upgrade_overlay.visible = true


func _populate_cards(options: Array[Dictionary], is_shrine: bool) -> void:
	for child: Node in cards_container.get_children():
		child.queue_free()

	var built_btns: Array[Button] = []
	var max_h: float = 336.0
	for i: int in range(options.size()):
		var opt: Dictionary = options[i]
		var card: Button = _build_card(opt, i + 1, is_shrine, i, false)
		max_h = maxf(max_h, card.custom_minimum_size.y)
		built_btns.append(card)
		cards_container.add_child(card)
	for card: Button in built_btns:
		card.custom_minimum_size.y = max_h
		card.pivot_offset = Vector2(card.custom_minimum_size.x * 0.5, max_h * 0.5)


func _build_card(opt: Dictionary, hotkey_num: int, is_shrine: bool, index: int, compact: bool = false) -> Button:
	var card_w: float = 190.0 if compact else 248.0
	var base_h: float = 292.0 if compact else 336.0
	var art_size: int = 104 if compact else 166
	var h_pad: int = 12 if compact else 14
	var v_pad: int = 12 if compact else 14

	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(card_w, base_h)
	btn.pivot_offset = Vector2(card_w * 0.5, base_h * 0.5)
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
	margin.add_theme_constant_override("margin_left", h_pad)
	margin.add_theme_constant_override("margin_right", h_pad)
	margin.add_theme_constant_override("margin_top", v_pad)
	margin.add_theme_constant_override("margin_bottom", v_pad + 2)
	btn.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 7 if compact else 10)
	margin.add_child(vbox)

	# --- Top bar: hotkey pill + padded rarity/cost pill ---
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 6)
	vbox.add_child(top_bar)

	var key_badge: PanelContainer = PanelContainer.new()
	key_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key_style: StyleBoxFlat = StyleBoxFlat.new()
	key_style.bg_color = Color(accent.r, accent.g, accent.b, 0.24)
	key_style.border_color = accent
	key_style.set_border_width_all(1)
	key_style.set_corner_radius_all(5)
	key_style.set_content_margin_all(3 if compact else 4)
	key_style.content_margin_left = 7.0 if compact else 8.0
	key_style.content_margin_right = 7.0 if compact else 8.0
	key_badge.add_theme_stylebox_override("panel", key_style)
	top_bar.add_child(key_badge)

	var key_lbl: Label = Label.new()
	key_lbl.text = "%d" % hotkey_num
	key_lbl.add_theme_font_size_override("font_size", 12 if compact else 13)
	key_lbl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.90, 1.0))
	key_badge.add_child(key_lbl)

	var badge_text: String = (opt["cost"] as String) if is_shrine else (opt["rarity"] as String)
	var tag_pad: MarginContainer = MarginContainer.new()
	tag_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_pad.add_theme_constant_override("margin_right", 4)
	top_bar.add_child(tag_pad)

	var tag_lbl: Label = Label.new()
	tag_lbl.text = badge_text
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag_lbl.add_theme_font_size_override("font_size", 11 if compact else 12)
	tag_lbl.add_theme_color_override("font_color", accent.lightened(0.22))
	tag_pad.add_child(tag_lbl)

	# --- Framed square relic artwork ---
	var art_center: CenterContainer = CenterContainer.new()
	art_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(art_center)

	var art_frame: PanelContainer = _make_framed_icon(opt.get("icon", "") as String, art_size, accent, 8)
	art_center.add_child(art_frame)

	# --- Relic Title (horizontal margin so text never touches card edges) ---
	var title_pad: MarginContainer = MarginContainer.new()
	title_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_pad.add_theme_constant_override("margin_left", 4)
	title_pad.add_theme_constant_override("margin_right", 4)
	vbox.add_child(title_pad)

	var title_lbl: Label = Label.new()
	title_lbl.text = opt["title"] as String
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.custom_minimum_size = Vector2(card_w - float(h_pad * 2) - 8.0, 34.0 if compact else 0.0)
	title_lbl.add_theme_font_size_override("font_size", 14 if compact else 18)
	title_lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86, 1.0))
	title_pad.add_child(title_lbl)

	# --- Compact visual stat pills ---
	var stats_box: VBoxContainer = VBoxContainer.new()
	stats_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_box.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_box.add_theme_constant_override("separation", 4 if compact else 5)
	vbox.add_child(stats_box)

	var raw_stats: Variant = opt.get("stats", [])
	var stat_list: Array = raw_stats as Array if raw_stats is Array else []
	var max_pill_w: float = card_w - float(h_pad * 2) - 4.0
	for stat_item: Variant in stat_list:
		var s_str: String = str(stat_item)
		var pill: PanelContainer = _make_stat_pill(s_str, accent, 10 if compact else 13, false)
		var inner_lbl: Label = pill.get_child(0) as Label if pill.get_child_count() > 0 else null
		if compact and inner_lbl != null and pill.get_combined_minimum_size().x > max_pill_w:
			inner_lbl.add_theme_font_size_override("font_size", 9)
			inner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			inner_lbl.custom_minimum_size = Vector2(max_pill_w - 14.0, 0.0)
		stats_box.add_child(pill)

	# Dynamically grow card height to fit all children comfortably inside border
	var needed_h: float = vbox.get_combined_minimum_size().y + float(v_pad * 2 + 8)
	var final_h: float = maxf(base_h, ceilf(needed_h))
	btn.custom_minimum_size = Vector2(card_w, final_h)
	btn.pivot_offset = Vector2(card_w * 0.5, final_h * 0.5)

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
	var stagger: float = float(index) * (0.025 if compact else 0.06)
	var anim_dur: float = 0.16 if compact else 0.22
	var tw_in: Tween = btn.create_tween()
	tw_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_in.set_parallel(true)
	tw_in.tween_property(btn, "scale", Vector2.ONE, anim_dur).set_delay(stagger).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(btn, "modulate:a", 1.0, anim_dur * 0.85).set_delay(stagger)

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
	if _incoming_relic_panel != null:
		_incoming_relic_panel.visible = false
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
	var nm_txt: String = " [PESADILLA]" if GameManager.nightmare_mode else ""
	summary_label.text = "Piso alcanzado: %d / %d%s  |  Nivel Héroe: %d (+%d XP)\nEnemigos derrotados: %d  |  Jefes vencidos: %d\nOro guardado (70%%): %d  |  Botín: 50%%  |  Acto máx: %d" % [
		GameManager.current_room_depth,
		GameManager.MAX_CAMPAIGN_FLOOR,
		nm_txt,
		GameManager.hero_level,
		GameManager.run_xp_gained,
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
	victory_summary.text = "¡El Soberano del Piso 50 ha caído!\nNivel de Héroe: %d (+%d XP)  |  Reliquias: %d\nEnemigos derrotados: %d  |  Jefes vencidos: %d" % [
		GameManager.hero_level,
		GameManager.run_xp_gained,
		GameManager.upgrades_collected.size(),
		GameManager.enemies_killed,
		GameManager.bosses_defeated,
	]
	victory_overlay.visible = true


func _on_endless_pressed() -> void:
	victory_overlay.visible = false
	GameManager.continue_endless_mode()


func _on_restart_pressed() -> void:
	if _pause_overlay != null:
		_pause_overlay.visible = false
	var hud_margin: Control = get_node_or_null("MarginContainer") as Control
	if hud_margin != null:
		hud_margin.visible = true
	game_over_overlay.visible = false
	victory_overlay.visible = false
	upgrade_overlay.visible = false
	boss_bar_container.visible = false
	if _shop_overlay != null:
		_shop_overlay.visible = false
	GameManager.reset_run(1, true)


func _on_run_restarted() -> void:
	if _pause_overlay != null:
		_pause_overlay.visible = false
	var hud_margin: Control = get_node_or_null("MarginContainer") as Control
	if hud_margin != null:
		hud_margin.visible = true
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
	var margin_root: MarginContainer = $MarginContainer
	var top_left: VBoxContainer = $MarginContainer/TopLeft

	# --- 1. TOP-LEFT VITAL BLOCK: HP (Large) -> DASH (Medium) -> XP/Level (Slim) -> Discrete Collapsible Stats ---
	_xp_row = HBoxContainer.new()
	_xp_row.custom_minimum_size = Vector2(262, 16)
	_xp_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_xp_row.add_theme_constant_override("separation", 6)
	_xp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left.add_child(_xp_row)
	top_left.move_child(_xp_row, dash_bar.get_index() + 1)

	var lvl_badge: PanelContainer = PanelContainer.new()
	lvl_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lvl_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbst: StyleBoxFlat = StyleBoxFlat.new()
	lbst.bg_color = Color(0.11, 0.075, 0.17, 0.94)
	lbst.border_color = Color(0.78, 0.62, 0.34, 0.92)
	lbst.set_border_width_all(1)
	lbst.set_corner_radius_all(4)
	lbst.content_margin_left = 6.0
	lbst.content_margin_right = 6.0
	lbst.content_margin_top = 0.0
	lbst.content_margin_bottom = 0.0
	lvl_badge.add_theme_stylebox_override("panel", lbst)
	_xp_row.add_child(lvl_badge)

	_lvl_badge_lbl = Label.new()
	_lvl_badge_lbl.text = "NV.1"
	_lvl_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lvl_badge_lbl.add_theme_font_size_override("font_size", 10)
	_lvl_badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.44, 1.0))
	lvl_badge.add_child(_lvl_badge_lbl)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(138, 9)
	_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_xp_bar.min_value = 0.0
	_xp_bar.max_value = 100.0
	_xp_bar.show_percentage = false
	var xp_bg: StyleBoxFlat = StyleBoxFlat.new()
	xp_bg.bg_color = Color(0.06, 0.045, 0.10, 0.92)
	xp_bg.border_color = Color(0.66, 0.48, 0.92, 0.88)
	xp_bg.set_border_width_all(1)
	xp_bg.set_corner_radius_all(3)
	var xp_fill: StyleBoxFlat = StyleBoxFlat.new()
	xp_fill.bg_color = Color(0.62, 0.36, 0.95, 0.98)
	xp_fill.set_corner_radius_all(2)
	_xp_bar.add_theme_stylebox_override("background", xp_bg)
	_xp_bar.add_theme_stylebox_override("fill", xp_fill)
	_xp_row.add_child(_xp_bar)

	_xp_lbl = Label.new()
	_xp_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_xp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_xp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_xp_lbl.add_theme_font_size_override("font_size", 10)
	_xp_lbl.add_theme_color_override("font_color", Color(0.84, 0.78, 0.96, 0.92))
	_xp_row.add_child(_xp_lbl)

	# Style StatsLabel as a sleek low-opacity collapsible strip (keeps exact node path StatsLabel!)
	var st_pill: StyleBoxFlat = StyleBoxFlat.new()
	st_pill.bg_color = Color(0.05, 0.045, 0.075, 0.56)
	st_pill.border_color = Color(0.54, 0.50, 0.60, 0.28)
	st_pill.set_border_width_all(1)
	st_pill.set_corner_radius_all(5)
	st_pill.content_margin_left = 8.0
	st_pill.content_margin_right = 24.0
	st_pill.content_margin_top = 2.0
	st_pill.content_margin_bottom = 2.0
	stats_label.add_theme_stylebox_override("normal", st_pill)
	stats_label.mouse_filter = Control.MOUSE_FILTER_STOP
	stats_label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	stats_label.tooltip_text = "Clic o [TAB] para contraer/expandir estadísticas"
	stats_label.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_toggle_stats_collapsed()
	)
	var caret_lbl: Label = Label.new()
	caret_lbl.text = "▾"
	caret_lbl.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	caret_lbl.offset_left = -16.0
	caret_lbl.offset_right = -6.0
	caret_lbl.offset_top = -7.0
	caret_lbl.offset_bottom = 7.0
	caret_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caret_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caret_lbl.add_theme_font_size_override("font_size", 10)
	caret_lbl.add_theme_color_override("font_color", Color(0.74, 0.72, 0.76, 0.78))
	stats_label.add_child(caret_lbl)

	_stats_collapsed_btn = Button.new()
	_stats_collapsed_btn.text = "▸ Stats [TAB]"
	_stats_collapsed_btn.visible = false
	_stats_collapsed_btn.modulate = Color(1.0, 1.0, 1.0, 0.68)
	_stats_collapsed_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_stats_collapsed_btn.custom_minimum_size = Vector2(98, 20)
	_stats_collapsed_btn.focus_mode = Control.FOCUS_NONE
	_stats_collapsed_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(_stats_collapsed_btn, Color(0.62, 0.60, 0.68, 1.0), false, false)
	_stats_collapsed_btn.add_theme_font_size_override("font_size", 10)
	_stats_collapsed_btn.pressed.connect(_toggle_stats_collapsed)
	top_left.add_child(_stats_collapsed_btn)
	top_left.move_child(_stats_collapsed_btn, stats_label.get_index() + 1)

	# --- 2. BOTTOM-LEFT ACTIVE EQUIPMENT: Highlighted Weapon Slot + Smaller Flask [Q] Slot + Secondary Statuses ---
	_bottom_left_dock = VBoxContainer.new()
	_bottom_left_dock.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_bottom_left_dock.size_flags_vertical = Control.SIZE_SHRINK_END
	_bottom_left_dock.alignment = BoxContainer.ALIGNMENT_END
	_bottom_left_dock.add_theme_constant_override("separation", 5)
	_bottom_left_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin_root.add_child(_bottom_left_dock)

	var slots_row: HBoxContainer = HBoxContainer.new()
	slots_row.add_theme_constant_override("separation", 8)
	slots_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_left_dock.add_child(slots_row)

	# Featured square slot for equipped sword
	_weapon_slot_panel = PanelContainer.new()
	_weapon_slot_panel.custom_minimum_size = Vector2(64, 64)
	_weapon_slot_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_weapon_slot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wp_st: StyleBoxFlat = StyleBoxFlat.new()
	wp_st.bg_color = Color(0.055, 0.045, 0.082, 0.94)
	wp_st.border_color = Color(0.92, 0.74, 0.34, 0.94)
	wp_st.set_border_width_all(2)
	wp_st.set_corner_radius_all(9)
	wp_st.shadow_color = Color(0.92, 0.74, 0.34, 0.28)
	wp_st.shadow_size = 8
	wp_st.set_content_margin_all(6)
	_weapon_slot_panel.add_theme_stylebox_override("panel", wp_st)
	slots_row.add_child(_weapon_slot_panel)

	var wp_inner: Control = Control.new()
	wp_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wp_inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wp_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_slot_panel.add_child(wp_inner)

	_weapon_icon_rect = TextureRect.new()
	_weapon_icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_weapon_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_weapon_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_weapon_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wp_inner.add_child(_weapon_icon_rect)

	_weapon_lvl_badge = PanelContainer.new()
	_weapon_lvl_badge.visible = false
	_weapon_lvl_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_lvl_badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_weapon_lvl_badge.offset_left = -24.0
	_weapon_lvl_badge.offset_top = -17.0
	_weapon_lvl_badge.offset_right = 2.0
	_weapon_lvl_badge.offset_bottom = 2.0
	var wl_st: StyleBoxFlat = StyleBoxFlat.new()
	wl_st.bg_color = Color(0.11, 0.08, 0.04, 0.96)
	wl_st.border_color = Color(0.96, 0.78, 0.32, 0.92)
	wl_st.set_border_width_all(1)
	wl_st.set_corner_radius_all(4)
	wl_st.content_margin_left = 4.0
	wl_st.content_margin_right = 4.0
	_weapon_lvl_badge.add_theme_stylebox_override("panel", wl_st)
	wp_inner.add_child(_weapon_lvl_badge)

	_weapon_lvl_lbl = Label.new()
	_weapon_lvl_lbl.text = "+1"
	_weapon_lvl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weapon_lvl_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_weapon_lvl_lbl.add_theme_font_size_override("font_size", 10)
	_weapon_lvl_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.38, 1.0))
	_weapon_lvl_badge.add_child(_weapon_lvl_lbl)

	# Smaller Flask [Q] slot beside weapon slot
	var flask_col: VBoxContainer = VBoxContainer.new()
	flask_col.size_flags_vertical = Control.SIZE_SHRINK_END
	flask_col.add_theme_constant_override("separation", 2)
	flask_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slots_row.add_child(flask_col)

	var flask_cap: Label = Label.new()
	flask_cap.text = "FRASCO"
	flask_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flask_cap.add_theme_font_size_override("font_size", 9)
	flask_cap.add_theme_color_override("font_color", Color(0.86, 0.72, 0.74, 0.86))
	flask_col.add_child(flask_cap)

	_flask_slot_panel = PanelContainer.new()
	_flask_slot_panel.custom_minimum_size = Vector2(52, 52)
	_flask_slot_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fl_st: StyleBoxFlat = StyleBoxFlat.new()
	fl_st.bg_color = Color(0.06, 0.032, 0.048, 0.92)
	fl_st.border_color = Color(0.92, 0.30, 0.38, 0.90)
	fl_st.set_border_width_all(1)
	fl_st.set_corner_radius_all(8)
	fl_st.set_content_margin_all(5)
	_flask_slot_panel.add_theme_stylebox_override("panel", fl_st)
	flask_col.add_child(_flask_slot_panel)

	var fl_inner: Control = Control.new()
	fl_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fl_inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fl_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flask_slot_panel.add_child(fl_inner)

	_flask_icon_rect = TextureRect.new()
	_flask_icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flask_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flask_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_flask_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/icons/shop/icon_blood_flask.png"):
		_flask_icon_rect.texture = load("res://assets/icons/shop/icon_blood_flask.png") as Texture2D
	fl_inner.add_child(_flask_icon_rect)

	var q_badge: PanelContainer = PanelContainer.new()
	q_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	q_badge.set_anchors_preset(Control.PRESET_TOP_LEFT)
	q_badge.offset_left = -2.0
	q_badge.offset_top = -2.0
	q_badge.offset_right = 15.0
	q_badge.offset_bottom = 14.0
	var qb_st: StyleBoxFlat = StyleBoxFlat.new()
	qb_st.bg_color = Color(0.11, 0.10, 0.16, 0.96)
	qb_st.border_color = Color(0.84, 0.68, 0.38, 0.92)
	qb_st.set_border_width_all(1)
	qb_st.set_corner_radius_all(4)
	qb_st.content_margin_left = 3.0
	qb_st.content_margin_right = 3.0
	q_badge.add_theme_stylebox_override("panel", qb_st)
	fl_inner.add_child(q_badge)

	var q_lbl: Label = Label.new()
	q_lbl.text = "Q"
	q_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	q_lbl.add_theme_font_size_override("font_size", 9)
	q_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.46, 1.0))
	q_badge.add_child(q_lbl)

	var fl_cnt_bg: PanelContainer = PanelContainer.new()
	fl_cnt_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl_cnt_bg.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fl_cnt_bg.offset_left = -25.0
	fl_cnt_bg.offset_top = -15.0
	fl_cnt_bg.offset_right = 2.0
	fl_cnt_bg.offset_bottom = 2.0
	var fc_st: StyleBoxFlat = StyleBoxFlat.new()
	fc_st.bg_color = Color(0.08, 0.04, 0.06, 0.95)
	fc_st.border_color = Color(0.76, 0.28, 0.36, 0.78)
	fc_st.set_border_width_all(1)
	fc_st.set_corner_radius_all(4)
	fc_st.content_margin_left = 3.0
	fc_st.content_margin_right = 3.0
	fl_cnt_bg.add_theme_stylebox_override("panel", fc_st)
	fl_inner.add_child(fl_cnt_bg)

	_flask_lbl = Label.new()
	_flask_lbl.text = "2/3"
	_flask_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flask_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_flask_lbl.add_theme_font_size_override("font_size", 10)
	fl_cnt_bg.add_child(_flask_lbl)

	# Weapon title nameplate cleanly beneath slots
	var w_name_pill: PanelContainer = PanelContainer.new()
	w_name_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	w_name_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wnp_st: StyleBoxFlat = StyleBoxFlat.new()
	wnp_st.bg_color = Color(0.055, 0.048, 0.08, 0.84)
	wnp_st.border_color = Color(0.68, 0.54, 0.28, 0.52)
	wnp_st.set_border_width_all(1)
	wnp_st.set_corner_radius_all(5)
	wnp_st.content_margin_left = 8.0
	wnp_st.content_margin_right = 8.0
	wnp_st.content_margin_top = 2.0
	wnp_st.content_margin_bottom = 2.0
	w_name_pill.add_theme_stylebox_override("panel", wnp_st)
	_bottom_left_dock.add_child(w_name_pill)

	_weapon_lbl = Label.new()
	_weapon_lbl.add_theme_font_size_override("font_size", 12)
	_weapon_lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.78, 1.0))
	w_name_pill.add_child(_weapon_lbl)

	# Secondary buff/item statuses row (Linterna, Sello, Bomba, Aceite, Escarcha)
	_gadget_chips_row = HBoxContainer.new()
	_gadget_chips_row.visible = false
	_gadget_chips_row.add_theme_constant_override("separation", 6)
	_gadget_chips_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_left_dock.add_child(_gadget_chips_row)

	_gadget_hud_lbl = Label.new()
	_gadget_hud_lbl.visible = false
	_bottom_left_dock.add_child(_gadget_hud_lbl)

	# --- 3. TOP-RIGHT: Floor / Nightmare / Chamber + Economy & Loot Panel ---
	var top_right: VBoxContainer = $MarginContainer/TopRight
	_nightmare_lbl = Label.new()
	_nightmare_lbl.visible = false
	_nightmare_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_nightmare_lbl.add_theme_font_size_override("font_size", 12)
	_nightmare_lbl.add_theme_color_override("font_color", Color(0.98, 0.32, 0.44, 1.0))
	top_right.add_child(_nightmare_lbl)

	_chamber_lbl = Label.new()
	_chamber_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_chamber_lbl.add_theme_font_size_override("font_size", 13)
	top_right.add_child(_chamber_lbl)

	_econ_panel = PanelContainer.new()
	_econ_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_econ_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ec_st: StyleBoxFlat = StyleBoxFlat.new()
	ec_st.bg_color = Color(0.055, 0.048, 0.08, 0.84)
	ec_st.border_color = Color(0.70, 0.56, 0.28, 0.58)
	ec_st.set_border_width_all(1)
	ec_st.set_corner_radius_all(7)
	ec_st.content_margin_left = 10.0
	ec_st.content_margin_right = 10.0
	ec_st.content_margin_top = 6.0
	ec_st.content_margin_bottom = 6.0
	_econ_panel.add_theme_stylebox_override("panel", ec_st)
	top_right.add_child(_econ_panel)

	var ec_vb: VBoxContainer = VBoxContainer.new()
	ec_vb.add_theme_constant_override("separation", 4)
	ec_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_econ_panel.add_child(ec_vb)

	var econ_row: HBoxContainer = HBoxContainer.new()
	econ_row.alignment = BoxContainer.ALIGNMENT_END
	econ_row.add_theme_constant_override("separation", 12)
	econ_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ec_vb.add_child(econ_row)

	var gold_box: HBoxContainer = HBoxContainer.new()
	gold_box.add_theme_constant_override("separation", 5)
	gold_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	econ_row.add_child(gold_box)

	var gold_ico: TextureRect = TextureRect.new()
	gold_ico.custom_minimum_size = Vector2(18, 18)
	gold_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gold_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gold_ico.texture = _create_gold_coin_texture()
	gold_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold_box.add_child(gold_ico)

	_gold_lbl = Label.new()
	_gold_lbl.add_theme_font_size_override("font_size", 13)
	_gold_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.30, 1.0))
	gold_box.add_child(_gold_lbl)

	var cores_box: HBoxContainer = HBoxContainer.new()
	cores_box.add_theme_constant_override("separation", 5)
	cores_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	econ_row.add_child(cores_box)

	var core_ico: TextureRect = TextureRect.new()
	core_ico.custom_minimum_size = Vector2(18, 18)
	core_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	core_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	core_ico.texture = _resolve_texture("res://assets/icons/loot/loot_boss_heart.png", "")
	core_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cores_box.add_child(core_ico)

	_cores_lbl = Label.new()
	_cores_lbl.add_theme_font_size_override("font_size", 13)
	cores_box.add_child(_cores_lbl)

	var loot_row: HBoxContainer = HBoxContainer.new()
	loot_row.alignment = BoxContainer.ALIGNMENT_END
	loot_row.add_theme_constant_override("separation", 5)
	loot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ec_vb.add_child(loot_row)

	var loot_ico: TextureRect = TextureRect.new()
	loot_ico.custom_minimum_size = Vector2(17, 17)
	loot_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	loot_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	loot_ico.texture = _resolve_texture("res://assets/icons/loot/loot_skeleton_skull.png", "")
	loot_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loot_row.add_child(loot_ico)

	_loot_lbl = Label.new()
	_loot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_loot_lbl.add_theme_font_size_override("font_size", 12)
	loot_row.add_child(_loot_lbl)

	var go_vbox: VBoxContainer = $GameOverOverlay/CenterBox/Panel/VBox
	_act_retry_box = HBoxContainer.new()
	_act_retry_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_act_retry_box.add_theme_constant_override("separation", 8)
	go_vbox.add_child(_act_retry_box)

	var go_menu_btn: Button = Button.new()
	go_menu_btn.text = "MENÚ DE INICIO"
	go_menu_btn.custom_minimum_size = Vector2(200, 34)
	go_menu_btn.focus_mode = Control.FOCUS_NONE
	go_menu_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(go_menu_btn, Color(0.74, 0.64, 0.44, 1.0), false, false)
	go_menu_btn.pressed.connect(_go_to_start_menu)
	go_vbox.add_child(go_menu_btn)

	var vic_row: HBoxContainer = $VictoryOverlay/CenterBox/Panel/VBox/ButtonsRow
	var vic_menu_btn: Button = Button.new()
	vic_menu_btn.text = "MENÚ DE INICIO"
	vic_menu_btn.custom_minimum_size = Vector2(160, 36)
	vic_menu_btn.focus_mode = Control.FOCUS_NONE
	vic_menu_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(vic_menu_btn, Color(0.74, 0.64, 0.44, 1.0), false, false)
	vic_menu_btn.pressed.connect(_go_to_start_menu)
	vic_row.add_child(vic_menu_btn)

	_build_camera_hud_bar()


func _toggle_stats_collapsed() -> void:
	_stats_collapsed = not _stats_collapsed
	if stats_label != null:
		stats_label.visible = not _stats_collapsed
	if _stats_collapsed_btn != null:
		_stats_collapsed_btn.visible = _stats_collapsed


func _make_hud_mini_chip(text: String, icon_path: String, accent: Color) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.045, 0.075, 0.82)
	st.border_color = Color(accent.r, accent.g, accent.b, 0.56)
	st.set_border_width_all(1)
	st.set_corner_radius_all(5)
	st.content_margin_left = 6.0
	st.content_margin_right = 7.0
	st.content_margin_top = 2.0
	st.content_margin_bottom = 2.0
	p.add_theme_stylebox_override("panel", st)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(hb)

	var tex: Texture2D = _resolve_texture(icon_path, "")
	if tex != null:
		var tr: TextureRect = TextureRect.new()
		tr.custom_minimum_size = Vector2(14, 14)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = tex
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(tr)

	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", accent.lightened(0.20))
	hb.add_child(lbl)
	return p


func _create_gold_coin_texture() -> ImageTexture:
	var img: Image = Image.create(28, 28, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c: Vector2 = Vector2(13.5, 13.5)
	for y: int in range(28):
		for x: int in range(28):
			var p: Vector2 = Vector2(float(x), float(y))
			var d: float = p.distance_to(c)
			if d <= 12.2:
				var col: Color
				if d > 10.6:
					col = Color(0.56, 0.36, 0.08, 1.0)
				elif d > 8.6:
					col = Color(0.98, 0.78, 0.22, 1.0)
				else:
					var shine: float = clampf(1.0 - p.distance_to(Vector2(10.0, 9.5)) * 0.09, 0.0, 1.0)
					col = Color(0.88, 0.64, 0.14, 1.0).lerp(Color(1.0, 0.94, 0.56, 1.0), shine * 0.75)
					if absf(float(x) - 13.5) < 1.3 and absf(float(y) - 13.5) < 4.5:
						col = col.darkened(0.22)
				img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _build_camera_hud_bar() -> void:
	var margin_root: MarginContainer = $MarginContainer
	if margin_root == null:
		return

	_bottom_right_dock = VBoxContainer.new()
	_bottom_right_dock.size_flags_horizontal = Control.SIZE_SHRINK_END
	_bottom_right_dock.size_flags_vertical = Control.SIZE_SHRINK_END
	_bottom_right_dock.alignment = BoxContainer.ALIGNMENT_END
	_bottom_right_dock.add_theme_constant_override("separation", 6)
	_bottom_right_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin_root.add_child(_bottom_right_dock)

	_control_pill_panel = PanelContainer.new()
	_control_pill_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_control_pill_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cp_st: StyleBoxFlat = StyleBoxFlat.new()
	cp_st.bg_color = Color(0.06, 0.055, 0.085, 0.86)
	cp_st.border_color = Color(0.54, 0.44, 0.28, 0.72)
	cp_st.set_border_width_all(1)
	cp_st.set_corner_radius_all(8)
	cp_st.content_margin_left = 6.0
	cp_st.content_margin_right = 6.0
	cp_st.content_margin_top = 4.0
	cp_st.content_margin_bottom = 4.0
	_control_pill_panel.add_theme_stylebox_override("panel", cp_st)
	_bottom_right_dock.add_child(_control_pill_panel)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 6)
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_control_pill_panel.add_child(top_hb)

	_control_mode_btn = Button.new()
	_control_mode_btn.text = "Control: Estilo Hades [M]"
	_control_mode_btn.tooltip_text = "Cambiar modo de movimiento [M] (Hades / Twin-Stick / Cursor Directo)"
	_control_mode_btn.custom_minimum_size = Vector2(198, 26)
	_control_mode_btn.focus_mode = Control.FOCUS_NONE
	_control_mode_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(_control_mode_btn, Color(0.46, 0.82, 0.96, 1.0), false, false)
	_control_mode_btn.pressed.connect(func() -> void:
		if not get_tree().paused and not GameManager.is_game_over:
			GameManager.cycle_control_mode(true)
	)
	top_hb.add_child(_control_mode_btn)

	_pause_hud_btn = Button.new()
	_pause_hud_btn.text = "Menú [ESC]"
	_pause_hud_btn.tooltip_text = "Abrir menú de pausa [ESC]"
	_pause_hud_btn.custom_minimum_size = Vector2(88, 26)
	_pause_hud_btn.focus_mode = Control.FOCUS_NONE
	_pause_hud_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(_pause_hud_btn, Color(0.92, 0.76, 0.42, 1.0), false, false)
	_pause_hud_btn.pressed.connect(toggle_pause_menu)
	top_hb.add_child(_pause_hud_btn)

	_camera_pill_panel = PanelContainer.new()
	_camera_pill_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_camera_pill_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_st: StyleBoxFlat = StyleBoxFlat.new()
	panel_st.bg_color = Color(0.06, 0.055, 0.085, 0.86)
	panel_st.border_color = Color(0.54, 0.44, 0.28, 0.72)
	panel_st.set_border_width_all(1)
	panel_st.set_corner_radius_all(8)
	panel_st.content_margin_left = 6.0
	panel_st.content_margin_right = 6.0
	panel_st.content_margin_top = 4.0
	panel_st.content_margin_bottom = 4.0
	_camera_pill_panel.add_theme_stylebox_override("panel", panel_st)
	_bottom_right_dock.add_child(_camera_pill_panel)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camera_pill_panel.add_child(hb)

	var rot_left_btn: Button = Button.new()
	rot_left_btn.text = "⟲ Z"
	rot_left_btn.tooltip_text = "Girar cámara -90° [Z]"
	rot_left_btn.custom_minimum_size = Vector2(44, 26)
	rot_left_btn.focus_mode = Control.FOCUS_NONE
	rot_left_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(rot_left_btn, Color(0.76, 0.64, 0.42, 1.0), false, false)
	rot_left_btn.pressed.connect(func() -> void:
		if not get_tree().paused and not GameManager.is_game_over:
			GameManager.camera_rotate_requested.emit(-1)
	)
	hb.add_child(rot_left_btn)

	_camera_view_btn = Button.new()
	_camera_view_btn.text = "Vista: Isométrica [V]"
	_camera_view_btn.tooltip_text = "Cambiar preset de cámara [V] • Rueda: Zoom"
	_camera_view_btn.custom_minimum_size = Vector2(184, 26)
	_camera_view_btn.focus_mode = Control.FOCUS_NONE
	_camera_view_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(_camera_view_btn, Color(0.92, 0.76, 0.42, 1.0), false, false)
	_camera_view_btn.pressed.connect(func() -> void:
		if not get_tree().paused and not GameManager.is_game_over:
			GameManager.camera_cycle_requested.emit()
	)
	hb.add_child(_camera_view_btn)

	var rot_right_btn: Button = Button.new()
	rot_right_btn.text = "X ⟳"
	rot_right_btn.tooltip_text = "Girar cámara +90° [X]"
	rot_right_btn.custom_minimum_size = Vector2(44, 26)
	rot_right_btn.focus_mode = Control.FOCUS_NONE
	rot_right_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(rot_right_btn, Color(0.76, 0.64, 0.42, 1.0), false, false)
	rot_right_btn.pressed.connect(func() -> void:
		if not get_tree().paused and not GameManager.is_game_over:
			GameManager.camera_rotate_requested.emit(1)
	)
	hb.add_child(rot_right_btn)


func _on_camera_view_changed(_view_index: int, view_name: String, yaw_step: int, zoom_factor: float) -> void:
	if _camera_view_btn != null:
		var angle_deg: int = posmod(yaw_step, 4) * 90
		var zoom_txt: String = "" if is_equal_approx(zoom_factor, 1.0) else " • %d%%" % int(roundf((1.0 / zoom_factor) * 100.0))
		_camera_view_btn.text = "%s [V] • %d°%s" % [view_name, angle_deg, zoom_txt]
	if _camera_pill_panel != null:
		if _camera_badge_tween != null and _camera_badge_tween.is_running():
			_camera_badge_tween.kill()
		_camera_pill_panel.modulate = Color(1.18, 1.12, 0.96, 1.0)
		_camera_badge_tween = create_tween()
		_camera_badge_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_camera_badge_tween.tween_property(_camera_pill_panel, "modulate", Color.WHITE, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_refresh_pause_overlay()


func _on_control_mode_changed(_mode_index: int, mode_name: String) -> void:
	if _control_mode_btn != null:
		_control_mode_btn.text = "Control: %s [M]" % mode_name
	if _control_pill_panel != null:
		if _control_badge_tween != null and _control_badge_tween.is_running():
			_control_badge_tween.kill()
		_control_pill_panel.modulate = Color(1.16, 1.18, 1.28, 1.0)
		_control_badge_tween = create_tween()
		_control_badge_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_control_badge_tween.tween_property(_control_pill_panel, "modulate", Color.WHITE, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_refresh_pause_overlay()


func _on_master_volume_changed(_pct: int) -> void:
	_refresh_pause_overlay()


func toggle_pause_menu() -> void:
	if _shop_overlay != null and _shop_overlay.visible:
		return
	if upgrade_overlay.visible or game_over_overlay.visible or victory_overlay.visible:
		return
	if _pause_overlay != null and _pause_overlay.visible:
		_close_pause_menu()
	else:
		_open_pause_menu()


func _open_pause_menu() -> void:
	if _pause_overlay == null:
		_create_pause_overlay()
	_pause_tab = 0
	var hud_margin: Control = get_node_or_null("MarginContainer") as Control
	if hud_margin != null:
		hud_margin.visible = false
	if banner_panel != null:
		banner_panel.visible = false
	_pause_hid_boss_bar = boss_bar_container.visible
	if _pause_hid_boss_bar:
		boss_bar_container.visible = false
	_refresh_pause_overlay()
	_pause_overlay.visible = true
	Engine.time_scale = 1.0
	get_tree().paused = true
	GameManager._set_ambient_ducked(true)


func _close_pause_menu() -> void:
	if _pause_overlay != null:
		_pause_overlay.visible = false
	var hud_margin: Control = get_node_or_null("MarginContainer") as Control
	if hud_margin != null:
		hud_margin.visible = true
	if banner_panel != null:
		banner_panel.visible = true
	if _pause_hid_boss_bar:
		boss_bar_container.visible = true
		_pause_hid_boss_bar = false
	get_tree().paused = false
	GameManager._set_ambient_ducked(false)


func _go_to_start_menu() -> void:
	_close_pause_menu()
	game_over_overlay.visible = false
	victory_overlay.visible = false
	upgrade_overlay.visible = false
	if _shop_overlay != null:
		_shop_overlay.visible = false
	Engine.time_scale = 1.0
	get_tree().paused = false
	GameManager._set_ambient_ducked(false)
	GameManager.set_ambient_mode("crypt")
	get_tree().change_scene_to_file("res://scenes/ui/StartMenu.tscn")


func _set_pause_tab(tab_idx: int) -> void:
	_pause_tab = clampi(tab_idx, 0, 1)
	_refresh_pause_overlay()


func _make_pause_card(border_col: Color, bg_col: Color, pad: int) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.set_content_margin_all(pad)
	pc.add_theme_stylebox_override("panel", st)
	return pc


func _make_pause_keycap(key_txt: String, desc_txt: String) -> HBoxContainer:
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


func _create_pause_overlay() -> void:
	_pause_overlay = ColorRect.new()
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.color = Color(0.015, 0.012, 0.026, 0.86)
	_pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_overlay)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(548, 0)
	var pstyle: StyleBoxFlat = StyleBoxFlat.new()
	pstyle.bg_color = Color(0.055, 0.048, 0.078, 0.96)
	pstyle.border_color = Color(0.76, 0.58, 0.28, 0.92)
	pstyle.set_border_width_all(2)
	pstyle.set_corner_radius_all(12)
	pstyle.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	pstyle.shadow_size = 20
	pstyle.content_margin_left = 26.0
	pstyle.content_margin_right = 26.0
	pstyle.content_margin_top = 22.0
	pstyle.content_margin_bottom = 22.0
	panel.add_theme_stylebox_override("panel", pstyle)
	center.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	# --- Title & Tabs ---
	var hdr_vb: VBoxContainer = VBoxContainer.new()
	hdr_vb.add_theme_constant_override("separation", 2)
	vb.add_child(hdr_vb)

	var eyebrow: Label = Label.new()
	eyebrow.text = "DREADVAULT  •  PARTIDA EN PAUSA"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 11)
	eyebrow.add_theme_color_override("font_color", Color(0.72, 0.64, 0.46, 1.0))
	hdr_vb.add_child(eyebrow)

	var title: Label = Label.new()
	title.text = "MENÚ DE PAUSA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.98, 0.83, 0.44, 1.0))
	hdr_vb.add_child(title)

	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	vb.add_child(tab_row)

	_pause_tab_btns.clear()
	var tab_titles: Array[String] = ["PARTIDA", "AJUSTES Y CONTROLES"]
	for t_i: int in range(tab_titles.size()):
		var ti: int = t_i
		var tb: Button = Button.new()
		tb.text = tab_titles[t_i]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 34)
		tb.focus_mode = Control.FOCUS_NONE
		tb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tb.pressed.connect(func() -> void:
			_set_pause_tab(ti)
		)
		tab_row.add_child(tb)
		_pause_tab_btns.append(tb)

	# --- TAB 0: Game Overview & Clean Actions ---
	_pause_tab_game_vb = VBoxContainer.new()
	_pause_tab_game_vb.add_theme_constant_override("separation", 12)
	vb.add_child(_pause_tab_game_vb)

	# Card 1: Run Snapshot (Weapon icon + Floor + Gold + Relics)
	var status_card: PanelContainer = _make_pause_card(Color(0.56, 0.46, 0.28, 0.44), Color(0.036, 0.032, 0.054, 0.94), 14)
	_pause_tab_game_vb.add_child(status_card)

	var st_hb: HBoxContainer = HBoxContainer.new()
	st_hb.add_theme_constant_override("separation", 12)
	status_card.add_child(st_hb)

	var wp_frame: PanelContainer = PanelContainer.new()
	wp_frame.custom_minimum_size = Vector2(48, 48)
	var wfst: StyleBoxFlat = StyleBoxFlat.new()
	wfst.bg_color = Color(0.025, 0.022, 0.04, 1.0)
	wfst.border_color = Color(0.78, 0.62, 0.30, 0.72)
	wfst.set_border_width_all(1)
	wfst.set_corner_radius_all(7)
	wfst.set_content_margin_all(4)
	wp_frame.add_theme_stylebox_override("panel", wfst)
	st_hb.add_child(wp_frame)

	_pause_weapon_icon = TextureRect.new()
	_pause_weapon_icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_weapon_icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pause_weapon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pause_weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wp_frame.add_child(_pause_weapon_icon)

	var info_col: VBoxContainer = VBoxContainer.new()
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_col.alignment = BoxContainer.ALIGNMENT_CENTER
	info_col.add_theme_constant_override("separation", 3)
	st_hb.add_child(info_col)

	_pause_weapon_lbl = Label.new()
	_pause_weapon_lbl.add_theme_font_size_override("font_size", 14)
	_pause_weapon_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84, 1.0))
	info_col.add_child(_pause_weapon_lbl)

	_pause_summary_lbl = Label.new()
	_pause_summary_lbl.add_theme_font_size_override("font_size", 12)
	_pause_summary_lbl.add_theme_color_override("font_color", Color(0.74, 0.72, 0.66, 1.0))
	info_col.add_child(_pause_summary_lbl)

	var stats_pills: VBoxContainer = VBoxContainer.new()
	stats_pills.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_pills.add_theme_constant_override("separation", 4)
	st_hb.add_child(stats_pills)

	_pause_gold_lbl = Label.new()
	_pause_gold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pause_gold_lbl.add_theme_font_size_override("font_size", 12)
	_pause_gold_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.34, 1.0))
	stats_pills.add_child(_pause_gold_lbl)

	_pause_relics_lbl = Label.new()
	_pause_relics_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pause_relics_lbl.add_theme_font_size_override("font_size", 12)
	_pause_relics_lbl.add_theme_color_override("font_color", Color(0.48, 0.88, 0.96, 1.0))
	stats_pills.add_child(_pause_relics_lbl)

	# Card 2: Quick Config Strip
	var cfg_card: PanelContainer = _make_pause_card(Color(0.38, 0.68, 0.86, 0.38), Color(0.04, 0.042, 0.068, 0.92), 10)
	_pause_tab_game_vb.add_child(cfg_card)

	var cfg_hb: HBoxContainer = HBoxContainer.new()
	cfg_hb.add_theme_constant_override("separation", 8)
	cfg_card.add_child(cfg_hb)

	_pause_active_cfg_lbl = Label.new()
	_pause_active_cfg_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_active_cfg_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pause_active_cfg_lbl.add_theme_font_size_override("font_size", 12)
	_pause_active_cfg_lbl.add_theme_color_override("font_color", Color(0.84, 0.86, 0.90, 1.0))
	cfg_hb.add_child(_pause_active_cfg_lbl)

	var cfg_jump_btn: Button = Button.new()
	cfg_jump_btn.text = "Configurar →"
	cfg_jump_btn.custom_minimum_size = Vector2(108, 28)
	cfg_jump_btn.focus_mode = Control.FOCUS_NONE
	cfg_jump_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(cfg_jump_btn, Color(0.46, 0.82, 0.96, 1.0), false, false)
	cfg_jump_btn.pressed.connect(func() -> void:
		_set_pause_tab(1)
	)
	cfg_hb.add_child(cfg_jump_btn)

	# Action Buttons (Uniform full-width & aligned 50/50 grids)
	var resume_btn: Button = Button.new()
	resume_btn.text = "REANUDAR PARTIDA [ESC]"
	resume_btn.custom_minimum_size = Vector2(0, 46)
	resume_btn.focus_mode = Control.FOCUS_NONE
	resume_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(resume_btn, Color(0.96, 0.78, 0.34, 1.0), false, true)
	resume_btn.add_theme_font_size_override("font_size", 15)
	resume_btn.pressed.connect(_close_pause_menu)
	_pause_tab_game_vb.add_child(resume_btn)

	var row_mid: HBoxContainer = HBoxContainer.new()
	row_mid.add_theme_constant_override("separation", 8)
	_pause_tab_game_vb.add_child(row_mid)

	var restart_btn: Button = Button.new()
	restart_btn.text = "Reiniciar (Piso 1)"
	restart_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restart_btn.custom_minimum_size = Vector2(0, 38)
	restart_btn.focus_mode = Control.FOCUS_NONE
	restart_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(restart_btn, Color(0.86, 0.42, 0.34, 1.0), false, false)
	restart_btn.add_theme_font_size_override("font_size", 13)
	restart_btn.pressed.connect(func() -> void:
		_close_pause_menu()
		_on_restart_pressed()
	)
	row_mid.add_child(restart_btn)

	var main_menu_btn: Button = Button.new()
	main_menu_btn.text = "Menú de Inicio"
	main_menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_menu_btn.custom_minimum_size = Vector2(0, 38)
	main_menu_btn.focus_mode = Control.FOCUS_NONE
	main_menu_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(main_menu_btn, Color(0.76, 0.64, 0.42, 1.0), false, false)
	main_menu_btn.add_theme_font_size_override("font_size", 13)
	main_menu_btn.pressed.connect(_go_to_start_menu)
	row_mid.add_child(main_menu_btn)

	var quit_btn: Button = Button.new()
	quit_btn.text = "SALIR DEL JUEGO"
	quit_btn.custom_minimum_size = Vector2(0, 36)
	quit_btn.focus_mode = Control.FOCUS_NONE
	quit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(quit_btn, Color(0.68, 0.28, 0.30, 1.0), false, false)
	quit_btn.add_theme_font_size_override("font_size", 13)
	quit_btn.pressed.connect(func() -> void:
		get_tree().quit()
	)
	_pause_tab_game_vb.add_child(quit_btn)

	# --- TAB 1: Structured Settings & Controls ---
	_pause_tab_opts_vb = VBoxContainer.new()
	_pause_tab_opts_vb.add_theme_constant_override("separation", 10)
	vb.add_child(_pause_tab_opts_vb)

	# Card A: Movement Mode
	var mode_card: PanelContainer = _make_pause_card(Color(0.36, 0.76, 0.92, 0.42), Color(0.036, 0.034, 0.056, 0.94), 12)
	_pause_tab_opts_vb.add_child(mode_card)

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

	_pause_mode_btns.clear()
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
		_pause_mode_btns.append(mb)

	_pause_mode_desc_lbl = Label.new()
	_pause_mode_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pause_mode_desc_lbl.custom_minimum_size = Vector2(0, 32)
	_pause_mode_desc_lbl.add_theme_font_size_override("font_size", 12)
	_pause_mode_desc_lbl.add_theme_color_override("font_color", Color(0.84, 0.82, 0.78, 1.0))
	mode_vb.add_child(_pause_mode_desc_lbl)

	# Card B: Camera & Audio
	var opt_card: PanelContainer = _make_pause_card(Color(0.76, 0.58, 0.28, 0.40), Color(0.036, 0.034, 0.056, 0.94), 12)
	_pause_tab_opts_vb.add_child(opt_card)

	var opt_vb: VBoxContainer = VBoxContainer.new()
	opt_vb.add_theme_constant_override("separation", 8)
	opt_card.add_child(opt_vb)

	var opt_hdr: Label = Label.new()
	opt_hdr.text = "CÁMARA Y SONIDO"
	opt_hdr.add_theme_font_size_override("font_size", 12)
	opt_hdr.add_theme_color_override("font_color", Color(0.92, 0.76, 0.42, 1.0))
	opt_vb.add_child(opt_hdr)

	var cam_row: HBoxContainer = HBoxContainer.new()
	cam_row.add_theme_constant_override("separation", 8)
	opt_vb.add_child(cam_row)

	_pause_cam_btn = Button.new()
	_pause_cam_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_cam_btn.size_flags_stretch_ratio = 1.65
	_pause_cam_btn.custom_minimum_size = Vector2(0, 32)
	_pause_cam_btn.focus_mode = Control.FOCUS_NONE
	_pause_cam_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(_pause_cam_btn, Color(0.92, 0.76, 0.42, 1.0), false, false)
	_pause_cam_btn.pressed.connect(func() -> void:
		GameManager.camera_cycle_requested.emit()
	)
	cam_row.add_child(_pause_cam_btn)

	_pause_rot_btn = Button.new()
	_pause_rot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_rot_btn.size_flags_stretch_ratio = 1.0
	_pause_rot_btn.custom_minimum_size = Vector2(0, 32)
	_pause_rot_btn.focus_mode = Control.FOCUS_NONE
	_pause_rot_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(_pause_rot_btn, Color(0.76, 0.64, 0.42, 1.0), false, false)
	_pause_rot_btn.pressed.connect(func() -> void:
		GameManager.camera_rotate_requested.emit(1)
	)
	cam_row.add_child(_pause_rot_btn)

	var vol_row: HBoxContainer = HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 6)
	opt_vb.add_child(vol_row)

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
	_style_shop_btn(vol_down, Color(0.72, 0.70, 0.80, 1.0), false, false)
	vol_down.pressed.connect(func() -> void:
		GameManager.set_master_volume_percent(GameManager.master_volume_percent - 10)
	)
	vol_row.add_child(vol_down)

	_pause_vol_bar = ProgressBar.new()
	_pause_vol_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_vol_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pause_vol_bar.custom_minimum_size = Vector2(0, 24)
	_pause_vol_bar.min_value = 0.0
	_pause_vol_bar.max_value = 100.0
	_pause_vol_bar.show_percentage = false
	var vbg: StyleBoxFlat = StyleBoxFlat.new()
	vbg.bg_color = Color(0.08, 0.075, 0.12, 1.0)
	vbg.border_color = Color(0.46, 0.40, 0.32, 0.70)
	vbg.set_border_width_all(1)
	vbg.set_corner_radius_all(5)
	var vfill: StyleBoxFlat = StyleBoxFlat.new()
	vfill.bg_color = Color(0.80, 0.60, 0.24, 0.90)
	vfill.set_corner_radius_all(4)
	_pause_vol_bar.add_theme_stylebox_override("background", vbg)
	_pause_vol_bar.add_theme_stylebox_override("fill", vfill)
	vol_row.add_child(_pause_vol_bar)

	_pause_vol_lbl = Label.new()
	_pause_vol_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_vol_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_vol_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pause_vol_lbl.add_theme_font_size_override("font_size", 11)
	_pause_vol_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.90, 1.0))
	_pause_vol_bar.add_child(_pause_vol_lbl)

	var vol_up: Button = Button.new()
	vol_up.text = "+"
	vol_up.custom_minimum_size = Vector2(32, 30)
	vol_up.focus_mode = Control.FOCUS_NONE
	vol_up.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(vol_up, Color(0.72, 0.70, 0.80, 1.0), false, false)
	vol_up.pressed.connect(func() -> void:
		GameManager.set_master_volume_percent(GameManager.master_volume_percent + 10)
	)
	vol_row.add_child(vol_up)

	_pause_mute_btn = Button.new()
	_pause_mute_btn.custom_minimum_size = Vector2(88, 30)
	_pause_mute_btn.focus_mode = Control.FOCUS_NONE
	_pause_mute_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(_pause_mute_btn, Color(0.88, 0.44, 0.40, 1.0), false, false)
	_pause_mute_btn.pressed.connect(func() -> void:
		GameManager.set_master_volume_percent(100 if GameManager.master_volume_percent <= 0 else 0)
	)
	vol_row.add_child(_pause_mute_btn)

	# Card C: Keycaps Reference Grid
	var keys_card: PanelContainer = _make_pause_card(Color(0.46, 0.44, 0.54, 0.36), Color(0.036, 0.034, 0.056, 0.94), 12)
	_pause_tab_opts_vb.add_child(keys_card)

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
		keys_grid.add_child(_make_pause_keycap(str(pair[0]), str(pair[1])))

	# Bottom Nav inside Options tab
	var opt_bot: HBoxContainer = HBoxContainer.new()
	opt_bot.add_theme_constant_override("separation", 8)
	_pause_tab_opts_vb.add_child(opt_bot)

	var back_game_btn: Button = Button.new()
	back_game_btn.text = "← Volver a Partida"
	back_game_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_game_btn.custom_minimum_size = Vector2(0, 38)
	back_game_btn.focus_mode = Control.FOCUS_NONE
	back_game_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(back_game_btn, Color(0.76, 0.64, 0.42, 1.0), false, false)
	back_game_btn.add_theme_font_size_override("font_size", 13)
	back_game_btn.pressed.connect(func() -> void:
		_set_pause_tab(0)
	)
	opt_bot.add_child(back_game_btn)

	var opt_resume_btn: Button = Button.new()
	opt_resume_btn.text = "Reanudar [ESC]"
	opt_resume_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_resume_btn.custom_minimum_size = Vector2(0, 38)
	opt_resume_btn.focus_mode = Control.FOCUS_NONE
	opt_resume_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(opt_resume_btn, Color(0.96, 0.78, 0.34, 1.0), false, true)
	opt_resume_btn.add_theme_font_size_override("font_size", 13)
	opt_resume_btn.pressed.connect(_close_pause_menu)
	opt_bot.add_child(opt_resume_btn)


func _refresh_pause_overlay() -> void:
	if _pause_overlay == null:
		return
	if _pause_tab_game_vb != null:
		_pause_tab_game_vb.visible = (_pause_tab == 0)
	if _pause_tab_opts_vb != null:
		_pause_tab_opts_vb.visible = (_pause_tab == 1)
	for t_i: int in range(_pause_tab_btns.size()):
		var t_active: bool = (t_i == _pause_tab)
		_style_shop_btn(_pause_tab_btns[t_i], Color(0.96, 0.78, 0.34, 1.0) if t_active else Color(0.54, 0.56, 0.68, 1.0), false, t_active)

	var w: Dictionary = GameManager.get_equipped_weapon()
	var lvl: int = GameManager.get_weapon_level()
	var lvl_txt: String = " +%d" % lvl if lvl > 0 else ""
	if _pause_weapon_lbl != null:
		_pause_weapon_lbl.text = "%s%s" % [str(w.get("title", "Espada del Vigía")), lvl_txt]
	if _pause_weapon_icon != null:
		_pause_weapon_icon.texture = _resolve_texture(str(w.get("icon", "")), str(w.get("fallback_icon", "")))
	if _pause_summary_lbl != null:
		var biome: Dictionary = GameManager.get_biome_data(GameManager.current_room_depth)
		var nm_str: String = " [Pesadilla]" if GameManager.nightmare_mode else ""
		_pause_summary_lbl.text = "Nv. %d  •  Piso %d/%d  •  %s%s" % [
			GameManager.hero_level,
			GameManager.current_room_depth,
			GameManager.MAX_CAMPAIGN_FLOOR,
			str(biome.get("name", "Cripta")),
			nm_str,
		]
	if _pause_gold_lbl != null:
		_pause_gold_lbl.text = "Oro: %d" % GameManager.gold
	if _pause_relics_lbl != null:
		_pause_relics_lbl.text = "Reliquias: %d/%d" % [GameManager.active_relics.size(), GameManager.MAX_RELIC_SLOTS]
	if _pause_active_cfg_lbl != null:
		_pause_active_cfg_lbl.text = "Control: %s  •  Vista: %s (%d°)" % [
			GameManager.get_control_mode_name(),
			GameManager.get_camera_view_name(),
			posmod(GameManager.camera_yaw_step, 4) * 90,
		]

	for i: int in range(_pause_mode_btns.size()):
		var active: bool = (i == GameManager.control_mode)
		var btn: Button = _pause_mode_btns[i]
		var prefix: String = "✓ " if active else ""
		btn.text = prefix + GameManager.CONTROL_MODE_NAMES[i]
		_style_shop_btn(btn, Color(0.96, 0.80, 0.34, 1.0) if active else Color(0.46, 0.80, 0.94, 1.0), false, active)
	if _pause_mode_desc_lbl != null:
		_pause_mode_desc_lbl.text = GameManager.get_control_mode_desc()
	if _pause_cam_btn != null:
		_pause_cam_btn.text = "Vista: %s [V]" % GameManager.get_camera_view_name()
	if _pause_rot_btn != null:
		_pause_rot_btn.text = "Giro: %d°" % (posmod(GameManager.camera_yaw_step, 4) * 90)
	if _pause_vol_bar != null:
		_pause_vol_bar.value = float(GameManager.master_volume_percent)
	if _pause_vol_lbl != null:
		_pause_vol_lbl.text = "%d%%" % GameManager.master_volume_percent
	if _pause_mute_btn != null:
		_pause_mute_btn.text = "Activar" if GameManager.master_volume_percent <= 0 else "Silenciar"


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


func _resolve_texture(icon_path: String, fallback_path: String = "") -> Texture2D:
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		return load(icon_path) as Texture2D
	if not fallback_path.is_empty() and ResourceLoader.exists(fallback_path):
		return load(fallback_path) as Texture2D
	return null


func _make_framed_icon(icon_path: String, box_size: int, accent: Color, corner_r: int = 8, fallback_path: String = "") -> PanelContainer:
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
	var tex: Texture2D = _resolve_texture(icon_path, fallback_path)
	if tex != null:
		icon_rect.texture = tex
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
	pill_style.content_margin_left = 8.0
	pill_style.content_margin_right = 8.0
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


func _make_recipe_chip(icon_path: String, fallback_path: String, have: int, need: int) -> PanelContainer:
	var met: bool = have >= need
	var accent: Color = Color(0.32, 0.88, 0.56, 1.0) if met else Color(0.96, 0.36, 0.38, 1.0)
	var p: PanelContainer = PanelContainer.new()
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(accent.r, accent.g, accent.b, 0.14)
	st.border_color = Color(accent.r, accent.g, accent.b, 0.58)
	st.set_border_width_all(1)
	st.set_corner_radius_all(7)
	st.content_margin_left = 5.0
	st.content_margin_right = 6.0
	st.content_margin_top = 2.0
	st.content_margin_bottom = 2.0
	p.add_theme_stylebox_override("panel", st)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 3)
	p.add_child(hb)

	var tex: Texture2D = _resolve_texture(icon_path, fallback_path)
	if tex != null:
		var tr: TextureRect = TextureRect.new()
		tr.custom_minimum_size = Vector2(16, 16)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = tex
		hb.add_child(tr)

	var lbl: Label = Label.new()
	lbl.text = "%d/%d" % [mini(have, need), need]
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", accent.lightened(0.25))
	hb.add_child(lbl)
	return p


func _roll_shop_inventory(force_high_rarity: bool = false) -> void:
	_shop_stock = GameManager.roll_shop_relics(force_high_rarity)
	_shop_gadgets.clear()
	for gid: String in GameManager.roll_shop_gadgets(4):
		_shop_gadgets.append({"id": gid, "stock": 2 if gid == "fire_flask" else 1})


func _open_shop_modal() -> void:
	if _shop_overlay == null:
		_create_shop_overlay()
	if _shop_stock_floor != GameManager.current_room_depth:
		_shop_stock_floor = GameManager.current_room_depth
		_roll_shop_inventory(false)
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
	panel.custom_minimum_size = Vector2(1100, 648)
	var pstyle: StyleBoxFlat = StyleBoxFlat.new()
	pstyle.bg_color = Color(0.055, 0.048, 0.08, 0.985)
	pstyle.border_color = Color(0.76, 0.56, 0.24, 1.0)
	pstyle.set_border_width_all(2)
	pstyle.set_corner_radius_all(12)
	pstyle.shadow_color = Color(0.0, 0.0, 0.0, 0.72)
	pstyle.shadow_size = 24
	pstyle.set_content_margin_all(18)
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

	var cur_act: int = clampi((GameManager.current_room_depth - 1) / 10 + 1, 1, 5)

	# --- 1. Header Bar: Title + Visual Wallet Pills + Smart Sell + Close ---
	var header: HBoxContainer = HBoxContainer.new()
	header.custom_minimum_size = Vector2(0, 38)
	header.add_theme_constant_override("separation", 8)
	_shop_content.add_child(header)

	var h_title: Label = Label.new()
	h_title.text = "MERCADER ERRANTE • ACTO %d" % cur_act
	h_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h_title.add_theme_font_size_override("font_size", 20)
	h_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.34, 1.0))
	header.add_child(h_title)

	header.add_child(_make_wallet_pill("ORO: %d" % GameManager.gold, "", Color(1.0, 0.80, 0.28, 1.0)))
	header.add_child(_make_wallet_pill(
		"×%d" % GameManager.boss_cores,
		"res://assets/icons/loot/loot_boss_heart.png",
		Color(0.92, 0.32, 0.42, 1.0) if GameManager.boss_cores > 0 else Color(0.46, 0.42, 0.48, 1.0)
	))
	var ingot_cnt: int = int(GameManager.loot_bag.get("cursed_ingot", 0))
	if ingot_cnt > 0 or GameManager.current_room_depth >= 6:
		header.add_child(_make_wallet_pill(
			"×%d" % ingot_cnt,
			"res://assets/icons/loot/loot_cursed_ingot.png",
			Color(1.0, 0.56, 0.16, 1.0) if ingot_cnt > 0 else Color(0.46, 0.42, 0.48, 1.0),
			"res://assets/icons/loot/loot_brute_plate.png"
		))
	var shard_cnt: int = int(GameManager.loot_bag.get("abyss_shard", 0))
	if shard_cnt > 0 or GameManager.current_room_depth >= 30:
		header.add_child(_make_wallet_pill(
			"×%d" % shard_cnt,
			"res://assets/icons/loot/loot_abyss_shard.png",
			Color(0.76, 0.36, 1.0, 1.0) if shard_cnt > 0 else Color(0.46, 0.42, 0.48, 1.0),
			"res://assets/icons/loot/loot_wraith_essence.png"
		))
	header.add_child(_make_wallet_pill(
		"%d/%d" % [GameManager.flask_charges, GameManager.MAX_FLASKS],
		"res://assets/icons/shop/icon_blood_flask.png",
		Color(0.92, 0.24, 0.28, 1.0)
	))

	var common_val: int = GameManager.get_common_loot_value()
	if common_val > 0:
		var q_sell: Button = Button.new()
		q_sell.text = "Vender Común (+%d)" % common_val
		q_sell.custom_minimum_size = Vector2(0, 34)
		q_sell.focus_mode = Control.FOCUS_NONE
		q_sell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_style_shop_btn(q_sell, Color(0.26, 0.84, 0.48, 1.0), false, false)
		q_sell.pressed.connect(func() -> void:
			if GameManager.sell_common_loot() > 0:
				_rebuild_shop_contents()
		)
		header.add_child(q_sell)

	var close_btn: Button = Button.new()
	close_btn.text = "Cerrar [ESC]"
	close_btn.custom_minimum_size = Vector2(104, 34)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_shop_btn(close_btn, Color(0.72, 0.42, 0.42, 1.0), false, false)
	close_btn.pressed.connect(_close_shop_modal)
	header.add_child(close_btn)

	# --- 2. Thin Gold Divider & 4 Visual Category Tabs ---
	var sep: HSeparator = HSeparator.new()
	var sep_st: StyleBoxLine = StyleBoxLine.new()
	sep_st.color = Color(0.76, 0.56, 0.24, 0.30)
	sep_st.thickness = 1
	sep.add_theme_stylebox_override("separator", sep_st)
	_shop_content.add_child(sep)

	var tabs_bar: HBoxContainer = HBoxContainer.new()
	tabs_bar.custom_minimum_size = Vector2(0, 40)
	tabs_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs_bar.add_theme_constant_override("separation", 10)
	_shop_content.add_child(tabs_bar)

	var cur_w: Dictionary = GameManager.get_equipped_weapon()
	tabs_bar.add_child(_make_shop_tab_btn("[1] ESPADAS (%d/10)" % GameManager.owned_weapons.size(), str(cur_w["icon"]), 0, Color(1.0, 0.78, 0.30, 1.0), str(cur_w.get("fallback_icon", ""))))
	tabs_bar.add_child(_make_shop_tab_btn("[2] ARTILUGIOS", "res://assets/icons/gadgets/gadget_fire_flask.png", 1, Color(1.0, 0.48, 0.22, 1.0), "res://assets/icons/shop/icon_blood_flask.png"))
	tabs_bar.add_child(_make_shop_tab_btn(
		"[3] RELIQUIAS  %d/%d" % [GameManager.active_relics.size(), GameManager.MAX_RELIC_SLOTS],
		"res://assets/icons/relics/runic_shield.png",
		2,
		Color(0.42, 0.78, 1.0, 1.0)
	))
	var loot_cnt: int = GameManager.get_loot_total_count()
	var loot_tab_lbl: String = "[4] BOTÍN  ×%d" % loot_cnt if loot_cnt > 0 else "[4] BOTÍN"
	tabs_bar.add_child(_make_shop_tab_btn(loot_tab_lbl, "res://assets/icons/loot/loot_skeleton_skull.png", 3, Color(0.42, 0.90, 0.56, 1.0)))

	# --- 3. Active Tab Body ---
	var body: VBoxContainer = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	_shop_content.add_child(body)

	match _shop_tab:
		0: _build_shop_weapons_tab(body)
		1: _build_shop_gadgets_tab(body)
		2: _build_shop_relics_tab(body)
		_: _build_shop_loot_tab(body)


func _make_wallet_pill(text: String, icon_path: String, accent: Color, fallback_path: String = "") -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.custom_minimum_size = Vector2(0, 32)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.09, 0.08, 0.13, 0.96)
	st.border_color = Color(accent.r, accent.g, accent.b, 0.55)
	st.set_border_width_all(1)
	st.set_corner_radius_all(16)
	st.content_margin_left = 10.0
	st.content_margin_right = 10.0
	st.content_margin_top = 4.0
	st.content_margin_bottom = 4.0
	p.add_theme_stylebox_override("panel", st)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 5)
	p.add_child(hb)

	var tex: Texture2D = _resolve_texture(icon_path, fallback_path)
	if tex != null:
		var tr: TextureRect = TextureRect.new()
		tr.custom_minimum_size = Vector2(18, 18)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = tex
		hb.add_child(tr)

	var lbl: Label = Label.new()
	lbl.text = text
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", accent.lightened(0.20))
	hb.add_child(lbl)
	return p


func _make_shop_tab_btn(title: String, icon_path: String, tab_idx: int, accent: Color, fallback_path: String = "") -> Button:
	var active: bool = (_shop_tab == tab_idx)
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(218, 38)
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
	hb.add_theme_constant_override("separation", 7)
	btn.add_child(hb)

	var tex: Texture2D = _resolve_texture(icon_path, fallback_path)
	if tex != null:
		var ic: TextureRect = TextureRect.new()
		ic.custom_minimum_size = Vector2(20, 20)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.texture = tex
		hb.add_child(ic)

	var lbl: Label = Label.new()
	lbl.text = title
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88, 1.0) if active else Color(0.76, 0.72, 0.68, 1.0))
	hb.add_child(lbl)

	btn.pressed.connect(func() -> void:
		_shop_tab = tab_idx
		_rebuild_shop_contents()
	)
	return btn


func _build_shop_weapons_tab(body: VBoxContainer) -> void:
	# Top Action Duo: Blacksmith Forge (+1..+10) + Blood Flask
	var duo_row: HBoxContainer = HBoxContainer.new()
	duo_row.add_theme_constant_override("separation", 14)
	body.add_child(duo_row)

	var w_cur: Dictionary = GameManager.get_equipped_weapon()
	var w_lvl: int = GameManager.get_weapon_level()
	var f_cost: Dictionary = GameManager.get_weapon_forge_cost()
	var f_maxed: bool = bool(f_cost["maxed"])
	var f_g: int = int(f_cost["gold"])
	var f_c: int = int(f_cost["cores"])
	var f_loot: Dictionary = f_cost.get("loot", {}) as Dictionary
	var f_btn: String = "FORJA MÁX (+10)" if f_maxed else "FORJAR +%d • %d ORO" % [w_lvl + 1, f_g]
	var f_dis: bool = f_maxed or GameManager.gold < f_g or GameManager.boss_cores < f_c or not GameManager.can_afford_loot(f_loot)
	var f_pills: Array[String] = ["+%d → +%d" % [w_lvl, w_lvl + 1], "+%d%% DAÑO" % int(roundf(GameManager.FORGE_DMG_BONUS_RATE * 100.0))]
	if f_maxed:
		f_pills = ["NIVEL +10", "POTENCIA MÁX"]
	var forge_card: PanelContainer = _make_shop_duo_card(
		"Forja: %s (+%d/%d)" % [str(w_cur["title"]), w_lvl, GameManager.MAX_FORGE_LEVEL],
		f_pills,
		"res://assets/icons/shop/icon_whetstone_forge.png",
		Color(1.0, 0.68, 0.24, 1.0),
		f_btn,
		f_dis,
		func() -> void:
			GameManager.upgrade_equipped_weapon()
			_rebuild_shop_contents(),
		0 if f_maxed else f_c,
		{} if f_maxed else f_loot
	)
	duo_row.add_child(forge_card)

	var flask_full: bool = GameManager.flask_charges >= GameManager.MAX_FLASKS
	var flask_dis: bool = flask_full or GameManager.gold < GameManager.FLASK_COST
	var flask_card: PanelContainer = _make_shop_duo_card(
		"Frasco de Sangre [Q]",
		["+%d%% VIDA" % int(roundf(GameManager.FLASK_HEAL_RATIO * 100.0)), "CARGAS %d/%d" % [GameManager.flask_charges, GameManager.MAX_FLASKS]],
		"res://assets/icons/shop/icon_blood_flask.png",
		Color(0.92, 0.24, 0.30, 1.0),
		"LLENO" if flask_full else "COMPRAR • %d ORO" % GameManager.FLASK_COST,
		flask_dis,
		func() -> void:
			GameManager.buy_flask()
			_rebuild_shop_contents()
	)
	duo_row.add_child(flask_card)

	# Bottom Area: Scrollable 5-column grid of all 10 Act 1-5 Swords
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	var swords_grid: GridContainer = GridContainer.new()
	swords_grid.columns = 5
	swords_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	swords_grid.add_theme_constant_override("h_separation", 10)
	swords_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(swords_grid)

	for wid: String in GameManager.WEAPON_ORDER:
		swords_grid.add_child(_make_shop_sword_card(wid))


func _make_shop_duo_card(title: String, pills: Array[String], icon_path: String, accent: Color, btn_txt: String, disabled: bool, on_click: Callable, extra_cores: int = 0, extra_loot: Dictionary = {}) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.custom_minimum_size = Vector2(0, 92)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.085, 0.072, 0.115, 0.97)
	st.border_color = accent.darkened(0.14)
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.content_margin_left = 12.0
	st.content_margin_right = 12.0
	st.content_margin_top = 10.0
	st.content_margin_bottom = 10.0
	pc.add_theme_stylebox_override("panel", st)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	pc.add_child(hb)

	hb.add_child(_make_framed_icon(icon_path, 68, accent, 8))

	var mid: VBoxContainer = VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 5)
	hb.add_child(mid)

	var tl: Label = Label.new()
	tl.text = title
	tl.add_theme_font_size_override("font_size", 14)
	tl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 1.0))
	mid.add_child(tl)

	var pills_row: HBoxContainer = HBoxContainer.new()
	pills_row.add_theme_constant_override("separation", 5)
	mid.add_child(pills_row)
	for ptxt: String in pills:
		pills_row.add_child(_make_stat_pill(ptxt, accent, 11, false))
	if extra_cores > 0:
		pills_row.add_child(_make_recipe_chip("res://assets/icons/loot/loot_boss_heart.png", "", GameManager.boss_cores, extra_cores))
	for lid_var: Variant in extra_loot.keys():
		var lid: String = str(lid_var)
		var item: Dictionary = GameManager.LOOT_CATALOG.get(lid, {}) as Dictionary
		pills_row.add_child(_make_recipe_chip(
			str(item.get("icon", "")),
			str(item.get("fallback_icon", "")),
			int(GameManager.loot_bag.get(lid, 0)),
			int(extra_loot[lid_var])
		))

	var act_btn: Button = Button.new()
	act_btn.text = btn_txt
	act_btn.disabled = disabled
	act_btn.custom_minimum_size = Vector2(162, 40)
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
	var act_req: int = int(w.get("act_req", 1))
	var act_unlocked: bool = GameManager.is_weapon_act_unlocked(wid)
	var owned: bool = bool(GameManager.owned_weapons.get(wid, false))
	var equipped: bool = (GameManager.equipped_weapon_id == wid)
	var w_lvl: int = GameManager.get_weapon_level(wid)
	var g_req: int = int(w["price"])
	var c_req: int = int(w.get("core_cost", 0))
	var l_req: Dictionary = w.get("loot_cost", {}) as Dictionary
	var can_buy: bool = act_unlocked and GameManager.gold >= g_req and GameManager.boss_cores >= c_req and GameManager.can_afford_loot(l_req)
	var dis: bool = equipped or (not owned and not can_buy)

	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.custom_minimum_size = Vector2(190, 316)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.11, 0.095, 0.14, 0.99) if equipped else (Color(0.08, 0.068, 0.108, 0.97) if act_unlocked else Color(0.055, 0.048, 0.072, 0.85))
	st.border_color = accent.lightened(0.22) if equipped else (accent.darkened(0.18) if act_unlocked else Color(0.32, 0.24, 0.30, 0.72))
	st.set_border_width_all(3 if equipped else 2)
	st.set_corner_radius_all(10)
	st.shadow_color = Color(accent.r, accent.g, accent.b, 0.35 if equipped else 0.12)
	st.shadow_size = 10 if equipped else 5
	st.set_content_margin_all(9)
	pc.add_theme_stylebox_override("panel", st)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	vb.modulate = Color.WHITE if (act_unlocked or owned) else Color(0.75, 0.72, 0.78, 0.85)
	pc.add_child(vb)

	# Top status badge
	var tag_row: HBoxContainer = HBoxContainer.new()
	tag_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(tag_row)
	var status_txt: String = "EQUIPADA" if equipped else ("EN POSESIÓN" if owned else ("BLOQ. ACTO %d" % act_req if not act_unlocked else "A%d • %s" % [act_req, str(w.get("tier_tag", "ARMA"))]))
	var status_col: Color = Color(1.0, 0.82, 0.30, 1.0) if equipped else (Color(0.42, 0.88, 0.64, 1.0) if owned else (Color(0.92, 0.40, 0.36, 1.0) if not act_unlocked else accent))
	tag_row.add_child(_make_stat_pill(status_txt, status_col, 10, false))

	# Framed artwork (88x88)
	var art_c: CenterContainer = CenterContainer.new()
	vb.add_child(art_c)
	art_c.add_child(_make_framed_icon(str(w["icon"]), 88, accent, 8, str(w.get("fallback_icon", ""))))

	# Weapon Name (+forge level if > 0)
	var tl: Label = Label.new()
	var lvl_suf: String = " +%d" % w_lvl if w_lvl > 0 else ""
	tl.text = "%s%s" % [str(w["title"]), lvl_suf]
	tl.custom_minimum_size = Vector2(0, 32)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD
	tl.add_theme_font_size_override("font_size", 13)
	tl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 1.0))
	vb.add_child(tl)

	# Concise Stat Pills
	var pbox: VBoxContainer = VBoxContainer.new()
	pbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pbox.alignment = BoxContainer.ALIGNMENT_CENTER
	pbox.add_theme_constant_override("separation", 3)
	vb.add_child(pbox)
	var raw_pills: Variant = w.get("stats_pills", [])
	var pills_arr: Array = raw_pills as Array if raw_pills is Array else []
	for p_item: Variant in pills_arr:
		pbox.add_child(_make_stat_pill(str(p_item), accent, 10, true))

	# Compact Trophy/Core Recipe Row (only when unowned)
	if not owned and (c_req > 0 or not l_req.is_empty()):
		var rec_row: HBoxContainer = HBoxContainer.new()
		rec_row.alignment = BoxContainer.ALIGNMENT_CENTER
		rec_row.add_theme_constant_override("separation", 4)
		vb.add_child(rec_row)
		for lid_var: Variant in l_req.keys():
			var lid: String = str(lid_var)
			var litem: Dictionary = GameManager.LOOT_CATALOG.get(lid, {}) as Dictionary
			rec_row.add_child(_make_recipe_chip(
				str(litem.get("icon", "")),
				str(litem.get("fallback_icon", "")),
				int(GameManager.loot_bag.get(lid, 0)),
				int(l_req[lid_var])
			))
		if c_req > 0:
			rec_row.add_child(_make_recipe_chip("res://assets/icons/loot/loot_boss_heart.png", "", GameManager.boss_cores, c_req))

	# Action Button
	var b_txt: String = "EQUIPADA" if equipped else ("EQUIPAR" if owned else ("REQUIERE ACTO %d" % act_req if not act_unlocked else "FORJAR • %d ORO" % g_req))
	var b: Button = Button.new()
	b.text = b_txt
	b.disabled = dis
	b.custom_minimum_size = Vector2(0, 34)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_ARROW if dis else Control.CURSOR_POINTING_HAND
	_style_shop_btn(b, Color(0.32, 0.86, 0.62, 1.0) if (owned and not equipped) else accent, dis, equipped)
	b.pressed.connect(func() -> void:
		GameManager.buy_or_equip_weapon(wid)
		_rebuild_shop_contents()
	)
	vb.add_child(b)
	return pc


func _build_shop_gadgets_tab(body: VBoxContainer) -> void:
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 10)
	body.add_child(top_bar)

	top_bar.add_child(_make_stat_pill("BOMBAS [F/DER]: %d/%d" % [GameManager.fire_bombs, GameManager.MAX_FIRE_BOMBS], Color(1.0, 0.46, 0.18, 1.0), 12, false))
	if GameManager.oil_floors_left > 0:
		top_bar.add_child(_make_stat_pill("ACEITE: %dP" % GameManager.oil_floors_left, Color(1.0, 0.78, 0.24, 1.0), 12, false))
	if GameManager.frost_floors_left > 0:
		top_bar.add_child(_make_stat_pill("ESCARCHA: %dP" % GameManager.frost_floors_left, Color(0.36, 0.88, 1.0, 1.0), 12, false))
	if GameManager.lantern_floors_left > 0:
		top_bar.add_child(_make_stat_pill("LINTERNA: %dP" % GameManager.lantern_floors_left, Color(0.68, 0.38, 1.0, 1.0), 12, false))
	if GameManager.ward_totems > 0:
		top_bar.add_child(_make_stat_pill("TÓTEM: %d/%d" % [GameManager.ward_totems, GameManager.MAX_WARD_TOTEMS], Color(0.32, 0.68, 1.0, 1.0), 12, false))
	if GameManager.smuggler_seals > 0:
		top_bar.add_child(_make_stat_pill("SELLOS: ×%d" % GameManager.smuggler_seals, Color(0.92, 0.30, 0.42, 1.0), 12, false))

	var rr_cost: int = GameManager.get_shop_reroll_cost()
	var rr_btn: Button = Button.new()
	rr_btn.text = "Renovar Stock (%d ORO)" % rr_cost
	rr_btn.disabled = GameManager.gold < rr_cost
	rr_btn.custom_minimum_size = Vector2(180, 32)
	rr_btn.focus_mode = Control.FOCUS_NONE
	rr_btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if rr_btn.disabled else Control.CURSOR_POINTING_HAND
	_style_shop_btn(rr_btn, Color(1.0, 0.78, 0.30, 1.0), rr_btn.disabled, false)
	rr_btn.pressed.connect(func() -> void:
		if GameManager.spend_reroll_gold():
			_roll_shop_inventory(false)
			_rebuild_shop_contents()
	)
	top_bar.add_child(rr_btn)

	var gad_row: HBoxContainer = HBoxContainer.new()
	gad_row.alignment = BoxContainer.ALIGNMENT_CENTER
	gad_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gad_row.add_theme_constant_override("separation", 16)
	body.add_child(gad_row)

	for entry: Dictionary in _shop_gadgets:
		gad_row.add_child(_make_shop_gadget_card(entry))


func _make_shop_gadget_card(entry: Dictionary) -> PanelContainer:
	var gid: String = str(entry.get("id", ""))
	var stock_left: int = int(entry.get("stock", 0))
	var g: Dictionary = GameManager.GADGET_CATALOG[gid] as Dictionary
	var accent: Color = g["accent"] as Color
	var price: int = GameManager.get_gadget_price(gid)
	var at_cap: bool = GameManager.is_gadget_at_cap(gid)
	var sold_out: bool = stock_left <= 0
	var dis: bool = sold_out or at_cap or GameManager.gold < price
	var b_txt: String = "AGOTADO" if sold_out else ("AL MÁXIMO" if at_cap else "COMPRAR • %d ORO" % price)

	var pc: PanelContainer = PanelContainer.new()
	pc.custom_minimum_size = Vector2(236, 386)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.08, 0.068, 0.11, 0.98)
	st.border_color = accent.darkened(0.14)
	st.set_border_width_all(2)
	st.set_corner_radius_all(10)
	st.shadow_color = Color(accent.r, accent.g, accent.b, 0.18)
	st.shadow_size = 9
	st.set_content_margin_all(12)
	pc.add_theme_stylebox_override("panel", st)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.modulate = Color.WHITE if not sold_out else Color(0.65, 0.62, 0.68, 0.80)
	pc.add_child(vb)

	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 6)
	vb.add_child(top_bar)
	top_bar.add_child(_make_stat_pill(str(g.get("tag", "ARTILUGIO")), accent, 11, false))
	top_bar.add_child(_make_stat_pill("STOCK %d" % stock_left, Color(0.75, 0.72, 0.66, 1.0), 11, false))

	var art_c: CenterContainer = CenterContainer.new()
	vb.add_child(art_c)
	art_c.add_child(_make_framed_icon(str(g.get("icon", "")), 132, accent, 8, str(g.get("fallback_icon", ""))))

	var tl: Label = Label.new()
	tl.text = str(g["title"])
	tl.custom_minimum_size = Vector2(0, 42)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD
	tl.add_theme_font_size_override("font_size", 16)
	tl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86, 1.0))
	vb.add_child(tl)

	var sbox: VBoxContainer = VBoxContainer.new()
	sbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sbox.alignment = BoxContainer.ALIGNMENT_CENTER
	sbox.add_theme_constant_override("separation", 4)
	vb.add_child(sbox)
	var raw_pills: Variant = g.get("pills", [])
	var plist: Array = raw_pills as Array if raw_pills is Array else []
	for p_item: Variant in plist:
		sbox.add_child(_make_stat_pill(str(p_item), accent, 12, false))

	var b: Button = Button.new()
	b.text = b_txt
	b.disabled = dis
	b.custom_minimum_size = Vector2(0, 38)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_ARROW if dis else Control.CURSOR_POINTING_HAND
	_style_shop_btn(b, accent, dis, sold_out)
	b.pressed.connect(func() -> void:
		if GameManager.buy_gadget(gid):
			entry["stock"] = maxi(stock_left - 1, 0)
			_rebuild_shop_contents()
	)
	vb.add_child(b)
	return pc


func _build_shop_relics_tab(body: VBoxContainer) -> void:
	var slots_full: bool = GameManager.active_relics.size() >= GameManager.MAX_RELIC_SLOTS
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 12)
	body.add_child(top_bar)

	top_bar.add_child(_make_stat_pill(
		"RANURAS ACTIVAS: %d / %d" % [GameManager.active_relics.size(), GameManager.MAX_RELIC_SLOTS],
		Color(0.96, 0.36, 0.38, 1.0) if slots_full else Color(0.42, 0.78, 1.0, 1.0),
		13,
		false
	))

	var rr_cost: int = GameManager.get_shop_reroll_cost()
	var rr_btn: Button = Button.new()
	rr_btn.text = "Renovar (%d ORO)" % rr_cost
	rr_btn.disabled = GameManager.gold < rr_cost
	rr_btn.custom_minimum_size = Vector2(150, 32)
	rr_btn.focus_mode = Control.FOCUS_NONE
	rr_btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if rr_btn.disabled else Control.CURSOR_POINTING_HAND
	_style_shop_btn(rr_btn, Color(1.0, 0.78, 0.30, 1.0), rr_btn.disabled, false)
	rr_btn.pressed.connect(func() -> void:
		if GameManager.spend_reroll_gold():
			_roll_shop_inventory(false)
			_rebuild_shop_contents()
	)
	top_bar.add_child(rr_btn)

	if GameManager.smuggler_seals > 0:
		var seal_btn: Button = Button.new()
		seal_btn.text = "Usar Sello (×%d) • ÉPICA+ -15%%" % GameManager.smuggler_seals
		seal_btn.custom_minimum_size = Vector2(226, 32)
		seal_btn.focus_mode = Control.FOCUS_NONE
		seal_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_style_shop_btn(seal_btn, Color(0.92, 0.30, 0.42, 1.0), false, false)
		seal_btn.pressed.connect(func() -> void:
			if GameManager.use_smuggler_seal_reroll():
				_roll_shop_inventory(true)
				_rebuild_shop_contents()
		)
		top_bar.add_child(seal_btn)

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
	pc.custom_minimum_size = Vector2(278, 392)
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
	vb.add_theme_constant_override("separation", 8)
	pc.add_child(vb)

	# Rarity badge row
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 6)
	vb.add_child(top_bar)
	top_bar.add_child(_make_stat_pill(str(u["rarity"]), accent, 12, false))
	if GameManager.shop_relic_discount > 0.0:
		top_bar.add_child(_make_stat_pill("-15% SELLO", Color(0.92, 0.30, 0.42, 1.0), 11, false))

	# Large Framed Artwork (144x144)
	var art_c: CenterContainer = CenterContainer.new()
	vb.add_child(art_c)
	art_c.add_child(_make_framed_icon(str(u["icon"]), 144, accent, 8))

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
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	body.add_child(grid)

	for lid: String in GameManager.LOOT_ORDER:
		if not GameManager.LOOT_CATALOG.has(lid):
			continue
		var item: Dictionary = GameManager.LOOT_CATALOG[lid] as Dictionary
		var is_core: bool = (lid == "boss_heart")
		var qty: int = GameManager.boss_cores if is_core else int(GameManager.loot_bag.get(lid, 0))
		grid.add_child(_make_shop_loot_card(item, qty, is_core))

	var common_val: int = GameManager.get_common_loot_value()
	var total_val: int = GameManager.get_loot_total_value()
	var sell_row: HBoxContainer = HBoxContainer.new()
	sell_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sell_row.add_theme_constant_override("separation", 16)
	body.add_child(sell_row)

	var sell_common_btn: Button = Button.new()
	sell_common_btn.text = "VENDER BOTÍN COMÚN (+%d ORO)" % common_val if common_val > 0 else "SIN BOTÍN COMÚN"
	sell_common_btn.disabled = common_val <= 0
	sell_common_btn.custom_minimum_size = Vector2(300, 44)
	sell_common_btn.focus_mode = Control.FOCUS_NONE
	sell_common_btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if common_val <= 0 else Control.CURSOR_POINTING_HAND
	_style_shop_btn(sell_common_btn, Color(0.32, 0.88, 0.52, 1.0), common_val <= 0, false)
	sell_common_btn.pressed.connect(func() -> void:
		if GameManager.sell_common_loot() > 0:
			_rebuild_shop_contents()
	)
	sell_row.add_child(sell_common_btn)

	if total_val > common_val:
		var sell_all_btn: Button = Button.new()
		sell_all_btn.text = "VENDER TODO INCL. RAROS (+%d ORO)" % total_val
		sell_all_btn.custom_minimum_size = Vector2(300, 44)
		sell_all_btn.focus_mode = Control.FOCUS_NONE
		sell_all_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_style_shop_btn(sell_all_btn, Color(0.95, 0.62, 0.24, 1.0), false, false)
		sell_all_btn.pressed.connect(func() -> void:
			if GameManager.sell_all_loot() > 0:
				_rebuild_shop_contents()
		)
		sell_row.add_child(sell_all_btn)


func _make_shop_loot_card(item: Dictionary, qty: int, is_core: bool) -> PanelContainer:
	var lid: String = str(item["id"])
	var unit_val: int = int(item["value"])
	var has_qty: bool = qty > 0
	var is_rare_forge: bool = (lid == "cursed_ingot" or lid == "abyss_shard")
	var accent: Color = (Color(0.95, 0.34, 0.44, 1.0) if is_core else (Color(0.84, 0.44, 1.0, 1.0) if lid == "abyss_shard" else (Color(1.0, 0.56, 0.16, 1.0) if lid == "cursed_ingot" else Color(0.96, 0.78, 0.32, 1.0)))) if has_qty else Color(0.42, 0.40, 0.46, 1.0)

	var pc: PanelContainer = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.custom_minimum_size = Vector2(0, 174)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(0.09, 0.08, 0.125, 0.98) if has_qty else Color(0.06, 0.055, 0.08, 0.75)
	st.border_color = accent.darkened(0.10) if has_qty else Color(0.24, 0.22, 0.28, 0.65)
	st.set_border_width_all(2 if has_qty else 1)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(10)
	pc.add_theme_stylebox_override("panel", st)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.modulate = Color.WHITE if has_qty else Color(0.68, 0.66, 0.72, 0.72)
	pc.add_child(vb)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 10)
	vb.add_child(top_hb)

	top_hb.add_child(_make_framed_icon(str(item.get("icon", "")), 66, accent, 8, str(item.get("fallback_icon", ""))))

	var col: VBoxContainer = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 5)
	top_hb.add_child(col)

	var tl: Label = Label.new()
	tl.text = str(item["title"])
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD
	tl.add_theme_font_size_override("font_size", 14)
	tl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86, 1.0))
	col.add_child(tl)

	var pills_row: HBoxContainer = HBoxContainer.new()
	pills_row.add_theme_constant_override("separation", 5)
	col.add_child(pills_row)
	pills_row.add_child(_make_stat_pill("×%d" % qty, accent, 12, false))
	pills_row.add_child(_make_stat_pill("%d ORO" % unit_val, Color(0.78, 0.72, 0.56, 1.0), 11, false))

	if is_rare_forge or is_core:
		col.add_child(_make_stat_pill("FORJA / RECETA", accent, 10, false))

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	vb.add_child(btn_row)

	var sell_one: Button = Button.new()
	sell_one.text = "Vender 1 (+%d)" % unit_val
	sell_one.disabled = qty <= 0
	sell_one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_one.custom_minimum_size = Vector2(0, 30)
	sell_one.focus_mode = Control.FOCUS_NONE
	sell_one.mouse_default_cursor_shape = Control.CURSOR_ARROW if qty <= 0 else Control.CURSOR_POINTING_HAND
	_style_shop_btn(sell_one, accent, qty <= 0, false)
	sell_one.pressed.connect(func() -> void:
		GameManager.sell_loot_item(lid, 1)
		_rebuild_shop_contents()
	)
	btn_row.add_child(sell_one)

	if not is_core and qty > 1:
		var sell_stack: Button = Button.new()
		sell_stack.text = "Todo (+%d)" % (qty * unit_val)
		sell_stack.custom_minimum_size = Vector2(88, 30)
		sell_stack.focus_mode = Control.FOCUS_NONE
		sell_stack.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_style_shop_btn(sell_stack, Color(0.36, 0.88, 0.54, 1.0), false, false)
		sell_stack.pressed.connect(func() -> void:
			GameManager.sell_loot_item(lid, -1)
			_rebuild_shop_contents()
		)
		btn_row.add_child(sell_stack)

	return pc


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
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.92, 1.0))
	btn.add_theme_color_override("font_disabled_color", accent.lightened(0.22) if highlighted else Color(0.55, 0.52, 0.58, 0.90))
