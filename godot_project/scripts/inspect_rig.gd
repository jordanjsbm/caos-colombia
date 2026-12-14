extends SceneTree

func _init() -> void:
	for p in ["res://assets/humans_3d/male_swat.glb", "res://assets/humans_3d/female_soldier.glb"]:
		print("=== MODELO: ", p, " ===")
		var packed = load(p) as PackedScene
		if packed:
			var inst = packed.instantiate()
			_dump(inst)
			inst.free()
	for gp in ["res://assets/quaternius/gun_m4.glb", "res://assets/quaternius/gun_plasma.glb", "res://assets/quaternius/gun_bazuca.glb"]:
		print("=== ARMA: ", gp, " ===")
		var gpack = load(gp) as PackedScene
		if gpack:
			var ginst = gpack.instantiate()
			_dump_bounds(ginst)
			ginst.free()
	quit()

func _dump(n: Node) -> void:
	if n is Skeleton3D:
		var bones: Array[String] = []
		for i in range(n.get_bone_count()):
			bones.append(n.get_bone_name(i))
		print("  BONES (", bones.size(), "): ", ", ".join(bones))
	elif n is AnimationPlayer:
		print("  ANIMS (", n.get_animation_list().size(), "): ", ", ".join(n.get_animation_list()))
	elif n is MeshInstance3D:
		var mats: Array[String] = []
		if n.mesh:
			for s in range(n.mesh.get_surface_count()):
				var m = n.mesh.surface_get_material(s)
				mats.append(m.resource_name if m else "null")
		print("  MESH: ", n.name, " | mats: ", ", ".join(mats))
	for c in n.get_children():
		_dump(c)

func _dump_bounds(n: Node) -> void:
	if n is MeshInstance3D and n.mesh:
		print("  GUN MESH: ", n.name, " | AABB: ", n.mesh.get_aabb())
	for c in n.get_children():
		_dump_bounds(c)
