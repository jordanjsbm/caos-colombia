extends Node3D

# LOBBY PROFESIONAL ESTILO COD MOBILE / WARZONE — CAOS COLOMBIA v0.1
# - Un solo menú abierto a la vez con fondo difuminado y botón '< ATRÁS'
# - Solo el nombre limpio pegado a la cabeza del personaje con movimiento suave
# - ARMAS (Armero), COMBATIENTE (16 trajes modulares con [BLOQ] y RGB + prueba de Aura Dragon Ball),
#   TIENDA (título grande MEJORAS + íconos brillantes), PERFIL DE COMBATIENTE estilo CoD Mobile.

var cam: Camera3D
var sun: DirectionalLight3D
var hero_main: HumanHero3D
var hero_name_3d: Label3D
var hero_rot_y: float = 0.22
var dragging_hero: bool = false

var current_screen: String = "JUGAR" # JUGAR | ARMAS | COMBATIENTE | TIENDA | PERFIL | AJUSTES
var cam_target_pos: Vector3 = Vector3(0.0, 1.95, 5.1)
var cam_target_look: Vector3 = Vector3(0.0, 1.12, 0.0)
var cam_look_current: Vector3 = Vector3(0.0, 1.12, 0.0)

var glass_mat: ShaderMaterial
var blur_backdrop: ColorRect
var ui_play_group: Control
var ui_weapons_panel: Control
var ui_fighter_panel: Control
var ui_store_panel: Control
var ui_profile_screen: Control
var ui_settings_screen: Control
var modal_invite: Control
var modal_team: Control
var chat_drawer: Control
var chat_log_lbl: RichTextLabel
var chat_input: LineEdit
var toast_music: PanelContainer
var toast_music_lbl: Label
var lock_toast: PanelContainer
var lock_toast_lbl: Label
var btn_mic: Button
var mic_meter: ProgressBar
var profile_btn: Button
var tab_btns: Dictionary = {}
var mode_toggle_btn: Button
var mode_dropdown_modal: Control
var kills_goal_btn: Button
var time_goal_btn: Button
var fighter_part_key: String = "head_idx"
var fighter_grid_box: GridContainer
var preview_custom: Dictionary = {}
var team_lbl: Label
var emoji_target_btn: Button
var emoji_to_squad: bool = false

var profile_content_box: VBoxContainer
var profile_subtab: String = "BÁSICO"
var armory_subtab: String = "ARMAMENTO"
var armory_content_box: VBoxContainer

var t: float = 0.0
var toast_timer: float = 0.0
var lock_timer: float = 0.0

func _ready() -> void:
	AudioManager.stop_all_sfx()
	AudioManager.stop_ambient()
	AudioManager.set_underwater_music(false)
	_load_glass_shader()
	_build_3d_stage()
	_build_ui()

	AudioManager.track_changed.connect(_on_track_changed)
	AudioManager.mic_state_changed.connect(_on_mic_changed)
	GameState.settings_changed.connect(_refresh_profile_ui)
	AudioManager.play_lobby_music()
	_refresh_profile_ui()

	var args = OS.get_cmdline_user_args() + OS.get_cmdline_args()
	if "--audit-lobby" in args:
		await get_tree().create_timer(1.1).timeout
		_save_audit("audit_lobby.png")
		get_tree().quit()
	elif "--audit-combatiente" in args:
		_open_screen("COMBATIENTE")
		hero_main.set_aura_active(true, Color("#facc15"), 1.5)
		await get_tree().create_timer(1.1).timeout
		_save_audit("audit_combatiente.png")
		get_tree().quit()
	elif "--audit-profile" in args:
		_open_screen("PERFIL")
		await get_tree().create_timer(1.0).timeout
		_save_audit("audit_profile.png")
		get_tree().quit()

func _save_audit(filename: String) -> void:
	var img = get_viewport().get_texture().get_image()
	if img: img.save_png("res://" + filename)

func _load_glass_shader() -> void:
	if ResourceLoader.exists("res://shaders/glass_ui.gdshader"):
		glass_mat = ShaderMaterial.new()
		glass_mat.shader = load("res://shaders/glass_ui.gdshader")

func _build_3d_stage() -> void:
	var env_node = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#101b30")
	sky_mat.sky_horizon_color = Color("#d97736")
	sky_mat.ground_bottom_color = Color("#0a0f18")
	sky_mat.ground_horizon_color = Color("#202230")
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.94
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.20
	env_node.environment = env
	add_child(env_node)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, 36, 0)
	sun.light_color = Color("#ffe0bd")
	sun.light_energy = 1.65
	sun.shadow_enabled = GameState.shadows_enabled
	add_child(sun)

	var rim = OmniLight3D.new()
	rim.position = Vector3(-3.0, 3.0, -2.5)
	rim.light_color = Color("#38bdf8"); rim.light_energy = 2.4; rim.omni_range = 12.0
	add_child(rim)

	if ResourceLoader.exists("res://assets/bg/bogota_bg.jpg"):
		var bg_spr = Sprite3D.new()
		bg_spr.texture = load("res://assets/bg/bogota_bg.jpg")
		bg_spr.position = Vector3(0, 4.2, -11.5)
		bg_spr.pixel_size = 0.022
		bg_spr.modulate = Color(0.86, 0.87, 0.94, 1.0)
		add_child(bg_spr)

	var floor_mesh = MeshInstance3D.new()
	var pl = PlaneMesh.new(); pl.size = Vector2(36, 26)
	floor_mesh.mesh = pl
	var fmat = StandardMaterial3D.new(); fmat.albedo_color = Color("#0f1520"); fmat.metallic = 0.52; fmat.roughness = 0.30
	floor_mesh.material_override = fmat
	add_child(floor_mesh)

	var pods = [Vector3(0.0, 0.02, 0.2), Vector3(-2.3, 0.02, -0.7), Vector3(2.3, 0.02, -0.7), Vector3(4.1, 0.02, -1.5)]
	for i in range(pods.size()):
		var pod = MeshInstance3D.new()
		var cm = CylinderMesh.new()
		cm.top_radius = 0.92 if i == 0 else 0.76; cm.bottom_radius = 1.0 if i == 0 else 0.82; cm.height = 0.08
		pod.mesh = cm; pod.position = pods[i]
		var pm = StandardMaterial3D.new(); pm.albedo_color = Color("#1a2232"); pm.metallic = 0.75; pm.roughness = 0.25
		pod.material_override = pm; add_child(pod)

		var ring = MeshInstance3D.new()
		var tm = TorusMesh.new(); tm.inner_radius = 0.85 if i == 0 else 0.70; tm.outer_radius = 0.92 if i == 0 else 0.76
		ring.mesh = tm; ring.position = pods[i] + Vector3(0, 0.05, 0)
		var rm = StandardMaterial3D.new()
		var col = Color("#38bdf8") if i == 0 else Color(0.45, 0.55, 0.72, 0.45)
		rm.albedo_color = col; rm.emission_enabled = true; rm.emission = col; rm.emission_energy_multiplier = 1.8 if i == 0 else 0.7
		ring.material_override = rm; add_child(ring)

	hero_main = HumanHero3D.new()
	hero_main.position = Vector3(0.0, 0.06, 0.2)
	hero_main.rotation.y = hero_rot_y
	add_child(hero_main)
	_reload_main_hero()

	# Solo el nombre limpio, más pequeño y pegado a la cabeza con animación suave
	hero_name_3d = Label3D.new()
	hero_name_3d.font_size = 24
	hero_name_3d.outline_size = 6
	hero_name_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hero_name_3d.position = Vector3(0.0, 2.04, 0.2)
	add_child(hero_name_3d)

	cam = Camera3D.new()
	cam.fov = 42.0
	cam.position = cam_target_pos
	add_child(cam)
	cam.look_at(cam_target_look)

func _reload_main_hero() -> void:
	var w = GameState.get_selected_weapon()
	hero_main.apply_modular_loadout(GameState.customization, w["glb"])

func _refresh_profile_ui() -> void:
	if sun: sun.shadow_enabled = GameState.shadows_enabled
	if hero_name_3d: hero_name_3d.text = GameState.player_name
	if profile_btn:
		profile_btn.text = " %s · NVL %d · FICHAS %d" % [GameState.player_name, GameState.player_level, GameState.total_tokens_earned]
	if emoji_target_btn:
		emoji_target_btn.text = "Para: Escuadrón" if emoji_to_squad else ("Para: " + GameState.player_name)

func _show_lock_msg(txt: String) -> void:
	if lock_toast and lock_toast_lbl:
		lock_toast_lbl.text = "[BLOQ] " + txt
		lock_toast.visible = true
		lock_timer = 3.2

func _build_ui() -> void:
	var canvas = CanvasLayer.new()
	add_child(canvas)

	# Fondo difuminado sutil cuando se abre Ajustes / Perfil
	blur_backdrop = ColorRect.new()
	blur_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	blur_backdrop.color = Color(0.03, 0.05, 0.09, 0.68)
	blur_backdrop.visible = false
	canvas.add_child(blur_backdrop)

	# === BARRA SUPERIOR ESTILO WARZONE ===
	var top_bar = _make_wz_panel(Color(0.04, 0.06, 0.10, 0.80), 0)
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 56
	canvas.add_child(top_bar)
	var th = HBoxContainer.new()
	th.add_theme_constant_override("separation", 8)
	top_bar.add_child(th)

	var btn_intro = _make_wz_btn("< INICIO", Vector2(80, 34), Color(1, 1, 1, 0.07))
	btn_intro.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/Intro.tscn"))
	th.add_child(btn_intro)

	var btn_gear = _make_wz_btn("AJUSTES", Vector2(36, 34), Color(1, 1, 1, 0.07))
	btn_gear.pressed.connect(func(): _open_screen("AJUSTES" if current_screen != "AJUSTES" else "JUGAR"))
	th.add_child(btn_gear)

	profile_btn = _make_wz_btn(" Jordan · NVL 1 · FICHAS 45", Vector2(215, 34), Color(0.18, 0.56, 0.85, 0.22))
	profile_btn.pressed.connect(func(): _open_screen("PERFIL" if current_screen != "PERFIL" else "JUGAR"))
	th.add_child(profile_btn)

	for t_name in ["JUGAR", "ARMAS", "COMBATIENTE", "TIENDA"]:
		var tb = _make_wz_btn(t_name, Vector2(114, 36), Color(1, 1, 1, 0.0))
		tb.pressed.connect(func(): _open_screen(t_name))
		th.add_child(tb)
		tab_btns[t_name] = tb

	var sp = Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(sp)

	var rlbl = Label.new()
	rlbl.text = "SALA %s" % GameState.room_code
	rlbl.add_theme_font_size_override("font_size", 12); rlbl.add_theme_color_override("font_color", Color("#94a3b8"))
	th.add_child(rlbl)

	btn_mic = _make_wz_btn("MIC ", Vector2(36, 32), Color(0.85, 0.22, 0.22, 0.35))
	btn_mic.pressed.connect(func(): AudioManager.toggle_mic())
	th.add_child(btn_mic)
	mic_meter = ProgressBar.new()
	mic_meter.custom_minimum_size = Vector2(36, 8); mic_meter.max_value = 1.0; mic_meter.show_percentage = false
	mic_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(mic_meter)

	# Toast de música (8 canciones)
	toast_music = _make_wz_panel(Color(0.04, 0.07, 0.12, 0.66), 6)
	toast_music.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toast_music.offset_left = -330; toast_music.offset_right = -16; toast_music.offset_top = 66; toast_music.offset_bottom = 104
	canvas.add_child(toast_music)
	var tm_h = HBoxContainer.new(); tm_h.add_theme_constant_override("separation", 6)
	toast_music.add_child(tm_h)
	toast_music_lbl = Label.new(); toast_music_lbl.text = "MUSICA: 1/8 · Warzone Oscuro 2600"
	toast_music_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; toast_music_lbl.add_theme_font_size_override("font_size", 12)
	tm_h.add_child(toast_music_lbl)
	var bm = _make_wz_btn("MUDO" if AudioManager.music_muted else "AUDIO", Vector2(28, 24), Color(1, 1, 1, 0.08))
	bm.pressed.connect(func(): bm.text = "MUDO" if AudioManager.toggle_mute() else "AUDIO")
	tm_h.add_child(bm)
	var bn = _make_wz_btn(">>", Vector2(28, 24), Color(1, 1, 1, 0.08))
	bn.pressed.connect(func(): AudioManager.next_lobby_track())
	tm_h.add_child(bn)

	# Toast limpio para avisos de bloqueo ("[BLOQ] Desbloquéalo en Nivel X")
	lock_toast = _make_wz_panel(Color(0.10, 0.06, 0.04, 0.90), 8)
	lock_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	lock_toast.offset_left = -210; lock_toast.offset_right = 210; lock_toast.offset_top = -112; lock_toast.offset_bottom = -74
	lock_toast.visible = false
	canvas.add_child(lock_toast)
	lock_toast_lbl = Label.new()
	lock_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock_toast_lbl.add_theme_font_size_override("font_size", 13)
	lock_toast_lbl.add_theme_color_override("font_color", Color("#facc15"))
	lock_toast.add_child(lock_toast_lbl)

	_build_play_tab(canvas)
	_build_armory_screen(canvas)
	_build_fighter_screen(canvas)
	_build_store_screen(canvas)
	_build_profile_screen(canvas)
	_build_settings_screen(canvas)
	_build_chat_drawer(canvas)
	_build_invite_modal(canvas)
	_build_team_modal(canvas)

	_open_screen("JUGAR")

func _open_screen(scr: String) -> void:
	# Garantiza que SOLO haya un menú/modal abierto a la vez
	current_screen = scr
	ui_play_group.visible = (scr == "JUGAR")
	ui_weapons_panel.visible = (scr == "ARMAS")
	ui_fighter_panel.visible = (scr == "COMBATIENTE")
	ui_store_panel.visible = (scr == "TIENDA")
	ui_profile_screen.visible = (scr == "PERFIL")
	ui_settings_screen.visible = (scr == "AJUSTES")
	modal_invite.visible = false
	modal_team.visible = false
	chat_drawer.visible = false
	blur_backdrop.visible = (scr == "AJUSTES" or scr == "PERFIL")
	hero_name_3d.visible = (scr == "JUGAR")

	if scr == "JUGAR":
		# Restaurar el loadout realmente desbloqueado si estaba haciendo preview de algo bloqueado
		_reload_main_hero()
		cam_target_pos = Vector3(0.0, 1.95, 5.1); cam_target_look = Vector3(0.0, 1.12, 0.0)
	elif scr == "PERFIL":
		_reload_main_hero()
		cam_target_pos = Vector3(-1.35, 1.48, 3.1); cam_target_look = Vector3(-0.75, 1.12, 0.15)
		_refresh_profile_content()
	elif scr == "ARMAS":
		# Zoom directo al arma 3D en la mano del operador para ver detalles y camuflaje RGB!
		cam_target_pos = Vector3(-0.32, 1.30, 2.05); cam_target_look = Vector3(0.45, 1.16, 0.25)
		_refresh_armory_content()
	elif scr == "COMBATIENTE":
		preview_custom = GameState.customization.duplicate(true)
		cam_target_pos = Vector3(-0.75, 1.48, 2.85); cam_target_look = Vector3(0.45, 1.12, 0.15)
		_refresh_fighter_grid()
	else:
		cam_target_pos = Vector3(-0.75, 1.48, 2.85); cam_target_look = Vector3(0.45, 1.12, 0.15)

	for k in tab_btns.keys():
		var b: Button = tab_btns[k]
		var act = (k == scr)
		b.add_theme_color_override("font_color", Color("#38bdf8") if act else Color("#cbd5e1"))
		var sb = StyleBoxFlat.new()
		sb.bg_color = Color(0.22, 0.74, 0.97, 0.14) if act else Color(0, 0, 0, 0)
		sb.border_color = Color("#38bdf8") if act else Color(0, 0, 0, 0)
		sb.border_width_bottom = 3 if act else 0
		b.add_theme_stylebox_override("normal", sb)

func _build_play_tab(canvas: CanvasLayer) -> void:
	ui_play_group = Control.new()
	ui_play_group.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_play_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(ui_play_group)

	var card = _make_wz_panel(Color(0.05, 0.08, 0.13, 0.78), 8)
	card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	card.offset_left = 22; card.offset_right = 376; card.offset_top = -274; card.offset_bottom = -20
	ui_play_group.add_child(card)
	var pv = VBoxContainer.new(); pv.add_theme_constant_override("separation", 7)
	card.add_child(pv)

	var sub = Label.new()
	sub.text = "DESPLIEGUE · BOGOTÁ"
	sub.add_theme_font_size_override("font_size", 11); sub.add_theme_color_override("font_color", Color("#38bdf8"))
	pv.add_child(sub)

	# Botón desplegable de Modos (abre tarjetas visuales con foto transparente!)
	mode_toggle_btn = _make_wz_btn(" MODO: %s   v" % GameState.match_mode, Vector2(0, 36), Color(0.22, 0.74, 0.97, 0.22))
	mode_toggle_btn.pressed.connect(func(): mode_dropdown_modal.visible = not mode_dropdown_modal.visible)
	pv.add_child(mode_toggle_btn)

	team_lbl = Label.new(); team_lbl.add_theme_font_size_override("font_size", 11); team_lbl.add_theme_color_override("font_color", Color("#38bdf8"))
	pv.add_child(team_lbl)

	# DOS selectores independientes y libres: BAJAS y TIEMPO
	var rules_r = HBoxContainer.new(); rules_r.add_theme_constant_override("separation", 6)
	kills_goal_btn = _make_wz_btn("", Vector2(162, 32), Color(1, 1, 1, 0.08))
	kills_goal_btn.pressed.connect(_cycle_kills_limit)
	time_goal_btn = _make_wz_btn("", Vector2(162, 32), Color(1, 1, 1, 0.08))
	time_goal_btn.pressed.connect(_cycle_time_limit)
	rules_r.add_child(kills_goal_btn); rules_r.add_child(time_goal_btn)
	pv.add_child(rules_r)

	var btn_play = _make_wz_btn(">  DESPLEGAR EN BOGOTÁ", Vector2(0, 46), Color(0.14, 0.65, 0.92, 0.92))
	btn_play.add_theme_font_size_override("font_size", 15)
	btn_play.add_theme_color_override("font_color", Color("#050a14"))
	btn_play.pressed.connect(_start_match)
	pv.add_child(btn_play)

	_build_mode_dropdown_cards(canvas)
	_update_mode_desc()

	# Misiones
	var mc = _make_wz_panel(Color(0.05, 0.08, 0.13, 0.68), 8)
	mc.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mc.offset_left = -310; mc.offset_right = -16; mc.offset_top = 114; mc.offset_bottom = 240
	ui_play_group.add_child(mc)
	var mv = VBoxContainer.new(); mv.add_theme_constant_override("separation", 4); mc.add_child(mv)
	var mt = Label.new(); mt.text = " MISIONES DE PARTIDA"; mt.add_theme_font_size_override("font_size", 12); mt.add_theme_color_override("font_color", Color("#facc15"))
	mv.add_child(mt)
	for ms in GameState.missions:
		var ml = Label.new()
		ml.text = "%s %s (+FICHAS %d)" % ["[OK]" if ms["done"] else "•", ms["desc"], int(ms["reward"])]
		ml.add_theme_font_size_override("font_size", 11)
		ml.add_theme_color_override("font_color", Color("#4ade80") if ms["done"] else Color("#cbd5e1"))
		mv.add_child(ml)

	# Botones '+' modernos en pedestales vacíos
	for ox in [-245, 225]:
		var bp = _make_wz_btn("+", Vector2(42, 42), Color(0.06, 0.10, 0.16, 0.68))
		bp.set_anchors_preset(Control.PRESET_CENTER)
		bp.offset_left = ox; bp.offset_right = ox + 42; bp.offset_top = -12; bp.offset_bottom = 30
		bp.pressed.connect(func(): modal_invite.visible = true)
		ui_play_group.add_child(bp)

	# Barra Social Inferior Derecha (Para: [Nombre] + Emojis estilizados + Chat)
	var social = _make_wz_panel(Color(0.05, 0.08, 0.13, 0.72), 8)
	social.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	social.offset_left = -476; social.offset_right = -18; social.offset_top = -64; social.offset_bottom = -20
	ui_play_group.add_child(social)
	var sh = HBoxContainer.new(); sh.add_theme_constant_override("separation", 5); social.add_child(sh)

	emoji_target_btn = _make_wz_btn("Para: " + GameState.player_name, Vector2(114, 30), Color(0.22, 0.74, 0.97, 0.16))
	emoji_target_btn.pressed.connect(func():
		emoji_to_squad = not emoji_to_squad
		_refresh_profile_ui()
	)
	sh.add_child(emoji_target_btn)

	for em in [
		["fire", "res://assets/sprites/emotes/emote_fire.png", "Fuego"],
		["laugh", "res://assets/sprites/emotes/emote_laugh.png", "Risa"],
		["target", "res://assets/sprites/emotes/emote_target.png", "Objetivo"],
		["bolt", "res://assets/sprites/emotes/emote_bolt.png", "Rayo"],
		["crown", "res://assets/sprites/emotes/emote_crown.png", "Rey"]
	]:
		var eb = _make_wz_btn("", Vector2(38, 32), Color(0.18, 0.25, 0.36, 0.72))
		if ResourceLoader.exists(em[1]):
			eb.icon = load(em[1])
			eb.expand_icon = true
			eb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var eid = em[0]; var ename = em[2]
		eb.pressed.connect(func():
			hero_main.show_emoji(eid); hero_main.trigger_emote()
			if emoji_to_squad:
				var line = "[%s -> Escuadron] (%s)" % [GameState.player_name, ename]
				GameState.chat_history.append(line)
				FirebaseClient.send_room_chat(GameState.room_code, GameState.player_name, "(Emote: " + ename + ")")
				if chat_log_lbl: chat_log_lbl.text = "\n".join(GameState.chat_history)
		)
		sh.add_child(eb)

	var bc = _make_wz_btn("CHAT", Vector2(78, 32), Color(0.22, 0.74, 0.97, 0.26))
	bc.pressed.connect(func(): chat_drawer.visible = not chat_drawer.visible)
	sh.add_child(bc)

func _build_mode_dropdown_cards(canvas: CanvasLayer) -> void:
	mode_dropdown_modal = _make_wz_panel(Color(0.04, 0.07, 0.12, 0.92), 10)
	mode_dropdown_modal.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	mode_dropdown_modal.offset_left = 22; mode_dropdown_modal.offset_right = 680; mode_dropdown_modal.offset_top = -470; mode_dropdown_modal.offset_bottom = -284
	mode_dropdown_modal.visible = false
	canvas.add_child(mode_dropdown_modal)

	var v = VBoxContainer.new(); v.add_theme_constant_override("separation", 8); mode_dropdown_modal.add_child(v)
	var hdr = HBoxContainer.new()
	var tit = Label.new(); tit.text = "SELECCIONAR MODO DE JUEGO"; tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.add_theme_font_size_override("font_size", 13); tit.add_theme_color_override("font_color", Color("#38bdf8"))
	hdr.add_child(tit)
	var bc = _make_wz_btn("X", Vector2(28, 24), Color(1, 1, 1, 0.1)); bc.pressed.connect(func(): mode_dropdown_modal.visible = false); hdr.add_child(bc)
	v.add_child(hdr)

	var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 10); row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)

	var cards = [
		["ENTRENAMIENTO", " ENTRENAMIENTO", "Practica contra bots activos y el Coloso Mecánico.", "res://assets/bg/bogota_bg.jpg"],
		["TODOS CONTRA TODOS", " TODOS VS TODOS", "Solo jugadores reales por ID de sala (sin bots).", "res://assets/sprites/catedral.png"],
		["EN EQUIPOS", " EN EQUIPOS", "Escuadrones por ID de sala · Edita el nombre del grupo.", "res://assets/bg/bogota_bg.jpg"]
	]
	for cd in cards:
		var mid = cd[0]; var ctit = cd[1]; var cdsc = cd[2]; var imgp = cd[3]
		var btn = Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var sb = StyleBoxFlat.new(); sb.bg_color = Color(0.08, 0.12, 0.20, 0.85); sb.border_color = Color(1, 1, 1, 0.22); sb.set_border_width_all(1); sb.set_corner_radius_all(8)
		btn.add_theme_stylebox_override("normal", sb)
		var sbh = sb.duplicate(); sbh.border_color = Color("#38bdf8"); sbh.bg_color = Color(0.12, 0.20, 0.32, 0.92)
		btn.add_theme_stylebox_override("hover", sbh)

		if ResourceLoader.exists(imgp):
			var bg = TextureRect.new(); bg.texture = load(imgp); bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			bg.set_anchors_preset(Control.PRESET_FULL_RECT); bg.modulate = Color(1, 1, 1, 0.22); bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(bg)
		var cv = VBoxContainer.new(); cv.set_anchors_preset(Control.PRESET_FULL_RECT); cv.offset_left = 10; cv.offset_right = -10; cv.offset_top = 10; cv.offset_bottom = -10; cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l1 = Label.new(); l1.text = ctit; l1.add_theme_font_size_override("font_size", 14); l1.add_theme_color_override("font_color", Color("#facc15"))
		var l2 = Label.new(); l2.text = cdsc; l2.autowrap_mode = TextServer.AUTOWRAP_WORD; l2.add_theme_font_size_override("font_size", 11); l2.add_theme_color_override("font_color", Color("#e2e8f0"))
		cv.add_child(l1); cv.add_child(l2); btn.add_child(cv)

		btn.pressed.connect(func():
			GameState.match_mode = mid
			mode_dropdown_modal.visible = false
			_update_mode_desc()
			if mid == "EN EQUIPOS": modal_team.visible = true
		)
		row.add_child(btn)

func _update_mode_desc() -> void:
	if mode_toggle_btn: mode_toggle_btn.text = " MODO: %s   v" % GameState.match_mode
	team_lbl.visible = (GameState.match_mode == "EN EQUIPOS")
	team_lbl.text = " Grupo: %s" % GameState.team_name
	if kills_goal_btn:
		kills_goal_btn.text = " BAJAS: %s" % ("SIN LÍMITE" if GameState.match_kill_limit == 0 else str(GameState.match_kill_limit))
	if time_goal_btn:
		time_goal_btn.text = " TIEMPO: %s" % ("SIN LÍMITE" if GameState.match_time_limit == 0 else "%d MIN" % GameState.match_time_limit)

func _cycle_kills_limit() -> void:
	var opts = [15, 25, 40, 0]
	var i = (opts.find(GameState.match_kill_limit) + 1) % opts.size()
	GameState.match_kill_limit = opts[i]
	_update_mode_desc()

func _cycle_time_limit() -> void:
	var opts = [5, 8, 10, 0]
	var i = (opts.find(GameState.match_time_limit) + 1) % opts.size()
	GameState.match_time_limit = opts[i]
	_update_mode_desc()

func _build_armory_screen(canvas: CanvasLayer) -> void:
	# ARMERO ESTILO COD MOBILE (con pestañas Armamento / Personalización / Inventario + botón < ATRÁS)
	ui_weapons_panel = _make_wz_panel(Color(0.05, 0.08, 0.13, 0.84), 8)
	ui_weapons_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	ui_weapons_panel.offset_left = -480; ui_weapons_panel.offset_right = -20; ui_weapons_panel.offset_top = 68; ui_weapons_panel.offset_bottom = -20
	ui_weapons_panel.visible = false
	canvas.add_child(ui_weapons_panel)
	var vb = VBoxContainer.new(); vb.add_theme_constant_override("separation", 8); ui_weapons_panel.add_child(vb)

	var top = HBoxContainer.new()
	var back = _make_wz_btn("< ATRÁS", Vector2(82, 30), Color(1, 1, 1, 0.10))
	back.pressed.connect(func(): _open_screen("JUGAR"))
	top.add_child(back)
	var tit = Label.new(); tit.text = "  ARMERO · EQUIPAMIENTO"; tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.add_theme_font_size_override("font_size", 16); tit.add_theme_color_override("font_color", Color("#38bdf8"))
	top.add_child(tit)
	vb.add_child(top)

	var sub_r = HBoxContainer.new(); sub_r.add_theme_constant_override("separation", 6)
	for st in ["ARMAMENTO", "PERSONALIZACIÓN", "INVENTARIO"]:
		var sb = _make_wz_btn(st, Vector2(138, 30), Color(1, 1, 1, 0.08))
		sb.pressed.connect(func(): armory_subtab = st; _refresh_armory_content())
		sub_r.add_child(sb)
	vb.add_child(sub_r)

	armory_content_box = VBoxContainer.new(); armory_content_box.add_theme_constant_override("separation", 8)
	vb.add_child(armory_content_box)

func _refresh_armory_content() -> void:
	for c in armory_content_box.get_children(): c.queue_free()
	if armory_subtab == "ARMAMENTO":
		for i in range(GameState.weapons.size()):
			var w = GameState.weapons[i]
			var unl = GameState.is_weapon_unlocked(i)
			var eq = (GameState.selected_weapon_index == i)
			var box = _make_wz_panel(Color(0.22, 0.74, 0.97, 0.12) if eq else Color(1, 1, 1, 0.05), 6)
			var wv = VBoxContainer.new(); wv.add_theme_constant_override("separation", 4); box.add_child(wv)
			var t1 = Label.new()
			t1.text = ("%s  [EQUIPADA]" if eq else ("%s  (Nivel %d)" if unl else "[BLOQ] %s  (Nivel %d)")) % ([w["name"]] if eq else [w["name"], int(w["unlock_level"])])
			t1.add_theme_font_size_override("font_size", 14)
			t1.add_theme_color_override("font_color", Color("#facc15") if eq else (Color.WHITE if unl else Color("#64748b")))
			wv.add_child(t1)
			var t2 = Label.new(); t2.text = "%s · Daño %.0f" % [w["desc"], float(w["dmg"])]
			t2.autowrap_mode = TextServer.AUTOWRAP_WORD; t2.add_theme_font_size_override("font_size", 11); t2.add_theme_color_override("font_color", Color("#94a3b8"))
			wv.add_child(t2)
			var wb = _make_wz_btn("EQUIPAR" if unl else " PREVIEW / DESBLOQUEAR (FICHAS %d)" % int(w["cost"]), Vector2(0, 32), Color(0.22, 0.74, 0.97, 0.28) if unl else Color(0.25, 0.28, 0.34, 0.5))
			wb.pressed.connect(func():
				hero_main.equip_weapon(w["glb"], GameState.customization["weapon_color"])
				var res = GameState.unlock_weapon(i)
				if res["ok"]:
					_reload_main_hero(); _refresh_profile_ui(); _refresh_armory_content()
				else:
					_show_lock_msg("Vista previa activa · " + res["msg"])
			)
			wv.add_child(wb)
			armory_content_box.add_child(box)
	elif armory_subtab == "PERSONALIZACIÓN":
		armory_content_box.add_child(_section_lbl("CAMUFLAJE / COLOR DEL ARMA (MIRA EL ZOOM EN LA MANO)"))
		var cp = ColorPickerButton.new()
		cp.color = GameState.customization["weapon_color"]; cp.custom_minimum_size = Vector2(0, 42)
		cp.color_changed.connect(func(c: Color):
			GameState.customization["weapon_color"] = c; _reload_main_hero(); GameState.save_progress()
		)
		armory_content_box.add_child(cp)
	else:
		armory_content_box.add_child(_section_lbl("INVENTARIO DE ACCESORIOS 3D"))
		for acc_def in [["back_accessory", "Mochila Táctica", " Mochila Táctica 3D"], ["head_accessory", "Corona Real", " Corona Real 3D"]]:
			var k = acc_def[0]; var v = acc_def[1]; var lbl = acc_def[2]
			var on = (str(GameState.customization[k]) == v)
			var ab = _make_wz_btn(("%s · EQUIPADA [OK]" if on else "%s · EQUIPAR") % lbl, Vector2(0, 38), Color(0.22, 0.74, 0.97, 0.25) if on else Color(1, 1, 1, 0.08))
			ab.pressed.connect(func():
				GameState.customization[k] = "Ninguno" if on else v
				_reload_main_hero(); GameState.save_progress(); _refresh_armory_content()
			)
			armory_content_box.add_child(ab)
		var soon = _make_wz_btn(" PRÓXIMAMENTE · MÁS ELEMENTOS POR DESBLOQUEAR", Vector2(0, 42), Color(0.16, 0.20, 0.28, 0.45))
		soon.pressed.connect(func(): _show_lock_msg("Nuevos accesorios 3D en próximas actualizaciones de CAOS COLOMBIA"))
		armory_content_box.add_child(soon)

func _build_fighter_screen(canvas: CanvasLayer) -> void:
	ui_fighter_panel = _make_wz_panel(Color(0.05, 0.08, 0.13, 0.84), 8)
	ui_fighter_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	ui_fighter_panel.offset_left = -470; ui_fighter_panel.offset_right = -20; ui_fighter_panel.offset_top = 68; ui_fighter_panel.offset_bottom = -20
	ui_fighter_panel.visible = false
	canvas.add_child(ui_fighter_panel)

	var sc = ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; ui_fighter_panel.add_child(sc)
	var vb = VBoxContainer.new(); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; vb.add_theme_constant_override("separation", 8)
	sc.add_child(vb)

	var top = HBoxContainer.new()
	var back = _make_wz_btn("< ATRÁS", Vector2(82, 30), Color(1, 1, 1, 0.10))
	back.pressed.connect(func(): _open_screen("JUGAR"))
	top.add_child(back)
	var tit = Label.new(); tit.text = "  COMBATIENTE · 16 PRENDAS 3D"; tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.add_theme_font_size_override("font_size", 15); tit.add_theme_color_override("font_color", Color("#38bdf8"))
	top.add_child(tit)
	vb.add_child(top)

	# Selector por categorías + Cuadrícula de Tarjetas Visuales con Preview en vivo de prendas bloqueadas!
	var cat_row = HBoxContainer.new(); cat_row.add_theme_constant_override("separation", 5)
	for cdef in [["head_idx", "CABEZA"], ["body_idx", "TORSO"], ["legs_idx", "PIERNAS"], ["feet_idx", "BOTAS"]]:
		var ck = cdef[0]; var cl = cdef[1]
		var cb = _make_wz_btn(cl, Vector2(98, 30), Color(0.22, 0.74, 0.97, 0.20))
		cb.pressed.connect(func(): fighter_part_key = ck; _refresh_fighter_grid())
		cat_row.add_child(cb)
	vb.add_child(cat_row)

	fighter_grid_box = GridContainer.new()
	fighter_grid_box.columns = 2
	fighter_grid_box.add_theme_constant_override("h_separation", 6)
	fighter_grid_box.add_theme_constant_override("v_separation", 6)
	vb.add_child(fighter_grid_box)

	vb.add_child(_section_lbl("COLORES RGB DE PRENDAS Y ENERGÍA"))
	var gcol = GridContainer.new(); gcol.columns = 2; gcol.add_theme_constant_override("h_separation", 8); gcol.add_theme_constant_override("v_separation", 6)
	for cdef in [["torso_color", "Torso"], ["legs_color", "Pantalón"], ["hair_color", "Cabello/Casco"], ["aura_color", "Aura Energía"]]:
		var ck = cdef[0]; var cl = cdef[1]
		var hb = HBoxContainer.new()
		var lb = Label.new(); lb.text = cl; lb.custom_minimum_size = Vector2(96, 0); lb.add_theme_font_size_override("font_size", 12)
		var cp = ColorPickerButton.new(); cp.color = GameState.customization[ck]; cp.custom_minimum_size = Vector2(86, 28)
		cp.color_changed.connect(func(c: Color):
			GameState.customization[ck] = c; preview_custom[ck] = c
			hero_main.apply_modular_loadout(preview_custom, GameState.get_selected_weapon()["glb"])
			GameState.save_progress()
		)
		hb.add_child(lb); hb.add_child(cp); gcol.add_child(hb)
	vb.add_child(gcol)

	var btn_aura_test = _make_wz_btn("FICHAS  PROBAR AURA (En partida se activa con [V])", Vector2(0, 36), Color(0.98, 0.80, 0.08, 0.25))
	btn_aura_test.pressed.connect(func():
		hero_main.trigger_transformation_fx(GameState.customization["aura_color"])
		hero_main.set_aura_active(true, GameState.customization["aura_color"], 1.5)
	)
	vb.add_child(btn_aura_test)

func _refresh_fighter_grid() -> void:
	if not fighter_grid_box: return
	for c in fighter_grid_box.get_children(): c.queue_free()
	var equipped_idx = int(GameState.customization[fighter_part_key])
	for i in range(GameState.outfit_catalog.size()):
		var o = GameState.outfit_catalog[i]
		var unl = GameState.is_outfit_unlocked(i)
		var eq = (i == equipped_idx)
		var txt = ("[OK] " + o["name"]) if eq else (o["name"] if unl else "[BLOQ] %s (Nvl %d)" % [o["name"], int(o["unlock_level"])])
		var bg = Color(0.22, 0.74, 0.97, 0.34) if eq else (Color(1, 1, 1, 0.09) if unl else Color(0.14, 0.16, 0.22, 0.55))
		var b = _make_wz_btn(txt, Vector2(198, 34), bg)
		if not unl: b.add_theme_color_override("font_color", Color("#94a3b8"))
		b.pressed.connect(func():
			# Muestra PREVIEW inmediato en el personaje 3D incluso si está bloqueado!
			preview_custom[fighter_part_key] = i
			hero_main.apply_modular_loadout(preview_custom, GameState.get_selected_weapon()["glb"])
			if unl:
				GameState.customization[fighter_part_key] = i
				GameState.save_progress()
				_refresh_fighter_grid()
			else:
				_show_lock_msg("Vista previa · Desbloquea '%s' en Nivel %d" % [o["name"], int(o["unlock_level"])])
		)
		fighter_grid_box.add_child(b)

func _build_store_screen(canvas: CanvasLayer) -> void:
	# TIENDA: "Tienda de Fichas" pequeño + "MEJORAS" grande + íconos brillantes + botón < ATRÁS
	ui_store_panel = _make_wz_panel(Color(0.05, 0.08, 0.13, 0.84), 8)
	ui_store_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	ui_store_panel.offset_left = -460; ui_store_panel.offset_right = -20; ui_store_panel.offset_top = 68; ui_store_panel.offset_bottom = -20
	ui_store_panel.visible = false
	canvas.add_child(ui_store_panel)
	var vb = VBoxContainer.new(); vb.add_theme_constant_override("separation", 10); ui_store_panel.add_child(vb)

	var top = HBoxContainer.new()
	var back = _make_wz_btn("< ATRÁS", Vector2(82, 30), Color(1, 1, 1, 0.10))
	back.pressed.connect(func(): _open_screen("JUGAR"))
	top.add_child(back)
	var sub = Label.new(); sub.text = "  TIENDA DE FICHAS"; sub.add_theme_font_size_override("font_size", 11); sub.add_theme_color_override("font_color", Color("#94a3b8"))
	top.add_child(sub)
	vb.add_child(top)

	var big = Label.new(); big.text = "MEJORAS"; big.add_theme_font_size_override("font_size", 28); big.add_theme_color_override("font_color", Color("#facc15"))
	vb.add_child(big)
	var desc = Label.new(); desc.text = "Gana fichas completando partidas, misiones y victorias."
	desc.add_theme_font_size_override("font_size", 11); desc.add_theme_color_override("font_color", Color("#94a3b8"))
	vb.add_child(desc)

	var items = [
		["damage_lvl", "", "POTENCIA DE ARMA", "+18% daño por nivel", Color("#f97316")],
		["shield_lvl", "", "BLINDAJE TÁCTICO", "+25 HP máximo por nivel", Color("#38bdf8")],
		["speed_lvl", "FICHAS ", "AGILIDAD DE COMBATE", "+10% velocidad de movimiento", Color("#22c55e")],
		["supremo_mode", "", "AURA SUPREMA", "Partículas permanentes estilo Dragon Ball", Color("#facc15")]
	]
	for it in items:
		var uk = it[0]; var ico = it[1]; var tit = it[2]; var dsc = it[3]; var col: Color = it[4]
		var card = _make_wz_panel(Color(col.r, col.g, col.b, 0.10), 8)
		var ch = HBoxContainer.new(); ch.add_theme_constant_override("separation", 12); card.add_child(ch)
		var icon_lbl = Label.new(); icon_lbl.text = ico; icon_lbl.add_theme_font_size_override("font_size", 28)
		ch.add_child(icon_lbl)
		var tv = VBoxContainer.new(); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t1 = Label.new(); t1.text = tit; t1.add_theme_font_size_override("font_size", 14); t1.add_theme_color_override("font_color", Color.WHITE)
		var t2 = Label.new(); t2.text = dsc; t2.add_theme_font_size_override("font_size", 11); t2.add_theme_color_override("font_color", Color("#cbd5e1"))
		tv.add_child(t1); tv.add_child(t2); ch.add_child(tv)
		var b = _make_wz_btn("", Vector2(102, 36), Color(col.r, col.g, col.b, 0.34))
		var rf = func():
			var c = GameState.get_upgrade_cost(uk)
			b.text = "MÁX [OK]" if c <= 0 else "FICHAS  %d" % c
		rf.call()
		b.pressed.connect(func():
			var res = GameState.buy_upgrade(uk)
			if res["ok"]:
				rf.call(); _refresh_profile_ui(); _reload_main_hero()
				hero_main.trigger_transformation_fx(col)
			else:
				_show_lock_msg(res["msg"])
		)
		ch.add_child(b); vb.add_child(card)

func _build_profile_screen(canvas: CanvasLayer) -> void:
	# PERFIL DE COMBATIENTE ESTILO COD MOBILE (Pestañas a la izquierda + tarjetas limpias + personaje 3D a la derecha)
	ui_profile_screen = Control.new()
	ui_profile_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_profile_screen.offset_top = 60
	ui_profile_screen.visible = false
	canvas.add_child(ui_profile_screen)

	var left_panel = _make_wz_panel(Color(0.04, 0.07, 0.12, 0.88), 8)
	left_panel.position = Vector2(22, 14)
	left_panel.custom_minimum_size = Vector2(740, 620)
	ui_profile_screen.add_child(left_panel)

	var root_v = VBoxContainer.new(); root_v.add_theme_constant_override("separation", 10); left_panel.add_child(root_v)
	var hdr = HBoxContainer.new()
	var back = _make_wz_btn("< ATRÁS", Vector2(86, 32), Color(1, 1, 1, 0.10))
	back.pressed.connect(func(): _open_screen("JUGAR"))
	hdr.add_child(back)
	var tit = Label.new(); tit.text = "   PERFIL DE COMBATIENTE"; tit.add_theme_font_size_override("font_size", 18); tit.add_theme_color_override("font_color", Color("#facc15"))
	hdr.add_child(tit)
	root_v.add_child(hdr)

	var body_h = HBoxContainer.new(); body_h.size_flags_vertical = Control.SIZE_EXPAND_FILL; body_h.add_theme_constant_override("separation", 14)
	root_v.add_child(body_h)

	# Menú lateral izquierdo estilo CoD Mobile
	var side = VBoxContainer.new(); side.custom_minimum_size = Vector2(150, 0); side.add_theme_constant_override("separation", 6)
	for st in ["BÁSICO", "LOGROS", "COLECCIÓN", "HISTORIAL"]:
		var sb = _make_wz_btn(st, Vector2(146, 40), Color(1, 1, 1, 0.08))
		sb.pressed.connect(func(): profile_subtab = st; _refresh_profile_content())
		side.add_child(sb)
	body_h.add_child(side)

	profile_content_box = VBoxContainer.new(); profile_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; profile_content_box.add_theme_constant_override("separation", 10)
	body_h.add_child(profile_content_box)

func _refresh_profile_content() -> void:
	for c in profile_content_box.get_children(): c.queue_free()
	if profile_subtab == "BÁSICO":
		# Tarjeta de Identidad + Edición de Nombre integrada
		var id_card = _make_wz_panel(Color(0.10, 0.16, 0.26, 0.72), 8)
		var iv = VBoxContainer.new(); iv.add_theme_constant_override("separation", 6); id_card.add_child(iv)
		var nh = HBoxContainer.new()
		var nedit = LineEdit.new(); nedit.text = GameState.player_name; nedit.custom_minimum_size = Vector2(220, 32)
		nedit.text_changed.connect(func(txt: String):
			if not txt.strip_edges().is_empty():
				GameState.player_name = txt.strip_edges().substr(0, 18)
				GameState.save_progress(); _refresh_profile_ui()
		)
		nh.add_child(nedit)
		var rkl = Label.new(); rkl.text = "   %s · NIVEL %d (XP %d/%d)" % [GameState.get_rank_title(), GameState.player_level, GameState.player_xp, GameState.get_xp_for_next_level()]
		rkl.add_theme_color_override("font_color", Color("#facc15"))
		nh.add_child(rkl); iv.add_child(nh)
		var uid = Label.new(); uid.text = "SALA ACTUAL: %s  |  FICHAS: FICHAS %d" % [GameState.room_code, GameState.total_tokens_earned]
		uid.add_theme_font_size_override("font_size", 12); uid.add_theme_color_override("font_color", Color("#94a3b8"))
		iv.add_child(uid); profile_content_box.add_child(id_card)

		# Grid de 4 tarjetas de estadísticas limpias (estilo CoD Mobile)
		var st = GameState.stats
		var wr = 0.0 if int(st["matches"]) == 0 else (float(st["wins"]) / float(st["matches"]) * 100.0)
		var kd = float(st["kills"]) / float(max(1, int(st["deaths"])))
		var grid = GridContainer.new(); grid.columns = 2; grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 10)
		for stat_box in [
			["VICTORIAS", "%d (%.0f%%)" % [int(st["wins"]), wr], Color("#4ade80")],
			["ELIMINACIONES / K-D", "%d  (%.2f)" % [int(st["kills"]), kd], Color("#38bdf8")],
			["MEJOR RACHA", "%d BAJAS" % int(st["best_streak"]), Color("#f97316")],
			["JEFES / MVP", "%d Jefes · %d MVP" % [int(st["bosses_defeated"]), int(st["mvps"])], Color("#facc15")]
		]:
			var sc = _make_wz_panel(Color(1, 1, 1, 0.05), 6)
			sc.custom_minimum_size = Vector2(250, 74)
			var sv = VBoxContainer.new(); sc.add_child(sv)
			var sl1 = Label.new(); sl1.text = stat_box[0]; sl1.add_theme_font_size_override("font_size", 11); sl1.add_theme_color_override("font_color", Color("#94a3b8"))
			var sl2 = Label.new(); sl2.text = stat_box[1]; sl2.add_theme_font_size_override("font_size", 20); sl2.add_theme_color_override("font_color", stat_box[2])
			sv.add_child(sl1); sv.add_child(sl2); grid.add_child(sc)
		profile_content_box.add_child(grid)
	elif profile_subtab == "LOGROS":
		profile_content_box.add_child(_section_lbl("MEDALLAS Y LOGROS DE CARRERA"))
		for m in GameState.get_medals():
			var c = _make_wz_panel(Color(1, 1, 1, 0.05), 6)
			var l = Label.new(); l.text = m; l.add_theme_font_size_override("font_size", 14); l.add_theme_color_override("font_color", Color("#4ade80"))
			c.add_child(l); profile_content_box.add_child(c)
	elif profile_subtab == "COLECCIÓN":
		var unl_outfits = 0
		for i in range(GameState.outfit_catalog.size()):
			if GameState.is_outfit_unlocked(i): unl_outfits += 1
		var l = Label.new()
		l.text = "Prendas Modulares Desbloqueadas: %d / %d\nArmas Desbloqueadas: %d / %d\nArma Activa: %s" % [
			unl_outfits, GameState.outfit_catalog.size(), GameState.unlocked_weapons.size(), GameState.weapons.size(), GameState.get_selected_weapon()["name"]
		]
		l.add_theme_font_size_override("font_size", 15); profile_content_box.add_child(l)
	else:
		profile_content_box.add_child(_section_lbl("ÚLTIMAS PARTIDAS"))
		if GameState.match_history.is_empty():
			var l = Label.new(); l.text = "Aún no has finalizado ninguna partida."; l.add_theme_color_override("font_color", Color("#94a3b8"))
			profile_content_box.add_child(l)
		else:
			for h in GameState.match_history:
				var l = Label.new(); l.text = "• " + h; profile_content_box.add_child(l)

func _build_settings_screen(canvas: CanvasLayer) -> void:
	ui_settings_screen = _make_wz_panel(Color(0.04, 0.07, 0.13, 0.94), 10)
	ui_settings_screen.set_anchors_preset(Control.PRESET_CENTER)
	ui_settings_screen.offset_left = -240; ui_settings_screen.offset_right = 240; ui_settings_screen.offset_top = -230; ui_settings_screen.offset_bottom = 230
	ui_settings_screen.visible = false
	canvas.add_child(ui_settings_screen)
	var vb = VBoxContainer.new(); vb.add_theme_constant_override("separation", 9); ui_settings_screen.add_child(vb)

	var tr = HBoxContainer.new()
	var back = _make_wz_btn("< ATRÁS", Vector2(84, 30), Color(1, 1, 1, 0.10))
	back.pressed.connect(func(): _open_screen("JUGAR"))
	tr.add_child(back)
	var tit = Label.new(); tit.text = "   AJUSTES"; tit.add_theme_font_size_override("font_size", 17); tit.add_theme_color_override("font_color", Color("#38bdf8"))
	tr.add_child(tit); vb.add_child(tr)

	vb.add_child(_section_lbl("NOMBRE DE USUARIO"))
	var ne = LineEdit.new(); ne.text = GameState.player_name
	ne.text_changed.connect(func(txt: String):
		if not txt.strip_edges().is_empty():
			GameState.player_name = txt.strip_edges().substr(0, 18); GameState.save_progress(); _refresh_profile_ui()
	)
	vb.add_child(ne)

	vb.add_child(_section_lbl("GRÁFICOS Y CONTROLES MÓVIL"))
	var gr = HBoxContainer.new()
	for qi in range(3):
		var qb = _make_wz_btn(["BAJO", "MEDIO", "ALTO"][qi], Vector2(88, 30), Color(1, 1, 1, 0.09))
		qb.pressed.connect(func(): GameState.graphics_quality = qi; GameState.apply_graphics_to_viewport(get_viewport()))
		gr.add_child(qb)
	var cs = CheckButton.new(); cs.text = "Sombras"; cs.button_pressed = GameState.shadows_enabled
	cs.toggled.connect(func(on: bool): GameState.shadows_enabled = on; _refresh_profile_ui())
	gr.add_child(cs); vb.add_child(gr)

	var ct = CheckButton.new(); ct.text = "Mostrar Controles Táctiles (Celular) en pantalla"
	ct.button_pressed = GameState.touch_controls_enabled
	ct.toggled.connect(func(on: bool): GameState.touch_controls_enabled = on; GameState.save_progress())
	vb.add_child(ct)

	for vd in [[" Música", GameState.music_volume, "m"], [" Efectos / Ambiente", GameState.sfx_volume, "s"], ["MIC  Chat de Voz", GameState.voice_volume, "v"]]:
		vb.add_child(_section_lbl(vd[0]))
		var sl = HSlider.new(); sl.min_value = 0.0; sl.max_value = 1.0; sl.step = 0.02; sl.value = vd[1]
		var vk = vd[2]
		sl.value_changed.connect(func(val: float):
			if vk == "m": GameState.music_volume = val
			elif vk == "s": GameState.sfx_volume = val
			else: GameState.voice_volume = val
			AudioManager.apply_volumes()
		)
		vb.add_child(sl)

	vb.add_child(_section_lbl("ACTUALIZACIONES Y CUENTA (" + GameState.player_id + ")"))
	var upd_lbl = Label.new()
	upd_lbl.text = "Version instalada: v" + FirebaseClient.CURRENT_VERSION
	upd_lbl.add_theme_font_size_override("font_size", 12)
	upd_lbl.add_theme_color_override("font_color", Color("#fde047"))
	vb.add_child(upd_lbl)

	var act_sys = HBoxContainer.new()
	act_sys.add_theme_constant_override("separation", 8)
	var b_upd = _make_wz_btn("ACTUALIZAR JUEGO", Vector2(180, 34), Color(0.14, 0.62, 0.94, 0.55))
	b_upd.pressed.connect(func():
		upd_lbl.text = "Buscando ultima version..."
		var info = await FirebaseClient.check_for_updates()
		if info["ok"] and info["has_update"]:
			upd_lbl.text = "Nueva version v%s disponible! Abriendo descarga..." % info["latest"]
			if OS.has_feature("web"):
				JavaScriptBridge.eval("window.location.href = window.location.pathname + '?v=' + Date.now();")
			else:
				OS.shell_open(str(info["android_url"]))
		elif info["ok"]:
			upd_lbl.text = "Ya tienes la ultima version (v%s)." % info["latest"]
			if OS.has_feature("web"):
				JavaScriptBridge.eval("window.location.reload(true);")
		else:
			upd_lbl.text = "No se pudo conectar. Revisa tu internet."
	)
	var b_out = _make_wz_btn("CERRAR SESION", Vector2(140, 34), Color(0.85, 0.22, 0.22, 0.45))
	b_out.pressed.connect(func():
		GameState.logout()
		get_tree().change_scene_to_file("res://scenes/AuthScreen.tscn")
	)
	act_sys.add_child(b_upd); act_sys.add_child(b_out)
	vb.add_child(act_sys)

func _build_team_modal(canvas: CanvasLayer) -> void:
	modal_team = _make_wz_panel(Color(0.04, 0.07, 0.13, 0.94), 10)
	modal_team.set_anchors_preset(Control.PRESET_CENTER)
	modal_team.offset_left = -200; modal_team.offset_right = 200; modal_team.offset_top = -105; modal_team.offset_bottom = 105
	modal_team.visible = false; canvas.add_child(modal_team)
	var vb = VBoxContainer.new(); vb.add_theme_constant_override("separation", 10); modal_team.add_child(vb)
	var tit = Label.new(); tit.text = " NOMBRE DEL EQUIPO"; tit.add_theme_color_override("font_color", Color("#38bdf8")); vb.add_child(tit)
	var te = LineEdit.new(); te.text = GameState.team_name; vb.add_child(te)
	var ok = _make_wz_btn("GUARDAR", Vector2(0, 34), Color(0.22, 0.74, 0.97, 0.35))
	ok.pressed.connect(func():
		if not te.text.strip_edges().is_empty(): GameState.team_name = te.text.strip_edges().to_upper().substr(0, 22); GameState.save_progress()
		_update_mode_desc(); modal_team.visible = false
	)
	vb.add_child(ok)

func _build_invite_modal(canvas: CanvasLayer) -> void:
	modal_invite = _make_wz_panel(Color(0.04, 0.07, 0.13, 0.94), 10)
	modal_invite.set_anchors_preset(Control.PRESET_CENTER)
	modal_invite.offset_left = -215; modal_invite.offset_right = 215; modal_invite.offset_top = -165; modal_invite.offset_bottom = 165
	modal_invite.visible = false; canvas.add_child(modal_invite)
	var vb = VBoxContainer.new(); vb.add_theme_constant_override("separation", 9); modal_invite.add_child(vb)
	var tr = HBoxContainer.new()
	var back = _make_wz_btn("< ATRÁS", Vector2(82, 28), Color(1, 1, 1, 0.1))
	back.pressed.connect(func(): modal_invite.visible = false)
	tr.add_child(back)
	var tit = Label.new(); tit.text = "   INVITAR POR ID"; tit.add_theme_color_override("font_color", Color("#38bdf8"))
	tr.add_child(tit); vb.add_child(tr)
	var idl = Label.new(); idl.text = "ID: " + GameState.room_code; idl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	idl.add_theme_font_size_override("font_size", 22); idl.add_theme_color_override("font_color", Color("#facc15")); vb.add_child(idl)
	var st = Label.new(); st.text = "Comparte el ID para jugar juntos"; st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; st.add_theme_font_size_override("font_size", 12); vb.add_child(st)
	var bc = _make_wz_btn(" COPIAR SOLO EL ID", Vector2(0, 34), Color(0.22, 0.74, 0.97, 0.25))
	bc.pressed.connect(func(): DisplayServer.clipboard_set(GameState.room_code); st.text = "[OK] ID copiado")
	vb.add_child(bc)
	var bwa = _make_wz_btn("CHAT ENVIAR POR WHATSAPP", Vector2(0, 36), Color(0.13, 0.72, 0.36, 0.36))
	bwa.pressed.connect(func(): OS.shell_open(GameState.get_whatsapp_invite_url()); st.text = "[OK] Abriendo WhatsApp...")
	vb.add_child(bwa)
	var jr = HBoxContainer.new(); var ji = LineEdit.new(); ji.placeholder_text = "Pegar ID..."; ji.size_flags_horizontal = Control.SIZE_EXPAND_FILL; jr.add_child(ji)
	var bj = _make_wz_btn("UNIRSE", Vector2(82, 30), Color(0.14, 0.62, 0.94, 0.55))
	bj.pressed.connect(func():
		var code = ji.text.strip_edges().to_upper()
		if code.is_empty(): return
		st.text = "Conectando a " + code + "..."
		var r = await FirebaseClient.join_room(code)
		if r["ok"]:
			idl.text = "ID: " + GameState.room_code
			var players = await FirebaseClient.fetch_room_players(GameState.room_code)
			var names: Array[String] = []
			for pl in players: names.append(str(pl["name"]))
			st.text = "[OK] En sala %s (%d jugadores: %s)" % [GameState.room_code, players.size(), ", ".join(names)]
		else:
			st.text = r["msg"]
	)
	jr.add_child(bj); vb.add_child(jr)
	# Registrar sala actual en Firestore al abrir el Lobby
	FirebaseClient.ensure_room_and_presence(GameState.room_code)

func _build_chat_drawer(canvas: CanvasLayer) -> void:
	chat_drawer = _make_wz_panel(Color(0.04, 0.07, 0.12, 0.86), 8)
	chat_drawer.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	chat_drawer.offset_left = -476; chat_drawer.offset_right = -18; chat_drawer.offset_top = -286; chat_drawer.offset_bottom = -72
	chat_drawer.visible = false; canvas.add_child(chat_drawer)
	var cv = VBoxContainer.new(); chat_drawer.add_child(cv)
	chat_log_lbl = RichTextLabel.new(); chat_log_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL; chat_log_lbl.scroll_following = true
	chat_log_lbl.add_theme_font_size_override("normal_font_size", 12); chat_log_lbl.text = "\n".join(GameState.chat_history); cv.add_child(chat_log_lbl)
	var ch = HBoxContainer.new()
	chat_input = LineEdit.new(); chat_input.placeholder_text = "Mensaje..."; chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_input.text_submitted.connect(_send_chat); ch.add_child(chat_input)
	var bs = _make_wz_btn("Enviar", Vector2(64, 28), Color(0.22, 0.74, 0.97, 0.30))
	bs.pressed.connect(func(): _send_chat(chat_input.text)); ch.add_child(bs); cv.add_child(ch)

func _send_chat(msg: String) -> void:
	var c = msg.strip_edges()
	if c.is_empty(): return
	GameState.chat_history.append("[%s] %s" % [GameState.player_name, c])
	chat_log_lbl.text = "\n".join(GameState.chat_history); chat_input.clear()
	FirebaseClient.send_room_chat(GameState.room_code, GameState.player_name, c)

func _on_track_changed(track_name: String, idx: int, total: int) -> void:
	if toast_music_lbl:
		toast_music_lbl.text = "MUSICA: %d/%d · %s" % [idx, total, track_name]
		toast_music.modulate.a = 1.0; toast_timer = 5.0

func _on_mic_changed(enabled: bool) -> void:
	if not btn_mic: return
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.75, 0.37, 0.45) if enabled else Color(0.85, 0.22, 0.22, 0.35)
	sb.border_color = Color(1, 1, 1, 0.20); sb.set_border_width_all(1); sb.set_corner_radius_all(5)
	btn_mic.add_theme_stylebox_override("normal", sb)

func _start_match() -> void:
	AudioManager.play_sfx("enter_chaos", 0.95, 1.05, -2.0)
	get_tree().change_scene_to_file("res://scenes/BogotaArena.tscn")

func _make_wz_panel(tint: Color, radius: int) -> PanelContainer:
	var p = PanelContainer.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = tint; sb.border_color = Color(1, 1, 1, 0.14); sb.set_border_width_all(1); sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12; sb.content_margin_right = 12; sb.content_margin_top = 8; sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	if glass_mat: p.material = glass_mat
	return p

func _make_wz_btn(txt: String, min_sz: Vector2, bg: Color) -> Button:
	var b = Button.new()
	b.text = txt; b.custom_minimum_size = min_sz
	b.add_theme_color_override("font_color", Color.WHITE); b.add_theme_font_size_override("font_size", 12)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = Color(1, 1, 1, 0.18); sb.set_border_width_all(1); sb.set_corner_radius_all(5)
	b.add_theme_stylebox_override("normal", sb)
	var sbh = sb.duplicate(); sbh.bg_color = bg.lightened(0.22); sbh.border_color = Color("#38bdf8")
	b.add_theme_stylebox_override("hover", sbh)
	return b

func _section_lbl(txt: String) -> Label:
	var l = Label.new(); l.text = txt; l.add_theme_font_size_override("font_size", 11); l.add_theme_color_override("font_color", Color("#94a3b8"))
	return l

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_M and not chat_input.has_focus(): AudioManager.toggle_mic()
		elif event.keycode == KEY_ESCAPE and current_screen != "JUGAR": _open_screen("JUGAR")
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging_hero = event.pressed and (current_screen in ["COMBATIENTE", "ARMAS", "PERFIL"])
	elif event is InputEventMouseMotion and dragging_hero:
		hero_rot_y += event.relative.x * 0.012

func _process(delta: float) -> void:
	t += delta
	if cam:
		cam.position = cam.position.lerp(cam_target_pos, delta * 5.0)
		cam_look_current = cam_look_current.lerp(cam_target_look, delta * 5.0)
		cam.look_at(cam_look_current)
	if hero_main:
		hero_main.rotation.y = (0.22 + sin(t * 0.9) * 0.08) if current_screen == "JUGAR" else hero_rot_y
	if hero_name_3d:
		hero_name_3d.position.y = 2.02 + sin(t * 2.4) * 0.03
	if mic_meter: mic_meter.value = AudioManager.mic_level
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0 and toast_music: toast_music.modulate.a = 0.42
	if lock_timer > 0.0:
		lock_timer -= delta
		if lock_timer <= 0.0 and lock_toast: lock_toast.visible = false
