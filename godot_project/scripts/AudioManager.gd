extends Node

# Gestor central de Audio — CAOS COLOMBIA v0.1
# - Intro: 1 pista épica de batalla (Warzone/película)
# - Lobby: Playlist continua de 8 pistas urbanas / Warzone con silencio y salto
# - Partida: 1 intro musical breve que se atenúa suavemente hasta dejar 100% sonido ambiente real (ciudad, bosque, agua)
# - Micrófono real con medidor de nivel

signal track_changed(track_name: String, index: int, total: int)
signal mic_state_changed(enabled: bool)

var music_player: AudioStreamPlayer
var ambient_player: AudioStreamPlayer
var mic_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var music_muted: bool = false
var current_track_index: int = -1
var current_context: String = "lobby"
var current_ambient_zone: String = ""
var fade_tween: Tween

var mic_enabled: bool = false
var mic_level: float = 0.0
var record_capture: AudioEffectCapture

const INTRO_TRACK = "res://assets/audio/music/auth_intro_theme.mp3"

var lobby_tracks: Array[Dictionary] = [
	{"name": "Warzone Operación Bogotá", "path": "res://assets/audio/music/wz_lobby_1.mp3"},
	{"name": "Zona de Conflicto", "path": "res://assets/audio/music/wz_lobby_2.mp3"},
	{"name": "Asalto Táctico", "path": "res://assets/audio/music/wz_lobby_3.mp3"},
	{"name": "Horizonte de Batalla", "path": "res://assets/audio/music/wz_lobby_4.mp3"},
	{"name": "Protocolo Oscuro", "path": "res://assets/audio/music/wz_lobby_5.mp3"},
	{"name": "Warzone Oscuro 2600", "path": "res://assets/audio/music/lobby_warzone_dark.mp3"},
	{"name": "Operaciones Tácticas", "path": "res://assets/audio/music/lobby_tactical_ops.mp3"},
	{"name": "Batalla Épica Instrumental", "path": "res://assets/audio/music/lobby_epic_battle.mp3"}
]

var ambient_paths: Dictionary = {
	"city": "res://assets/audio/sfx/amb_city.mp3",
	"forest": "res://assets/audio/sfx/amb_forest.mp3",
	"water": "res://assets/audio/sfx/amb_water.mp3"
}

var sfx_cache: Dictionary = {}

func _ready() -> void:
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	music_player.volume_db = -4.0
	add_child(music_player)
	music_player.finished.connect(_on_music_finished)

	ambient_player = AudioStreamPlayer.new()
	ambient_player.bus = "SFX"
	ambient_player.volume_db = -10.0
	add_child(ambient_player)

	for i in range(14):
		var p = AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		sfx_players.append(p)

	_preload_sfx("enter_chaos", "res://assets/audio/sfx/enter_chaos_boom.wav")
	_preload_sfx("rifle", "res://assets/audio/sfx/rifle_single.wav")
	_preload_sfx("explosion", "res://assets/audio/sfx/explosion_big.mp3")
	_preload_sfx("boss_roar", "res://assets/audio/sfx/boss_roar.wav")
	_preload_sfx("splash", "res://assets/audio/sfx/water_splash.mp3")
	# En móviles (Android/iOS) NO iniciar el micrófono al arrancar (evita bloqueo/ANR antes de pedir permisos)
	if not (OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")):
		_setup_microphone()
	apply_volumes()

func _setup_microphone() -> void:
	var rec_idx = AudioServer.get_bus_index("Record")
	if rec_idx >= 0 and AudioServer.get_bus_effect_count(rec_idx) > 0:
		var eff = AudioServer.get_bus_effect(rec_idx, 0)
		if eff is AudioEffectCapture: record_capture = eff
	mic_player = AudioStreamPlayer.new()
	mic_player.stream = AudioStreamMicrophone.new()
	mic_player.bus = "Record"
	add_child(mic_player)

func _process(_delta: float) -> void:
	if mic_enabled and record_capture:
		var frames = record_capture.get_frames_available()
		if frames > 0:
			var buf = record_capture.get_buffer(min(frames, 512))
			var peak = 0.0
			for s in buf: peak = max(peak, abs(s.x), abs(s.y))
			mic_level = lerpf(mic_level, clampf(peak * 5.0, 0.0, 1.0), 0.35)
		else:
			mic_level = lerpf(mic_level, 0.0, 0.15)
	else:
		mic_level = lerpf(mic_level, 0.0, 0.25)

func toggle_mic() -> bool:
	mic_enabled = not mic_enabled
	if OS.has_feature("web"):
		var js = "window.CaosVoice && window.CaosVoice.connect('%s','%s',%s);" % [
			GameState.room_code, GameState.player_id, "false" if mic_enabled else "true"
		]
		JavaScriptBridge.eval(js)
	else:
		if mic_enabled and mic_player == null:
			if OS.has_feature("android"):
				OS.request_permissions()
			_setup_microphone()
		if mic_player:
			if mic_enabled:
				if not mic_player.playing: mic_player.play()
			else:
				if mic_player.playing: mic_player.stop()
	mic_state_changed.emit(mic_enabled)
	return mic_enabled

func _preload_sfx(key: String, path: String) -> void:
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is AudioStreamWAV: res.loop_mode = AudioStreamWAV.LOOP_DISABLED
		elif res is AudioStreamMP3: res.loop = false
		sfx_cache[key] = res

func _on_music_finished() -> void:
	if music_muted: return
	if current_context == "lobby":
		next_lobby_track()
	elif current_context == "intro":
		music_player.play()

func play_intro_music() -> void:
	_cancel_fade()
	current_context = "intro"
	music_player.volume_db = -3.0
	_play_stream(INTRO_TRACK, true)

func play_lobby_music(index: int = -1) -> String:
	_cancel_fade()
	stop_ambient()
	current_context = "lobby"
	music_player.volume_db = -4.0
	if index >= 0:
		current_track_index = index % lobby_tracks.size()
	else:
		# Cada vez que regresas al Lobby, rota automáticamente a la siguiente canción de las 8!
		current_track_index = (current_track_index + 1) % lobby_tracks.size()
	var track = lobby_tracks[current_track_index]
	_play_stream(track["path"], false)
	track_changed.emit(track["name"], current_track_index + 1, lobby_tracks.size())
	return track["name"]

func next_lobby_track() -> String:
	current_track_index = (current_track_index + 1) % lobby_tracks.size()
	return play_lobby_music(current_track_index)

func start_match_intro_then_ambient() -> void:
	# En partida: arranca 1 tema épico breve y se desvanece suavemente hasta dejar solo el sonido ambiente del mapa!
	_cancel_fade()
	current_context = "battle_intro"
	music_player.volume_db = -4.0
	_play_stream(INTRO_TRACK, false)
	set_ambient_zone("city")

	fade_tween = create_tween()
	fade_tween.tween_interval(8.0)
	fade_tween.tween_property(music_player, "volume_db", -42.0, 6.0)
	fade_tween.tween_callback(func():
		if current_context == "battle_intro":
			music_player.stop()
			current_context = "battle_ambient"
	)

func set_ambient_zone(zone_key: String) -> void:
	if current_ambient_zone == zone_key and ambient_player.playing:
		return
	current_ambient_zone = zone_key
	var path = str(ambient_paths.get(zone_key, ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var st = load(path)
		if st is AudioStreamMP3: st.loop = true
		ambient_player.stream = st
		ambient_player.volume_db = -9.0 if zone_key == "water" else (-11.0 if zone_key == "forest" else -13.0)
		ambient_player.play()

func stop_ambient() -> void:
	current_ambient_zone = ""
	if ambient_player and ambient_player.playing:
		ambient_player.stop()

func _cancel_fade() -> void:
	if fade_tween and fade_tween.is_valid():
		fade_tween.kill()

func _play_stream(path: String, loop_flag: bool) -> void:
	if ResourceLoader.exists(path):
		var st = load(path)
		if st is AudioStreamMP3: st.loop = loop_flag
		elif st is AudioStreamOggVorbis: st.loop = loop_flag
		music_player.stream = st
		if not music_muted:
			music_player.play()

func toggle_mute() -> bool:
	music_muted = not music_muted
	var bus_idx = AudioServer.get_bus_index("Music")
	if bus_idx >= 0: AudioServer.set_bus_mute(bus_idx, music_muted)
	music_player.stream_paused = music_muted
	return music_muted

func apply_volumes() -> void:
	_set_bus_linear("Music", GameState.music_volume)
	_set_bus_linear("SFX", GameState.sfx_volume)
	_set_bus_linear("Voice", GameState.voice_volume)

func _set_bus_linear(bus_name: String, linear_val: float) -> void:
	var idx = AudioServer.get_bus_index(bus_name)
	if idx < 0: return
	var c = clampf(linear_val, 0.0, 1.0)
	if c <= 0.01:
		AudioServer.set_bus_mute(idx, true)
	else:
		if bus_name != "Music" or not music_muted: AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(c))

func play_sfx(key: String, pitch_min: float = 0.94, pitch_max: float = 1.06, volume_db: float = 0.0, underwater: bool = false) -> void:
	if not sfx_cache.has(key): return
	for p in sfx_players:
		if not p.playing:
			p.stream = sfx_cache[key]; p.pitch_scale = randf_range(pitch_min, pitch_max)
			p.volume_db = volume_db; p.bus = "Underwater" if underwater else "SFX"
			p.play(); return
	var fb = sfx_players[0]
	fb.stream = sfx_cache[key]; fb.pitch_scale = randf_range(pitch_min, pitch_max)
	fb.volume_db = volume_db; fb.bus = "Underwater" if underwater else "SFX"
	fb.play()

func play_sfx_distance(listener_pos: Vector3, source_pos: Vector3, key: String, base_db: float = -4.0, max_dist: float = 52.0) -> void:
	# Atenuación real por distancia: lejos se escucha suave a lo lejos, cerca suena contundente (sin paneo extremo a 1 oído)
	var d = listener_pos.distance_to(source_pos)
	if d > max_dist:
		return
	var ratio = clampf(d / max_dist, 0.0, 1.0)
	var atten_db = lerpf(base_db, -26.0, ratio * ratio)
	play_sfx(key, 0.92, 1.08, atten_db, false)

func play_sfx_3d(_parent: Node3D, _pos: Vector3, key: String, volume_db: float = -9.0, _max_dist: float = 65.0) -> void:
	play_sfx(key, 0.90, 1.12, volume_db, false)

func stop_all_sfx() -> void:
	for p in sfx_players:
		if p and p.playing: p.stop()

func set_underwater_music(active: bool) -> void:
	ambient_player.bus = "Underwater" if active else "SFX"
