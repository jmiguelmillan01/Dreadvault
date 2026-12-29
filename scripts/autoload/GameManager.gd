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
signal camera_punch_requested(dir: Vector3, intensity: float)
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
signal economy_changed
signal relic_replace_requested(new_upgrade: Dictionary, active_relics: Array[Dictionary])
signal shop_requested
signal chamber_changed(current_chamber: int, total_chambers: int)
signal gadget_triggered(gadget_id: String)
signal camera_view_changed(view_index: int, view_name: String, yaw_step: int, zoom_factor: float)
signal camera_cycle_requested
signal camera_rotate_requested(step_delta: int)
signal camera_zoom_requested(delta: float)
signal control_mode_changed(mode_index: int, mode_name: String)
signal master_volume_changed(volume_percent: int)
signal hero_progression_changed(level: int, xp: int, xp_needed: int)
signal hero_leveled_up(new_level: int)
signal nightmare_mode_changed(enabled: bool)

const MAX_CAMPAIGN_FLOOR: int = 50
const BASE_MAX_HEALTH: float = 120.0
const BASE_ATTACK_DAMAGE: float = 22.0
const MAX_HERO_LEVEL: int = 60
const HERO_LEVEL_HP_BONUS: float = 3.5
const HERO_LEVEL_DMG_RATE: float = 0.016
const FORGE_DMG_BONUS_RATE: float = 0.10
const BASE_MOVE_SPEED: float = 5.2
const BASE_DASH_COOLDOWN: float = 1.2
const MAX_RELIC_SLOTS: int = 6
const MAX_FLASKS: int = 3
const MAX_FORGE_LEVEL: int = 10
const MAX_FIRE_BOMBS: int = 4
const MAX_WARD_TOTEMS: int = 2
const FLASK_HEAL_RATIO: float = 0.40
const FLASK_COST: int = 35
const BASE_REROLL_COST: int = 45
const CAMPAIGN_SAVE_PATH: String = "user://dreadvault_campaign.json"
const CAMERA_VIEW_NAMES: Array[String] = ["Isométrica", "Cenital", "Cercana"]
const CONTROL_MODE_HADES: int = 0
const CONTROL_MODE_TWIN_STICK: int = 1
const CONTROL_MODE_CURSOR_DIRECT: int = 2
const CONTROL_MODE_NAMES: Array[String] = ["Estilo Hades", "Twin-Stick", "Cursor Directo"]
const CONTROL_MODE_DESCS: Array[String] = [
	"WASD mueve según la cámara. Al correr miras hacia tu avance y al atacar apuntas al cursor.",
	"WASD mueve según la cámara mientras tu caballero apunta siempre al cursor (con strafe táctico).",
	"W avanza recto hacia donde apunta el cursor; A/S/D se orientan respecto a esa línea de tiro.",
]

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

const DUNGEONS: Array[Dictionary] = [
	{
		"act": 1,
		"id": "crypt",
		"name": "Cripta del Hierro Oxidado",
		"start_floor": 1,
		"end_floor": 10,
		"min_level": 1,
		"max_rec_level": 10,
		"hazard_title": "Trampas de Pinchos",
		"hazard_desc": "Trampas mecánicas en pasillos y salas; esqueletos y arqueros.",
		"boss_name": "El Carcelero del Abismo",
		"loot_hint": "Cráneos y Puntas",
		"accent": Color(0.72, 0.78, 0.90, 1.0),
		"icon": "res://assets/icons/dungeons/dungeon_crypt.png",
		"fallback_icon": "res://assets/icons/loot/loot_skeleton_skull.png",
	},
	{
		"act": 2,
		"id": "catacombs",
		"name": "Catacumbas Pestilentes",
		"start_floor": 11,
		"end_floor": 20,
		"min_level": 10,
		"max_rec_level": 20,
		"hazard_title": "Fosas de Plaga Tóxica",
		"hazard_desc": "Rejillas emiten nubes verdes que envenenan y frenan a héroe y enemigos.",
		"boss_name": "Señor del Osario",
		"loot_hint": "Grimorios y Puntas",
		"accent": Color(0.36, 0.90, 0.50, 1.0),
		"icon": "res://assets/icons/dungeons/dungeon_catacombs.png",
		"fallback_icon": "res://assets/icons/weapons/icon_sword_plague.png",
	},
	{
		"act": 3,
		"id": "cloister",
		"name": "Claustro de Ceniza",
		"start_floor": 21,
		"end_floor": 30,
		"min_level": 20,
		"max_rec_level": 30,
		"hazard_title": "Fisuras de Magma Eruptivas",
		"hazard_desc": "Losas volcánicas estallan en fuego periódicamente; Brutes pesados.",
		"boss_name": "Guardián de Ceniza",
		"loot_hint": "Placas Oscuras y Lingotes",
		"accent": Color(0.98, 0.52, 0.22, 1.0),
		"icon": "res://assets/icons/dungeons/dungeon_cloister.png",
		"fallback_icon": "res://assets/icons/weapons/icon_sword_ember.png",
	},
	{
		"act": 4,
		"id": "abyss",
		"name": "Abismo Carmesí",
		"start_floor": 31,
		"end_floor": 40,
		"min_level": 30,
		"max_rec_level": 40,
		"hazard_title": "Tótems de Sangre Rompibles",
		"hazard_desc": "Obeliscos carmesí enfurecen hordas cercanas hasta que los destruyes.",
		"boss_name": "Verdugo Carmesí",
		"loot_hint": "Esencias y Fragmentos",
		"accent": Color(0.95, 0.24, 0.30, 1.0),
		"icon": "res://assets/icons/dungeons/dungeon_abyss.png",
		"fallback_icon": "res://assets/icons/loot/loot_boss_heart.png",
	},
	{
		"act": 5,
		"id": "throne",
		"name": "Trono del Dreadvault",
		"start_floor": 41,
		"end_floor": 50,
		"min_level": 40,
		"max_rec_level": 50,
		"hazard_title": "Obeliscos del Vacío",
		"hazard_desc": "Pilares arcanos descargan pulsos telegrafiados; Jefe Final Dreadlord.",
		"boss_name": "El Soberano del Dreadvault",
		"loot_hint": "Fragmentos del Abismo",
		"accent": Color(0.76, 0.42, 1.0, 1.0),
		"icon": "res://assets/icons/dungeons/dungeon_throne.png",
		"fallback_icon": "res://assets/icons/weapons/icon_sword_abyss.png",
	},
]

const WEAPONS: Dictionary = {
	"iron_sword": {
		"id": "iron_sword",
		"title": "Espada del Vigía",
		"subtitle": "Equilibrada • Combo clásico",
		"act_req": 1,
		"tier_tag": "CLÁSICA",
		"price": 0,
		"core_cost": 0,
		"loot_cost": {},
		"dmg_mult": 1.00,
		"speed_mult": 1.00,
		"range_mult": 1.00,
		"knockback_mult": 1.00,
		"crit_bonus": 0.00,
		"dash_cd_mult": 1.00,
		"hp_mult": 1.00,
		"crit_heal": 0.0,
		"kill_heal": 0.0,
		"poison_dps": 0.0,
		"brute_mult": 1.00,
		"ember_blast": false,
		"execute_mult": 1.00,
		"storm_wave": false,
		"trail_color": Color(1.0, 0.92, 0.66, 1.0),
		"accent": Color(0.78, 0.78, 0.82, 1.0),
		"stats_pills": ["EQUILIBRADA", "COMBO ×3"],
		"model": "res://assets/models/weapons/sword_iron.glb",
		"fallback_model": "res://assets/models/weapons/sword_iron.glb",
		"icon": "res://assets/icons/weapons/icon_sword_iron.png",
		"fallback_icon": "res://assets/icons/weapons/icon_sword_iron.png",
	},
	"ash_greatsword": {
		"id": "ash_greatsword",
		"title": "Mandoble de Ceniza",
		"subtitle": "+45% Daño • +38% Alcance • +Empuje • -18% Vel.",
		"act_req": 1,
		"tier_tag": "PESADA",
		"price": 240,
		"core_cost": 0,
		"loot_cost": {"skeleton_skull": 5},
		"dmg_mult": 1.45,
		"speed_mult": 0.82,
		"range_mult": 1.38,
		"knockback_mult": 1.45,
		"crit_bonus": 0.04,
		"dash_cd_mult": 1.05,
		"hp_mult": 1.00,
		"crit_heal": 0.0,
		"kill_heal": 0.0,
		"poison_dps": 0.0,
		"brute_mult": 1.00,
		"ember_blast": false,
		"execute_mult": 1.00,
		"storm_wave": false,
		"trail_color": Color(1.0, 0.48, 0.16, 1.0),
		"accent": Color(0.96, 0.48, 0.18, 1.0),
		"stats_pills": ["+45% DAÑO", "+38% ALCANCE", "-18% VEL."],
		"model": "res://assets/models/weapons/sword_greatsword_ash.glb",
		"fallback_model": "res://assets/models/weapons/sword_greatsword_ash.glb",
		"icon": "res://assets/icons/weapons/icon_sword_ash.png",
		"fallback_icon": "res://assets/icons/weapons/icon_sword_ash.png",
	},
	"spectral_saber": {
		"id": "spectral_saber",
		"title": "Sable Espectral",
		"subtitle": "+36% Vel. Ataque • +18% Crítico • -15% CD Dash",
		"act_req": 1,
		"tier_tag": "ÁGIL",
		"price": 310,
		"core_cost": 0,
		"loot_cost": {"archer_arrowhead": 4},
		"dmg_mult": 0.96,
		"speed_mult": 1.36,
		"range_mult": 0.90,
		"knockback_mult": 0.82,
		"crit_bonus": 0.18,
		"dash_cd_mult": 0.85,
		"hp_mult": 1.00,
		"crit_heal": 0.0,
		"kill_heal": 0.0,
		"poison_dps": 0.0,
		"brute_mult": 1.00,
		"ember_blast": false,
		"execute_mult": 1.00,
		"storm_wave": false,
		"trail_color": Color(0.28, 0.92, 1.0, 1.0),
		"accent": Color(0.28, 0.90, 1.0, 1.0),
		"stats_pills": ["+36% VEL.", "+18% CRÍTICO", "DASH -15% CD"],
		"model": "res://assets/models/weapons/sword_spectral_saber.glb",
		"fallback_model": "res://assets/models/weapons/sword_spectral_saber.glb",
		"icon": "res://assets/icons/weapons/icon_sword_spectral.png",
		"fallback_icon": "res://assets/icons/weapons/icon_sword_spectral.png",
	},
	"crimson_vampire": {
		"id": "crimson_vampire",
		"title": "Hoja Vampírica Carmesí",
		"subtitle": "+20% Daño • +2 HP Crít / +4 HP Baja • -15% Vida Máx.",
		"act_req": 2,
		"tier_tag": "VAMPÍRICA",
		"price": 420,
		"core_cost": 1,
		"loot_cost": {"necro_tome": 4},
		"dmg_mult": 1.20,
		"speed_mult": 1.08,
		"range_mult": 1.08,
		"knockback_mult": 1.05,
		"crit_bonus": 0.08,
		"dash_cd_mult": 1.00,
		"hp_mult": 0.85,
		"crit_heal": 2.0,
		"kill_heal": 4.0,
		"poison_dps": 0.0,
		"brute_mult": 1.00,
		"ember_blast": false,
		"execute_mult": 1.00,
		"storm_wave": false,
		"trail_color": Color(0.96, 0.14, 0.22, 1.0),
		"accent": Color(0.92, 0.18, 0.24, 1.0),
		"stats_pills": ["+20% DAÑO", "+ROBO VIDA", "-15% VIDA MÁX"],
		"model": "res://assets/models/weapons/sword_crimson_vampire.glb",
		"fallback_model": "res://assets/models/weapons/sword_crimson_vampire.glb",
		"icon": "res://assets/icons/weapons/icon_sword_crimson.png",
		"fallback_icon": "res://assets/icons/weapons/icon_sword_crimson.png",
	},
	"sword_plague_fang": {
		"id": "sword_plague_fang",
		"title": "Colmillo Pestilente",
		"subtitle": "+24% Daño • +12% Vel. • Veneno corrosivo 3s",
		"act_req": 2,
		"tier_tag": "VENENO",
		"price": 490,
		"core_cost": 1,
		"loot_cost": {"archer_arrowhead": 6, "necro_tome": 2},
		"dmg_mult": 1.24,
		"speed_mult": 1.12,
		"range_mult": 1.06,
		"knockback_mult": 0.96,
		"crit_bonus": 0.10,
		"dash_cd_mult": 0.96,
		"hp_mult": 1.00,
		"crit_heal": 0.0,
		"kill_heal": 0.0,
		"poison_dps": 8.0,
		"brute_mult": 1.00,
		"ember_blast": false,
		"execute_mult": 1.00,
		"storm_wave": false,
		"trail_color": Color(0.28, 0.96, 0.44, 1.0),
		"accent": Color(0.26, 0.92, 0.42, 1.0),
		"stats_pills": ["+24% DAÑO", "+12% VEL.", "VENENO 3s"],
		"model": "res://assets/models/weapons/sword_plague_fang.glb",
		"fallback_model": "res://assets/models/weapons/sword_iron.glb",
		"icon": "res://assets/icons/weapons/icon_sword_plague.png",
		"fallback_icon": "res://assets/icons/loot/loot_necro_tome.png",
	},
	"sword_bone_cleaver": {
		"id": "sword_bone_cleaver",
		"title": "Hendedor del Osario",
		"subtitle": "+56% Daño • +42% Alcance • +35% vs Blindados/Jefes",
		"act_req": 3,
		"tier_tag": "BRUTAL",
		"price": 680,
		"core_cost": 2,
		"loot_cost": {"skeleton_skull": 8, "brute_plate": 4},
		"dmg_mult": 1.56,
		"speed_mult": 0.86,
		"range_mult": 1.42,
		"knockback_mult": 1.65,
		"crit_bonus": 0.06,
		"dash_cd_mult": 1.04,
		"hp_mult": 1.08,
		"crit_heal": 0.0,
		"kill_heal": 0.0,
		"poison_dps": 0.0,
		"brute_mult": 1.35,
		"ember_blast": false,
		"execute_mult": 1.00,
		"storm_wave": false,
		"trail_color": Color(0.95, 0.82, 0.56, 1.0),
		"accent": Color(0.88, 0.72, 0.42, 1.0),
		"stats_pills": ["+56% DAÑO", "+35% BLINDADOS", "+8% VIDA MÁX"],
		"model": "res://assets/models/weapons/sword_bone_cleaver.glb",
		"fallback_model": "res://assets/models/weapons/sword_greatsword_ash.glb",
		"icon": "res://assets/icons/weapons/icon_sword_cleaver.png",
		"fallback_icon": "res://assets/icons/loot/loot_brute_plate.png",
	},
	"sword_ember_katana": {
		"id": "sword_ember_katana",
		"title": "Hoja de Brasas",
		"subtitle": "+34% Daño • +28% Vel. • Explosión Ígnea en Giro",
		"act_req": 3,
		"tier_tag": "ÍGNEA",
		"price": 840,
		"core_cost": 2,
		"loot_cost": {"wraith_essence": 4, "cursed_ingot": 2},
		"dmg_mult": 1.34,
		"speed_mult": 1.28,
		"range_mult": 1.12,
		"knockback_mult": 1.00,
		"crit_bonus": 0.16,
		"dash_cd_mult": 0.88,
		"hp_mult": 1.00,
		"crit_heal": 0.0,
		"kill_heal": 0.0,
		"poison_dps": 0.0,
		"brute_mult": 1.00,
		"ember_blast": true,
		"execute_mult": 1.00,
		"storm_wave": false,
		"trail_color": Color(1.0, 0.40, 0.14, 1.0),
		"accent": Color(1.0, 0.44, 0.16, 1.0),
		"stats_pills": ["+34% DAÑO", "+28% VEL.", "EXPLOSIÓN GIRO"],
		"model": "res://assets/models/weapons/sword_ember_katana.glb",
		"fallback_model": "res://assets/models/weapons/sword_spectral_saber.glb",
		"icon": "res://assets/icons/weapons/icon_sword_ember.png",
		"fallback_icon": "res://assets/icons/weapons/icon_sword_ash.png",
	},
	"runic_storm": {
		"id": "runic_storm",
		"title": "Espada Rúnica de Tormenta",
		"subtitle": "+42% Daño • +22% Alcance • Arco eléctrico en Giro",
		"act_req": 4,
		"tier_tag": "ARCANA",
		"price": 1080,
		"core_cost": 3,
		"loot_cost": {"wraith_essence": 6, "necro_tome": 6},
		"dmg_mult": 1.42,
		"speed_mult": 1.14,
		"range_mult": 1.22,
		"knockback_mult": 1.18,
		"crit_bonus": 0.12,
		"dash_cd_mult": 0.90,
		"hp_mult": 1.00,
		"crit_heal": 0.0,
		"kill_heal": 0.0,
		"poison_dps": 0.0,
		"brute_mult": 1.00,
		"ember_blast": false,
		"execute_mult": 1.00,
		"storm_wave": true,
		"trail_color": Color(0.72, 0.34, 1.0, 1.0),
		"accent": Color(0.72, 0.38, 1.0, 1.0),
		"stats_pills": ["+42% DAÑO", "+22% ALCANCE", "RAYO GIRAR"],
		"model": "res://assets/models/weapons/sword_runic_storm.glb",
		"fallback_model": "res://assets/models/weapons/sword_runic_storm.glb",
		"icon": "res://assets/icons/weapons/icon_sword_storm.png",
		"fallback_icon": "res://assets/icons/weapons/icon_sword_storm.png",
	},
	"sword_abyssal_edge": {
		"id": "sword_abyssal_edge",
		"title": "Filo del Abismo",
		"subtitle": "+52% Daño • +22% Crítico • +35% Ejecución <45% HP",
		"act_req": 4,
		"tier_tag": "ABISAL",
		"price": 1360,
		"core_cost": 3,
		"loot_cost": {"cursed_ingot": 4, "wraith_essence": 6},
		"dmg_mult": 1.52,
		"speed_mult": 1.12,
		"range_mult": 1.24,
		"knockback_mult": 1.20,
		"crit_bonus": 0.22,
		"dash_cd_mult": 0.86,
		"hp_mult": 0.95,
		"crit_heal": 0.0,
		"kill_heal": 0.0,
		"poison_dps": 0.0,
		"brute_mult": 1.00,
		"ember_blast": false,
		"execute_mult": 1.35,
		"storm_wave": false,
		"trail_color": Color(0.78, 0.16, 0.96, 1.0),
		"accent": Color(0.84, 0.24, 1.0, 1.0),
		"stats_pills": ["+52% DAÑO", "+22% CRÍTICO", "EJECUCIÓN +35%"],
		"model": "res://assets/models/weapons/sword_abyssal_edge.glb",
		"fallback_model": "res://assets/models/weapons/sword_crimson_vampire.glb",
		"icon": "res://assets/icons/weapons/icon_sword_abyss.png",
		"fallback_icon": "res://assets/icons/relics/abyss_pact.png",
	},
	"sword_sovereign": {
		"id": "sword_sovereign",
		"title": "Mandoble del Soberano",
		"subtitle": "+75% Daño • +28% Alcance • Rayo + Robo Crít • Arma Definitiva",
		"act_req": 5,
		"tier_tag": "SOBERANA",
		"price": 2000,
		"core_cost": 4,
		"loot_cost": {"abyss_shard": 5, "cursed_ingot": 3},
		"dmg_mult": 1.75,
		"speed_mult": 1.18,
		"range_mult": 1.30,
		"knockback_mult": 1.35,
		"crit_bonus": 0.20,
		"dash_cd_mult": 0.82,
		"hp_mult": 1.10,
		"crit_heal": 2.0,
		"kill_heal": 4.0,
		"poison_dps": 0.0,
		"brute_mult": 1.20,
		"ember_blast": false,
		"execute_mult": 1.20,
		"storm_wave": true,
		"trail_color": Color(1.0, 0.78, 0.24, 1.0),
		"accent": Color(1.0, 0.78, 0.26, 1.0),
		"stats_pills": ["+75% DAÑO", "+20% CRÍTICO", "RAYO + ROBO VIDA"],
		"model": "res://assets/models/weapons/sword_sovereign.glb",
		"fallback_model": "res://assets/models/weapons/sword_runic_storm.glb",
		"icon": "res://assets/icons/weapons/icon_sword_sovereign.png",
		"fallback_icon": "res://assets/icons/relics/sovereign_wrath.png",
	},
}

const WEAPON_ORDER: Array[String] = [
	"iron_sword",
	"ash_greatsword",
	"spectral_saber",
	"crimson_vampire",
	"sword_plague_fang",
	"sword_bone_cleaver",
	"sword_ember_katana",
	"runic_storm",
	"sword_abyssal_edge",
	"sword_sovereign",
]

const LOOT_CATALOG: Dictionary = {
	"skeleton_skull": {
		"id": "skeleton_skull",
		"title": "Cráneo Fracturado",
		"value": 12,
		"icon": "res://assets/icons/loot/loot_skeleton_skull.png",
		"fallback_icon": "res://assets/icons/loot/loot_skeleton_skull.png",
	},
	"archer_arrowhead": {
		"id": "archer_arrowhead",
		"title": "Punta Rúnica",
		"value": 18,
		"icon": "res://assets/icons/loot/loot_archer_arrowhead.png",
		"fallback_icon": "res://assets/icons/loot/loot_archer_arrowhead.png",
	},
	"necro_tome": {
		"id": "necro_tome",
		"title": "Grimorio Rasgado",
		"value": 28,
		"icon": "res://assets/icons/loot/loot_necro_tome.png",
		"fallback_icon": "res://assets/icons/loot/loot_necro_tome.png",
	},
	"brute_plate": {
		"id": "brute_plate",
		"title": "Placa de Acero Oscuro",
		"value": 35,
		"icon": "res://assets/icons/loot/loot_brute_plate.png",
		"fallback_icon": "res://assets/icons/loot/loot_brute_plate.png",
	},
	"wraith_essence": {
		"id": "wraith_essence",
		"title": "Esencia Espectral",
		"value": 42,
		"icon": "res://assets/icons/loot/loot_wraith_essence.png",
		"fallback_icon": "res://assets/icons/loot/loot_wraith_essence.png",
	},
	"cursed_ingot": {
		"id": "cursed_ingot",
		"title": "Lingote Maldito",
		"value": 85,
		"icon": "res://assets/icons/loot/loot_cursed_ingot.png",
		"fallback_icon": "res://assets/icons/loot/loot_brute_plate.png",
	},
	"abyss_shard": {
		"id": "abyss_shard",
		"title": "Fragmento del Abismo",
		"value": 120,
		"icon": "res://assets/icons/loot/loot_abyss_shard.png",
		"fallback_icon": "res://assets/icons/loot/loot_wraith_essence.png",
	},
	"boss_heart": {
		"id": "boss_heart",
		"title": "Núcleo del Guardián",
		"value": 150,
		"icon": "res://assets/icons/loot/loot_boss_heart.png",
		"fallback_icon": "res://assets/icons/loot/loot_boss_heart.png",
	},
}

const LOOT_ORDER: Array[String] = [
	"skeleton_skull",
	"archer_arrowhead",
	"necro_tome",
	"brute_plate",
	"wraith_essence",
	"cursed_ingot",
	"abyss_shard",
	"boss_heart",
]

const GADGET_CATALOG: Dictionary = {
	"fire_flask": {
		"id": "fire_flask",
		"title": "Bomba de Brea Ardiente",
		"tag": "ARROJADIZA [F]",
		"base_price": 95,
		"act_step": 18,
		"pills": ["EXPLOSIÓN ÁREA", "+QUEMADURA 3s"],
		"accent": Color(1.0, 0.44, 0.16, 1.0),
		"icon": "res://assets/icons/gadgets/gadget_fire_flask.png",
		"fallback_icon": "res://assets/icons/shop/icon_blood_flask.png",
		"kind": "bomb",
	},
	"frost_charm": {
		"id": "frost_charm",
		"title": "Talismán de Escarcha",
		"tag": "3 PISOS",
		"base_price": 150,
		"act_step": 25,
		"pills": ["DASH CONGELA", "-45% VEL. ENEMIGOS"],
		"accent": Color(0.36, 0.88, 1.0, 1.0),
		"icon": "res://assets/icons/gadgets/gadget_frost_charm.png",
		"fallback_icon": "res://assets/icons/relics/ash_wake.png",
		"kind": "frost",
	},
	"whetstone_oil": {
		"id": "whetstone_oil",
		"title": "Aceite Rúnico de Combate",
		"tag": "2 PISOS",
		"base_price": 130,
		"act_step": 22,
		"pills": ["+25% DAÑO MELEE", "FILO DORADO"],
		"accent": Color(1.0, 0.78, 0.24, 1.0),
		"icon": "res://assets/icons/gadgets/gadget_whetstone_oil.png",
		"fallback_icon": "res://assets/icons/shop/icon_whetstone_forge.png",
		"kind": "oil",
	},
	"ward_totem": {
		"id": "ward_totem",
		"title": "Tótem Escudo Portátil",
		"tag": "BARRERA EXTRA",
		"base_price": 175,
		"act_step": 30,
		"pills": ["ABSORBE 1 GOLPE", "MÁX. 2 CARGAS"],
		"accent": Color(0.32, 0.68, 1.0, 1.0),
		"icon": "res://assets/icons/gadgets/gadget_ward_totem.png",
		"fallback_icon": "res://assets/icons/relics/runic_shield.png",
		"kind": "ward",
	},
	"merchant_seal": {
		"id": "merchant_seal",
		"title": "Sello de Contrabandista",
		"tag": "RE-ROLL ÉPICO",
		"base_price": 110,
		"act_step": 20,
		"pills": ["GARANTIZA ÉPICA+", "-15% DESCUENTO"],
		"accent": Color(0.92, 0.30, 0.42, 1.0),
		"icon": "res://assets/icons/gadgets/gadget_merchant_seal.png",
		"fallback_icon": "res://assets/icons/curses/curse_greed_idol.png",
		"kind": "seal",
	},
	"soul_lantern": {
		"id": "soul_lantern",
		"title": "Linterna Devora-Almas",
		"tag": "3 PISOS",
		"base_price": 160,
		"act_step": 25,
		"pills": ["+50% ORO Y BOTÍN", "IMÁN x2 ALCANCE"],
		"accent": Color(0.68, 0.38, 1.0, 1.0),
		"icon": "res://assets/icons/gadgets/gadget_soul_lantern.png",
		"fallback_icon": "res://assets/icons/loot/loot_wraith_essence.png",
		"kind": "lantern",
	},
}

const GADGET_ORDER: Array[String] = [
	"fire_flask",
	"whetstone_oil",
	"ward_totem",
	"frost_charm",
	"merchant_seal",
	"soul_lantern",
]

const FORGE_COSTS: Array[Dictionary] = [
	{"gold": 75, "cores": 0, "loot": {}},                                                # +1
	{"gold": 135, "cores": 0, "loot": {}},                                               # +2
	{"gold": 210, "cores": 1, "loot": {}},                                               # +3
	{"gold": 310, "cores": 1, "loot": {"cursed_ingot": 1}},                              # +4
	{"gold": 430, "cores": 1, "loot": {"cursed_ingot": 2}},                              # +5
	{"gold": 580, "cores": 2, "loot": {"cursed_ingot": 2}},                              # +6
	{"gold": 760, "cores": 2, "loot": {"cursed_ingot": 3}},                              # +7
	{"gold": 980, "cores": 3, "loot": {"abyss_shard": 2}},                               # +8
	{"gold": 1240, "cores": 3, "loot": {"abyss_shard": 3}},                              # +9
	{"gold": 1600, "cores": 4, "loot": {"abyss_shard": 4, "cursed_ingot": 2}},           # +10
]

const UPGRADE_POOL: Array[Dictionary] = [
	# --- COMUNES ---
	{
		"id": "sharp_edge",
		"title": "Filo Afilado",
		"description": "+12% de daño de ataque cuerpo a cuerpo.",
		"stats": ["+12% DAÑO"],
		"icon": "res://assets/icons/relics/sharp_edge.png",
		"rarity": "COMÚN",
		"accent": Color(0.76, 0.74, 0.70, 1.0),
	},
	{
		"id": "light_boots",
		"title": "Botas Ligeras",
		"description": "+10% de velocidad de movimiento.",
		"stats": ["+10% VELOCIDAD"],
		"icon": "res://assets/icons/relics/light_boots.png",
		"rarity": "COMÚN",
		"accent": Color(0.76, 0.74, 0.70, 1.0),
	},
	{
		"id": "stone_heart",
		"title": "Corazón de Piedra",
		"description": "+25 de vida máxima y cura 22 de vida actual.",
		"stats": ["+25 VIDA MÁX", "+22 CURACIÓN"],
		"icon": "res://assets/icons/relics/stone_heart.png",
		"rarity": "COMÚN",
		"accent": Color(0.76, 0.74, 0.70, 1.0),
	},
	{
		"id": "quick_reflexes",
		"title": "Reflejos Rápidos",
		"description": "-15% de enfriamiento del Dash.",
		"stats": ["-15% CD DASH"],
		"icon": "res://assets/icons/relics/quick_reflexes.png",
		"rarity": "COMÚN",
		"accent": Color(0.76, 0.74, 0.70, 1.0),
	},
	# --- RARAS ---
	{
		"id": "vampiric_edge",
		"title": "Filo Vampírico",
		"description": "Cura +3 de vida al matar (+1 por cada Acto).",
		"stats": ["+3+ VIDA / BAJA"],
		"icon": "res://assets/icons/relics/vampiric_edge.png",
		"rarity": "RARA",
		"accent": Color(0.32, 0.66, 0.94, 1.0),
	},
	{
		"id": "hawkeye",
		"title": "Ojo de Halcón",
		"description": "+12% de probabilidad de Golpe Crítico (×1.75).",
		"stats": ["+12% CRÍTICO"],
		"icon": "res://assets/icons/relics/hawkeye.png",
		"rarity": "RARA",
		"accent": Color(0.32, 0.66, 0.94, 1.0),
	},
	{
		"id": "steel_frenzy",
		"title": "Frenesí de Acero",
		"description": "+14% de velocidad de ataque cuerpo a cuerpo.",
		"stats": ["+14% VEL. ATAQUE"],
		"icon": "res://assets/icons/relics/steel_frenzy.png",
		"rarity": "RARA",
		"accent": Color(0.32, 0.66, 0.94, 1.0),
	},
	{
		"id": "tempered_armor",
		"title": "Armadura Templada",
		"description": "-10% de daño recibido de todos los golpes.",
		"stats": ["-10% DAÑO RECIBIDO"],
		"icon": "res://assets/icons/relics/tempered_armor.png",
		"rarity": "RARA",
		"accent": Color(0.32, 0.66, 0.94, 1.0),
	},
	# --- ÉPICAS ---
	{
		"id": "ash_wake",
		"title": "Estela de Ceniza",
		"description": "Al hacer Dash liberas una onda expansiva que escala con tu daño.",
		"stats": ["ONDA 85% DAÑO", "AL HACER DASH"],
		"icon": "res://assets/icons/relics/ash_wake.png",
		"rarity": "ÉPICA",
		"accent": Color(0.74, 0.36, 0.95, 1.0),
	},
	{
		"id": "long_blade",
		"title": "Espada Larga",
		"description": "+20% de alcance en tus ataques cuerpo a cuerpo.",
		"stats": ["+20% ALCANCE"],
		"icon": "res://assets/icons/relics/long_blade.png",
		"rarity": "ÉPICA",
		"accent": Color(0.74, 0.36, 0.95, 1.0),
	},
	{
		"id": "berserk_fury",
		"title": "Furia Berserker",
		"description": "+28% de daño adicional cuando tienes menos del 45% de vida.",
		"stats": ["+28% DAÑO", "SI VIDA < 45%"],
		"icon": "res://assets/icons/relics/berserk_fury.png",
		"rarity": "ÉPICA",
		"accent": Color(0.74, 0.36, 0.95, 1.0),
	},
	{
		"id": "runic_shield",
		"title": "Escudo Rúnico",
		"description": "Ganas una barrera que absorbe 1 golpe en cada piso.",
		"stats": ["BLOQUEA 1 GOLPE", "POR PISO"],
		"icon": "res://assets/icons/relics/runic_shield.png",
		"rarity": "ÉPICA",
		"accent": Color(0.74, 0.36, 0.95, 1.0),
	},
	# --- LEGENDARIAS ---
	{
		"id": "abyss_pact",
		"title": "Pacto del Abismo",
		"description": "+28% de daño de ataque y +15% de Crítico.",
		"stats": ["+28% DAÑO", "+15% CRÍTICO"],
		"icon": "res://assets/icons/relics/abyss_pact.png",
		"rarity": "LEGENDARIA",
		"accent": Color(0.98, 0.74, 0.22, 1.0),
	},
	{
		"id": "immortal_heart",
		"title": "Corazón Inmortal",
		"description": "+60 vida máx., +40% curación y +5+ robo de vida al matar.",
		"stats": ["+60 VIDA MÁX", "+5+ VIDA / BAJA"],
		"icon": "res://assets/icons/relics/immortal_heart.png",
		"rarity": "LEGENDARIA",
		"accent": Color(0.98, 0.74, 0.22, 1.0),
	},
	{
		"id": "phantom_step",
		"title": "Paso Fantasmal",
		"description": "-28% enfriamiento del Dash y onda expansiva de gran potencia.",
		"stats": ["-28% CD DASH", "ONDA 125% DAÑO"],
		"icon": "res://assets/icons/relics/phantom_step.png",
		"rarity": "LEGENDARIA",
		"accent": Color(0.98, 0.74, 0.22, 1.0),
	},
	{
		"id": "sovereign_wrath",
		"title": "Furia del Soberano",
		"description": "+22% daño, +18% velocidad de ataque y +15% alcance.",
		"stats": ["+22% DAÑO  +18% VEL", "+15% ALCANCE"],
		"icon": "res://assets/icons/relics/sovereign_wrath.png",
		"rarity": "LEGENDARIA",
		"accent": Color(0.98, 0.74, 0.22, 1.0),
	},
	# --- MALDITAS (RIESGO-RECOMPENSA) ---
	{
		"id": "curse_glass_cannon",
		"title": "Filo de Cristal",
		"description": "Poder extremo a cambio de fragilidad.",
		"stats": ["+35% DAÑO", "-20% VIDA MÁX"],
		"icon": "res://assets/icons/curses/curse_glass_cannon.png",
		"rarity": "MALDITA",
		"accent": Color(0.96, 0.22, 0.34, 1.0),
	},
	{
		"id": "curse_heavy_gambit",
		"title": "Pacto del Coloso",
		"description": "Blindaje imponente a costa de agilidad.",
		"stats": ["+45 VIDA  +18% ARMADURA", "-12% VELOCIDAD"],
		"icon": "res://assets/icons/curses/curse_heavy_gambit.png",
		"rarity": "MALDITA",
		"accent": Color(0.96, 0.22, 0.34, 1.0),
	},
	{
		"id": "curse_greed_idol",
		"title": "Ídolo de Avaricia",
		"description": "Atrae más oro pero enfurece a los enemigos.",
		"stats": ["+50% ORO / BOTÍN", "ENEMIGOS +18% DAÑO"],
		"icon": "res://assets/icons/curses/curse_greed_idol.png",
		"rarity": "MALDITA",
		"accent": Color(0.96, 0.22, 0.34, 1.0),
	},
]

const SHRINE_PACTS: Array[Dictionary] = [
	{
		"id": "blood_power",
		"title": "Pacto de Sangre",
		"cost": "-22% VIDA",
		"description": "Ganas +28% de daño de ataque permanente.",
		"stats": ["+28% DAÑO"],
		"icon": "res://assets/icons/pacts/blood_power.png",
		"accent": Color(0.90, 0.18, 0.18, 1.0),
	},
	{
		"id": "chalice_heal",
		"title": "Cáliz de Vitalidad",
		"cost": "SIN COSTE",
		"description": "Restaura +55% de tu vida máxima al instante.",
		"stats": ["+55% CURACIÓN"],
		"icon": "res://assets/icons/pacts/chalice_heal.png",
		"accent": Color(0.28, 0.84, 0.48, 1.0),
	},
	{
		"id": "relic_offering",
		"title": "Ofrenda de Reliquia",
		"cost": "-15 VIDA",
		"description": "Invocas una mejora Épica o Legendaria aleatoria.",
		"stats": ["RELIQUIA ÉPICA / LEG."],
		"icon": "res://assets/icons/pacts/relic_offering.png",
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
var enemy_damage_mult: float = 1.0
var gold_loot_mult: float = 1.0
var shrine_damage_bonus: float = 0.0

var gold: int = 0
var boss_cores: int = 0
var flask_charges: int = 2
var fire_bombs: int = 0
var ward_totems: int = 0
var frost_floors_left: int = 0
var oil_floors_left: int = 0
var lantern_floors_left: int = 0
var smuggler_seals: int = 0
var shop_rerolls_used: int = 0
var guaranteed_epic_reroll: bool = false
var shop_relic_discount: float = 0.0
var loot_bag: Dictionary = {}
var active_relics: Array[Dictionary] = []
var equipped_weapon_id: String = "iron_sword"
var owned_weapons: Dictionary = {"iron_sword": true}
var weapon_levels: Dictionary = {"iron_sword": 0}
var highest_unlocked_act: int = 1
var hero_level: int = 1
var hero_xp: int = 0
var run_xp_gained: int = 0
var completed_acts: Dictionary = {}
var selected_dungeon_act: int = 1
var nightmare_mode: bool = false
var _pending_replace_upgrade: Dictionary = {}
var is_in_shop: bool = false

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
var camera_view_index: int = 0
var camera_yaw_step: int = 0
var camera_zoom_factor: float = 1.0
var control_mode: int = CONTROL_MODE_HADES
var master_volume_percent: int = 100

var _sfx_library: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_pool_index: int = 0
var _ambient_player: AudioStreamPlayer = null
var _ambient_streams: Dictionary = {}
var _ambient_mode: String = "crypt"
var _ambient_tween: Tween = null
var _sfx_variants: Dictionary = {}
var _sfx_players_3d: Array[AudioStreamPlayer3D] = []
var _sfx_pool_index_3d: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	_ensure_input_map()
	_init_audio_pool()
	load_campaign_progress()
	_apply_master_volume()
	recalculate_stats()


func _apply_run_reset_fields(start_floor: int = 1, keep_campaign_gear: bool = true, p_nightmare: int = -1) -> void:
	if not keep_campaign_gear:
		gold = 0
		boss_cores = 0
		loot_bag.clear()
		equipped_weapon_id = "iron_sword"
		owned_weapons = {"iron_sword": true}
		weapon_levels = {"iron_sword": 0}
		hero_level = 1
		hero_xp = 0
		completed_acts.clear()
		selected_dungeon_act = clampi((start_floor - 1) / 10 + 1, 1, 5)
		nightmare_mode = false
	if p_nightmare == 0:
		nightmare_mode = false
	elif p_nightmare == 1:
		nightmare_mode = true

	run_xp_gained = 0
	active_relics.clear()
	shrine_damage_bonus = 0.0
	flask_charges = 2
	fire_bombs = 0
	ward_totems = 0
	frost_floors_left = 0
	oil_floors_left = 0
	lantern_floors_left = 0
	smuggler_seals = 0
	shop_rerolls_used = 0
	guaranteed_epic_reroll = false
	shop_relic_discount = 0.0
	_pending_replace_upgrade = {}
	is_in_shop = false
	_set_ambient_ducked(false)

	current_room_depth = maxi(start_floor, 1)
	selected_dungeon_act = clampi((current_room_depth - 1) / 10 + 1, 1, 5)
	enemies_remaining = 0
	enemies_killed = 0
	bosses_defeated = 0
	upgrades_collected.clear()
	is_game_over = false
	is_victory_shown = false
	endless_mode = false
	is_choosing_upgrade = false
	is_choosing_shrine = false

	recalculate_stats()
	current_health = max_health

	Engine.time_scale = 1.0
	get_tree().paused = false


func prepare_run_state(start_floor: int = 1, keep_campaign_gear: bool = true, p_nightmare: int = -1) -> void:
	_apply_run_reset_fields(start_floor, keep_campaign_gear, p_nightmare)


func reset_run(start_floor: int = 1, keep_campaign_gear: bool = true, p_nightmare: int = -1) -> void:
	_apply_run_reset_fields(start_floor, keep_campaign_gear, p_nightmare)

	stats_changed.emit()
	economy_changed.emit()
	hero_progression_changed.emit(hero_level, hero_xp, get_xp_for_next_level())
	nightmare_mode_changed.emit(nightmare_mode)
	room_changed.emit(current_room_depth)
	enemies_count_changed.emit(0)
	dash_cooldown_changed.emit(1.0)
	boss_defeated.emit()
	run_restarted.emit()


func get_xp_for_next_level(lvl: int = -1) -> int:
	var use_lvl: int = hero_level if lvl <= 0 else lvl
	var step: float = float(maxi(use_lvl - 1, 0))
	return int(roundf(90.0 + step * 45.0 + pow(step, 1.28) * 14.0))


func get_dungeon_info(act_num: int = -1) -> Dictionary:
	var act: int = clampi((current_room_depth - 1) / 10 + 1 if act_num <= 0 else act_num, 1, DUNGEONS.size())
	return DUNGEONS[act - 1]


func is_act_nightmare_unlocked(act_num: int) -> bool:
	return bool(completed_acts.get(str(act_num), false)) or highest_unlocked_act > act_num


func set_nightmare_mode(enabled: bool) -> void:
	nightmare_mode = enabled
	nightmare_mode_changed.emit(nightmare_mode)
	recalculate_stats()
	save_campaign_progress()


func get_effective_enemy_depth(floor_num: int = -1) -> int:
	var f: int = current_room_depth if floor_num <= 0 else floor_num
	if nightmare_mode:
		return maxi(f, maxi(hero_level + 2, 26))
	return f


func add_hero_xp(amount: int) -> int:
	if amount <= 0:
		return hero_level
	hero_xp += amount
	run_xp_gained += amount
	var leveled: bool = false
	while hero_level < MAX_HERO_LEVEL:
		var need: int = get_xp_for_next_level(hero_level)
		if hero_xp < need:
			break
		hero_xp -= need
		hero_level += 1
		leveled = true
		recalculate_stats()
		if not is_game_over:
			heal_player(max_health * 0.30)
		hero_leveled_up.emit(hero_level)
		play_sfx("upgrade_pick", 0.04)
		banner_requested.emit("¡NIVEL DE HÉROE %d!" % hero_level, "+3.5 Vida Máx • +1.6% Daño • +30% Curación")
	if hero_level >= MAX_HERO_LEVEL:
		hero_xp = mini(hero_xp, get_xp_for_next_level(MAX_HERO_LEVEL))
	hero_progression_changed.emit(hero_level, hero_xp, get_xp_for_next_level())
	if leveled:
		save_campaign_progress()
	return hero_level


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


func is_merchant_floor(floor_num: int = -1) -> bool:
	var f: int = current_room_depth if floor_num <= 0 else floor_num
	if is_boss_floor(f):
		return false
	# Safe room every 3 floors (skipping 8/18/28/38/48 right before pre-boss) AND before every boss (9, 19, 29, 39, 49)
	return (f % 3 == 0 and f % 10 != 8) or (f % 10 == 9)


func is_epic_chest_floor(floor_num: int = -1) -> bool:
	var f: int = current_room_depth if floor_num <= 0 else floor_num
	return f > 0 and (f % 10 == 5 or is_boss_floor(f))


func is_gold_chest_floor(floor_num: int = -1) -> bool:
	var f: int = current_room_depth if floor_num <= 0 else floor_num
	if is_merchant_floor(f) or is_boss_floor(f) or is_epic_chest_floor(f):
		return false
	# Alternate Gold/Loot chests with Relic chests so builds cannot snowball endlessly
	return (f % 3 == 1)


func is_shrine_floor(floor_num: int = -1) -> bool:
	var f: int = current_room_depth if floor_num <= 0 else floor_num
	return f >= 4 and (f % 4 == 0) and not is_boss_floor(f) and not is_merchant_floor(f)


func on_room_entered() -> void:
	var act_num: int = clampi((current_room_depth - 1) / 10 + 1, 1, 5)
	selected_dungeon_act = act_num
	if act_num > highest_unlocked_act:
		highest_unlocked_act = act_num
		save_campaign_progress()
	if has_runic_shield:
		room_shield_active = true
	recalculate_stats()


func set_enemies_remaining(count: int) -> void:
	enemies_remaining = maxi(count, 0)
	enemies_count_changed.emit(enemies_remaining)


func register_enemy_killed(was_boss: bool = false) -> void:
	enemies_killed += 1
	var w: Dictionary = get_equipped_weapon()
	var total_kill_heal: float = lifesteal_on_kill + float(w.get("kill_heal", 0.0))
	if total_kill_heal > 0.0 and not is_game_over:
		heal_player(total_kill_heal)
	if was_boss:
		bosses_defeated += 1
		var cleared_act: int = clampi((current_room_depth - 1) / 10 + 1, 1, 5)
		completed_acts[str(cleared_act)] = true
		if cleared_act < 5 and highest_unlocked_act <= cleared_act:
			highest_unlocked_act = cleared_act + 1
		save_campaign_progress()
		if _ambient_player != null:
			var tw_end: Tween = create_tween()
			tw_end.set_parallel(true)
			tw_end.tween_property(_ambient_player, "pitch_scale", 1.0, 0.8)
			tw_end.tween_property(_ambient_player, "volume_db", -18.5, 0.8)
		boss_defeated.emit()


func register_crit_landed() -> void:
	var w: Dictionary = get_equipped_weapon()
	var c_heal: float = float(w.get("crit_heal", 0.0))
	if c_heal > 0.0 and not is_game_over:
		heal_player(c_heal)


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
	if not is_merchant_floor(current_room_depth):
		var base_clear_xp: float = float(24 + get_effective_enemy_depth() * 5) * (1.65 if nightmare_mode else 1.0)
		add_hero_xp(int(roundf(base_clear_xp)))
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


func compute_player_attack_damage(combo_mult: float = 1.0) -> Dictionary:
	var dmg: float = attack_damage * combo_mult
	if berserk_bonus > 0.0 and current_health < max_health * 0.45:
		dmg *= (1.0 + berserk_bonus)
	var is_crit: bool = randf() < crit_chance
	if is_crit:
		dmg *= 1.75
		register_crit_landed()
	return {"damage": dmg, "is_crit": is_crit}


func get_mitigated_player_damage(amount: float) -> float:
	return maxf(1.0, amount * enemy_damage_mult * (1.0 - minf(damage_reduction, 0.50)))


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
	if ward_totems > 0:
		ward_totems -= 1
		play_sfx("shield_break", 0.05)
		request_screen_flash(Color(0.32, 0.68, 1.0, 1.0), 0.38)
		stats_changed.emit()
		economy_changed.emit()
		banner_requested.emit("TÓTEM ESCUDO", "¡Barrera portátil absorbió el impacto!")
		return false

	var mitigated: float = get_mitigated_player_damage(amount)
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


func get_equipped_weapon() -> Dictionary:
	return WEAPONS.get(equipped_weapon_id, WEAPONS["iron_sword"]) as Dictionary


func get_weapon_level(weapon_id: String = "") -> int:
	var id: String = equipped_weapon_id if weapon_id.is_empty() else weapon_id
	return int(weapon_levels.get(id, 0))


func get_weapon_forge_cost(weapon_id: String = "") -> Dictionary:
	var id: String = equipped_weapon_id if weapon_id.is_empty() else weapon_id
	var lvl: int = get_weapon_level(id)
	if lvl >= MAX_FORGE_LEVEL or lvl >= FORGE_COSTS.size():
		return {"maxed": true, "gold": 0, "cores": 0, "loot": {}}
	var row: Dictionary = FORGE_COSTS[lvl]
	return {
		"maxed": false,
		"gold": int(row["gold"]),
		"cores": int(row["cores"]),
		"loot": (row["loot"] as Dictionary).duplicate(),
	}


func is_weapon_act_unlocked(weapon_id: String) -> bool:
	if bool(owned_weapons.get(weapon_id, false)):
		return true
	var w: Dictionary = WEAPONS.get(weapon_id, {}) as Dictionary
	var req_act: int = int(w.get("act_req", 1))
	var cur_act: int = clampi((current_room_depth - 1) / 10 + 1, 1, 5)
	return highest_unlocked_act >= req_act or cur_act >= req_act


func can_afford_loot(loot_reqs: Dictionary) -> bool:
	for lid_var: Variant in loot_reqs.keys():
		var lid: String = str(lid_var)
		var need: int = int(loot_reqs[lid_var])
		if int(loot_bag.get(lid, 0)) < need:
			return false
	return true


func _consume_loot(loot_reqs: Dictionary) -> void:
	for lid_var: Variant in loot_reqs.keys():
		var lid: String = str(lid_var)
		var need: int = int(loot_reqs[lid_var])
		var left: int = int(loot_bag.get(lid, 0)) - need
		if left > 0:
			loot_bag[lid] = left
		else:
			loot_bag.erase(lid)


func recalculate_stats() -> void:
	var prev_max: float = max_health
	var w: Dictionary = get_equipped_weapon()
	var forge_lvl: int = get_weapon_level(equipped_weapon_id)
	var forge_mult: float = 1.0 + float(forge_lvl) * FORGE_DMG_BONUS_RATE
	var lvl_f: float = float(maxi(hero_level - 1, 0))
	var act_bonus: float = float(clampi((current_room_depth - 1) / 10, 0, 4))

	var bonus_dmg: float = shrine_damage_bonus + (0.25 if oil_floors_left > 0 else 0.0)
	var bonus_hp: float = 0.0
	var bonus_speed: float = 0.0
	var bonus_atk_spd: float = 0.0
	var bonus_range: float = 0.0
	var bonus_crit: float = float(w.get("crit_bonus", 0.0))
	var bonus_dr: float = 0.0
	var bonus_lifesteal: float = 0.0
	var dash_cd_mult: float = float(w.get("dash_cd_mult", 1.0))
	var shockwave_mult: float = 0.0
	var b_bonus: float = 0.0
	var shield_flag: bool = false
	var e_dmg_mult: float = 1.0
	var g_mult: float = (1.50 if lantern_floors_left > 0 else 1.0) + (0.45 if nightmare_mode else 0.0)
	var hp_mult: float = float(w.get("hp_mult", 1.0))

	for r: Dictionary in active_relics:
		match str(r.get("id", "")):
			"sharp_edge": bonus_dmg += 0.12
			"light_boots": bonus_speed += 0.10
			"stone_heart": bonus_hp += 25.0
			"quick_reflexes": dash_cd_mult *= 0.85
			"vampiric_edge": bonus_lifesteal += 3.0 + act_bonus
			"hawkeye": bonus_crit += 0.12
			"steel_frenzy": bonus_atk_spd += 0.14
			"tempered_armor": bonus_dr += 0.10
			"ash_wake": shockwave_mult += 0.85
			"long_blade": bonus_range += 0.20
			"berserk_fury": b_bonus += 0.28
			"runic_shield": shield_flag = true
			"abyss_pact":
				bonus_dmg += 0.28
				bonus_crit += 0.15
			"immortal_heart":
				bonus_hp += 60.0
				bonus_lifesteal += 5.0 + act_bonus
			"phantom_step":
				dash_cd_mult *= 0.72
				shockwave_mult += 1.25
			"sovereign_wrath":
				bonus_dmg += 0.22
				bonus_atk_spd += 0.18
				bonus_range += 0.15
			"curse_glass_cannon":
				bonus_dmg += 0.35
				hp_mult *= 0.80
			"curse_heavy_gambit":
				bonus_hp += 45.0
				bonus_dr += 0.18
				bonus_speed -= 0.12
			"curse_greed_idol":
				g_mult += 0.50
				e_dmg_mult += 0.18

	max_health = maxf(40.0, roundf((BASE_MAX_HEALTH + lvl_f * HERO_LEVEL_HP_BONUS + bonus_hp) * hp_mult))
	if current_health > max_health:
		current_health = max_health
	elif max_health > prev_max and prev_max > 0.0:
		current_health = minf(max_health, current_health + (max_health - prev_max) * 0.5)

	attack_damage = roundf(BASE_ATTACK_DAMAGE * float(w.get("dmg_mult", 1.0)) * forge_mult * (1.0 + lvl_f * HERO_LEVEL_DMG_RATE + bonus_dmg) * 10.0) / 10.0
	move_speed = clampf(BASE_MOVE_SPEED * (1.0 + bonus_speed), 3.6, 9.2)
	dash_cooldown = clampf(BASE_DASH_COOLDOWN * dash_cd_mult, 0.38, 1.5)
	attack_speed_mult = clampf(float(w.get("speed_mult", 1.0)) + bonus_atk_spd, 0.65, 2.15)
	attack_range_mult = clampf(float(w.get("range_mult", 1.0)) + bonus_range, 0.75, 2.0)
	crit_chance = clampf(0.05 + bonus_crit, 0.0, 0.75)
	lifesteal_on_kill = bonus_lifesteal
	damage_reduction = clampf(bonus_dr, 0.0, 0.50)
	dash_shockwave_damage = roundf(maxf(18.0, attack_damage * shockwave_mult)) if shockwave_mult > 0.0 else 0.0
	berserk_bonus = b_bonus
	has_runic_shield = shield_flag
	enemy_damage_mult = e_dmg_mult
	gold_loot_mult = g_mult
	stats_changed.emit()


func add_gold(amount: int) -> void:
	if amount <= 0:
		return
	var gained: int = int(roundf(float(amount) * gold_loot_mult))
	gold += maxi(gained, 1)
	play_sfx("coin_pickup", 0.12)
	economy_changed.emit()


func add_loot(loot_id: String, count: int = 1) -> void:
	if not LOOT_CATALOG.has(loot_id) or count <= 0:
		return
	loot_bag[loot_id] = int(loot_bag.get(loot_id, 0)) + count
	play_sfx("loot_pickup", 0.10)
	economy_changed.emit()


func add_boss_core(count: int = 1) -> void:
	boss_cores += maxi(count, 0)
	play_sfx("upgrade_pick", 0.05)
	economy_changed.emit()


func add_flask(count: int = 1) -> bool:
	if flask_charges >= MAX_FLASKS:
		return false
	flask_charges = mini(flask_charges + count, MAX_FLASKS)
	play_sfx("heal", 0.08)
	economy_changed.emit()
	return true


func use_flask() -> bool:
	if is_game_over or is_choosing_upgrade or is_choosing_shrine or is_in_shop:
		return false
	if flask_charges <= 0 or current_health >= max_health - 0.5:
		return false
	flask_charges -= 1
	heal_player(max_health * FLASK_HEAL_RATIO)
	play_sfx("flask_drink", 0.06)
	economy_changed.emit()
	return true


func get_loot_total_value() -> int:
	var total: int = 0
	for id_var: Variant in loot_bag.keys():
		var lid: String = str(id_var)
		var qty: int = int(loot_bag[lid])
		var item: Dictionary = LOOT_CATALOG.get(lid, {}) as Dictionary
		total += int(item.get("value", 10)) * qty
	return int(roundf(float(total) * gold_loot_mult))


func get_loot_total_count() -> int:
	var n: int = 0
	for qty: Variant in loot_bag.values():
		n += int(qty)
	return n


func get_common_loot_value() -> int:
	var total: int = 0
	for id_var: Variant in loot_bag.keys():
		var lid: String = str(id_var)
		if lid == "cursed_ingot" or lid == "abyss_shard":
			continue
		var qty: int = int(loot_bag[lid])
		var item: Dictionary = LOOT_CATALOG.get(lid, {}) as Dictionary
		total += int(item.get("value", 10)) * qty
	return int(roundf(float(total) * gold_loot_mult))


func sell_common_loot() -> int:
	var earned: int = get_common_loot_value()
	if earned <= 0:
		return 0
	gold += earned
	for lid: String in ["skeleton_skull", "archer_arrowhead", "necro_tome", "brute_plate", "wraith_essence"]:
		loot_bag.erase(lid)
	play_sfx("shop_buy", 0.05)
	save_campaign_progress()
	economy_changed.emit()
	return earned


func sell_loot_item(loot_id: String, count: int = 1) -> int:
	if loot_id == "boss_heart":
		return sell_boss_core()
	var have: int = int(loot_bag.get(loot_id, 0))
	if have <= 0 or not LOOT_CATALOG.has(loot_id):
		return 0
	var qty_to_sell: int = have if count < 0 else mini(have, count)
	var item: Dictionary = LOOT_CATALOG[loot_id] as Dictionary
	var earned: int = int(roundf(float(int(item.get("value", 10)) * qty_to_sell) * gold_loot_mult))
	var left: int = have - qty_to_sell
	if left > 0:
		loot_bag[loot_id] = left
	else:
		loot_bag.erase(loot_id)
	gold += earned
	play_sfx("shop_buy", 0.05)
	save_campaign_progress()
	economy_changed.emit()
	return earned


func sell_all_loot() -> int:
	var earned: int = get_loot_total_value()
	if earned <= 0:
		return 0
	gold += earned
	loot_bag.clear()
	play_sfx("shop_buy", 0.05)
	save_campaign_progress()
	economy_changed.emit()
	return earned


func sell_boss_core() -> int:
	if boss_cores <= 0:
		return 0
	var val: int = int((LOOT_CATALOG["boss_heart"] as Dictionary)["value"])
	boss_cores -= 1
	gold += val
	play_sfx("shop_buy", 0.05)
	save_campaign_progress()
	economy_changed.emit()
	return val


func buy_flask() -> bool:
	if flask_charges >= MAX_FLASKS or gold < FLASK_COST:
		return false
	gold -= FLASK_COST
	flask_charges += 1
	play_sfx("shop_buy", 0.06)
	save_campaign_progress()
	economy_changed.emit()
	return true


func buy_or_equip_weapon(weapon_id: String) -> bool:
	if not WEAPONS.has(weapon_id):
		return false
	if bool(owned_weapons.get(weapon_id, false)):
		equipped_weapon_id = weapon_id
		play_sfx("sword_crit", 0.05)
		recalculate_stats()
		save_campaign_progress()
		economy_changed.emit()
		return true
	if not is_weapon_act_unlocked(weapon_id):
		return false
	var w: Dictionary = WEAPONS[weapon_id] as Dictionary
	var price: int = int(w["price"])
	var c_cost: int = int(w.get("core_cost", 0))
	var l_cost: Dictionary = w.get("loot_cost", {}) as Dictionary
	if gold < price or boss_cores < c_cost or not can_afford_loot(l_cost):
		return false
	gold -= price
	boss_cores -= c_cost
	_consume_loot(l_cost)
	owned_weapons[weapon_id] = true
	weapon_levels[weapon_id] = 0
	equipped_weapon_id = weapon_id
	play_sfx("forge_anvil", 0.04)
	recalculate_stats()
	save_campaign_progress()
	economy_changed.emit()
	return true


func upgrade_equipped_weapon() -> bool:
	var cost: Dictionary = get_weapon_forge_cost(equipped_weapon_id)
	if bool(cost["maxed"]):
		return false
	var g_cost: int = int(cost["gold"])
	var c_cost: int = int(cost["cores"])
	var l_cost: Dictionary = cost.get("loot", {}) as Dictionary
	if gold < g_cost or boss_cores < c_cost or not can_afford_loot(l_cost):
		return false
	gold -= g_cost
	boss_cores -= c_cost
	_consume_loot(l_cost)
	weapon_levels[equipped_weapon_id] = get_weapon_level(equipped_weapon_id) + 1
	play_sfx("forge_anvil", 0.05)
	recalculate_stats()
	save_campaign_progress()
	economy_changed.emit()
	return true


func get_gadget_price(gadget_id: String) -> int:
	var g: Dictionary = GADGET_CATALOG.get(gadget_id, {}) as Dictionary
	var cur_act: int = clampi((current_room_depth - 1) / 10 + 1, 1, 5)
	return int(g.get("base_price", 100)) + (cur_act - 1) * int(g.get("act_step", 20))


func roll_shop_gadgets(count: int = 4) -> Array[String]:
	var pool: Array[String] = GADGET_ORDER.duplicate()
	pool.shuffle()
	var res: Array[String] = []
	for i: int in range(mini(count, pool.size())):
		res.append(pool[i])
	return res


func is_gadget_at_cap(gadget_id: String) -> bool:
	match gadget_id:
		"fire_flask": return fire_bombs >= MAX_FIRE_BOMBS
		"ward_totem": return ward_totems >= MAX_WARD_TOTEMS
		"frost_charm": return frost_floors_left >= 3
		"whetstone_oil": return oil_floors_left >= 2
		"soul_lantern": return lantern_floors_left >= 3
		"merchant_seal": return smuggler_seals >= 2
	return false


func buy_gadget(gadget_id: String) -> bool:
	if not GADGET_CATALOG.has(gadget_id) or is_gadget_at_cap(gadget_id):
		return false
	var price: int = get_gadget_price(gadget_id)
	if gold < price:
		return false
	gold -= price
	match gadget_id:
		"fire_flask": fire_bombs = mini(fire_bombs + 1, MAX_FIRE_BOMBS)
		"ward_totem": ward_totems = mini(ward_totems + 1, MAX_WARD_TOTEMS)
		"frost_charm": frost_floors_left = 3
		"whetstone_oil": oil_floors_left = 2
		"soul_lantern": lantern_floors_left = 3
		"merchant_seal": smuggler_seals = mini(smuggler_seals + 1, 2)
	play_sfx("shop_buy", 0.05)
	recalculate_stats()
	save_campaign_progress()
	economy_changed.emit()
	return true


func use_fire_bomb() -> bool:
	if is_game_over or is_choosing_upgrade or is_choosing_shrine or is_in_shop or fire_bombs <= 0:
		return false
	fire_bombs -= 1
	economy_changed.emit()
	gadget_triggered.emit("fire_flask")
	return true


func get_shop_reroll_cost() -> int:
	return BASE_REROLL_COST * int(pow(2.0, float(mini(shop_rerolls_used, 4))))


func spend_reroll_gold() -> bool:
	var cost: int = get_shop_reroll_cost()
	if gold < cost:
		return false
	gold -= cost
	shop_rerolls_used += 1
	shop_relic_discount = 0.0
	play_sfx("coin_pickup", 0.06)
	save_campaign_progress()
	economy_changed.emit()
	return true


func use_smuggler_seal_reroll() -> bool:
	if smuggler_seals <= 0:
		return false
	smuggler_seals -= 1
	guaranteed_epic_reroll = true
	shop_relic_discount = 0.15
	play_sfx("upgrade_pick", 0.06)
	economy_changed.emit()
	return true


func request_shop_open() -> void:
	if is_game_over or is_choosing_upgrade or is_choosing_shrine or is_in_shop:
		return
	is_in_shop = true
	_set_ambient_ducked(true)
	Engine.time_scale = 1.0
	get_tree().paused = true
	shop_requested.emit()


func close_shop() -> void:
	is_in_shop = false
	_set_ambient_ducked(false)
	get_tree().paused = false
	save_campaign_progress()


func roll_shop_relics(force_high_rarity: bool = false) -> Array[Dictionary]:
	var curses: Array[Dictionary] = []
	var high_pool: Array[Dictionary] = []
	var normal_pool: Array[Dictionary] = []
	for u: Dictionary in UPGRADE_POOL:
		var uid: String = u["id"] as String
		var owned_already: bool = false
		for r: Dictionary in active_relics:
			if str(r.get("id", "")) == uid:
				owned_already = true
				break
		if owned_already:
			continue
		var rar: String = str(u["rarity"])
		if rar == "MALDITA":
			curses.append(u)
		else:
			normal_pool.append(u)
			if rar == "ÉPICA" or rar == "LEGENDARIA":
				high_pool.append(u)
	high_pool.shuffle()
	normal_pool.shuffle()
	curses.shuffle()
	var res: Array[Dictionary] = []
	if force_high_rarity and not high_pool.is_empty():
		var top: Dictionary = high_pool[0]
		res.append(top)
		for candidate: Dictionary in normal_pool:
			if str(candidate["id"]) != str(top["id"]) and res.size() < 2:
				res.append(candidate)
	else:
		for i: int in range(mini(2, normal_pool.size())):
			res.append(normal_pool[i])
	if not curses.is_empty():
		res.append(curses[0])
	elif normal_pool.size() >= 3:
		for candidate: Dictionary in normal_pool:
			if not (candidate in res):
				res.append(candidate)
				break
	return res


func get_relic_shop_price(rarity: String) -> int:
	var base_p: int = 85
	match rarity:
		"COMÚN": base_p = 75
		"RARA": base_p = 115
		"ÉPICA": base_p = 165
		"LEGENDARIA": base_p = 240
		"MALDITA": base_p = 95
	var cur_act: int = clampi((current_room_depth - 1) / 10 + 1, 1, 5)
	var scaled: float = float(base_p) * (1.0 + float(cur_act - 1) * 0.16)
	if shop_relic_discount > 0.0:
		scaled *= (1.0 - shop_relic_discount)
	return int(roundf(scaled))


func buy_shop_relic(upgrade_id: String, price: int) -> bool:
	if gold < price:
		return false
	if active_relics.size() >= MAX_RELIC_SLOTS:
		return false
	gold -= price
	apply_upgrade(upgrade_id, false)
	save_campaign_progress()
	economy_changed.emit()
	return true


func save_campaign_progress() -> void:
	var data: Dictionary = {
		"highest_unlocked_act": highest_unlocked_act,
		"hero_level": hero_level,
		"hero_xp": hero_xp,
		"completed_acts": completed_acts,
		"selected_dungeon_act": selected_dungeon_act,
		"nightmare_mode": nightmare_mode,
		"owned_weapons": owned_weapons,
		"weapon_levels": weapon_levels,
		"equipped_weapon_id": equipped_weapon_id,
		"gold": gold,
		"boss_cores": boss_cores,
		"loot_bag": loot_bag,
		"camera_view_index": camera_view_index,
		"camera_yaw_step": camera_yaw_step,
		"camera_zoom_factor": camera_zoom_factor,
		"control_mode": control_mode,
		"master_volume_percent": master_volume_percent,
	}
	var f: FileAccess = FileAccess.open(CAMPAIGN_SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()


func load_campaign_progress() -> void:
	if not FileAccess.file_exists(CAMPAIGN_SAVE_PATH):
		return
	var f: FileAccess = FileAccess.open(CAMPAIGN_SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed as Dictionary
	highest_unlocked_act = clampi(int(d.get("highest_unlocked_act", 1)), 1, 5)
	hero_level = clampi(int(d.get("hero_level", 1)), 1, MAX_HERO_LEVEL)
	hero_xp = maxi(int(d.get("hero_xp", 0)), 0)
	if d.get("completed_acts") is Dictionary:
		completed_acts = (d["completed_acts"] as Dictionary).duplicate()
	selected_dungeon_act = clampi(int(d.get("selected_dungeon_act", highest_unlocked_act)), 1, highest_unlocked_act)
	nightmare_mode = bool(d.get("nightmare_mode", false)) and is_act_nightmare_unlocked(selected_dungeon_act)
	if d.get("owned_weapons") is Dictionary:
		owned_weapons = (d["owned_weapons"] as Dictionary).duplicate()
		owned_weapons["iron_sword"] = true
	if d.get("weapon_levels") is Dictionary:
		weapon_levels = (d["weapon_levels"] as Dictionary).duplicate()
	if d.get("loot_bag") is Dictionary:
		loot_bag.clear()
		var saved_bag: Dictionary = d["loot_bag"] as Dictionary
		for k_var: Variant in saved_bag.keys():
			var lid: String = str(k_var)
			var qty: int = int(saved_bag[k_var])
			if LOOT_CATALOG.has(lid) and qty > 0:
				loot_bag[lid] = qty
	var eq: String = str(d.get("equipped_weapon_id", "iron_sword"))
	equipped_weapon_id = eq if bool(owned_weapons.get(eq, false)) else "iron_sword"
	gold = maxi(int(d.get("gold", 0)), 0)
	boss_cores = maxi(int(d.get("boss_cores", 0)), 0)
	camera_view_index = clampi(int(d.get("camera_view_index", 0)), 0, CAMERA_VIEW_NAMES.size() - 1)
	camera_yaw_step = int(d.get("camera_yaw_step", 0))
	camera_zoom_factor = clampf(float(d.get("camera_zoom_factor", 1.0)), 0.72, 1.35)
	control_mode = clampi(int(d.get("control_mode", CONTROL_MODE_HADES)), 0, CONTROL_MODE_NAMES.size() - 1)
	master_volume_percent = clampi(int(d.get("master_volume_percent", 100)), 0, 100)


func get_camera_view_name(idx: int = -1) -> String:
	var use_idx: int = camera_view_index if idx < 0 else idx
	return CAMERA_VIEW_NAMES[clampi(use_idx, 0, CAMERA_VIEW_NAMES.size() - 1)]


func get_control_mode_name(idx: int = -1) -> String:
	var use_idx: int = control_mode if idx < 0 else idx
	return CONTROL_MODE_NAMES[clampi(use_idx, 0, CONTROL_MODE_NAMES.size() - 1)]


func get_control_mode_desc(idx: int = -1) -> String:
	var use_idx: int = control_mode if idx < 0 else idx
	return CONTROL_MODE_DESCS[clampi(use_idx, 0, CONTROL_MODE_DESCS.size() - 1)]


func set_control_mode(mode: int, notify_banner: bool = false) -> void:
	var next_mode: int = clampi(mode, 0, CONTROL_MODE_NAMES.size() - 1)
	control_mode = next_mode
	var mname: String = get_control_mode_name(control_mode)
	control_mode_changed.emit(control_mode, mname)
	if notify_banner:
		banner_requested.emit("CONTROL: " + mname.to_upper(), get_control_mode_desc(control_mode))
		play_sfx("card_hover", 0.03)
	save_campaign_progress()


func cycle_control_mode(notify_banner: bool = true) -> void:
	set_control_mode((control_mode + 1) % CONTROL_MODE_NAMES.size(), notify_banner)


func set_master_volume_percent(pct: int) -> void:
	master_volume_percent = clampi(pct, 0, 100)
	_apply_master_volume()
	master_volume_changed.emit(master_volume_percent)
	save_campaign_progress()


func _apply_master_volume() -> void:
	var master_idx: int = AudioServer.get_bus_index(&"Master")
	if master_idx == -1:
		master_idx = 0
	var lin: float = clampf(float(master_volume_percent) / 100.0, 0.0, 1.0)
	AudioServer.set_bus_mute(master_idx, master_volume_percent <= 0)
	AudioServer.set_bus_volume_db(master_idx, linear_to_db(maxf(lin, 0.0001)))


func apply_upgrade(upgrade_id: String, close_modal: bool = true) -> void:
	var found: Dictionary = {}
	for u: Dictionary in UPGRADE_POOL:
		if str(u["id"]) == upgrade_id:
			found = u
			break
	if found.is_empty():
		return

	if active_relics.size() >= MAX_RELIC_SLOTS and close_modal:
		_pending_replace_upgrade = found
		relic_replace_requested.emit(found, active_relics)
		return
	elif active_relics.size() >= MAX_RELIC_SLOTS:
		return

	_finalize_relic_equip(found, close_modal)


func replace_relic_at(slot_index: int) -> void:
	if _pending_replace_upgrade.is_empty():
		is_choosing_upgrade = false
		get_tree().paused = false
		return
	if slot_index >= 0 and slot_index < active_relics.size():
		active_relics[slot_index] = _pending_replace_upgrade
	var equipped: Dictionary = _pending_replace_upgrade
	_pending_replace_upgrade = {}
	_apply_relic_instant_heal(str(equipped["id"]))
	upgrades_collected.append(str(equipped["title"]))
	recalculate_stats()
	is_choosing_upgrade = false
	get_tree().paused = false
	play_sfx("upgrade_pick", 0.05)
	economy_changed.emit()
	upgrade_applied.emit(str(equipped["title"]))
	banner_requested.emit(str(equipped["title"]).to_upper(), "Reliquia equipada (%d/%d)" % [active_relics.size(), MAX_RELIC_SLOTS])


func discard_pending_relic() -> void:
	_pending_replace_upgrade = {}
	is_choosing_upgrade = false
	get_tree().paused = false
	add_gold(25)
	banner_requested.emit("RELIQUIA DESCARTADA", "+25 Oro reciclado")


func _finalize_relic_equip(found: Dictionary, close_modal: bool) -> void:
	active_relics.append(found)
	var uid: String = str(found["id"])
	_apply_relic_instant_heal(uid)
	var applied_title: String = str(found["title"])
	upgrades_collected.append(applied_title)
	recalculate_stats()
	if uid == "runic_shield":
		room_shield_active = true
	if close_modal:
		is_choosing_upgrade = false
		get_tree().paused = false
	play_sfx("upgrade_pick", 0.05)
	stats_changed.emit()
	economy_changed.emit()
	upgrade_applied.emit(applied_title)
	banner_requested.emit(applied_title.to_upper(), "Reliquia equipada (%d/%d)" % [active_relics.size(), MAX_RELIC_SLOTS])


func _apply_relic_instant_heal(uid: String) -> void:
	if uid == "stone_heart":
		heal_player(22.0)
	elif uid == "immortal_heart":
		heal_player(max_health * 0.40)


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
			var sacrifice: float = maxf(1.0, floorf(current_health * 0.22))
			current_health = maxf(1.0, current_health - sacrifice)
			shrine_damage_bonus += 0.28
			recalculate_stats()
			play_sfx("shrine_pact", 0.04)
			banner_requested.emit("PACTO DE SANGRE SELLADO", "+28% de Daño permanente por tu ofrenda")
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
	if not is_merchant_floor(current_room_depth):
		var ticked: bool = false
		if frost_floors_left > 0:
			frost_floors_left -= 1
			ticked = true
		if oil_floors_left > 0:
			oil_floors_left -= 1
			ticked = true
		if lantern_floors_left > 0:
			lantern_floors_left -= 1
			ticked = true
		if ticked:
			recalculate_stats()
			economy_changed.emit()
	else:
		shop_rerolls_used = 0
		guaranteed_epic_reroll = false
		shop_relic_discount = 0.0
	current_room_depth += 1
	room_changed.emit(current_room_depth)
	next_room_requested.emit()


func trigger_game_over() -> void:
	if is_game_over:
		return
	is_game_over = true
	is_choosing_upgrade = false
	is_choosing_shrine = false
	is_in_shop = false
	# Keep 50% of unspent trophies on death so recipes still feel tense yet achievable
	var kept_bag: Dictionary = {}
	for lid_var: Variant in loot_bag.keys():
		var lid: String = str(lid_var)
		var kept: int = int(loot_bag[lid]) / 2
		if kept > 0:
			kept_bag[lid] = kept
	loot_bag = kept_bag
	gold = int(gold * 0.7)
	save_campaign_progress()
	Engine.time_scale = 1.0
	get_tree().paused = true
	play_sfx("hurt", 0.0)
	game_over_triggered.emit()


func request_camera_shake(intensity: float, duration: float = 0.16) -> void:
	camera_shake_requested.emit(intensity, duration)


func request_camera_punch(dir: Vector3, intensity: float = 0.22) -> void:
	camera_punch_requested.emit(dir, intensity)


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
	"swing_greatsword": "swing_greatsword",
	"swing_spectral": "swing_spectral",
	"swing_crimson": "swing_crimson",
	"swing_storm": "swing_storm",
	"hit": "sword_hit_bone",
	"sword_hit_bone": "sword_hit_bone",
	"sword_hit_armor": "sword_hit_armor",
	"sword_hit_ghost": "sword_hit_ghost",
	"crit_hit": "sword_crit",
	"sword_crit": "sword_crit",
	"impact_sub": "impact_sub",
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
	"heart": "heal_chime",
	"coin_pickup": "coin_pickup",
	"loot_pickup": "loot_pickup",
	"flask_drink": "flask_drink",
	"barrel_break": "barrel_break",
	"urn_break": "urn_break",
	"shop_buy": "shop_buy",
	"forge_anvil": "forge_anvil",
	"storm_wave": "storm_wave",
	"gate_open": "door_unlock",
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
	"coin_pickup": -5.0,
	"loot_pickup": -5.5,
	"shop_buy": -4.5,
	"forge_anvil": -2.5,
	"flask_drink": -3.5,
	"barrel_break": -4.0,
	"urn_break": -4.0,
	"bow_draw": -8.0,
	"skeleton_rattle": -8.0,
	"enemy_spawn": -11.0,
	"enemy_hurt_bone": -7.0,
	"enemy_hurt_ghost": -9.0,
	"sword_swing_1": -8.5,
	"sword_swing_2": -8.0,
	"sword_swing_3": -5.5,
	"swing_greatsword": -4.5,
	"swing_spectral": -7.5,
	"swing_crimson": -6.5,
	"swing_storm": -6.0,
	"storm_wave": -4.5,
	"arrow_shoot": -7.5,
	"arrow_hit": -5.5,
	"sword_hit_bone": -2.5,
	"sword_hit_armor": -1.5,
	"sword_hit_ghost": -2.5,
	"sword_crit": 0.0,
	"impact_sub": -2.0,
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

const UI_BUS_KEYS: Array[String] = ["card_hover", "upgrade_pick", "shop_buy", "coin_pickup", "loot_pickup", "victory_fanfare", "room_clear"]
const HIT_BUS_KEYS: Array[String] = ["sword_hit_bone", "sword_hit_armor", "sword_hit_ghost", "sword_crit", "impact_sub", "player_hurt", "shield_block", "arrow_hit", "magic_impact", "heavy_slam"]


func _get_bus_for_sfx(key: String) -> StringName:
	var candidate: StringName = &"WorldSFX"
	if key in UI_BUS_KEYS:
		candidate = &"UI"
	elif key in HIT_BUS_KEYS:
		candidate = &"CombatHitSFX"
	if AudioServer.get_bus_index(candidate) != -1:
		return candidate
	return &"Master"


func play_sfx(sfx_name: String, pitch_variance: float = 0.08) -> void:
	play_sfx_pitched(sfx_name, 1.0, pitch_variance)


func play_sfx_pitched(sfx_name: String, base_pitch: float, pitch_variance: float = 0.06) -> void:
	var key: String = SFX_FILE_MAP.get(sfx_name, sfx_name) as String
	if not _sfx_library.has(key) or _sfx_players.is_empty():
		return
	var player: AudioStreamPlayer = _sfx_players[_sfx_pool_index]
	_sfx_pool_index = (_sfx_pool_index + 1) % _sfx_players.size()
	player.bus = _get_bus_for_sfx(key)
	player.stream = _pick_stream(key)
	player.pitch_scale = clampf(base_pitch + randf_range(-pitch_variance, pitch_variance), 0.55, 1.85)
	player.volume_db = SFX_VOLUME_DB.get(key, -6.5) as float
	player.play()


func play_weapon_swing(weapon_id: String, combo_step: int) -> void:
	var step: int = clampi(combo_step, 0, 2)
	match weapon_id:
		"ash_greatsword", "sword_bone_cleaver":
			play_sfx_pitched("swing_greatsword", 1.04 - float(step) * 0.06, 0.05)
		"spectral_saber", "sword_ember_katana":
			play_sfx_pitched("swing_spectral", 0.96 + float(step) * 0.09, 0.05)
		"crimson_vampire", "sword_plague_fang":
			play_sfx_pitched("swing_crimson", 0.96 + float(step) * 0.06, 0.06)
		"runic_storm", "sword_abyssal_edge", "sword_sovereign":
			play_sfx_pitched("swing_storm", 0.96 + float(step) * 0.07, 0.06)
		_:
			var k: String = "sword_swing_%d" % (step + 1)
			play_sfx_pitched(k, 0.98 + float(step) * 0.04, 0.06)
	if step == 2:
		play_sfx_pitched("impact_sub", 0.92, 0.04)


func _pick_stream(key: String) -> AudioStream:
	var variants: Array = _sfx_variants.get(key, []) as Array
	if variants.is_empty():
		return _sfx_library[key] as AudioStream
	return variants[randi() % variants.size()] as AudioStream


func play_sfx_at(sfx_name: String, world_pos: Vector3, pitch_variance: float = 0.08) -> void:
	# Positional sound: pans left/right relative to Player's camera-aligned AudioListener3D.
	var key: String = SFX_FILE_MAP.get(sfx_name, sfx_name) as String
	if not _sfx_library.has(key) or _sfx_players_3d.is_empty():
		return
	var p3: AudioStreamPlayer3D = _sfx_players_3d[_sfx_pool_index_3d]
	_sfx_pool_index_3d = (_sfx_pool_index_3d + 1) % _sfx_players_3d.size()
	p3.bus = _get_bus_for_sfx(key)
	p3.global_position = world_pos + Vector3(0.0, 1.0, 0.0)
	p3.stream = _pick_stream(key)
	p3.pitch_scale = 1.0 + randf_range(-pitch_variance, pitch_variance)
	p3.volume_db = SFX_VOLUME_DB.get(key, -6.5) as float
	p3.play()


func _init_audio_pool() -> void:
	for j: int in range(16):
		var p3: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p3.process_mode = Node.PROCESS_MODE_ALWAYS
		p3.unit_size = 9.5
		p3.max_distance = 28.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.panning_strength = 1.05
		add_child(p3)
		_sfx_players_3d.append(p3)

	for i: int in range(16):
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

	# Adaptive ambient streams (crypt wind, warm sanctuary campfire, boss dread)
	var amb_map: Dictionary = {
		"crypt": "crypt_ambient",
		"safe": "campfire_ambient",
		"boss": "boss_ambient",
	}
	for mode_key: String in amb_map.keys():
		var amb_s: AudioStream = _try_load_custom_audio(str(amb_map[mode_key]))
		if amb_s is AudioStreamWAV:
			var wav: AudioStreamWAV = amb_s as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
			_ambient_streams[mode_key] = wav
		elif amb_s != null:
			_ambient_streams[mode_key] = amb_s

	if not _ambient_streams.has("crypt"):
		_ambient_streams["crypt"] = _generate_crypt_ambient()

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_ambient_player.bus = &"Ambient" if AudioServer.get_bus_index(&"Ambient") != -1 else &"Master"
	_ambient_player.volume_db = -18.5
	_ambient_mode = "crypt"
	_ambient_player.stream = _ambient_streams["crypt"] as AudioStream
	add_child(_ambient_player)
	_ambient_player.play()


func set_ambient_mode(mode: String) -> void:
	if _ambient_player == null or _ambient_mode == mode:
		return
	var target_key: String = mode if _ambient_streams.has(mode) else "crypt"
	_ambient_mode = mode
	var target_db: float = -15.5 if target_key == "safe" else (-16.0 if target_key == "boss" else -18.5)
	if _ambient_tween != null and _ambient_tween.is_running():
		_ambient_tween.kill()
	_ambient_tween = create_tween()
	_ambient_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_ambient_tween.tween_property(_ambient_player, "volume_db", -38.0, 0.20)
	_ambient_tween.tween_callback(func() -> void:
		if is_instance_valid(_ambient_player) and _ambient_streams.has(target_key):
			_ambient_player.stream = _ambient_streams[target_key] as AudioStream
			_ambient_player.play()
	)
	_ambient_tween.tween_property(_ambient_player, "volume_db", target_db, 0.42)


func _set_ambient_ducked(ducked: bool) -> void:
	var amb_idx: int = AudioServer.get_bus_index(&"Ambient")
	if amb_idx != -1:
		AudioServer.set_bus_volume_db(amb_idx, -6.0 if ducked else 0.0)


const AUDIO_SEARCH_DIRS: Array[String] = [
	"res://assets/audio/sfx/combat",
	"res://assets/audio/sfx/enemies",
	"res://assets/audio/sfx/player",
	"res://assets/audio/sfx/world",
	"res://assets/audio/sfx/ui",
	"res://assets/audio/ambient",
	"res://assets/audio",
]


func _try_load_custom_audio(sname: String) -> AudioStream:
	for dir_path: String in AUDIO_SEARCH_DIRS:
		for ext: String in ["wav", "ogg", "mp3"]:
			var path: String = "%s/%s.%s" % [dir_path, sname, ext]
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
	_ensure_key_action("use_flask", [KEY_Q])
	_ensure_key_action("use_gadget", [KEY_F])
	_ensure_mouse_action("use_gadget", MOUSE_BUTTON_RIGHT)
	_ensure_key_action("camera_view_next", [KEY_V])
	_ensure_key_action("camera_rotate_left", [KEY_Z])
	_ensure_key_action("camera_rotate_right", [KEY_X])
	_ensure_key_action("control_mode_next", [KEY_M])
	_ensure_key_action("pause_menu", [KEY_ESCAPE])
	_ensure_mouse_action("camera_zoom_in", MOUSE_BUTTON_WHEEL_UP)
	_ensure_mouse_action("camera_zoom_out", MOUSE_BUTTON_WHEEL_DOWN)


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
