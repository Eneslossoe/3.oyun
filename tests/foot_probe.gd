extends Node3D
## Geliştirme: her animasyonda taban yüksekliği (ayak düzeltmesi öncesi/sonrası).
var hs := []
var t := 0.0
var step := 0
const ANIMS := ["idle", "combat_idle", "walk", "run", "fight_walk", "attack", "slash", "sit", "talk", "casual_walk", "block", "cheer", "shout", "heavy", "hit", "wave"]

func _ready() -> void:
	var x := 0.0
	for id in ["tiro", "doctore", "murmillo", "hoplo", "guard", "townsman", "townswoman", "lanista"]:
		var h := Humanoid.new()
		add_child(h)
		h.setup(id)
		h.position.x = x
		x += 2.0
		hs.append(h)
		# dinlenme pozu: mesh tabanı
		var mn := 99.0
		for m in h.mesh_instances:
			var a: AABB = h._rel_xform(m) * m.get_aabb()
			mn = minf(mn, a.position.y)
		var rest := []
		for f in h._feet:
			rest.append("%s=%.3f" % [h.skel.get_bone_name(f[0]), f[1]])
		print("REST ", h.model_id, " mesh_min=%.3f " % mn, " ".join(rest))

func _process(_delta: float) -> void:
	t += _delta
	if t < 0.5:
		return
	if step >= ANIMS.size():
		get_tree().quit()
		return
	var an: String = ANIMS[step]
	var line := []
	for h in hs:
		if not h.has_anim(an):
			continue
		h.play(an, 0.0)
		var arr := []
		for k in 12:
			h.anim.seek(h.anim.current_animation_length * k / 12.0, true)
			arr.append(h.sole_height())
		line.append("%s %.3f/%.3f" % [h.model_id, arr.min(), arr.max()])
	print("ANIM %-12s " % an, " | ".join(line))
	step += 1
