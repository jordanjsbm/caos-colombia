extends Control

# Pantalla de Entrada Épica: Logo HD + Fondo Bogotá + Animación + Botón "ENTRAR AL CAOS"
var bg_rect: TextureRect
var logo_rect: TextureRect
var enter_btn: Button
var flash_rect: ColorRect
var subtitle_lbl: Label
var t: float = 0.0
var entering: bool = false

func _ready() -> void:
	AudioManager.stop_all_sfx()
	AudioManager.stop_ambient()
	AudioManager.play_intro_music()
	_build_ui()
	_play_intro_animation()

func _build_ui() -> void:
	# 1. Fondo Bogotá HD con escala para efecto Ken Burns cinematográfico
	bg_rect = TextureRect.new()
	bg_rect.texture = load("res://assets/bg/bogota_bg.jpg")
	bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_rect.pivot_offset = Vector2(640, 360)
	add_child(bg_rect)

	# 2. Capa de degradado cinematográfico oscuro abajo/arriba para realzar el logo
	var overlay = ColorRect.new()
	overlay.color = Color(0.03, 0.05, 0.09, 0.42)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)

	# 3. Partículas 2D de brasas / chispas doradas flotando
	var sparks = CPUParticles2D.new()
	sparks.position = Vector2(640, 740)
	sparks.amount = 48
	sparks.lifetime = 4.2
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(700, 30)
	sparks.direction = Vector2(0.15, -1.0)
	sparks.spread = 22.0
	sparks.gravity = Vector2(0, -18)
	sparks.initial_velocity_min = 45.0
	sparks.initial_velocity_max = 120.0
	sparks.scale_amount_min = 2.5
	sparks.scale_amount_max = 6.0
	sparks.color = Color(1.0, 0.78, 0.22, 0.85)
	add_child(sparks)

	# 4. Contenedor central vertical
	var vbox = VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.anchor_left = 0.5
	vbox.anchor_right = 0.5
	vbox.anchor_top = 0.5
	vbox.anchor_bottom = 0.5
	vbox.offset_left = -420
	vbox.offset_right = 420
	vbox.offset_top = -270
	vbox.offset_bottom = 270
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 22)
	add_child(vbox)

	# 5. Logo HD CAOS COLOMBIA
	logo_rect = TextureRect.new()
	logo_rect.texture = load("res://assets/sprites/logo.png")
	logo_rect.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo_rect.custom_minimum_size = Vector2(740, 340)
	logo_rect.pivot_offset = Vector2(370, 170)
	vbox.add_child(logo_rect)

	# 6. Botón épico "ENTRAR AL CAOS" (solo logo + botón, limpio y cinematográfico)
	var btn_wrap = CenterContainer.new()
	vbox.add_child(btn_wrap)

	enter_btn = Button.new()
	enter_btn.text = ">  INICIAR CAOS"
	enter_btn.custom_minimum_size = Vector2(248, 52)
	enter_btn.add_theme_font_size_override("font_size", 20)
	enter_btn.add_theme_color_override("font_color", Color(0.06, 0.07, 0.10))
	enter_btn.add_theme_color_override("font_hover_color", Color(0.04, 0.05, 0.08))
	enter_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var normal_style = StyleBoxFlat.new()
	normal_style.bg_color = Color(0.98, 0.80, 0.08)
	normal_style.border_color = Color(1.0, 0.96, 0.72)
	normal_style.set_border_width_all(2)
	normal_style.set_corner_radius_all(6)
	normal_style.shadow_color = Color(1.0, 0.68, 0.0, 0.55)
	normal_style.shadow_size = 14

	var hover_style = normal_style.duplicate()
	hover_style.bg_color = Color(1.0, 0.92, 0.25)
	hover_style.shadow_size = 28

	var pressed_style = normal_style.duplicate()
	pressed_style.bg_color = Color(0.95, 0.65, 0.04)

	enter_btn.add_theme_stylebox_override("normal", normal_style)
	enter_btn.add_theme_stylebox_override("hover", hover_style)
	enter_btn.add_theme_stylebox_override("pressed", pressed_style)
	enter_btn.pressed.connect(_on_enter_pressed)
	btn_wrap.add_child(enter_btn)

	# Versión en texto blanco pequeño abajo
	var ver_lbl = Label.new()
	ver_lbl.text = GameState.GAME_VERSION
	ver_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	ver_lbl.offset_top = -34
	ver_lbl.offset_bottom = -12
	ver_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver_lbl.add_theme_font_size_override("font_size", 13)
	ver_lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	add_child(ver_lbl)

	# 8. Flash cinematográfico de transición
	flash_rect = ColorRect.new()
	flash_rect.color = Color(1.0, 0.92, 0.65, 0.0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(flash_rect)

func _play_intro_animation() -> void:
	logo_rect.scale = Vector2(0.55, 0.55)
	logo_rect.modulate.a = 0.0
	enter_btn.modulate.a = 0.0

	var tw = create_tween().set_parallel(true)
	tw.tween_property(logo_rect, "scale", Vector2.ONE, 0.85).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(logo_rect, "modulate:a", 1.0, 0.6)
	tw.tween_property(enter_btn, "modulate:a", 1.0, 0.7).set_delay(0.45)

func _process(delta: float) -> void:
	t += delta
	if not entering:
		# Movimiento suave del fondo y respiración épica del logo
		bg_rect.scale = Vector2.ONE * (1.05 + sin(t * 0.35) * 0.025)
		logo_rect.position.y = sin(t * 2.2) * 5.0
		var glow = 1.0 + sin(t * 3.8) * 0.08
		logo_rect.modulate = Color(glow, glow, glow, logo_rect.modulate.a)

func _on_enter_pressed() -> void:
	if entering:
		return
	entering = true
	enter_btn.disabled = true

	# ¡Sonido épico real de impacto + arranque de música Hip-Hop Rock!
	AudioManager.play_sfx("enter_chaos", 0.96, 1.02, 2.0)
	AudioManager.play_lobby_music(0)

	var tw = create_tween()
	tw.set_parallel(true)
	tw.tween_property(logo_rect, "scale", Vector2(1.22, 1.22), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(flash_rect, "color:a", 0.95, 0.38)
	tw.chain().tween_callback(func():
		get_tree().change_scene_to_file("res://scenes/Lobby.tscn")
	)
