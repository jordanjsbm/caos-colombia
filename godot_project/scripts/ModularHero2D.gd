extends Node2D
class_name ModularHero2D

# Personaje 2D Ilustrado Articulado estilo Anime/Cómic (outline negro + cel-shading + transformaciones reales)
var cfg: Dictionary = {}
var facing: float = 1.0
var aim_angle: float = 0.0
var is_running: bool = false
var is_flying: bool = false
var in_water: bool = false
var evolution_phase: int = 1
var emote_timer: float = 0.0
var anim_t: float = 0.0

var aura_rect: ColorRect
var aura_mat: ShaderMaterial

func _ready() -> void:
	cfg = GameState.customization.duplicate()
	_setup_aura()

func _setup_aura() -> void:
	aura_rect = ColorRect.new()
	aura_rect.size = Vector2(150, 185)
	aura_rect.position = Vector2(-75, -135)
	aura_rect.z_index = -1
	aura_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aura_mat = ShaderMaterial.new()
	aura_mat.shader = load("res://shaders/aura_anime.gdshader")
	aura_rect.material = aura_mat
	add_child(aura_rect)

func apply_config(new_cfg: Dictionary) -> void:
	cfg = new_cfg.duplicate()
	if aura_mat:
		aura_mat.set_shader_parameter("aura_color", cfg.get("aura_color", Color(1, 0.85, 0.2)))
	queue_redraw()

func trigger_emote() -> void:
	emote_timer = 1.6

func _process(delta: float) -> void:
	anim_t += delta
	if emote_timer > 0.0:
		emote_timer -= delta
	if aura_mat:
		var aura_int = 0.0
		if emote_timer > 0.0:
			aura_int = 2.0
		elif evolution_phase >= 2:
			aura_int = 0.55 + (evolution_phase - 1) * 0.55
		else:
			aura_int = 0.28
		aura_mat.set_shader_parameter("intensity", aura_int)
		aura_mat.set_shader_parameter("aura_color", cfg.get("aura_color", Color(1, 0.85, 0.2)))
	queue_redraw()

func _draw() -> void:
	var primary: Color = cfg.get("primary_color", Color("#1f6feb"))
	var secondary: Color = cfg.get("secondary_color", Color("#f5c518"))
	var hair_col: Color = cfg.get("hair_color", Color("#1a1d26"))
	var aura_col: Color = cfg.get("aura_color", Color("#ffd43b"))
	var skin_col: Color = cfg.get("skin_color", Color("#e8b896"))
	var hair_style: String = cfg.get("hair_style", "Super Saiyajin")
	var outfit: String = cfg.get("outfit_style", "Chaqueta Táctica")
	var outline = Color(0.06, 0.07, 0.10)

	# Transformación real: en Fase 3-4 (Modo Supremo) el cabello brilla dorado/aura y se eriza más
	var super_mode = (evolution_phase >= 3 or emote_timer > 0.0)
	var active_hair = aura_col.lightened(0.2) if super_mode else hair_col

	var bob = sin(anim_t * 3.0) * 2.5
	if is_running:
		bob = abs(sin(anim_t * 13.0)) * -5.0
	elif is_flying:
		bob = sin(anim_t * 9.0) * 4.0

	var sx = facing
	draw_set_transform(Vector2(0, bob), 0.0, Vector2(sx, 1.0))

	# 1. Sombra suave en el suelo
	draw_ellipse_poly(Vector2(0, 4), 26, 7, Color(0, 0, 0, 0.35))

	# 2. Capa Shinobi / Heroica ondeando detrás
	if outfit == "Capa Shinobi" or outfit == "Armadura Reactor":
		var wave = sin(anim_t * (11.0 if is_running or is_flying else 3.2)) * 9.0
		var cape_pts = PackedVector2Array([
			Vector2(-10, -56), Vector2(-36 - abs(wave) * 0.4, -12 + wave),
			Vector2(-14, -6 + wave * 0.4), Vector2(6, -54)
		])
		draw_colored_polygon(cape_pts, secondary.darkened(0.15))
		draw_polyline(cape_pts + PackedVector2Array([cape_pts[0]]), outline, 2.8, true)

	# 3. Jetpack táctico en la espalda + llama al volar
	var jp_rect = Rect2(-24, -56, 14, 30)
	draw_rect(jp_rect, Color(0.20, 0.24, 0.30))
	draw_rect(jp_rect, outline, false, 2.5)
	draw_rect(Rect2(-22, -52, 10, 6), secondary)
	if is_flying:
		var flame_h = 22.0 + sin(anim_t * 40.0) * 8.0
		var fpts = PackedVector2Array([Vector2(-23, -26), Vector2(-17, -26 + flame_h), Vector2(-11, -26)])
		draw_colored_polygon(fpts, aura_col)
		var fcore = PackedVector2Array([Vector2(-20, -26), Vector2(-17, -26 + flame_h * 0.6), Vector2(-14, -26)])
		draw_colored_polygon(fcore, Color(1, 1, 0.9))

	# 4. Piernas articuladas con botas tácticas
	var stride = sin(anim_t * 13.0) * 14.0 if is_running else (8.0 if is_flying else 0.0)
	_draw_leg(Vector2(-7, -24), Vector2(-9 - stride, 0), primary.darkened(0.45), outline)
	_draw_leg(Vector2(7, -24), Vector2(9 + stride, 0), primary.darkened(0.32), outline)

	# 5. Torso / Chaqueta / Armadura Cel-Shaded (2 tonos + contorno tinta)
	var torso_pts = PackedVector2Array([
		Vector2(-16, -60), Vector2(16, -60), Vector2(13, -22), Vector2(-13, -22)
	])
	draw_colored_polygon(torso_pts, primary)
	# Sombra cel-shading lateral
	draw_colored_polygon(PackedVector2Array([Vector2(-16, -60), Vector2(-4, -60), Vector2(-5, -22), Vector2(-13, -22)]), primary.darkened(0.24))
	draw_polyline(torso_pts + PackedVector2Array([torso_pts[0]]), outline, 3.0, true)

	# Detalles de pechera / cinturón / reactor
	draw_rect(Rect2(-13, -28, 26, 6), secondary)
	draw_rect(Rect2(-13, -28, 26, 6), outline, false, 2.0)
	if outfit == "Armadura Reactor":
		draw_circle(Vector2(4, -46), 6.5, aura_col)
		draw_arc(Vector2(4, -46), 6.5, 0, TAU, 16, outline, 2.0)
	else:
		draw_line(Vector2(2, -59), Vector2(2, -28), secondary, 3.2)

	# 6. Cabeza expresiva estilo anime/cómic
	var head_c = Vector2(0, -76)
	draw_circle(head_c, 19.0, skin_col)
	draw_arc(head_c, 19.0, 0, TAU, 28, outline, 3.0)

	if hair_style == "Casco Cyber":
		draw_circle(head_c, 20.0, primary)
		draw_arc(head_c, 20.0, 0, TAU, 28, outline, 3.0)
		draw_rect(Rect2(2, -82, 16, 8), aura_col)
		draw_rect(Rect2(2, -82, 16, 8), outline, false, 2.2)
	else:
		# Ojos anime determinados + cejas + sonrisa confiada
		draw_rect(Rect2(4, -81, 6, 7), Color.WHITE)
		draw_rect(Rect2(6, -79, 4, 5), aura_col if super_mode else Color(0.10, 0.12, 0.18))
		draw_line(Vector2(2, -84), Vector2(13, -82), outline, 2.6)
		draw_arc(Vector2(7, -69), 5.0, 0.2, 2.4, 10, outline, 2.2)

		# Peinado anime (Super Saiyajin o Banda Ninja Konoha)
		var spike_boost = 1.32 if super_mode else 1.0
		if hair_style == "Ninja Konoha":
			draw_rect(Rect2(-19, -89, 38, 8), secondary)
			draw_rect(Rect2(-19, -89, 38, 8), outline, false, 2.2)
			draw_rect(Rect2(4, -88, 12, 6), Color(0.78, 0.84, 0.92))
		var hair_pts = PackedVector2Array([
			Vector2(-20, -78), Vector2(-28 * spike_boost, -94 * spike_boost + 14),
			Vector2(-12, -94), Vector2(-14 * spike_boost, -112 * spike_boost + 14),
			Vector2(0, -96), Vector2(6 * spike_boost, -114 * spike_boost + 14),
			Vector2(14, -95), Vector2(26 * spike_boost, -100 * spike_boost + 10),
			Vector2(18, -82), Vector2(6, -86), Vector2(-12, -84)
		])
		draw_colored_polygon(hair_pts, active_hair)
		draw_polyline(hair_pts + PackedVector2Array([hair_pts[0]]), outline, 2.8, true)

	# 7. Brazo + Rifle táctico apuntando al objetivo
	draw_set_transform(Vector2(0, bob), 0.0, Vector2.ONE)
	var arm_origin = Vector2(4 * sx, -46)
	var gun_dir = Vector2(cos(aim_angle), sin(aim_angle))
	var hand_pos = arm_origin + gun_dir * 22.0
	draw_line(arm_origin, hand_pos, outline, 11.0, true)
	draw_line(arm_origin, hand_pos, primary, 6.5, true)
	# Cuerpo del rifle táctico
	var barrel_end = hand_pos + gun_dir * 24.0
	draw_line(hand_pos - gun_dir * 8.0, barrel_end, outline, 10.0, true)
	draw_line(hand_pos - gun_dir * 6.0, barrel_end - gun_dir * 2.0, Color(0.22, 0.25, 0.30), 6.0, true)
	draw_line(hand_pos + gun_dir * 2.0, hand_pos + gun_dir * 12.0, secondary, 3.0, true)

	# Rayos eléctricos de transformación en Fase 3-4 (Modo Supremo)
	if super_mode:
		for r_i in range(3):
			var ang = anim_t * 6.0 + r_i * 2.1
			var p1 = Vector2(cos(ang) * 34.0, -52.0 + sin(ang * 1.7) * 34.0)
			var p2 = p1 + Vector2(randf_range(-14, 14), randf_range(-18, 18))
			draw_line(p1, p2, Color(0.75, 0.96, 1.0, 0.85), 2.5, true)

func _draw_leg(top: Vector2, foot: Vector2, col: Color, outline: Color) -> void:
	draw_line(top, foot, outline, 13.0, true)
	draw_line(top, foot, col, 8.0, true)
	draw_circle(foot + Vector2(3, -2), 5.5, Color(0.12, 0.14, 0.18))

func draw_ellipse_poly(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts = PackedVector2Array()
	for i in range(18):
		var a = float(i) / 18.0 * TAU
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)
