extends Node3D
class_name HeroRig3D

# Personaje 3D Cel-Shaded estilo anime / Dragon Ball / Naruto / Marvel
var body_root: Node3D
var head_node: Node3D
var hair_container: Node3D
var cape_node: MeshInstance3D
var jetpack_node: Node3D
var weapon_node: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var aura_ring: MeshInstance3D
var aura_particles: GPUParticles3D

var cel_shader: Shader
var anim_time: float = 0.0
var is_running: bool = false
var is_flying: bool = false
var emote_timer: float = 0.0
var evolution_level: int = 1

func _ready() -> void:
	cel_shader = load("res://shaders/cel_toon.gdshader")
	_build_rig()
	apply_customization(GameState.customization)

func _make_toon_mat(col: Color, rim: Color = Color(1, 0.9, 0.5), emit: float = 0.0) -> ShaderMaterial:
	var mat = ShaderMaterial.new()
	mat.shader = cel_shader
	mat.set_shader_parameter("albedo_color", col)
	mat.set_shader_parameter("rim_color", rim)
	mat.set_shader_parameter("emission_strength", emit)
	return mat

func _build_rig() -> void:
	body_root = Node3D.new()
	add_child(body_root)

	# Piernas
	left_leg = _create_limb(Vector3(-0.18, 0.55, 0), Vector3(0.20, 0.65, 0.22), Color(0.14, 0.16, 0.22))
	right_leg = _create_limb(Vector3(0.18, 0.55, 0), Vector3(0.20, 0.65, 0.22), Color(0.14, 0.16, 0.22))
	body_root.add_child(left_leg)
	body_root.add_child(right_leg)

	# Torso estilizado
	var torso = MeshInstance3D.new()
	var torso_mesh = CapsuleMesh.new()
	torso_mesh.radius = 0.30
	torso_mesh.height = 0.85
	torso.mesh = torso_mesh
	torso.position = Vector3(0, 1.15, 0)
	torso.name = "Torso"
	body_root.add_child(torso)

	# Pechera táctica / Reactor
	var chest = MeshInstance3D.new()
	var chest_mesh = BoxMesh.new()
	chest_mesh.size = Vector3(0.56, 0.42, 0.38)
	chest.mesh = chest_mesh
	chest.position = Vector3(0, 1.24, 0.05)
	chest.name = "ChestArmor"
	body_root.add_child(chest)

	var reactor = MeshInstance3D.new()
	var r_mesh = CylinderMesh.new()
	r_mesh.top_radius = 0.09
	r_mesh.bottom_radius = 0.09
	r_mesh.height = 0.06
	reactor.mesh = r_mesh
	reactor.rotation_degrees = Vector3(90, 0, 0)
	reactor.position = Vector3(0, 1.26, 0.24)
	reactor.name = "Reactor"
	body_root.add_child(reactor)

	# Capa opcional (Naruto / Superhéroe)
	cape_node = MeshInstance3D.new()
	var cape_mesh = BoxMesh.new()
	cape_mesh.size = Vector3(0.66, 0.95, 0.05)
	cape_node.mesh = cape_mesh
	cape_node.position = Vector3(0, 0.98, -0.26)
	cape_node.rotation_degrees = Vector3(10, 0, 0)
	body_root.add_child(cape_node)

	# Jetpack táctico en la espalda
	jetpack_node = Node3D.new()
	jetpack_node.position = Vector3(0, 1.22, -0.28)
	body_root.add_child(jetpack_node)
	for sx in [-0.14, 0.14]:
		var thruster = MeshInstance3D.new()
		var tm = CylinderMesh.new()
		tm.top_radius = 0.09
		tm.bottom_radius = 0.12
		tm.height = 0.52
		thruster.mesh = tm
		thruster.position = Vector3(sx, 0, 0)
		thruster.material_override = _make_toon_mat(Color(0.22, 0.25, 0.32), Color(0.5, 0.85, 1.0))
		jetpack_node.add_child(thruster)

	# Brazos
	left_arm = _create_limb(Vector3(-0.42, 1.38, 0), Vector3(0.18, 0.62, 0.18), Color(0.18, 0.45, 0.9))
	right_arm = _create_limb(Vector3(0.42, 1.38, 0), Vector3(0.18, 0.62, 0.18), Color(0.18, 0.45, 0.9))
	body_root.add_child(left_arm)
	body_root.add_child(right_arm)

	# Rifle táctico en brazo derecho
	weapon_node = Node3D.new()
	weapon_node.position = Vector3(0.02, -0.45, 0.28)
	right_arm.add_child(weapon_node)
	var gun_body = MeshInstance3D.new()
	var gm = BoxMesh.new()
	gm.size = Vector3(0.10, 0.16, 0.78)
	gun_body.mesh = gm
	gun_body.material_override = _make_toon_mat(Color(0.12, 0.13, 0.16), Color(0.95, 0.75, 0.25))
	weapon_node.add_child(gun_body)

	# Cabeza
	head_node = Node3D.new()
	head_node.position = Vector3(0, 1.72, 0)
	body_root.add_child(head_node)

	var head_mesh_inst = MeshInstance3D.new()
	var hm = SphereMesh.new()
	hm.radius = 0.27
	hm.height = 0.54
	head_mesh_inst.mesh = hm
	head_mesh_inst.name = "HeadMesh"
	head_mesh_inst.material_override = _make_toon_mat(Color(0.95, 0.78, 0.64), Color(1, 0.9, 0.8))
	head_node.add_child(head_mesh_inst)

	# Visor / Ojos anime expresivos
	var visor = MeshInstance3D.new()
	var vm = BoxMesh.new()
	vm.size = Vector3(0.38, 0.10, 0.14)
	visor.mesh = vm
	visor.position = Vector3(0, 0.03, 0.21)
	visor.name = "Visor"
	visor.material_override = _make_toon_mat(Color(0.08, 0.85, 1.0), Color(1, 1, 1), 1.4)
	head_node.add_child(visor)

	# Contenedor de peinado anime / casco
	hair_container = Node3D.new()
	head_node.add_child(hair_container)

	# Anillo de aura en los pies + partículas de energía (Dragon Ball)
	aura_ring = MeshInstance3D.new()
	var torus = TorusMesh.new()
	torus.inner_radius = 0.58
	torus.outer_radius = 0.72
	aura_ring.mesh = torus
	aura_ring.position = Vector3(0, 0.06, 0)
	add_child(aura_ring)

	aura_particles = GPUParticles3D.new()
	aura_particles.amount = 36
	aura_particles.lifetime = 0.9
	aura_particles.position = Vector3(0, 0.3, 0)
	var pmat = ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pmat.emission_ring_radius = 0.55
	pmat.emission_ring_inner_radius = 0.25
	pmat.emission_ring_height = 0.15
	pmat.direction = Vector3(0, 1, 0)
	pmat.spread = 15.0
	pmat.initial_velocity_min = 1.6
	pmat.initial_velocity_max = 3.2
	pmat.gravity = Vector3(0, 0.6, 0)
	pmat.scale_min = 0.06
	pmat.scale_max = 0.14
	aura_particles.process_material = pmat
	var pmesh = SphereMesh.new()
	pmesh.radius = 0.5
	pmesh.height = 1.0
	aura_particles.draw_pass_1 = pmesh
	add_child(aura_particles)

func _create_limb(pos: Vector3, sz: Vector3, col: Color) -> Node3D:
	var pivot = Node3D.new()
	pivot.position = pos
	var m = MeshInstance3D.new()
	var bm = CapsuleMesh.new()
	bm.radius = sz.x * 0.55
	bm.height = sz.y
	m.mesh = bm
	m.position = Vector3(0, -sz.y * 0.42, 0)
	m.material_override = _make_toon_mat(col)
	pivot.add_child(m)
	return pivot

func apply_customization(cfg: Dictionary) -> void:
	var primary: Color = cfg.get("primary_color", Color(0.15, 0.55, 0.98))
	var secondary: Color = cfg.get("secondary_color", Color(0.98, 0.80, 0.12))
	var hair_col: Color = cfg.get("hair_color", Color(0.98, 0.85, 0.18))
	var aura_col: Color = cfg.get("aura_color", Color(1.0, 0.82, 0.20))
	var hair_style: String = cfg.get("hair_style", "Super Saiyajin")
	var outfit_style: String = cfg.get("outfit_style", "Armadura Táctica")

	var torso = body_root.get_node("Torso") as MeshInstance3D
	var chest = body_root.get_node("ChestArmor") as MeshInstance3D
	var reactor = body_root.get_node("Reactor") as MeshInstance3D
	torso.material_override = _make_toon_mat(primary, aura_col)
	chest.material_override = _make_toon_mat(secondary, aura_col, 0.15)
	reactor.material_override = _make_toon_mat(aura_col, Color.WHITE, 2.2)

	cape_node.visible = (outfit_style == "Capa Shinobi" or outfit_style == "Armadura Táctica")
	cape_node.material_override = _make_toon_mat(secondary.darkened(0.2), aura_col)

	for arm in [left_arm, right_arm]:
		var am = arm.get_child(0) as MeshInstance3D
		am.material_override = _make_toon_mat(primary, aura_col)

	# Reconstruir peinado anime / casco
	for c in hair_container.get_children():
		c.queue_free()

	if hair_style == "Super Saiyajin":
		var spikes = [
			[Vector3(0, 0.34, -0.02), Vector3(0, 0, 0), 0.16, 0.48],
			[Vector3(-0.18, 0.28, -0.05), Vector3(0, 0, 32), 0.13, 0.40],
			[Vector3(0.18, 0.28, -0.05), Vector3(0, 0, -32), 0.13, 0.40],
			[Vector3(-0.10, 0.26, -0.18), Vector3(-28, 0, 18), 0.12, 0.36],
			[Vector3(0.10, 0.26, -0.18), Vector3(-28, 0, -18), 0.12, 0.36],
			[Vector3(0, 0.24, 0.14), Vector3(24, 0, 0), 0.11, 0.28]
		]
		for sp in spikes:
			var cone = MeshInstance3D.new()
			var cm = CylinderMesh.new()
			cm.top_radius = 0.01
			cm.bottom_radius = sp[2]
			cm.height = sp[3]
			cone.mesh = cm
			cone.position = sp[0]
			cone.rotation_degrees = sp[1]
			cone.material_override = _make_toon_mat(hair_col, Color.WHITE, 0.35)
			hair_container.add_child(cone)
	elif hair_style == "Ninja Konoha":
		# Banda ninja metálica en la frente + mechones
		var band = MeshInstance3D.new()
		var bm = TorusMesh.new()
		bm.inner_radius = 0.23
		bm.outer_radius = 0.29
		band.mesh = bm
		band.position = Vector3(0, 0.11, 0)
		band.material_override = _make_toon_mat(secondary, Color.WHITE, 0.2)
		hair_container.add_child(band)
		for sx in [-0.15, 0.0, 0.15]:
			var cone = MeshInstance3D.new()
			var cm = CylinderMesh.new()
			cm.top_radius = 0.01
			cm.bottom_radius = 0.12
			cm.height = 0.34
			cone.mesh = cm
			cone.position = Vector3(sx, 0.29, -0.04)
			cone.rotation_degrees = Vector3(-18, 0, -sx * 95.0)
			cone.material_override = _make_toon_mat(hair_col, aura_col)
			hair_container.add_child(cone)
	else:
		# Casco Iron / Spidey / Capucha Urbana
		var helmet = MeshInstance3D.new()
		var hlm = SphereMesh.new()
		hlm.radius = 0.30
		hlm.height = 0.60
		helmet.mesh = hlm
		helmet.material_override = _make_toon_mat(primary, secondary, 0.25)
		hair_container.add_child(helmet)

	aura_ring.material_override = _make_toon_mat(aura_col, Color.WHITE, 1.8)
	var pmesh_mat = _make_toon_mat(aura_col, Color.WHITE, 2.5)
	aura_particles.material_override = pmesh_mat

func trigger_emote() -> void:
	emote_timer = 1.6

func _process(delta: float) -> void:
	anim_time += delta
	if emote_timer > 0.0:
		emote_timer -= delta
		body_root.position.y = abs(sin(anim_time * 12.0)) * 0.28
		right_arm.rotation_degrees.x = -125.0 + sin(anim_time * 18.0) * 20.0
		left_arm.rotation_degrees.x = -115.0 - sin(anim_time * 18.0) * 20.0
		aura_ring.scale = Vector3.ONE * (1.25 + sin(anim_time * 16.0) * 0.18)
		return

	aura_ring.scale = Vector3.ONE * (1.0 + sin(anim_time * 4.0) * 0.06)
	if is_flying:
		body_root.position.y = sin(anim_time * 8.0) * 0.08
		left_leg.rotation_degrees.x = 24.0
		right_leg.rotation_degrees.x = 12.0
		right_arm.rotation_degrees.x = -55.0
		left_arm.rotation_degrees.x = 20.0
	elif is_running:
		body_root.position.y = abs(sin(anim_time * 12.0)) * 0.07
		left_leg.rotation_degrees.x = sin(anim_time * 12.0) * 42.0
		right_leg.rotation_degrees.x = -sin(anim_time * 12.0) * 42.0
		left_arm.rotation_degrees.x = -sin(anim_time * 12.0) * 32.0
		right_arm.rotation_degrees.x = -62.0
	else:
		# Pose heroica de Lobby
		body_root.position.y = sin(anim_time * 2.4) * 0.04
		left_leg.rotation_degrees.x = 0.0
		right_leg.rotation_degrees.x = 0.0
		left_arm.rotation_degrees.x = 8.0 + sin(anim_time * 2.0) * 4.0
		right_arm.rotation_degrees.x = -46.0 + sin(anim_time * 2.0) * 3.0
		cape_node.rotation_degrees.x = 12.0 + sin(anim_time * 3.5) * 6.0
