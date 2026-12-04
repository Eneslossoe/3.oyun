extends Node3D
## Geliştirme: iskelet kemikleri, el eksenleri ve ayakların zemine göre yüksekliği.
var hs := []
var t := 0.0
var step := 0
const ANIMS := ["idle", "combat_idle", "walk", "run", "fight_walk", "attack", "slash", "sit", "talk", "casual_walk", "block"]

func _ready() -> void:
	var x := 0.0
	for id in ["tiro", "doctore", "murmillo", "hoplo", "guard", "townsman", "townswoman", "lanista"]:
		var h := Humanoid.new()
		add_child(h)
		h.setup(id)
		h.position.x = x
		x += 2.0
		hs.append(h)
	var s: Skeleton3D = hs[0].skel
	var names := []
	for i in s.get_bone_count():
		names.append(s.get_bone_name(i))
	print("BONES: ", ", ".join(names))

func _foot_min(h: Humanoid) -> float:
	var s := h.skel
	var m := 99.0
	for b in ["LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
		var i := s.find_bone(b)
		if i >= 0:
			m = minf(m, (s.global_transform * s.get_bone_global_pose(i)).origin.y)
	return m

func _process(delta: float) -> void:
	t += delta
	if t < 0.6:
		return
	if step >= ANIMS.size():
		# el eksenleri (tiro, combat_idle)
		for h in [hs[0]]:
			h.play("combat_idle", 0.0)
		get_tree().quit()
		return
	var an: String = ANIMS[step]
	if t < 0.6 + 0.01:
		pass
	# her animasyonda 10 örnek al
	var res := []
	for h in hs:
		h.play(an, 0.0)
	var mins := {}
	for h in hs:
		mins[h.model_id] = []
	for k in 12:
		for h in hs:
			if not h.has_anim(an):
				continue
			h.anim.seek(h.anim.current_animation_length * k / 12.0, true)
			mins[h.model_id].append(_foot_min(h))
	var line := []
	for id in mins:
		var arr: Array = mins[id]
		if arr.is_empty():
			continue
		line.append("%s min=%.3f avg=%.3f" % [id, arr.min(), arr.reduce(func(a, b): return a + b) / arr.size()])
	print("ANIM ", an, ": ", " | ".join(line))
	step += 1
	t = 0.55
