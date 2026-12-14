extends Node

# Estado global persistente de CAOS COLOMBIA v0.1
# 16 Trajes Modulares 3D reales (mezcla libre de Cabeza, Torso, Piernas, Botas con desbloqueos por nivel),
# 3 Armas calibradas en Blender, Perfil CoD Mobile, Logros, Misiones y Controles Táctiles de Celular.
signal settings_changed()
signal customization_changed()

const SAVE_PATH = "user://caos_colombia_v01.json"
const HUMANS_BASE = "res://assets/humans_3d/"
const Q_BASE = "res://assets/quaternius/"
const GAME_VERSION = "CAOS COLOMBIA v0.1"

var player_name: String = "Jordan"
var player_id: String = "#BOG-0001"
var account_key: String = ""
var is_logged_in: bool = false
var secret_question: String = ""
var secret_answer_hash: String = ""
var secret_hint: String = ""
var backup_code_hash: String = ""
var local_password_hash: String = ""
var player_level: int = 1
var player_xp: int = 0
var total_tokens_earned: int = 45
var room_code: String = ""

var stats: Dictionary = {
	"matches": 0, "wins": 0, "kills": 0, "deaths": 0,
	"best_streak": 0, "bosses_defeated": 0, "mvps": 0, "crates_broken": 0
}
var match_history: Array[String] = []

# Ajustes (PC y Celular)
var graphics_quality: int = 2
var shadows_enabled: bool = true
var touch_controls_enabled: bool = false
var music_volume: float = 0.72
var sfx_volume: float = 0.82
var voice_volume: float = 0.90

# Configuración de partida (Tiempo y Meta de Bajas son independientes y libres!)
var match_mode: String = "ENTRENAMIENTO" # "ENTRENAMIENTO" | "TODOS CONTRA TODOS" | "EN EQUIPOS"
var team_name: String = "ESCUADRÓN BOGOTÁ"
var match_kill_limit: int = 15           # 15 | 25 | 40 | 0 (Sin límite)
var match_time_limit: int = 8            # 5 | 8 | 10 | 0 (Sin límite)
var boss_nickname: String = "COLOSO MECÁNICO 2600"

# 16 Estilos Modulares reales de Quaternius (cada uno aporta Cabeza, Torso, Piernas y Botas intercambiables!)
var outfit_catalog: Array[Dictionary] = [
	{"id": "swat", "name": "SWAT Bogotá", "glb": HUMANS_BASE + "male_swat.glb", "unlock_level": 1},
	{"id": "hoodie", "name": "Urbano 2600", "glb": HUMANS_BASE + "male_hoodie.glb", "unlock_level": 1},
	{"id": "soldier_f", "name": "Soldado Élite", "glb": HUMANS_BASE + "female_soldier.glb", "unlock_level": 1},
	{"id": "casual_f", "name": "Urbana Casual", "glb": HUMANS_BASE + "female_casual.glb", "unlock_level": 1},
	{"id": "punk_m", "name": "Punk Rebelde", "glb": HUMANS_BASE + "male_punk.glb", "unlock_level": 2},
	{"id": "punk_f", "name": "Valkiria Punk", "glb": HUMANS_BASE + "female_punk.glb", "unlock_level": 2},
	{"id": "adventurer", "name": "Cazador Andino", "glb": HUMANS_BASE + "male_adventurer.glb", "unlock_level": 3},
	{"id": "worker", "name": "Ingeniero Bogotá", "glb": HUMANS_BASE + "male_worker.glb", "unlock_level": 3},
	{"id": "suit", "name": "Agente Ejecutivo", "glb": HUMANS_BASE + "male_suit.glb", "unlock_level": 4},
	{"id": "formal_f", "name": "Agente Formal", "glb": HUMANS_BASE + "female_formal.glb", "unlock_level": 4},
	{"id": "farmer", "name": "Campesino Andino", "glb": HUMANS_BASE + "male_farmer.glb", "unlock_level": 5},
	{"id": "medieval_f", "name": "Guerrera Medieval", "glb": HUMANS_BASE + "female_medieval.glb", "unlock_level": 6},
	{"id": "scifi_f", "name": "Agente Neón", "glb": HUMANS_BASE + "female_scifi.glb", "unlock_level": 7},
	{"id": "witch_f", "name": "Hechicera", "glb": HUMANS_BASE + "female_witch.glb", "unlock_level": 8},
	{"id": "king", "name": "Rey del Caos", "glb": HUMANS_BASE + "male_king.glb", "unlock_level": 9},
	{"id": "cyber", "name": "Comando Cyber", "glb": HUMANS_BASE + "male_cyber.glb", "unlock_level": 10}
]

# 3 Armas progresivas calibradas en Blender 5.3 (empuñadura exacta en mano)
var weapons: Array[Dictionary] = [
	{"id": "m4", "name": "Rifle Táctico M4", "unlock_level": 1, "cost": 0, "dmg": 26.0, "fire_rate": 0.14, "explosive": false, "glb": Q_BASE + "gun_m4_grip.glb", "desc": "Equilibrado, preciso y versátil en ciudad y bosque."},
	{"id": "plasma", "name": "Subfusil Plasma 2600", "unlock_level": 3, "cost": 60, "dmg": 38.0, "fire_rate": 0.11, "explosive": false, "glb": Q_BASE + "gun_plasma_grip.glb", "desc": "Ráfagas energéticas de alta cadencia."},
	{"id": "bazuca", "name": "Bazuca Bogotá", "unlock_level": 5, "cost": 110, "dmg": 84.0, "fire_rate": 0.55, "explosive": true, "glb": Q_BASE + "gun_bazuca_grip.glb", "desc": "Cohetes explosivos con humo y onda expansiva."}
]
var unlocked_weapons: Array[String] = ["m4"]
var selected_weapon_index: int = 0

# Personalización modular real (1 solo esqueleto base + prendas 3D reales + colores RGB independientes)
var customization: Dictionary = {
	"head_idx": 0,
	"body_idx": 0,
	"legs_idx": 0,
	"feet_idx": 0,
	"back_accessory": "Mochila Táctica", # "Ninguno" | "Mochila Táctica"
	"head_accessory": "Ninguno",         # "Ninguno" | "Corona Real"
	"torso_color": Color("#2563eb"),
	"legs_color": Color("#1e293b"),
	"hair_color": Color("#facc15"),
	"weapon_color": Color("#334155"),
	"aura_color": Color("#facc15")
}

# Mejoras comprables en la TIENDA del Lobby
var upgrades: Dictionary = {
	"damage_lvl": 1,
	"shield_lvl": 1,
	"speed_lvl": 1,
	"supremo_mode": false
}

var missions: Array[Dictionary] = [
	{"id": "kills5", "desc": "Elimina 5 objetivos en una partida", "reward": 15, "done": false},
	{"id": "crate2", "desc": "Rompe 2 Cajas Secretas", "reward": 10, "done": false},
	{"id": "boss1", "desc": "Derrota al Jefe Sorpresa", "reward": 20, "done": false}
]

var chat_history: Array[String] = [
	"[Sistema] Bienvenido a CAOS COLOMBIA v0.1"
]

func _ready() -> void:
	randomize()
	var is_mob = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web_ios") or OS.has_feature("web_android") or DisplayServer.is_touchscreen_available()
	touch_controls_enabled = is_mob
	if is_mob:
		graphics_quality = 0
		shadows_enabled = false
	load_progress()
	if is_mob:
		touch_controls_enabled = true # Siempre activar joystick táctil en celular (Android/iOS/Safari)!
	if room_code.is_empty():
		room_code = "BOG-%04d" % randi_range(1000, 9999)

func get_rank_title() -> String:
	if player_level >= 15: return "LEYENDA DE BOGOTÁ"
	if player_level >= 10: return "COMANDO ÉLITE"
	if player_level >= 6: return "COMANDO URBANO"
	if player_level >= 3: return "PATRULLERO"
	return "RECLUTA"

func get_xp_for_next_level() -> int:
	return 100 + (player_level - 1) * 60

func is_outfit_unlocked(idx: int) -> bool:
	return player_level >= int(outfit_catalog[idx % outfit_catalog.size()]["unlock_level"])

func get_outfit(idx: int) -> Dictionary:
	return outfit_catalog[idx % outfit_catalog.size()]

func get_selected_weapon() -> Dictionary:
	return weapons[selected_weapon_index % weapons.size()]

func is_weapon_unlocked(idx: int) -> bool:
	var w = weapons[idx]
	return (w["id"] in unlocked_weapons) or (player_level >= int(w["unlock_level"]))

func unlock_weapon(idx: int) -> Dictionary:
	if is_weapon_unlocked(idx):
		selected_weapon_index = idx
		save_progress()
		return {"ok": true, "msg": "Arma equipada"}
	var cost = int(weapons[idx]["cost"])
	if total_tokens_earned < cost:
		return {"ok": false, "msg": "Desbloquéala en Nivel %d o con FICHAS %d Fichas" % [int(weapons[idx]["unlock_level"]), cost]}
	total_tokens_earned -= cost
	unlocked_weapons.append(weapons[idx]["id"])
	selected_weapon_index = idx
	save_progress()
	return {"ok": true, "msg": "¡%s desbloqueada!" % weapons[idx]["name"]}

func add_xp_and_tokens(xp_gain: int, token_gain: int) -> bool:
	player_xp += xp_gain
	total_tokens_earned += token_gain
	var leveled = false
	while player_xp >= get_xp_for_next_level():
		player_xp -= get_xp_for_next_level()
		player_level += 1
		leveled = true
		for w in weapons:
			if player_level >= int(w["unlock_level"]) and not (w["id"] in unlocked_weapons):
				unlocked_weapons.append(w["id"])
	save_progress()
	return leveled

func get_upgrade_cost(key: String) -> int:
	match key:
		"damage_lvl": return 0 if int(upgrades["damage_lvl"]) >= 5 else 25 * int(upgrades["damage_lvl"])
		"shield_lvl": return 0 if int(upgrades["shield_lvl"]) >= 5 else 25 * int(upgrades["shield_lvl"])
		"speed_lvl": return 0 if int(upgrades["speed_lvl"]) >= 5 else 20 * int(upgrades["speed_lvl"])
		"supremo_mode": return 0 if bool(upgrades["supremo_mode"]) else 85
	return 0

func buy_upgrade(key: String) -> Dictionary:
	var cost = get_upgrade_cost(key)
	if cost <= 0: return {"ok": false, "msg": "Ya está al máximo"}
	if total_tokens_earned < cost: return {"ok": false, "msg": "Necesitas FICHAS %d Fichas" % cost}
	total_tokens_earned -= cost
	if key == "supremo_mode":
		upgrades["supremo_mode"] = true
		save_progress()
		return {"ok": true, "msg": "¡AURA SUPREMA DESBLOQUEADA!"}
	upgrades[key] = int(upgrades[key]) + 1
	save_progress()
	return {"ok": true, "msg": "¡Mejorado a Nivel %d!" % int(upgrades[key])}

func get_medals() -> Array[String]:
	var out: Array[String] = []
	if int(stats["wins"]) >= 1: out.append(" Primera Victoria en Bogotá")
	if int(stats["kills"]) >= 10: out.append(" Tirador Experto (10+ bajas)")
	if int(stats["best_streak"]) >= 3: out.append(" Intocable (Racha 3+)")
	if int(stats["bosses_defeated"]) >= 1: out.append(" Cazador de Colosos")
	if int(stats["crates_broken"]) >= 2: out.append(" Buscador de Cajas Secretas")
	if out.is_empty(): out.append(" Completa partidas para desbloquear Medallas")
	return out

func get_whatsapp_invite_url() -> String:
	var link = "https://caos-colombia.web.app/?sala=%s" % room_code
	var msg = "¡Parce! Únete a mi sala de CAOS COLOMBIA (%s) con %s (%s).\n\nLink directo: %s\nCódigo de sala: %s" % [
		match_mode, player_name, player_id, link, room_code
	]
	return "https://wa.me/?text=" + msg.uri_encode()

func set_logged_account(uname: String, ukey: String, pid: String, sq: String, sah: String, sh: String, bch: String, pwh: String) -> void:
	player_name = uname
	account_key = ukey
	player_id = pid
	secret_question = sq
	secret_answer_hash = sah
	secret_hint = sh
	backup_code_hash = bch
	local_password_hash = pwh
	is_logged_in = true
	save_progress()

func logout() -> void:
	is_logged_in = false
	save_progress()

func save_profile() -> void:
	save_progress()

func apply_graphics_to_viewport(vp: Viewport) -> void:
	if not vp: return
	match graphics_quality:
		0: vp.msaa_3d = Viewport.MSAA_DISABLED; vp.scaling_3d_scale = 0.75
		1: vp.msaa_3d = Viewport.MSAA_2X; vp.scaling_3d_scale = 0.90
		2: vp.msaa_3d = Viewport.MSAA_4X; vp.scaling_3d_scale = 1.0
	settings_changed.emit()
	save_progress()

func save_progress() -> void:
	var data = {
		"player_name": player_name, "player_id": player_id, "account_key": account_key,
		"is_logged_in": is_logged_in, "secret_question": secret_question,
		"secret_answer_hash": secret_answer_hash, "secret_hint": secret_hint,
		"backup_code_hash": backup_code_hash, "local_password_hash": local_password_hash,
		"player_level": player_level, "player_xp": player_xp,
		"total_tokens_earned": total_tokens_earned, "stats": stats,
		"selected_weapon_index": selected_weapon_index, "unlocked_weapons": unlocked_weapons,
		"upgrades": upgrades, "team_name": team_name, "match_history": match_history,
		"touch_controls": touch_controls_enabled,
		"custom": {
			"head_idx": customization["head_idx"], "body_idx": customization["body_idx"],
			"legs_idx": customization["legs_idx"], "feet_idx": customization["feet_idx"],
			"back_accessory": customization["back_accessory"], "head_accessory": customization["head_accessory"],
			"torso_color": customization["torso_color"].to_html(), "legs_color": customization["legs_color"].to_html(),
			"hair_color": customization["hair_color"].to_html(), "weapon_color": customization["weapon_color"].to_html(),
			"aura_color": customization["aura_color"].to_html()
		}
	}
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(data)); f.close()

func load_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH): return
	var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f: return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY: return
	player_name = str(parsed.get("player_name", player_name))
	player_id = str(parsed.get("player_id", player_id))
	account_key = str(parsed.get("account_key", account_key))
	is_logged_in = bool(parsed.get("is_logged_in", false))
	secret_question = str(parsed.get("secret_question", ""))
	secret_answer_hash = str(parsed.get("secret_answer_hash", ""))
	secret_hint = str(parsed.get("secret_hint", ""))
	backup_code_hash = str(parsed.get("backup_code_hash", ""))
	local_password_hash = str(parsed.get("local_password_hash", ""))
	player_level = int(parsed.get("player_level", player_level))
	player_xp = int(parsed.get("player_xp", player_xp))
	total_tokens_earned = int(parsed.get("total_tokens_earned", total_tokens_earned))
	selected_weapon_index = int(parsed.get("selected_weapon_index", 0))
	team_name = str(parsed.get("team_name", team_name))
	if parsed.has("touch_controls"): touch_controls_enabled = bool(parsed["touch_controls"])
	if parsed.has("stats"):
		for k in stats.keys():
			if parsed["stats"].has(k): stats[k] = int(parsed["stats"][k])
	if parsed.has("upgrades"):
		for k in upgrades.keys():
			if parsed["upgrades"].has(k): upgrades[k] = parsed["upgrades"][k]
	if parsed.has("unlocked_weapons"):
		unlocked_weapons.clear()
		for w in parsed["unlocked_weapons"]: unlocked_weapons.append(str(w))
	if parsed.has("match_history"):
		match_history.clear()
		for mh in parsed["match_history"]: match_history.append(str(mh))
	if parsed.has("custom"):
		var c = parsed["custom"]
		for ik in ["head_idx", "body_idx", "legs_idx", "feet_idx"]:
			if c.has(ik): customization[ik] = int(c[ik])
		customization["back_accessory"] = str(c.get("back_accessory", "Mochila Táctica"))
		customization["head_accessory"] = str(c.get("head_accessory", "Ninguno"))
		for ck in ["torso_color", "legs_color", "hair_color", "weapon_color", "aura_color"]:
			if c.has(ck): customization[ck] = Color.html(str(c[ck]))
