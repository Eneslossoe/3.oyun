extends Node3D
var h: Humanoid
var t := 0.0
var idx := 0
const ANIMS := ["combat_idle", "idle", "attack", "fight_walk"]
func _ready() -> void:
	h = Humanoid.new()
	add_child(h)
	h.setup("tiro")
func _axes(s: Skeleton3D, b: String) -> String:
	var i := s.find_bone(b)
	var g: Transform3D = h.global_transform.affine_inverse() * s.global_transform * s.get_bone_global_pose(i)
	var bs := g.basis.orthonormalized()
	return "%s pos=%s X=%s Y=%s Z=%s" % [b, str(g.origin.snapped(Vector3.ONE * 0.01)), str(bs.x.snapped(Vector3.ONE * 0.01)), str(bs.y.snapped(Vector3.ONE * 0.01)), str(bs.z.snapped(Vector3.ONE * 0.01))]
func _process(d: float) -> void:
	t += d
	if t < 0.5:
		return
	if idx >= ANIMS.size():
		get_tree().quit()
		return
	h.play(ANIMS[idx], 0.0)
	h.anim.seek(0.3 if ANIMS[idx] != "attack" else 0.0, true)
	var s := h.skel
	print("== ", ANIMS[idx], " (karakter uzayı: ön=-Z, sağ=+X)")
	for b in ["RightLowerArm", "RightHand", "mixamorig_RightHandMiddle4", "LeftLowerArm", "LeftHand", "mixamorig_LeftHandMiddle4"]:
		print("  ", _axes(s, b))
	idx += 1
	t = 0.3
