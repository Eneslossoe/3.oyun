class_name Lines
## Türkçe diyaloglar ve ortam sohbetleri.

const DOCTORE_GREET := [
	"Gözlerini yere indir ve dinle. Bu okulda tek bir kanun vardır: benim sözüm.",
	"Ter dökmeyen, kan döker. Kılıcını al ve işe koyul.",
	"Efes halkı korkakları yuhalar. Sen korkak mısın, tiro?",
	"Lanista seni ucuza almadı. Paranın karşılığını ödeyeceksin.",
	"Arena merhamet bilmez. Ben de bilmem.",
]
const DOCTORE_PRAISE := [
	"Hm. Fena değil. Ama yetmez.",
	"Bugün kılıcın biraz daha az titriyordu. Devam et.",
	"Kalabalık seni sevecek... eğer yaşarsan.",
	"İşte bir gladyatörün duruşu. Böyle kal.",
]
const DOCTORE_SCOLD := [
	"Kılıcını bir çoban değneği gibi tutuyorsun! Tekrar!",
	"Yoruldun mu? Arenada kimse sana nefes aldırmaz!",
	"Ayaklarını kullan! Ağaç gibi dikilen ölür!",
	"İçtimaya geç kaldın. Bunun bedelini ödersin.",
	"Görevlerini tamamlamadın. Bu gece ekmeğin yarım.",
]
const DOCTORE_TRAIN_SHOUTS := [
	"Kalkan yukarı!",
	"Bir! İki! Vur!",
	"Nefesini kontrol et!",
	"Daha sert! Palus sana gülüyor!",
	"Ayak! Ayak! Ayak!",
	"Gözünü rakipten ayırma!",
]
const DOCTORE_ROLLCALL := "İÇTİMA! Herkes avluya! Doktore'nin önünde sıraya girin!"

const COMRADE_LINES := [
	"Doktore bugün yine kudurmuş. Başını eğik tut, kardeşim.",
	"Ben Galya'da bir köyün demircisiydim. Şimdi ise... Efes'in eğlencesiyiz.",
	"Arpa lapası yine soğuk. Gladyatörlere 'arpa yiyenler' derler, bilir misin?",
	"Bir gün özgürlük kılıcını, rudisi alacağım. Sonra Trakya'ya döneceğim.",
	"Geçen ay Spiculus'u arenada gördüm. Tanrılar şahidim olsun, yenilmez bir adam.",
	"Dönen direkten korkma. Eğil, zıpla, nefes al. Hepsi bu.",
	"Medicus'a git, yaraların kokmaya başlamadan.",
	"Lanista seni Taşra Oyunları'na yazdırmayı düşünüyormuş. Önce üçüncü seviyeye ulaş.",
	"Değirmende çalışmak bacaklarını taş gibi yapar. Doktore boşuna yollamıyor.",
	"İdman dövüşü ister misin? Sana bir iki numara öğretirim.",
	"Kalabalık cesur olanı sever. Ama aptal cesaret seni mezara sokar.",
	"Efes'in gladyatör mezarlığında yüzlerce kardeşimiz yatıyor. Onları onurlandır.",
]
const COMRADE_SPAR_OFFER := "İdman dövüşü mü? Rudisler hazır. Kim önce yere düşerse kaybeder."
const COMRADE_YIELD := ["Tamam! Tamam, pes ediyorum!", "Yeter... bugün senin günün.", "Hah! İyi vuruş, kardeşim."]
const COMRADE_WIN := ["Kalk bakalım. Arenada bu kadar şanslı olmazsın.", "Yine yere serildin. Doktore görmesin."]

const TOWNSFOLK_LINES := [
	"Artemis Tapınağı'nı gördün mü? Dünyanın harikalarından biri derler!",
	"Liman yine Mısır gemileriyle dolu. Buğday fiyatı düşer belki.",
	"Gladyatör müsün? Geçen oyunlarda Murmillo Kaeso'ya bütün maaşımı yatırdım...",
	"Celsus Kütüphanesi'ni gördün mü? Roma bile böylesini kıskanır.",
	"Agora'da hırsızlara dikkat et, yabancı.",
	"Bu sıcakta zeytinyağı bile kaynar. Gölgeye geç.",
	"Arenadaki son kavgada kalabalık öyle bağırdı ki tiyatronun taşları titredi!",
	"Bergama'dan bir hekim gelmiş. Galenos diye biri, gladyatörleri tedavi ediyormuş.",
	"Kaystros nehri yine çamur taşıyor. Liman bir gün dolacak, görürsün.",
	"Lanista Kallistratos'un okulu Asia'nın en iyisiymiş. Sert adamdır ama.",
	"Bayram geliyor! Artemis Şenlikleri'nde büyük dövüşler olacak.",
	"Bir gladyatörün terinden yapılan merhem güzelleştirirmiş... Hı, dalga geçiyorum.",
]
const TOWNSFOLK_CHATTER := [
	["Zeytinin fiyatı yine artmış!", "Hasat kötüydü, ne bekliyordun?"],
	["Oyunlara gidecek misin?", "Kaçırır mıyım hiç! Ön sıralardan yer tuttum."],
	["Vali yine yeni vergi koymuş.", "Roma'nın hazinesi hiç dolmaz."],
	["Kızım tapınakta rahibe olacak.", "Artemis onu korusun."],
	["Limanda bir İskenderiye gemisi var.", "Papirüs getirmişlerdir, kütüphane için."],
	["Dün gece tiyatroda bir oyun izledim.", "Komedi mi tragedya mı?"],
	["Şu gladyatörlere bak, ne kollar!", "Hepsi birer köle, unutma."],
	["Balık taze mi?", "Bu sabah Kaystros'tan çıktı, yemin ederim!"],
]
const MERCHANT_GREET := {
	"armorer": "Tunç, demir, deri... Efes'in en iyi silahları bende, gladyatör. Paran varsa konuşalım.",
	"food": "Taze ekmek, incir, balık! Bir gladyatör aç dövüşmez!",
	"healer": "Yaralarına bakayım. Asklepios'un lütfu ucuz değildir ama.",
}
const GUARD_BLOCK := "Dur! Doktore'nin izni olmadan okuldan çıkamazsın, köle. (Sv.3'e ulaş)"
const GUARD_PASS := "Doktore izin verdi. Git ama gün batmadan dön."

const COOK_LINES := ["Puls hazır. Arpa lapası, bakla, biraz da kül içeceği. Ye ve güçlen.", "Yemek saati değil ama... al şu ekmeği, kimseye söyleme."]
const MEDICUS_LINES := ["Otur. Şu yarayı dikmem gerek. Dişini sık.", "Kül içeceği iç. Kemiklerin taş gibi olacak."]
const LANISTA_LINES := [
	"Sen benim yatırımımsın. Beni zengin et, ben de seni özgür kılayım... belki.",
	"Arenada ölürsen paramı kaybederim. Ölme.",
	"Kalabalık kanı sever, ama şöhret daha çok para getirir.",
]
const ARENA_ANNOUNCE := [
	"EFES HALKI! Bugün tanrılar adına kan dökülecek!",
	"Ludus Kallistratos'tan... %s!",
	"Karşısında... korkunç %s!",
]

# ------------------------------------------------------------------ arenada rakibin lafları
# Rakip dövüş boyunca oyuncuya bağırır (ses: gladiator_a..d). Oyuncu meydan okursa cevap verir.
const TAUNT_START := [
	"Bugün kum senin kanını içecek!",
	"Gel bakalım, çaylak! Seni tribünlere ibret yapacağım.",
	"Efes seni son kez görüyor!",
	"Annene veda ettin mi? Etmediysen geç kaldın.",
	"Kalabalığı duyuyor musun? Senin sonunu istiyorlar.",
	"Ludus Kallistratos mu? Oranın adamları hep çabuk düşer.",
	"Tanrılar bugün benden yana, haberin olsun!",
	"Korkma. Çabuk bitireceğim.",
]
const TAUNT_UNARMED := [
	"Yumruklarla mı geldin? Bu bir şaka mı?",
	"Silahın bile yok! Seni kemiklerinden tanıyacaklar.",
	"Çıplak elle mi? Cesaretine saygım var, aklına yok.",
]
const TAUNT_HIT := [
	"Acıdı mı?",
	"Bu daha başlangıç!",
	"Kalkanını kaldır, zavallı!",
	"Kanını gördüler! Duyuyor musun nasıl bağırıyorlar?",
	"Bir daha! Bir daha!",
	"Yavaşsın, çaylak. Çok yavaş.",
	"Bunu sana Doktore mi öğretti? Ona selamımı söyle.",
]
const TAUNT_HURT := [
	"Hah! Sinek ısırığı!",
	"Buna mı vuruş diyorsun?",
	"Lanet olsun!",
	"Bunu ödeyeceksin!",
	"İyi vurdun. Ama yetmez!",
	"Benim kanımı mı akıttın? Seni gebertirim!",
]
const TAUNT_BLOCK := [
	"Boşuna uğraşma!",
	"Bu kalkanı geçemezsin!",
	"Hep aynı yerden mi vuracaksın?",
	"Hamleni gözlerinden okuyorum.",
]
const TAUNT_PARRIED := [
	"Şanslı bir savuşturma!",
	"Bir daha olmaz!",
	"Fena değil. Hiç fena değil.",
]
const TAUNT_LOW := [
	"Daha bitmedi!",
	"Tanrılar, bana güç verin!",
	"Ayaktayım! Hâlâ ayaktayım!",
	"Beni yere sermeden zafer yok, çaylak!",
]
const TAUNT_PLAYER_LOW := [
	"Diz çök! Halk ölümünü istiyor!",
	"Son nefesini iyi kullan.",
	"Bitti, çaylak. Kabul et artık.",
	"Bak, başparmaklar aşağıyı gösteriyor!",
]
const TAUNT_WIN := [
	"Kum kanınla doydu!",
	"Kalabalık! Bana bakın! Zafer benim!",
	"Bir dahaki sefere, çaylak. Eğer bir dahaki sefer olursa.",
]
## Oyuncu meydan okuyunca rakibin cevabı
const TAUNT_REPLY := [
	"Konuşma, dövüş!",
	"Sözlerin kılıcından keskin.",
	"Bağır bakalım! Ölürken de böyle bağıracak mısın?",
	"Laf çok, cesaret yok!",
	"Gel de bunu yüzüme söyle!",
	"Seni susturmak bana zevk verecek.",
]
## Oyuncunun meydan okuması (dövüşte El / E düğmesi)
const PLAYER_TAUNTS := [
	"Gel de al, korkak!",
	"Efes bugün benim adımı haykıracak!",
	"Kalkanının arkasından çık da yüzünü göreyim!",
	"Bu kadar mı? Daha ısınmadım bile!",
	"Kalabalık! Bu adamın sonunu izleyin!",
	"Kılıcını kaldır, seni bekliyorum!",
	"Yoruldun mu? Nefesin kesildi bile!",
]

const PHILOSOPHER_LINES := [
	"Efesli Herakleitos ne der bilir misin? 'Aynı ırmakta iki kez yıkanılmaz.' Arenada da aynı rakiple iki kez dövüşülmez.",
	"Her şey akar, gladyatör. Bugün köle, yarın kahraman... ya da toz.",
	"Savaş her şeyin babasıdır, demiş Herakleitos. Senin baban da kılıcın olmuş.",
	"İnsanın karakteri onun kaderidir. Arenada kaderini kendin yazarsın.",
	"Uyanık olanların ortak bir dünyası vardır; uyuyanlar ise kendi dünyalarına döner. Uyanık kal.",
]
const KID_LINES := ["Gladyatör! Gladyatör!", "Bak anne, gerçek bir gladyatör!", "Kılıcını görebilir miyim?"]
const ARENA_GUARD := "Amfitiyatronun kapıları sadece oyun günlerinde ve Lanista'nın listesindekilere açılır."

# ------------------------------------------------------------------ okul arkadaşları arası sohbetler
# Her satır [konuşan, metin]: 0 = sohbeti açan, 1 = karşısındaki, 2 = üçüncü kişi (varsa).
const COMRADE_DIALOGUES := [
	[[0, "Galya'da şimdi hasat zamanıdır. Buğday tarlaları altın gibi dalgalanır."], [1, "Trakya'da da öyle. Babam sabah karanlığında atları eğerlerdi."], [0, "Bir gün o tarlaları yeniden göreceğim. Tanrılar şahidim olsun."], [1, "Önce arenadan sağ çık, kardeşim. Sonra tarlaları düşünürüz."]],
	[[0, "Rudisi alan bir gladyatör gördün mü hiç?"], [1, "Gördüm. Tahta kılıcı havaya kaldırdığında bütün tribün ayağa kalktı."], [0, "Kaç dövüşten sonra?"], [1, "Otuz. Beş yıl, otuz dövüş."], [0, "Otuz... Ben üçüncüsünü bile düşünemiyorum."], [1, "Düşünme o zaman. Yalnızca bir sonrakini düşün."]],
	[[0, "Doktore'nin sırtındaki yaraları gördün mü? Eskiden o da arenadaymış."], [1, "Duydum. Murmillo'ymuş. Kırk dövüş, tek yenilgi."], [0, "O tek yenilgiyi kime yaşamış acaba?"], [1, "Sakın sorma. Geçen sefer soran üç gün değirmen çevirdi."]],
	[[0, "Omzum hâlâ zonkluyor. Juba'nın kalkanı taş gibi."], [1, "Asklepiades'e göster. Sirkeyle yıkar, iki güne bir şeyin kalmaz."], [0, "O sirke yaradan daha çok acıtıyor."], [1, "Acıtan iyileştirir derler. Ben de inanmıyorum ama."]],
	[[0, "İlk arenamda dizlerim titriyordu. Kum öyle sıcaktı ki ayaklarım yanıyordu."], [1, "Herkesin dizleri titrer. Kalabalığın sesi göğsüne vurur, değil mi?"], [0, "Evet. Ama kılıç ilk kez kalkana çarpınca her şey sustu. Sadece o vardı."], [1, "İşte o sessizliği bul. Orada yaşarsın."]],
	[[0, "Bu sabah Nemesis'in sunağına bir parça ekmek bıraktım."], [1, "Ekmeğini kuşlar yer, kardeşim."], [0, "Yesinler. Tanrıça niyete bakar, ekmeğe değil."], [1, "O zaman benim için de dua et. Yarın Doktore'yle idmanım var."]],
	[[0, "Lanista'nın verdiği sikkeleri biriktiriyorum. Her turnuvadan birkaç denarius."], [1, "Ne yapacaksın onları?"], [0, "Bir gün kendimi satın alacağım. Özgür bir adam olarak Efes'te dolaşacağım."], [1, "O gün geldiğinde ilk şarabı benden iste."]],
	[[0, "Bu sıcakta zırh fırın gibi. Terim gözüme akıyor."], [1, "Ağustos böceklerini dinle. Onlar bile bağırıyor."], [0, "Akşam olsa da çeşmenin başına otursak."], [1, "Akşam olunca Doktore'nin aklına başka iş gelir, görürsün."]],
	[[0, "Çocukken ninem bana Herakles'in on iki görevini anlatırdı."], [1, "Bizim de on iki görevimiz var. Palus, değirmen, taş, atlar..."], [0, "Ha! Ama Herakles'in bir Doktore'si yoktu."], [1, "Belki vardı da anlatmadılar."]],
	[[0, "Ahırdaki kır at bugün beni ısırdı."], [1, "Sana alışmamış. Yanına bir elmayla git."], [0, "Elmayı ben yerim, at da samanını."], [1, "O zaman ısırılmaya devam edersin."]],
	[[0, "Duydunuz mu? Artemis Şenlikleri'nde vali de oyunları izleyecekmiş."], [1, "Vali gelirse Lanista en iyilerini gönderir."], [2, "En iyileri, yani bizi. Ya da cesetlerimizi."], [0, "Uğursuzluk etme! Tükür yere."]],
	[[0, "Değirmen taşını çevirmekten kollarım koptu."], [1, "Arenada kalkan tutarken o kollara şükredeceksin."], [0, "Şükrederim. Ama şimdi değil."]],
	[[0, "Dün gece rüyamda annemi gördüm. Bana bir şey söylüyordu ama duyamadım."], [1, "Belki 'kalkanını indirme' diyordu."], [0, "Gülme. Benim için önemliydi."], [1, "Biliyorum, kardeşim. Hepimiz birilerini düşlüyoruz."]],
	[[0, "Thraex mı daha iyi, murmillo mu?"], [1, "Murmillo. Büyük kalkan, ağır miğfer. Duvar gibi durur."], [2, "Duvarlar yavaştır. Thraex'in eğri kılıcı o duvarın arkasına uzanır."], [1, "Arenada görürüz kimin haklı olduğunu."]],
	[[0, "Juba, sen hiç aslan gördün mü?"], [1, "Nubya'da çok. Geceleri kükremesi köyü titretirdi."], [0, "Arenada aslana karşı dövüşür müydün?"], [1, "Aslan aç değilse, belki. Aç bir aslana karşı kimse dövüşemez."]],
]

## Bazı diyaloglar belli kişilere aittir (kökeni ya da dövüş sınıfı geçtiği için). Anahtar diyaloğun
## ilk satırı; her rol için gereken ad (boş: herhangi biri, A|B: ikisinden biri). Ayrıca kimse kendi
## adının geçtiği satırı söylemez.
const DIALOGUE_CAST := {
	"Galya'da şimdi hasat zamanıdır. Buğday tarlaları altın gibi dalgalanır.": ["Brennus", "Sitalkes"],
	"Juba, sen hiç aslan gördün mü?": ["", "Juba"],
	"Thraex mı daha iyi, murmillo mu?": ["", "Brennus|Dorkas", "Juba"],
}
## Kişiye özel tek satırlar (kendi geçmişini anlatan): yalnızca sahibi söyler.
const COMRADE_LINE_OWNER := {
	"Ben Galya'da bir köyün demircisiydim. Şimdi ise... Efes'in eğlencesiyiz.": "Brennus",
	"Bir gün özgürlük kılıcını, rudisi alacağım. Sonra Trakya'ya döneceğim.": "Sitalkes",
}

const COMRADE_MEAL_DIALOGUES := [
	[[0, "Yine arpa lapası. Yine bakla."], [1, "Şikâyet etme. Pazardaki dilenciler bunu bulsa başına koyar."], [0, "Bir parça et, bir kadeh şarap... Çok mu şey istiyorum?"], [1, "Turnuvayı kazan, Lanista sana kuzu kızartır. Belki."]],
	[[0, "Aşçı Phoebus bugün lapaya bal katmış!"], [1, "Bal mı? Biri bayram mı ilan etti?"], [0, "Lanista'nın misafirleri varmış. Artanı bize kalmış."], [1, "Misafirleri hiç eksik olmasın."]],
	[[0, "Kül içeceğini iç, kemiklerin güçlenir diyorlar."], [1, "Tadı yanmış odun gibi."], [0, "Arenada kırılmayan kemiğin tadı daha güzel ama."], [1, "Haklısın. Ver şunu, bir dikişte içeyim."]],
	[[0, "Şu ekmeğin yarısını ver, sana yarın benimkini veririm."], [1, "Geçen hafta da böyle demiştin."], [0, "Geçen hafta Doktore ekmeğimi kesmişti. Bu hafta kesmez."], [1, "Al bakalım. Ama yarın unutursan dövüşte acımam."]],
]

## Yeni tirodan (oyuncudan) söz eden sohbetler: oyuncu ilerledikçe.
const COMRADE_TIRO_DIALOGUES := [
	[[0, "Yeni tironun yumruğunu gördün mü? Palusu yerinden oynatıyordu."], [1, "Gördüm. Doktore bile bir an durup baktı."], [0, "Çok hızlı yükseliyor. Kıskananlar olur."], [1, "Arena kimseyi kıskanmaz. Herkesi aynı terazide tartar."]],
	[[0, "Tiro arenadan sağ dönmüş, duydun mu?"], [1, "Duydum. Kalabalık adını bağırmış."], [0, "Bir dövüş kazanan herkesin adını bağırırlar. Asıl ikinciye bakacağız."], [1, "Kıskançlık kokusu alıyorum, kardeşim."]],
]

const DOCTORE_CORRECT := [
	"Kalkanını yukarıda tut, başını açık bırakıyorsun!",
	"Ayaklarını sabit bas! Rüzgârda sallanan kamış gibisin!",
	"Gözün rakipte olsun, kılıcında değil!",
	"Daha hızlı! Arenada kimse seni beklemez!",
	"Vuruşunu nefesinle birlikte ver!",
	"Dirseğini kapat! O açıklığa bir mızrak sığar!",
	"Geri çekilirken kalkanını indirme!",
	"Güzel! İşte böyle. Bir daha!",
]
const COMRADE_ACK := ["Evet, Doktore!", "Emredersin, Doktore!", "Anlaşıldı!"]

## Oyuncu yakından geçerken okul arkadaşlarının söyledikleri (duruma göre).
const COMRADE_GREET_MORNING := ["Günaydın, tiro. Uyuyabildin mi?", "Sabah oldu bile. Doktore'nin sesi şimdiden kulağımda.", "Erkencisin. Doktore bunu sever."]
const COMRADE_GREET_DAY := ["Bu sıcakta su içmeyi unutma, tiro.", "Güneş tepede. Gölge bulursan bırakma.", "Kolların yorgun görünüyor. Akşama az kaldı."]
const COMRADE_GREET_EVENING := ["Bugün de sağ çıktık, kardeşim.", "Akşamın serinliği gibisi yok.", "Otur biraz. Bacakların titriyor."]
const COMRADE_PLAYER_HURT := ["Kan kaybediyorsun, kardeşim. Hekime görün.", "Yüzün bembeyaz. Revire git, Asklepiades sarsın."]
const COMRADE_PLAYER_WIN := ["Arenadan sağ döndün! Kalabalık adını bağırıyormuş.", "Duydum, rakibini kuma gömmüşsün. Aferin, kardeşim."]
const COMRADE_PLAYER_LOST := ["Bir yenilgi seni bitirmez. Kalk ve yeniden başla.", "Ben de ilk dövüşümde yere serildim. Utanma."]

# ------------------------------------------------------------------ kentte satıcı bağırışları
const CALLS_FOOD := ["Taze ekmek! Fırından yeni çıktı!", "İncir, üzüm, nar! Efes'in en tatlısı!", "Sıcak ekmek, kuru balık, peynir!"]
const CALLS_HEALER := ["Şifalı otlar! Merhem, sargı, ilaç!", "Yaranız mı var? Nikandros'un merhemi iyileştirir!", "Ada çayı, kekik, sakız! Her derde deva!"]
const CALLS_ARMORER := ["Tunç miğfer, demir kılıç! Gelin bakın!", "Kalkanınız mı yarıldı? Hephaistion onarır!", "Dövme demir, keskin ağız! Gladyatörlere özel!"]
const CALLS_WINE := ["Efes şarabı! Lydia'nın mahzeninden!", "Sakız adasının şarabı, bal gibi tatlı!", "Bir kadeh şarap, yorgunluğa ilaç!"]

# ------------------------------------------------------------------ kentlilerin uzun sohbetleri
const TOWNSFOLK_TALKS := [
	["Duydun mu, Celsus'un oğlu kütüphaneyi bitirmiş.", "Babasının mezarı da içindeymiş, öyle diyorlar.", "Kitapların arasında yatmak... Ne güzel bir son.", "Ben şarap fıçılarının arasında yatmayı yeğlerim."],
	["Limanda yine kavga çıkmış.", "Mısırlı denizcilerle bizimkiler mi?", "Kimin kim olduğu belli değildi. Herkes birbirine girmişti.", "Şarap ucuzlayınca böyle olur."],
	["Tapınağa adak götürüyorum. Oğlum hasta.", "Artemis şifasını eksik etmesin.", "Aktar Nikandros'a da göster. Otları iyi gelir.", "Gösterdim. Tanrıçayla hekimi birlikte deniyorum."],
	["Tiyatroda yeni bir oyun varmış. Aristophanes'ten.", "Kurbağalar mı? Onu üç kere izledim.", "Brekekeks koaks koaks!", "Sus, millet bakıyor!"],
	["Buğday yine pahalanmış.", "İskenderiye gemileri gecikmiş, ondan.", "Roma doymadan bize sıra gelmez."],
	["Oyunlara yer buldun mu?", "Lanista Kallistratos'un adamlarından aldım.", "Ön sıra mı?", "Ön sıraya kan sıçrar. Ben ortadan aldım."],
	["Komşunun kızı Bergamalı bir tüccarla evleniyormuş.", "Çeyizi hazır mı bari?", "Üç sandık, iki köle, bir de bağ."],
	["Bu yıl zeytinler erken olgunlaştı.", "Sıcaktan. Ağustos böcekleri bile susmuyor.", "Hasada yetişecek el bulunmuyor ama."],
]
