extends Node3D
class_name KayKitHero3D

# Héroe 3D real KayKit (.glb) + Accesorios Modulares 3D (DBZ, Naruto, Marvel) + Transformaciones Animales + Emojis 3D
var model_root: Node3D
var anim_player: AnimationPlayer
var gear_root: Node3D
var fusion_root: Node3D
var aura_ring: MeshInstance3D
var aura_column: MeshInstance3D
var aura_light: OmniLight3D

var wing_left: Node3D
var wing_right: Node3D
var current_anim: String = ""
var evolution_phase: int = 1
var current_fusion: String = ""
var aura_color: Color = Color(1.0, 0.85, 0.2)
var accent_color: Color = Color(0.22, 0.74, 0.97)
var base_scale: Vector3 = Vector3.ONE
var t: float = 0.0

func _ready() -> void:
	gear_root = Node3D.new()
	gear_root.name = "ModularGear3D"
	add_child(gear_root)

	fusion_root = Node3D.new()
	fusion_root.name = "AnimalFusion3D"
	add_child(fusion_root)

	_build_aura()

func load_hero(glb_path: String, new_aura: Color = Color(1.0, 0.85, 0.2), custom: Dictionary = {}) -> void:
	aura_color = custom.get("primary_color", new_aura)
	accent_color = custom.get("accent_color", Color("#38bdf8"))

	if model_root:
		model_root.queue_free()
		model_root = null
	anim_player = null
	current_anim = ""

	if ResourceLoader.exists(glb_path):
		var packed = load(glb_path) as PackedScene
		if packed:
			model_root = packed.instantiate()
			add_child(model_root)
			anim_player = _find_anim_player(model_root)
			play_anim("Idle")

	if not custom.is_empty():
		apply_customization(custom)
	_update_aura_visual()

func apply_customization(custom: Dictionary) -> void:
	aura_color = custom.get("primary_color", aura_color)
	accent_color = custom.get("accent_color", accent_color)
	if not gear_root:
		return
	for c in gear_root.get_children():
		c.queue_free()

	var head_gear: String = str(custom.get("head_gear", "Ninguno"))
	var back_gear: String = str(custom.get("back_gear", "Ninguno"))
	var chest_gear: String = str(custom.get("chest_gear", "Ninguno"))
	var aura_style: String = str(custom.get("aura_style", "Aura Saiyajin"))

	# === CABEZA (DBZ / Naruto / Cyber) ===
	match head_gear:
		"Saiyajin":
			var hair_grp = Node3D.new()
			hair_grp.position = Vector3(0, 1.88, 0.0)
			var mat_hair = _emissive_mat(aura_color, 1.3 + evolution_phase * 0.5)
			var spikes = [
				[Vector3(0, 0.34, 0), Vector3(0, 0, 0), Vector3(0.24, 0.52, 0.24)],
				[Vector3(-0.22, 0.24, 0.04), Vector3(0, 0, 0.42), Vector3(0.18, 0.44, 0.18)],
				[Vector3(0.22, 0.24, 0.04), Vector3(0, 0, -0.42), Vector3(0.18, 0.44, 0.18)],
				[Vector3(0, 0.22, -0.22), Vector3(-0.48, 0, 0), Vector3(0.20, 0.46, 0.20)],
				[Vector3(-0.18, 0.18, -0.16), Vector3(-0.35, 0, 0.38), Vector3(0.16, 0.38, 0.16)],
				[Vector3(0.18, 0.18, -0.16), Vector3(-0.35, 0, -0.38), Vector3(0.16, 0.38, 0.16)],
				[Vector3(0, 0.20, 0.22), Vector3(0.45, 0, 0), Vector3(0.15, 0.32, 0.15)]
			]
			for sp in spikes:
				var mi = MeshInstance3D.new()
				var cm = CylinderMesh.new()
				cm.top_radius = 0.01
				cm.bottom_radius = sp[2].x
				cm.height = sp[2].y
				mi.mesh = cm
				mi.position = sp[0]
				mi.rotation = sp[1]
				mi.material_override = mat_hair
				hair_grp.add_child(mi)
			gear_root.add_child(hair_grp)

		"Banda Shinobi":
			var band_grp = Node3D.new()
			band_grp.position = Vector3(0, 1.72, 0.0)
			var torus = MeshInstance3D.new()
			var tm = TorusMesh.new()
			tm.inner_radius = 0.28
			tm.outer_radius = 0.36
			torus.mesh = tm
			torus.material_override = _std_mat(accent_color.darkened(0.4), 0.1, 0.6)
			band_grp.add_child(torus)
			# Placa metálica frontal
			var plate = MeshInstance3D.new()
			var pm = BoxMesh.new()
			pm.size = Vector3(0.32, 0.12, 0.07)
			plate.mesh = pm
			plate.position = Vector3(0, 0.0, 0.34)
			plate.material_override = _std_mat(Color(0.82, 0.87, 0.94), 0.85, 0.2)
			band_grp.add_child(plate)
			# Lazos traseros
			for side in [-1, 1]:
				var tail = MeshInstance3D.new()
				var bm = BoxMesh.new()
				bm.size = Vector3(0.08, 0.42, 0.03)
				tail.mesh = bm
				tail.position = Vector3(side * 0.10, -0.18, -0.38)
				tail.rotation = Vector3(-0.35, 0, side * 0.18)
				tail.material_override = _std_mat(accent_color.darkened(0.3), 0.1, 0.7)
				band_grp.add_child(tail)
			gear_root.add_child(band_grp)

		"Scouter":
			var sc = Node3D.new()
			sc.position = Vector3(0.18, 1.66, 0.28)
			var lens = MeshInstance3D.new()
			var lm = BoxMesh.new()
			lm.size = Vector3(0.22, 0.11, 0.04)
			lens.mesh = lm
			var lmat = _emissive_mat(Color("#22c55e"), 2.2)
			lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			lmat.albedo_color.a = 0.65
			lens.material_override = lmat
			sc.add_child(lens)
			var ear = MeshInstance3D.new()
			var em = BoxMesh.new()
			em.size = Vector3(0.08, 0.14, 0.24)
			ear.mesh = em
			ear.position = Vector3(0.14, 0, -0.14)
			ear.material_override = _std_mat(Color(0.85, 0.88, 0.92), 0.6, 0.3)
			sc.add_child(ear)
			gear_root.add_child(sc)

		"Casco Cyber":
			var visor = MeshInstance3D.new()
			var vm = BoxMesh.new()
			vm.size = Vector3(0.56, 0.14, 0.26)
			visor.mesh = vm
			visor.position = Vector3(0, 1.66, 0.22)
			visor.material_override = _emissive_mat(accent_color, 2.5)
			gear_root.add_child(visor)

	# === PECHO (Marvel / Naruto / Táctico) ===
	match chest_gear:
		"Reactor Arc":
			var arc = MeshInstance3D.new()
			var am = CylinderMesh.new()
			am.top_radius = 0.13
			am.bottom_radius = 0.13
			am.height = 0.06
			arc.mesh = am
			arc.rotation_degrees = Vector3(90, 0, 0)
			arc.position = Vector3(0, 1.15, 0.30)
			arc.material_override = _emissive_mat(accent_color, 3.2)
			gear_root.add_child(arc)
		"Chaleco Táctico":
			var vest = MeshInstance3D.new()
			var vm = BoxMesh.new()
			vm.size = Vector3(0.62, 0.44, 0.44)
			vest.mesh = vm
			vest.position = Vector3(0, 1.12, 0.02)
			vest.material_override = _std_mat(Color(0.16, 0.20, 0.24), 0.3, 0.7)
			gear_root.add_child(vest)
		"Sello Chakra":
			var seal = MeshInstance3D.new()
			var sm = TorusMesh.new()
			sm.inner_radius = 0.08
			sm.outer_radius = 0.14
			seal.mesh = sm
			seal.rotation_degrees = Vector3(90, 0, 0)
			seal.position = Vector3(0, 1.14, 0.30)
			seal.material_override = _emissive_mat(aura_color, 2.8)
			gear_root.add_child(seal)

	# === ESPALDA (Jetpack / Capa / Escudo Marvel / Pergamino Naruto) ===
	match back_gear:
		"Jetpack Táctico":
			var jp = Node3D.new()
			jp.position = Vector3(0, 1.15, -0.34)
			for side in [-1, 1]:
				var tank = MeshInstance3D.new()
				var cm = CylinderMesh.new()
				cm.top_radius = 0.11
				cm.bottom_radius = 0.12
				cm.height = 0.52
				tank.mesh = cm
				tank.position = Vector3(side * 0.16, 0, 0)
				tank.material_override = _std_mat(Color(0.24, 0.28, 0.35), 0.75, 0.28)
				jp.add_child(tank)
				var flame = MeshInstance3D.new()
				var fm = CylinderMesh.new()
				fm.top_radius = 0.09
				fm.bottom_radius = 0.01
				fm.height = 0.26
				flame.mesh = fm
				flame.position = Vector3(side * 0.16, -0.36, 0)
				flame.material_override = _emissive_mat(aura_color, 2.8)
				jp.add_child(flame)
			gear_root.add_child(jp)

		"Capa Heroica":
			var cape = MeshInstance3D.new()
			var cm = BoxMesh.new()
			cm.size = Vector3(0.76, 1.18, 0.05)
			cape.mesh = cm
			cape.position = Vector3(0, 0.85, -0.38)
			cape.rotation_degrees = Vector3(14, 0, 0)
			cape.material_override = _std_mat(aura_color.darkened(0.15), 0.1, 0.75)
			gear_root.add_child(cape)

		"Escudo Táctico":
			var sh = Node3D.new()
			sh.position = Vector3(0, 1.14, -0.35)
			sh.rotation_degrees = Vector3(90, 0, 0)
			var outer = MeshInstance3D.new()
			var om = CylinderMesh.new()
			om.top_radius = 0.44
			om.bottom_radius = 0.44
			om.height = 0.06
			outer.mesh = om
			outer.material_override = _std_mat(Color("#dc2626"), 0.7, 0.25)
			sh.add_child(outer)
			var mid = MeshInstance3D.new()
			var mm = CylinderMesh.new()
			mm.top_radius = 0.30
			mm.bottom_radius = 0.30
			mm.height = 0.07
			mid.mesh = mm
			mid.material_override = _std_mat(Color(0.92, 0.94, 0.98), 0.8, 0.2)
			sh.add_child(mid)
			var core = MeshInstance3D.new()
			var cm2 = CylinderMesh.new()
			cm2.top_radius = 0.17
			cm2.bottom_radius = 0.17
			cm2.height = 0.08
			core.mesh = cm2
			core.material_override = _emissive_mat(accent_color, 1.4)
			sh.add_child(core)
			gear_root.add_child(sh)

		"Pergamino Ninja":
			var scr = MeshInstance3D.new()
			var sm = CylinderMesh.new()
			sm.top_radius = 0.13
			sm.bottom_radius = 0.13
			sm.height = 0.95
			scr.mesh = sm
			scr.position = Vector3(0, 1.12, -0.34)
			scr.rotation_degrees = Vector3(0, 0, 68)
			scr.material_override = _std_mat(Color("#b91c1c"), 0.15, 0.65)
			gear_root.add_child(scr)

	if aura_column:
		aura_column.visible = (aura_style != "Ninguna" and evolution_phase >= 4)
	_update_aura_visual()

func set_animal_fusion(animal_id: String) -> void:
	current_fusion = animal_id
	wing_left = null
	wing_right = null
	for c in fusion_root.get_children():
		c.queue_free()

	scale = base_scale
	match animal_id:
		"condor":
			# Alas 3D enormes que aletean de verdad
			var mat_wing = _std_mat(Color(0.12, 0.13, 0.16), 0.2, 0.6)
			var mat_tip = _emissive_mat(Color("#facc15"), 1.8)
			for side in [-1, 1]:
				var pivot = Node3D.new()
				pivot.position = Vector3(side * 0.28, 1.28, -0.25)
				var wing = MeshInstance3D.new()
				var wm = BoxMesh.new()
				wm.size = Vector3(1.55, 0.08, 0.58)
				wing.mesh = wm
				wing.position = Vector3(side * 0.78, 0.08, 0)
				wing.material_override = mat_wing
				pivot.add_child(wing)
				var tip = MeshInstance3D.new()
				var tm = BoxMesh.new()
				tm.size = Vector3(0.45, 0.06, 0.42)
				tip.mesh = tm
				tip.position = Vector3(side * 1.52, 0.12, -0.05)
				tip.material_override = mat_tip
				pivot.add_child(tip)
				fusion_root.add_child(pivot)
				if side == -1:
					wing_left = pivot
				else:
					wing_right = pivot
			aura_color = Color("#facc15")
		"jaguar":
			# Aura felina dorada ultraveloz
			var claws = MeshInstance3D.new()
			var cm = TorusMesh.new()
			cm.inner_radius = 0.78
			cm.outer_radius = 0.92
			claws.mesh = cm
			claws.position = Vector3(0, 0.95, 0)
			claws.material_override = _emissive_mat(Color("#f97316"), 2.4)
			fusion_root.add_child(claws)
			aura_color = Color("#f97316")
		"oso":
			# Transformación gigante blindada
			scale = base_scale * 1.45
			for side in [-1, 1]:
				var pauldron = MeshInstance3D.new()
				var pm = SphereMesh.new()
				pm.radius = 0.34
				pauldron.mesh = pm
				pauldron.position = Vector3(side * 0.52, 1.38, 0)
				pauldron.material_override = _std_mat(Color("#3f2e21"), 0.25, 0.7)
				fusion_root.add_child(pauldron)
			aura_color = Color("#ef4444")
		"delfin":
			# Anillos sónicos rosados acuáticos
			for h in [0.5, 1.15]:
				var ring = MeshInstance3D.new()
				var rm = TorusMesh.new()
				rm.inner_radius = 0.68
				rm.outer_radius = 0.78
				ring.mesh = rm
				ring.position = Vector3(0, h, 0)
				ring.material_override = _emissive_mat(Color("#f472b6"), 2.6)
				fusion_root.add_child(ring)
			aura_color = Color("#f472b6")
		_:
			aura_color = GameState.customization.get("primary_color", Color("#ffd43b"))
	_update_aura_visual()

func show_emoji(emoji_text: String) -> void:
	var lbl = Label3D.new()
	lbl.text = emoji_text
	lbl.font_size = 76
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.outline_size = 10
	lbl.position = Vector3(0, 2.45, 0)
	add_child(lbl)
	var tw = create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", 3.55, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 1.4).set_delay(0.45)
	tw.chain().tween_callback(lbl.queue_free)

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var found = _find_anim_player(c)
		if found:
			return found
	return null

func play_anim(wanted: String) -> void:
	if not anim_player:
		return
	var target = wanted
	if not anim_player.has_animation(target):
		for a in anim_player.get_animation_list():
			if wanted.to_lower() in a.to_lower():
				target = a
				break
	if anim_player.has_animation(target) and current_anim != target:
		current_anim = target
		var anim_res = anim_player.get_animation(target)
		if target in ["Idle", "Running_A", "Walking_A", "Jump_Idle"]:
			anim_res.loop_mode = Animation.LOOP_LINEAR
		anim_player.play(target, 0.14)

func trigger_emote() -> void:
	if anim_player:
		current_anim = ""
		play_anim("Cheer")

func set_evolution(phase: int) -> void:
	evolution_phase = phase
	_update_aura_visual()

func _build_aura() -> void:
	aura_ring = MeshInstance3D.new()
	var torus = TorusMesh.new()
	torus.inner_radius = 0.60
	torus.outer_radius = 0.70
	aura_ring.mesh = torus
	aura_ring.position = Vector3(0, 0.05, 0)
	add_child(aura_ring)

	aura_column = MeshInstance3D.new()
	var cyl = CylinderMesh.new()
	cyl.top_radius = 0.72
	cyl.bottom_radius = 0.56
	cyl.height = 2.0
	aura_column.mesh = cyl
	aura_column.position = Vector3(0, 1.0, 0)
	add_child(aura_column)

	aura_light = OmniLight3D.new()
	aura_light.position = Vector3(0, 1.2, 0.5)
	aura_light.omni_range = 4.2
	add_child(aura_light)
	_update_aura_visual()

func _update_aura_visual() -> void:
	if aura_ring:
		aura_ring.material_override = _emissive_mat(aura_color, 1.2 + (evolution_phase - 1) * 1.1)
	if aura_column:
		var mat = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(aura_color.r, aura_color.g, aura_color.b, 0.08 + (evolution_phase - 1) * 0.06)
		aura_column.material_override = mat
	if aura_light:
		aura_light.light_color = aura_color
		aura_light.light_energy = 0.7 + (evolution_phase - 1) * 0.9

func _std_mat(col: Color, metallic: float = 0.2, rough: float = 0.5) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = rough
	return m

func _emissive_mat(col: Color, energy: float = 1.8) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m

func _process(delta: float) -> void:
	t += delta
	if aura_ring:
		var pulse = 1.0 + sin(t * 4.5) * 0.06
		aura_ring.scale = Vector3.ONE * pulse
	if aura_column and aura_column.visible:
		aura_column.rotation.y += delta * 1.8
	if wing_left and wing_right:
		var flap = sin(t * 11.0) * 0.42
		wing_left.rotation.z = flap
		wing_right.rotation.z = -flap
