extends Node
## Dil seçimi. Oyunun kaynak dili Türkçe; İngilizce için assets/i18n/*.tsv (Türkçe<TAB>İngilizce).
## Çeviri, arayüz denetimlerinin ve Label3D'lerin kendiliğinden çevirisi üzerinden işler: metin
## birebir bulunmazsa biçim kalıpları ("%s pes etti!") düzenli ifadeyle eşlenir, satırlar ayrı
## ayrı çevrilir. Seslendirme her dilde Türkçe kalır (altyazı çevrilir).

const LANGS := ["tr", "en"]
var _tr: PatternTranslation

func _ready() -> void:
	_tr = PatternTranslation.new()
	_tr.locale = "en"
	_tr.load_dir("res://assets/i18n")
	var lang := String(Game.settings.get("lang", ""))
	if lang == "":
		lang = "tr" if OS.get_locale_language() == "tr" else "en"
		Game.settings["lang"] = lang
	set_lang(lang)

func set_lang(lang: String) -> void:
	Game.settings["lang"] = lang
	# İngilizce tablo yalnız İngilizce seçiliyken sunucuda dursun: Godot, karşılığı olmayan dilde
	# yedek dile (varsayılan "en") düşer; tablo kayıtlı kalırsa Türkçe seçiliyken arayüz İngilizce çıkar.
	var has := TranslationServer.get_translation_object("en") == _tr
	if lang == "en" and not has:
		TranslationServer.add_translation(_tr)
	elif lang != "en" and has:
		TranslationServer.remove_translation(_tr)
	TranslationServer.set_locale(lang)

func lang() -> String:
	return String(Game.settings.get("lang", "tr"))

## Koddan çeviri (denetim dışı metinler için).
func t(s: String) -> String:
	return s if lang() == "tr" else _tr.translate_text(s)

func _exit_tree() -> void:
	# kapanışta betik tabanlı çeviriyi sunucudan çıkar (yoksa çıkışta çöküyor)
	if _tr:
		TranslationServer.remove_translation(_tr)
		_tr = null
