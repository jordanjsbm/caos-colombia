extends Control

# CAOS COLOMBIA v0.1 — PANTALLA DE REGISTRO / LOGIN LIQUID GLASS + RGB
# - Fondo vivo de Bogotá HD + chispas doradas + tarjeta Liquid Glass con desenfoque real y borde RGB animado.
# - Logo oficial pequeñito arriba + Inputs cristalinos con borde RGB en foco.
# - Solo se registra UNA única vez; queda guardada la sesión en el dispositivo.

var mode: String = "register" # "register" | "login" | "recover"
var bg_rect: TextureRect
var logo_rect: TextureRect
var tab_reg: Button
var tab_log: Button
var title_lbl: Label
var status_lbl: Label
var inp_user: LineEdit
var inp_pass: LineEdit
var opt_question: OptionButton
var inp_answer: LineEdit
var box_secret: VBoxContainer
var box_recover: VBoxContainer
var rec_question_lbl: Label
var rec_hint_lbl: Label
var inp_rec_ans: LineEdit
var inp_rec_newpw: LineEdit
var btn_submit: Button
var btn_forgot: Button
var modal_created: Control
var created_lbl: Label
var last_backup_code: String = ""
var glass_bg: Control
var glass_sb: StyleBoxFlat
var t: float = 0.0
var is_audit: bool = false

const QUESTIONS = [
	"¿Cómo se llama tu mascota (o tu animal favorito)?",
	"¿En qué barrio o ciudad naciste?",
	"¿Cuál es tu comida colombiana favorita?",
	"¿Cuál es tu apodo entre amigos?"
]

func _ready() -> void:
	var args = OS.get_cmdline_user_args() + OS.get_cmdline_args()
	is_audit = ("--audit-auth" in args)
	if not is_audit and (GameState.is_logged_in or ("--audit-lobby" in args) or ("--audit-arena" in args)):
		get_tree().call_deferred("change_scene_to_file", "res://scenes/Intro.tscn")
		return

	_build_ui()
	if not is_audit:
		AudioManager.play_intro_music()
	else:
		await get_tree().create_timer(0.7).timeout
		var img = get_viewport().get_texture().get_image()
		if img: img.save_png("res://audit_auth.png")
		get_tree().quit()

func _process(delta: float) -> void:
	t += delta
	if bg_rect:
		var s = 1.04 + sin(t * 0.25) * 0.025
		bg_rect.scale = Vector2(s, s)
	if logo_rect:
		logo_rect.position.y = sin(t * 2.0) * 2.5
	if glass_sb:
		# Borde RGB fluido y ultra-ligero en móviles (0 costo de GPU!)
		glass_sb.border_color = Color.from_hsv(fmod(t * 0.18, 1.0), 0.85, 1.0, 0.92)

func _build_ui() -> void:
	# 1. Fondo real épico de Bogotá (mismo que el Intro, visible y motivador!)
	bg_rect = TextureRect.new()
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_rect.pivot_offset = Vector2(640, 360)
	if ResourceLoader.exists("res://assets/bg/bogota_bg.jpg"):
		bg_rect.texture = load("res://assets/bg/bogota_bg.jpg")
	add_child(bg_rect)

	var shade = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.05, 0.10, 0.28)
	add_child(shade)

	# 2. Chispas doradas flotando desde abajo (ambiente vivo)
	var sparks = CPUParticles2D.new()
	sparks.position = Vector2(640, 740)
	sparks.amount = 42
	sparks.lifetime = 4.2
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(680, 30)
	sparks.direction = Vector2(0.12, -1.0)
	sparks.spread = 22.0
	sparks.gravity = Vector2(0, -16)
	sparks.initial_velocity_min = 40.0
	sparks.initial_velocity_max = 110.0
	sparks.scale_amount_min = 2.0
	sparks.scale_amount_max = 5.0
	sparks.color = Color(1.0, 0.80, 0.26, 0.85)
	add_child(sparks)

	# 3. Tarjeta central LIQUID GLASS (vidrio líquido con desenfoque real + marco RGB animado)
	var card_root = Control.new()
	card_root.set_anchors_preset(Control.PRESET_CENTER)
	card_root.offset_left = -238; card_root.offset_right = 238
	card_root.offset_top = -275; card_root.offset_bottom = 275
	add_child(card_root)

	var is_mob_auth = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web")
	if not is_mob_auth and ResourceLoader.exists("res://shaders/liquid_glass_rgb.gdshader"):
		var cr = ColorRect.new()
		cr.set_anchors_preset(Control.PRESET_FULL_RECT)
		var sm = ShaderMaterial.new()
		sm.shader = load("res://shaders/liquid_glass_rgb.gdshader")
		cr.material = sm
		card_root.add_child(cr)
		glass_bg = cr
	else:
		var pnl = Panel.new()
		pnl.set_anchors_preset(Control.PRESET_FULL_RECT)
		glass_sb = StyleBoxFlat.new()
		glass_sb.bg_color = Color(0.05, 0.09, 0.17, 0.72)
		glass_sb.border_color = Color("#38bdf8")
		glass_sb.set_border_width_all(2)
		glass_sb.set_corner_radius_all(18)
		pnl.add_theme_stylebox_override("panel", glass_sb)
		card_root.add_child(pnl)
		glass_bg = pnl

	var margin = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	card_root.add_child(margin)

	var vb = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	margin.add_child(vb)

	# Logo oficial pequeñito arriba centrado dentro de la tarjeta
	var logo_wrap = Control.new()
	logo_wrap.custom_minimum_size = Vector2(0, 74)
	vb.add_child(logo_wrap)
	logo_rect = TextureRect.new()
	logo_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists("res://assets/sprites/logo.png"):
		logo_rect.texture = load("res://assets/sprites/logo.png")
	logo_wrap.add_child(logo_rect)

	title_lbl = Label.new()
	title_lbl.text = "CREA TU COMBATIENTE · ID ÚNICO"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 12)
	title_lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
	vb.add_child(title_lbl)

	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	tab_reg = _btn("CREAR CUENTA", Color(0.14, 0.62, 0.94, 0.78), Color("#38bdf8"))
	tab_reg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_reg.pressed.connect(func(): _set_mode("register"))
	tab_log = _btn("INICIAR SESIÓN", Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.25))
	tab_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_log.pressed.connect(func(): _set_mode("login"))
	tabs.add_child(tab_reg); tabs.add_child(tab_log)
	vb.add_child(tabs)

	inp_user = _input_box("👤 Nombre de usuario (ej. JordanBogota)")
	vb.add_child(inp_user)

	inp_pass = _input_box("🔒 Contraseña (mín. 4 caracteres)", true)
	vb.add_child(inp_pass)

	# Sección Pregunta Secreta (para Registro)
	box_secret = VBoxContainer.new()
	box_secret.add_theme_constant_override("separation", 6)
	var sl = Label.new()
	sl.text = "Pregunta secreta (recuperación fácil con pista, sin correo):"
	sl.add_theme_font_size_override("font_size", 11)
	sl.add_theme_color_override("font_color", Color("#e2e8f0"))
	box_secret.add_child(sl)
	opt_question = OptionButton.new()
	opt_question.custom_minimum_size = Vector2(0, 36)
	var osb = _glass_input_style(Color(0.22, 0.74, 0.97, 0.45))
	opt_question.add_theme_stylebox_override("normal", osb)
	opt_question.add_theme_stylebox_override("hover", _glass_input_style(Color("#facc15")))
	for q in QUESTIONS: opt_question.add_item(q)
	box_secret.add_child(opt_question)
	inp_answer = _input_box("💡 Tu respuesta secreta (ej. Firulais)")
	box_secret.add_child(inp_answer)
	vb.add_child(box_secret)

	# Sección Recuperación con Pista Automática
	box_recover = VBoxContainer.new()
	box_recover.add_theme_constant_override("separation", 6)
	box_recover.visible = false
	var btn_find = _btn("🔍 VER MI PREGUNTA Y PISTA", Color(0.95, 0.72, 0.10, 0.55), Color("#facc15"))
	btn_find.pressed.connect(_on_fetch_hint)
	box_recover.add_child(btn_find)
	rec_question_lbl = Label.new()
	rec_question_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	rec_question_lbl.add_theme_font_size_override("font_size", 12)
	rec_question_lbl.add_theme_color_override("font_color", Color.WHITE)
	box_recover.add_child(rec_question_lbl)
	rec_hint_lbl = Label.new()
	rec_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	rec_hint_lbl.add_theme_font_size_override("font_size", 12)
	rec_hint_lbl.add_theme_color_override("font_color", Color("#fde047"))
	box_recover.add_child(rec_hint_lbl)
	inp_rec_ans = _input_box("Respuesta secreta o Código (CAOS-XXXX)")
	box_recover.add_child(inp_rec_ans)
	inp_rec_newpw = _input_box("Nueva contraseña", true)
	box_recover.add_child(inp_rec_newpw)
	vb.add_child(box_recover)

	status_lbl = Label.new()
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	status_lbl.add_theme_font_size_override("font_size", 12)
	status_lbl.add_theme_color_override("font_color", Color("#fde047"))
	vb.add_child(status_lbl)

	btn_submit = _btn("⚡ REGISTRARME Y ENTRAR AL CAOS", Color(0.10, 0.62, 0.96, 0.88), Color("#7dd3fc"))
	btn_submit.custom_minimum_size = Vector2(0, 44)
	btn_submit.pressed.connect(_on_submit)
	vb.add_child(btn_submit)

	btn_forgot = _btn("¿Olvidaste tu contraseña? Recupérala con pista", Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.22))
	btn_forgot.visible = false
	btn_forgot.pressed.connect(func(): _set_mode("recover"))
	vb.add_child(btn_forgot)

	var ver = Label.new()
	ver.text = "CAOS COLOMBIA v0.1"
	ver.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	ver.offset_top = -28; ver.offset_bottom = -8
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver.add_theme_font_size_override("font_size", 11)
	ver.add_theme_color_override("font_color", Color(1, 1, 1, 0.82))
	add_child(ver)

	# Modal de bienvenida con ID único y Código de Respaldo (también Liquid Glass!)
	modal_created = Control.new()
	modal_created.set_anchors_preset(Control.PRESET_CENTER)
	modal_created.offset_left = -225; modal_created.offset_right = 225
	modal_created.offset_top = -135; modal_created.offset_bottom = 135
	modal_created.visible = false
	add_child(modal_created)
	var m_glass = ColorRect.new()
	m_glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists("res://shaders/liquid_glass_rgb.gdshader"):
		var sm2 = ShaderMaterial.new(); sm2.shader = load("res://shaders/liquid_glass_rgb.gdshader")
		m_glass.material = sm2
	modal_created.add_child(m_glass)
	var mm = MarginContainer.new()
	mm.set_anchors_preset(Control.PRESET_FULL_RECT)
	mm.add_theme_constant_override("margin_left", 24); mm.add_theme_constant_override("margin_right", 24)
	mm.add_theme_constant_override("margin_top", 20); mm.add_theme_constant_override("margin_bottom", 20)
	modal_created.add_child(mm)
	var mv = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	mm.add_child(mv)
	created_lbl = Label.new()
	created_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	created_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	created_lbl.add_theme_font_size_override("font_size", 14)
	mv.add_child(created_lbl)
	var b_copy = _btn("📋 COPIAR CÓDIGO DE RESPALDO", Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.30))
	b_copy.pressed.connect(func():
		DisplayServer.clipboard_set(last_backup_code)
		status_lbl.text = "Código copiado: " + last_backup_code
	)
	var b_go = _btn("▶ CONTINUAR A CAOS COLOMBIA", Color(0.14, 0.72, 0.36, 0.90), Color("#86efac"))
	b_go.custom_minimum_size = Vector2(0, 42)
	b_go.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/Intro.tscn"))
	mv.add_child(b_copy); mv.add_child(b_go)

func _set_mode(m: String) -> void:
	mode = m
	status_lbl.text = ""
	box_secret.visible = (m == "register")
	inp_pass.visible = (m != "recover")
	box_recover.visible = (m == "recover")
	btn_forgot.visible = (m == "login")
	if m == "register":
		title_lbl.text = "CREA TU COMBATIENTE · ID ÚNICO"
		btn_submit.text = "⚡ REGISTRARME Y ENTRAR AL CAOS"
	elif m == "login":
		title_lbl.text = "INGRESA CON TU USUARIO Y CONTRASEÑA"
		btn_submit.text = "▶ INICIAR SESIÓN"
	else:
		title_lbl.text = "RECUPERAR CONTRASEÑA CON PISTA"
		btn_submit.text = "🔑 CAMBIAR CONTRASEÑA"

func _on_fetch_hint() -> void:
	status_lbl.text = "Buscando tu pregunta y pista..."
	var r = await FirebaseClient.fetch_recovery_info(inp_user.text)
	if r["ok"]:
		rec_question_lbl.text = "Pregunta: " + r["question"]
		rec_hint_lbl.text = "💡 " + r["hint"]
		status_lbl.text = "Responde abajo o ingresa tu Código de Respaldo."
	else:
		status_lbl.text = r["msg"]

func _on_submit() -> void:
	btn_submit.disabled = true
	if mode == "register":
		status_lbl.text = "Creando tu cuenta y tu ID único..."
		var q = opt_question.get_item_text(opt_question.selected)
		var r = await FirebaseClient.register_account(inp_user.text, inp_pass.text, q, inp_answer.text)
		btn_submit.disabled = false
		if r["ok"]:
			last_backup_code = r["backup_code"]
			created_lbl.text = "🎉 ¡CUENTA CREADA!\n\nTu ID único: %s\nCódigo de Respaldo: %s\n\n(%s)" % [
				r["player_id"], r["backup_code"], r["hint"]
			]
			modal_created.visible = true
		else:
			status_lbl.text = r["msg"]
	elif mode == "login":
		status_lbl.text = "Verificando credenciales..."
		var r = await FirebaseClient.login_account(inp_user.text, inp_pass.text)
		btn_submit.disabled = false
		if r["ok"]:
			get_tree().change_scene_to_file("res://scenes/Intro.tscn")
		else:
			status_lbl.text = r["msg"]
	else:
		status_lbl.text = "Actualizando contraseña..."
		var r = await FirebaseClient.reset_password(inp_user.text, inp_rec_ans.text, inp_rec_newpw.text)
		btn_submit.disabled = false
		status_lbl.text = r["msg"]
		if r["ok"]:
			_set_mode("login")
			status_lbl.text = "¡Listo! Inicia sesión con tu nueva contraseña."

func _glass_input_style(border_col: Color) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.09, 0.16, 0.56)
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 12; sb.content_margin_right = 12
	sb.content_margin_top = 6; sb.content_margin_bottom = 6
	return sb

func _input_box(ph: String, secret: bool = false) -> LineEdit:
	var le = LineEdit.new()
	le.placeholder_text = ph
	le.secret = secret
	le.custom_minimum_size = Vector2(0, 38)
	le.add_theme_font_size_override("font_size", 13)
	le.add_theme_color_override("font_color", Color.WHITE)
	le.add_theme_color_override("font_placeholder_color", Color(0.75, 0.84, 0.94, 0.72))
	le.add_theme_stylebox_override("normal", _glass_input_style(Color(0.30, 0.72, 1.0, 0.42)))
	le.add_theme_stylebox_override("focus", _glass_input_style(Color("#facc15")))
	return le

func _btn(txt: String, bg: Color, border_col: Color) -> Button:
	var b = Button.new()
	b.text = txt; b.custom_minimum_size = Vector2(0, 36)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color.WHITE)
	var sb = StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = border_col
	sb.set_border_width_all(1); sb.set_corner_radius_all(9)
	b.add_theme_stylebox_override("normal", sb)
	var hov = sb.duplicate() as StyleBoxFlat
	hov.bg_color = bg.lightened(0.14); hov.border_color = Color("#facc15")
	b.add_theme_stylebox_override("hover", hov)
	return b
