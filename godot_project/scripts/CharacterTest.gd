extends Node3D

# PRUEBA QUIRÚRGICA DE PERSONALIZACIÓN MODULAR REAL (CERO CUBOS DE CÓDIGO)
# 1 solo Esqueleto Base Estándar mezclando Cabezas, Torsos, Piernas y Botas REALES de distintos trajes Quaternius
# + Mochila 3D real (Backpack.glb) + Corona 3D real (Crown.glb)
# + Armas calibradas en Blender 5.3 soldadas al hueso de la palma derecha (Middle1.R).

var cam: Camera3D

func _ready() -> void:
	_build_studio()

	# Combinación 1: Cabeza Punk + Torso SWAT (azul) + Piernas Hoodie (gris) + Botas Cyber + Mochila 3D + Rifle M4
	_spawn_modular_human(
		Vector3(-1.85, 0.0, 0.0), 22.0,
		"res://assets/humans_3d/male_punk.glb",
		"res://assets/humans_3d/male_swat.glb",
		"res://assets/humans_3d/male_hoodie.glb",
		"res://assets/humans_3d/male_cyber.glb",
		"res://assets/quaternius/gun_m4_grip.glb",
		"Idle_Gun_Pointing",
		Color("#2563eb"), Color("#334155"),
		"backpack", false,
		"MEZCLA 1 (Cabeza Punk +\nTorso SWAT + Piernas Hoodie)"
	)

	# Combinación 2: Cabeza Aventurero + Torso Hoodie (naranja estilo DBZ!) + Piernas SWAT (azul DBZ!) + Botas SWAT + Corona 3D + Plasma
	_spawn_modular_human(
		Vector3(0.0, 0.0, 0.1), 0.0,
		"res://assets/humans_3d/male_adventurer.glb",
		"res://assets/humans_3d/male_hoodie.glb",
		"res://assets/humans_3d/male_swat.glb",
		"res://assets/humans_3d/male_swat.glb",
		"res://assets/quaternius/gun_plasma_grip.glb",
		"Run_Shoot",
		Color("#f97316"), Color("#1d4ed8"),
		"none", true,
		"MEZCLA 2 (Estilo DBZ Naranja/Azul +\nCorona 3D + Plasma en Run_Shoot)"
	)

	# Combinación 3: Cabeza Cyber + Torso Punk (verde militar) + Piernas Cyber (negro) + Botas Adventurer + Mochila 3D + Bazuca
	_spawn_modular_human(
		Vector3(1.85, 0.0, 0.0), -22.0,
		"res://assets/humans_3d/male_cyber.glb",
		"res://assets/humans_3d/male_punk.glb",
		"res://assets/humans_3d/male_cyber.glb",
		"res://assets/humans_3d/male_adventurer.glb",
		"res://assets/quaternius/gun_bazuca_grip.glb",
		"Idle_Gun_Pointing",
		Color("#15803d"), Color("#1e293b"),
		"backpack", false,
		"MEZCLA 3 (Casco Cyber +\nChaqueta Punk + Bazuca)"
	)

	await get_tree().create_timer(0.8).timeout
	var img1 = get_viewport().get_texture().get_image()
	if img1: img1.save_png("res://audit_character_test.png")

	# Acercamiento MACRO a la mano derecha del personaje 1 para auditar el agarre con ojo crítico
	cam.position = Vector3(-0.95, 1.38, 1.55)
	cam.look_at(Vector3(-1.68, 1.24, 0.25))
	await get_tree().create_timer(0.35).timeout
	var img2 = get_viewport().get_texture().get_image()
	if img2: img2.save_png("res://audit_character_closeup.png")

	get_tree().quit()

func _build_studio() -> void:
	var env_node = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#121926")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e2e8f0")
	env.ambient_light_energy = 0.80
	env_node.environment = env
	add_child(env_node)

	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 32, 0)
	sun.light_energy = 1.65
	sun.shadow_enabled = true
	add_child(sun)

	var rim = OmniLight3D.new()
	rim.position = Vector3(0, 3.2, -3.5)
	rim.light_color = Color("#38bdf8")
	rim.light_energy = 2.6
	rim.omni_range = 12.0
	add_child(rim)

	var fl = MeshInstance3D.new()
	var pl = PlaneMesh.new(); pl.size = Vector2(18, 14)
	fl.mesh = pl
	var fm = StandardMaterial3D.new(); fm.albedo_color = Color("#1e293b"); fm.roughness = 0.45
	fl.material_override = fm
	add_child(fl)

	cam = Camera3D.new()
	cam.fov = 38.0
	cam.position = Vector3(0.0, 1.62, 5.1)
	add_child(cam)
	cam.look_at(Vector3(0.0, 1.08, 0.0))

func _spawn_modular_human(pos: Vector3, rot_y: float, head_glb: String, body_glb: String, legs_glb: String, feet_glb: String, gun_glb: String, anim_name: String, torso_col: Color, legs_col: Color, back_item: String, use_crown: bool, caption: String) -> void:
	var root = Node3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y
	add_child(root)

	# 1. Cargar Esqueleto Base Estándar (swat) y vaciar sus mallas originales para vestirlo con piezas reales mezcladas!
	var base_pack = load("res://assets/humans_3d/male_swat.glb") as PackedScene
	var base_inst = base_pack.instantiate() as Node3D
	root.add_child(base_inst)

	var skel = _find_skeleton(base_inst)
	var ap = _find_anim(base_inst)
	if not skel: return

	# Borrar mallas originales del esqueleto base
	for c in skel.get_children():
		if c is MeshInstance3D:
			c.queue_free()

	# 2. Vestir al esqueleto estándar con las 4 piezas reales elegidas (Head, Body, Legs, Feet)
	_transplant_part(skel, head_glb, "head", Color.WHITE)
	_transplant_part(skel, body_glb, "body", torso_col)
	_transplant_part(skel, legs_glb, "legs", legs_col)
	_transplant_part(skel, feet_glb, "feet", legs_col.darkened(0.35))

	if ap and ap.has_animation(anim_name):
		var a = ap.get_animation(anim_name)
		a.loop_mode = Animation.LOOP_LINEAR
		ap.play(anim_name)

	# 3. Soldar Arma calibrada en Blender 5.3 directamente a la palma derecha (Middle1.R)
	var hand_att = BoneAttachment3D.new()
	hand_att.bone_name = "Middle1.R"
	skel.add_child(hand_att)
	if ResourceLoader.exists(gun_glb):
		var gpack = load(gun_glb) as PackedScene
		if gpack:
			var gun = gpack.instantiate() as Node3D
			gun.position = Vector3(0.0, 0.0, 0.02)
			gun.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			hand_att.add_child(gun)

	# 4. Accesorios 3D REALES (Backpack.glb y Crown.glb — CERO cajas hechas en código)
	if back_item == "backpack" and ResourceLoader.exists("res://assets/quaternius/Backpack.glb"):
		var chest_att = BoneAttachment3D.new()
		chest_att.bone_name = "Chest"
		skel.add_child(chest_att)
		var bp = (load("res://assets/quaternius/Backpack.glb") as PackedScene).instantiate() as Node3D
		bp.scale = Vector3.ONE * 0.42
		bp.position = Vector3(0.0, 0.08, -0.22)
		bp.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		chest_att.add_child(bp)

	if use_crown and ResourceLoader.exists("res://assets/quaternius/Crown.glb"):
		var head_att = BoneAttachment3D.new()
		head_att.bone_name = "Head"
		skel.add_child(head_att)
		var cr = (load("res://assets/quaternius/Crown.glb") as PackedScene).instantiate() as Node3D
		cr.scale = Vector3.ONE * 0.22
		cr.position = Vector3(0.0, 0.30, 0.0)
		head_att.add_child(cr)

	var lbl = Label3D.new()
	lbl.text = caption
	lbl.font_size = 22
	lbl.outline_size = 6
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0, 2.28, 0)
	root.add_child(lbl)

func _transplant_part(target_skel: Skeleton3D, src_glb: String, part_keyword: String, tint: Color) -> void:
	if not ResourceLoader.exists(src_glb): return
	var inst = (load(src_glb) as PackedScene).instantiate()
	var found = _find_mesh_by_keyword(inst, part_keyword)
	if found:
		var dup = found.duplicate() as MeshInstance3D
		dup.skeleton = NodePath("..")
		if tint != Color.WHITE and dup.mesh:
			for si in range(dup.mesh.get_surface_count()):
				var orig = dup.get_active_material(si)
				if orig is StandardMaterial3D:
					var mn = orig.resource_name.to_lower()
					if "skin" in mn or "eye" in mn or "hair" in mn or "visor" in mn or "black" in mn:
						continue
					var m2 = orig.duplicate() as StandardMaterial3D
					m2.albedo_color = m2.albedo_color.lerp(tint, 0.82)
					dup.set_surface_override_material(si, m2)
		target_skel.add_child(dup)
	inst.free()

func _find_mesh_by_keyword(n: Node, kw: String) -> MeshInstance3D:
	if n is MeshInstance3D and kw in n.name.to_lower():
		return n
	for c in n.get_children():
		var f = _find_mesh_by_keyword(c, kw)
		if f: return f
	return null

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D: return n
	for c in n.get_children():
		var f = _find_skeleton(c)
		if f: return f
	return null

func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n
	for c in n.get_children():
		var f = _find_anim(c)
		if f: return f
	return null
