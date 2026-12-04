extends Node
## Geliştirme: gen_voices.py ile oyundaki cümle bölme ve dosya adları birebir aynı mı?
func _ready() -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/voice_manifest.json"))
	var ok := 0
	var miss := 0
	for v in m:
		for k in m[v]:
			var s: String = m[v][k]
			var sp := Voice.split(s)
			if sp.size() != 1 or sp[0] != s:
				print("BÖLME FARKI: ", v, " | ", s, " -> ", sp)
			if Voice._clip(v, s) != null:
				ok += 1
			else:
				miss += 1
				if miss < 6:
					print("EKSİK: ", v, " | ", s, " key=", (v + "|" + s).md5_text().substr(0, 12), " py=", k)
	print("bulunan=", ok, " eksik=", miss)
	# örnek replik kapsamı
	var samples := [["doctore", "Sen! Orada dikilip duruyorsun! " + Lines.DOCTORE_SCOLD[1]], ["doctore", "Brennus! Bu tiro seninle kılıç çalışacak. Kemiklerini kırma."], ["guard", Lines.GUARD_BLOCK], ["praeco", Lines.ARENA_ANNOUNCE[2] % "Thraex Kaeso"], ["lydia", "Efes bağlarının en iyisi! Sulandırılmış elbette, gladyatör kafası lazım sana."], ["juba", Lines.COMRADE_LINES[3]]]
	for smp in samples:
		var parts := Voice.split(smp[1])
		var have := []
		for s in parts:
			have.append(Voice._clip(smp[0], s) != null)
		print(smp[0], ": ", parts, " ", have)
	Voice.speak("doctore", Lines.DOCTORE_ROLLCALL)
	await get_tree().create_timer(0.5).timeout
	print("konuşuyor=", Voice.is_speaking())
	get_tree().quit()
