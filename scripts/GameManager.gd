extends Node

signal stats_changed
signal room_changed(depth: int)
signal enemies_count_changed(remaining: int)
signal room_cleared(depth: int)
signal upgrade_selection_requested(options: Array[Dictionary], is_epic: bool)
signal upgrade_applied(upgrade_title: String)
signal shrine_selection_requested(pacts: Array[Dictionary])
signal banner_requested(title: String, subtitle: String)
signal camera_shake_requested(intensity: float, duration: float)
signal hitstop_requested(duration: float)
signal next_room_requested
signal game_over_triggered
signal victory_triggered
signal run_restarted
signal dash_cooldown_changed(ready_ratio: float)
signal boss_spawned(boss_name: String, max_hp: float)
signal boss_hp_changed(current_hp: float, max_hp: float, phase_two: bool)
signal boss_defeated
signal screen_flash_requested(color: Color, intensity: float)

const MAX_CAMPAIGN_FLOOR: int = 50
const BASE_MAX_HEALTH: float = 100.0
const BASE_ATTACK_DAMAGE: float = 20.0
const BASE_MOVE_SPEED: float = 6.0
const BASE_DASH_COOLDOWN: float = 1.2

const BIOMES: Array[Dictionary] = [
	{
		"act": 1,
		"name": "Cripta del Hierro Oxidado",
		"boss_name": "EL CARCELERO DEL ABISMO",
		"fog_color": Color(0.04, 0.036, 0.055, 1.0),
		"ambient_color": Color(0.11, 0.10, 0.15, 1.0),
		"torch_color": Color(1.0, 0.56, 0.22, 1.0),
		"dir_color": Color(0.48, 0.54, 0.68, 1.0),
	},
	{
		"act": 2,
		"name": "Catacumbas Pestilentes",
		"boss_name": "SEÑOR DEL OSARIO",
		"fog_color": Color(0.025, 0.055, 0.04, 1.0),
		"ambient_color": Color(0.08, 0.16, 0.12, 1.0),
		"torch_color": Color(0.58, 0.94, 0.42, 1.0),
		"dir_color": Color(0.40, 0.64, 0.52, 1.0),
	},
	{
		"act": 3,
		"name": "Claustro de Ceniza",
		"boss_name": "GUARDIÁN DE CENIZA",
		"fog_color": Color(0.065, 0.042, 0.028, 1.0),
		"ambient_color": Color(0.16, 0.11, 0.08, 1.0),
		"torch_color": Color(1.0, 0.44, 0.16, 1.0),
		"dir_color": Color(0.68, 0.48, 0.36, 1.0),
	},
	{
		"act": 4,
		"name": "Abismo Carmesí",
		"boss_name": "VERDUGO CARMESÍ",
		"fog_color": Color(0.075, 0.022, 0.032, 1.0),
		"ambient_color": Color(0.18, 0.06, 0.08, 1.0),
		"torch_color": Color(1.0, 0.28, 0.22, 1.0),
		"dir_color": Color(0.68, 0.34, 0.38, 1.0),
	},
	{
		"act": 5,
		"name": "Trono del Dreadvault",
		"boss_name": "EL SOBERANO DEL DREADVAULT",
		"fog_color": Color(0.052, 0.028, 0.085, 1.0),
		"ambient_color": Color(0.14, 0.08, 0.22, 1.0),
		"torch_color": Color(0.84, 0.38, 1.0, 1.0),
		"dir_color": Color(0.58, 0.42, 0.78, 1.0),
	},
]

const UPGRADE_POOL: Array[Dictionary] = [
	# --- COMUNES ---
	{
		"id": "sharp_edge",
		"title": "Filo Afilado",
		"description": "+25% de daño de ataque cuerpo a cuerpo.",
		"stats": ["+25% DAÑO"],
		"icon": "res://assets/icons/sharp_edge.png",
		"rarity": "COMÚN",
		"accent": Color(0.76, 0.74, 0.70, 1.0),
	},
	{
		"id": "light_boots",
		"title": "Botas Ligeras",
		"description": "+15% de velocidad de movimiento.",
		"stats": ["+15% VELOCIDAD"],
		"icon": "res://assets/icons/light_boots.png",
		"rarity": "COMÚN",
		"accent": Color(0.76, 0.74, 0.70, 1.0),
	},
	{
		"id": "stone_heart",
		"title": "Corazón de Piedra",
		"description": "+25 de vida máxima y cura 25 de vida actual.",
		"stats": ["+25 VIDA MÁX", "+25 CURACIÓN"],
		"icon": "res://assets/icons/stone_heart.png",
		"rarity": "COMÚN",
		"accent": Color(0.76, 0.74, 0.70, 1.0),
	},
	{
		"id": "quick_reflexes",
		"title": "Reflejos Rápidos",
		"description": "-25% de enfriamiento del Dash.",
		"stats": ["-25% CD DASH"],
		"icon": "res://assets/icons/quick_reflexes.png",
		"rarity": "COMÚN",
		"accent": Color(0.76, 0.74, 0.70, 1.0),
	},
	# --- RARAS ---
	{
		"id": "vampiric_edge",
		"title": "Filo Vampírico",
		"description": "Cura +4 de vida por cada enemigo derrotado.",
		"stats": ["+4 VIDA / BAJA"],
		"icon": "res://assets/icons/vampiric_edge.png",
		"rarity": "RARA",
		"accent": Color(0.32, 0.66, 0.94, 1.0),
	},
	{
		"id": "hawkeye",
		"title": "Ojo de Halcón",
		"description": "+20% de probabilidad de Golpe Crítico (×2 daño).",
		"stats": ["+20% CRÍTICO (×2)"],
		"icon": "res://assets/icons/hawkeye.png",
		"rarity": "RARA",
		"accent": Color(0.32, 0.66, 0.94, 1.0),
	},
	{
		"id": "steel_frenzy",
		"title": "Frenesí de Acero",
		"description": "+20% de velocidad de ataque cuerpo a cuerpo.",
		"stats": ["+20% VEL. ATAQUE"],
		"icon": "res://assets/icons/steel_frenzy.png",
		"rarity": "RARA",
		"accent": Color(0.32, 0.66, 0.94, 1.0),
	},
	{
		"id": "tempered_armor",
		"title": "Armadura Templada",
		"description": "-15% de daño recibido de todos los golpes.",
		"stats": ["-15% DAÑO RECIBIDO"],
		"icon": "res://assets/icons/tempered_armor.png",
		"rarity": "RARA",
		"accent": Color(0.32, 0.66, 0.94, 1.0),
	},
	# --- ÉPICAS ---
	{
		"id": "ash_wake",
		"title": "Estela de Ceniza",
		"description": "Al hacer Dash liberas una onda expansiva que daña enemigos cercanos.",
		"stats": ["ONDA EXPLOSIVA", "AL HACER DASH"],
		"icon": "res://assets/icons/ash_wake.png",
		"rarity": "ÉPICA",
		"accent": Color(0.74, 0.36, 0.95, 1.0),
	},
	{
		"id": "long_blade",
		"title": "Espada Larga",
		"description": "+35% de alcance en tus ataques cuerpo a cuerpo.",
		"stats": ["+35% ALCANCE"],
		"icon": "res://assets/icons/long_blade.png",
		"rarity": "ÉPICA",
		"accent": Color(0.74, 0.36, 0.95, 1.0),
	},
	{
		"id": "berserk_fury",
		"title": "Furia Berserker",
		"description": "+45% de daño adicional cuando tienes menos del 50% de vida.",
		"stats": ["+45% DAÑO", "SI VIDA < 50%"],
		"icon": "res://assets/icons/berserk_fury.png",
		"rarity": "ÉPICA",
		"accent": Color(0.74, 0.36, 0.95, 1.0),
	},
	{
		"id": "runic_shield",
		"title": "Escudo Rúnico",
		"description": "Ganas una barrera que absorbe 1 golpe gratis en cada sala.",
		"stats": ["BLOQUEA 1 GOLPE", "CADA SALA"],
		"icon": "res://assets/icons/runic_shield.png",
		"rarity": "ÉPICA",
		"accent": Color(0.74, 0.36, 0.95, 1.0),
	},
	# --- LEGENDARIAS ---
	{
		"id": "abyss_pact",
		"title": "Pacto del Abismo",
		"description": "+60% de daño de ataque y +25% de probabilidad de Crítico.",
		"stats": ["+60% DAÑO", "+25% CRÍTICO"],
		"icon": "res://assets/icons/abyss_pact.png",
		"rarity": "LEGENDARIA",
		"accent": Color(0.98, 0.74, 0.22, 1.0),
	},
	{
		"id": "immortal_heart",
		"title": "Corazón Inmortal",
		"description": "+75 de vida máxima, curación completa y +8 de robo de vida al matar.",
		"stats": ["+75 VIDA & CURA 100%", "+8 VIDA / BAJA"],
		"icon": "res://assets/icons/immortal_heart.png",
		"rarity": "LEGENDARIA",
		"accent": Color(0.98, 0.74, 0.22, 1.0),
	},
	{
		"id": "phantom_step",
		"title": "Paso Fantasmal",
		"description": "-45% de enfriamiento del Dash y onda expansiva explosiva doble.",
		"stats": ["-45% CD DASH", "DOBLE ONDA DASH"],
		"icon": "res://assets/icons/phantom_step.png",
		"rarity": "LEGENDARIA",
		"accent": Color(0.98, 0.74, 0.22, 1.0),
	},
	{
		"id": "sovereign_wrath",
		"title": "Furia del Soberano",
		"description": "+40% de daño, +30% velocidad de ataque y +25% alcance.",
		"stats": ["+40% DAÑO  +30% VEL", "+25% ALCANCE"],
		"icon": "res://assets/icons/sovereign_wrath.png",
		"rarity": "LEGENDARIA",
		"accent": Color(0.98, 0.74, 0.22, 1.0),
	},
]

const SHRINE_PACTS: Array[Dictionary] = [
	{
		"id": "blood_power",
		"title": "Pacto de Sangre",
		"cost": "-25% VIDA",
		"description": "Ganas +35% de daño de ataque permanente.",
		"stats": ["+35% DAÑO"],
		"icon": "res://assets/icons/blood_power.png",
		"accent": Color(0.90, 0.18, 0.18, 1.0),
	},
	{
		"id": "chalice_heal",
		"title": "Cáliz de Vitalidad",
		"cost": "SIN COSTE",
		"description": "Restaura +55% de tu vida máxima al instante.",
		"stats": ["+55% CURACIÓN"],
		"icon": "res://assets/icons/chalice_heal.png",
		"accent": Color(0.28, 0.84, 0.48, 1.0),
	},
	{
		"id": "relic_offering",
		"title": "Ofrenda de Reliquia",
		"cost": "-15 VIDA",
		"description": "Invocas una mejora Épica o Legendaria aleatoria.",
		"stats": ["RELIQUIA ÉPICA / LEG."],
		"icon": "res://assets/icons/relic_offering.png",
		"accent": Color(0.96, 0.72, 0.22, 1.0),
	},
]

var max_health: float = BASE_MAX_HEALTH
var current_health: float = BASE_MAX_HEALTH
var attack_damage: float = BASE_ATTACK_DAMAGE
var move_speed: float = BASE_MOVE_SPEED
var dash_cooldown: float = BASE_DASH_COOLDOWN
var attack_speed_mult: float = 1.0
var attack_range_mult: float = 1.0
var crit_chance: float = 0.05
var lifesteal_on_kill: float = 0.0
var damage_reduction: float = 0.0
var dash_shockwave_damage: float = 0.0
var berserk_bonus: float = 0.0
var has_runic_shield: bool = false
var room_shield_active: bool = false

var current_room_depth: int = 1
var enemies_remaining: int = 0
var enemies_killed: int = 0
var bosses_defeated: int = 0
var upgrades_collected: Array[String] = []
var is_game_over: bool = false
var is_victory_shown: bool = false
var endless_mode: bool = false
var is_choosing_upgrade: bool = false
var is_choosing_shrine: bool = false

var _sfx_library: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_pool_index: int = 0
var _ambient_player: AudioStreamPlayer = null
var _sfx_variants: Dictionary = {}
var _sfx_players_3d: Array[AudioStreamPlayer3D] = []
var _sfx_pool_index_3d: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	_ensure_input_map()
	_init_audio_pool()


func reset_run() -> void:
	max_health = BASE_MAX_HEALTH
	current_health = BASE_MAX_HEALTH
	attack_damage = BASE_ATTACK_DAMAGE
	move_speed = BASE_MOVE_SPEED
	dash_cooldown = BASE_DASH_COOLDOWN
	attack_speed_mult = 1.0
	attack_range_mult = 1.0
	crit_chance = 0.05
	lifesteal_on_kill = 0.0
	damage_reduction = 0.0
	dash_shockwave_damage = 0.0
	berserk_bonus = 0.0
	has_runic_shield = false
	room_shield_active = false

	current_room_depth = 1
	enemies_remaining = 0
	enemies_killed = 0
	bosses_defeated = 0
	upgrades_collected.clear()
	is_game_over = false
	is_victory_shown = false
	endless_mode = false
	is_choosing_upgrade = false
	is_choosing_shrine = false

	Engine.time_scale = 1.0
	get_tree().paused = false

	stats_changed.emit()
	room_changed.emit(current_room_depth)
	enemies_count_changed.emit(0)
	dash_cooldown_changed.emit(1.0)
	boss_defeated.emit()
	run_restarted.emit()


func get_biome_data(floor_num: int = -1) -> Dictionary:
	var f: int = current_room_depth if floor_num <= 0 else floor_num
	var idx: int = clampi((f - 1) / 10, 0, BIOMES.size() - 1)
	if f > MAX_CAMPAIGN_FLOOR:
		idx = ((f - 1) / 10) % BIOMES.size()
	return BIOMES[idx]


func is_boss_floor(floor_num: int = -1) -> bool:
	var f: int = current_room_depth if floor_num <= 0 else floor_num
	return f > 0 and (f % 10 == 0)


func is_final_boss_floor(floor_num: int = -1) -> bool:
	var f: int = current_room_depth if floor_num <= 0 else floor_num
	return f > 0 and (f % 50 == 0)


func is_epic_chest_floor(floor_num: int = -1) -> bool:
	var f: int = current_room_depth if floor_num <= 0 else floor_num
	return f > 0 and (f % 5 == 0)


func is_shrine_floor(floor_num: int = -1) -> bool:
	var f: int = current_room_depth if floor_num <= 0 else floor_num
	return f >= 4 and (f % 4 == 0) and not is_boss_floor(f)


func on_room_entered() -> void:
	if has_runic_shield:
		room_shield_active = true
		stats_changed.emit()


func set_enemies_remaining(count: int) -> void:
	enemies_remaining = maxi(count, 0)
	enemies_count_changed.emit(enemies_remaining)


func register_enemy_killed(was_boss: bool = false) -> void:
	enemies_killed += 1
	if lifesteal_on_kill > 0.0 and not is_game_over:
		heal_player(lifesteal_on_kill)
	if was_boss:
		bosses_defeated += 1
		if _ambient_player != null:
			var tw_end: Tween = create_tween()
			tw_end.set_parallel(true)
			tw_end.tween_property(_ambient_player, "pitch_scale", 1.0, 0.8)
			tw_end.tween_property(_ambient_player, "volume_db", -18.5, 0.8)
		boss_defeated.emit()


func notify_boss_spawned(boss_name: String, max_hp: float) -> void:
	if _ambient_player != null:
		var tw_boss: Tween = create_tween()
		tw_boss.set_parallel(true)
		tw_boss.tween_property(_ambient_player, "pitch_scale", 0.78, 0.6)
		tw_boss.tween_property(_ambient_player, "volume_db", -15.5, 0.6)
	boss_spawned.emit(boss_name, max_hp)


func notify_boss_hp_changed(current_hp: float, max_hp: float, phase_two: bool) -> void:
	boss_hp_changed.emit(current_hp, max_hp, phase_two)


func request_screen_flash(color: Color, intensity: float = 0.45) -> void:
	screen_flash_requested.emit(color, intensity)


func notify_room_cleared() -> void:
	play_sfx("door_unlock", 0.04)
	room_cleared.emit(current_room_depth)
	if is_final_boss_floor() and not endless_mode and not is_victory_shown:
		is_victory_shown = true
		Engine.time_scale = 1.0
		get_tree().paused = true
		play_sfx("victory_fanfare", 0.0)
		victory_triggered.emit()
		return
	var chest_hint: String = "Abre el Cofre Real [E] y cruza el arco" if is_epic_chest_floor() else "Abre el cofre [E] y cruza el arco"
	banner_requested.emit("PISO %d DESPEJADO" % current_room_depth, chest_hint)


func continue_endless_mode() -> void:
	endless_mode = true
	get_tree().paused = false
	banner_requested.emit("MODO INFINITO ACTIVADO", "Abre el Cofre Real [E] y desciende más allá del Piso 50")


func compute_player_attack_damage() -> Dictionary:
	var dmg: float = attack_damage
	if berserk_bonus > 0.0 and current_health < max_health * 0.5:
		dmg *= (1.0 + berserk_bonus)
	var is_crit: bool = randf() < crit_chance
	if is_crit:
		dmg *= 2.0
	return {"damage": dmg, "is_crit": is_crit}


func damage_player(amount: float) -> bool:
	if is_game_over:
		return false
	if room_shield_active:
		room_shield_active = false
		play_sfx("shield_break", 0.05)
		request_screen_flash(Color(0.28, 0.88, 1.0, 1.0), 0.35)
		stats_changed.emit()
		banner_requested.emit("ESCUDO RÚNICO", "¡Golpe absorbido!")
		return false

	var mitigated: float = maxf(1.0, amount * (1.0 - minf(damage_reduction, 0.65)))
	current_health = maxf(current_health - mitigated, 0.0)
	request_screen_flash(Color(0.88, 0.10, 0.10, 1.0), 0.48)
	stats_changed.emit()
	if current_health <= 0.0:
		trigger_game_over()
	return true


func heal_player(amount: float) -> void:
	if is_game_over:
		return
	var prev: float = current_health
	current_health = minf(current_health + amount, max_health)
	if current_health > prev + 0.5:
		play_sfx("heal", 0.08)
		request_screen_flash(Color(0.25, 0.88, 0.45, 1.0), 0.22)
	stats_changed.emit()


func request_upgrade_selection(is_epic_chest: bool = false) -> void:
	if is_game_over or is_choosing_upgrade or is_choosing_shrine:
		return
	is_choosing_upgrade = true
	Engine.time_scale = 1.0
	get_tree().paused = true

	var selected: Array[Dictionary] = _roll_upgrades(3, is_epic_chest)
	upgrade_selection_requested.emit(selected, is_epic_chest)


func _roll_upgrades(count: int, is_epic_chest: bool) -> Array[Dictionary]:
	var commons: Array[Dictionary] = []
	var rares: Array[Dictionary] = []
	var epics: Array[Dictionary] = []
	var legendaries: Array[Dictionary] = []
	for u: Dictionary in UPGRADE_POOL:
		match u["rarity"] as String:
			"COMÚN": commons.append(u)
			"RARA": rares.append(u)
			"ÉPICA": epics.append(u)
			"LEGENDARIA": legendaries.append(u)

	var picked: Array[Dictionary] = []
	var used_ids: Array[String] = []
	var depth_bonus: float = clampf(float(current_room_depth) / 50.0, 0.0, 1.0)

	for i: int in range(count):
		var bucket: Array[Dictionary] = []
		var roll: float = randf()
		if is_epic_chest:
			if i == 0 and not legendaries.is_empty():
				bucket = legendaries
			elif roll < 0.45:
				bucket = legendaries
			else:
				bucket = epics
		else:
			var leg_chance: float = 0.04 + depth_bonus * 0.14
			var epic_chance: float = leg_chance + 0.14 + depth_bonus * 0.22
			var rare_chance: float = epic_chance + 0.34 + depth_bonus * 0.10
			if roll < leg_chance:
				bucket = legendaries
			elif roll < epic_chance:
				bucket = epics
			elif roll < rare_chance:
				bucket = rares
			else:
				bucket = commons

		var candidates: Array[Dictionary] = []
		for item: Dictionary in bucket:
			if not ((item["id"] as String) in used_ids):
				candidates.append(item)
		if candidates.is_empty():
			for item: Dictionary in UPGRADE_POOL:
				if not ((item["id"] as String) in used_ids):
					candidates.append(item)
		if candidates.is_empty():
			break
		var chosen: Dictionary = candidates[randi() % candidates.size()]
		used_ids.append(chosen["id"] as String)
		picked.append(chosen)

	return picked


func apply_upgrade(upgrade_id: String, close_modal: bool = true) -> void:
	var applied_title: String = ""
	match upgrade_id:
		"sharp_edge":
			attack_damage = roundf(attack_damage * 1.25 * 10.0) / 10.0
			applied_title = "Filo Afilado"
		"light_boots":
			move_speed = minf(12.0, roundf(move_speed * 1.15 * 100.0) / 100.0)
			applied_title = "Botas Ligeras"
		"stone_heart":
			max_health += 25.0
			current_health = minf(current_health + 25.0, max_health)
			applied_title = "Corazón de Piedra"
		"quick_reflexes":
			dash_cooldown = maxf(0.25, roundf(dash_cooldown * 0.75 * 100.0) / 100.0)
			applied_title = "Reflejos Rápidos"
		"vampiric_edge":
			lifesteal_on_kill += 4.0
			applied_title = "Filo Vampírico"
		"hawkeye":
			crit_chance = minf(0.95, crit_chance + 0.20)
			applied_title = "Ojo de Halcón"
		"steel_frenzy":
			attack_speed_mult = minf(2.6, attack_speed_mult * 1.20)
			applied_title = "Frenesí de Acero"
		"tempered_armor":
			damage_reduction = minf(0.65, damage_reduction + 0.15)
			applied_title = "Armadura Templada"
		"ash_wake":
			dash_shockwave_damage += 24.0
			applied_title = "Estela de Ceniza"
		"long_blade":
			attack_range_mult = minf(2.2, attack_range_mult + 0.35)
			applied_title = "Espada Larga"
		"berserk_fury":
			berserk_bonus += 0.45
			applied_title = "Furia Berserker"
		"runic_shield":
			has_runic_shield = true
			room_shield_active = true
			applied_title = "Escudo Rúnico"
		"abyss_pact":
			attack_damage = roundf(attack_damage * 1.60 * 10.0) / 10.0
			crit_chance = minf(0.95, crit_chance + 0.25)
			applied_title = "Pacto del Abismo"
		"immortal_heart":
			max_health += 75.0
			current_health = max_health
			lifesteal_on_kill += 8.0
			applied_title = "Corazón Inmortal"
		"phantom_step":
			dash_cooldown = maxf(0.22, roundf(dash_cooldown * 0.55 * 100.0) / 100.0)
			dash_shockwave_damage += 42.0
			applied_title = "Paso Fantasmal"
		"sovereign_wrath":
			attack_damage = roundf(attack_damage * 1.40 * 10.0) / 10.0
			attack_speed_mult = minf(2.8, attack_speed_mult * 1.30)
			attack_range_mult = minf(2.4, attack_range_mult + 0.25)
			applied_title = "Furia del Soberano"
		_:
			return

	upgrades_collected.append(applied_title)
	if close_modal:
		is_choosing_upgrade = false
		get_tree().paused = false
	play_sfx("upgrade_pick", 0.05)
	stats_changed.emit()
	upgrade_applied.emit(applied_title)
	banner_requested.emit(applied_title.to_upper(), "Reliquia equipada — Continúa tu descenso")


func request_shrine_selection() -> void:
	if is_game_over or is_choosing_upgrade or is_choosing_shrine:
		return
	is_choosing_shrine = true
	Engine.time_scale = 1.0
	get_tree().paused = true
	shrine_selection_requested.emit(SHRINE_PACTS.duplicate(true))


func apply_shrine_pact(pact_id: String) -> void:
	is_choosing_shrine = false
	get_tree().paused = false
	match pact_id:
		"blood_power":
			var sacrifice: float = maxf(1.0, floorf(current_health * 0.25))
			current_health = maxf(1.0, current_health - sacrifice)
			attack_damage = roundf(attack_damage * 1.35 * 10.0) / 10.0
			play_sfx("shrine_pact", 0.04)
			stats_changed.emit()
			banner_requested.emit("PACTO DE SANGRE SELLADO", "+35% de Daño permanente por tu ofrenda")
		"chalice_heal":
			heal_player(max_health * 0.55)
			play_sfx("upgrade_pick", 0.04)
			banner_requested.emit("CÁLIZ DE VITALIDAD", "Tus heridas han sido restauradas")
		"relic_offering":
			current_health = maxf(1.0, current_health - 15.0)
			play_sfx("shrine_pact", 0.05)
			var rolled: Array[Dictionary] = _roll_upgrades(1, true)
			if not rolled.is_empty():
				apply_upgrade(rolled[0]["id"] as String, false)
			stats_changed.emit()
		_:
			pass


func cancel_shrine() -> void:
	is_choosing_shrine = false
	get_tree().paused = false


func request_next_room() -> void:
	if is_game_over or is_choosing_upgrade or is_choosing_shrine:
		return
	current_room_depth += 1
	room_changed.emit(current_room_depth)
	next_room_requested.emit()


func trigger_game_over() -> void:
	if is_game_over:
		return
	is_game_over = true
	is_choosing_upgrade = false
	is_choosing_shrine = false
	Engine.time_scale = 1.0
	get_tree().paused = true
	play_sfx("hurt", 0.0)
	game_over_triggered.emit()


func request_camera_shake(intensity: float, duration: float = 0.16) -> void:
	camera_shake_requested.emit(intensity, duration)


func request_hitstop(duration: float = 0.045) -> void:
	hitstop_requested.emit(duration)


func update_dash_cooldown(ready_ratio: float) -> void:
	dash_cooldown_changed.emit(clampf(ready_ratio, 0.0, 1.0))


const SFX_FILE_MAP: Dictionary = {
	"footstep": "footstep_stone",
	"footstep_stone": "footstep_stone",
	"swing": "sword_swing_1",
	"sword_swing_1": "sword_swing_1",
	"swing_heavy": "sword_swing_2",
	"sword_swing_2": "sword_swing_2",
	"sword_swing_3": "sword_swing_3",
	"hit": "sword_hit_bone",
	"sword_hit_bone": "sword_hit_bone",
	"sword_hit_armor": "sword_hit_armor",
	"sword_hit_ghost": "sword_hit_ghost",
	"crit_hit": "sword_crit",
	"sword_crit": "sword_crit",
	"dash": "dash_whoosh",
	"dash_whoosh": "dash_whoosh",
	"dash_shockwave": "dash_shockwave",
	"hurt": "player_hurt",
	"player_hurt": "player_hurt",
	"heal": "heal_chime",
	"heal_chime": "heal_chime",
	"shield_break": "shield_block",
	"shield_block": "shield_block",
	"bow_draw": "bow_draw",
	"arrow_shoot": "arrow_shoot",
	"arrow_hit": "arrow_hit",
	"skeleton_rattle": "skeleton_rattle",
	"necro_chant": "necro_chant",
	"magic_cast": "magic_cast",
	"fire_volley": "fire_volley",
	"proj_impact": "magic_impact",
	"magic_impact": "magic_impact",
	"brute_windup": "brute_windup",
	"boss_windup": "boss_windup",
	"boss_slam": "heavy_slam",
	"heavy_slam": "heavy_slam",
	"wraith_swoosh": "wraith_swoosh",
	"enemy_spawn": "enemy_spawn",
	"enemy_telegraph": "skeleton_rattle",
	"enemy_die": "skeleton_die",
	"skeleton_die": "skeleton_die",
	"armor_die": "armor_die",
	"wraith_die": "wraith_die",
	"boss_phase2": "boss_phase2",
	"boss_die": "boss_die",
	"trap_snap": "trap_snap",
	"chest_open": "chest_open",
	"chest_epic_open": "chest_epic_open",
	"door_unlock": "door_unlock",
	"shrine_pact": "shrine_pact",
	"upgrade_pick": "upgrade_pick",
	"card_hover": "card_hover",
	"descend_portal": "descend_portal",
	"victory_fanfare": "victory_fanfare",
	"heartbeat": "heartbeat",
	"enemy_hurt_bone": "enemy_hurt_bone",
	"enemy_hurt_ghost": "enemy_hurt_ghost",
	"heavy_step": "heavy_step",
	"bone_step": "bone_step",
	"boss_roar": "boss_roar",
	"room_clear": "room_clear",
}

const SFX_VOLUME_DB: Dictionary = {
	# Mix hierarchy: player feedback (hits/crits/hurt) loudest, enemy actions mid, footsteps/UI subtle.
	"footstep_stone": -12.0,
	"bone_step": -13.0,
	"heavy_step": -8.0,
	"card_hover": -11.0,
	"bow_draw": -8.0,
	"skeleton_rattle": -8.0,
	"enemy_spawn": -11.0,
	"enemy_hurt_bone": -7.0,
	"enemy_hurt_ghost": -9.0,
	"sword_swing_1": -8.5,
	"sword_swing_2": -8.0,
	"sword_swing_3": -5.5,
	"arrow_shoot": -7.5,
	"arrow_hit": -5.5,
	"sword_hit_bone": -2.5,
	"sword_hit_armor": -1.5,
	"sword_hit_ghost": -2.5,
	"sword_crit": 0.0,
	"player_hurt": -4.5,
	"shield_block": -4.0,
	"trap_snap": -3.5,
	"skeleton_die": -4.0,
	"armor_die": -4.0,
	"wraith_die": -4.5,
	"magic_impact": -4.5,
	"fire_volley": -4.5,
	"boss_windup": -4.0,
	"heavy_slam": -3.0,
	"boss_phase2": -6.5,
	"boss_roar": -3.5,
	"boss_die": -2.5,
	"door_unlock": -9.0,
	"descend_portal": -5.5,
	"room_clear": -6.0,
	"victory_fanfare": -4.0,
	"heartbeat": -7.0,
}



func play_sfx(sfx_name: String, pitch_variance: float = 0.08) -> void:
	var key: String = SFX_FILE_MAP.get(sfx_name, sfx_name) as String
	if not _sfx_library.has(key) or _sfx_players.is_empty():
		return
	var player: AudioStreamPlayer = _sfx_players[_sfx_pool_index]
	_sfx_pool_index = (_sfx_pool_index + 1) % _sfx_players.size()
	player.stream = _pick_stream(key)
	player.pitch_scale = 1.0 + randf_range(-pitch_variance, pitch_variance)
	player.volume_db = SFX_VOLUME_DB.get(key, -6.5) as float
	player.play()


func _pick_stream(key: String) -> AudioStream:
	var variants: Array = _sfx_variants.get(key, []) as Array
	if variants.is_empty():
		return _sfx_library[key] as AudioStream
	return variants[randi() % variants.size()] as AudioStream


func play_sfx_at(sfx_name: String, world_pos: Vector3, pitch_variance: float = 0.08) -> void:
	# Positional sound: pans left/right with where the action is on screen and fades with distance.
	var key: String = SFX_FILE_MAP.get(sfx_name, sfx_name) as String
	if not _sfx_library.has(key) or _sfx_players_3d.is_empty():
		return
	var p3: AudioStreamPlayer3D = _sfx_players_3d[_sfx_pool_index_3d]
	_sfx_pool_index_3d = (_sfx_pool_index_3d + 1) % _sfx_players_3d.size()
	p3.global_position = world_pos + Vector3(0.0, 1.0, 0.0)
	p3.stream = _pick_stream(key)
	p3.pitch_scale = 1.0 + randf_range(-pitch_variance, pitch_variance)
	p3.volume_db = SFX_VOLUME_DB.get(key, -6.5) as float
	p3.play()


func _init_audio_pool() -> void:
	for j: int in range(16):
		var p3: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p3.process_mode = Node.PROCESS_MODE_ALWAYS
		p3.unit_size = 18.0
		p3.max_distance = 0.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.panning_strength = 0.85
		add_child(p3)
		_sfx_players_3d.append(p3)

	for i: int in range(14):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_sfx_players.append(p)

	var unique_files: Dictionary = {}
	for v: Variant in SFX_FILE_MAP.values():
		unique_files[str(v)] = true

	for fname_var: Variant in unique_files.keys():
		var fname: String = str(fname_var)
		var loaded: AudioStream = _try_load_custom_audio(fname)
		if loaded != null:
			_sfx_library[fname] = loaded
			# Extra recorded variations (name_v2, name_v3...) are cycled randomly to avoid repetition fatigue
			var variants: Array = [loaded]
			for suffix: String in ["_v2", "_v3", "_v4"]:
				var extra: AudioStream = _try_load_custom_audio(fname + suffix)
				if extra != null:
					variants.append(extra)
			if variants.size() > 1:
				_sfx_variants[fname] = variants
		else:
			_sfx_library[fname] = _generate_retro_sfx(fname)

	# Dark Gothic Ambient Crypt Wind & Resonance (seamless loop)
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_ambient_player.volume_db = -18.5
	var amb_stream: AudioStream = _try_load_custom_audio("crypt_ambient")
	if amb_stream is AudioStreamWAV:
		var amb_wav: AudioStreamWAV = amb_stream as AudioStreamWAV
		amb_wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		amb_wav.loop_begin = 0
		amb_wav.loop_end = int(amb_wav.get_length() * float(amb_wav.mix_rate))
		_ambient_player.stream = amb_wav
	elif amb_stream != null:
		_ambient_player.stream = amb_stream
	else:
		_ambient_player.stream = _generate_crypt_ambient()
	add_child(_ambient_player)
	_ambient_player.play()


func _try_load_custom_audio(sname: String) -> AudioStream:
	for ext: String in ["wav", "ogg", "mp3"]:
		var path: String = "res://assets/audio/%s.%s" % [sname, ext]
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is AudioStream:
				return res as AudioStream
	return null


func _generate_retro_sfx(sname: String) -> AudioStreamWAV:
	var sample_rate: int = 22050
	var duration: float = 0.16
	match sname:
		"footstep": duration = 0.065
		"swing": duration = 0.14
		"swing_heavy": duration = 0.19
		"hit": duration = 0.15
		"crit_hit": duration = 0.24
		"dash": duration = 0.18
		"dash_shockwave": duration = 0.28
		"hurt": duration = 0.24
		"heal": duration = 0.26
		"enemy_spawn": duration = 0.25
		"enemy_die": duration = 0.30
		"boss_die": duration = 0.72
		"boss_phase2": duration = 0.55
		"enemy_telegraph": duration = 0.12
		"chest_open": duration = 0.38
		"chest_epic_open": duration = 0.58
		"door_unlock": duration = 0.48
		"upgrade_pick": duration = 0.32
		"arrow_shoot": duration = 0.13
		"magic_cast": duration = 0.24
		"proj_impact": duration = 0.11
		"boss_slam": duration = 0.42
		"trap_snap": duration = 0.16
		"shrine_pact": duration = 0.42
		"shield_break": duration = 0.25
		"victory_fanfare": duration = 0.85

	var sample_count: int = int(sample_rate * duration)
	var data: PackedByteArray = PackedByteArray()
	data.resize(sample_count * 2)

	var phase: float = 0.0
	for i: int in range(sample_count):
		var progress: float = float(i) / float(maxi(sample_count - 1, 1))
		var env: float = pow(1.0 - progress, 1.7)
		var sample_val: float = 0.0

		match sname:
			"footstep":
				phase += TAU * lerpf(135.0, 55.0, progress) / float(sample_rate)
				sample_val = (sin(phase) * 0.45 + randf_range(-0.5, 0.5)) * pow(1.0 - progress, 2.5) * 0.28
			"swing":
				phase += TAU * lerpf(420.0, 140.0, progress) / float(sample_rate)
				sample_val = (sin(phase) * 0.35 + randf_range(-0.65, 0.65)) * env * 0.55
			"swing_heavy":
				phase += TAU * lerpf(320.0, 95.0, progress) / float(sample_rate)
				sample_val = (sin(phase) * 0.48 + randf_range(-0.6, 0.6)) * env * 0.65
			"hit":
				phase += TAU * lerpf(210.0, 58.0, progress) / float(sample_rate)
				sample_val = (signf(sin(phase)) * 0.65 + randf_range(-0.5, 0.5) * pow(1.0 - progress, 3.0)) * env * 0.75
			"crit_hit":
				phase += TAU * lerpf(560.0, 120.0, progress) / float(sample_rate)
				sample_val = (signf(sin(phase)) * 0.52 + sin(phase * 2.5) * 0.48) * env * 0.85
			"dash":
				phase += TAU * lerpf(280.0, 620.0, progress) / float(sample_rate)
				sample_val = (sin(phase) * 0.3 + randf_range(-0.5, 0.5)) * sin(progress * PI) * 0.5
			"dash_shockwave":
				phase += TAU * lerpf(460.0, 72.0, progress) / float(sample_rate)
				sample_val = (sin(phase) * 0.65 + randf_range(-0.45, 0.45)) * env * 0.75
			"hurt":
				phase += TAU * lerpf(160.0, 65.0, progress) / float(sample_rate)
				sample_val = (signf(sin(phase)) * 0.7 + randf_range(-0.3, 0.3)) * env * 0.75
			"heal":
				var hn: float = 523.25 if progress < 0.5 else 659.25
				phase += TAU * hn / float(sample_rate)
				sample_val = (sin(phase) * 0.7 + sin(phase * 2.0) * 0.22) * env * 0.52
			"enemy_spawn":
				phase += TAU * lerpf(90.0, 260.0, progress) / float(sample_rate)
				sample_val = (sin(phase) * 0.5 + randf_range(-0.35, 0.35)) * sin(progress * PI) * 0.48
			"enemy_die":
				phase += TAU * lerpf(240.0, 48.0, progress) / float(sample_rate)
				sample_val = (sin(phase) * 0.5 + randf_range(-0.55, 0.55)) * env * 0.7
			"boss_die":
				phase += TAU * lerpf(180.0, 32.0, progress) / float(sample_rate)
				sample_val = (signf(sin(phase)) * 0.55 + sin(phase * 0.5) * 0.3 + randf_range(-0.5, 0.5)) * pow(1.0 - progress, 1.2) * 0.85
			"boss_phase2":
				phase += TAU * lerpf(85.0, 210.0, progress) / float(sample_rate)
				sample_val = (signf(sin(phase)) * 0.55 + sin(phase * 1.5) * 0.45) * sin(progress * PI) * 0.80
			"enemy_telegraph":
				phase += TAU * lerpf(320.0, 520.0, progress) / float(sample_rate)
				sample_val = sin(phase) * env * 0.35
			"chest_open":
				var note: float = 330.0 if progress < 0.35 else (440.0 if progress < 0.7 else 554.37)
				phase += TAU * note / float(sample_rate)
				sample_val = (sin(phase) * 0.7 + sin(phase * 2.0) * 0.25) * env * 0.65
			"chest_epic_open":
				var en: float = 330.0 if progress < 0.25 else (440.0 if progress < 0.5 else (554.37 if progress < 0.75 else 659.25))
				phase += TAU * en / float(sample_rate)
				sample_val = (sin(phase) * 0.65 + sin(phase * 2.0) * 0.3) * pow(1.0 - progress * 0.7, 1.3) * 0.72
			"door_unlock":
				phase += TAU * lerpf(95.0, 145.0, progress) / float(sample_rate)
				sample_val = (sin(phase) * 0.6 + randf_range(-0.35, 0.35)) * env * 0.65
			"upgrade_pick":
				var note: float = 392.0 if progress < 0.45 else 587.33
				phase += TAU * note / float(sample_rate)
				sample_val = (sin(phase) * 0.75 + sin(phase * 1.5) * 0.25) * env * 0.65
			"arrow_shoot":
				phase += TAU * lerpf(780.0, 260.0, progress) / float(sample_rate)
				sample_val = (sin(phase) * 0.4 + randf_range(-0.55, 0.55)) * env * 0.45
			"magic_cast":
				phase += TAU * lerpf(260.0, 680.0, progress) / float(sample_rate)
				sample_val = (sin(phase) * 0.6 + sin(phase * 1.5) * 0.35) * env * 0.55
			"proj_impact":
				phase += TAU * lerpf(340.0, 95.0, progress) / float(sample_rate)
				sample_val = (sin(phase) * 0.45 + randf_range(-0.5, 0.5)) * pow(1.0 - progress, 2.2) * 0.55
			"boss_slam":
				phase += TAU * lerpf(130.0, 38.0, progress) / float(sample_rate)
				sample_val = (signf(sin(phase)) * 0.65 + randf_range(-0.5, 0.5)) * env * 0.85
			"trap_snap":
				phase += TAU * lerpf(920.0, 190.0, progress) / float(sample_rate)
				sample_val = (signf(sin(phase)) * 0.5 + randf_range(-0.6, 0.6)) * pow(1.0 - progress, 2.4) * 0.68
			"shrine_pact":
				var note: float = 220.0 if progress < 0.5 else 164.81
				phase += TAU * note / float(sample_rate)
				sample_val = (sin(phase) * 0.6 + sin(phase * 1.5) * 0.3) * env * 0.65
			"shield_break":
				phase += TAU * lerpf(880.0, 320.0, progress) / float(sample_rate)
				sample_val = (sin(phase) * 0.5 + randf_range(-0.5, 0.5)) * env * 0.65
			"victory_fanfare":
				var n: float = 293.66 if progress < 0.25 else (369.99 if progress < 0.5 else (440.0 if progress < 0.72 else 587.33))
				phase += TAU * n / float(sample_rate)
				sample_val = (sin(phase) * 0.65 + sin(phase * 2.0) * 0.25) * pow(1.0 - progress * 0.6, 1.2) * 0.75

		var pcm: int = clampi(int(sample_val * 32767.0), -32768, 32767)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav


func _generate_crypt_ambient() -> AudioStreamWAV:
	var sample_rate: int = 11025
	var duration: float = 4.0
	var count: int = int(sample_rate * duration)
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(sample_rate)
		var lfo: float = 0.5 + 0.5 * sin(TAU * t / duration)
		var drone: float = sin(TAU * 55.0 * t) * 0.35 + sin(TAU * 82.41 * t) * 0.22 + sin(TAU * 110.0 * t) * 0.10 * lfo
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.03)
		var sample_val: float = (drone + lp * 0.35 * (0.4 + 0.6 * lfo)) * 0.45
		var pcm: int = clampi(int(sample_val * 32767.0), -32768, 32767)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	return wav


func _ensure_input_map() -> void:
	_ensure_key_action("move_up", [KEY_W, KEY_UP])
	_ensure_key_action("move_down", [KEY_S, KEY_DOWN])
	_ensure_key_action("move_left", [KEY_A, KEY_LEFT])
	_ensure_key_action("move_right", [KEY_D, KEY_RIGHT])
	_ensure_key_action("attack", [KEY_J])
	_ensure_mouse_action("attack", MOUSE_BUTTON_LEFT)
	_ensure_key_action("dash", [KEY_SPACE, KEY_SHIFT])
	_ensure_key_action("interact", [KEY_E])


func _ensure_key_action(action_name: String, keys: Array[Key]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for key: Key in keys:
		var exists: bool = false
		for ev: InputEvent in InputMap.action_get_events(action_name):
			if ev is InputEventKey:
				var kev: InputEventKey = ev as InputEventKey
				if kev.physical_keycode == key or kev.keycode == key:
					exists = true
					break
		if not exists:
			var new_ev: InputEventKey = InputEventKey.new()
			new_ev.physical_keycode = key
			InputMap.action_add_event(action_name, new_ev)


func _ensure_mouse_action(action_name: String, button: MouseButton) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for ev: InputEvent in InputMap.action_get_events(action_name):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == button:
			return
	var mev: InputEventMouseButton = InputEventMouseButton.new()
	mev.button_index = button
	InputMap.action_add_event(action_name, mev)
