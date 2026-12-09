# Değişiklik Günlüğü

## 0.7.2 — Arena: ses, zorluk ve rakip
- **Gerçekçi acı sesleri:** Sentetik inlemeler yerine gerçek insan kayıtları (OpenGameArt, CC0):
  oyuncu ve rakipler için ayrı acı, inleme, efor, ölüm ve savaş çığlıkları. Her dövüşçünün sesi
  kendine özgü perdede; aynı anda üst üste binmez.
- **Sunucu (Praeco) anonsları:** Cümleler artık sıraya giriyor; biri bitmeden diğeri başlamıyor,
  yarıda kesilmiyor. Altyazı ses başladığında çıkıyor ve sesin süresi kadar kalıyor. Tur, sunucu
  sözünü bitirmeden başlamıyor. Altyazıda sunucu ve rakip aynı anda iki satır olarak görünebiliyor.
- **Daha zor arena:** Arena rakipleri daha dayanıklı (%30 can), daha sert vuruyor, daha zor
  sersemliyor, daha sık blok yapıyor; bloktan sonra anında karşı saldırı, seviyeye göre aldatma
  (feint) ve seri saldırı (kombo) yapıyor. Hafif vuruşlarla art arda sersemletme kilidi kalktı:
  sersemlemeden sonra kısa bir toparlanma koruması var, ağır saldırının hazırlığında hafif vuruşla
  kesilmiyor. Final rakibi (Şampiyon) ayrıca güçlü.
- **Konuşan rakip:** Arena rakibi dövüş başında meydan okuyor (çıplak elle geldiysen alay ediyor),
  vurunca, yara alınca, blok/savuşturmada, canı azalınca ve seni yere serince bağırıyor. Her rakibin
  dört farklı gladyatör sesinden biri var.
- **Meydan oku:** Arenada dövüşürken Etkileşim (E / El) düğmesiyle rakibe laf atabilirsin; halk
  coşar, rakip öfkelenip cevap verir ve bir süre daha saldırgan dövüşür.
- **Savaş müzikleri:** Turnuvada ilk tur, ara turlar ve final için ayrı orkestral savaş parçaları;
  gösteri dövüşlerinde ayrı bir savaş teması (OpenGameArt, CC0).

## 0.7.1 — Görsel ve dil düzeltmeleri
- **Dil:** Oyun Türkçeyken arayüzün bir kısmı İngilizce görünüyordu (çeviri motoru eksik
  çevirilerde İngilizceye düşüyordu). Artık İngilizce tablo yalnızca İngilizce seçiliyken
  yüklenir ve yedek dil Türkçedir.
- **Lobi:** Tribündeki gladyatör artık koşup durmuyor; sabit, nefes alan bir duruşla bekliyor.
  Scutum kalkan modelinin ön yüzü ters dönüktü; amblem artık dışarı bakıyor (her yerde).
- **Silahsız NPC'ler:** Elinde kılıç olmayan dövüşçüler kılıç animasyonu yerine yumruk
  gardı, cep (jab), kroşe ve düz yumruk ile dövüşüyor (iki kemikli ters kinematik).
- **Eller:** NPC'lerin yamuk/çarpık parmakları kaldırıldı; yerine organik, gerçekçi el modeli
  (yumruk, kabza kavrama, kalkan kulpu, açık el pozları) kemiğe takılıyor. Ten rengi modelin
  kendi dokusundan alınıyor.
- **Gerçekçi dokular:** Kum, toprak, çim, kaya, sıva, kiremit, arnavut kaldırımı, ahşap, kumtaşı,
  mermer ve deri için Poly Haven'ın fotoğraf taramalı CC0 PBR dokuları (renk + normal +
  AO/pürüzlülük haritaları). Arazi artık gerçek yüzey kabartması ve gölgelenmesi kullanıyor.
- **Karakterler:** Her modele ayrıntı normal haritası (gözenek, kumaş, deri dokusu) ve mat yüzey;
  plastik parlaklık giderildi. Birinci şahıs kollar karakter tenine uygun, daha az parlak.

## 0.7.0 — Losso-i Ludus
**Yeni ad ve kimlik**
- Oyunun adı **Losso-i Ludus** oldu; yeni uygulama simgesi (uyarlanabilir, tek renkli tema simgesi
  dahil), açılış ekranı, defne çelenkli logo, laurel desenli sancaklar.
- Android paket kimliği `com.lossoiludus.game`, sürüm 0.7.0 (kod 10), hedef SDK 36.
- Masaüstünde eski kullanıcı klasöründeki kayıtlar yeni klasöre otomatik kopyalanır.

**Canlı 3B ana menü (lobi)**
- Durağan görüntü yerine gerçek zamanlı arena: tribünde arkası dönük gladyatörün, kumda idman
  dövüşü yapan iki gladyatör (blok, kıvılcım, toz, seyirci tepkisi), dalgalanan sancaklar,
  mangallar, toz zerreleri, altın saat ışığı ve yavaş süzülen sinematik kamera.
- Bölümler: Hızlı Oyun, Çok Oyunculu, Gladyatörler, Ekipman, Mağaza, Ödüller, Ayarlar, Çıkış.
- Gladyatörler ekranı: kadro kartları, döndürülebilir 3B önizleme, Sağlık/Saldırı/Savunma/Hız,
  donanım yuvaları, kilitli ve "yakında" sınıflar.
- Ekipman ekranı: miğfer/zırh/silah/kalkan/kostüm/cila/boya yuvaları, satın alma (onaylı),
  kuşanma, +3'e kadar geliştirme.
- Mağaza: silah, kalkan, zırh, kozmetik; **VIP ve paketler** Google Play üzerinden.
- Ödüller: 7 günlük seri, geçmiş, VIP bonusu, ödüllü reklam.

**Ekonomi ve servisler**
- Gladyatör sınıfları (Murmillo, Tiro, Hoplomachus; Thraex/Retiarius/Secutor yakında).
- Ekipman geliştirme, kozmetikler (kılıç cilası, kalkan boyası, kostüm boyası).
- **Google Play Billing 8**: ürün sorgusu, satın alma, imza + paket doğrulaması, bekleyen ödeme,
  onay (acknowledge), tüketim, geri yükleme. Ödeme taklidi yok.
- **AdMob ödüllü reklam + UMP onayı**: ödül yalnızca SDK onayıyla; dövüşte reklam yok; günlük sınır.
- Günlük ödüller ağ saatiyle doğrulanır (saat geri alma hilesine karşı), ödül defteri idempotent.
- Kayıtlar atomik ve sağlamalı yazılır, bozulursa yedekten açılır.

**Oyun içi arayüz**
- Referans tasarıma göre: yuvarlak portreli kırmızı can ve sarı dayanıklılık çubukları,
  duraklat düğmesi, saat plakası, "Görev:" kutusu.
- **Üçüncü şahıs kamera** seçeneği (Ayarlar → Kamera): omuz üstü, duvara girmez, nişan gözden alınır.
- Ayarlar kaydırılabilir oldu; gizlilik politikası ve reklam gizlilik seçenekleri eklendi.

**Çok oyunculu**
- **IP yerine oda kodu** (ör. `94P-3ME`): ev sahibi kodu paylaşır, diğerleri kodu yazar.
  Kod yerel ağ adresini sağlamalı biçimde taşır; yazım hatalarının çoğu yakalanır.

**Dil**
- Yeni tüm metinlerin İngilizce çevirisi (`assets/i18n/en_6.tsv`); eşya istatistikleri de çevrilir.

## 0.6.0
- İngilizce dil seçeneği (menü + altyazı), daha doğal kayıtlı karakter sesleri.

## 0.5.0
- Profesyonel ışık/sis/gökyüzü, ormanlar ve yer örtüsü, su ve doğa canlıları, yüzeye göre ayak
  sesleri, NPC'ler arası sohbetler, satıcı çağrıları, arena tezahüratları.

## 0.4.0 ve öncesi
- Vuruş efektleri, kamera hissi, hedefli vuruş bölgeleri, akıllı rakip YZ, infaz kamerası,
  co-op, dokunmatik düzen editörü, kasaba, sesler, eller ve daha fazlası.
