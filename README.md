# Paqon Durak

Məxmər çayxana yerli bota qarşı oflayn Podkidnoy oynamaq üçün Azərbaycan dilində portret masadır.

## İşə salma

- Kompüterdə `project.godot` faylını Godot 4-ə idxal edin və **F5** ilə layihənin əsas səhnəsini açın. Quruluş Godot 4.7.2 ilə yığılıb.
- Android APK yaratmaq üçün Godot 4.7.2 ixrac şablonunu və Android SDK-nı qurun. Təmiz iş qovluğunda **Project → Setup Android Build** ilə şablonu quraşdırın, sonra layihədəki Gradle və Java dəyişikliklərini `git restore -- android/build` əmri ilə bərpa edin. Firebase Console-dan `az.paqon.durak` tətbiqinin `google-services.json` faylını endirib `android/build/google-services.json` yoluna yerləşdirin. **Android** ixrac profili Gradle ilə yığılır.

### Qonaq hesabı

Android oyunu açıldıqda Firebase-də saxlanmış sessiya bərpa olunur və ya anonim hesab yaradılır. Firestore-da hesabın adı varsa, eyni ad götürülür. Yeni ad `nickOwners` və `nicknames` kolleksiyalarında bir tranzaksiyada saxlanılır. `GuestNickname.java` müvəqqəti `Paqon_XXXXXXXX` formatını yaradır. Format dəyişəndə `firestore.rules` faylındakı yeni ad yoxlaması da uyğunlaşdırılmalıdır. Mövcud adlar saxlanılır.

**Hesab** menyusundan qonaq kimi davam etmək və ya Google hesabı ilə daxil olmaq olar. Yeni Google hesabı qonaq hesabına bağlananda həmin Firebase UID-si və ləqəb saxlanılır. Google hesabı əvvəldən istifadə olunubsa, oyunda həmin hesaba keçməzdən əvvəl təsdiq göstərilir.

Firebase-də **Anonymous** və **Google** giriş metodları, Cloud Firestore və layihədəki Firestore qaydaları aktiv olmalıdır. Hər Android imzasının SHA-1 izini Firebase-də `az.paqon.durak` tətbiqinə əlavə etdikdən sonra `google-services.json` faylını yeniləyin. Play-də yayılan versiya üçün **Play App Signing** sertifikatının izi istifadə olunur.

Play üçün **Android Play** ixrac profili AAB yaradır. Buraxılış açarının yolu, alias-ı və şifrəsi Godot ixrac ayarları və ya `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER` və `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` mühit dəyişənləri ilə verilir. Keystore və şifrə repo xaricində saxlanılır.

### Onlayn 1v1

**Açıq** bölməsində 2–6 nəfərlik açıq masalara baxıb seçilən masaya qoşulmaq olar. **Özəl** bölməsi otaq kodu ilə qoşulmağa, oyunu izləməyə və özəl otaq yaratmağa imkan verir. Özəl otağın sahibi ən azı iki nəfər qoşulanda oyunu başlada və boş yerləri botlarla doldura bilər. Oyun başladıqdan sonra otaq kodu ilə **İzlə** seçimi açıq kartları və gedişləri göstərir. AppBackend kartları paylayır, gedişləri yoxlayır və nəticəni PostgreSQL-ə yazır. Bağlantı kəsildikdə oyunçu eyni hesabla matça qayıdır. Canlı xidmətin konfiqurasiyasında `pagon` tətbiqi aktiv olmalıdır.

## Sınaq

Yoxlamalar ayrıca izlənir. Android-də bir əllə istifadə, sıx əl, iki telefonla canlı matç və Google girişi cihaz sınaqlarına daxildir.

**Oyun yarat** bölməsində masa tipini, sürəti, kart dəstini və onlayn masa qaydalarını seçin. Yerli botla oyun üçün **Profil → Pulsuz məşq** və ya **Oyun yarat → Məşq** seçin. Kartı iki dəfə toxunaraq və ya masaya sürükləyərək oynayın. Matçın sonunda **Yenidən başla** yeni dəst paylayır.

### Mərhələ 1-in sabit ssenarisi

Köhnə ssenarini avtomatik yoxlamaq üçün `godot --headless -- --verify` əmrini işlədin. Aşağıdakı gedişlər həmin ssenariyə aiddir.

1. 36 kartlıq dəstdən sabit əl paylanır.
2. **6♣** kartına toxunun, sonra qaldırılmış karta təkrar toxunaraq hücum edin. Eyni kartı masaya sürükləmək də mümkündür. **9♠** ilə cəhd edin və ya kartı hədəfdən kənara buraxın. Azərbaycan dilində səbəb görünəcək.
3. Rəqib **6♣** kartını **8♣** ilə vurur. **Bitdi** düyməsinə toxunun. Rəqib **6♥** ilə hücum edir. **7♥** kartını birbaşa onun üzərinə sürükləyin. Müdafiə kartı bir qədər sağa və aşağı oturur və altdakı kartın dəyəri ilə işarəsi görünür.
4. Rəqibin **J♦** hücumundan sonra **Götür** düyməsinə toxunun. Valet ələ keçir və sınaq tamamlanır. **Yenidən başla** eyni paylamanı bərpa edir. **Masa ayarları** sınaq bitəndə hazırlıq ekranına qaytarır. Müdafiə zamanı **Götür** düyməsi görünür. Yuxarı paneldə **Çıxış**, səs və qısa qaydalar var.

## Masa görünüşünün sınağı

Godot-da **F5** düyməsini basın, sonra **Profil → Pulsuz məşq** seçin. Oyun pəncərəsini birbaşa sınaq vəziyyətində açmaq üçün layihə qovluğundan bu əmrləri icra edin.

- `godot -- --preview-attack` — müdafiə kartı masaya qoyulandan sonra **Bitdi** düyməsi.
- `godot -- --preview-defend` — oynana bilən **7♥** və **Götür** düyməsi.
- `godot -- --preview-full` — masada altı cüt və əldə 15 kart olan görünüş sınağı.

Hər paylamada masanın yuxarı kənarında bir və ya iki çayxana əşyası görünür. Sınaq quruluşunda **R** düyməsi ilə bütün düzülüşlərə növbə ilə baxın. Pəncərənin ölçüsünü dəyişərək masanı müxtəlif ekranlarda yoxlayın.

Kəsik və jest zolağı üçün ayrılmış sahəni kompüterdə sınaqdan keçirmək üçün, məsələn, `godot --resolution 390x910 -- --preview-full --safe-insets=8,43,8,34` əmrini işlədin. Rəqəmlər sol, üst, sağ və alt boşluqlardır.

Yuxarıdakı 100 fiş göstəricisi sınaq dəyəridir. Səs düyməsi ümumi səsi idarə edir. Sürətli söhbət ikonu gələcək imkan üçün yer saxlayır.

## Nəyə baxmalı

- **Modern Baku Terrace** — Bakı Bulvarı, Xəzər sahili və Alov Qüllələrinin real panoramik fotosu. Fil sümüyü rəngli oval masa, isti ağac/şampan haşiyə, mirvari ağ və indiqo HUD, şəbəkəli kart arxası, yumşaq kölgəli mədəni əşyalar və ikonlu Pas/Götür düymələri saxlanılır. Foto müəllif və lisenziya məlumatı `assets/BAKU_TERRACE_CREDIT.md` faylındadır.

`Mərhələ 1/Qız qalası.png` və `Mərhələ 1/Qısa əl.png` masanı sıx və qısa əllə göstərir. `Mərhələ 1/Sınaq.mp4` sınaq gedişlərini göstərir.

## Manat və jeton sınağı

Hər açılışda 10 sınaq manatı və 5 jeton verilir. **Payla** və **Yenidən başla** seçilən giriş haqqını tutur (1, 2 və ya 5 sınaq manatı). Kartı masaya qoyandan sonra rəqibin cavabından əvvəl aşağı sağdakı əyri ox ikonuna toxunun. İkonun yanındakı jeton simvolu və **1** rəqəmi əməliyyatın qiymətidir. Kart əvvəlki yerinə qayıdır və eyni gedişin qalan vaxtı bərpa olunur. Rəqib cavab verəndə əməliyyat bağlanır. Bu balanslar yerli sınaq üçündür və tətbiq yenidən açıldıqda sıfırlanır.

## Növbə vaxtı

Aktiv profil nişanında dolu rəng, azalan halqa və saniyə sayı görünür. Hər gediş üçün normal sürətdə 18 saniyə, sürətli rejimdə 12 saniyə verilir. Vaxt bitəndə yerli sınaq tamamlanır və yenidən başlatmaq olur. Android cihazında növbə sizə keçəndə 75 ms vibrasiya göndərilir.

## Təhvil

Mərhələ 1 tamamlanıb. Godot 4 və GDScript-də sabit gedişli yerli prototip hazırlanıb. `scripts/scenario.gd` həmin ssenarini, `scripts/deck.gd` ortaq kart görünüşünü, `scripts/table_theme.gd` rəngləri və `assets/mətn.csv` ekran mətnlərini saxlayır.

## Mərhələ 2 · Podkidnoy və yerli bot

Modern Baku Terrace masasında bir oyunçu və bir yerli bot üçün tam oflayn matç oynamaq mümkündür. `scripts/podkidnoy.gd` qaydaları və botun kart seçimini idarə edir.

1. **Paylama.** Standart seçim 36 kartdır. 24 kartlıq dəst 9-dan tuza, 36 kartlıq dəst 6-dan tuza, 52 kartlıq dəst 2-dən tuza qədər hər dörd rəngi əhatə edir. Seçilmiş dəst qarışdırılır, hər tərəfə 6 kart verilir. Qalan dəstin altındakı açıq kart kozırın rəngini müəyyən edir və ən sonda çəkilir. İlk hücumu əlində ən kiçik kozır olan tərəf edir. Heç bir əldə kozır yoxdursa, ilk hücumçu təsadüfi seçilir.
2. **Hücum və müdafiə.** İlk hücum kartı sərbəst seçilir. Sonrakı hücum kartının dəyəri masadakı istənilən kartın dəyərinə uyğun gəlməlidir. Bir raundda ən çox 6 kartla və müdafiəçinin raundun əvvəlində əlində olan kart sayı qədər hücum etmək olar. Eyni rəngin daha böyük kartı və ya adi karta qarşı kozır müdafiə üçün keçərlidir. «Perevodnoy» rejimində müdafiəçi ilk hücum kartı vurulmamışdan əvvəl eyni dəyərli kartla hücumu növbəti oyunçuya ötürə bilər.
3. **Pas və raundun sonu.** Hücum etmək hüququ olan hər oyunçu növbəsində «Pas» verə bilər. Bütün uyğun hücumçular ardıcıl pas verəndə raund bağlanır. Yeni hücum kartı veriləndə pas ardıcıllığı sıfırlanır; daha əvvəl pas verən oyunçular yenidən hücum edə bilər. «Götür» mərhələsində müdafiəçi kartları götürür, hücumçular isə raund limitinədək uyğun kart əlavə edə bilər. Raund bağlananda uğurlu müdafiədə masadakı kartlar atılır, götürmədə müdafiəçi hamısını alır.
4. **Kart çəkmə.** Raunddan sonra əvvəl hücumçu, sonra müdafiəçi əli 6 karta çatana və ya dəst bitənə qədər kart çəkir. Məsələn, dəstdə 2 kart qalıbsa və hücumçunun əlində 4 kart varsa, hər iki kartı hücumçu çəkir.
5. **Nəticə və yenidən oynamaq.** Dəst boş olanda raundun sonunda əlini boşaldan tərəf qalib gəlir. Son raundda hücumçu son kartlarını oynayıb müdafiəçi onları öz son kartları ilə uğurla vurarsa, nəticə «Heç-heçə» olur. Onlayn giriş fişləri heç-heçədə atomik qaydada hər oyunçuya geri qaytarılır. Nəticə pəncərəsi «Qələbə», «Məğlubiyyət · Paqon» və ya «Heç-heçə» göstərir; «Yenidən oyna» yeni qarışdırma ilə başlayır.
6. **Bot.** Bot öz əlindən və açıq masa məlumatından istifadə edir. Hər gediş oyunçunun gedişi ilə eyni qayda yoxlamasından keçir.

### «Oyunu başlat» seçimləri

- **Mərhələ 2 tamamlanıb.** Pulsuz məşqdə botla 1v1: Podkidnoy/Perevodnoy, 24/36/52 kart, 18/12 saniyəlik növbə. Bot müdafiə, ötürmə, götürmə sonrası əlavə hücum və pas qərarlarını eyni qayda mühərriki ilə edir. Heç-heçə və nəticə pəncərəsi dəstəklənir.
- **Mərhələ 3 tamamlanıb.** Açıq masa axtarışı və serverin idarə etdiyi onlayn 1v1 matç canlı AppBackend-də işləyir. Firebase girişini, matça yenidən qoşulmanı və nəticənin PostgreSQL-də saxlanmasını əhatə edir.
- **Mərhələ 4 tamamlanıb.** 2, 3, 4, 5 və 6 nəfərlik masalar, «qonşular / tümü» seçimləri və «Özəl oyun». Özəl masa otaq kodu ilə açılır. Masada kart animasiyaları, yer üzrə rol nişanları və tamaşaçı görünüşü var. Çoxoyunçulu masada 24 kartla ilkin 6 kartlıq paylamadan sonra kozır üçün kart qalmalıdır, buna görə 24 kart seçimi 2 və 3 nəfərlik masalarla məhdudlaşır.
- **Mərhələ 5.** Masa pillələri 0, 100, 500, 1 000, 2 500, 5 000, 10 000, 25 000, 50 000, 100 000, 1 000 000 və 10 000 000 Fişdir. Tövsiyə edilən giriş haqqı balansın beşdə birindən çox olmayan ən yüksək aktiv pillədir. Onlayn masada giriş haqqı oyun başlayanda serverdə tutulur. Məğlub olan oyunçu istisna olmaqla, insan oyunçular 10% sistem payından qalan bankı bölüşür. Heç-heçədə giriş haqqı geri qaytarılır. Aşkarlanmış bağlantı itkisindən sonra altı saniyə ərzində qayıtmayan oyunçu məğlub sayılır.

Yekun qaydalar: «Pas keç» aktivdir; «Bərabərlik» aktivdir; «Hileli» silinib və oyun yalnız ədalətli Podkidnoy/Perevodnoy qaydaları ilə işləyir. «Qonşular»da yalnız müdafiəçinin sol/sağ qonşuları əlavə kart ata bilər; «Hamı»da bütün aktiv oyunçular ata bilər. Masa və Açıq filtri bu qaydanı açıq göstərir və server matç ərzində seçimi tətbiq edir. «Sürətli oyun» bu filtrləri nəzərə almır: balansı çatan, yeri olan istənilən açıq masaya ən az boş yerlə üstünlük verərək qoşulur; uyğun masa yoxdursa, pulsuz 2 nəfərlik standart otaq yaradır.

### Mərhələ 5 · Fiş balansı və reytinq

**Profil → Fiş və reytinq** server balansını göstərir. İlk təsdiqlənmiş onlayn girişdə hesaba bir dəfə 1 000 virtual fiş və 9 Almaz verilir. İlk gündəlik bonus əlavə 1 Almaz verir. Gündəlik bonus 100 fişdir və UTC təqvim günü üzrə bir dəfə götürülə bilər. Fişlər nağdlaşdırılmır.

Açıq insan masasında serverin qalib kimi qeyd etdiyi oyunçu bir qələbə qazanır. Heç-heçə, özəl masa və botlu matç reytinqə daxil edilmir. Həftə bazar ertəsi UTC vaxtı ilə başlayır. Hər siyahı ilk 10 yeri göstərir. **Pulsuz məşq** internet və balans tələb etmədən yerli botla matç açır.

Yeni ekran üçün AppBackend-də 034-cü miqrasiya və yeni profil/bonus marşrutları tələb olunur. Qapalı Play sınağı üçün **Android Play** profili ilə buraxılış imzalı AAB yığılır. Staging quruluşu üçün `project.godot` faylında `[paqon]` bölməsinə `backend_ws` dəyəri kimi staging xidmətinin `wss://…/v1/apps/pagon/game/ws` ünvanını yazın. Firebase konfiqurasiyası həmin mühitdə qəbul edilən layihəyə aid olmalıdır.

### Dörd bölməli lobbi

- **Profil** son masa qaydaları ilə fişsiz sürətli oyun axtarır. Pulsuz məşq, reytinq, qaydalar və ayarlar da buradadır.
- **Açıq** serverdə gözləyən masaları göstərir. Rejim, yer sayı və mərcə görə süzün və seçdiyiniz masaya qoşulun.
- **Özəl** altı simvolluq kodla qoşulma və izləmə, həmçinin yaradılan otağın kodunu kopyalama imkanı verir.
- **Oyun yarat** açıq, özəl və məşq masalarının seçimlərini saxlayır. 24 kart yalnız 2–3 nəfərlə, 52 kart isə yerli məşqdə seçilir.

Açıq masaların siyahısı AppBackend-in `GET /v1/apps/pagon/game/tables` marşrutunu və `public_create` / `public_join` WebSocket əməliyyatlarını tələb edir.

## Mərhələ 6 · Mağaza, VIP və dostlar

**Profil → Mağaza və VIP** bölməsində Google hesabı ilə alış, alınmış məhsulların yenidən yoxlanması və Google Play abunəliyinin idarəsi var. Könüllü reklam hər baxışa 500 Fiş verir, gündə iki baxış mümkündür. VIP üçün gündəlik bonus 500 Fiş, reklam mükafatı 1 000 Fişdir. Mağazada masa fonu, kart arxalığı və altı avatar çərçivəsi seçmək olar. Matçlar arasında reklam göstərilmir.

**Profil → Dostlar** bölməsində öz 12 simvolluq kodunu kopyala və ya başqa oyunçunu kodla tap. Sorğu qəbul ediləndən sonra özəl masanı yaradan oyunçu dostunu dəvət edə bilər. Dost siyahısını yeniləyib dəvətə qoşulmaq üçün 5 dəqiqə var. Masa artıq başlayıbsa və ya dolubsa qoşulmaq olmur.

### Almaz və turnir

**Ana → Turnir** bölməsində səkkiz oyunçu toplananda hər hesabdan 10 Almaz bir əməliyyatda tutulur. Növbədən çıxış serverdə təsdiqlənərsə giriş haqqı tutulmur. Dörddəbir final, yarımfinal və final 1×1, 36 kart və normal sürətlə keçirilir. Heç-heçədə eyni cütlük əlavə ödənişsiz yenidən oynayır. Çempion 72 Almaz qazanır, sistem payı 8 Almazdır.

**Mağaza → Almaz** bölməsində Almaz paketləri var. Başlanğıc bonuslarından sonra Almaz Google Play alışından və turnir qələbəsindən gəlir. **Mağaza → Fiş → Almazla fiş al** bölməsində məbləği seçib təsdiqlədikdə hər Almaz üçün 50 fiş verilir. Fişdən Almaz almaq olmur. Adi masalar Fişlə işləyir.

Turnir növbəsi və canlı masalar eyni AppBackend prosesində saxlanır. Nəticələr, giriş haqları və mükafat PostgreSQL-də saxlanır. Proses dayanarsa, 5 dəqiqəlik müddəti bitmiş və qalibi təsdiqlənməmiş turnirlərin giriş haqları bərpa prosesi ilə qaytarılır.

### Buraxılış konfiqurasiyası

- Almaz üçün `040_pagon_diamonds.sql`, `041_pagon_economy.sql` və həm serverdə, həm Google Play-də `diamonds_55`, `diamonds_165`, `diamonds_560`, `diamonds_1900`, `diamonds_6800` birdəfəlik məhsulları lazımdır. Lokal inteqrasiya sınağı üçün Godot icra faylını `PATH`-ə əlavə edin. AppBackend-də `PAGON_GODOT_PROJECT` oyun qovluğuna, `TEST_DATABASE_URL` isə 127.0.0.1 üzərində adı `_test` ilə bitən ayrıca PostgreSQL bazasına işarə etdikdə `go test -race -count=1 ./internal/platform -run TestIntegrationPagonGodotTournament` işləyir.
- AppBackend üçün `037_pagon_social.sql` miqrasiyası, `config/apps.example.json` faylındakı `pagon` məhsulları və yalnız serverdə saxlanan `PAGON_GOOGLE_PLAY_CREDENTIALS` lazımdır. Mövcud tətbiq konfiqurasiyasına bu sahələri əlavə edin. Nümunə faylında tətbiq deaktivdir.
- Play Console-da `az.paqon.durak` üçün `paqon_vip` abunəliyini və dörd avtomatik yenilənən baza planını aktivləşdirin. `weekly` həftəlik, `monthly` aylıq, `quarterly` üç aylıq, `yearly` illikdir. Qiymətlər Google Play-dən gəlir.
- Birdəfəlik fiş məhsulları `chips_5000`, `chips_25000` və `chips_100000` kodları ilə yaradılır. Hər alış bir paket üçündür. Çoxsaylı alış miqdarını aktivləşdirməyin.
- Android ödəniş nəticəsini serverə ötürür. Yalnız server təsdiqindən sonra balans və ya VIP hüququ yenilənir. Server aktiv abunəlikləri mövcud fon prosesi ilə hər 6 saatda yoxlayır. Müştəri açılışda və tətbiqə qayıdanda Play alışlarını yenidən sorğulayır.
- Qapalı sınaqda alışın təkrar çatdırılmasını, avtomatik yenilənməni, ləğvdən sonra ödənilmiş müddəti, müddətin bitməsini, gözləyən ödənişi və iki cihazla dost dəvətini yoxlayın.
