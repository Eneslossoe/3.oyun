class_name SaveIO
## Güvenilir JSON kaydı: geçici dosyaya yaz -> eskiyi .bak yap -> yerine koy. Her kayıtta bir
## SHA-256 özeti tutulur; bozuk/yarım dosya okunursa .bak kopyasına dönülür.

const SALT := "losso-i-ludus/save/v2"


static func _sum(text: String) -> String:
	return (SALT + text).sha256_text()


static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


static func write_json(path: String, data: Dictionary) -> bool:
	var body := JSON.stringify(data)
	var text := JSON.stringify({"sum": _sum(body), "data": body})
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.flush()
	f.close()
	# yazılanı geri oku: disk dolu/yarım yazma durumunda eski kayda dokunma
	if _parse(FileAccess.get_file_as_string(tmp)).is_empty():
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path) == OK


static func read_json(path: String) -> Dictionary:
	for candidate in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var d := _parse(FileAccess.get_file_as_string(candidate))
		if not d.is_empty():
			return d
		push_warning("SaveIO: %s okunamadı, yedeğe geçiliyor" % candidate)
	return {}


## Özetli biçim ({"sum","data"}) ya da eski düz JSON kaydı.
static func _parse(text: String) -> Dictionary:
	if text.is_empty():
		return {}
	var outer = JSON.parse_string(text)
	if typeof(outer) != TYPE_DICTIONARY:
		return {}
	if outer.has("sum") and outer.has("data") and typeof(outer["data"]) == TYPE_STRING:
		if _sum(outer["data"]) != String(outer["sum"]):
			return {}
		var inner = JSON.parse_string(outer["data"])
		return inner if typeof(inner) == TYPE_DICTIONARY else {}
	return outer
