class_name DB
## Oyun verileri: eşyalar, rütbeler, görevler, rakipler.

const RANKS := [
	{"lv": 1, "name": "Tiro", "tr": "Acemi (Tiro)"},
	{"lv": 4, "name": "Novicius", "tr": "Çaylak Gladyatör"},
	{"lv": 7, "name": "Gladiator", "tr": "Gladyatör"},
	{"lv": 11, "name": "Veteranus", "tr": "Kıdemli Gladyatör"},
	{"lv": 15, "name": "Primus Palus", "tr": "Birinci Palus"},
	{"lv": 20, "name": "Campione", "tr": "Efes Şampiyonu"},
]

const ORIGINS := {
	"trak": {"tr": "Trakyalı", "desc": "Çevik ve sert. +2 Çeviklik, +1 Güç", "str": 1, "agi": 2, "end": 0, "tec": 0, "model": "tiro"},
	"gal": {"tr": "Galyalı", "desc": "İri ve dayanıklı. +2 Dayanıklılık, +1 Güç", "str": 1, "agi": 0, "end": 2, "tec": 0, "model": "tiro"},
	"yunan": {"tr": "İyonyalı Yunan", "desc": "Okumuş, disiplinli. +2 Teknik, +1 Çeviklik", "str": 0, "agi": 1, "end": 0, "tec": 2, "model": "tiro"},
	"nubya": {"tr": "Nubyalı", "desc": "Güçlü kollar. +2 Güç, +1 Dayanıklılık", "str": 2, "agi": 0, "end": 1, "tec": 0, "model": "tiro"},
}

# type: weapon / shield / armor / food / potion
const ITEMS := {
	# --- Silahlar ---
	"fists": {"type": "weapon", "tr": "Çıplak Yumruk", "dmg": 5, "speed": 1.3, "reach": 1.6, "lv": 1, "price": 0, "color": Color(0.62, 0.43, 0.31), "desc": "Doktore sana kılıç verene dek yumrukların var."},
	"rudis": {"type": "weapon", "tr": "Rudis (Tahta Kılıç)", "dmg": 8, "speed": 1.0, "reach": 2.1, "lv": 2, "price": 0, "color": Color(0.55, 0.38, 0.2), "desc": "Okulun talim kılıcı. Ağırdır, kesmez."},
	"gladius": {"type": "weapon", "tr": "Gladius", "dmg": 15, "speed": 1.1, "reach": 2.2, "lv": 3, "price": 60, "color": Color(0.8, 0.8, 0.85), "desc": "Roma'nın kısa kılıcı. Hızlı ve ölümcül."},
	"sica": {"type": "weapon", "tr": "Sica (Trak Kılıcı)", "dmg": 19, "speed": 1.2, "reach": 2.2, "lv": 5, "price": 160, "color": Color(0.75, 0.78, 0.9), "desc": "Kavisli Trak bıçağı. Kalkan arkasına uzanır."},
	"spatha": {"type": "weapon", "tr": "Spatha", "dmg": 24, "speed": 0.95, "reach": 2.6, "lv": 8, "price": 320, "color": Color(0.85, 0.85, 0.9), "desc": "Uzun süvari kılıcı. Menzil sağlar."},
	"kopis": {"type": "weapon", "tr": "Sparta Kopisi", "dmg": 31, "speed": 1.05, "reach": 2.4, "lv": 13, "price": 650, "color": Color(0.7, 0.72, 0.78), "desc": "Lakonya demircilerinden. Ağır, öne eğik ağız."},
	"champion_gladius": {"type": "weapon", "tr": "Altın Kabzalı Gladius", "dmg": 40, "speed": 1.2, "reach": 2.4, "lv": 18, "price": 1400, "color": Color(1.0, 0.85, 0.4), "desc": "Şampiyonlara layık bir kılıç."},
	# --- Kalkanlar ---
	"none": {"type": "shield", "tr": "Kalkansız (Önkol Gardı)", "block": 0.2, "lv": 1, "price": 0, "color": Color(0.62, 0.43, 0.31), "desc": "Kollarınla korunursun. Darbelerin çoğu geçer."},
	"wicker": {"type": "shield", "tr": "Hasır Talim Kalkanı", "block": 0.45, "lv": 3, "price": 0, "color": Color(0.6, 0.5, 0.3), "desc": "Söğüt dalından örülmüş."},
	"parma": {"type": "shield", "tr": "Parma (Yuvarlak Kalkan)", "block": 0.6, "lv": 4, "price": 90, "color": Color(0.55, 0.3, 0.2), "desc": "Küçük, çevik bir kalkan."},
	"scutum": {"type": "shield", "tr": "Scutum", "block": 0.75, "lv": 6, "price": 260, "color": Color(0.6, 0.1, 0.08), "desc": "Büyük kavisli lejyoner kalkanı."},
	"aspis": {"type": "shield", "tr": "Sparta Aspisi", "block": 0.85, "lv": 13, "price": 700, "color": Color(0.75, 0.55, 0.25), "desc": "Lambda işaretli tunç kaplı hoplit kalkanı."},
	# --- Zırhlar ---
	"rags": {"type": "armor", "tr": "Subligaculum (Peştamal)", "armor": 0, "lv": 1, "price": 0, "desc": "Bir köleye yakışır."},
	"leather": {"type": "armor", "tr": "Deri Kemer ve Kolluk", "armor": 6, "lv": 2, "price": 70, "desc": "Tunç çivili kemer, deri manica."},
	"padded": {"type": "armor", "tr": "Keçe Bacaklık ve Manica", "armor": 12, "lv": 4, "price": 150, "desc": "Kapitone keçe sargılar."},
	"murmillo": {"type": "armor", "tr": "Murmillo Takımı", "armor": 20, "lv": 7, "price": 340, "desc": "Geniş kenarlı tunç miğfer, ocrea."},
	"hoplomachus": {"type": "armor", "tr": "Hoplomachus Takımı", "armor": 28, "lv": 10, "price": 560, "desc": "Grifon sorguçlu miğfer, uzun tolgalar."},
	"bronze": {"type": "armor", "tr": "Tunç Göğüslük", "armor": 35, "lv": 13, "price": 850, "desc": "Kas biçimli tunç zırh."},
	"spartan": {"type": "armor", "tr": "Spartalı Hoplit Zırhı", "armor": 45, "lv": 16, "price": 1300, "desc": "Kızıl pelerin, Korinth miğferi. Efsane yolu."},
	"champion": {"type": "armor", "tr": "Şampiyonun Yaldızlı Zırhı", "armor": 55, "lv": 20, "price": 2200, "desc": "Efes halkının armağanı."},
	# --- Yiyecek / İksir ---
	"bread": {"type": "food", "tr": "Arpa Ekmeği", "hunger": 25, "lv": 1, "price": 3, "desc": "Gladyatörlere 'hordearii' denmesinin sebebi."},
	"figs": {"type": "food", "tr": "Kuru İncir", "hunger": 12, "energy": 6, "lv": 1, "price": 4, "desc": "Efes bağlarından."},
	"fish": {"type": "food", "tr": "Izgara Balık", "hunger": 40, "lv": 1, "price": 9, "desc": "Kaystros deltasından taze."},
	"wine": {"type": "food", "tr": "Sulandırılmış Şarap", "hunger": 5, "energy": 15, "lv": 1, "price": 6, "desc": "Yorgunluğu alır."},
	"ash_tonic": {"type": "potion", "tr": "Kül İçeceği", "heal": 35, "lv": 1, "price": 12, "desc": "Bitki külünden gladyatör içeceği. Kemikleri güçlendirir."},
	"salve": {"type": "potion", "tr": "Galen Merhemi", "heal": 70, "lv": 3, "price": 30, "desc": "Bergama'lı hekimlerin merhemi."},
}

const SHOP_ARMORER := ["gladius", "sica", "spatha", "kopis", "champion_gladius", "parma", "scutum", "aspis", "leather", "padded", "murmillo", "hoplomachus", "bronze", "spartan", "champion"]
const SHOP_FOOD := ["bread", "figs", "fish", "wine"]
const SHOP_HEALER := ["ash_tonic", "salve"]

# Günlük görev havuzu (Doktore verir)
const TASKS := {
	"palus": {"tr": "Palus'a %d darbe vur", "min": 25, "max": 50, "xp": 40, "stat": "str"},
	"spar": {"tr": "%d idman dövüşü kazan", "min": 1, "max": 2, "xp": 70, "stat": "tec"},
	"pole": {"tr": "Dönen direkte %d saniye dayan", "min": 20, "max": 40, "xp": 55, "stat": "agi"},
	"mill": {"tr": "Değirmeni %d tur çevir", "min": 3, "max": 6, "xp": 45, "stat": "end"},
	"horses": {"tr": "Ahırdaki %d atı tımarla", "min": 2, "max": 3, "xp": 30, "stat": "end"},
	"stone": {"tr": "Taşı %d kez kaldır", "min": 8, "max": 15, "xp": 40, "stat": "str"},
}

# Turnuvalar (arena)
const TOURNAMENTS := [
	{"id": "taşra", "tr": "Taşra Oyunları", "lv": 3, "rounds": 3, "base_lv": 2, "reward": 60, "fame": 10, "desc": "Efes'in küçük amfitiyatrosunda ilk kanın."},
	{"id": "efes", "tr": "Efes Büyük Oyunları", "lv": 7, "rounds": 3, "base_lv": 6, "reward": 160, "fame": 25, "desc": "Asia eyaletinin valisi izliyor."},
	{"id": "artemis", "tr": "Artemis Şenlikleri", "lv": 11, "rounds": 4, "base_lv": 10, "reward": 340, "fame": 45, "desc": "Tanrıça adına kutsal oyunlar."},
	{"id": "imparator", "tr": "İmparatorluk Oyunları", "lv": 16, "rounds": 4, "base_lv": 15, "reward": 700, "fame": 80, "desc": "İmparator'un elçisi Efes'te. Şampiyonluk tacı."},
]

const ENEMY_NAMES := ["Kaeso", "Ursius", "Marcus Attilius", "Spiculus", "Priscus", "Verus", "Flamma", "Carpophorus", "Tetraites", "Hermes", "Narkissos", "Kalendio", "Felix", "Astyanax", "Myrmex", "Oktavius", "Bato", "Commodianus", "Leonteus", "Drakon"]

const ENEMY_TYPES := [
	{"model": "murmillo", "tr": "Murmillo", "hp": 1.15, "dmg": 1.0, "speed": 0.9, "block": 0.35},
	{"model": "hoplo", "tr": "Hoplomachus", "hp": 1.0, "dmg": 1.1, "speed": 1.0, "block": 0.25},
	{"model": "tiro", "tr": "Thraex", "hp": 0.9, "dmg": 1.05, "speed": 1.15, "block": 0.2},
]

# Yapa yapa öğrenilen yetenekler: nitelik belli bir düzeye ulaşınca açılır.
const PERKS := [
	{"id": "ustaca", "stat": "tec", "lv": 4, "tr": "Ustaca Vuruş", "desc": "Tam zamanında kalkan kaldırınca (mükemmel savunma) anında bloklanamaz bir karşı vuruş yaparsın."},
	{"id": "kombo", "stat": "agi", "lv": 6, "tr": "Kombo Ustası", "desc": "Farklı yönlerden art arda üç isabet: kombo hasarı %40 yerine %70 artar."},
	{"id": "kemik", "stat": "str", "lv": 6, "tr": "Kemik Kıran", "desc": "Ağır saldırıların %15 daha sert vurur."},
	{"id": "genis", "stat": "tec", "lv": 7, "tr": "Geniş Savuşturma", "desc": "Mükemmel savunma için zaman aralığı %50 uzar."},
	{"id": "cevik", "stat": "agi", "lv": 7, "tr": "Çevik Adım", "desc": "Kaçınmalar %35 daha az stamina harcar ve biraz daha uzun korur."},
	{"id": "nefes", "stat": "end", "lv": 6, "tr": "Demir Ciğer", "desc": "Stamina %25 daha hızlı yenilenir."},
	{"id": "tas", "stat": "end", "lv": 8, "tr": "Taş Gövde", "desc": "Aldığın tüm hasar %10 azalır."},
	{"id": "okuyucu", "stat": "tec", "lv": 9, "tr": "Rakibi Oku", "desc": "Rakibin açık bölgesine vuruşların %12 yerine %25 daha sert."},
]
const STAT_TR := {"str": "Güç", "agi": "Çeviklik", "end": "Dayanıklılık", "tec": "Teknik"}

# Okul arkadaşları (sınıf ve nitelikleri kadro ekranında görünür)
const COMRADES := [
	{"name": "Brennus", "origin": "Galyalı", "model": "murmillo", "lv": 3, "class": "Murmillo", "stats": [7, 3, 6, 4], "tint": Color(1.0, 0.92, 0.86)},
	{"name": "Sitalkes", "origin": "Trakyalı", "model": "hoplo", "lv": 2, "class": "Hoplomachus", "stats": [4, 6, 4, 5], "tint": Color(1.0, 0.96, 0.9)},
	{"name": "Juba", "origin": "Nubyalı", "model": "tiro", "lv": 4, "class": "Thraex", "stats": [7, 5, 5, 4], "tint": Color(0.7, 0.58, 0.5)},
	{"name": "Lykos", "origin": "Miletli", "model": "tiro", "lv": 1, "class": "Tiro", "stats": [3, 5, 3, 3], "tint": Color(1.0, 1.0, 1.0)},
	{"name": "Dorkas", "origin": "Kapadokyalı", "model": "murmillo", "lv": 5, "class": "Murmillo", "stats": [8, 4, 7, 6], "tint": Color(0.9, 0.87, 0.83)},
]

# ---------------------------------------------------------------- gladyatör sınıfları
## Oynanabilir sınıflar. hp/atk/def/spd: çarpanlar (1.0 = temel). lv: açılma seviyesi.
## soon=true: modeli henüz hazır değil, kadroda kilitli görünür.
const CLASSES := {
	"tiro": {"tr": "Tiro (Acemi)", "model": "tiro", "lv": 1, "hp": 1.0, "atk": 1.0, "def": 1.0, "spd": 1.0,
		"weapon": "rudis", "shield": "wicker", "desc": "Okula yeni gelmiş acemi. Her şeyi öğrenmeye açık, hiçbir şeyde usta değil."},
	"murmillo": {"tr": "Murmillo", "model": "murmillo", "lv": 1, "hp": 1.15, "atk": 1.0, "def": 1.15, "spd": 0.92,
		"weapon": "gladius", "shield": "scutum", "desc": "Balık sorguçlu geniş miğfer, büyük scutum ve gladius. Ağır ama sarsılmaz; darbeyi karşılar, sabırla bekler."},
	"thraex": {"tr": "Thraex", "model": "", "lv": 4, "soon": true, "hp": 0.95, "atk": 1.12, "def": 0.92, "spd": 1.12,
		"weapon": "sica", "shield": "parma", "desc": "Trak savaşçısı: grifon sorguçlu miğfer, kavisli sica ve küçük kalkan. Hızlı ve saldırgan. Modeli hazırlanıyor."},
	"hoplomachus": {"tr": "Hoplomachus", "model": "hoplo", "lv": 6, "hp": 1.05, "atk": 1.05, "def": 1.05, "spd": 1.0,
		"weapon": "spatha", "shield": "aspis", "desc": "Yunan hoplit taklidi: yuvarlak tunç kalkan, uzun menzil. Dengeli ve disiplinli."},
	"retiarius": {"tr": "Retiarius", "model": "", "lv": 8, "soon": true, "hp": 0.85, "atk": 1.05, "def": 0.8, "spd": 1.25,
		"weapon": "", "shield": "", "desc": "Ağ ve üç dişli mızrak (fuscina); zırhsız ve çok çevik. Modeli ve dövüş seti hazırlanıyor."},
	"secutor": {"tr": "Secutor", "model": "", "lv": 8, "soon": true, "hp": 1.1, "atk": 1.0, "def": 1.2, "spd": 0.95,
		"weapon": "", "shield": "", "desc": "Retiarius avcısı: pürüzsüz yumurta miğfer, scutum. Modeli ve dövüş seti hazırlanıyor."},
}
const CLASS_ORDER := ["murmillo", "tiro", "hoplomachus", "thraex", "retiarius", "secutor"]
## Sınıfın miğferi (teçhizat ekranındaki miğfer yuvası; sınıfla gelir).
const CLASS_HELMET := {"tiro": "Miğfer yok (acemi)", "murmillo": "Murmillo galeası · kızıl sorguç", "hoplomachus": "Hoplit miğferi · at kılı sorguç",
	"thraex": "Grifon sorguçlu galea", "retiarius": "Miğfer yok (galerus omuzluk)", "secutor": "Yumurta biçimli galea"}

# ---------------------------------------------------------------- kozmetikler
## slot: weapon_finish (kılıç cilası), shield_paint (kalkan boyası), costume (kostüm boyası: miğfer
## sorgucunu ve pelerini boyar). price denarius; vip=true yalnızca VIP sahiplerine.
const COSMETICS := {
	"finish_steel": {"slot": "weapon_finish", "tr": "Dövme Çelik", "color": Color.WHITE, "price": 0},
	"finish_bronze": {"slot": "weapon_finish", "tr": "Tunç Cila", "color": Color(1.0, 0.72, 0.45), "price": 120},
	"finish_black": {"slot": "weapon_finish", "tr": "Karartılmış Demir", "color": Color(0.36, 0.36, 0.4), "price": 180},
	"finish_gold": {"slot": "weapon_finish", "tr": "Altın Yaldız", "color": Color(1.0, 0.83, 0.38), "price": 0, "vip": true},
	"paint_plain": {"slot": "shield_paint", "tr": "Doğal", "color": Color.WHITE, "price": 0},
	"paint_red": {"slot": "shield_paint", "tr": "Lejyon Kırmızısı", "color": Color(0.62, 0.1, 0.07), "price": 90},
	"paint_blue": {"slot": "shield_paint", "tr": "Gece Mavisi", "color": Color(0.12, 0.17, 0.42), "price": 110},
	"paint_ivory": {"slot": "shield_paint", "tr": "Fildişi", "color": Color(0.92, 0.86, 0.72), "price": 110},
	"paint_purple": {"slot": "shield_paint", "tr": "İmparator Moru", "color": Color(0.36, 0.1, 0.32), "price": 0, "vip": true},
	"costume_natural": {"slot": "costume", "tr": "Doğal Renkler", "color": Color.WHITE, "price": 0},
	"costume_blue": {"slot": "costume", "tr": "Lacivert Boya", "color": Color(0.14, 0.22, 0.55), "price": 150},
	"costume_black": {"slot": "costume", "tr": "Kara Boya", "color": Color(0.13, 0.12, 0.12), "price": 150},
	"costume_white": {"slot": "costume", "tr": "Beyaz Yün", "color": Color(0.86, 0.84, 0.78), "price": 180},
	"costume_green": {"slot": "costume", "tr": "Zeytin Yeşili", "color": Color(0.3, 0.38, 0.14), "price": 150},
	"costume_purple": {"slot": "costume", "tr": "İmparator Moru", "color": Color(0.42, 0.1, 0.4), "price": 0, "vip": true},
	"costume_gold": {"slot": "costume", "tr": "Altın Sırma", "color": Color(0.95, 0.7, 0.2), "price": 0, "vip": true},
}
const COSMETIC_DEFAULT := {"weapon_finish": "finish_steel", "shield_paint": "paint_plain", "costume": "costume_natural"}
const COSMETIC_SLOT_TR := {"weapon_finish": "Kılıç Cilası", "shield_paint": "Kalkan Boyası", "costume": "Kostüm Boyası"}

# ---------------------------------------------------------------- teçhizat geliştirme
## Her seviye silahta hasarı, kalkanda bloğu, zırhta zırhı %8 artırır.
const UPGRADE_MAX := 3
const UPGRADE_STEP := 0.08

static func upgrade_cost(id: String, cur_level: int) -> int:
	var it := item(id)
	var base := maxi(40, int(it.get("price", 0)))
	return int(round(base * 0.45 * float(cur_level + 1) / 5.0)) * 5

# ---------------------------------------------------------------- günlük ödüller
## 7 günlük seri; 7. günden sonra döngü baştan başlar (seri sayısı artmaya devam eder).
const DAILY_REWARDS := [
	{"denarii": 40},
	{"denarii": 60},
	{"denarii": 80, "item": "bread"},
	{"denarii": 100},
	{"denarii": 130, "item": "ash_tonic"},
	{"denarii": 160},
	{"denarii": 250, "item": "salve"},
]

static func rank_for_level(lv: int) -> Dictionary:
	var r: Dictionary = RANKS[0]
	for x in RANKS:
		if lv >= int(x["lv"]):
			r = x
	return r

static func xp_needed(lv: int) -> int:
	return int(80.0 * pow(float(lv), 1.45))

static func perk(id: String) -> Dictionary:
	for x in PERKS:
		if x["id"] == id:
			return x
	return {}

static func item(id: String) -> Dictionary:
	return ITEMS.get(id, {})
