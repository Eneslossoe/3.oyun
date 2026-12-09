# Losso-i Ludus — Sistem Haritası

## Autoload'lar (`project.godot` sırasıyla)
| Ad | Dosya | Görev |
|---|---|---|
| `Game` | `scripts/autoload/game.gd` | Oyuncu profili (`Game.p`), kayıt/yükleme (`SaveIO`), zaman, ilerleme, ekipman, sınıf, geliştirme, kozmetik, sahne geçişi, ayarlar, çökme izleri |
| `Net` | `scripts/autoload/net.gd` | Co-op (ENet), oda yayını (UDP 24761), **oda kodu** (`ip_to_code` / `code_to_ip` / `join_code`) |
| `Sfx` | `scripts/autoload/sfx.gd` | Efekt, 3B ses, müzik, ortam sesleri |
| `Voice` | `scripts/autoload/voice.gd` | Karakter sesleri (kayıtlı klipler + isteğe bağlı telefon TTS) |
| `Fx` | `scripts/autoload/fx.gd` | Vuruş efektleri (kıvılcım, kan, toz), hit-stop, ağır çekim, titreşim, toz zerreleri |
| `I18n` | `scripts/autoload/i18n.gd` | Dil seçimi, `PatternTranslation` (birebir + biçim kalıbı çeviri) |
| `Meta` | `scripts/autoload/meta.gd` | Güvenilir saat, günlük ödül serisi/geçmişi, VIP durumu, reklam kotası, bekleyen ödül defteri (`user://losso_meta.json`) |
| `Services` | `scripts/autoload/services.gd` | Android eklentisi köprüsü: Play Billing (sorgu, satın alma, doğrulama, onay/tüketim, geri yükleme), UMP onayı, AdMob ödüllü reklam |

## Sahneler
| Sahne | Betik | Not |
|---|---|---|
| `scenes/main_menu.tscn` | `scripts/ui/main_menu.gd` | Canlı 3B lobi + Gladyatörler / Ekipman / Arena / Mağaza / Ödüller / Çok Oyunculu |
| `scenes/ludus.tscn` | `scripts/world/ludus.gd` | Okul, gün düzeni, Doktore |
| `scenes/town.tscn` | `scripts/world/town.gd` | Agora, tezgâhlar |
| `scenes/arena.tscn` | `scripts/world/arena.gd` | Dövüş, turnuva, seyirci; `showcase` metasıyla menü vitrini olarak da kurulur |

Dünyalar `WorldBase`'ten (`scripts/world/world_base.gd`) türer: ortam/ışık, ağ eşitleme, oyuncu doğurma.
`set_meta("showcase", saat)` verilirse yalnızca görsel kurulum yapılır (oyuncu, HUD, mantık yok).

## Oyuncu ve karakterler
- `scripts/player/player.gd` — birinci şahıs denetleyici; `view_xf()` nişan dönüşümü; üçüncü şahısta
  (`settings.camera == "tp"`) omuz kamerası, engel algılama, görünür gövde (`_shadow`).
- `scripts/player/viewmodel.gd` — FPS silah/el görünümü. `scripts/player/fp_hand.gd` — eller.
- `scripts/player/remote_player.gd` — co-op'taki diğer oyuncular (sınıf modeli + kozmetik renkler).
- `scripts/core/humanoid.gd` — iskelet, animasyon yeniden hedefleme, silah/kalkan tutma, `set_dye()`
  (kostüm boyası gölgelendiricisi `assets/shaders/dye.gdshader`).
- `scripts/core/gear.gd` — silah/kalkan görselleri (cila ve boya renkleriyle).
- `scripts/npc/*` — Actor, Fighter (dövüş YZ), Comrade, Doctore, Townsfolk.

## Veri
`scripts/data/db.gd`:
- `ITEMS`, `SHOP_ARMORER`, `TOURNAMENTS`, `ORIGINS`, rütbeler
- `CLASSES` / `CLASS_ORDER` / `CLASS_HELMET` — gladyatör sınıfları (çarpanlar, seviye, "yakında")
- `COSMETICS` / `COSMETIC_DEFAULT` — kılıç cilası, kalkan boyası, kostüm boyası (VIP'e özel olanlar dahil)
- `UPGRADE_MAX`, `UPGRADE_STEP`, `upgrade_cost()` — ekipman geliştirme
- `DAILY_REWARDS` — 7 günlük döngü

## Arayüz
- `scripts/ui/uik.gd` — tema, temel bileşenler, modal, simge/portre yükleme.
- `scripts/ui/lux.gd` — referans görsellerdeki stil: menü öğesi (`NavItem`), sekme (`TabItem`),
  portre kartı, istatistik çubuğu, simge düğmesi, cüzdan, ekipman yuvası.
- `scripts/ui/hud.gd` — oyun içi arayüz: portreli can/dayanıklılık çubukları, saat plakası, duraklat,
  görev kutusu, rakip çubuğu, tur sayacı, diyalog, dükkân, karakter sayfası.
- `scripts/ui/touch_controls.gd` + `touch_layout_editor.gd` — dokunmatik kontroller ve düzen editörü.
- `scripts/ui/settings_panel.gd` — dil, ses, grafik, **kamera**, dokunmatik, **gizlilik** seçenekleri.

## Kayıt dosyaları (`user://`)
| Dosya | İçerik |
|---|---|
| `ludus_save.json` (+ `.bak`) | Profil (`SaveIO`, SHA-256 sağlamalı) |
| `ludus_settings.json` | Ayarlar |
| `losso_meta.json` | VIP, günlük ödül, reklam sayacı, bekleyen ödüller, kullanılmış satın alma jetonları |
| `crumbs.log` | Çökme teşhisi için son adımlar |

## Android
- `addons/losso_services/` — Godot editör eklentisi; dışa aktarımda AAR + Maven bağımlılıkları ekler,
  AdMob uygulama kimliğini bildirime (manifest) yazar.
- `android_plugin/` — eklentinin Java kaynağı (`org.losso.services.LossoServices`). Derleme:
  `cd android_plugin && gradle assembleRelease` → `build/outputs/aar/LossoServices-release.aar`
  → `addons/losso_services/bin/`. (`libs/godot-lib.template_release.aar` git'e girmez; Godot dışa aktarım
  şablonundan alınır.)
- `export_presets.cfg` — Android (Gradle derlemesi, min SDK 24, hedef SDK 36, arm64), Linux, Windows.

## Araçlar
- `tools/gen_ui_art.py` — menü simgeleri, defne çelengi, logo miğferi, sancak dokusu, kilitli siluetler,
  uygulama simgesi (uyarlanabilir + tek renkli), açılış ekranı (`assets/brand/`).
- `tools/gen_audio.py`, `gen_textures.py`, `gen_icons.py`, `gen_ambience.py`, `gen_hands.py`.

## Testler (`tests/`, dışa aktarıma girmez)
- `smoke.gd` (ludus oynanışı), `arena_smoke.gd -- win|lose|tour`, `convo_test.gd`, `gift_test.gd`,
  `coop_smoke.tscn -- host|client` (oda koduyla katılım dahil), `menu_shot.gd` (menü ekran görüntüleri),
  `combat_shot.gd` (dövüş arayüzü; `LUDUS_CAMERA=tp` ile üçüncü şahıs).
