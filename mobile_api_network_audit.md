# Paqon Durak · Mobil API və şəbəkə auditi

30 dekabr 2026 · Godot 4.7.2 · müştəri `e2ebc52` və mövcud lokal dəyişikliklər · AppBackend `1f951eb`

## 1. Ümumi trafik xülasəsi

**İlk düzəliş üçün profil sorğularını birləşdirmək və açıq masaların yenilənməsini seyrəltmək tövsiyə olunur.** Oyunda ən çox yer tutan məlumat vəziyyət yeniləmələridir. Ölçülən axınlarda P0 təsdiqlənmədi. Android reklamlarının faktiki sərfi açıq sualdır.

1 KB = 1 000 bayt. Lokal rəqəmlər iki istiqamətdə HTTP başlıqları, gövdə, WS açılışı və çərçivələri əhatə edir. TCP/IP, DNS, TLS və mobil operator uçotu daxil deyil. WS mesajları HTTP sayından ayrılıb. Alt ssenariləri toplamaq olmaz.

| Ssenari və mühit | Sorğu və ya mesaj sayı | Həcm | Əsas müşahidə |
|---|---:|---:|---|
| Soyuq proses → lobbi, lokal | 1 GET | 2,230 KB | `game/profile` 226 B çıxış, 2 004 B giriş. Üç ayrı açılışda eyni ölçü |
| Android açılışına aid iki açıq production URL, ayrıca yoxlama | 2 GET | 0,669 KB gövdə | `android/update` 27 B, `ui/config` 642 B. Hər ikisi 200 |
| Lobbi ↔ profil və mağaza iki dövr, ayarlar bir dəfə, lokal | 2 GET | 4,460 KB | Hər mağaza açılışında `profile`. Hazır profil və ayarlar əlavə çağırış yaratmadı |
| Mağazanı iki dəfə açma, lokal | 2 GET | 4,460 KB | 83 ms ara ilə eyni JSON iki dəfə gəldi |
| Ana lobbi, 120,01 s toxunmadan, lokal | 0 | 0 KB | Həmin müştərinin AppBackend bağlantısı üzrə |
| Açıq masalar, 16,99 s, lokal | 4 GET | 8,034 KB | `game/tables?autofill=1`, 9 masa, ilk iki gövdə eyni |
| Açıq masalar → fon 30,02 s → ön plan 12 s, lokal | 0 + 2 GET | 0 + 4,022 KB | Qayıdışdan 5,07 və 10,17 s sonra eyni siyahı |
| Fiziki Android, ekran sönülü 30 s | 3 IP paketi, sorğu sayı bilinmir | 0,168 KB | RX 40 B, TX 128 B. Endpoint görünmür |
| Tam oyun və revanşın ilk paylanması, 92,53 s, lokal | 1 GET + 2 WS açılışı, 58 çıxan və 109 gələn JSON | 61,870 KB | 5,829 KB çıxış, 56,041 KB giriş. 62 `snapshot` gövdəsi 50,691 KB |
| Həmin oyunda 0,92 s kəsinti və bərpa | 2 bloklanmış bağlantı + 1 uğurlu WS açılışı | 1,597 KB | Uğurlu açılış və ilk vəziyyət paketi. İlk ping/pong ilə 1,672 KB. Bloklanmış TCP xərci daxil deyil |
| Profilə 8 s gecikmə, lokal | 1 GET | 0,227 KB çıxış | Server 2,004 KB cavab hazırladı. Müştəri 7 s həddində gözləməni dayandırdı, gec cavabı tətbiq etmədi |

### Sübutun sərhədləri

- Godot-un `startup.tscn` səhnəsi və həqiqi lobbi metodları xarici sınaq sürücüsü ilə headless rejimdə işlədildi. Keçidlər proqramla çağırıldı. Fiziki toxunuşun düymədən keçib-keçmədiyi müəyyən edilmədi. Oyun üçün layihənin `online_connection.gd` və `online_match.gd` müştəriləri işlədildi. Oyun səhnəsinin bütün əlavə Android xidmətləri bu saya daxil deyil.
- Lokal Go HTTP/WS serveri, real PostgreSQL 18, layihənin miqrasiyaları və server botları istifadə edildi. Firebase əvəzinə layihənin lokal test autentifikasiyası işlədildi. Cavablar serverdə hesablandı. Qısa test tokeni, kiçik hesab və boş reytinqlər production ölçüsünü aşağı qiymətləndirə bilər. TCP vasitəçisi axınları bağlantı üzrə ayırdı, WS maskalarını açıb mesajları növə görə saydı. Paralel oyun trafikinin lobbi ölçüsünə qarışmaması üçün ayrı müştəri və bağlantılar istifadə edildi.
- Production ünvanı `https://appsbackend.up.railway.app/v1/apps/pagon/`. Godot ilə v16, schema 5 üçün açıq config, şərtli config və yeniləmə yoxlanıldı. HTTP/1.1 başlıqları ayrıca curl ilə yoxlanıldı. Bunlar daxil olmuş Android hesabının tam açılış xərci deyil.
- ANY-LX1, `az.paqon.durak` 0.0.0.7 (16), proses hər iki ölçüdə aktiv idi. Ekran kilidli, paket release idi. ADB ilə `dumpsys netstats --poll` və UID üzrə etiketsiz sayğacların fərqi götürüldü. Gecikmiş uçot mümkündür. Fiziki cihazda keçid, giriş, 3G/4G, Wi-Fi → mobil data, faktiki ön plana dönüş, batareya enerjisi və SDK-ların ayrı-ayrı baytları ölçülmədi. Lokal pause/resume Godot bildirişləri ilə verildi. Telefonun şəbəkə ayarları dəyişdirilmədi.

## 2. Ən çox trafik yaradan çağırışlar

### Oyun və bərpa

`game/ws/ready` üzərindən 24 kart, 3 iştirakçı, normal sürət, perevodnoy, 100 test fişi. 17 play, 4 take, 4 pass, 2 təsdiq və 31 tətbiq ping-i getdi. 60-cı reviziyada oyun məğlubiyyətlə bitdi. Revanşda yeni oyunun ilk vəziyyəti alındı. Bundan əlavə serverdən 4 WS nəzarət ping-i və müştəridən 4 pong gəldi/getdi. Bağlanma çərçivəsi ümumi baytlara daxildir.

- `../AppBackend/internal/pagon/snapshot.go:8–56`, `scripts/online_match.gd:96–134` hər dəfə əl, masa, oyunçu yerləri, icazəli gedişlər və vaxtları tam daşıyır. Orta 818 B, maksimum 1 013 B. Sessiyanın 81,9%-i bu JSON-lardır. Eyni oyun daxilində dəyişməyən mode, trump və entry təxminən 2,88 KB tutdu. Bərpa üçün tam məlumat saxlanmalıdır.
- `scripts/online_connection.gd:88–107, 209–233, 360–397` gözləyən gedişi təkrarlamır. Reviziya 3-də vasitəçi socket-i bağladı, 2 bağlantını rədd etdi. Təxminən 1,32 s sonra eyni oyun və reviziya bərpa olundu. Profil və siyahı təkrar çəkilmədi. Bərpada 436 B sorğu, 129 B cavab başlığı və 1 032 B ilkin WS məlumatı alındı. Bu sınaq səssiz paket itkisini əhatə etmir.
- `scripts/online_timing.gd:5–8` üzrə ping 3 s, pong həddi 4 s, gediş 2,5 s, start 5 s. `online_connection.gd:17–19, 382–397` üzrə təkrarlar 100/350/750/1 500 ms, bərpa həddi 2,2 s, ilkin bağlantı 7 s. Serverdə `internal/pagon/transport.go:76–88,120–141` ayrıca 20 s nəzarət ping-i var. İki mexanizm fərqli funksiyalar daşıyır. 31 JSON cütünün gövdəsi cəmi 2 129 B-dir.
- `scripts/table.gd:2099–2103` və `online_connection.gd:165–168,209–213` ön plana dönüşdə aktiv oyun üçün yenidən qoşulmanı planlaşdırır. Sağlam socket üzərində bunun əlavə xərci ayrıca ölçülməyib.

### Profil, siyahılar və sıxılma

- `scripts/lobby_shell.gd:1465–1504` → `scripts/table.gd:259` → `scripts/online_connection.gd:58–83,338–350`. Yeni start əvvəlkini ləğv edir. 650 ms cavab gecikməsində də 65 ms fərqlə iki GET serverə çatdı. Hər birinə server 2 004 B hazırladı. İlk cavabın hamısının telefona çatdığını demək olmaz. Ayrı 8 s sınağında `ECONOMY_UNAVAILABLE` yarandı, yüklənmə bitdi, avtomatik təkrar olmadı.
- `../AppBackend/internal/platform/pagon_profile.go:23–106,161–176`. 1 836 B gövdənin 1 326 B hissəsi shop dəyəridir. Adi mağaza keçidlərində yalnız server_time dəyişdi. Həftəlik və ümumi reytinq 10 sətrlə məhduddur. `pagon_friends.go:35–49` dostları tam qaytarır. `internal/pagon/public_tables.go:31–62` uyğun masaları toplayıb sıralayır. Böyük siyahı ölçülməyib.
- `scripts/lobby_shell.gd:240–263,438–441` siyahı görünəndə hər cavabdan sonra 5 s gözləyir. 0,5 s taymer fokus və yüklənmə yoxlamasıdır. Ölçülən 5,1 s interval davam etsə, saatda təxminən 706 GET və 1,42 MB alınar. 15 s interval təxminən 0,94 MB/saat qənaət potensialı verir. Bu ekstrapolyasiya yalnız açıq masalar üçündür.
- Lokal GET-lərdə `Accept-Encoding: gzip, deflate` var, cavablar `no-store`, ETag və Content-Encoding yoxdur. Ölçülmüş JSON-ların oflayn gzip sınağı profili 1 836 → 628 B, masaları 1 605 → 516 B etdi. Bu nəticə production gzip və ya Brotli davranışını təsdiqləmir.

## 3. Prioritet düzəliş planı

| Prioritet | Dəyişiklik və fayl | Qənaət və qəbul meyarı |
|---|---|---|
| P0 | Təsdiqlənmiş fırtına yoxdur. Android-də ilk növbədə `trial_client.gd:45–94` və `RewardedAdPlugin.java:87–106,172–186` üzrə real yükləmələri saymaq | Dəyişməyən böyük media və ya fonda davamlı yükləmə təsdiqlənərsə P0. Hazırda həcm naməlumdur |
| P1.1 | `lobby_shell.gd::_request_data`, `refresh_balance`, `_refresh_reward` və `table.gd:259` üçün eyni hesab və eyni GET üzrə gedən sorğunu paylaşmaq. Yalnız dəyişməyən görünüş məlumatına qısa keş vermək | İki sürətli çağırışda 1 GET, lokal nümunədə 2,23 KB qənaət. Hesab dəyişikliyi, bonus, alış, mükafat və oyun nəticəsində köhnə balans göstərilməsin |
| P1.2 | `lobby_shell.gd::_sync_polling` və `_refresh_open_tables` üçün dəyişiklik olmayanda 5 → 10 → 15 s, hərəkət və qayıdışda bir yeniləmə. `pagon_http.go:184–202` cavabında balansa və hesab kontekstinə uyğun validator | Sabit 15 s rejimində təxminən 66% az sorğu. 304 yalnız eyni şəxsi cavab üçün. Fon, başqa səhifə və oyun zamanı 0 siyahı GET-i |
| P1.3 | `pagon_profile.go::pagonProfile` içində kataloqu versiyalamaq, `lobby_shell.gd:425–452` üçün balans və mükafat yeniləməsini yüngülləşdirmək. Yeni müqaviləni köhnə versiyalarla uyğun saxlamaq | Kataloq dəyişməzsə hər sonrakı profildə təxminən 1,33 KB. Alternativ olaraq uyğun JSON cavablarında gzip sınağı. Qənaətlər toplanmır |
| P1.4 | `scripts/remote_ui/trial_client.gd::_load` və `campaign_client.gd::select` üçün eyni UID və digest üzrə təsdiqlənmiş teksturanı təkrar istifadə etmək. İcazə və müddəti yenidən yoxlamaq | Təkrar endirmə başına faylın ölçüsü qədər. Hesab dəyişəndə şəxsi keş silinsin. Açıq production config-də asset yox idi |
| P1.5 | `scripts/rewarded_ads.gd::_sync_preload`, `RewardedAdPlugin.java::setPreloadEnabled` üçün yükləməni dayandırmaqla hazır reklamı silməyi ayırmaq. Məxfilik, vaxt və hesab dəyişəndə etibarsızlaşdırmaq | Qısa menyu keçidindən sonra uyğun hazır reklam üçün ikinci load olmasın. Bayt qənaəti SDK ölçməsindən asılıdır |
| P1.6 | `member_service.gd:83–90,189–200` üzrə token, hesab, zona və versiya dəyişməyibsə qeydiyyatı hər resume-da sıfırlamamaq. Uğursuzluqda sabit 30 s əvəzinə artan fasilə və təsadüfi yayınma | Dəyişməyən qeydiyyatda hər dönüşə 1 mümkün POST azalar. Server qeydiyyatının müddəti və bildiriş icazəsi nəzərə alınsın |
| P1.7 | `pagon_friends.go::pagonFriends`, `public_tables.go::TablesFor`, `member_service.gd::request` üçün ölçü artdıqda sabit sıralama, cursor və limit. Axtarışda bütün siyahını qaytarmamaq | Qənaət ötürülməyən sətrlərin ölçüsüdür. 100+ qeyd, dəyişən otaqlar və itən dəvətlərlə yoxlamaq |
| P2 | `snapshot.go::baseSnapshot` və `online_match.gd::apply_snapshot` üçün əvvəlcə sabit sahələri sessiya səviyyəsinə çıxarmağı sınaqdan keçirmək. Reviziya boşluğunda tam sinxronizasiya saxlamaq | Nümunədə 2,88 KB-dan az xalis qazanc. Əl məxfiliyi, deadline, oyun ID-si və revanş qorunsun |
| P2 | `online_connection.gd::_poll_health` və `resume_clock` üçün sağlam bağlantıda vəziyyət sorğusunu, yaxın trafikin ping-i əvəz etməsini ölçmək | 31 cütü yarıya endirmək təxminən 1 KB gövdə qazandırar. Zəif şəbəkədə gediş bərpası pisləşərsə qəbul etməmək |

## 4. Digər çağırışlar və konkret yoxlamalar

Bütün aşağıdakı müştəri yolları layihə kökünə, Java adları `android/src/az/paqon/durak/` altına aiddir. Buradakı SDK çağırışları paket sayı kimi hesablanmır.

- **Config və yeniləmə.** `scripts/startup.gd:70–86` 3 s, 1 024 B. `scripts/remote_ui/remote_ui_client.gd:7–24`, `remote_ui_manager.gd:53–68,86–122` 5 s, disk keşi, If-None-Match və 30–900 s artan xəta fasiləsi. Production config 200 → 304, 642 → 0 B, ETag eyni, `private, no-cache, no-transform`. HTTP/1.1 cavab başlıqları ayrıca 429 və 364 B idi. Yeniləmə siyasəti `no-store`. Config-in bayt əsasında yoxlanmasını qorumaq.
- **Media.** `scripts/remote_ui/assets/asset_manager.gd:31–47`, `asset_cache.gd:4–33`, `asset_validator.gd:3–27`, `asset_downloader.gd:6–19` və `catalog_images.gd:21–40` diskdə digest, 16 MiB keş limiti, ardıcıl sorğu, 12 s, PNG/WebP, fayla 2 MiB və 2 048 px həddi tətbiq edir. Trial isə 60 s taymer, 45 s minimum ara və hər aktiv manifest üçün birbaşa fayl GET-ləri istifadə edir. İki fayl üçün nəzəri hədd 4 MiB/dövr. Bu, müşahidə edilmiş sərf deyil. Kampaniya seçimi GET, lazım gələrsə şəkil GET, sonra POST və ayrıca aktivlik yoxlamasıdır. `campaign_controller.gd:33–71,120–130` üzrə 0,5 s taymer lokal yoxlamadır.
- **Avatar.** `scripts/player_portrait.gd:59–99,143–163` Google şəklini reset zamanı 8 s və 1 MiB həddi ilə çəkir. Digest cavabdan sonra hesablanır. WS üçün 48×48 JPEG base64 hazırlanır. `online_connection.gd:354–359` thumbnail-i açılış başlığına əlavə edə bilər. P2 olaraq mənbə dəstəkləyirsə kiçik variant və UID üzrə şərtli keş tətbiq etmək. Canlı foto və bannerin ölçü nisbəti yoxlanılmadı.
- **Analitika.** `scripts/remote_ui/analytics.gd:16–24,90–134` 20 s yoxlama, maksimum 32 hadisə, 8 s timeout, 3 cəhd. Boş növbə POST yaratmır. `ui/metrics`, `ui/trial` və `ui/campaign` ortaq token siqnalına qoşulur. Android ölçməsində timer və token səbəbini ayrıca saymaq.
- **Reklam və Play.** `scripts/lobby_shell.gd:198–226,1280–1291`, `scripts/rewarded_ads.gd:8,113–125` mükafatdan sonra profil üçün 1/2/4/8/15/30 s cədvəli saxlayır. P1.3 bu yolu da əhatə edir. Rewarded hazır reklamın ömrü 55 dəqiqədir, amma uyğunluq sönəndə keş silinə bilər. Ayrıca interstitial çağırışı tapılmadı. `billing/PlayShop.java:38–86` hazır bağlantıda hər load üçün iki məhsul və iki alış sorğusu çağırır. P2 olaraq kataloq sorğularını birləşdirmək, tamamlanmamış alışların bərpasını saxlamaq.
- **Digər REST və Firebase.** `scripts/online_connection.gd:338–350` GET profile/tables və billing/identity, POST bonus/community/portrait və billing/google/verify üçün vahid keçiddir. `scripts/member_service.gd:92–100,149–163,189–215` paralel community əməlini bloklayır. 500 ms cihaz yoxlaması hər dəfə POST deyil. `scripts/guest_identity.gd:26,97–106` DELETE account üçün 20 s verir. `identity/GuestIdentityPlugin.java:209–215,356–390` Firebase Auth, token və Firestore ad rezervasiyasını, `identity/PaqonMessagingService.java:48` FCM tokenini idarə edir. Ödəniş, hesab silmə, real dəvət və reklam göstərmə icra edilmədi.

### Təkrar ölçmə və təmizlik

Növbəti qəbul sınağında kilidi açıq sınaq telefonu ilə eyni axınları təkrarlamaq, UID sayğaclarını server vaxtları ilə tutuşdurmaq, ayrıca soyuq və isti keş, sürətli real toxunuş, aktiv oyunda ekranın sönməsi, 3G gecikməsi və Wi-Fi → LTE keçidini ölçmək lazımdır. İstifadəçinin kartını, tokenini və alış məlumatını jurnala yazmadan status, ölçü, müddət və səbəb kifayətdir. Android enerji ölçümü olmadan batareya faizi proqnozlaşdırılmır.

Lokal server sınağı PASS ilə bitdi. PostgreSQL-də qalan müvəqqəti test sxemlərinin sayı 0 oldu. Server, vasitəçi və ayrıca baza dayandırıldı. Production-da test hesabı və otaq yaradılmadı. Tətbiq və backend kodu dəyişdirilmədi.

## 5. P1 düzəlişlərindən sonra təkrar ölçmə — 30 dekabr 2026

A variantı lokal iş nüsxələrində tətbiq edildi. Yuxarıdakı bölmələr dəyişiklikdən əvvəlki auditi göstərir. Təkrar sınaqda müştəri `fb87eb7`, AppBackend `bf57877` və hər iki iş nüsxəsindəki lokal dəyişikliklər istifadə edildi. İlkin auditdən sonra başqa dəyişikliklər də var. Production-a deploy edilmədi.

### Əvvəl və sonra

Godot 4.7.2 headless, lokal AppBackend HTTP/WS, ayrıca PostgreSQL 18 və əvvəlki auditdəki kimi lokal test autentifikasiyası istifadə edildi. Rəqəmlər TCP vasitəçisində sayılan iki istiqamətli tətbiq baytlarıdır. 1 KB = 1 000 B. Ssenarilər üçün sintetik cavab verilmədi. Oyun və lobbi ayrı bağlantılarla ölçüldü.

| Ssenari | Əvvəl | Sonra | Müşahidə |
|---|---:|---:|---|
| Soyuq açılış → lobbi | 1 GET · 2,230 KB | 1 GET · 0,959 KB | 57,0% az. Profil gövdəsi 1 836 → 556 B, 69,7% az |
| Profil və mağaza iki dövr, ayarlar | 2 GET · 4,460 KB | 2 GET · 2,759 KB | 38,1% az. Idle-dan sonra 1 profil və 1 kataloq. İkinci dövr 0 GET |
| Mağazada təkrar toxunuş, isti keş | 2 GET · 4,460 KB | 0 GET · 0 KB | 80 ms ara ilə iki proqram çağırışı |
| Açıq masalar, 17 s | 4 GET · 8,034 KB | 3 GET · 4,863 KB | 39,5% az. 200 → 304 → 200. İkinci yeniləmədə siyahı dəyişdi |
| Ana lobbi, 120 s | 0 · 0 KB | 0 · 0 KB | Android SDK-ları daxil deyil |
| Fon, 30 s | 0 · 0 KB | 0 · 0 KB | Godot pause/resume bildirişləri |
| Qayıdışdan sonrakı 12 s | 2 GET · 4,022 KB | 2 GET · 4,394 KB | 9,2% artım. Hər iki siyahı dəyişdi, validator başlıqları da ötürüldü |
| Tam oyun, qısa kəsinti, revanşın ilk əli | 1 GET + 2 WS açılışı, 167 JSON · 61,870 KB | 1 GET + 2 WS açılışı, 108 JSON · 38,566 KB | Müddət və oyunçu sayı fərqlidir. Fərq P1 qənaəti kimi hesablanmır |

Əvvəlki oyunda 3 nəfər, 92,53 s və 62 snapshot vardı. Təkrar sınaqda serverin təklif etdiyi 24 kartlıq iki nəfərlik masada 55,42 s, 38 çıxan və 70 gələn JSON, o cümlədən 40 snapshot (29 792 B) qeydə alındı. Reviziya 3-də bağlantı təxminən 0,93 s kəsildi, iki uğursuz bağlantıdan sonra eyni reviziya bərpa olundu. Oyun reviziya 38-də bitdi və revanş reviziya 1-də başladı. WS protokolu və tam snapshot-lar saxlanıldı.

### Dəyişikliklər və qəbul yoxlamaları

- **P1.1, P1.3.** `scripts/lobby_connection.gd`, `lobby_shell.gd`, `table.gd`, `online_connection.gd` və `member_style.gd` eyni sorğunu paylaşır, 350 ms təkrar açılış qoruması və 30 s hesab üzrə yaddaş keşi tətbiq edir. Alış, bonus, profilin saxlanması, yeni balans və hesab dəyişikliyində köhnə nəticədən istifadə məhdudlaşdırılıb. `internal/platform/server.go`, `pagon_profile.go` və `pagon_cache.go` köhnə profil cavabını saxlayır. Yeni GET profile?compact=1 aktiv kosmetikaların resurslarını qoruyur. GET catalog mağazada çağırılır. Keş təmizləndikdən sonra üst-üstə düşən iki istək 1 profil və 1 kataloq yaratdı. Məcburi yeniləmədə kataloq 304 qaytardı, 16 məhsul saxlanıldı.
- **P1.2.** `pagon_http.go` və `pagon_cache.go` hesab və cavab məzmununa bağlı ETag qaytarır. Dəyişməyən masalar üçün 304 mübadiləsi 555 B, gövdə 0 B oldu. Ayrı sürətləndirilmiş sınaqda ardıcıl iki 304 ilə taymer 5 → 10 → 15 s oldu. Əl ilə yeniləmədən və 304 cavabından sonra 5 s qaldı. Ekrandan çıxanda taymer dayandı. Real vaxt sınağında fondan sonra ilk GET 5,07 s-də getdi.
- **P1.4.** `scripts/remote_ui/trial_client.gd` özəl hesab qovluğunda SHA-256 ilə yoxlanan PNG/WebP fayllarını mövcud atomik disk keşinə yazır. Konfiqurasiya icazəsi hər dəfə yoxlanır. `campaign_client.gd` son təsdiqlənmiş şəkli hesab və digest üzrə yaddaşda saxlayır. Trial təkrar açılış testi ayrıca klient obyekti ilə aparıldı.
- **P1.5.** `android/src/az/paqon/durak/ads/RewardedAdPlugin.java` hazır reklamı qısa ekran keçidində saxlayır. Mövcud loading, busy, razılıq və lobbi uyğunluğu yoxlamaları qorunur. Avtomatik uğursuzluqdan sonra ən çox üç təkrar 5/15/60 s fasilə ilə edilir. Oyun və fon rejimində uyğunluq söndükdə planlanan preload ləğv edilir.
- **P1.6, P1.7.** `scripts/member_service.gd` cihaz məlumatı dəyişmədikdə resume zamanı qeydiyyatı təkrarlamır. Xətada 30 s-dən 15 dəqiqəyədək artan fasiləyə 0–5 s əlavə olunur. `pagon_friends.go`, `pagon_shop.go`, `pagon_http.go`, lobbi və `TableWaiting.gd` üçün 50 sətrlik cursor səhifələməsi əlavə edildi. Köhnə klientin tam siyahısı saxlanıldı. PostgreSQL-də 103 dost 50 + 50 + 3 şəklində təkrarsız gəldi. 100+ canlı masa sınağı aparılmadı.

### Testlər və məhdudiyyətlər

- AppBackend-də `go vet ./...` və `go test -race ./internal/platform -run TestIntegrationPagon` keçdi. `pagon_cache_test.go` köhnə və yeni müqavilələri, hesablararası validator ayrılığını, 304 və səhifələməni yoxlayır.
- Godot-da `tests/online.tscn`, `tests/remote_ui.tscn` (171 yoxlama) və `tests/terrace.tscn` uğurlu oldu. Sorğu birləşməsi, müddətin bitməsi və disk keşinə ayrıca reqressiya testləri əlavə edildi. Hər iki repoda `git diff --check` keçdi.
- Android-də `:compileStandardReleaseJavaWithJavac -Pexport_package_name=az.paqon.durak --offline` keçdi. ADB cihaz siyahısı boş idi. Fiziki toxunuş, reklam SDK trafikinin baytları və real retry vaxtları, Wi-Fi ↔ mobil data, real FCM qeydiyyatı, batareya sərfi və production versiyası təsdiqlənməyib.
- Müvəqqəti server və vasitəçi dayandırıldı. PostgreSQL-də 0 test sxemi qaldığı yoxlandı, ayrıca baza dayandırıldı. Production hesabı və otağı yaradılmadı.
