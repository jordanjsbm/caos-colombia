extends Node3D
class_name HumanHero3D

# PERSONAJE HUMANO 3D MODULAR REAL (1 solo esqueleto estándar Quaternius — CERO cubos de código)
# - Mezcla real de mallas (Cabeza, Torso, Piernas, Botas) de 16 trajes sobre 1 mismo esqueleto de 62 huesos
# - Armas calibradas en Blender 5.3 soldadas al hueso de la palma derecha (Middle1.R) + color personalizable
# - Accesorios 3D reales en huesos Chest/Head (Backpack.glb, Crown.glb)
# - Aura y Transformación estilo Dragon Ball con partículas 3D de llamas + haces de luz verticales + onda expansiva

var base_inst: Node3D
var skel: Skeleton3D
var anim_player: AnimationPlayer
var hand_att: BoneAttachment3D
var head_att: BoneAttachment3D
var chest_att: BoneAttachment3D

var aura_flames: CPUParticles3D
var aura_streaks: CPUParticles3D
var aura_light: OmniLight3D
var muzzle_light: OmniLight3D

var current_anim: String = ""
var current_fusion: String = ""
var has_jetpack_pickup: bool = false
var muzzle_timer: float = 0.0
var shoot_anim_timer: float = 0.0
var base_scale: Vector3 = Vector3.ONE
var pending_custom: Dictionary = {}
var pending_weapon: String = ""

func _ready() -> void:
	_build_dragonball_aura_particles()
	_build_base_skeleton()
	if not pending_custom.is_empty():
		apply_modular_loadout(pending_custom, pending_weapon)

func _build_base_skeleton() -> void:
	var base_pack = load("res://assets/humans_3d/male_swat.glb") as PackedScene
	if not base_pack: return
	base_inst = base_pack.instantiate() as Node3D
	add_child(base_inst)

	skel = _find_skeleton(base_inst)
	anim_player = _find_anim(base_inst)
	if not skel: return

	# Sockets reales en huesos del esqueleto
	hand_att = BoneAttachment3D.new()
	hand_att.bone_name = "Middle1.R"
	skel.add_child(hand_att)

	head_att = BoneAttachment3D.new()
	head_att.bone_name = "Head"
	skel.add_child(head_att)

	chest_att = BoneAttachment3D.new()
	chest_att.bone_name = "Chest"
	skel.add_child(chest_att)

	muzzle_light = OmniLight3D.new()
	muzzle_light.position = Vector3(0.0, 0.0, 0.55)
	muzzle_light.omni_range = 6.0
	muzzle_light.light_energy = 0.0
	hand_att.add_child(muzzle_light)

	play_anim("Idle_Gun_Pointing")

func apply_modular_loadout(custom: Dictionary, weapon_glb: String = "") -> void:
	pending_custom = custom.duplicate(true)
	pending_weapon = weapon_glb
	if not skel: return

	# Limpiar solo mallas trasplantadas anteriores (conservando los BoneAttachment3D)
	for c in skel.get_children():
		if c is MeshInstance3D:
			c.queue_free()

	var h_glb = GameState.get_outfit(int(custom.get("head_idx", 0)))["glb"]
	var b_glb = GameState.get_outfit(int(custom.get("body_idx", 0)))["glb"]
	var l_glb = GameState.get_outfit(int(custom.get("legs_idx", 0)))["glb"]
	var f_glb = GameState.get_outfit(int(custom.get("feet_idx", 0)))["glb"]

	var t_col: Color = custom.get("torso_color", Color("#2563eb"))
	var l_col: Color = custom.get("legs_color", Color("#1e293b"))
	var h_col: Color = custom.get("hair_color", Color("#facc15"))
	var w_col: Color = custom.get("weapon_color", Color("#334155"))

	_transplant_part(h_glb, "head", h_col, true)
	_transplant_part(b_glb, "body", t_col, false)
	_transplant_part(l_glb, "legs", l_col, false)
	_transplant_part(f_glb, "feet", l_col.darkened(0.35), false)

	# Accesorios 3D reales en huesos (CERO cubos de código)
	for c in chest_att.get_children(): c.queue_free()
	for c in head_att.get_children(): c.queue_free()

	if str(custom.get("back_accessory", "Ninguno")) == "Mochila Táctica" or has_jetpack_pickup:
		if ResourceLoader.exists("res://assets/quaternius/Backpack.glb"):
			var bp = (load("res://assets/quaternius/Backpack.glb") as PackedScene).instantiate() as Node3D
			bp.scale = Vector3.ONE * 0.42
			bp.position = Vector3(0.0, 0.08, -0.22)
			bp.rotation_degrees = Vector3(0.0, 180.0, 0.0)
			chest_att.add_child(bp)

	if str(custom.get("head_accessory", "Ninguno")) == "Corona Real":
		if ResourceLoader.exists("res://assets/quaternius/Crown.glb"):
			var cr = (load("res://assets/quaternius/Crown.glb") as PackedScene).instantiate() as Node3D
			cr.scale = Vector3.ONE * 0.22
			cr.position = Vector3(0.0, 0.30, 0.0)
			head_att.add_child(cr)

	if not weapon_glb.is_empty():
		equip_weapon(weapon_glb, w_col)

	var a_col: Color = custom.get("aura_color", Color("#facc15"))
	set_aura_active(bool(GameState.upgrades["supremo_mode"]) or current_fusion != "", a_col, 1.0)

func equip_weapon(glb_path: String, tint: Color = Color("#334155")) -> void:
	if not hand_att: return
	for c in hand_att.get_children():
		if c != muzzle_light:
			c.queue_free()
	if ResourceLoader.exists(glb_path):
		var gpack = load(glb_path) as PackedScene
		if gpack:
			var gun = gpack.instantiate() as Node3D
			gun.position = Vector3(0.0, 0.0, 0.02)
			gun.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			_tint_weapon(gun, tint)
			hand_att.add_child(gun)

func _tint_weapon(n: Node, tint: Color) -> void:
	if n is MeshInstance3D and n.mesh:
		for si in range(n.mesh.get_surface_count()):
			var orig = n.get_active_material(si)
			if orig is StandardMaterial3D and si == 0:
				var m = orig.duplicate() as StandardMaterial3D
				m.albedo_color = m.albedo_color.lerp(tint, 0.55)
				n.set_surface_override_material(si, m)
	for c in n.get_children(): _tint_weapon(c, tint)

func _transplant_part(src_glb: String, kw: String, tint: Color, is_head: bool) -> void:
	if not ResourceLoader.exists(src_glb): return
	var inst = (load(src_glb) as PackedScene).instantiate()
	var found = _find_mesh_by_kw(inst, kw)
	if found:
		var dup = found.duplicate() as MeshInstance3D
		dup.skeleton = NodePath("..")
		if dup.mesh:
			for si in range(dup.mesh.get_surface_count()):
				var orig = dup.get_active_material(si)
				if orig is StandardMaterial3D:
					var mn = orig.resource_name.to_lower()
					if "skin" in mn or "eye" in mn: continue
					if is_head:
						if "hair" in mn or "visor" in mn or "hat" in mn or "swat" == mn:
							var mh = orig.duplicate() as StandardMaterial3D
							mh.albedo_color = mh.albedo_color.lerp(tint, 0.72)
							dup.set_surface_override_material(si, mh)
					else:
						if "black" in mn: continue
						var m2 = orig.duplicate() as StandardMaterial3D
						m2.albedo_color = m2.albedo_color.lerp(tint, 0.80)
						dup.set_surface_override_material(si, m2)
		skel.add_child(dup)
	inst.free()

func _build_dragonball_aura_particles() -> void:
	# 1. Llamaradas de energía 3D subiendo violentamente (estilo Dragon Ball Xenoverse 2)
	aura_flames = CPUParticles3D.new()
	aura_flames.emitting = false
	aura_flames.amount = 42
	aura_flames.lifetime = 0.65
	aura_flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	aura_flames.emission_ring_radius = 0.62
	aura_flames.emission_ring_inner_radius = 0.38
	aura_flames.emission_ring_height = 0.25
	aura_flames.direction = Vector3(0, 1, 0)
	aura_flames.spread = 14.0
	aura_flames.gravity = Vector3(0, 4.5, 0)
	aura_flames.initial_velocity_min = 2.4
	aura_flames.initial_velocity_max = 4.2
	aura_flames.scale_amount_min = 0.10
	aura_flames.scale_amount_max = 0.26
	var fm = SphereMesh.new(); fm.radius = 0.26; fm.height = 0.95
	aura_flames.mesh = fm
	aura_flames.position = Vector3(0, 0.25, 0)
	add_child(aura_flames)

	# 2. Haces de luz / destellos verticales blancos-dorados ascendiendo rápido
	aura_streaks = CPUParticles3D.new()
	aura_streaks.emitting = false
	aura_streaks.amount = 18
	aura_streaks.lifetime = 0.45
	aura_streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	aura_streaks.emission_ring_radius = 0.68
	aura_streaks.emission_ring_inner_radius = 0.35
	aura_streaks.direction = Vector3(0, 1, 0)
	aura_streaks.spread = 6.0
	aura_streaks.gravity = Vector3(0, 8.0, 0)
	aura_streaks.initial_velocity_min = 5.5
	aura_streaks.initial_velocity_max = 8.0
	var sm = CylinderMesh.new(); sm.top_radius = 0.015; sm.bottom_radius = 0.035; sm.height = 1.45
	aura_streaks.mesh = sm
	aura_streaks.position = Vector3(0, 0.2, 0)
	add_child(aura_streaks)

	aura_light = OmniLight3D.new()
	aura_light.position = Vector3(0, 1.15, 0.3)
	aura_light.omni_range = 5.5
	aura_light.light_energy = 0.0
	add_child(aura_light)

func set_aura_active(active: bool, col: Color, intensity: float = 1.0) -> void:
	if aura_flames:
		aura_flames.emitting = active
		var m = StandardMaterial3D.new()
		m.albedo_color = Color(col.r, col.g, col.b, 0.42)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = 2.8 * intensity
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.render_priority = 12
		aura_flames.material_override = m
	if aura_streaks:
		aura_streaks.emitting = active
		var ms = StandardMaterial3D.new()
		ms.albedo_color = Color(1.0, 0.98, 0.90, 0.65)
		ms.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ms.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		ms.emission_enabled = true; ms.emission = col.lerp(Color.WHITE, 0.65); ms.emission_energy_multiplier = 3.6 * intensity
		ms.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ms.render_priority = 13
		aura_streaks.material_override = ms
	if aura_light:
		aura_light.light_color = col
		aura_light.light_energy = 2.8 * intensity if active else 0.0

func trigger_transformation_fx(col: Color) -> void:
	# Onda expansiva estilo Dragon Ball al transformarse o capturar un animal 3D
	var ring = MeshInstance3D.new()
	var tm = TorusMesh.new(); tm.inner_radius = 0.35; tm.outer_radius = 0.65
	ring.mesh = tm
	var mat = StandardMaterial3D.new()
	mat.albedo_color = col; mat.emission_enabled = true; mat.emission = col; mat.emission_energy_multiplier = 5.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	ring.position = Vector3(0, 0.3, 0)
	add_child(ring)
	var tw = create_tween()
	tw.tween_property(ring, "scale", Vector3.ONE * 6.5, 0.42).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_callback(ring.queue_free)

func set_animal_fusion(animal_id: String) -> void:
	current_fusion = animal_id
	scale = base_scale
	match animal_id:
		"condor":
			# Dorado intenso + destellos blancos (estilo Gogeta) + Vuelo
			trigger_transformation_fx(Color("#facc15"))
			set_aura_active(true, Color("#facc15"), 1.6)
		"jaguar":
			trigger_transformation_fx(Color("#f97316"))
			set_aura_active(true, Color("#f97316"), 1.5)
		"oso":
			trigger_transformation_fx(Color("#ef4444"))
			scale = base_scale * 1.18
			set_aura_active(true, Color("#ef4444"), 1.7)
		"delfin":
			trigger_transformation_fx(Color("#f472b6"))
			set_aura_active(true, Color("#ec4899"), 1.5)
		_:
			var sup = bool(GameState.upgrades["supremo_mode"])
			set_aura_active(sup, GameState.customization.get("aura_color", Color("#facc15")), 1.0)

func set_jetpack_visual(enabled: bool) -> void:
	has_jetpack_pickup = enabled
	apply_modular_loadout(GameState.customization, GameState.get_selected_weapon()["glb"])

func flash_muzzle(col: Color = Color("#facc15")) -> void:
	muzzle_timer = 0.09
	shoot_anim_timer = 0.22
	if muzzle_light:
		muzzle_light.light_color = col
		muzzle_light.light_energy = 6.0
	if anim_player and anim_player.has_animation("Idle_Gun_Shoot"):
		current_anim = "Idle_Gun_Shoot"
		anim_player.play("Idle_Gun_Shoot", 0.04)

func show_emoji(emoji_id: String) -> void:
	# Muestra el icono PNG colorido del emote flotando en 3D sobre la cabeza (100% compatible iOS/Android/Web/PC!)
	var map_tex = {
		"fire": "res://assets/sprites/emotes/emote_fire.png",
		"laugh": "res://assets/sprites/emotes/emote_laugh.png",
		"target": "res://assets/sprites/emotes/emote_target.png",
		"bolt": "res://assets/sprites/emotes/emote_bolt.png",
		"crown": "res://assets/sprites/emotes/emote_crown.png"
	}
	var path = str(map_tex.get(emoji_id, ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var sp = Sprite3D.new()
		sp.texture = load(path)
		sp.pixel_size = 0.011
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.no_depth_test = true
		sp.position = Vector3(0, 2.30, 0)
		add_child(sp)
		var tw = create_tween()
		tw.set_parallel(true)
		tw.tween_property(sp, "position:y", 3.35, 1.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(sp, "modulate:a", 0.0, 1.35).set_delay(0.45)
		tw.chain().tween_callback(sp.queue_free)
		return
	var lbl = Label3D.new()
	lbl.text = emoji_id
	lbl.font_size = 56
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.outline_size = 8
	lbl.position = Vector3(0, 2.25, 0)
	add_child(lbl)
	var tw2 = create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(lbl, "position:y", 3.25, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw2.tween_property(lbl, "modulate:a", 0.0, 1.3).set_delay(0.45)
	tw2.chain().tween_callback(lbl.queue_free)

func play_anim(wanted: String) -> void:
	if not anim_player: return
	if shoot_anim_timer > 0.0 and wanted in ["Idle", "Idle_Gun_Pointing"]:
		return
	var target = wanted
	if not anim_player.has_animation(target):
		if wanted == "Run": target = "Run_Shoot"
		elif wanted == "Idle": target = "Idle_Gun_Pointing"
		elif wanted == "Cheer": target = "Wave"
	if anim_player.has_animation(target) and current_anim != target:
		current_anim = target
		var a = anim_player.get_animation(target)
		if target in ["Idle", "Idle_Gun", "Idle_Gun_Pointing", "Run", "Run_Shoot", "Walk"]:
			a.loop_mode = Animation.LOOP_LINEAR
		anim_player.play(target, 0.12)

func trigger_emote() -> void:
	current_anim = ""
	play_anim("Wave")

func _find_mesh_by_kw(n: Node, kw: String) -> MeshInstance3D:
	if n is MeshInstance3D and kw in n.name.to_lower(): return n
	for c in n.get_children():
		var f = _find_mesh_by_kw(c, kw)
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

func _process(delta: float) -> void:
	if shoot_anim_timer > 0.0:
		shoot_anim_timer -= delta
	if muzzle_timer > 0.0:
		muzzle_timer -= delta
		if muzzle_timer <= 0.0 and muzzle_light:
			muzzle_light.light_energy = 0.0
