extends Node3D
func _ready() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	var vm := Viewmodel.new()
	cam.add_child(vm)
	await get_tree().process_frame
	for m in vm.weapon_holder.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		print("mesh ", mi.name, " visible=", mi.is_visible_in_tree(), " gaabb=", mi.global_transform * mi.get_aabb())
	print("holder children ", vm.weapon_holder.get_children())
	get_tree().quit()
