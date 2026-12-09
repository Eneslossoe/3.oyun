# Losso-i Ludus

*(eski adı: Ludus Ephesius — Efes Gladyatörleri)*

**Efes, MS 155 — Roma'nın Asia eyaleti.** Zincirlerle getirildiğin Kallistratos'un gladyatör okulunda
(ludus) bir hiçsin: elinde kılıç bile yok, üstünde peştamal. Doktore (baş eğitmen) seni her sabah
içtimada sayacak, palusa vurduracak, dönen direğin üstünden atlatacak. Yemeğini yiyecek, uykunu
alacak, arkadaşlarınla idman dövüşü yapacak ve seviye seviye yükseleceksin. Ta ki Efes arenasında
on binlerce kişi adını haykırana dek.

Godot Engine 4 (GL Compatibility) ile yapılmış, **telefonda oynanmak üzere tasarlanmış** gladyatör
eğitim ve arena oyunu; birinci şahıs ya da omuz üstü üçüncü şahıs kamera (Ayarlar → Kamera).
Aynı Wi-Fi ağında **4 kişiye kadar co-op**, **oda koduyla** katılım.

Ana menü canlı bir 3B arena lobisidir (tribünde gladyatörün, kumda idman dövüşü, seyirci, sancaklar,
mangallar). Menüden: Hızlı Oyun, Çok Oyunculu, Gladyatörler (sınıf seçimi, 3B önizleme), Ekipman
(geliştirme, kozmetik boyalar), Mağaza (denarius ile eşya; VIP Google Play üzerinden), Ödüller
(günlük seri ödülü, ödüllü reklam), Ayarlar.

Geliştirici belgeleri: `PROJECT_CONTEXT.md`, `SYSTEMS_MAP.md`, `CHANGELOG.md`, `NEXT_TASK.md`.

---

## Oyun

### Ludus (gladyatör okulu)
- **Gün düzeni:** 05:00 uyanış → **07:00 içtima** (avlunun kuzeyindeki beyaz çizgide sıraya gir,
  Doktore sayar; yoksan güveni düşer) → 08:00 idman → 12:00 öğle yemeği → 13:00 iş
  (değirmen, ahır) → 18:00 akşam yemeği → 19:00 serbest → 22:00 gece / uyku.
- **Doktore:** günlük görevler verir (palusa 25–50 darbe, dönen direkte dayanma, taş kaldırma,
  idman dövüşü kazanma…), raporu ödüllendirir, tembellik edeni azarlar. Güvenini kazanırsan
  kasabaya çıkma izni verir (güven 20+). İçtimayı kaçırmak ve tembellik güveni düşürür.
- **Okul arkadaşları:** Brennus, Sitalkes, Juba, Lykos ve Dorkas kendi gün düzenlerini yaşar:
  içtimaya çıkar, palusa vurur, birbirleriyle idman dövüşü yapar, yemek yer, değirmende ve ahırda
  çalışır, sohbet eder, uyur. Onlarla konuşup idman dövüşü isteyebilirsin.
- **Mekânlar:** hücreler (yatağın son hücrede; uyku = kayıt), mutfak ve yemekhane, kuyu,
  tuvalet (latrina), ahır (atlar), değirmen, Nemesis sunağı, kaldırma taşları, silahhane,
  revir (Hekim Asklepiades), Lanista'nın villası, kapı nöbetçisi.
- **İhtiyaçlar:** açlık, enerji (uyku), tuvalet. İhmal edersen dövüşte zayıflarsın.

### Gelişim — "bir anda Spartalı olunmaz"
- **Nitelikler:** Güç, Çeviklik, Dayanıklılık, Teknik. **Kullandıkça gelişir** (vurdukça Güç,
  kaçındıkça Çeviklik…) ve seviye atladıkça +2 puan dağıtılır.
- **Rütbeler:** Acemi (Tiro) → Çaylak (Sv.4) → Gladyatör (Sv.7) → Kıdemli (Sv.11) →
  Birinci Palus (Sv.15) → Efes Şampiyonu (Sv.20).
- **Çıplak elle başlarsın:** Doktore 2. seviyede sana rudis (tahta kılıç), 3. seviyede hasır kalkan verir.
  O zamana dek yumruk ve önkol gardıyla dövüşürsün; idman arkadaşların da sana karşı silahsız çıkar.
- **Teçhizat seviyeye bağlıdır:** Rudis (tahta kılıç) → Gladius → Sica → Spatha → Sparta Kopisi;
  hasır kalkan → Parma → Scutum → Sparta Aspisi; peştamal → deri → keçe → Murmillo →
  Hoplomachus → tunç göğüslük → **Spartalı Hoplit Zırhı (Sv.16)** → Şampiyon zırhı.

### Dövüş
- **Hafif saldırı:** dokun. **Ağır saldırı:** basılı tut (0,3 sn+), kalkanı deler, sendeletir.
- **Kalkan:** basılı tut. Darbe gelmeden hemen önce kaldırırsan **savuşturma** (parry) —
  rakip sendeler, karşı saldırı fırsatı.
- **Kaçınma:** kısa atılma, anlık dokunulmazlık. Her şey dayanıklılık (stamina) harcar;
  yorgun kol zayıf vurur.
- Rakipler darbe aldıkça gardını yükseltir ve karşılık verir: körlemesine saldırı işe yaramaz.
  Saldırısını blokla/savuştur, saldırı sonrası açılan boşlukta vur.

### Arena
- **Gösteri dövüşleri** (Sv.2+, 09:00–18:00, günde bir kez, Lanista'dan).
- **Turnuvalar** (her 3 günde bir): Taşra Oyunları (Sv.3), Efes Büyük Oyunları (Sv.7),
  Artemis Şenlikleri (Sv.11), İmparatorluk Oyunları (Sv.16). Çok turlu; finalde şampiyon çıkar.
- Binlerce seyirci, Prokonsül'ün locası (pulvinar), velarium, sunucu (praeco) anonsları,
  kalabalığın tezahüratı ve dalga. Yenilirsen halk **missio** ister — yaşarsın, revirde uyanırsın.

### Kasaba (Efes Agorası)
- Sv.3'e ulaşıp Doktore'nin güvenini (20+) kazanınca, 05:00–21:00 arası kapı nöbetçisinden çıkılır; gece agorada kalırsan
  nöbetçiler seni ludusa geri götürür (Doktore'nin güveni düşer).
- Tezgâhlar: yiyecek (Myrtale), şifacı (Nikandros), silahçı (Hephaistion), şarap (Lydia).
- Kendi aralarında sohbet eden halk, koşuşturan çocuklar, devriye nöbetçiler, filozof Kleon
  (Herakleitos'tan sözler) ve batıda amfitiyatro.
- Agoranın çevresinde küçük, sıkı bir Efes: kuzeyde sütunlu caddenin ucunda Celsus Kütüphanesi,
  güneyde şehir kapısı, doğuda tiyatro, su kemeri, surlar, insula ve evler; çarşıda kalabalık
  uğultusu, ağaçlıklarda kuş ve rüzgâr sesleri (yaklaştıkça artar).

### Hedef işaretleri
Görev yerleri ekranda simge ve uzaklıkla gösterilir: içtima yeri, Doktore'nin bitmemiş görevleri
(palus, dönen direk, değirmen, taşlar, ahır, idman dövüşü için en yakın arkadaş), yemek, yatak,
turnuva günü Lanista, açlık/tuvalet sıkıştığında mutfak/tuvalet. Hedef ekran dışındaysa simge
kenara yapışır ve yönünü okla gösterir. Ayarlardan kapatılabilir.

---

## Kontroller

| Eylem | Telefon | Bilgisayar |
|---|---|---|
| Yürü | Sol alt joystick | WASD |
| Etrafa bak | Ekranın sağını sürükle | Fare |
| Hafif / ağır saldırı | Kılıç: dokun / basılı tut | Sol tık / basılı tut |
| Kalkan / savuşturma | Kalkan düğmesi | Sağ tık |
| Kaçınma | Şimşek düğmesi | Q / Ctrl |
| Zıpla | Yukarı ok | Boşluk |
| Koş | » (aç/kapa) | Shift |
| Etkileşim | Etkileşim düğmesi (yakında bir şey varken belirir) | E / F |
| Karakter / görevler | Miğfer düğmesi | C / Tab |
| Menü | Duraklat (❚❚) | Esc |

Ayarlar: hassasiyet, Y ekseni ters, müzik/efekt/konuşma sesi, grafik kalitesi (düşük/orta/yüksek),
dokunmatik kontrolleri zorla aç/kapa, hedef işaretleri aç/kapa.

**Düğmeleri düzenle** (Ayarlar): düğmeleri ve joystick'i parmakla sürükleyip yerleştir, seçileni
−/+ ile küçült/büyüt, saydamlığı ayarla; "Varsayılan" fabrika yerleşimine döner. Yerleşim ekran
kenarına göre saklanır, farklı ekran oranlarında da yerinde kalır. Çentikli telefonlarda arayüz
güvenli alanın içinde durur.

## Co-op (en fazla 4 kişi)
1. Herkes **aynı Wi-Fi ağına** bağlanır.
2. Bir kişi **Çok Oyunculu → Oda Kur (Ev Sahibi)** der; ekranında **oda kodu** çıkar (ör. `94P-3ME`).
3. Diğerleri **Çok Oyunculu → Koda katıl** alanına bu kodu yazar (ya da "Yakındaki odalar"
   listesinden seçer). Kod, ev sahibinin yerel ağ adresini kısa ve sağlamalı biçimde taşır;
   sunucu gerekmez, yazım hatalarının çoğu yakalanır.
4. Ev sahibi **LUDUS'A GİR (Herkes)** der; herkes kendi karakteriyle ludusa girer.

Dünya (NPC'ler, saat, arena) ev sahibinde çalışır, diğerlerine eşitlenir. Her oyuncunun
gelişimi kendi cihazında kaydedilir. Arenada her oyuncuya bir rakip çıkar.
Kullanılan portlar: UDP 24760 (oyun), UDP 24761 (oda keşfi).

---

## Derleme

1. [Godot 4.7](https://godotengine.org/) (standart sürüm) ile `project.godot` dosyasını aç.
   İlk açılışta varlıklar içe aktarılır.
2. **Android APK / AAB:** Editor → Manage Export Templates ile şablonları indir, ardından
   Project → **Install Android Build Template** (dışa aktarım Gradle derlemesi kullanır; Play Billing
   ve AdMob `addons/losso_services` eklentisinden gelir). Editor Settings → Export → Android'de
   Android SDK ve Java yolunu ayarla. İmza anahtarını ön ayara ya da
   `GODOT_ANDROID_KEYSTORE_RELEASE_PATH/_USER/_PASSWORD` ortam değişkenlerine ver (anahtar depoya
   girmez). Project → Export → **Android** ön ayarı hazırdır (arm64, yatay ekran, paket
   `com.lossoiludus.game`). Yayın öncesi yapılacaklar için `NEXT_TASK.md`'ye bak.
3. Masaüstünde denemek için **Linux** ve **Windows** ön ayarları da vardır.

`tests/` ve `tools/` klasörleri dışa aktarıma dahil edilmez.

## Proje yapısı

```
scenes/            ana menü, ludus, kasaba, arena (sahneler kodla kurulur)
scripts/autoload/  Game (durum, kayıt, zaman, ilerleme), Net (co-op), Sfx (ses)
scripts/data/      DB (eşya, rütbe, turnuva, görev), Lines (Türkçe diyaloglar)
scripts/core/      Humanoid (iskelet + animasyon yeniden hedefleme), Build, Gear, Interactable
scripts/player/    birinci şahıs oyuncu, silah görünümü (viewmodel), uzak oyuncu kuklası
scripts/npc/       Actor, Fighter (dövüş yapay zekâsı), Comrade, Doctore, Townsfolk
scripts/world/     WorldBase (ağ eşitleme), Ludus, Town, Arena, Crowd, palus, dönen direk
scripts/ui/        HUD, dokunmatik kontroller, ayarlar, ana menü, tema
assets/            modeller, animasyonlar, dokular, sesler, yazı tipleri, simgeler
tools/             varlık üretim betikleri (Python)
tests/             geliştirme testleri (ekran görüntüsü, oynanış, co-op)
```

## Varlıklar ve lisanslar
- **3B modeller:** bu proje için [Meshy AI](https://www.meshy.ai/) ile üretildi (gladyatörler,
  Doktore, Lanista, halk, seyirciler, at, palus, kalkanlar, gladius, tezgâh, mangal vb.; şehir
  için Celsus Kütüphanesi, şehir kapısı, insula, ev, kayalar ve dağ kayalığı).
- **Birinci şahıs eller ve kollar:** `tools/gen_hands.py` ile işaretli uzaklık alanından
  (SDF) yontulup marching cubes ile üretilir, `tools/bake_hands.gd` ile Godot ağına pişirilir.
- **Animasyonlar:** Meshy AI animasyonları ve Quaternius *Universal Animation Library* (CC0).
- **Yazı tipleri:** Cinzel ve Marcellus — SIL Open Font License (`assets/fonts/OFL_*.txt`).
- **Sesler ve müzik:** tamamı prosedürel olarak `tools/gen_audio.py` ile sentezlendi
  (lir, aulos, cornu, def, zil; kalabalık, ağustos böcekleri, çarşı, ateş). Dış kaynak yok.
- **Dokular ve simgeler:** `tools/gen_textures.py` ve `tools/gen_icons.py` ile üretildi.

Varlıkları yeniden üretmek için (Python 3, numpy, scipy, Pillow, ffmpeg):

```
python3 tools/gen_audio.py      # sesler
python3 tools/gen_textures.py   # dokular
python3 tools/gen_icons.py      # arayüz simgeleri
python3 tools/gen_ambience.py   # çarşı kalabalığı ve orman ortam sesleri
python3 tools/gen_hands.py && godot --headless --path . --script res://tools/bake_hands.gd   # eller
```
