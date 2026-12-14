extends Node3D

# CAOS COLOMBIA — BOGOTÁ 3D CÓMIC EXPANDIDA (BLOQUES 2 Y 3)
# - Conserva y expande el mapa actual KayKit City Builder + árboles frondosos y edificios Quaternius
# - Humanos 3D modulares proporcionados con armas reales en mano + Bosque Andino + Gran Lago sumergible visible
# - Balas con Raycast (no atraviesan muros), Silueta X-Ray tras edificios, Vuelo SOLO ganado (Ave / Caja Secreta)
# - Modos reales (Entrenamiento con bots / Libre / Equipos), Jefe Mecha Sorpresa al 50%, Victoria/Podio y Fichas CoD.

const CITY_BASE = "res://assets/city_3d/KayKit-City-Builder-Bits-1.0-main/addons/kaykit_city_builder_bits/Assets/gltf/"
const Q_BASE = "res://assets/quaternius/"
const TILE := 7.0
const BOUND_MIN_X := -84.0
const BOUND_MAX_X := 62.0
const BOUND_Z := 44.0
const LAKE_CENTER := Vector3(-56.0, 0.0, 22.0)
const LAKE_RADIUS := 15.5

var gltf_cache: Dictionary = {}
var sun: DirectionalLight3D
var env_res: Environment
var player: CharacterBody3D
var player_hero: HumanHero3D
var xray_marker: Label3D
var cam: Camera3D
var cam_yaw_deg: float = 45.0
var cam_pitch_deg: float = 34.0 # Inclinación vertical ajustable (mirar cielo o piso)
var ads_active: bool = false # Botón MIRA estilo Call of Duty Mobile (acerca cámara sobre el hombro)
var ads_blend: float = 0.0
var aim_world_pos: Vector3 = Vector3.ZERO
var aim_locked_enemy: bool = false
var aim_reticle: Node3D
var crosshair_ctrl: Control
var faded_occluder: Node3D = null
var touch_move_vec: Vector2 = Vector2.ZERO
var touch_firing: bool = false
var touch_jumping: bool = false
var joy_touch_id: int = -1
var cam_touch_id: int = -1
var joy_center_pos: Vector2 = Vector2(130, 565)
var joy_knob_offset: Vector2 = Vector2.ZERO
var joy_ctrl: Control
var is_mobile_perf: bool = false
var minimap_refresh_t: float = 0.0
var room_sync_t: float = 0.0
var connected_players: Array[Dictionary] = []
var squad_list_box: VBoxContainer
var squad_count_lbl: Label
var btn_ads_hud: Button

# Estado del jugador
var hp: float = 100.0
var max_hp: float = 100.0
var has_jetpack: bool = false # Vuelo NO regalado: se gana con Caja Secreta o Ave y se pierde al morir
var jetpack_fuel: float = 100.0
var oxygen: float = 100.0
var ammo: int = 30
var reserve_ammo: int = 120
var grenade_count: int = 3
var reload_timer: float = 0.0
var fire_cd: float = 0.0
var grenade_cd: float = 0.0
var dash_cd: float = 0.0
var vehicle_hit_cd: float = 0.0
var aura_active: bool = false
var aura_timer: float = 0.0
var aura_cd: float = 0.0
var in_water: bool = false
var bubble_cd: float = 0.0
var screen_shake: float = 0.0
var hitstop_timer: float = 0.0

# Marcador y Objetivo de Partida
var match_kills: int = 0
var match_deaths: int = 0
var current_streak: int = 0
var best_streak_match: int = 0
var match_crates: int = 0
var match_bosses: int = 0
var match_elapsed: float = 0.0
var match_over: bool = false

# Fusión animal 3D real
var active_fusion: String = ""
var fusion_timer: float = 0.0
var animal_actors: Array[Dictionary] = []
var fish_actors: Array[Dictionary] = []
var secret_crates: Array[Dictionary] = []
var ammo_drops: Array[Dictionary] = []

# Entidades del mundo
var vehicles: Array[Dictionary] = []
var traffic_lights: Array[Dictionary] = []
var traffic_cycle_t: float = 0.0
var ai_bots: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var grenades: Array[Dictionary] = []
var fx_root: Node3D

# Evento Sorpresa del Jefe Gigante (aparece una vez al 50% de la partida)
var boss_node: Node3D
var boss_anim: AnimationPlayer
var boss_shield_mesh: MeshInstance3D
var boss_active: bool = false
var boss_triggered: bool = false
var boss_hp: float = 650.0
var boss_max_hp: float = 650.0
var boss_atk_cd: float = 0.0
var boss_bomb_cd: float = 2.5
var boss_shield_active: bool = false
var boss_shield_timer: float = 0.0
var boss_shield_cd: float = 10.0

# HUD Warzone + Modales
var compass_lbl: Label
var score_lbl: Label
var boundary_lbl: Label
var boss_hud: PanelContainer
var boss_name_lbl: Label
var boss_bar: ProgressBar
var hp_bar: ProgressBar
var fuel_bar: ProgressBar
var oxy_bar: ProgressBar
var flight_lbl: Label
var ammo_lbl: Label
var btn_grenade_hud: Button
var btn_aura_hud: Button
var btn_reload_hud: Button
var btn_fusion_hud: Button
var weapon_lbl: Label
var killfeed_lbl: Label
var minimap_ctrl: Control
var minimap_vp: SubViewport
var minimap_cam: Camera3D
var minimap_zone_lbl: Label
var btn_mic_hud: Button
var underwater_tint: ColorRect
var modal_exit: Control
var modal_victory: Control
var chat_panel: Control
var chat_log: RichTextLabel
var chat_input: LineEdit

var killfeed_lines: Array[String] = []
var t: float = 0.0
var is_audit: bool = false

func _ready() -> void:
	var args = OS.get_cmdline_user_args() + OS.get_cmdline_args()
	is_audit = ("--audit-arena" in args)
	is_mobile_perf = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# Optimización térmica para celular (evita sobrecalentamiento en Android/iPhone):
	# 30 FPS estables + escala 3D 0.72x (reduce carga GPU ~48% manteniendo HUD nítido)
	if is_mobile_perf and not is_audit:
		Engine.max_fps = 30
		get_viewport().scaling_3d_scale = 0.72
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	else:
		Engine.max_fps = 60

	max_hp = 100.0 + (int(GameState.upgrades["shield_lvl"]) - 1) * 25.0
	hp = max_hp

	fx_root = Node3D.new()
	add_child(fx_root)

	_build_sky_and_lighting()
	_build_expanded_bogota()
	_build_andean_forest_and_lake()
	_spawn_player_and_camera()
	_spawn_3d_animals_and_crates()
	_spawn_ammo_pickups()
	_spawn_bogota_traffic()
	if GameState.match_mode == "ENTRENAMIENTO" or is_audit:
		_spawn_training_bots()
	_build_hud()

	AudioManager.mic_state_changed.connect(_on_mic_changed)
	if not is_audit:
		AudioManager.start_match_intro_then_ambient()
		_refresh_connected_players()
		var k_txt = "%d Bajas" % GameState.match_kill_limit if GameState.match_kill_limit > 0 else "Libre"
		var t_txt = "%d Min" % GameState.match_time_limit if GameState.match_time_limit > 0 else "Sin tiempo"
		_push_feed(" %s · %s · %s · [V] Aura · [R] Recargar · [G] Granada" % [GameState.match_mode, k_txt, t_txt])
		_push_feed(" ¡Cajas Secretas desplegadas! Sigue los haces dorados en el cielo para conseguir JETPACK.")
	else:
		# Captura 1: Ciudad ampliada + zoom cercano + árboles limpios + humano modular con rifle en mano
		player.position = Vector3(-2.0, 0.2, 6.0)
		cam.position = player.position + _iso_offset()
		cam.look_at(player.position + Vector3(0, 1.0, 0))
		await get_tree().create_timer(0.9).timeout
		var img1 = get_viewport().get_texture().get_image()
		if img1: img1.save_png("res://audit_map_city.png")

		# Captura 2: Bosque Andino ampliado con árboles reales + Lago orgánico + Aura Dragon Ball en vivo
		player.position = Vector3(-44.0, 0.2, -8.0)
		_activate_player_aura()
		cam_yaw_deg = 45.0
		await get_tree().create_timer(0.9).timeout
		var img2 = get_viewport().get_texture().get_image()
		if img2: img2.save_png("res://audit_map_nature.png")
		get_tree().quit()

func _iso_offset() -> Vector3:
	var y_rad = deg_to_rad(cam_yaw_deg)
	var base_pitch = clampf(cam_pitch_deg, 14.0, 56.0)
	var ads_pitch = clampf(base_pitch * 0.42, 9.0, 22.0)
	var p_rad = deg_to_rad(lerpf(base_pitch, ads_pitch, ads_blend))
	var dist = lerpf(18.0, 8.8, ads_blend)
	var horiz = cos(p_rad) * dist
	var vert = sin(p_rad) * dist
	var right_vec = Vector3(cos(y_rad), 0.0, -sin(y_rad)) * lerpf(0.0, 1.15, ads_blend)
	return Vector3(sin(y_rad) * horiz, vert, cos(y_rad) * horiz) + right_vec

func _build_sky_and_lighting() -> void:
	var env_node = WorldEnvironment.new()
	env_res = Environment.new()
	env_res.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#2e6db4")
	sky_mat.sky_horizon_color = Color("#f6bd7a")
	sky_mat.ground_bottom_color = Color("#26303c")
	sky_mat.ground_horizon_color = Color("#6e656a")
	sky.sky_material = sky_mat
	env_res.sky = sky
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env_res.ambient_light_energy = 1.05 if is_mobile_perf else 0.95
	# Desactivar Glow post-process y sombras pesadas en celular para bajar temperatura de GPU
	env_res.glow_enabled = not is_mobile_perf
	env_res.glow_intensity = 0.44
	env_res.glow_bloom = 0.18
	env_node.environment = env_res
	add_child(env_node)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 32, 0)
	sun.light_color = Color("#fff1d6")
	sun.light_energy = 1.45 if is_mobile_perf else 1.55
	sun.shadow_enabled = GameState.shadows_enabled and (not is_mobile_perf)
	sun.directional_shadow_max_distance = 140.0
	add_child(sun)

func _load_gltf(full_path: String) -> PackedScene:
	if not gltf_cache.has(full_path):
		gltf_cache[full_path] = load(full_path) if ResourceLoader.exists(full_path) else null
	return gltf_cache[full_path]

func _place_glb(full_path: String, pos: Vector3, rot_y_deg: float = 0.0, scl: float = 3.0, add_col: bool = true, tint: Color = Color.WHITE) -> Node3D:
	var packed = _load_gltf(full_path)
	if not packed: return null
	var inst = packed.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees.y = rot_y_deg
	inst.scale = Vector3.ONE * scl
	add_child(inst)
	if add_col or tint != Color.WHITE:
		_process_meshes(inst, add_col, tint)
	return inst

func _process_meshes(node: Node, add_col: bool, tint: Color) -> void:
	if node is MeshInstance3D:
		if add_col: node.create_trimesh_collision()
		if tint != Color.WHITE:
			var m = StandardMaterial3D.new()
			m.albedo_color = tint
			m.roughness = 0.45
			node.material_override = m
	for c in node.get_children():
		_process_meshes(c, add_col, tint)

func _make_double_sided(node: Node) -> void:
	if node is MeshInstance3D and node.mesh:
		for si in range(node.mesh.get_surface_count()):
			var mat = node.get_active_material(si)
			if mat is StandardMaterial3D:
				var m2 = mat.duplicate() as StandardMaterial3D
				m2.cull_mode = BaseMaterial3D.CULL_DISABLED
				node.set_surface_override_material(si, m2)
	for c in node.get_children():
		_make_double_sided(c)

func _build_expanded_bogota() -> void:
	# 1. Suelo urbano adoquinado amplio (X = -90..+68, Z = -50..+50)
	var floor_sb = StaticBody3D.new()
	floor_sb.position = Vector3(-11.0, -0.5, 0.0)
	var f_mi = MeshInstance3D.new()
	var f_bm = BoxMesh.new()
	f_bm.size = Vector3(166, 1.0, 106)
	f_mi.mesh = f_bm
	var f_mat = StandardMaterial3D.new()
	f_mat.albedo_color = Color("#c8bba4")
	f_mat.roughness = 0.9
	if ResourceLoader.exists("res://assets/kenney/platformer/Tiles/castleCenter.png"):
		f_mat.albedo_texture = load("res://assets/kenney/platformer/Tiles/castleCenter.png")
		f_mat.uv1_triplanar = true
		f_mat.uv1_scale = Vector3.ONE * 0.40
	f_mi.material_override = f_mat
	floor_sb.add_child(f_mi)
	var f_col = CollisionShape3D.new()
	var f_sh = BoxShape3D.new()
	f_sh.size = Vector3(166, 1.0, 106)
	f_col.shape = f_sh
	floor_sb.add_child(f_col)
	add_child(floor_sb)

	# 2. Red vial ampliada (+2 calles extra) 100% DENTRO de la zona urbana (X = -21..+56, Z = -35..+35)
	# JAMÁS cruza hacia el Bosque ni el Lago (X < -27)
	var v_roads = [-21.0, 21.0, 42.0, 56.0]
	var h_roads = [-35.0, -14.0, 14.0, 35.0]
	for ix in range(-3, 9):
		var x = ix * TILE
		for z in h_roads:
			if x in v_roads:
				_place_glb(CITY_BASE + "road_junction.gltf", Vector3(x, 0.02, z), 0.0, 3.5, false)
			elif ix == 0 or ix == 4:
				_place_glb(CITY_BASE + "road_straight_crossing.gltf", Vector3(x, 0.02, z), 90.0, 3.5, false)
			else:
				_place_glb(CITY_BASE + "road_straight.gltf", Vector3(x, 0.02, z), 90.0, 3.5, false)
	for iz in range(-5, 6):
		var z = iz * TILE
		if z in h_roads: continue
		for x in v_roads:
			_place_glb(CITY_BASE + "road_straight.gltf", Vector3(x, 0.02, z), 0.0, 3.5, false)

	# 3. Manzanas coherentes 100% KayKit City Builder (sin las 2 casas raras) + callejones y callejones sin salida
	var pool = ["building_A.gltf", "building_B.gltf", "building_C.gltf", "building_D.gltf", "building_E.gltf", "building_F.gltf", "building_G.gltf", "building_H.gltf"]
	var idx = 0
	# Manzana Norte (Z = -24.5) y Manzana Sur (Z = +24.5) entre calles -14/-35 y +14/+35
	for z_row in [-24.5, 24.5]:
		for bx in [-12.0, -3.5, 5.0, 13.5, 28.0, 35.5, 49.0]:
			if z_row > 0 and abs(bx + 3.5) < 1.0: continue # Entrada abierta a la plaza
			_place_glb(CITY_BASE + pool[idx % pool.size()], Vector3(bx, 0.0, z_row), 0.0 if z_row < 0 else 180.0, 3.7, true)
			idx += 1

	# Manzanas Este ampliadas (entre calles X=21, X=42 y X=56) formando callejones sin salida para ocultarse
	for bz in [-6.5, 6.5]:
		_place_glb(CITY_BASE + pool[idx % pool.size()], Vector3(31.5, 0.0, bz), -90.0, 3.8, true); idx += 1
		_place_glb(CITY_BASE + pool[idx % pool.size()], Vector3(49.0, 0.0, bz), -90.0, 3.8, true); idx += 1
	# Cierres traseros para crear callejones sin salida tácticos en el sector Este
	_place_glb(CITY_BASE + "building_C.gltf", Vector3(31.5, 0.0, 0.0), 180.0, 3.4, true)
	_place_glb(CITY_BASE + "dumpster.gltf", Vector3(35.0, 0.0, 0.0), 0.0, 2.5, true)
	_place_glb(CITY_BASE + "dumpster.gltf", Vector3(46.0, 0.0, -2.5), 90.0, 2.5, true)

	# 4. Plaza Central + Árboles andinos realistas con ramas y hojas individuales
	_place_glb(CITY_BASE + "base.gltf", Vector3(0, 0, 0), 0.0, 2.4, true)
	_place_glb(CITY_BASE + "watertower.gltf", Vector3(0, 0.4, 0), 0.0, 1.35, true)
	var leaf_trees = ["tree_andean_1.glb", "tree_andean_2.glb", "tree_andean_3.glb"]
	var street_trees = [
		Vector3(-13.5, 0, -8.5), Vector3(13.5, 0, -8.5), Vector3(-13.5, 0, 8.5), Vector3(13.5, 0, 8.5),
		Vector3(26.5, 0, -9.5), Vector3(26.5, 0, 9.5), Vector3(38.0, 0, 20.0), Vector3(38.0, 0, -20.0)
	]
	for i in range(street_trees.size()):
		var tr = _place_glb(Q_BASE + leaf_trees[i % leaf_trees.size()], street_trees[i], randf_range(0, 360), 1.05, false)
		if tr: _make_double_sided(tr)
		if i < 4:
			_place_glb(CITY_BASE + "streetlight.gltf", street_trees[i] + Vector3(2.0, 0, 0), 0.0, 2.6, false)
			_place_glb(CITY_BASE + "bench.gltf", street_trees[i] + Vector3(0, 0, 2.2), 0.0, 2.4, true)

	_place_glb(CITY_BASE + "trafficlight_A.gltf", Vector3(17.5, 0, -10.5), 180.0, 2.8, false)
	_place_glb(CITY_BASE + "trafficlight_B.gltf", Vector3(-17.5, 0, 10.5), 0.0, 2.8, false)
	_place_glb(CITY_BASE + "firehydrant.gltf", Vector3(-16.5, 0, -10.0), 0.0, 2.2, false)
	_build_functional_traffic_lights()

	# 5. Muro perimetral bonito de Bogotá (con pilares espaciados y franja dorada)
	_build_styled_perimeter_walls()

func _build_styled_perimeter_walls() -> void:
	var base_mat = StandardMaterial3D.new(); base_mat.albedo_color = Color("#334155"); base_mat.roughness = 0.8
	var trim_mat = StandardMaterial3D.new(); trim_mat.albedo_color = Color("#eab308"); trim_mat.roughness = 0.4
	var pillar_mat = StandardMaterial3D.new(); pillar_mat.albedo_color = Color("#1e293b"); pillar_mat.roughness = 0.7
	var cx = (BOUND_MIN_X + BOUND_MAX_X) * 0.5
	var w_x = (BOUND_MAX_X - BOUND_MIN_X) + 4.0
	var w_z = (BOUND_Z * 2.0) + 4.0

	var segs = [
		[Vector3(cx, 1.5, -BOUND_Z - 1.2), Vector3(w_x, 3.0, 1.4)],
		[Vector3(cx, 1.5, BOUND_Z + 1.2), Vector3(w_x, 3.0, 1.4)],
		[Vector3(BOUND_MIN_X - 1.2, 1.5, 0), Vector3(1.4, 3.0, w_z)],
		[Vector3(BOUND_MAX_X + 1.2, 1.5, 0), Vector3(1.4, 3.0, w_z)]
	]
	for s in segs:
		var sb = StaticBody3D.new(); sb.position = s[0]
		var mi = MeshInstance3D.new(); var bm = BoxMesh.new(); bm.size = s[1]
		mi.mesh = bm; mi.material_override = base_mat; sb.add_child(mi)
		# Franja dorada superior
		var tr = MeshInstance3D.new(); var tbm = BoxMesh.new()
		tbm.size = Vector3(s[1].x + 0.1, 0.35, s[1].z + 0.1)
		tr.mesh = tbm; tr.position = Vector3(0, 1.55, 0); tr.material_override = trim_mat; sb.add_child(tr)
		var cs = CollisionShape3D.new(); var sh = BoxShape3D.new(); sh.size = s[1]
		cs.shape = sh; sb.add_child(cs); add_child(sb)

	# Pilares cada 12 metros para acabado arquitectónico limpio
	var px = BOUND_MIN_X
	while px <= BOUND_MAX_X:
		for pz in [-BOUND_Z - 1.2, BOUND_Z + 1.2]:
			var pi = MeshInstance3D.new(); var pbm = BoxMesh.new(); pbm.size = Vector3(1.8, 4.0, 1.8)
			pi.mesh = pbm; pi.position = Vector3(px, 2.0, pz); pi.material_override = pillar_mat; add_child(pi)
		px += 12.0

func _build_andean_forest_and_lake() -> void:
	# === ZONA NATURAL AMPLIADA AL OESTE (X = -84 a -27.5 — CERO carreteras ni rocas en la vía!) ===
	var grass = MeshInstance3D.new()
	var gm = BoxMesh.new()
	gm.size = Vector3(57.0, 0.12, 87.0)
	grass.mesh = gm
	grass.position = Vector3(-56.0, 0.06, 0.0)
	var gmat = StandardMaterial3D.new()
	gmat.albedo_color = Color("#4d8b4a")
	gmat.roughness = 0.92
	grass.material_override = gmat
	add_child(grass)

	# Piedras de paso naturales desde la vía X=-21 hacia el Bosque y el Lago
	var pmat = StandardMaterial3D.new(); pmat.albedo_color = Color("#b59c78"); pmat.roughness = 0.95
	for si in range(7):
		var st = MeshInstance3D.new()
		var scm = CylinderMesh.new(); scm.top_radius = randf_range(1.0, 1.4); scm.bottom_radius = scm.top_radius + 0.1; scm.height = 0.12
		st.mesh = scm
		st.position = Vector3(-25.5 - si * 2.3, 0.08, sin(si * 0.6) * 0.8)
		st.material_override = pmat
		add_child(st)

	# 1. BOSQUE ANDINO AMPLIADO (X = -81..-32, Z = -40..-2) — Árboles reales con ramas y hojas individuales
	var tree_pool = ["tree_andean_1.glb", "tree_andean_2.glb", "tree_andean_3.glb"]
	var forest_spots = [
		Vector3(-34, 0.1, -36), Vector3(-44, 0.1, -37), Vector3(-56, 0.1, -35), Vector3(-68, 0.1, -36), Vector3(-78, 0.1, -32),
		Vector3(-36, 0.1, -25), Vector3(-48, 0.1, -26), Vector3(-60, 0.1, -24), Vector3(-72, 0.1, -25), Vector3(-80, 0.1, -18),
		Vector3(-34, 0.1, -15), Vector3(-45, 0.1, -13), Vector3(-57, 0.1, -12), Vector3(-69, 0.1, -14), Vector3(-79, 0.1, -6),
		Vector3(-38, 0.1, -6),  Vector3(-50, 0.1, -5),  Vector3(-64, 0.1, -4),  Vector3(-76, 0.1, 6),   Vector3(-78, 0.1, 20),
		Vector3(-76, 0.1, 34),  Vector3(-34, 0.1, 36)
	]
	for i in range(forest_spots.size()):
		var tr = _place_glb(Q_BASE + tree_pool[i % tree_pool.size()], forest_spots[i], randf_range(0, 360), randf_range(1.05, 1.45), false)
		if tr: _make_double_sided(tr)
		var bsh = _place_glb(Q_BASE + "bush_andean.glb", forest_spots[i] + Vector3(2.3, 0, 1.4), randf_range(0, 360), randf_range(0.85, 1.25), false)
		if bsh: _make_double_sided(bsh)
	for rpos in [Vector3(-40, 0.1, -30), Vector3(-54, 0.1, -19), Vector3(-66, 0.1, -20), Vector3(-74, 0.1, -10), Vector3(-42, 0.1, -9)]:
		_place_glb(Q_BASE + "Rock_Moss_1.glb", rpos, randf_range(0, 360), 1.35, true)

	var f_lbl = Label3D.new()
	f_lbl.text = " BOSQUE ANDINO"
	f_lbl.font_size = 38; f_lbl.outline_size = 8; f_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	f_lbl.position = Vector3(-56.0, 5.5, -22.0)
	add_child(f_lbl)

	# 2. GRAN LAGO ORGÁNICO CON CHARQUITOS LATERALES, ISLOTE, PECES Y PLANTAS ACUÁTICAS
	var water_mat: ShaderMaterial = null
	if ResourceLoader.exists("res://shaders/water_lake.gdshader"):
		water_mat = ShaderMaterial.new()
		water_mat.shader = load("res://shaders/water_lake.gdshader")
	var water_surf = MeshInstance3D.new()
	var wpm = PlaneMesh.new()
	wpm.size = Vector2(LAKE_RADIUS * 2.15, LAKE_RADIUS * 2.15)
	wpm.subdivide_width = 32; wpm.subdivide_depth = 32
	water_surf.mesh = wpm
	water_surf.position = Vector3(LAKE_CENTER.x, 0.28, LAKE_CENTER.z)
	if water_mat: water_surf.material_override = water_mat
	add_child(water_surf)

	# 3 charquitos naturales derivados en los laterales del lago
	for puddle in [
		[LAKE_CENTER + Vector3(13.5, 0.25, -7.5), 9.5],
		[LAKE_CENTER + Vector3(-12.5, 0.25, -9.0), 8.5],
		[LAKE_CENTER + Vector3(11.0, 0.25, 11.5), 9.0]
	]:
		var pm = MeshInstance3D.new()
		var ppm = PlaneMesh.new(); ppm.size = Vector2(puddle[1], puddle[1])
		pm.mesh = ppm; pm.position = puddle[0]
		if water_mat: pm.material_override = water_mat
		add_child(pm)

	# Pequeño islote natural en el centro del lago con rocas, arbustos reales y un árbol
	var isl = MeshInstance3D.new()
	var icm = CylinderMesh.new(); icm.top_radius = 3.2; icm.bottom_radius = 4.2; icm.height = 0.55
	isl.mesh = icm; isl.position = Vector3(LAKE_CENTER.x, 0.30, LAKE_CENTER.z)
	var imat = StandardMaterial3D.new(); imat.albedo_color = Color("#5a9a4f"); imat.roughness = 0.9
	isl.material_override = imat; add_child(isl)
	_place_glb(Q_BASE + "Rock_Moss_1.glb", LAKE_CENTER + Vector3(1.5, 0.45, 0.8), 25.0, 1.3, false)
	_place_glb(Q_BASE + "Rock_Moss_1.glb", LAKE_CENTER + Vector3(-1.4, 0.42, -1.0), 140.0, 1.0, false)
	var isl_b = _place_glb(Q_BASE + "bush_andean.glb", LAKE_CENTER + Vector3(-0.6, 0.48, 1.3), 0.0, 1.0, false)
	if isl_b: _make_double_sided(isl_b)
	var isl_tree = _place_glb(Q_BASE + "tree_andean_2.glb", LAKE_CENTER + Vector3(0.2, 0.52, -0.3), 40.0, 0.95, false)
	if isl_tree: _make_double_sided(isl_tree)

	# Cardumen de 10 pececitos decorativos 3D nadando alrededor del lago y del Delfín Rosado
	for fi in range(10):
		var fm = _place_glb(Q_BASE + "fish_3d.glb", LAKE_CENTER + Vector3(5.0, 0.38, 0.0), 0.0, randf_range(0.65, 1.05), false)
		if fm:
			fish_actors.append({
				"node": fm, "radius": randf_range(4.8, 11.2),
				"speed": randf_range(0.55, 1.15) * (1.0 if fi % 2 == 0 else -1.0),
				"phase": randf_range(0.0, TAU)
			})

	# Plantas acuáticas / nenúfares flotando en la superficie + más rocas y arbustos en la orilla
	var pad_mat = StandardMaterial3D.new(); pad_mat.albedo_color = Color("#2f855a"); pad_mat.roughness = 0.7
	for k in range(14):
		var ang = (TAU / 14.0) * k
		var lx = LAKE_CENTER.x + cos(ang) * randf_range(5.2, 11.0)
		var lz = LAKE_CENTER.z + sin(ang) * randf_range(5.2, 11.0)
		var pad = MeshInstance3D.new()
		var pcm = CylinderMesh.new(); pcm.top_radius = randf_range(0.55, 0.95); pcm.bottom_radius = pcm.top_radius; pcm.height = 0.06
		pad.mesh = pcm; pad.position = Vector3(lx, 0.34, lz); pad.material_override = pad_mat; add_child(pad)

	for k in range(15):
		var ang = (TAU / 15.0) * k
		var rx = LAKE_CENTER.x + cos(ang) * (LAKE_RADIUS * 0.92)
		var rz = LAKE_CENTER.z + sin(ang) * (LAKE_RADIUS * 0.92)
		if rx < -30.5:
			_place_glb(Q_BASE + "Rock_Moss_1.glb", Vector3(rx, 0.1, rz), rad_to_deg(ang), randf_range(1.0, 1.65), false)
			if k % 2 == 0:
				var sb = _place_glb(Q_BASE + "bush_andean.glb", Vector3(rx + cos(ang) * 1.4, 0.1, rz + sin(ang) * 1.4), randf_range(0, 360), 1.05, false)
				if sb: _make_double_sided(sb)

	var l_lbl = Label3D.new()
	l_lbl.text = " GRAN LAGO ANDINO"
	l_lbl.font_size = 38; l_lbl.outline_size = 8; l_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l_lbl.position = Vector3(LAKE_CENTER.x, 4.4, LAKE_CENTER.z)
	add_child(l_lbl)

func _spawn_player_and_camera() -> void:
	player = CharacterBody3D.new()
	player.position = Vector3(0.0, 0.4, 6.0)
	var cs = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.75
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	player.add_child(cs)

	player_hero = HumanHero3D.new()
	player.add_child(player_hero)
	var w = GameState.get_selected_weapon()
	player_hero.apply_modular_loadout(GameState.customization, w["glb"])

	# Marcador X-Ray visible a través de edificios cuando uno te tapa
	xray_marker = Label3D.new()
	xray_marker.text = "v " + GameState.player_name
	xray_marker.font_size = 34
	xray_marker.outline_size = 8
	xray_marker.modulate = Color("#38bdf8")
	xray_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	xray_marker.no_depth_test = true
	xray_marker.position = Vector3(0, 2.35, 0)
	xray_marker.visible = false
	player.add_child(xray_marker)
	add_child(player)

	cam = Camera3D.new()
	cam.fov = 34.0
	cam.position = player.position + _iso_offset()
	add_child(cam)
	cam.look_at(player.position + Vector3(0, 1.0, 0))

	# En PC usamos el shader cómic full-screen; en móvil/web lo omitimos para 60 FPS fluidos sin trabar la GPU!
	var is_mobile_or_web = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web")
	if not is_mobile_or_web and ResourceLoader.exists("res://shaders/comic_outline.gdshader"):
		var quad = MeshInstance3D.new()
		var qm = QuadMesh.new()
		qm.flip_faces = true
		qm.size = Vector2(2.0, 2.0)
		quad.mesh = qm
		quad.extra_cull_margin = 16384.0
		var smat = ShaderMaterial.new()
		smat.shader = load("res://shaders/comic_outline.gdshader")
		smat.render_priority = -10 # Dibuja bordes cómic ANTES de partículas (Aura Dragon Ball, humo y haces brillan encima!)
		quad.material_override = smat
		cam.add_child(quad)

	# Mira táctica de punto preciso (adiós "bolita" — ahora es un puntico rojo/dorado con cruz fina!)
	aim_reticle = Node3D.new()
	var dot = MeshInstance3D.new()
	var dsm = SphereMesh.new(); dsm.radius = 0.09
	dot.mesh = dsm; dot.material_override = _emissive(Color("#ef4444"), 4.2)
	aim_reticle.add_child(dot)
	for axis in [Vector3(0.55, 0.03, 0.04), Vector3(0.04, 0.03, 0.55)]:
		var bar = MeshInstance3D.new()
		var bbm = BoxMesh.new(); bbm.size = axis
		bar.mesh = bbm; bar.material_override = _emissive(Color("#facc15"), 3.2)
		aim_reticle.add_child(bar)
	add_child(aim_reticle)

func _spawn_3d_animals_and_crates() -> void:
	# 1. Animales 3D REALES a TAMAÑO PROPORCIONAL AL HUMANO, semiescondidos en el Bosque y Gran Lago
	var specs = [
		{"id": "condor", "name": " AVE ANDINA (VUELO)", "pos": Vector3(-52.0, 0.15, -28.0), "glb": Q_BASE + "animal_condor_stag.glb", "col": Color("#facc15"), "scl": 0.42},
		{"id": "jaguar", "name": " JAGUAR TURBO", "pos": Vector3(-60.0, 0.15, -16.0), "glb": Q_BASE + "animal_jaguar.glb", "col": Color("#f97316"), "scl": 0.44},
		{"id": "oso", "name": " OSO DE ANTEOJOS", "pos": Vector3(-42.0, 0.15, -18.0), "glb": Q_BASE + "animal_oso.glb", "col": Color("#ef4444"), "scl": 0.45},
		{"id": "delfin", "name": " DELFÍN ROSADO", "pos": Vector3(LAKE_CENTER.x + 2.0, 0.55, LAKE_CENTER.z), "glb": Q_BASE + "animal_delfin.glb", "col": Color("#f472b6"), "scl": 0.30}
	]
	for sp in specs:
		var root = Node3D.new()
		root.position = sp["pos"]
		var mdl = _place_glb(sp["glb"], Vector3.ZERO, 0.0, sp["scl"], false, sp["col"] if sp["id"] == "delfin" else Color.WHITE)
		if mdl: mdl.reparent(root, false)
		var lbl = Label3D.new()
		lbl.text = "[F] " + sp["name"]
		lbl.font_size = 22; lbl.outline_size = 6
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0, 1.5, 0)
		root.add_child(lbl)
		add_child(root)
		var anim_a = _find_anim_in(root)
		if anim_a:
			for an in anim_a.get_animation_list():
				if "walk" in an.to_lower() or "gallop" in an.to_lower() or "run" in an.to_lower():
					anim_a.get_animation(an).loop_mode = Animation.LOOP_LINEAR
					anim_a.play(an); break
		animal_actors.append({
			"id": sp["id"], "name": sp["name"], "node": root, "home": sp["pos"],
			"target": sp["pos"] + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))
		})

	# 2. Cajas Secretas destructibles con HAZ DE LUZ DORADO hacia el cielo (al romperlas sueltan JETPACK!)
	var crate_pos = [Vector3(-8.5, 0.0, 7.5), Vector3(11.5, 0.0, -7.5), Vector3(16.0, 0.0, 17.0), Vector3(-26.0, 0.0, 2.0)]
	for cp in crate_pos:
		var root = Node3D.new()
		root.position = cp
		var box = _place_glb(CITY_BASE + "box_A.gltf", Vector3.ZERO, 20.0, 3.2, true)
		if box: box.reparent(root, false)
		# Haz de luz vertical dorado para ubicar las Cajas Secretas desde lejos
		var beam = MeshInstance3D.new()
		var bcm = CylinderMesh.new(); bcm.top_radius = 0.14; bcm.bottom_radius = 0.42; bcm.height = 18.0
		beam.mesh = bcm
		beam.position = Vector3(0, 9.2, 0)
		var bmat = StandardMaterial3D.new()
		bmat.albedo_color = Color(1.0, 0.85, 0.25, 0.24)
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bmat.emission_enabled = true; bmat.emission = Color("#facc15"); bmat.emission_energy_multiplier = 2.6
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.render_priority = 8
		beam.material_override = bmat
		root.add_child(beam)
		var lbl = Label3D.new()
		lbl.text = " CAJA SECRETA\n(Rómpela -> JETPACK)"
		lbl.font_size = 24; lbl.outline_size = 6
		lbl.modulate = Color("#fde047")
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0, 2.25, 0)
		root.add_child(lbl)
		add_child(root)
		secret_crates.append({"node": root, "hp": 65.0})

func _spawn_ammo_pickups() -> void:
	var spots = [Vector3(-4.0, 0.0, -8.0), Vector3(16.0, 0.0, 4.0), Vector3(32.0, 0.0, -16.0), Vector3(-30.0, 0.0, -12.0)]
	for sp in spots:
		_spawn_ammo_drop_at(sp, true)

func _spawn_ammo_drop_at(pos: Vector3, from_sky: bool = true) -> void:
	var root = Node3D.new()
	var start_y = 11.5 if from_sky else 0.05
	root.position = Vector3(pos.x, start_y, pos.z)

	# Caja militar táctica 3D real (modelada en Blender)
	var crate_mdl = _place_glb(Q_BASE + "ammo_crate_3d.glb", Vector3.ZERO, 0.0, 1.05, false)
	if crate_mdl: crate_mdl.reparent(root, false)

	# Paracaídas chiquito 3D estilo Call of Duty Mobile (se quita al aterrizar!)
	var chute_mdl: Node3D = null
	if from_sky:
		chute_mdl = _place_glb(Q_BASE + "parachute_3d.glb", Vector3.ZERO, 0.0, 0.95, false)
		if chute_mdl: chute_mdl.reparent(root, false)

	# Columna de humo de bengala (se activa al tocar tierra, igual que Supply Drop de CoD Mobile!)
	var smoke = CPUParticles3D.new()
	smoke.emitting = not from_sky
	smoke.amount = 24
	smoke.lifetime = 2.2
	smoke.direction = Vector3(0.15, 1.0, 0.08)
	smoke.spread = 18.0
	smoke.gravity = Vector3(0, 1.4, 0)
	smoke.initial_velocity_min = 1.6
	smoke.initial_velocity_max = 3.0
	var sm_m = SphereMesh.new(); sm_m.radius = 0.28
	var sm_mat = StandardMaterial3D.new()
	sm_mat.albedo_color = Color(0.55, 0.95, 0.65, 0.38)
	sm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm_mat.emission_enabled = true; sm_mat.emission = Color("#4ade80"); sm_mat.emission_energy_multiplier = 1.2
	sm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm_mat.render_priority = 10
	smoke.mesh = sm_m; smoke.material_override = sm_mat
	smoke.position = Vector3(0, 0.8, 0)
	root.add_child(smoke)

	var lbl = Label3D.new()
	lbl.text = " SUMINISTRO +60 BALAS"
	lbl.font_size = 20; lbl.outline_size = 5; lbl.modulate = Color("#86efac")
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lbl.position = Vector3(0, 1.35, 0)
	root.add_child(lbl)
	add_child(root)
	ammo_drops.append({"node": root, "chute": chute_mdl, "smoke": smoke, "falling": from_sky})

func _build_functional_traffic_lights() -> void:
	# Luces reales Verde/Amarillo/Rojo montadas DIRECTAMENTE sobre los semáforos bonitos (trafficlight_A.gltf) — cero palos feos!
	var intersections = [
		Vector3(-21.0, 0, -14.0), Vector3(21.0, 0, -14.0), Vector3(42.0, 0, -14.0),
		Vector3(-21.0, 0, 14.0),  Vector3(21.0, 0, 14.0),  Vector3(42.0, 0, 14.0)
	]
	for inter in intersections:
		_place_glb(CITY_BASE + "trafficlight_A.gltf", inter + Vector3(3.6, 0.0, 3.6), 180.0, 2.7, false)
		_place_glb(CITY_BASE + "trafficlight_B.gltf", inter + Vector3(-3.6, 0.0, -3.6), 0.0, 2.7, false)

		var bm = SphereMesh.new(); bm.radius = 0.24
		var bulb_ew = MeshInstance3D.new()
		bulb_ew.mesh = bm; bulb_ew.position = inter + Vector3(3.6, 3.65, 3.6)
		var mat_ew = _emissive(Color("#22c55e"), 4.2)
		bulb_ew.material_override = mat_ew; add_child(bulb_ew)

		var bulb_ns = MeshInstance3D.new()
		bulb_ns.mesh = bm; bulb_ns.position = inter + Vector3(-3.6, 3.65, -3.6)
		var mat_ns = _emissive(Color("#ef4444"), 4.2)
		bulb_ns.material_override = mat_ns; add_child(bulb_ns)

		traffic_lights.append({"pos": inter, "mat_ew": mat_ew, "mat_ns": mat_ns})

func _spawn_bogota_traffic() -> void:
	# 1. DOS TransMilenios 3D en carriles SEPARADOS (derecha de la vía) por la Av. Caracas (Z = -14)
	# Este (+X) va por Z = -12.45; Oeste (-X) va por Z = -15.55 — JAMÁS chocan de frente!
	var tm_configs = [
		[Vector3(-12.0, 0.04, -12.45), -90.0, Vector3(1, 0, 0), " TRANSMILENIO · SUR->NORTE"],
		[Vector3(44.0, 0.04, -15.55), 90.0, Vector3(-1, 0, 0), " TRANSMILENIO · NORTE->SUR"]
	]
	for tmc in tm_configs:
		var tm_root = Node3D.new()
		tm_root.position = tmc[0]
		var tm_mdl = _place_glb(Q_BASE + "transmilenio_3d.glb", Vector3.ZERO, tmc[1], 0.84, false)
		if tm_mdl: tm_mdl.reparent(tm_root, false)
		var tm_sb = StaticBody3D.new()
		var cs = CollisionShape3D.new()
		var sh = BoxShape3D.new(); sh.size = Vector3(10.8, 2.8, 2.2)
		cs.shape = sh; cs.position = Vector3(0, 1.4, 0)
		tm_sb.add_child(cs); tm_root.add_child(tm_sb)
		var tl = Label3D.new()
		tl.text = tmc[3]
		tl.font_size = 24; tl.outline_size = 6; tl.modulate = Color("#fde047")
		tl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; tl.position = Vector3(0, 3.6, 0)
		tm_root.add_child(tl)
		add_child(tm_root)
		vehicles.append({
			"node": tm_root, "dir": tmc[2], "speed": 5.8, "cur_speed": 5.8,
			"road_coord": -14.0, "is_transmi": true, "can_turn": false, "turn_cd": 0.0, "is_moto": false
		})

	# 2. Carros clavados a su vía vehicular exacta (road_coord) + carril derecho (±1.35m) — IMPOSIBLE pisar plaza ni casas!
	var car_specs = [
		["car_taxi.gltf", Vector3(28.0, 0.36, 14.0 - 1.35), Vector3(-1, 0, 0), 7.4, 14.0],
		["car_taxi.gltf", Vector3(-6.0, 0.36, 35.0 + 1.35), Vector3(1, 0, 0), 7.0, 35.0],
		["car_police.gltf", Vector3(44.0, 0.36, -35.0 - 1.35), Vector3(-1, 0, 0), 8.2, -35.0],
		["car_sedan.gltf", Vector3(4.0, 0.36, 14.0 + 1.35), Vector3(1, 0, 0), 6.9, 14.0],
		["car_hatchback.gltf", Vector3(18.0, 0.36, -35.0 + 1.35), Vector3(1, 0, 0), 6.8, -35.0],
		["car_stationwagon.gltf", Vector3(21.0 - 1.35, 0.36, -2.0), Vector3(0, 0, 1), 7.0, 21.0],
		["car_sedan.gltf", Vector3(42.0 + 1.35, 0.36, 22.0), Vector3(0, 0, -1), 7.2, 42.0]
	]
	for sp in car_specs:
		var c = _place_glb(CITY_BASE + sp[0], sp[1], 0.0, 2.25, false)
		if c:
			var d: Vector3 = sp[2]
			c.rotation.y = atan2(d.x, d.z)
			vehicles.append({
				"node": c, "dir": d, "speed": sp[3], "cur_speed": sp[3],
				"road_coord": float(sp[4]), "is_transmi": false, "can_turn": true, "turn_cd": 1.0, "is_moto": false
			})

	# 3. Motos urbanas 3D clavadas a vías pavimentadas internas (cero zona verde, cero motos quietas!)
	var moto_specs = [
		[Vector3(21.0 + 1.25, 0.04, 4.0), Vector3(0, 0, -1), 9.2, 21.0],
		[Vector3(32.0, 0.04, 14.0 + 1.25), Vector3(1, 0, 0), 9.6, 14.0],
		[Vector3(42.0 - 1.25, 0.04, -22.0), Vector3(0, 0, 1), 9.4, 42.0]
	]
	for ms in moto_specs:
		var m = _place_glb(Q_BASE + "moto_3d.glb", ms[0], 0.0, 1.05, false)
		if m:
			var d: Vector3 = ms[1]
			m.rotation.y = atan2(d.x, d.z) + PI
			vehicles.append({
				"node": m, "dir": d, "speed": ms[2], "cur_speed": ms[2],
				"road_coord": float(ms[3]), "is_transmi": false, "can_turn": true, "turn_cd": 1.0, "is_moto": true
			})

func _spawn_training_bots() -> void:
	# Bots humanos solo en modo ENTRENAMIENTO para practicar puntería y eliminaciones
	var names = ["Bot_Alpha", "Bot_Bravo", "Bot_Delta", "Bot_Omega"]
	var positions = [Vector3(-9, 0.1, -6), Vector3(10, 0.1, -6), Vector3(12, 0.1, 8), Vector3(-10, 0.1, 8)]
	for i in range(4):
		var body = Node3D.new()
		body.position = positions[i]
		var hero = HumanHero3D.new()
		body.add_child(hero)
		hero.apply_modular_loadout({
			"head_idx": (i + 1) % GameState.outfit_catalog.size(),
			"body_idx": (i + 2) % GameState.outfit_catalog.size(),
			"legs_idx": i % GameState.outfit_catalog.size(),
			"feet_idx": 0,
			"back_accessory": "Mochila Táctica", "head_accessory": "Ninguno",
			"torso_color": Color("#dc2626"), "legs_color": Color("#1e293b"),
			"hair_color": Color("#f97316"), "weapon_color": Color("#1e293b"), "aura_color": Color("#ef4444")
		}, Q_BASE + "gun_m4_grip.glb")
		hero.play_anim("Run_Shoot")
		var lbl = Label3D.new()
		lbl.text = "%s [100 HP]" % names[i]
		lbl.font_size = 24; lbl.outline_size = 6; lbl.modulate = Color("#f87171")
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lbl.position = Vector3(0, 2.15, 0)
		body.add_child(lbl)
		add_child(body)
		ai_bots.append({
			"name": names[i], "node": body, "hero": hero, "lbl": lbl, "hp": 100.0,
			"fire_cd": randf_range(1.2, 2.5), "radar_timer": 0.0,
			"target": Vector3(randf_range(-16, 16), 0.1, randf_range(-10, 10))
		})

func _spawn_surprise_boss() -> void:
	if boss_triggered: return
	boss_triggered = true
	boss_active = true
	boss_hp = 650.0
	boss_max_hp = 650.0

	boss_node = Node3D.new()
	boss_node.position = Vector3(16.0, 0.0, -8.0)
	var mech = _place_glb(Q_BASE + "boss_mech.glb", Vector3.ZERO, 0.0, 1.35, false)
	if mech:
		mech.reparent(boss_node, false)
		boss_anim = _find_anim_in(mech)
		if boss_anim:
			var chosen = ""
			for aname in boss_anim.get_animation_list():
				var low = aname.to_lower()
				if "walk" in low or "run" in low:
					chosen = aname; break
			if chosen.is_empty() and boss_anim.get_animation_list().size() > 0:
				chosen = boss_anim.get_animation_list()[0]
			if not chosen.is_empty():
				boss_anim.get_animation(chosen).loop_mode = Animation.LOOP_LINEAR
				boss_anim.play(chosen)
	var bl = OmniLight3D.new()
	bl.light_color = Color("#ef4444"); bl.light_energy = 4.5; bl.omni_range = 14.0
	bl.position = Vector3(0, 3.2, 0)
	boss_node.add_child(bl)

	# Escudo de energía azul 3D temporal del Coloso (reduce daño 80% mientras está activo!)
	boss_shield_mesh = MeshInstance3D.new()
	var ssm = SphereMesh.new(); ssm.radius = 3.4
	boss_shield_mesh.mesh = ssm; boss_shield_mesh.position = Vector3(0, 2.5, 0)
	var ssmat = StandardMaterial3D.new()
	ssmat.albedo_color = Color(0.18, 0.72, 1.0, 0.28)
	ssmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ssmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ssmat.emission_enabled = true; ssmat.emission = Color("#38bdf8"); ssmat.emission_energy_multiplier = 2.8
	ssmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ssmat.render_priority = 11
	boss_shield_mesh.material_override = ssmat
	boss_shield_mesh.visible = false
	boss_node.add_child(boss_shield_mesh)
	add_child(boss_node)

	# Cambio dramático de iluminación al llegar el Evento Sorpresa del Jefe
	if sun: sun.light_color = Color("#fca5a5")
	AudioManager.play_sfx("boss_roar", 0.90, 0.98, -2.0)
	_push_feed(" ¡EVENTO SORPRESA! Apareció %s — ¡Derrótalo por Núcleo de Poder + Fichas!" % GameState.boss_nickname)
	if boss_hud: boss_hud.visible = true

func _find_anim_in(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n
	for c in n.get_children():
		var f = _find_anim_in(c)
		if f: return f
	return null

func _build_hud() -> void:
	var canvas = CanvasLayer.new()
	add_child(canvas)

	underwater_tint = ColorRect.new()
	underwater_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	underwater_tint.color = Color(0.02, 0.36, 0.62, 0.28)
	underwater_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	underwater_tint.visible = false
	canvas.add_child(underwater_tint)

	# === HUD MONOCROMÁTICO ESTILO CALL OF DUTY MOBILE ===
	# 0. Retícula central fija en pantalla (Crosshair CoD Mobile — muestra exactamente a dónde apuntas!)
	crosshair_ctrl = Control.new()
	crosshair_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	crosshair_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair_ctrl.draw.connect(_draw_center_crosshair)
	canvas.add_child(crosshair_ctrl)

	# 1. Arriba-Izquierda: Lista escalable de jugadores conectados estilo CoD Mobile (1..4 + "+N más")
	var tl = _hud_panel(Color(0.04, 0.06, 0.09, 0.56), 8)
	tl.position = Vector2(14, 12)
	tl.custom_minimum_size = Vector2(246, 0)
	canvas.add_child(tl)
	var tl_v = VBoxContainer.new()
	tl_v.add_theme_constant_override("separation", 4)
	tl.add_child(tl_v)

	var top_bar_btns = HBoxContainer.new()
	top_bar_btns.add_theme_constant_override("separation", 5)
	squad_count_lbl = Label.new()
	squad_count_lbl.text = "EN SALA: 1"
	squad_count_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	squad_count_lbl.add_theme_font_size_override("font_size", 12)
	squad_count_lbl.add_theme_color_override("font_color", Color("#facc15"))
	top_bar_btns.add_child(squad_count_lbl)
	btn_mic_hud = _hud_btn("MIC", Vector2(46, 24), Color(0.06, 0.08, 0.12, 0.65))
	btn_mic_hud.pressed.connect(func(): AudioManager.toggle_mic())
	top_bar_btns.add_child(btn_mic_hud)
	tl_v.add_child(top_bar_btns)

	# Fila principal del jugador local (#1) + lista dinámica de conectados
	var me_row = HBoxContainer.new()
	me_row.add_theme_constant_override("separation", 6)
	var b1 = Label.new()
	b1.text = " 1 "
	b1.add_theme_font_size_override("font_size", 11)
	b1.add_theme_color_override("font_color", Color("#0f172a"))
	var b1_sb = StyleBoxFlat.new(); b1_sb.bg_color = Color("#facc15"); b1_sb.set_corner_radius_all(3)
	b1.add_theme_stylebox_override("normal", b1_sb)
	me_row.add_child(b1)
	var pl = Label.new()
	pl.text = GameState.player_name
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pl.add_theme_font_size_override("font_size", 13)
	pl.add_theme_color_override("font_color", Color("#f8fafc"))
	me_row.add_child(pl)
	tl_v.add_child(me_row)

	hp_bar = _styled_bar(Color("#f8fafc"), 7)
	hp_bar.max_value = max_hp; hp_bar.value = hp
	tl_v.add_child(hp_bar)

	squad_list_box = VBoxContainer.new()
	squad_list_box.add_theme_constant_override("separation", 3)
	tl_v.add_child(squad_list_box)

	fuel_bar = _styled_bar(Color("#38bdf8"), 5)
	fuel_bar.max_value = 100.0; fuel_bar.value = 100.0
	fuel_bar.visible = false
	tl_v.add_child(fuel_bar)
	oxy_bar = _styled_bar(Color("#06b6d4"), 5)
	oxy_bar.max_value = 100.0; oxy_bar.value = 100.0
	oxy_bar.visible = false
	tl_v.add_child(oxy_bar)

	flight_lbl = Label.new()
	flight_lbl.text = "Vuelo: Rompe Caja o captura Ave"
	flight_lbl.add_theme_font_size_override("font_size", 10)
	flight_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	tl_v.add_child(flight_lbl)

	var util_row = HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 5)
	var btn_back = _hud_btn("SALIR", Vector2(64, 26), Color(0.06, 0.08, 0.12, 0.60))
	btn_back.pressed.connect(func(): modal_exit.visible = true)
	var btn_mute = _hud_btn("MUDO" if AudioManager.music_muted else "AUDIO", Vector2(62, 26), Color(0.06, 0.08, 0.12, 0.60))
	btn_mute.pressed.connect(func():
		var m = AudioManager.toggle_mute()
		btn_mute.text = "MUDO" if m else "AUDIO"
	)
	var btn_chat_hud = _hud_btn("CHAT", Vector2(58, 26), Color(0.06, 0.08, 0.12, 0.60))
	btn_chat_hud.pressed.connect(func(): chat_panel.visible = not chat_panel.visible)
	util_row.add_child(btn_back); util_row.add_child(btn_mute); util_row.add_child(btn_chat_hud)
	tl_v.add_child(util_row)

	# 2. Arriba-Centro: Brújula horizontal estilo Warzone + Marcador + Jefe Sorpresa + Muro
	var top_c = VBoxContainer.new()
	top_c.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_c.offset_left = 320; top_c.offset_right = -320; top_c.offset_top = 8; top_c.offset_bottom = 140
	top_c.add_theme_constant_override("separation", 4)
	top_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(top_c)

	compass_lbl = Label.new()
	compass_lbl.text = "W  ·  285  ·  NW  ·  330  ·  N  ·  030  ·  NE"
	compass_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compass_lbl.add_theme_font_size_override("font_size", 12)
	compass_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 0.90))
	top_c.add_child(compass_lbl)

	var s_pill = _hud_panel(Color(0.05, 0.07, 0.11, 0.62), 6)
	top_c.add_child(s_pill)
	score_lbl = Label.new()
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_lbl.add_theme_font_size_override("font_size", 12)
	score_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
	s_pill.add_child(score_lbl)

	boss_hud = _hud_panel(Color(0.18, 0.04, 0.06, 0.72), 6)
	boss_hud.visible = false
	top_c.add_child(boss_hud)
	var bh_v = VBoxContainer.new()
	boss_hud.add_child(bh_v)
	boss_name_lbl = Label.new()
	boss_name_lbl.text = "COLOSO MECÁNICO 2600 · AMENAZA ACTIVA"
	boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name_lbl.add_theme_font_size_override("font_size", 11)
	boss_name_lbl.add_theme_color_override("font_color", Color("#fca5a5"))
	bh_v.add_child(boss_name_lbl)
	boss_bar = _styled_bar(Color("#ef4444"), 8)
	boss_bar.max_value = 650.0; boss_bar.value = 650.0
	bh_v.add_child(boss_bar)

	boundary_lbl = Label.new()
	boundary_lbl.text = "[BLOQ] ZONA BLOQUEADA · Próximo mapa de Colombia por desbloquear"
	boundary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boundary_lbl.add_theme_font_size_override("font_size", 12)
	boundary_lbl.add_theme_color_override("font_color", Color("#facc15"))
	boundary_lbl.visible = false
	top_c.add_child(boundary_lbl)

	# 3. Arriba-Derecha: MINIMAPA REAL TOP-DOWN ESTILO WARZONE / COD MOBILE + nombre de zona
	var mm_wrap = _hud_panel(Color(0.04, 0.06, 0.10, 0.85), 4)
	mm_wrap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mm_wrap.offset_left = -208; mm_wrap.offset_right = -14; mm_wrap.offset_top = 12; mm_wrap.offset_bottom = 224
	canvas.add_child(mm_wrap)
	var mm_box = VBoxContainer.new()
	mm_box.add_theme_constant_override("separation", 2)
	mm_wrap.add_child(mm_box)

	var mm_stage = Control.new()
	mm_stage.custom_minimum_size = Vector2(174, 174)
	mm_stage.clip_contents = true
	mm_box.add_child(mm_stage)

	# Cámara ortográfica 3D real mirando Bogotá desde arriba (renderiza edificios, calles, bosque y lago reales!)
	var svc = SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	mm_stage.add_child(svc)
	minimap_vp = SubViewport.new()
	minimap_vp.size = Vector2i(112, 112) if is_mobile_perf else Vector2i(200, 200)
	minimap_vp.world_3d = get_viewport().world_3d
	# En celular/web: refrescar el minimapa 3D solo cada 0.45s (UPDATE_ONCE) ahorra ~45% de GPU y evita calor!
	minimap_vp.render_target_update_mode = SubViewport.UPDATE_ONCE if is_mobile_perf else SubViewport.UPDATE_ALWAYS
	svc.add_child(minimap_vp)
	minimap_cam = Camera3D.new()
	minimap_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	minimap_cam.size = 62.0
	minimap_cam.position = Vector3(player.position.x, 65.0, player.position.z)
	minimap_cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	var mm_env = Environment.new()
	mm_env.background_mode = Environment.BG_COLOR
	mm_env.background_color = Color("#1e293b")
	mm_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	mm_env.ambient_light_color = Color("#e2e8f0")
	mm_env.ambient_light_energy = 1.15
	minimap_cam.environment = mm_env
	minimap_vp.add_child(minimap_cam)

	minimap_ctrl = Control.new()
	minimap_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	minimap_ctrl.draw.connect(_draw_minimap)
	mm_stage.add_child(minimap_ctrl)

	minimap_zone_lbl = Label.new()
	minimap_zone_lbl.text = "PLAZA DE BOLÍVAR"
	minimap_zone_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	minimap_zone_lbl.add_theme_font_size_override("font_size", 11)
	minimap_zone_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
	mm_box.add_child(minimap_zone_lbl)

	killfeed_lbl = Label.new()
	killfeed_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	killfeed_lbl.offset_left = -380; killfeed_lbl.offset_right = -16; killfeed_lbl.offset_top = 230; killfeed_lbl.offset_bottom = 320
	killfeed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	killfeed_lbl.add_theme_font_size_override("font_size", 11)
	killfeed_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98, 0.92))
	canvas.add_child(killfeed_lbl)

	# 4. Abajo-Centro estilo Call of Duty Mobile: Arma + Munición + 5 Emotes PNG centrados abajo!
	var bc = _hud_panel(Color(0.04, 0.06, 0.09, 0.58), 8)
	bc.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bc.offset_left = -168; bc.offset_right = 168; bc.offset_top = -104; bc.offset_bottom = -10
	canvas.add_child(bc)
	var bc_v = VBoxContainer.new()
	bc_v.add_theme_constant_override("separation", 5)
	bc.add_child(bc_v)

	var wr = HBoxContainer.new()
	wr.add_theme_constant_override("separation", 8)
	weapon_lbl = Label.new()
	weapon_lbl.text = GameState.get_selected_weapon()["name"].to_upper()
	weapon_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weapon_lbl.add_theme_font_size_override("font_size", 13)
	weapon_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
	wr.add_child(weapon_lbl)
	ammo_lbl = Label.new()
	ammo_lbl.text = "30 | 120"
	ammo_lbl.add_theme_font_size_override("font_size", 19)
	ammo_lbl.add_theme_color_override("font_color", Color.WHITE)
	wr.add_child(ammo_lbl)
	bc_v.add_child(wr)

	var er = HBoxContainer.new()
	er.alignment = BoxContainer.ALIGNMENT_CENTER
	er.add_theme_constant_override("separation", 6)
	for em in [
		["fire", "res://assets/sprites/emotes/emote_fire.png"],
		["laugh", "res://assets/sprites/emotes/emote_laugh.png"],
		["target", "res://assets/sprites/emotes/emote_target.png"],
		["bolt", "res://assets/sprites/emotes/emote_bolt.png"],
		["crown", "res://assets/sprites/emotes/emote_crown.png"]
	]:
		var eb = _hud_btn("", Vector2(46, 36), Color(0.06, 0.08, 0.12, 0.55))
		if ResourceLoader.exists(em[1]):
			eb.icon = load(em[1]); eb.expand_icon = true; eb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var eid = em[0]
		eb.pressed.connect(func(): player_hero.show_emoji(eid))
		er.add_child(eb)
	bc_v.add_child(er)

	# 5. Derecha: Arco ergonómico monocromático de botones circulares estilo CoD Mobile (todos un solo tono!)
	var pad_r = Control.new()
	pad_r.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	pad_r.offset_left = -315; pad_r.offset_right = -10; pad_r.offset_top = -310; pad_r.offset_bottom = -10
	pad_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(pad_r)

	# Botón DISPARAR (principal grande circular)
	var b_fire = _circle_btn("DISPARAR", 88, 12)
	b_fire.position = Vector2(204, 152)
	b_fire.button_down.connect(func(): touch_firing = true)
	b_fire.button_up.connect(func(): touch_firing = false)
	pad_r.add_child(b_fire)

	# Botón MIRA (ADS — estilo Call of Duty Mobile: acerca cámara sobre el hombro y fija precisión)
	btn_ads_hud = _circle_btn("MIRA", 66, 12)
	btn_ads_hud.position = Vector2(214, 68)
	btn_ads_hud.pressed.connect(_toggle_ads)
	pad_r.add_child(btn_ads_hud)

	# Botones agrupados a la derecha en un solo tono monocromático: RECARGAR, BOMBA, AURA, FUSION, SALTAR, DASH
	btn_reload_hud = _circle_btn("REC", 56, 11)
	btn_reload_hud.position = Vector2(138, 224)
	btn_reload_hud.pressed.connect(_reload_weapon)
	pad_r.add_child(btn_reload_hud)

	btn_grenade_hud = _circle_btn("BOMBA\nx3", 56, 10)
	btn_grenade_hud.position = Vector2(134, 154)
	btn_grenade_hud.pressed.connect(_throw_grenade)
	pad_r.add_child(btn_grenade_hud)

	btn_aura_hud = _circle_btn("AURA", 56, 11)
	btn_aura_hud.position = Vector2(142, 86)
	btn_aura_hud.pressed.connect(_activate_player_aura)
	pad_r.add_child(btn_aura_hud)

	btn_fusion_hud = _circle_btn("FUSION", 54, 10)
	btn_fusion_hud.position = Vector2(74, 156)
	btn_fusion_hud.pressed.connect(_try_capture_animal)
	pad_r.add_child(btn_fusion_hud)

	var b_jump = _circle_btn("SALTAR", 60, 10)
	b_jump.position = Vector2(220, 244)
	b_jump.button_down.connect(func(): touch_jumping = true)
	b_jump.button_up.connect(func(): touch_jumping = false)
	pad_r.add_child(b_jump)

	var b_dash = _circle_btn("DASH", 52, 10)
	b_dash.position = Vector2(76, 224)
	b_dash.pressed.connect(_do_dash)
	pad_r.add_child(b_dash)

	# Chat de texto en partida
	chat_panel = _hud_panel(Color(0.04, 0.07, 0.12, 0.84), 8)
	chat_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	chat_panel.offset_left = 18; chat_panel.offset_right = 330; chat_panel.offset_top = -335; chat_panel.offset_bottom = -150
	chat_panel.visible = false
	canvas.add_child(chat_panel)
	var cv = VBoxContainer.new()
	chat_panel.add_child(cv)
	chat_log = RichTextLabel.new()
	chat_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_log.scroll_following = true
	chat_log.add_theme_font_size_override("normal_font_size", 12)
	chat_log.text = "\n".join(GameState.chat_history)
	cv.add_child(chat_log)
	var ch = HBoxContainer.new()
	chat_input = LineEdit.new()
	chat_input.placeholder_text = "Escribir en partida..."
	chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_input.text_submitted.connect(_send_match_chat)
	ch.add_child(chat_input)
	var bs = _hud_btn("OK", Vector2(44, 28), Color(0.22, 0.74, 0.97, 0.30))
	bs.pressed.connect(func(): _send_match_chat(chat_input.text))
	ch.add_child(bs)
	cv.add_child(ch)

	# Modal de confirmación de salida ("¿Estás seguro que quieres salir?")
	modal_exit = _hud_panel(Color(0.04, 0.07, 0.13, 0.94), 10)
	modal_exit.set_anchors_preset(Control.PRESET_CENTER)
	modal_exit.offset_left = -190; modal_exit.offset_right = 190; modal_exit.offset_top = -80; modal_exit.offset_bottom = 80
	modal_exit.visible = false
	canvas.add_child(modal_exit)
	var ev = VBoxContainer.new()
	ev.add_theme_constant_override("separation", 12)
	modal_exit.add_child(ev)
	var el = Label.new()
	el.text = "¿Estás seguro que quieres salir de la partida?"
	el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	el.autowrap_mode = TextServer.AUTOWRAP_WORD
	el.add_theme_font_size_override("font_size", 15)
	ev.add_child(el)
	var erow = HBoxContainer.new()
	erow.alignment = BoxContainer.ALIGNMENT_CENTER
	erow.add_theme_constant_override("separation", 12)
	var b_yes = _hud_btn("SÍ, SALIR AL LOBBY", Vector2(150, 36), Color(0.85, 0.22, 0.22, 0.55))
	b_yes.pressed.connect(_exit_to_lobby_clean)
	var b_no = _hud_btn("SEGUIR JUGANDO", Vector2(150, 36), Color(0.22, 0.74, 0.97, 0.35))
	b_no.pressed.connect(func(): modal_exit.visible = false)
	erow.add_child(b_yes); erow.add_child(b_no)
	ev.add_child(erow)

	# Modal de Victoria / Podio / Resumen de Fichas
	modal_victory = _hud_panel(Color(0.04, 0.07, 0.13, 0.95), 12)
	modal_victory.set_anchors_preset(Control.PRESET_CENTER)
	modal_victory.offset_left = -240; modal_victory.offset_right = 240; modal_victory.offset_top = -180; modal_victory.offset_bottom = 180
	modal_victory.visible = false
	canvas.add_child(modal_victory)

	# Controles Táctiles de Celular (si touch_controls_enabled está activo en Ajustes o en móvil)
	if GameState.touch_controls_enabled:
		_build_mobile_touch_controls(canvas)

func _build_mobile_touch_controls(canvas: CanvasLayer) -> void:
	# JOYSTICK ANALÓGICO CIRCULAR MONOCROMÁTICO 360° (abajo-izquierda, estilo CoD Mobile)
	joy_ctrl = Control.new()
	joy_ctrl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy_ctrl.offset_left = 28; joy_ctrl.offset_right = 204
	joy_ctrl.offset_top = -208; joy_ctrl.offset_bottom = -32
	joy_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_ctrl.draw.connect(_draw_virtual_joystick)
	canvas.add_child(joy_ctrl)

func _draw_virtual_joystick() -> void:
	if not joy_ctrl: return
	var c = joy_ctrl.size * 0.5
	# Tono monocromático blanco/oscuro limpio estilo Call of Duty Mobile
	joy_ctrl.draw_circle(c, 72.0, Color(0.05, 0.07, 0.10, 0.34))
	joy_ctrl.draw_arc(c, 72.0, 0.0, TAU, 40, Color(1, 1, 1, 0.42), 2.0)
	joy_ctrl.draw_circle(c + joy_knob_offset, 28.0, Color(1, 1, 1, 0.55))
	joy_ctrl.draw_arc(c + joy_knob_offset, 28.0, 0.0, TAU, 28, Color.WHITE, 2.0)

func _draw_center_crosshair() -> void:
	if not crosshair_ctrl: return
	var c = crosshair_ctrl.size * 0.5
	var gap = lerpf(10.0, 5.0, ads_blend)
	var ln = lerpf(11.0, 14.0, ads_blend)
	var col = Color("#ef4444") if aim_locked_enemy else Color(1, 1, 1, 0.88 if ads_active else 0.68)
	var w = 2.2 if ads_active else 1.8
	crosshair_ctrl.draw_line(c + Vector2(-gap - ln, 0), c + Vector2(-gap, 0), col, w)
	crosshair_ctrl.draw_line(c + Vector2(gap, 0), c + Vector2(gap + ln, 0), col, w)
	crosshair_ctrl.draw_line(c + Vector2(0, -gap - ln), c + Vector2(0, -gap), col, w)
	crosshair_ctrl.draw_line(c + Vector2(0, gap), c + Vector2(0, gap + ln), col, w)
	if ads_active or aim_locked_enemy:
		crosshair_ctrl.draw_circle(c, 2.8, Color("#ef4444"))
	else:
		crosshair_ctrl.draw_circle(c, 1.8, Color(1, 1, 1, 0.85))

func _toggle_ads() -> void:
	ads_active = not ads_active
	if btn_ads_hud:
		var sb = StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.35) if ads_active else Color(0.04, 0.06, 0.09, 0.56)
		sb.border_color = Color.WHITE if ads_active else Color(1, 1, 1, 0.45)
		sb.set_border_width_all(2 if ads_active else 1)
		sb.set_corner_radius_all(40)
		btn_ads_hud.add_theme_stylebox_override("normal", sb)
		btn_ads_hud.text = "MIRA\nON" if ads_active else "MIRA"
	if crosshair_ctrl: crosshair_ctrl.queue_redraw()

func _refresh_connected_players() -> void:
	if not FirebaseClient or GameState.room_code.is_empty(): return
	var players = await FirebaseClient.fetch_room_players(GameState.room_code)
	if not is_inside_tree(): return
	connected_players.clear()
	for p in players:
		if p is Dictionary:
			connected_players.append(p)
	_rebuild_squad_list_ui()

func _rebuild_squad_list_ui() -> void:
	if not squad_list_box or not is_instance_valid(squad_list_box): return
	for ch in squad_list_box.get_children(): ch.queue_free()

	# Filtrar compañeros (excluyendo el nombre propio para no duplicar la fila #1)
	var others: Array[Dictionary] = []
	for p in connected_players:
		var pn = str(p.get("name", ""))
		if not pn.is_empty() and pn != GameState.player_name:
			others.append(p)

	var total_online = 1 + others.size()
	if squad_count_lbl:
		squad_count_lbl.text = "EN SALA: %d · #%s" % [total_online, GameState.room_code]

	# Mostrar hasta 3 compañeros adicionales (total 4 filas estilo CoD Mobile) y resumir el resto si hay muchos!
	var badge_cols = [Color("#38bdf8"), Color("#4ade80"), Color("#c084fc")]
	var max_show = mini(3, others.size())
	for i in range(max_show):
		var op = others[i]
		var r = HBoxContainer.new()
		r.add_theme_constant_override("separation", 6)
		var bg_num = Label.new()
		bg_num.text = " %d " % (i + 2)
		bg_num.add_theme_font_size_override("font_size", 10)
		bg_num.add_theme_color_override("font_color", Color("#0f172a"))
		var nsb = StyleBoxFlat.new(); nsb.bg_color = badge_cols[i]; nsb.set_corner_radius_all(3)
		bg_num.add_theme_stylebox_override("normal", nsb)
		r.add_child(bg_num)
		var nl = Label.new()
		nl.text = str(op.get("name", "Jugador"))
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.add_theme_font_size_override("font_size", 11)
		nl.add_theme_color_override("font_color", Color("#e2e8f0"))
		r.add_child(nl)
		squad_list_box.add_child(r)
		var ob = _styled_bar(Color(0.92, 0.96, 1.0, 0.85), 4)
		ob.max_value = 100.0; ob.value = 100.0
		squad_list_box.add_child(ob)

	if others.size() > max_show:
		var more = Label.new()
		more.text = "+%d jugadores mas en sala" % (others.size() - max_show)
		more.add_theme_font_size_override("font_size", 10)
		more.add_theme_color_override("font_color", Color("#94a3b8"))
		squad_list_box.add_child(more)

func _exit_to_lobby_clean() -> void:
	AudioManager.stop_all_sfx()
	AudioManager.set_underwater_music(false)
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")

func _send_match_chat(msg: String) -> void:
	var c = msg.strip_edges()
	if c.is_empty(): return
	GameState.chat_history.append("[%s] %s" % [GameState.player_name, c])
	chat_log.text = "\n".join(GameState.chat_history)
	chat_input.clear()

func _finish_match(won: bool) -> void:
	if match_over: return
	match_over = true
	AudioManager.stop_all_sfx()

	# Economía justa estilo CoD: Fichas por desempeño + misiones
	var tokens = 10 + (20 if won else 0) + (15 if match_kills >= 5 else 0) + (5 if best_streak_match >= 3 else 0)
	var xp = 45 + match_kills * 12 + match_bosses * 40 + (35 if won else 0)

	var mission_summary: Array[String] = []
	for ms in GameState.missions:
		if ms["id"] == "kills5" and match_kills >= 5 and not ms["done"]:
			ms["done"] = true; tokens += int(ms["reward"]); mission_summary.append("[OK] " + ms["desc"])
		elif ms["id"] == "crate2" and match_crates >= 2 and not ms["done"]:
			ms["done"] = true; tokens += int(ms["reward"]); mission_summary.append("[OK] " + ms["desc"])
		elif ms["id"] == "boss1" and match_bosses >= 1 and not ms["done"]:
			ms["done"] = true; tokens += int(ms["reward"]); mission_summary.append("[OK] " + ms["desc"])

	GameState.stats["matches"] = int(GameState.stats["matches"]) + 1
	if won: GameState.stats["wins"] = int(GameState.stats["wins"]) + 1
	GameState.stats["kills"] = int(GameState.stats["kills"]) + match_kills
	GameState.stats["deaths"] = int(GameState.stats["deaths"]) + match_deaths
	GameState.stats["best_streak"] = max(int(GameState.stats["best_streak"]), best_streak_match)
	GameState.stats["bosses_defeated"] = int(GameState.stats["bosses_defeated"]) + match_bosses
	if won and match_kills >= 5: GameState.stats["mvps"] = int(GameState.stats["mvps"]) + 1
	var leveled = GameState.add_xp_and_tokens(xp, tokens)

	for c in modal_victory.get_children(): c.queue_free()
	var vb = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	modal_victory.add_child(vb)
	var tit = Label.new()
	tit.text = " ¡VICTORIA EN BOGOTÁ!" if won else " FIN DE LA PARTIDA"
	tit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tit.add_theme_font_size_override("font_size", 24)
	tit.add_theme_color_override("font_color", Color("#facc15"))
	vb.add_child(tit)

	var res = Label.new()
	res.text = "MVP: %s · Bajas: %d · Mejor Racha: %d · Jefes: %d\nRecompensa: +FICHAS %d Fichas · +%d XP%s" % [
		GameState.player_name, match_kills, best_streak_match, match_bosses, tokens, xp,
		" (¡SUBISTE A NIVEL %d!)" % GameState.player_level if leveled else ""
	]
	res.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	res.autowrap_mode = TextServer.AUTOWRAP_WORD
	res.add_theme_font_size_override("font_size", 14)
	vb.add_child(res)

	if not mission_summary.is_empty():
		var ml = Label.new()
		ml.text = "Misiones completadas:\n" + "\n".join(mission_summary)
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ml.add_theme_color_override("font_color", Color("#4ade80"))
		vb.add_child(ml)

	var b_lob = _hud_btn("VOLVER AL LOBBY Y GASTAR FICHAS", Vector2(0, 42), Color(0.22, 0.74, 0.97, 0.45))
	b_lob.pressed.connect(_exit_to_lobby_clean)
	vb.add_child(b_lob)
	modal_victory.visible = true

func _input(event: InputEvent) -> void:
	if is_audit or match_over: return
	# Soporte REAL multi-touch para celular (Android & iPhone Safari):
	# - Mitad izquierda abajo: Joystick analógico 360° arrastrable
	# - Zona superior/centro-derecha: Arrastrar dedo para rotar cámara 360°
	if event is InputEventScreenTouch:
		var vp_sz = get_viewport().get_visible_rect().size
		if event.pressed:
			var in_joy_zone = false
			if joy_ctrl:
				in_joy_zone = joy_ctrl.get_global_rect().grow(36.0).has_point(event.position)
			if in_joy_zone and joy_touch_id == -1:
				joy_touch_id = event.index
				joy_center_pos = joy_ctrl.get_global_rect().get_center()
				var d = event.position - joy_center_pos
				var clamped = d.limit_length(64.0)
				joy_knob_offset = clamped
				touch_move_vec = clamped / 64.0
				joy_ctrl.queue_redraw()
			elif not in_joy_zone and event.position.x > 250.0 and cam_touch_id == -1:
				# Solo girar cámara fuera de la esquina derecha de botones y fuera del joystick
				var in_right_pad = (event.position.x > vp_sz.x - 320.0 and event.position.y > vp_sz.y - 315.0)
				if not in_right_pad:
					cam_touch_id = event.index
		else:
			if event.index == joy_touch_id:
				joy_touch_id = -1
				joy_knob_offset = Vector2.ZERO
				touch_move_vec = Vector2.ZERO
				if joy_ctrl: joy_ctrl.queue_redraw()
			elif event.index == cam_touch_id:
				cam_touch_id = -1
	elif event is InputEventScreenDrag:
		if event.index == joy_touch_id and joy_ctrl:
			joy_center_pos = joy_ctrl.get_global_rect().get_center()
			var d = event.position - joy_center_pos
			var clamped = d.limit_length(64.0)
			joy_knob_offset = clamped
			touch_move_vec = clamped / 64.0
			joy_ctrl.queue_redraw()
		elif event.index == cam_touch_id:
			var sens = 0.16 if ads_active else 0.28
			cam_yaw_deg -= event.relative.x * sens
			cam_pitch_deg = clampf(cam_pitch_deg + event.relative.y * (sens * 0.65), 14.0, 56.0)

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_pitch_deg = clampf(cam_pitch_deg - 4.5, 16.0, 62.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_pitch_deg = clampf(cam_pitch_deg + 4.5, 16.0, 62.0)
	if event is InputEventKey and event.pressed and not event.echo:
		if chat_input.has_focus(): return
		match event.keycode:
			KEY_ESCAPE: modal_exit.visible = not modal_exit.visible
			KEY_T: chat_panel.visible = not chat_panel.visible
			KEY_M: AudioManager.toggle_mic()
			KEY_F: _try_capture_animal()
			KEY_G: _throw_grenade()
			KEY_R: _reload_weapon()
			KEY_V: _activate_player_aura()
			KEY_SHIFT: _do_dash()
			KEY_1: player_hero.show_emoji("")
			KEY_2: player_hero.show_emoji("")
			KEY_3: player_hero.show_emoji("")
			KEY_4: player_hero.show_emoji("FICHAS ")

func _physics_process(delta: float) -> void:
	if match_over: return
	if hitstop_timer > 0.0:
		hitstop_timer -= delta
		return
	t += delta
	match_elapsed += delta
	fire_cd = maxf(0.0, fire_cd - delta)
	grenade_cd = maxf(0.0, grenade_cd - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	vehicle_hit_cd = maxf(0.0, vehicle_hit_cd - delta)
	bubble_cd = maxf(0.0, bubble_cd - delta)
	aura_cd = maxf(0.0, aura_cd - delta)
	boss_atk_cd = maxf(0.0, boss_atk_cd - delta)

	if reload_timer > 0.0:
		reload_timer -= delta
		if reload_timer <= 0.0:
			if reserve_ammo <= 0:
				reserve_ammo = 60
				_push_feed(" Suministro táctico recibido (+60 balas).")
			var need = mini(30 - ammo, reserve_ammo)
			ammo += need; reserve_ammo -= need

	if aura_timer > 0.0:
		aura_timer -= delta
		if aura_timer <= 0.0:
			aura_active = false
			if active_fusion.is_empty():
				player_hero.set_aura_active(false, Color(GameState.customization["aura_color"]), 0.0)

	if not modal_exit.visible and not chat_input.has_focus():
		if Input.is_key_pressed(KEY_Q): cam_yaw_deg -= delta * 75.0
		if Input.is_key_pressed(KEY_E): cam_yaw_deg += delta * 75.0
		if Input.is_key_pressed(KEY_Z): cam_pitch_deg = clampf(cam_pitch_deg - delta * 42.0, 16.0, 62.0)
		if Input.is_key_pressed(KEY_X): cam_pitch_deg = clampf(cam_pitch_deg + delta * 42.0, 16.0, 62.0)

	_update_mouse_aim()
	_update_player_and_water(delta)
	_update_ammo_drops(delta)
	_update_camera_and_xray(delta)
	_update_traffic_and_animals(delta)
	_update_bots_and_boss(delta)
	_update_projectiles_raycast(delta)
	_update_grenades(delta)
	_check_match_progress()
	_update_hud_values()

	# Optimización térmica móvil: refrescar minimapa 3D solo cada 0.45s (2 FPS) en vez de cada frame!
	if is_mobile_perf and minimap_vp:
		minimap_refresh_t += delta
		if minimap_refresh_t >= 0.45:
			minimap_refresh_t = 0.0
			minimap_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

	# Sincronizar lista de jugadores conectados en la sala cada 6s
	room_sync_t += delta
	if room_sync_t >= 6.0 and not is_audit:
		room_sync_t = 0.0
		_refresh_connected_players()

func _check_match_progress() -> void:
	if is_audit: return
	var k_lim = int(GameState.match_kill_limit)
	var t_lim = int(GameState.match_time_limit)
	if not boss_triggered:
		if k_lim > 0 and match_kills >= maxi(3, int(k_lim * 0.5)):
			_spawn_surprise_boss()
		elif t_lim > 0 and match_elapsed >= float(t_lim) * 30.0:
			_spawn_surprise_boss()
		elif k_lim == 0 and t_lim == 0 and match_kills >= 6:
			_spawn_surprise_boss()
	if k_lim > 0 and match_kills >= k_lim:
		_finish_match(true)
	elif t_lim > 0 and match_elapsed >= float(t_lim) * 60.0:
		_finish_match(true)

func _update_mouse_aim() -> void:
	aim_locked_enemy = false
	var vp_sz = get_viewport().get_visible_rect().size
	var screen_pt = vp_sz * 0.5 if GameState.touch_controls_enabled else get_viewport().get_mouse_position()

	# Estilo Call of Duty Mobile: en táctil la mira central fija en pantalla apunta exactamente donde miras,
	# con asistencia de puntería suave (aim-assist) si hay un enemigo/Coloso cerca del centro de la retícula!
	if GameState.touch_controls_enabled:
		var best_target = Vector3.ZERO
		var best_px = 92.0 if ads_active else 68.0
		if boss_active and is_instance_valid(boss_node):
			var bp = boss_node.position + Vector3(0, 1.8, 0)
			if not cam.is_position_behind(bp):
				var sp = cam.unproject_position(bp)
				var dp = sp.distance_to(screen_pt)
				if dp < best_px and player.position.distance_to(bp) < 42.0:
					best_px = dp; best_target = bp
		for b in ai_bots:
			if is_instance_valid(b["node"]):
				var bp = b["node"].position + Vector3(0, 1.15, 0)
				if not cam.is_position_behind(bp):
					var sp = cam.unproject_position(bp)
					var dp = sp.distance_to(screen_pt)
					if dp < best_px and player.position.distance_to(bp) < 38.0:
						best_px = dp; best_target = bp
		if best_target != Vector3.ZERO:
			aim_world_pos = best_target
			aim_locked_enemy = true
			aim_reticle.position = aim_world_pos + Vector3(0, 0.08, 0)
			if crosshair_ctrl: crosshair_ctrl.queue_redraw()
			return

	# Raycast 3D real desde la retícula central (móvil) o puntero del mouse (PC)
	var ray_orig = cam.project_ray_origin(screen_pt)
	var ray_dir = cam.project_ray_normal(screen_pt)
	var space = get_world_3d().direct_space_state
	var q = PhysicsRayQueryParameters3D.create(ray_orig, ray_orig + ray_dir * 110.0)
	q.exclude = [player.get_rid()]
	var hit = space.intersect_ray(q)
	if not hit.is_empty():
		aim_world_pos = hit["position"]
	elif abs(ray_dir.y) > 0.001:
		var dist = (player.position.y - ray_orig.y) / ray_dir.y
		aim_world_pos = (ray_orig + ray_dir * dist) if dist > 0.0 else (ray_orig + ray_dir * 35.0)
	else:
		aim_world_pos = ray_orig + ray_dir * 35.0
	aim_reticle.position = aim_world_pos + Vector3(0, 0.08, 0)
	if crosshair_ctrl: crosshair_ctrl.queue_redraw()

func _update_player_and_water(delta: float) -> void:
	# Detectar Gran Lago 3D (agua translúcida con salpicadura, burbujas 3D y visibilidad del cuerpo nadando)
	var d_lake = Vector2(player.position.x - LAKE_CENTER.x, player.position.z - LAKE_CENTER.z).length()
	var now_w = (d_lake < LAKE_RADIUS and player.position.y < 1.25)
	if now_w != in_water:
		in_water = now_w
		underwater_tint.visible = in_water
		oxy_bar.visible = in_water
		AudioManager.set_underwater_music(in_water)
		AudioManager.play_sfx("splash", 0.9, 1.1, -3.0)
		_spawn_water_splash(player.position)
	if in_water:
		oxygen = 100.0 if active_fusion == "delfin" else maxf(0.0, oxygen - delta * 7.5)
		player_hero.position.y = lerpf(player_hero.position.y, -0.68, delta * 7.0)
		if bubble_cd <= 0.0:
			bubble_cd = 0.22
			_spawn_bubble(player.position + Vector3(randf_range(-0.3, 0.3), 0.55, randf_range(-0.3, 0.3)))
	else:
		oxygen = minf(100.0, oxygen + delta * 25.0)
		player_hero.position.y = lerpf(player_hero.position.y, 0.0, delta * 8.0)

	# Sonido ambiente real dinámico según tu zona (Lago / Bosque / Ciudad)
	if not is_audit:
		if d_lake < LAKE_RADIUS + 4.0:
			AudioManager.set_ambient_zone("water")
		elif player.position.x < -27.0:
			AudioManager.set_ambient_zone("forest")
		else:
			AudioManager.set_ambient_zone("city")

	var blocked = modal_exit.visible or chat_input.has_focus()
	var inp = touch_move_vec
	if not blocked:
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): inp.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): inp.y += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): inp.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): inp.x += 1.0
	inp = inp.normalized()

	var cam_basis = Basis(Vector3.UP, deg_to_rad(cam_yaw_deg))
	var move_dir = (cam_basis * Vector3(inp.x, 0.0, inp.y)).normalized()

	var spd_mult = 1.0 + (int(GameState.upgrades["speed_lvl"]) - 1) * 0.10
	var spd = 9.5 * spd_mult
	if active_fusion == "jaguar": spd *= 1.65
	elif active_fusion == "condor": spd *= 1.4
	elif active_fusion == "delfin" and in_water: spd *= 1.55
	elif in_water: spd *= 0.72

	player.velocity.x = lerpf(player.velocity.x, move_dir.x * spd, delta * 10.0)
	player.velocity.z = lerpf(player.velocity.z, move_dir.z * spd, delta * 10.0)

	# Vuelo BLOQUEADO estrictamente si no tienes Jetpack ganado o Ave capturada (solo salto normal en tierra)
	var can_fly = has_jetpack or (active_fusion == "condor")
	if (Input.is_key_pressed(KEY_SPACE) or touch_jumping) and not blocked:
		if player.is_on_floor():
			player.velocity.y = 7.4
		elif can_fly and (active_fusion == "condor" or jetpack_fuel > 0.0):
			player.velocity.y = minf(player.velocity.y + 30.0 * delta, 11.0)
			if active_fusion != "condor":
				jetpack_fuel = maxf(0.0, jetpack_fuel - delta * 24.0)
		else:
			player.velocity.y -= (8.5 if in_water else 26.0) * delta
	else:
		player.velocity.y -= (8.5 if in_water else 26.0) * delta
		if player.is_on_floor():
			jetpack_fuel = minf(100.0, jetpack_fuel + delta * 40.0)

	player.move_and_slide()

	# Aviso de muro perimetral ("Próximo mapa por desbloquear")
	var near_wall = (player.position.x < BOUND_MIN_X + 2.5 or player.position.x > BOUND_MAX_X - 2.5 or abs(player.position.z) > BOUND_Z - 2.5)
	if boundary_lbl: boundary_lbl.visible = near_wall

	var to_aim = aim_world_pos - player.position
	if to_aim.length() > 0.2:
		player_hero.rotation.y = lerp_angle(player_hero.rotation.y, atan2(to_aim.x, to_aim.z), delta * 14.0)
	player_hero.play_anim("Run_Shoot" if inp.length() > 0.1 else "Idle_Gun_Pointing")

	if not blocked and not is_audit:
		if GameState.touch_controls_enabled:
			# En celular (Android / iPhone): JAMÁS disparar al tocar el joystick — SOLO al pulsar el botón DISPARAR!
			if touch_firing and fire_cd <= 0.0:
				_fire_player_weapon()
		else:
			var mpos = get_viewport().get_mouse_position()
			var vpsz = get_viewport().get_visible_rect().size
			var over_hud = (mpos.y < 115 or mpos.y > vpsz.y - 140)
			if not over_hud and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and fire_cd <= 0.0:
				_fire_player_weapon()
			if not over_hud and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and grenade_cd <= 0.0:
				_throw_grenade()

	if fusion_timer > 0.0:
		fusion_timer -= delta
		if fusion_timer <= 0.0:
			active_fusion = ""
			player_hero.set_animal_fusion("")
			weapon_lbl.text = GameState.get_selected_weapon()["name"].to_upper()

func _spawn_water_splash(pos: Vector3) -> void:
	for i in range(6):
		_spawn_bubble(pos + Vector3(randf_range(-0.7, 0.7), 0.9, randf_range(-0.7, 0.7)))

func _spawn_bubble(pos: Vector3) -> void:
	var b = MeshInstance3D.new()
	var sm = SphereMesh.new()
	sm.radius = randf_range(0.08, 0.16)
	b.mesh = sm
	var m = _emissive(Color("#bae6fd"), 1.6)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = 0.7
	b.material_override = m
	b.position = pos
	fx_root.add_child(b)
	var tw = create_tween()
	tw.set_parallel(true)
	tw.tween_property(b, "position:y", pos.y + 1.3, 0.75)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.75)
	tw.chain().tween_callback(b.queue_free)

func _update_camera_and_xray(delta: float) -> void:
	ads_blend = lerpf(ads_blend, 1.0 if ads_active else 0.0, delta * 9.0)
	cam.fov = lerpf(34.0, 26.0, ads_blend)
	if is_mobile_perf:
		cam.far = 115.0
	var desired = player.position + _iso_offset()
	cam.position = cam.position.lerp(desired, delta * (11.0 if ads_active else 7.0))
	# Al activar MIRA (ADS), enfocar hacia adelante sobre el hombro estilo Call of Duty Mobile!
	var y_rad = deg_to_rad(cam_yaw_deg)
	var fwd = Vector3(-sin(y_rad), 0.0, -cos(y_rad))
	var look_target = player.position + Vector3(0, lerpf(1.0, 1.55, ads_blend), 0) + fwd * lerpf(0.0, 12.0, ads_blend)
	cam.look_at(look_target)
	if screen_shake > 0.0:
		screen_shake = maxf(0.0, screen_shake - delta * 3.0)
		cam.h_offset = randf_range(-screen_shake, screen_shake) * 0.28
		cam.v_offset = randf_range(-screen_shake, screen_shake) * 0.28
	else:
		cam.h_offset = 0.0; cam.v_offset = 0.0

	# Fade/ocultamiento real del edificio que se interpone entre la cámara y el jugador (para nunca adivinar en callejones!)
	var space = get_world_3d().direct_space_state
	var q = PhysicsRayQueryParameters3D.create(cam.global_position, player.global_position + Vector3(0, 1.0, 0))
	q.exclude = [player.get_rid()]
	var hit = space.intersect_ray(q)
	var new_occ: Node3D = null
	if not hit.is_empty() and hit.has("collider"):
		var col_node = hit["collider"] as Node
		if col_node and col_node.get_parent() is MeshInstance3D:
			var p_root = col_node.get_parent().get_parent()
			if p_root is Node3D and p_root != self:
				new_occ = p_root
	if faded_occluder and faded_occluder != new_occ and is_instance_valid(faded_occluder):
		faded_occluder.visible = true
	faded_occluder = new_occ
	if faded_occluder and is_instance_valid(faded_occluder):
		faded_occluder.visible = false
	if xray_marker:
		xray_marker.visible = not hit.is_empty()

func _do_dash() -> void:
	if dash_cd > 0.0: return
	dash_cd = 0.8
	var dir = (aim_world_pos - player.position); dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.1 else Vector3(0, 0, -1)
	player.velocity.x = dir.x * 26.0; player.velocity.z = dir.z * 26.0
	AudioManager.play_sfx("rifle", 1.35, 1.55, -8.0)

func _activate_player_aura() -> void:
	if aura_active or aura_cd > 0.0:
		return
	aura_active = true
	aura_timer = 15.0
	aura_cd = 25.0
	var acol = Color(GameState.customization["aura_color"])
	player_hero.trigger_transformation_fx(acol)
	player_hero.set_aura_active(true, acol, 1.45)
	AudioManager.play_sfx("enter_chaos", 1.12, 1.24, -3.0)
	_push_feed("FICHAS  ¡AURA DRAGON BALL ACTIVADA (15s)! Daño +35% y velocidad aumentada.")

func _update_ammo_drops(delta: float) -> void:
	for i in range(ammo_drops.size() - 1, -1, -1):
		var ad = ammo_drops[i]
		var n: Node3D = ad["node"]
		if not is_instance_valid(n):
			ammo_drops.remove_at(i); continue
		if bool(ad.get("falling", false)):
			# Descenso suave con paracaídas balanceándose (estilo Air Drop CoD Mobile!)
			n.position.y = maxf(0.05, n.position.y - delta * 3.8)
			n.rotation.z = sin(t * 2.8 + i) * 0.14
			if n.position.y <= 0.06:
				ad["falling"] = false
				n.rotation.z = 0.0
				if ad.get("chute") and is_instance_valid(ad["chute"]):
					ad["chute"].queue_free()
					ad["chute"] = null
				if ad.get("smoke") and is_instance_valid(ad["smoke"]):
					ad["smoke"].emitting = true
		else:
			if player.position.distance_to(n.position) < 2.4:
				reserve_ammo = mini(reserve_ammo + 60, 240)
				grenade_count = mini(grenade_count + 1, 5)
				AudioManager.play_sfx("enter_chaos", 1.4, 1.55, -8.0)
				_push_feed(" Recogiste Suministro Aéreo (+60 balas, +1 granada).")
				n.queue_free()
				ammo_drops.remove_at(i)

func _fire_player_weapon() -> void:
	if reload_timer > 0.0:
		return
	if ammo <= 0:
		_reload_weapon(); return
	ammo -= 1
	var w = GameState.get_selected_weapon()
	var dmg = float(w["dmg"]) * (1.0 + (int(GameState.upgrades["damage_lvl"]) - 1) * 0.18)
	if aura_active: dmg *= 1.35
	var col = Color("#facc15")
	var explosive = bool(w["explosive"])
	fire_cd = float(w["fire_rate"])
	if w["id"] == "plasma": col = Color("#38bdf8")
	elif w["id"] == "bazuca": col = Color("#f97316")

	if active_fusion == "condor": col = Color("#fde047"); dmg *= 1.45; fire_cd = 0.11
	elif active_fusion == "oso": col = Color("#ef4444"); dmg *= 1.8; explosive = true; fire_cd = 0.34
	elif active_fusion == "delfin": col = Color("#f472b6"); dmg *= 1.4; fire_cd = 0.15

	# Disparo 3D real: respeta altura Y (dispara hacia abajo desde techos y hacia arriba al cielo!)
	var muzzle_orig = player.position + Vector3(0, 1.25, 0)
	var dir = (aim_world_pos - muzzle_orig)
	dir = dir.normalized() if dir.length() > 0.1 else Vector3(0, 0, -1)
	player_hero.flash_muzzle(col)
	_spawn_projectile(muzzle_orig + dir * 0.85, dir, 56.0, dmg, col, true, explosive)
	AudioManager.play_sfx("rifle" if not explosive else "explosion", 0.95, 1.12, -6.0, in_water)
	screen_shake = maxf(screen_shake, 0.25 if explosive else 0.07)
	if ammo <= 0:
		_reload_weapon()

func _reload_weapon() -> void:
	if reload_timer > 0.0 or ammo >= 30: return
	reload_timer = 1.15
	AudioManager.play_sfx("rifle", 1.55, 1.70, -12.0)

func _throw_grenade() -> void:
	if grenade_cd > 0.0: return
	if grenade_count <= 0:
		_push_feed(" Sin granadas — recoge una Caja de Munición verde.")
		return
	grenade_count -= 1
	grenade_cd = 1.25
	var g = Node3D.new()
	var body = MeshInstance3D.new()
	var sm = SphereMesh.new(); sm.radius = 0.22
	body.mesh = sm
	var bm = StandardMaterial3D.new(); bm.albedo_color = Color("#334155"); bm.metallic = 0.5; bm.roughness = 0.35
	body.material_override = bm
	g.add_child(body)
	var led = MeshInstance3D.new()
	var lm = SphereMesh.new(); lm.radius = 0.09
	led.mesh = lm; led.position = Vector3(0, 0.20, 0)
	led.material_override = _emissive(Color("#ef4444"), 5.5)
	g.add_child(led)
	var glight = OmniLight3D.new()
	glight.light_color = Color("#ef4444"); glight.light_energy = 3.2; glight.omni_range = 4.5
	g.add_child(glight)
	g.position = player.position + Vector3(0, 1.4, 0)
	fx_root.add_child(g)
	var to_t = (aim_world_pos - player.position); to_t.y = 0.0
	var dist = clampf(to_t.length(), 4.5, 22.0)
	var dir = to_t.normalized() if to_t.length() > 0.1 else Vector3(0, 0, -1)
	grenades.append({"node": g, "vel": dir * (dist * 1.15) + Vector3(0, 11.5, 0), "fuse": 1.10, "from_boss": false})

func _launch_boss_bomb(target_pos: Vector3) -> void:
	if not is_instance_valid(boss_node): return
	# Animación rápida de ataque / lanzamiento del Coloso
	if boss_anim:
		for an in boss_anim.get_animation_list():
			var low = an.to_lower()
			if "punch" in low or "attack" in low or "shoot" in low or "hit" in low:
				boss_anim.play(an); break
	var tw = create_tween()
	tw.tween_property(boss_node, "rotation:x", 0.18, 0.12)
	tw.tween_property(boss_node, "rotation:x", 0.0, 0.20)

	var b = Node3D.new()
	var body = MeshInstance3D.new()
	var sm = SphereMesh.new(); sm.radius = 0.36
	body.mesh = sm; body.material_override = _emissive(Color("#ef4444"), 4.2)
	b.add_child(body)
	var bl = OmniLight3D.new(); bl.light_color = Color("#f97316"); bl.light_energy = 4.5; bl.omni_range = 6.0
	b.add_child(bl)
	b.position = boss_node.position + Vector3(0, 3.6, 0)
	fx_root.add_child(b)
	var to_t = (target_pos - boss_node.position); to_t.y = 0.0
	var dist = clampf(to_t.length(), 5.0, 28.0)
	var dir = to_t.normalized() if to_t.length() > 0.1 else Vector3(0, 0, 1)
	AudioManager.play_sfx_distance(player.position, boss_node.position, "explosion", -8.0, 60.0)
	grenades.append({"node": b, "vel": dir * (dist * 0.95) + Vector3(0, 10.5, 0), "fuse": 1.25, "from_boss": true})

func _try_capture_animal() -> void:
	for a in animal_actors:
		if player.position.distance_to(a["node"].position) < 5.5:
			active_fusion = a["id"]
			fusion_timer = 18.0
			player_hero.set_animal_fusion(active_fusion)
			weapon_lbl.text = a["name"]
			AudioManager.play_sfx("enter_chaos", 1.1, 1.25, -4.0)
			_push_feed("FICHAS  ¡TRANSFORMACIÓN 18s: %s!" % a["name"])
			return
	_push_feed("Acércate a un animal 3D en el Bosque o Lago y pulsa [F].")

func _spawn_projectile(pos: Vector3, dir: Vector3, spd: float, dmg: float, col: Color, from_player: bool, explosive: bool) -> void:
	var p = Node3D.new()
	p.position = pos
	# Proyectil estilizado + destello (no un palito feo)
	var core = MeshInstance3D.new()
	var cm = CapsuleMesh.new()
	cm.radius = 0.08 if not explosive else 0.18
	cm.height = 0.75 if not explosive else 0.95
	core.mesh = cm
	core.rotation_degrees.x = 90.0
	core.material_override = _emissive(col, 4.4)
	p.add_child(core)
	fx_root.add_child(p)
	p.look_at(pos + dir)
	projectiles.append({"node": p, "vel": dir * spd, "dmg": dmg, "from_player": from_player, "explosive": explosive, "life": 1.3})

func _spawn_impact_sparks(pos: Vector3, col: Color) -> void:
	var s = MeshInstance3D.new()
	var sm = SphereMesh.new(); sm.radius = 0.25
	s.mesh = sm
	var m = _emissive(col, 4.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.material_override = m
	s.position = pos
	fx_root.add_child(s)
	var tw = create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "scale", Vector3.ONE * 2.4, 0.16)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.16)
	tw.chain().tween_callback(s.queue_free)

func _explode_at(pos: Vector3, radius: float, dmg: float) -> void:
	# Explosión multicapa realista con 3 sistemas de partículas 3D (chispas + fuego + humo oscuro) + luz flash
	var root = Node3D.new()
	root.position = pos + Vector3(0, 0.35, 0)
	fx_root.add_child(root)

	# 1. Chispas incandescentes rápidas
	var sparks = CPUParticles3D.new()
	sparks.one_shot = true; sparks.explosiveness = 0.95; sparks.amount = 34; sparks.lifetime = 0.55
	sparks.direction = Vector3(0, 1, 0); sparks.spread = 85.0
	sparks.initial_velocity_min = 6.0; sparks.initial_velocity_max = 15.0
	sparks.gravity = Vector3(0, -16.0, 0)
	var sp_m = BoxMesh.new(); sp_m.size = Vector3(0.08, 0.08, 0.38)
	sparks.mesh = sp_m; sparks.material_override = _emissive(Color("#fde047"), 5.5)
	root.add_child(sparks); sparks.emitting = true

	# 2. Bolas de fuego naranja-amarillo
	var fire = CPUParticles3D.new()
	fire.one_shot = true; fire.explosiveness = 0.85; fire.amount = 22; fire.lifetime = 0.50
	fire.direction = Vector3(0, 1, 0); fire.spread = 65.0
	fire.initial_velocity_min = 2.0; fire.initial_velocity_max = 6.5
	fire.gravity = Vector3(0, 2.5, 0)
	var fi_m = SphereMesh.new(); fi_m.radius = 0.42
	fire.mesh = fi_m; fire.material_override = _emissive(Color("#f97316"), 4.2)
	root.add_child(fire); fire.emitting = true

	# 3. Nube de humo oscuro denso
	var smoke = CPUParticles3D.new()
	smoke.one_shot = true; smoke.explosiveness = 0.75; smoke.amount = 18; smoke.lifetime = 0.95
	smoke.direction = Vector3(0, 1, 0); smoke.spread = 55.0
	smoke.initial_velocity_min = 1.5; smoke.initial_velocity_max = 4.2
	smoke.gravity = Vector3(0, 3.2, 0)
	var sm_m = SphereMesh.new(); sm_m.radius = 0.65
	var sm_mat = StandardMaterial3D.new()
	sm_mat.albedo_color = Color(0.18, 0.20, 0.24, 0.72)
	sm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm_mat.render_priority = 11
	smoke.mesh = sm_m; smoke.material_override = sm_mat
	root.add_child(smoke); smoke.emitting = true

	var fl = OmniLight3D.new()
	fl.light_color = Color("#fb923c"); fl.light_energy = 10.0; fl.omni_range = radius * 2.2
	root.add_child(fl)
	var tw = create_tween()
	tw.tween_property(fl, "light_energy", 0.0, 0.35)
	tw.tween_interval(0.85)
	tw.tween_callback(root.queue_free)

	AudioManager.play_sfx_distance(player.position, pos, "explosion", -2.0, 68.0)
	screen_shake = maxf(screen_shake, 0.55)
	hitstop_timer = 0.025

	for b in ai_bots:
		if is_instance_valid(b["node"]) and b["node"].position.distance_to(pos) < radius:
			_damage_bot(b, dmg)
	if boss_active and is_instance_valid(boss_node) and boss_node.position.distance_to(pos) < radius + 3.0:
		_damage_boss(dmg)

func _damage_bot(b: Dictionary, dmg: float) -> void:
	b["hp"] -= dmg
	if b["hp"] <= 0.0:
		match_kills += 1
		current_streak += 1
		best_streak_match = max(best_streak_match, current_streak)
		_push_feed(" Eliminaste a %s (Bajas: %d)" % [b["name"], match_kills])
		_spawn_ammo_drop_at(b["node"].position)
		b["hp"] = 100.0
		b["node"].position = Vector3(randf_range(-16, 16), 0.1, randf_range(-10, 10))
	b["lbl"].text = "%s [%d HP]" % [b["name"], int(b["hp"])]

func _damage_boss(dmg: float) -> void:
	var final_dmg = dmg * 0.20 if boss_shield_active else dmg
	boss_hp = maxf(0.0, boss_hp - final_dmg)
	if boss_hp <= 0.0:
		match_bosses += 1
		boss_node.queue_free()
		boss_active = false
		boss_shield_active = false
		boss_hud.visible = false
		if sun: sun.light_color = Color("#fff1d6")
		player_hero.trigger_transformation_fx(Color("#facc15"))
		_push_feed(" ¡JEFE DERROTADO! Obtuviste Núcleo de Poder + Bonus de Fichas al terminar.")

func _on_player_died() -> void:
	match_deaths += 1
	current_streak = 0
	hp = max_hp
	if has_jetpack:
		has_jetpack = false
		player_hero.set_jetpack_visual(false)
		_push_feed(" Caíste en combate y perdiste el Jetpack. Reapareciendo...")
	player.position = Vector3(0.0, 0.5, 6.0)

func _update_traffic_and_animals(delta: float) -> void:
	# Ciclo real de Semáforos (17s): 0-7s EW Verde | 7-8.5s EW Amarillo | 8.5-15.5s NS Verde | 15.5-17s NS Amarillo
	traffic_cycle_t = fmod(traffic_cycle_t + delta, 17.0)
	var ew_green = (traffic_cycle_t < 7.0)
	var ew_yellow = (traffic_cycle_t >= 7.0 and traffic_cycle_t < 8.5)
	var ns_green = (traffic_cycle_t >= 8.5 and traffic_cycle_t < 15.5)
	var ns_yellow = (traffic_cycle_t >= 15.5)
	var col_ew = Color("#22c55e") if ew_green else (Color("#facc15") if ew_yellow else Color("#ef4444"))
	var col_ns = Color("#22c55e") if ns_green else (Color("#facc15") if ns_yellow else Color("#ef4444"))
	for tl in traffic_lights:
		tl["mat_ew"].albedo_color = col_ew; tl["mat_ew"].emission = col_ew
		tl["mat_ns"].albedo_color = col_ns; tl["mat_ns"].emission = col_ns

	var v_roads = [-21.0, 21.0, 42.0, 56.0]
	var h_roads = [-35.0, -14.0, 14.0, 35.0]
	var lane_off = 1.35
	for i in range(vehicles.size()):
		var v = vehicles[i]
		var vn: Node3D = v["node"]
		var d: Vector3 = v["dir"]
		var is_ew = abs(d.x) > 0.5
		v["turn_cd"] = maxf(0.0, float(v.get("turn_cd", 0.0)) - delta)

		# 1. Semáforo en ROJO justo ANTES de entrar al cruce (nunca se frena dentro del cruce!)
		var must_stop = false
		if not (ew_green if is_ew else ns_green):
			for tl in traffic_lights:
				var tp: Vector3 = tl["pos"]
				var ahead = (tp - vn.position).dot(d)
				var lat = abs(vn.position.z - tp.z) if is_ew else abs(vn.position.x - tp.x)
				var stop_min = 5.5 if v["is_transmi"] else 4.2
				var stop_max = 10.5 if v["is_transmi"] else 7.6
				if lat < 2.8 and ahead > stop_min and ahead < stop_max:
					must_stop = true; break

		# 2. COLA REAL con distancia de seguridad (hacen fila detrás del semáforo sin amontonarse JAMÁS!)
		var hard_stop = false
		if not must_stop:
			for j in range(vehicles.size()):
				if i == j: continue
				var od: Vector3 = vehicles[j]["dir"]
				if od.dot(d) < 0.85: continue
				var diff = vehicles[j]["node"].position - vn.position
				var ahead = diff.dot(d)
				var lat = abs(diff.z) if is_ew else abs(diff.x)
				var safe_dist = 15.0 if v["is_transmi"] else (5.8 if bool(v.get("is_moto", false)) else 8.8)
				var min_gap = 12.2 if v["is_transmi"] else (4.2 if bool(v.get("is_moto", false)) else 6.2)
				if lat < 1.35 and ahead > 0.3 and ahead < safe_dist:
					must_stop = true
					if ahead < min_gap:
						hard_stop = true
					break

		if hard_stop:
			v["cur_speed"] = 0.0
		else:
			var target_spd = 0.0 if must_stop else float(v["speed"])
			v["cur_speed"] = lerpf(float(v.get("cur_speed", v["speed"])), target_spd, delta * 7.5)
		vn.position += d * float(v["cur_speed"]) * delta

		# Mantener SIEMPRE clavado sobre el pavimento (clamp oeste a -22.1 para jamás pisar zona verde!)
		var rc = float(v.get("road_coord", 14.0))
		var lo = 1.55 if v["is_transmi"] else 1.25
		if is_ew:
			vn.position.z = rc + (lo if d.x > 0 else -lo)
		else:
			vn.position.x = maxf(-22.1, rc + (lo if d.z < 0 else -lo))

		# 3. Giros limpios de 90° SOLO exactamente sobre una intersección real (con luz VERDE)
		if bool(v.get("can_turn", false)) and float(v["turn_cd"]) <= 0.0 and (ew_green if is_ew else ns_green):
			if is_ew:
				for rx in v_roads:
					if abs(vn.position.x - rx) < 0.65 and randf() < 0.40:
						var choices: Array[Vector3] = []
						if rc > -33.0: choices.append(Vector3(0, 0, -1))
						if rc < 33.0: choices.append(Vector3(0, 0, 1))
						if not choices.is_empty():
							d = choices[randi() % choices.size()]
							v["dir"] = d; v["road_coord"] = rx; v["turn_cd"] = 2.8
							vn.position.x = rx + (lane_off if d.z < 0 else -lane_off)
							vn.rotation.y = atan2(d.x, d.z) + (PI if bool(v.get("is_moto", false)) else 0.0)
						break
			else:
				for rz in h_roads:
					if rz == -14.0: continue # Carril exclusivo TransMilenio en Av. Caracas!
					if abs(vn.position.z - rz) < 0.65 and randf() < 0.40:
						var choices: Array[Vector3] = []
						if rc > -19.0: choices.append(Vector3(-1, 0, 0))
						if rc < 54.0: choices.append(Vector3(1, 0, 0))
						if not choices.is_empty():
							d = choices[randi() % choices.size()]
							v["dir"] = d; v["road_coord"] = rz; v["turn_cd"] = 2.8
							vn.position.z = rz + (lane_off if d.x > 0 else -lane_off)
							vn.rotation.y = atan2(d.x, d.z) + (PI if bool(v.get("is_moto", false)) else 0.0)
						break

		# 4. Borde exacto de la red vial: gira sobre la vía del borde o da vuelta en U en su carril opuesto
		if is_ew:
			if vn.position.x > 56.2:
				if v["is_transmi"]: vn.position.x = -21.0
				else:
					v["dir"] = Vector3(-1, 0, 0); vn.position.x = 55.8; vn.position.z = rc - lane_off
					vn.rotation.y = atan2(-1, 0) + (PI if bool(v.get("is_moto", false)) else 0.0)
			elif vn.position.x < -21.2:
				if v["is_transmi"]: vn.position.x = 56.0
				else:
					v["dir"] = Vector3(1, 0, 0); vn.position.x = -20.8; vn.position.z = rc + lane_off
					vn.rotation.y = atan2(1, 0) + (PI if bool(v.get("is_moto", false)) else 0.0)
		else:
			if vn.position.z > 35.2:
				v["dir"] = Vector3(0, 0, -1); vn.position.z = 34.8; vn.position.x = rc + lane_off
				vn.rotation.y = atan2(0, -1) + (PI if bool(v.get("is_moto", false)) else 0.0)
			elif vn.position.z < -35.2:
				v["dir"] = Vector3(0, 0, 1); vn.position.z = -34.8; vn.position.x = rc - lane_off
				vn.rotation.y = atan2(0, 1) + (PI if bool(v.get("is_moto", false)) else 0.0)

		# 5. ATROPELLO REAL para TODOS los vehículos en movimiento (TransMilenios, carros, policías y motos!)
		if vehicle_hit_cd <= 0.0 and float(v["cur_speed"]) > 1.8 and player.position.y < 1.9:
			var hit_r = 4.0 if v["is_transmi"] else (1.55 if bool(v.get("is_moto", false)) else 2.25)
			if Vector2(vn.position.x - player.position.x, vn.position.z - player.position.z).length() < hit_r:
				vehicle_hit_cd = 0.85
				var knock = d * 16.0 + Vector3(0, 6.8, 0)
				player.velocity += knock
				var v_dmg = 18.0 if v["is_transmi"] else (10.0 if bool(v.get("is_moto", false)) else 14.0)
				hp -= v_dmg
				screen_shake = maxf(screen_shake, 0.35)
				AudioManager.play_sfx("explosion", 1.3, 1.5, -10.0)
				_push_feed(" ¡Te atropelló un vehículo en la vía! (-%d HP)" % int(v_dmg))
				if hp <= 0.0: _on_player_died()

	# Animales caminando y moviéndose naturalmente por el bosque + Delfín y pececitos en el lago
	for a in animal_actors:
		var an: Node3D = a["node"]
		if a["id"] == "delfin":
			an.position.x = LAKE_CENTER.x + cos(t * 0.9) * 4.5
			an.position.z = LAKE_CENTER.z + sin(t * 0.9) * 4.5
			an.position.y = 0.48 + sin(t * 2.8) * 0.14
			an.rotation.y = -t * 0.9
		else:
			var tgt: Vector3 = a["target"]
			var to_t = tgt - an.position; to_t.y = 0.0
			if to_t.length() < 1.5:
				var hm: Vector3 = a["home"]
				a["target"] = Vector3(clampf(hm.x + randf_range(-11, 11), -78.0, -32.0), 0.15, clampf(hm.z + randf_range(-10, 10), -36.0, -4.0))
			else:
				an.position += to_t.normalized() * 2.4 * delta
				an.position.y = 0.15 + abs(sin(t * 6.5)) * 0.08
				an.rotation.y = lerp_angle(an.rotation.y, atan2(to_t.x, to_t.z), delta * 5.0)

	for fi in fish_actors:
		var fn: Node3D = fi["node"]
		var ang = t * float(fi["speed"]) + float(fi["phase"])
		var r = float(fi["radius"])
		fn.position.x = LAKE_CENTER.x + cos(ang) * r
		fn.position.z = LAKE_CENTER.z + sin(ang) * r
		fn.position.y = 0.34 + sin(t * 3.0 + float(fi["phase"])) * 0.05
		fn.rotation.y = -ang + (PI if float(fi["speed"]) < 0.0 else 0.0)

func _update_bots_and_boss(delta: float) -> void:
	# Coloso Mecánico animado: persigue al combatiente MÁS CERCANO (tú o cualquier bot/jugador), lanza BOMBAS y activa ESCUDO!
	if boss_active and is_instance_valid(boss_node):
		boss_bomb_cd = maxf(0.0, boss_bomb_cd - delta)
		if boss_shield_active:
			boss_shield_timer -= delta
			if boss_shield_timer <= 0.0:
				boss_shield_active = false
				if boss_shield_mesh: boss_shield_mesh.visible = false
				if boss_name_lbl: boss_name_lbl.text = "COLOSO MECÁNICO 2600 · AMENAZA ACTIVA"
		else:
			boss_shield_cd -= delta
			if boss_shield_cd <= 0.0:
				boss_shield_active = true
				boss_shield_timer = 5.0
				boss_shield_cd = 14.0
				if boss_shield_mesh: boss_shield_mesh.visible = true
				if boss_name_lbl: boss_name_lbl.text = " COLOSO MECÁNICO 2600 · ESCUDO ACTIVO (80% DEFENSA)"
				_push_feed(" ¡El Coloso activó su Escudo de Energía por 5 segundos!")

		var target_pos = player.position
		var best_d = boss_node.position.distance_to(player.position)
		var target_bot: Dictionary = {}
		for b in ai_bots:
			if is_instance_valid(b["node"]):
				var db = boss_node.position.distance_to(b["node"].position)
				if db < best_d:
					best_d = db; target_pos = b["node"].position; target_bot = b
		var to_t = target_pos - boss_node.position; to_t.y = 0.0
		if to_t.length() > 3.6:
			boss_node.position += to_t.normalized() * 3.8 * delta
			boss_node.rotation.y = lerp_angle(boss_node.rotation.y, atan2(to_t.x, to_t.z), delta * 5.0)
		elif boss_atk_cd <= 0.0:
			boss_atk_cd = 1.6
			if not target_bot.is_empty():
				_damage_bot(target_bot, 35.0)
			else:
				hp -= 16.0
				if hp <= 0.0: _on_player_died()

		# Lanzamiento de BOMBA explosiva del Coloso con movimiento de ataque cada 3.2s
		if boss_bomb_cd <= 0.0 and best_d < 34.0:
			boss_bomb_cd = 3.2
			_launch_boss_bomb(target_pos)

	for b in ai_bots:
		var n: Node3D = b["node"]
		var to_t = b["target"] - n.position; to_t.y = 0.0
		if to_t.length() < 2.0:
			b["target"] = Vector3(randf_range(-18, 22), 0.1, randf_range(-14, 14))
		else:
			n.position += to_t.normalized() * 5.6 * delta
			n.rotation.y = lerp_angle(n.rotation.y, atan2(to_t.x, to_t.z), delta * 7.0)
			b["hero"].play_anim("Run_Shoot")
		b["radar_timer"] = maxf(0.0, float(b.get("radar_timer", 0.0)) - delta)
		b["fire_cd"] -= delta
		if b["fire_cd"] <= 0.0:
			b["fire_cd"] = randf_range(1.6, 3.0)
			# Si el Coloso está cerca, el bot también le dispara al Coloso!
			var aim_p = player.position
			if boss_active and is_instance_valid(boss_node) and n.position.distance_to(boss_node.position) < 22.0 and randf() < 0.5:
				aim_p = boss_node.position + Vector3(0, 1.5, 0)
			var dir = (aim_p - n.position)
			if dir.length() > 0.2 and dir.length() < 28.0:
				b["radar_timer"] = 2.6 # Aparece en el minimapa Warzone solo cuando dispara cerca!
				b["hero"].flash_muzzle(Color("#f87171"))
				_spawn_projectile(n.position + Vector3(0, 1.15, 0), dir.normalized(), 34.0, 10.0, Color("#f87171"), false, false)
				AudioManager.play_sfx_distance(player.position, n.position, "rifle", -5.0, 48.0)

func _update_projectiles_raycast(delta: float) -> void:
	var space = get_world_3d().direct_space_state
	for i in range(projectiles.size() - 1, -1, -1):
		var pr = projectiles[i]
		var n: Node3D = pr["node"]
		var next_pos = n.position + pr["vel"] * delta
		pr["life"] -= delta

		# Raycast físico real: la bala CHOCA contra muros/edificios (NO atraviesa paredes!)
		var rq = PhysicsRayQueryParameters3D.create(n.position, next_pos)
		rq.exclude = [player.get_rid()]
		var wall_hit = space.intersect_ray(rq)
		var hit = not wall_hit.is_empty()
		if hit:
			_spawn_impact_sparks(wall_hit["position"], Color("#fde047"))

		# Impacto en Cajas Secretas (sueltan el Jetpack!)
		if pr["from_player"] and not hit:
			for ci in range(secret_crates.size() - 1, -1, -1):
				var cr = secret_crates[ci]
				if is_instance_valid(cr["node"]) and n.position.distance_to(cr["node"].position + Vector3(0, 1.0, 0)) < 1.8:
					cr["hp"] -= pr["dmg"]
					_spawn_impact_sparks(n.position, Color("#facc15"))
					hit = true
					if cr["hp"] <= 0.0:
						_explode_at(cr["node"].position, 4.5, 0.0)
						cr["node"].queue_free()
						secret_crates.remove_at(ci)
						match_crates += 1
						GameState.stats["crates_broken"] = int(GameState.stats["crates_broken"]) + 1
						has_jetpack = true
						jetpack_fuel = 100.0
						player_hero.set_jetpack_visual(true)
						player_hero.trigger_transformation_fx(Color("#38bdf8"))
						_push_feed(" ¡CAJA SECRETA ROTA! Ganaste JETPACK (Mantén [Espacio] para volar).")
					break

		# Impacto en Bots / Jefe / Jugador
		if pr["from_player"] and not hit:
			for b in ai_bots:
				if is_instance_valid(b["node"]) and Vector2(n.position.x - b["node"].position.x, n.position.z - b["node"].position.z).length() < 1.1:
					_damage_bot(b, pr["dmg"])
					_spawn_impact_sparks(n.position, Color("#f97316"))
					hit = true; break
			if not hit and boss_active and is_instance_valid(boss_node):
				if Vector2(n.position.x - boss_node.position.x, n.position.z - boss_node.position.z).length() < 2.6:
					_damage_boss(pr["dmg"])
					_spawn_impact_sparks(n.position, Color("#c084fc"))
					hit = true
		elif not pr["from_player"] and not hit:
			if Vector2(n.position.x - player.position.x, n.position.z - player.position.z).length() < 0.95:
				hp -= 8.0
				hit = true
				if hp <= 0.0: _on_player_died()

		n.position = next_pos
		if hit or pr["life"] <= 0.0:
			if pr["explosive"]: _explode_at(n.position, 7.5, pr["dmg"])
			n.queue_free()
			projectiles.remove_at(i)

func _update_grenades(delta: float) -> void:
	for i in range(grenades.size() - 1, -1, -1):
		var g = grenades[i]
		var n: Node3D = g["node"]
		g["vel"].y -= 26.0 * delta
		n.position += g["vel"] * delta
		if n.position.y < 0.25:
			n.position.y = 0.25
			g["vel"].y = abs(g["vel"].y) * 0.42
			g["vel"].x *= 0.72; g["vel"].z *= 0.72
		g["fuse"] -= delta
		if g["fuse"] <= 0.0:
			var from_b = bool(g.get("from_boss", false))
			_explode_at(n.position, 7.5 if from_b else 8.5, 45.0 if from_b else 95.0)
			if from_b and player.position.distance_to(n.position) < 6.5:
				hp -= 24.0
				if hp <= 0.0: _on_player_died()
			n.queue_free()
			grenades.remove_at(i)

func _update_hud_values() -> void:
	var mins = int(match_elapsed) / 60
	var secs = int(match_elapsed) % 60
	var k_lim = int(GameState.match_kill_limit)
	var t_lim = int(GameState.match_time_limit)
	var k_str = "%d/%d BAJAS" % [match_kills, k_lim] if k_lim > 0 else "%d BAJAS" % match_kills
	var t_str = "%02d:%02d / %02d:00" % [mins, secs, t_lim] if t_lim > 0 else "%02d:%02d" % [mins, secs]
	score_lbl.text = "%s  ·  %s  ·  %s  ·  RACHA %d" % [GameState.match_mode, k_str, t_str, current_streak]

	if compass_lbl:
		var hdg = int(fposmod(cam_yaw_deg, 360.0))
		var card = "N"
		if hdg >= 45 and hdg < 135: card = "E"
		elif hdg >= 135 and hdg < 225: card = "S"
		elif hdg >= 225 and hdg < 315: card = "W"
		compass_lbl.text = "<   %03d°  ·  [ %s · %03d° ]  ·  %03d°   >" % [(hdg - 30 + 360) % 360, card, hdg, (hdg + 30) % 360]

	hp_bar.value = hp
	var can_fly = has_jetpack or (active_fusion == "condor")
	fuel_bar.visible = can_fly
	fuel_bar.value = jetpack_fuel
	oxy_bar.value = oxygen
	flight_lbl.text = " VUELO ACTIVO (Mantén [Espacio])" if can_fly else "[BLOQ] Vuelo: Rompe Caja Secreta o captura un Ave"
	flight_lbl.add_theme_color_override("font_color", Color("#38bdf8") if can_fly else Color("#94a3b8"))
	ammo_lbl.text = "RECARGANDO..." if reload_timer > 0.0 else "%d | %d" % [ammo, reserve_ammo]
	if btn_grenade_hud:
		btn_grenade_hud.text = "BOMBA\nx%d" % grenade_count
	if btn_aura_hud:
		if aura_active:
			btn_aura_hud.text = "AURA %ds" % int(ceil(aura_timer))
		elif aura_cd > 0.0:
			btn_aura_hud.text = "AURA (%ds)" % int(ceil(aura_cd))
		else:
			btn_aura_hud.text = "AURA"
	if boss_active:
		boss_bar.max_value = boss_max_hp; boss_bar.value = boss_hp
	if minimap_cam and is_instance_valid(minimap_cam):
		minimap_cam.position = Vector3(player.position.x, 65.0, player.position.z)
	if minimap_zone_lbl:
		var dl = Vector2(player.position.x - LAKE_CENTER.x, player.position.z - LAKE_CENTER.z).length()
		if dl < LAKE_RADIUS + 4.0: minimap_zone_lbl.text = "GRAN LAGO ANDINO"
		elif player.position.x < -27.0: minimap_zone_lbl.text = "BOSQUE ANDINO"
		elif abs(player.position.z + 14.0) < 5.0: minimap_zone_lbl.text = "AV. CARACAS · TRANSMILENIO"
		elif player.position.x > 22.0: minimap_zone_lbl.text = "SECTOR ESTE · CALLEJONES"
		else: minimap_zone_lbl.text = "PLAZA DE BOLÍVAR"
	if minimap_ctrl: minimap_ctrl.queue_redraw()

func _draw_minimap() -> void:
	# Overlay táctico estilo Warzone / CoD Mobile dibujado ENCIMA de la cámara ortográfica real 3D!
	var sz = minimap_ctrl.size
	var half_span = 31.0 # Mitad de minimap_cam.size (62.0)
	var to_mm = func(wp: Vector3) -> Vector2:
		var dx = (wp.x - player.position.x) / half_span
		var dz = (wp.z - player.position.z) / half_span
		return Vector2((0.5 + dx * 0.5) * sz.x, (0.5 + dz * 0.5) * sz.y)

	# Borde táctico fino
	minimap_ctrl.draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, 0.28), false, 1.5)

	# Cajas Secretas (diamante dorado) y Suministros Aéreos (cuadro verde)
	for cr in secret_crates:
		if is_instance_valid(cr["node"]):
			var p = to_mm.call(cr["node"].position)
			if Rect2(Vector2.ZERO, sz).has_point(p):
				minimap_ctrl.draw_circle(p, 4.5, Color("#facc15"))
				minimap_ctrl.draw_circle(p, 2.0, Color("#1e293b"))
	for ad in ammo_drops:
		if is_instance_valid(ad["node"]):
			var p = to_mm.call(ad["node"].position)
			if Rect2(Vector2.ZERO, sz).has_point(p):
				minimap_ctrl.draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Color("#22c55e"), true)
				minimap_ctrl.draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Color.WHITE, false, 1.0)

	# Enemigos SOLO aparecen en el radar si dispararon cerca (estilo Warzone!)
	for b in ai_bots:
		if float(b.get("radar_timer", 0.0)) > 0.0:
			var p = to_mm.call(b["node"].position)
			if Rect2(Vector2.ZERO, sz).has_point(p):
				minimap_ctrl.draw_circle(p, 4.2, Color("#ef4444"))
	if boss_active and is_instance_valid(boss_node):
		var bp = to_mm.call(boss_node.position)
		bp = bp.clamp(Vector2(8, 8), sz - Vector2(8, 8))
		minimap_ctrl.draw_circle(bp, 6.0, Color("#c084fc"))

	# Jugador siempre en el centro con flecha direccional y cono de visión blanco
	var c = sz * 0.5
	var aim_dir2 = Vector2(aim_world_pos.x - player.position.x, aim_world_pos.z - player.position.z).normalized()
	if aim_dir2.length() < 0.1: aim_dir2 = Vector2(0, -1)
	var perp = Vector2(-aim_dir2.y, aim_dir2.x)
	var cone = PackedVector2Array([c, c + (aim_dir2 * 26.0) + (perp * 11.0), c + (aim_dir2 * 26.0) - (perp * 11.0)])
	minimap_ctrl.draw_colored_polygon(cone, Color(1, 1, 1, 0.22))
	var arrow = PackedVector2Array([c + aim_dir2 * 8.0, c - aim_dir2 * 5.0 + perp * 5.0, c - aim_dir2 * 2.5, c - aim_dir2 * 5.0 - perp * 5.0])
	minimap_ctrl.draw_colored_polygon(arrow, Color("#4ade80"))
	minimap_ctrl.draw_polyline(arrow, Color.WHITE, 1.2)

func _on_mic_changed(enabled: bool) -> void:
	if btn_mic_hud: btn_mic_hud.text = "MIC ON" if enabled else "MIC OFF"

func _emissive(col: Color, energy: float = 2.4) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = col; m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = energy
	return m

func _styled_bar(fill_col: Color, h: int) -> ProgressBar:
	var pb = ProgressBar.new()
	pb.custom_minimum_size = Vector2(0, h); pb.show_percentage = false
	var bg = StyleBoxFlat.new(); bg.bg_color = Color(0.08, 0.12, 0.18, 0.72); bg.set_corner_radius_all(4)
	var fg = StyleBoxFlat.new(); fg.bg_color = fill_col; fg.set_corner_radius_all(4)
	pb.add_theme_stylebox_override("background", bg); pb.add_theme_stylebox_override("fill", fg)
	return pb

func _hud_panel(tint: Color, radius: int) -> PanelContainer:
	var p = PanelContainer.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = tint; sb.border_color = Color(1, 1, 1, 0.16); sb.set_border_width_all(1); sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10; sb.content_margin_right = 10; sb.content_margin_top = 7; sb.content_margin_bottom = 7
	p.add_theme_stylebox_override("panel", sb)
	return p

func _hud_btn(txt: String, sz: Vector2, bg: Color) -> Button:
	var b = Button.new()
	b.text = txt; b.custom_minimum_size = sz; b.add_theme_font_size_override("font_size", 12); b.add_theme_color_override("font_color", Color.WHITE)
	var sb = StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = Color(1, 1, 1, 0.28); sb.set_border_width_all(1); sb.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", sb)
	return b

func _circle_btn(txt: String, diameter: int, fsize: int = 11) -> Button:
	# Botón circular monocromático translúcido estilo Call of Duty Mobile (un solo tono!)
	var b = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.size = Vector2(diameter, diameter)
	b.add_theme_font_size_override("font_size", fsize)
	b.add_theme_color_override("font_color", Color(1, 1, 1, 0.94))
	var rad = int(diameter * 0.5)
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.09, 0.54)
	sb.border_color = Color(1, 1, 1, 0.44)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(rad)
	var sb_p = sb.duplicate() as StyleBoxFlat
	sb_p.bg_color = Color(1, 1, 1, 0.30)
	sb_p.border_color = Color.WHITE
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb_p)
	return b

func _push_feed(msg: String) -> void:
	killfeed_lines.append(msg)
	if killfeed_lines.size() > 4: killfeed_lines.pop_front()
	if killfeed_lbl: killfeed_lbl.text = "\n".join(killfeed_lines)
