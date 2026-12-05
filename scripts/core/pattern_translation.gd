class_name PatternTranslation
extends Translation
## Türkçe -> İngilizce çeviri tablosu: birebir eşleşme, satır satır çeviri ve biçim kalıpları.

var _map := {}
var _pats: Array = [] # [RegEx, ingilizce kalıp, %s yuva dizinleri]
var _cache := {}
var _mx := Mutex.new()

func load_dir(dir: String) -> void:
	# dosya adları sabit (en_1..en_9): telefonda paket içi klasör listelemeye güvenme
	for n in range(1, 10):
		var f := dir.path_join("en_%d.tsv" % n)
		if not FileAccess.file_exists(f):
			continue
		var txt := FileAccess.get_file_as_string(f)
		for ln in txt.split("\n"):
			var p := ln.split("\t")
			if p.size() != 2 or p[0] == "":
				continue
			var src := _unesc(p[0])
			var dst := _unesc(p[1])
			_map[src] = dst
			if "%" in src:
				_add_pattern(src, dst)
	# en uzun (en belirgin) kalıp önce
	_pats.sort_custom(func(a, b): return int(a[3]) > int(b[3]))

func _unesc(s: String) -> String:
	return s.replace("\\n", "\n").replace("\\\"", "\"")

const SPEC := "%(?:%|[-0-9.]*[sdf])"

func _add_pattern(src: String, dst: String) -> void:
	var re := RegEx.create_from_string(SPEC)
	var rx := "^"
	var last := 0
	var kinds: Array = []
	var lit := 0
	for m in re.search_all(src):
		var chunk := src.substr(last, m.get_start() - last)
		rx += _escape(chunk)
		lit += chunk.length()
		var sp := m.get_string()
		if sp == "%%":
			rx += "%"
		elif sp.ends_with("s"):
			rx += "(.+?)"
			kinds.append("s")
		elif sp.ends_with("d"):
			rx += "(-?\\d+)"
			kinds.append("d")
		else:
			rx += "(-?[\\d.]+)"
			kinds.append("f")
		last = m.get_end()
	var tail := src.substr(last)
	rx += _escape(tail) + "$"
	lit += tail.length()
	if lit < 2:
		return
	var r := RegEx.create_from_string(rx)
	if r.is_valid():
		# ingilizce kalıpta yuvaları sırayla %s yap (yakalanan metin olduğu gibi konur)
		var d2 := re.sub(dst.replace("%%", "\u0001"), "%s", true).replace("\u0001", "%%")
		_pats.append([r, d2, kinds, lit])

func _escape(s: String) -> String:
	var out := ""
	for c in s:
		if c in "\\^$.|?*+()[]{}":
			out += "\\" + c
		else:
			out += c
	return out

func _get_message(src_message: StringName, _context: StringName) -> StringName:
	return StringName(translate_text(String(src_message)))

func translate_text(s: String) -> String:
	if s.is_empty():
		return s
	if _map.has(s):
		return _map[s]
	# arka plan iş parçacıkları da metin çevirebilir: önbellek kilitli
	_mx.lock()
	var out: String
	if _cache.has(s):
		out = _cache[s]
	else:
		out = _translate(s, 0)
		if _cache.size() > 4000:
			_cache.clear()
		_cache[s] = out
	_mx.unlock()
	return out

func _translate(s: String, depth: int) -> String:
	if _map.has(s):
		return _map[s]
	if depth > 3:
		return s
	for p in _pats:
		var m: RegExMatch = (p[0] as RegEx).search(s)
		if m == null:
			continue
		var args: Array = []
		for i in range(1, m.get_group_count() + 1):
			var g := m.get_string(i)
			args.append(_translate(g, depth + 1) if p[2][i - 1] == "s" else g)
		return String(p[1]) % args
	if "\n" in s:
		var parts := s.split("\n")
		var changed := false
		for i in parts.size():
			var t := _translate(parts[i], depth + 1)
			if t != parts[i]:
				parts[i] = t
				changed = true
		if changed:
			return "\n".join(parts)
	return s
