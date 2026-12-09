# Sıradaki İşler

## A. Google Play'de yayından ÖNCE zorunlu (dış hesap/kimlik gerektirir)
Oyun bu adımlar tamamlanmadan **yayına hazır değildir**.

1. **İmzalama:** kendi yükleme anahtarınızı (upload keystore) oluşturun ve Play App Signing'i açın.
   Godot: Editor → Export → Android → Keystore (Release) ya da ortam değişkenleri
   `GODOT_ANDROID_KEYSTORE_RELEASE_PATH/USER/PASSWORD`. Anahtar ve parola depoya girmez.
2. **AAB:** Play Store APK değil **Android App Bundle** ister. Export → Android → `gradle_build/export_format`
   = AAB seçip dışa aktarın.
3. **Paket kimliği:** `export_presets.cfg` → `package/unique_name` (şu an `com.lossoiludus.game`).
   İlk yüklemeden sonra değiştirilemez.
4. **Play Console ürünleri** (`config/services.cfg` → `[billing]`):
   - Abonelik: `losso_vip_monthly` (taban plan + fiyat)
   - Tek seferlik: `losso_vip_lifetime` (tüketilmez), `losso_denarii_1000` (tüketilebilir)
   - Kimlikleri değiştirirseniz `services.cfg` dosyasını güncelleyin.
   - **Lisans anahtarı:** Play Console → Para kazanma kurulumu → Base64 RSA ortak anahtarı →
     `license_key`. Boşken hiçbir satın alma doğrulanmaz ve ücretli avantaj verilmez.
   - Önerilen: satın almaları ayrıca kendi sunucunuzda Play Developer API ile doğrulayın
     (istemci tarafı imza doğrulaması temel düzeydir).
5. **AdMob** (`[admob]`): uygulama kimliği (`app_id`, `ca-app-pub-…~…`), ödüllü reklam birimi
   (`rewarded_unit_id`, `ca-app-pub-…/…`), sonra `use_test_ids=false`. Test cihazlarınızı
   `test_device_ids`'e ekleyin. AdMob'da **gizlilik ve mesajlaşma** (GDPR/UMP) mesajını yayınlayın.
6. **Gizlilik politikası:** herkese açık bir adres yazıp `[legal] privacy_policy_url`'ye ekleyin
   (Ayarlar'da bağlantı olarak görünür) ve Play Console'a girin.
7. **Play Console beyanları:** Veri güvenliği formu (AdMob reklam kimliği, cihaz kimlikleri, satın alma
   geçmişi), reklam içerir beyanı, içerik derecelendirmesi (şiddet: kan efektleri kapatılabilir),
   hedef kitle (13+ önerilir), Reklam Kimliği (AD_ID) izni beyanı.
8. **Mağaza görselleri:** `assets/brand/play_store_icon_512.png` hazır; 1024×500 öne çıkan görsel ve
   ekran görüntüleri gerekir.

## B. Oyun içeriği
- **Thraex, Retiarius, Secutor** modelleri ve dövüş setleri (ağ + üç dişli mızrak için özel mekanik).
  Modeller hazır olunca `DB.CLASSES` içinde `model` alanını doldurup `soon` bayrağını kaldırın.
- Eğitmen/acemi kadrosu için ayrı sınıflar (şu an Tiro = acemi).
- Gladyatörler ekranında sınıfa özel miğfer/zırh parçalarının ayrı kuşanılması (şu an miğfer sınıfla gelir).
- Ana menü lobisine daha çok tribün oyuncusu (kapıda bekleyen gladyatörler) ve velarium gölgesi.
- Kayıtlı (stüdyo) ses efektleri ve müzik — lisans belgesiyle birlikte.

## C. Teknik
- APK ~160 MB: AAB ile cihaz başına bölünür; dokuları ETC2/ASTC sıkıştırması ve ses akışları gözden geçirilebilir.
- Üçüncü şahıs kamerada nişan yardımı (yakın rakibe hafif kilitlenme) değerlendirilebilir.
- İnternet üzerinden (farklı ağlar) çok oyunculu için bir eşleştirme/aktarma sunucusu gerekir;
  şu anki oda kodu yalnızca aynı yerel ağda (Wi-Fi / hotspot) çalışır.
