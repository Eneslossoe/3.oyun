# Losso-i Ludus — Proje Bağlamı

## Ne bu?
Antik Efes'te (MS 155) bir gladyatör okulunda (ludus) acemi olarak başlayıp arenada şöhrete
yükseldiğin, **telefon öncelikli** bir 3B gladyatör oyunu. Godot 4.7, GL Compatibility
(OpenGL ES 3) işleyicisi, yatay ekran, 1280×720 taban çözünürlük (`canvas_items`, `expand`).

- **Ad:** Losso-i Ludus (eski çalışma adı: Ludus Ephesius — Efes Gladyatörleri)
- **Sürüm:** 0.7.2 (Android sürüm kodu 12)
- **Paket kimliği:** `com.lossoiludus.game` (`export_presets.cfg` → `package/unique_name`; yayından
  önce değiştirilebilir, yayından sonra değiştirilemez)
- **Kaynak dil:** Türkçe. İngilizce çeviri `assets/i18n/en_*.tsv` (Türkçe⇥İngilizce, biçim kalıpları desteklenir).
- **Dal:** `claude/ludus-gladiator-game-gl9zum`

## Oyun döngüsü
1. **Ana menü (canlı 3B lobi):** arena vitrini, kumda idman dövüşü, tribünde oyuncunun gladyatörü.
2. **Ludus:** gün düzeni (içtima, idman, yemek, iş, uyku), Doktore görevleri, ihtiyaçlar, okul arkadaşları.
3. **Arena:** gösteri dövüşleri ve turnuvalar; seyirci tepkisi, yan hedefler, missio.
4. **Kasaba (Efes agorası):** tezgâhlar, halk, kütüphane.
5. **Meta:** sınıf seçimi, ekipman geliştirme, kozmetik, mağaza, günlük ödüller, VIP, ödüllü reklam.
6. **Co-op:** aynı Wi-Fi'da 4 kişiye kadar, **oda koduyla** katılım (ENet, sunucusuz).

## Temel ilkeler (değiştirmeyin)
- **Ödeme taklidi yok.** Ücretli avantaj yalnızca Google Play'in doğruladığı (imza + paket adı)
  `PURCHASED` satın almalarla verilir. Bekleyen ödeme ödül vermez. Masaüstünde ödeme yoktur ve
  arayüz bunu açıkça söyler.
- **Reklam taklidi yok.** Ödül yalnızca AdMob SDK'nın `onUserEarnedReward` geri çağrısıyla verilir.
  Atlanan, kapanan, yüklenemeyen reklam ödül vermez. Dövüş/oynanış sahnelerinde reklam gösterilmez
  (sahne `gameplay` meta etiketi). Geliştirmede Google'ın resmi test kimlikleri kullanılır.
- **Günlük ödül hilesine karşı:** gün, ağdan alınan güvenilir saate (HTTP `Date`) göre hesaplanır;
  saat doğrulanmadan ödül alınamaz. Ödül önce "alındı" olarak yazılır, sonra bekleyen kayıt defteri
  üzerinden bir kez (idempotent) verilir.
- **Kayıt güvenliği:** atomik yazım (geçici dosya → doğrulama → `.bak` → yeniden adlandırma),
  SHA-256 sağlama, bozuk kayıtta yedekten dönüş (`SaveIO`).
- **Var olan sistemleri koru:** co-op, dokunmatik düzen editörü, ses/seslendirme, çeviri, dövüş.

## Teknik notlar
- Uyarılar hata sayılır (`project.godot` → GDScript ayarları): sözlük erişimlerinde açık tür kullanın,
  Variant'tan `:=` ile tür çıkarımı yapmayın.
- Yeni `class_name` betiklerinden sonra `godot --headless --path . --import` çalıştırın.
- Sahne-tabanlı testlerde autoload'lara derleme anında doğrudan başvurulamaz (`--script` ile çalışan
  SceneTree betiklerinde `root.get_node("Game")` kullanın).
- Android dışa aktarımı **Gradle derlemesi** kullanır (`android/` klasörü, git'e girmez) ve
  `addons/losso_services` eklentisi (Play Billing 8.3, Google Mobile Ads 25.5, UMP 4.0).
- Ayarlar ve kimlikler: `config/services.cfg` (AdMob, Billing, VIP, gizlilik politikası adresi).

## Mevcut kısıtlar
- **Thraex, Retiarius, Secutor** sınıfları "Yakında": bu sınıfların modelleri ve dövüş setleri yok;
  kilitli siluetle gösterilir, seçilemez.
- Seslerin çoğu prosedürel üretilmiştir. Acı/inleme/bağırma sesleri ve arena savaş müzikleri
  OpenGameArt'tan **CC0** kayıtlardır (`tools/fetch_cc0_audio.py`, kaynak listesi `assets/audio/CREDITS.md`).
- Ödeme ve reklam gerçek hesap kimlikleri girilmeden yalnızca test modunda çalışır (bkz. `NEXT_TASK.md`).
