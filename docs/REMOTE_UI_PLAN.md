# Paqon Durak — serverdən idarə olunan UI və buraxılış qaydaları

**Status** — 0–9-cu mərhələlərin kodu GitHub-dadır. 10-cu mərhələnin daimi buraxılış və bərpa qaydaları bu sənəddədir. AppBackend 4a05e01 production-a çıxarılıb. İlk yoxlamada ümumi lobby deaktiv, reviziya 0 idi. Android yeniləməsi ayrıca buraxılır. Aşağıdakı ilkin plan və köhnə sınaq qeydləri tarixi məlumatdır.

## Məqsəd və arxitektura

Seçilmiş hibrid arxitektura mövcud Godot 4 klienti, Go AppBackend və PostgreSQL üzərində hibrid Server-Driven UI sistemidir. Firebase Remote Config ayrıca xidmət tələb edir. Bütün ekranları serverdən qurmaq isə oyunun naviqasiyası və vəziyyət idarəetməsini mürəkkəbləşdirir.

İlk dəstək üçün yeni AAB lazımdır. Sonra həmin versiyanın tanıdığı komponentlərin sırasını, görünüşünü, şəkillərini və kampaniyalarını serverdən dəyişmək mümkün olacaq. Yeni komponent, native funksiya və klientdə olmayan oyun davranışı üçün ayrıca buraxılış lazım ola bilər.

- Admin paneldə yaradılan qaralama yoxlanılır və versiyalanır. AppBackend uyğun aktiv konfiqurasiyanı seçir. Şəkillər ayrıca təsdiqlənmiş mənbədən yüklənir.
- Godot konfiqurasiyanı və resursları yoxlayır, keşə yazır və hazır komponentlərə tətbiq edir. Serverdən skript, səhnə, sərbəst metod adı və icra edilən kod qəbul edilmir.
- Oyun qaydaları, ödəniş, balans, VIP, mükafat və sahiblik yoxlamaları backend-də qalır. Düyməni gizlətmək əməliyyat icazəsini dəyişmir.
- İlk mərhələdə əlavə mikroservis və yeni asılılıq nəzərdə tutulmur. İlkin panel Go embed, HTML, CSS və JavaScript ilə AppBackend daxilindədir.

## Mövcud kod və təsir sahəsi

| Sahə | Mövcud fayllar və nəzərə alınacaq davranış |
|---|---|
| Açılış | `scripts/startup.gd` Android minimum versiyasını keşləyir. UI sorğusu bu yoxlamadan müstəqil işləməlidir. |
| Lobby | `scripts/lobby_shell.gd` daxilində `_render` → `_build_profile` → `Home.build` axını. `scenes/ui/components/CasualHome.gd` fonu və keçidləri sabit qurur. `LobbySections.gd` mövcud bölmələri təmin edir. |
| Naviqasiya | `_quick_match` aktiv otağa qayıdışı da idarə edir. `_show_page` tarixçəni saxlayır. Bu davranışlar klientdə qalır. |
| Mövzular | `scripts/lobby_theme.gd`, `scripts/table_theme.gd` və [UI qaydaları](UI_UX_SYSTEM.md). Cari Emerald istifadəsi ilə sənəd arasındakı fərqləri ilkin mərhələdə qeydə almaq, dizaynı səssizcə dəyişməmək. |
| Şəkillər | `scripts/player_portrait.gd` runtime şəkil emalı üçün nümunədir. `scripts/member_style.gd` lokal dizaynları və profil seçimini saxlayır. |
| Mağaza və masa | `scripts/member_service.gd`, `scripts/deck.gd`, `scripts/table.gd`, `scenes/ui/components/ShopTile.gd` eyni dizayn seçimini və sahiblik qaydalarını qorumalıdır. |
| AppBackend | `internal/platform/server.go`, `pagon_update.go`, `pagon_shop.go`, `pagon_promos.go` və `migrations/`. API-də tətbiq açarı `pagon` olaraq qalır. |

## Mərhələlər

Qutular funksiyanın təhvilini göstərir. Test nəticələrini və açıq yoxlamaları ayrıca qeyd etmək lazımdır. Aşağıdakı yeni fayl, cədvəl və API adları təklifdir.

### 0 · Hazırlıq və müqavilə — P0 · 1 gün

- [x] Ekranları, resursları, çağırışları və serverə veriləcək parametrləri inventarlaşdırmaq. Mövcud lokal dəyişiklikləri qorumaq.
- [x] Schema v1, dəstəklənən komponent və əməl siyahısı, versiya uyğunluğu, ölçü limitləri və standart konfiqurasiyanı müəyyənləşdirmək.
- [x] Cari UI ilə eyni nəticə verən standart konfiqurasiyanı hazırlamaq. İlk düzəlişdən əvvəl uyğun görüntüləri və ilkin test nəticələrini saxlamaq.

### 1 · AppBackend konfiqurasiyası — P0 · 1–2 gün

- [x] `GET /v1/apps/pagon/ui/config` üçün schema, platforma və klient versiyasına uyğun cavab hazırlamaq. ETag və 304 dəstəkləmək.
- [x] PostgreSQL-də `pagon_ui_configs`, `pagon_ui_revisions`, `pagon_ui_publications`, `pagon_ui_audit_logs` strukturunu qiymətləndirmək. Miqrasiya nömrəsini implementasiya vaxtı seçmək.
- [x] Qaralama, validasiya, atomik yayım, audit, təcili deaktivasiya və əvvəlki məzmuna yeni reviziya ilə qayıdışı təmin etmək. Yazma əməliyyatlarını yalnız səlahiyyətli idarəçilərə açmaq.

- [x] İlkin tək sahiblik admin paneli, təsdiqlənmiş Google hesabı, sessiya, sorğu limitləri, qaralama, yayım, deaktivasiya və geri qaytarma.

#### Tətbiq edilmiş v1 müqaviləsi

AppBackend `docs/pagon-ui.md` sənədində API, giriş və istismar detalları var. `050_pagon_ui.sql` dörd cədvəl yaradır. Panel `/admin/pagon/` yolundadır. Cari versiyada yalnız bir Google hesabı dəstəklənir. İkinci istifadəçi və rol yaratmaq planlaşdırılmır.

- `GET /v1/apps/pagon/ui/config?schema_version=1&platform=android&version_code=13` üçün 13 nümunədir. Faktiki Android versionCode göndərilməlidir. `scripts/startup.gd` minimum versiya və `user://android_update.cfg` keşini ayrıca idarə edir.
- `scripts/lobby_shell.gd` → `_render` → `_build_profile` → `CasualHome.build`. `bonus` → `economy` (HOME_BONUS, bonus.svg), `shop` → `design` (HOME_SHOP, CROWN), `ranking` → `ranking` (GAME_RATING, RANK), `rules` → `rules` (SHELL_RULES, BOOK). Hər biri yalnız bir dəfə. `_show_page` və `_quick_match` lokal qalır.
- `default` mövcud Emerald görünüşünü saxlayır. Pearl/Indigo dizayn sənədindən fərq təsdiqlənib. `courtyard` → `assets/lobby/courtyard.png`, `brand-mark.png` və `paqon-type.svg` lokal qalır. Masa, profil, sahiblik, tekstlər, oyun və iqtisadiyyat uzaq konfiqurasiyaya daxil deyil.
- Dəyişən sahələr keçid sırası, banner açarı, minimum versiya kodu (1–2100000000) və keş müddətidir (60–86400 saniyə). Yazma limiti 4096 baytdır. Sərbəst URL, mətn, metod, skript və resurs qəbul edilmir.
- Yayım yoxdursa, deaktiv edilibsə və ya klient uyğun deyilsə standart məzmun qaytarılır. ETag seçilmiş cavaba aiddir. Eyni sorğuda If-None-Match uyğun gəlirsə 304. Godot bağlantısı və keş Mərhələ 2-dədir.

İlkin standart cavab

```json
{
  "schema_version": 1,
  "revision": 0,
  "enabled": false,
  "cache_ttl": 900,
  "theme": "default",
  "features": { "campaign_banner": false },
  "lobby": {
    "background": "courtyard",
    "shortcuts": ["bonus", "shop", "ranking", "rules"]
  }
}
```

### 2 · Godot konfiqurasiya və keş — P0 · 1–2 gün

- [x] Son etibarlı lokal konfiqurasiya ilə dərhal açılmaq. Keş yoxdursa daxili standartdan istifadə etmək. Yenilənməni arxa planda aparmaq.
- [x] Uyğunsuz schema, natamam cavab, timeout və zədələnmiş keş hallarını idarə etmək. Yeni paket tam hazır olana qədər əvvəlkini qorumaq.
- [x] Aktiv matç, təsdiq və otaq axınını kəsməmək. Dəyişikliyi təhlükəsiz lobby keçidində tətbiq etmək. Deaktivasiya və rollback növbəti uğurlu yenilənmədə qüvvəyə minir.

#### Godot bağlantısı

- `scripts/table.gd` Android-də `PaqonUpdate.installedCode()` ilə `scripts/remote_ui/remote_ui_manager.gd` modulunu başladır. Plugin yoxdursa daxili standart qalır. Açılış Android yeniləmə sorğusundan asılı deyil.
- `remote_ui_cache.gd` platforma, schema və versionCode üzrə ayrılmış faylı və ehtiyat nüsxəsini yoxlayır. HTTP cavabının SHA-256 dəyəri keş bütövlüyü və ETag üçün istifadə olunur. Yeni fayl müvəqqəti yerdə yoxlandıqdan sonra əvvəlkini əvəz edir.
- `remote_ui_client.gd` açılışda arxa planda sorğu göndərir. Limit 4096 bayt, timeout 5 saniyədir. 304 nəticəsində keş saxlanır. Uğurda növbəti sorğu cache_ttl, xətada 30–900 saniyəlik artan fasilə ilə planlaşdırılır.
- `remote_ui_validator.gd` dəstəklənən v2 sahələrini yoxlayır. Menecer köhnə reviziyaları rədd edir. `remote_ui_defaults.gd` mövcud lokal ardıcıllığı saxlayır. `scripts/lobby_shell.gd` daxilində `remote_config` yalnız təhlükəsiz ana səhifə keçidində yenilənir. Mərhələ 3-də lobby bu konfiqurasiyaya bağlanıb.

### 3 · Dinamik lobby — P0 · 2–3 gün

- [x] İlk pilotda dörd qısa keçidin sırasını və kampaniya görünüşünü idarə etmək. Sonra hero, banner, qısa keçidlər, əsas oyun və əlavə əməl bölmələrini dəstəkləmək.
- [x] Komponent identifikatorlarını mövcud Godot komponentlərinə, lokal mətn açarlarına və icazəli əməliyyatlara bağlamaq. Naməlum, təkrarlanan və çatışmayan elementlər üçün ehtiyat davranışı müəyyənləşdirmək.
- [x] Oyna və otağa qayıdış əməlini həmişə əlçatan saxlamaq. Turnir qeydiyyatı, bildirişlər, balans, fokus və geri dönüş tarixçəsini qorumaq.

#### Tətbiq edilmiş v2 müqaviləsi

- Godot `schema_version=2` soruşur. v1 klientlərinə əvvəlki cavab verilir. v1 reviziyası paneldə və v2 cavabında standart bölmələr və lokal turnir mətni ilə genişləndirilir. Yeni DB miqrasiyası tələb olunmur.
- `layout.sections` sahəsi `hero`, `banner`, `shortcuts`, `play`, `actions` identifikatorlarının hər birini bir dəfə saxlayır. Dörd qısa keçidin sırası `lobby.shortcuts` ilə verilir. Məcburi oyun düyməsini silmək mümkün deyil.
- `layout.target` yalnız `tournament`, `shop`, `bonus`, `ranking`, `rules` qəbul edir. `layout.copy` daxilində az/en/ru/tr üzrə başlıq 1–24, mətn 1–36 simvoldur. Banner `features.campaign_banner` ilə aktivləşir. Aktiv otaqda standart düzülüş və otağa qayıdış qorunur.
- `scenes/ui/remote/` içində reyestr, düzülüş və banner hazırdır. Geri qayıdanda fokus eyni keçidə, o yoxdursa əsas oyun düyməsinə verilir.

### 4 · Uzaq resurslar — P0 · 2–3 gün

- [x] PNG və WebP üçün identifikator, növ, versiya, nisbi yol, bayt sayı, ölçülər və SHA-256 olan manifest hazırlamaq.
- [x] Təsdiqli HTTPS mənbələrindən yükləmək. Fayl və piksel limitlərini, formatı və bütövlüyü yoxlamaq. Natamam paketi aktivləşdirməmək.
- [x] Dəyişməyən faylları təkrar yükləməmək. Disk limiti və təmizləmə zamanı aktiv və ehtiyat paketləri qorumaq.

#### Tətbiq edilmiş v3 müqaviləsi

- `schema_version=3` üçün `assets` xəritəsi `background` və `banner` fayllarını daşıyır. Hər ikisi istəyə bağlıdır. Əvvəlki klientlərə v1/v2 cavabı saxlanır. Banner şəkli mətnin yanındakı nişandır.
- `dailyplate-media/pagon/ui/<sha256>` yalnız AppBackend vasitəsilə istifadə olunur. `051_pagon_ui_assets.sql` iki mövcud resursun metadatasını kitabxanaya əlavə edir. Şəkillər ayrıca seçim və yayımdan sonra aktivləşir.
- Hər fayl maksimum 2 MiB, hər tərəfi 2048 piksel və cəmi 3 145 728 piksel ola bilər. Godot yalnız müəyyən edilmiş mənbədəki `assets/<sha256>` yoluna sorğu göndərir. Keş limiti 16 MiB-dir. Aktiv, son, ehtiyat və hazırlanmaqda olan paketlərin faylları təmizlənmir.
- Əsas komponentlər `scripts/remote_ui/assets/`, `CasualHome.gd` və `CampaignBanner.gd` daxilindədir. Şəkillər yoxlanıb keşə yazılmadan konfiqurasiya dəyişmir.

### 5 · Dinamik mövzular — P1 · 2–3 gün

- [x] Mövcud tokenlər əsasında standart, Novruz, Yeni il, yay və turnir mövzularını dəstəkləmək. Fon, dekorasiya, ikon, şrift və düymə stillərini təsdiqlənmiş seçimlərlə məhdudlaşdırmaq.
- [x] Lobby və masa mövzularının sərhədlərini qorumaq. Prioritet sırası istifadəçinin qüvvədə olan seçimi → mövsümi standart → daxili standartdır.

- `schema_version=4` ilə `theme` üçün yalnız `default`, `novruz`, `winter`, `summer`, `tournament` qəbul edilir. v1–v3 üçün standart mövzu qalır. Yeni DB miqrasiyası lazım deyil.
- Paneldəki şəkillər 360×800 ölçülü oyun önizləmələridir. Kitabxanadan seçilən fon mövzunun lobby şəklini əvəz edir. Masa Bakı mənzərəsini saxlayır, mövzu örtüyü və dekoru dəyişir. Şəxsi masa seçildikdə hər ikisi söndürülür.
- Mövzu yeni konfiqurasiya hazır olduqdan sonra əsas səhifəyə təhlükəsiz qayıdışda dəyişir. Animasiya azaldılmış hərəkət seçiminə tabedir. Yoxlama üçün `tests/seasonal.tscn` və `tests/remote_ui.tscn` işlədilir.

### 6 · Admin panel — P1 · 4–6 gün

- [x] İlkin paneli genişləndirmək. Tək sahib hesabını saxlamaq, redaktə ilə yayım addımlarını ayrı saxlamaq.
- [x] Lobby sıralama redaktoru, komponent görünüşü, mövzular, resurs kitabxanası, naviqasiya və AZ/EN/RU/TR mətn idarəetməsi hazırlamaq.
- [x] Telefon və planşet önizləməsi, test auditoriyası, yayım tarixçəsi və audit görüntüsü əlavə etmək. Mövcud rollback əməliyyatını tarixçəyə bağlamaq. Sonrakı mərhələlərdə kampaniya və eksperiment idarəsini qoşmaq.

- Panelin yeddi bölməsi var. Lobby, Banner, Mövzular, Şəkillər, Yayım, Test və Tarixçə. Telefon (360×800) və planşet (600×800) önizləməsi qaralamanı brauzerdə təxmini göstərir. Oyun daxilində görünüşü test auditoriyası ilə yoxlamaq olar.
- Schema 5-də `hidden` yalnız `hero`, `shortcuts` və `actions` qəbul edir. Banner ayrıca idarə olunur. Tez oyun və otağa qayıdış gizlədilə bilmir. v1–v4 müqavilələri saxlanılır.
- Test üçün 1–50 oyunçu kodu seçilir. Miqrasiya 052 test auditoriyasını və saxlanmış qaralamanın ayrıca nüsxəsini yaradır. Testə təkrar göndərmək həmin nüsxəni yeniləyir. Ümumi yayım, deaktivasiya və bərpa testi dayandırır. Test şəkilləri və ayarları yalnız yoxlanmış hesaba verilir və cihazda diskə yazılmır.
- Tarixçə iki versiyanı və ya versiya ilə saxlanmış qaralamanı müqayisə edir. Bərpa yeni versiya yaradır. Kampaniya vaxtları və eksperimentlər 7 və 8-ci mərhələlərdədir.

### 7 · Kampaniyalar və elanlar — P1 · 2–3 gün

- [x] Başlama və bitmə vaxtı, saat qurşağı, auditoriya, prioritet, göstərilmə tezliyi və icazəli keçid təyin etmək. Müddəti bitən kampaniyanı offline halda da gizlətmək.
- [x] Novruz banneri → turnir səhifəsi ssenarisini, gündəlik elanları və geri qayıdan oyunçu təkliflərini dəstəkləmək. Push bildirişləri ilə təkrarı önləmək.

- Kampaniyalar bölməsində dörd dildə elan pəncərəsi və ya banner yaradılır. Kitabxana şəkli seçimlidir. Qaralama ayrıca planlaşdırılır. Dəyişmək üçün əvvəlcə yayımı dayandırmaq lazımdır. Arxiv son vəziyyətdir.
- Auditoriyalar hamı, ilk 24 saat, 72 saatlıq fasilədən sonra ilk 24 saat, VIP və cari test siyahısıdır. Prioritet 0–100 aralığındadır. Tezlik hesab üzrə bir dəfə, seçilmiş saat qurşağında gündə bir dəfə və ya sessiyada bir dəfədir.
- Miqrasiya 053 kampaniyaları, dəyişiklikləri və göstərimləri saxlayır. Firebase hesabı yoxlanır. Server aktiv vaxtı, auditoriyanı və tezliyi göstərim təsdiqində təkrar yoxlayır. Göstərim yerinin ayrılması uğurlu render statistikasından ayrıdır.
- Godot yalnız əsas lobby-də göstərir. Offline olduqda yeni elan alınmır, açıq elan vaxtı bitəndə bağlanır. Bonus və geri dönüş üçün mövcud avtomatik push ilə təkrarın qarşısı alınır. Panel push göndərmir və mükafat vermir.

### 8 · Funksiya açarları və A/B testləri — P2 · 2–4 gün

- [x] Sabit istifadəçi qrupları, test auditoriyası, 10% → 50% → 100% yayım və dayandırma mexanizmi qurmaq. Fərdiləşdirilmiş konfiqurasiyanı hesablar arasında paylaşmamaq.
- [x] Oyna klikləri, oyuna başlama müddəti, turnir qeydiyyatı, mağaza keçidləri, kampaniya klikləri və tətbiq xətalarını ölçmək.

A variantı lokal kodda hazırdır. Paneldə **A/B və analitika** bölməsindən aktiv lobby ilə saxlanmış qaralamanı və ya bir funksiya dəyişikliyini müqayisə etmək olur. Auditoriya payı 10%, 25%, 50%, 75% və ya 100%-dir. A/B rejimi seçilən payı təxminən yarıya bölür, mərhələli yayım seçilən payın hamısına B-ni göstərir. Qalib əl ilə yayımlanır.

Yoxlama ayrıca aparılır. Fiziki Android cihazında Firebase ilə iki hesab arasında keçidi, zəif şəbəkədə göndərişi və production mühitində nəticələri yoxlamaq qalır. Backend üçün 054 miqrasiyası və eksperimentləri dəstəkləyən Android buraxılışı lazımdır.

### 9 · Dinamik mağaza və kosmetika — P2 · 3–5 gün

- [x] Kataloq, kateqoriya, vitrin sırası, müddətli məhsul, kart arxası, masa fonu və avatar çərçivələrini dinamikləşdirmək.
- [x] Fiş qiymətini və sahiblik yoxlamasını backend-də saxlamaq. Google Play məhsul, alış və VIP yoxlamalarını qorumaq. Mağaza önizləməsi ilə oyundakı nəticəni uyğunlaşdırmaq.

A variantı lokal kodda hazırdır. **Mağaza** panelində masa, kart və çərçivə sırası, görünmə, yeni PNG/WebP məhsulu, fiş qiyməti, satış və endirim tarixləri idarə edilir. Paneldə saxlanmış dəyişikliklər yalnız **Yayımla** əməliyyatı ilə serverə keçir. Satış bitəndə alınmış məhsul istifadəçidə qalır. Fiş qiyməti dəyişərsə yeni tətbiqdə alış üçün təkrar təsdiq lazımdır.

Buraxılış üçün 055 miqrasiyası və yeni Android versiyası lazımdır. Sonrakı eyni tip fiş məhsulları paneldən əlavə edilə bilər. Yeni Google Play məhsulu ayrıca inteqrasiya tələb edir. Lokal sınaqda müvəqqəti PostgreSQL, şəkil anbarı əvəzedicisi və Godot test kataloqu istifadə edilib. Fiziki Android, canlı Google Play, Firebase və production anbarı ayrıca yoxlanmalıdır.

### 10 · Buraxılış və bərpa qaydaları — daimi istinad

- [x] Uyğunluq, performans, keş, müşahidə və bərpa prosedurları.
- [x] Klient müqaviləsi və aktivləşmə qaydaları aşağıdadır. Backend-in [API və panel sənədi](https://github.com/AladdinBiyabangerd/AppBackend/blob/main/docs/pagon-ui.md) ilə birlikdə saxlanmalıdır.

#### Hər buraxılışdan əvvəl

1. Oyun və AppBackend commit-lərini, son sağlam Railway deployment ID-sini, aktiv lobby reviziyasını, mağaza versiyasını və test auditoriyasını qeyd et. Android Play presetinin faktiki versionCode dəyərini yoxla. Remote UI minimumu ilə məcburi Android yeniləmə həddini ayrı saxla.
2. AppBackend-də boş, lokal, adı `_test` ilə bitən PostgreSQL bazası ilə `go vet ./...`, `go test -race -count=1 ./...` və `go build -o "$TMPDIR/paqon-server" ./cmd/server` icra et. Server açılışda miqrasiyaları tətbiq edir. 050–055 tətbiq olunmadan uyğun Android klientini yayma.
3. Godot-da `godot --headless res://tests/remote_ui.tscn` və `godot --headless res://tests/startup.tscn` işə sal. `godot --resolution 360x800 res://tests/mobile_layout.tscn -- --catalog --dynamic` sınağını 600×800-də də təkrarla. Çıxış kodu ilə yanaşı SCRIPT ERROR və yoxlama nəticələrinə bax.
4. Eyni fiziki cihazda əvvəlki AAB və namizəd versiyanın soyuq, keşli və şəbəkəsiz açılışlarını müqayisə et. İlk işlək lobby-yə qədər vaxtı, sorğu müddətini, ötürülən baytları, pik yaddaşı və masa keçidində kadr gecikmələrini qeyd et. Aktiv matçda, dialoqda, hesab keçidində və nəticə ekranında görünüş dəyişməməlidir.
5. Öncə backend-i burax. Sağlamlıq və uyğunluq yoxlamalarından sonra test hesablarında sınayıb auditoriyanı 10 → 25 → 50 → 75 → 100% artır. A/B rejimində seçilmiş pay iki qrupa bölünür. Qalib yalnız sahibin ayrıca yayım əməliyyatı ilə hamıya keçir.

#### Canlı yoxlama və müqavilə

- `https://appsbackend.up.railway.app` üzərində `GET /healthz` və `GET /readyz` 200 verməlidir. `GET /v1/apps/pagon/android/update` əvvəlki yeniləmə siyasətini saxlamalıdır. Panelin giriş səhifəsinin açılması Google girişinin işləməsinə sübut deyil. Anonim `GET /admin/pagon/state` və `GET /admin/pagon/catalog` 403 qaytarmalıdır.
- `GET /v1/apps/pagon/ui/config?platform=android&version_code=12&schema_version=5` nümunəsində 12-ni real versionCode ilə əvəz et. 1–5 sxemlərini ayrıca sına. V1 əsas keçidləri, V2 bölmələri, V3 şəkilləri, V4 mövzunu, V5 gizli bölmələri dəstəkləyir. Tanınmayan müsbət sxem deaktiv V1 alır. Eyni ETag ilə If-None-Match sorğusu 304 və boş gövdə qaytarmalıdır.
- İctimai paket ən çox 4096 baytdır. Sorğu həddi 5 saniyədir. ETag cavabın dəqiq baytlarının dırnaqlı SHA-256 dəyəridir. JSON, reviziya və bütün şəkillər yoxlanmadan aktiv paketi dəyişmə. PNG və statik WebP üçün hədlər 2 MiB, hər tərəfdə 2048 px və ümumilikdə 3 145 728 pikseldir.
- İctimai keş sxemə və tətbiq versiyasına ayrılır. Əsas fayl zədələnibsə .bak, o da yararsızdırsa lokal paket işləyir. Lobby və mağaza şəkillərinin ayrı-ayrı 16 MiB keşi var. Uğurlu yenilənmə intervalı 60–86 400 saniyədir. Xətada təkrar cəhd 30 saniyədən başlayıb ikiqat artaraq ən çox 900 saniyə olur.
- Şəxsi test və eksperiment üçün `/v1/apps/pagon/ui/trial` sorğusunda schema_version=5, version_code və experiments=1 göndərilir. Firebase hesabına uyğun 200 cavabı yalnız yaddaşda saxlanır. 204 olduqda növbəti təhlükəsiz lobby girişində ümumi konfiqurasiya işləyir. Şəxsi namizəd təxminən 60 saniyədə yenilənir və 90 saniyədən sonra etibarsızdır. İki hesab arasında keçiddə köhnə şəkil, qrup və analitika paketinin daşınmadığını yoxla.

#### Problem zamanı

| Əlamət | Tədbir və təsdiq |
|---|---|
| Lobby səhv görünür | Yeni yayımı saxla. Tarixçə bölməsində sağlam reviziyanı bərpa et və ya uzaq ayarları deaktiv et. Bərpa daha böyük reviziya yaratmalıdır. Şəbəkə bərpa ediləndə növbəti yenilənmə və təhlükəsiz lobby girişini yoxla. |
| Eksperiment və ya kampaniya problem yaradır | Müvafiq bölmədə fasilə ver. Kampaniya, kataloq və ümumi lobby ayrı idarə olunur. Test və adi hesabı ayrıca yoxla. |
| Məhsul və ya qiymət səhvdir | Məhsulu gizlət və ya əvvəlki qiyməti yenidən yayımla. Alınmış dizaynı və sahiblik qeydlərini saxla. Köhnə qiymətlə təsdiq, paralel alış və müddəti bitmiş endirimi lokal bazada sına. |
| Giriş 503 verir | Railway-də AppBackend üçün PAGON_UI_ORIGIN, PAGON_UI_GOOGLE_CLIENT_ID və PAGON_UI_GOOGLE_CLIENT_SECRET mövcudluğunu yoxla. Google Web client üçün dəqiq callback `https://appsbackend.up.railway.app/admin/pagon/callback` olmalıdır. Token və secret-i jurnala yazma. |
| 429, 5xx və ya gecikmə artır | Railway-də buraxılış vaxtını, endpoint üzrə xətaları, yaddaşı və DB bağlantılarını əvvəlki sağlam versiya ilə tutuşdur. 429 üçün Retry-After və proxy IP paylaşımını yoxla. 5xx davam edirsə yayımı dayandır və yalnız AppBackend-in sxemlə uyğun son sağlam versiyasını bərpa et. DB cədvəllərini silmə. Health, readiness, köhnə klient, balans və sahiblik yoxlamalarını təkrarla. |

## Təklif olunan yeni modul sərhədləri

| Qovluq | Fayllar və məsuliyyət |
|---|---|
| `scripts/remote_ui/` | `remote_ui_manager.gd`, `remote_ui_client.gd`, `remote_ui_cache.gd`, `remote_ui_validator.gd`, `remote_ui_defaults.gd`, `feature_flags.gd`, `theme_manager.gd`, `campaign_manager.gd` |
| `scripts/remote_ui/assets/` | `asset_manager.gd`, `asset_downloader.gd`, `asset_cache.gd`, `asset_validator.gd` |
| `scenes/ui/remote/` | `LobbyLayoutRenderer.gd`, `ComponentRegistry.gd`, `CampaignBanner.gd`, `AnnouncementPopup.gd` |
| AppBackend `internal/platform/` | `pagon_ui.go`, `pagon_ui_admin.go`, `pagon_ui_test.go` üçün HTTP inteqrasiyası |
| AppBackend `internal/pagonui/` | `config.go`, `validation.go`, `publication.go`, `assets.go`, `campaigns.go`, `rollout.go`, `repository.go` |

Mövcud Godot və Go adlandırma, formatlama və test qaydalarını saxlamaq. UI, şəbəkə, biznes qaydaları və saxlamanı ayrı tutmaq.

## Buraxılışlar və yoxlama

| Buraxılış | Mərhələlər | Hədəf |
|---|---|---|
| 1 | 0–4 | Dinamik lobby, keş və uzaq şəkillər |
| 2 | 5–7 | Mövzular, admin panel və kampaniyalar |
| 3 | 8–9 | Eksperimentlər və dinamik mağaza |

Mərhələ 10 hər buraxılışa tətbiq olunur. İlkin ümumi iş təxmini 22–36 iş günüdür. Müddət admin panel və saxlama infrastrukturu dəqiqləşəndə yenidən qiymətləndiriləcək.

### İlk buraxılışın qəbul ssenarisi

1. Eyni AAB ilə standart lobby-ni açmaq.
2. Serverdən fonu dəyişmək, Bonus və Mağazanın yerini dəyişmək, banner əlavə etmək.
3. Yeni AAB quraşdırmadan növbəti təhlükəsiz yenilənmədə hər üç dəyişikliyi görmək.
4. İnterneti kəsib tətbiqi yenidən açmaq. Son uğurlu dizayn görünməlidir.
5. Serverdə əvvəlki yayıma qayıtmaq. Bağlantı bərpa olunanda standart dizaynın geri gəldiyini yoxlamaq.

### Mərhələ 4 üzrə yoxlama

- Railway bucket-ə `cup.png` və `brand-mark.png` əsasında itkisiz WebP yükləndi. AppBackend üzərindən geri oxunub SHA-256 yoxlanıldı. Lokal təkrar miqrasiyadan sonra hər iki şəkil əlavə PUT olmadan tanındı.
- Godot lokal API üzərindən iki faylı yüklədi. Yenidən açılışda 304 cavabı aldı və şəkil üçün əlavə sorğu göndərmədi. 111 Remote UI yoxlaması, 320×568, 360×800 və 600×800 ölçülərində dörd dil, əsas ölçülərdə 63 ekran, turnir, startup, online, terrace və profil sınaqları keçdi.
- Chromium, Firefox və WebKit-də lokal admin sessiyası ilə kitabxana yoxlanıldı. Production backend, real Google girişi, fiziki Android və ekran oxuyucusu yoxlanılmayıb.

### Mərhələ 3 üzrə lokal yoxlama

- Godot 4.7.2-də 90 Remote UI yoxlaması keçdi. Paneldə hazırlanmış v2 cavabı AZ/EN/RU/TR ilə 320×568, 360×800 və 600×800 ölçülərində yoxlanıldı. Hər iki əsas ölçüdə 63 ekran yoxlaması keçdi. 320×568 ölçüdə maksimum uzunluqlu mətn və fərqli sıra da sınaqdan keçdi.
- Lokal PostgreSQL və AppBackend üzərindən Godot 200/304, turnir, startup, online, terrace və profil sınaqları keçdi. Go vet, build və race yoxlamaları keçdi.
- Panel lokal HTTPS test sessiyası ilə Chromium, Firefox və WebKit-də yoxlanıldı. Chromium-da AZ/TR mətn dəyişikliyi, mağazaya keçid, v1 cavabı və rollback yoxlanıldı. Production, real OAuth, fiziki Android və ekran oxuyucu yoxlanılmayıb.

### Mərhələ 2 üzrə lokal yoxlama

- `tests/remote_ui.tscn` — 58 yoxlama keçdi. Lokal HTTP, 304, timeout, zədələnmiş keş, əvvəlki reviziya, təhlükəsiz keçid, deaktivasiya və rollback sınaqları daxildir.
- Lokal AppBackend və müvəqqəti PostgreSQL ilə Godot sorğusu 200, sonra 304 qaytardı. TTL 900 saniyə oldu. Startup, online, terrace, profiles, turnir və hər iki ölçüdə (360×800, 600×800) 63 ekran yoxlaması keçdi.
- Fiziki Android, production bağlantısı və serverdən idarə olunan lobby görünüşü yoxlanılmayıb.

### Mərhələ 0–1 üzrə lokal yoxlama

- Godot 4.7.2, 360×800 və 600×800 ölçülərinin hər birində 63 yoxlama, 0 problem. AZ/EN/RU/TR. Startup, online, terrace, profiles və AppBackend ilə lokal turnir testi keçdi.
- PostgreSQL 18, Go vet, build, race, paralel yayım, 304, uyğunluq, limit, deaktivasiya, rollback və audit yoxlanıldı. Qaralama aktiv cavabdan ayrıca oxunur.
- Panelin lokal HTTPS sınağı müvəqqəti admin sessiyası ilə Chromium, Firefox, WebKit, 320×568, 360×800, 390×844, 768×1024 və 1440×900 ölçülərində aparıldı. Chromium-da yayım axını, üç brauzerdə avtomatik əlçatanlıq yoxlaması keçdi.
- Açıq yoxlamalar real OAuth, production proxy limitləri, fiziki cihaz, ekran oxuyucusu və Mərhələ 2-dən sonrakı klient inteqrasiyasıdır.

### Buraxılış üzrə yoxlama siyahısı

- Godot baza sınaqları — `tests/{startup,mobile_layout,online,terrace,tournament,player_profiles}.gd` və uyğun səhnələr.
- Yeni sınaqlar — schema, ETag, köhnə klient, səhv JSON, zədələnmiş keş, yarımçıq resurs, hesab dəyişikliyi, paralel yayım, deaktivasiya və rollback.
- Backend — Go vet, race testləri və müvəqqəti PostgreSQL inteqrasiya sınaqları. Ödəniş, sahiblik və oyun vəziyyəti üzrə regresiyaları ayrıca yoxlamaq.
- UI — telefon 9:20 və planşet 3:4, eyni vəziyyətdə əvvəl/sonra görüntüləri, AZ/EN/RU/TR, təhlükəsiz sahələr, fokus, toxunma ölçüləri və kontrast.
- Cihaz — fiziki Android release build, zəif bağlantı, offline açılış, aktiv oyun zamanı yayım, FPS, yaddaş və disk istifadəsi. Lokal, cihaz və production nəticələrini ayrıca qeyd etmək.
