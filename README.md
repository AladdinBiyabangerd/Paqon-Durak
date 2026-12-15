# Paqon Durak · Mərhələ 1

Məxmər çayxana 36 kartlıq orijinal dəstlə oflayn işləyən, Azərbaycan dilində portret masa prototipidir.

## İşə salma

- Android cihazına `Mərhələ 1/Paqon-Durak.apk` sınaq paketini quraşdırın. Paket ARM64 və ARMv7 üçündür.
- Kompüterdə `project.godot` faylını Godot 4-ə idxal edin və **F5** ilə layihənin əsas səhnəsini açın. Quruluş Godot 4.7.2 ilə yığılıb.
- Android paketini yenidən yığmaq üçün Godot-da Android ixrac şablonlarını və SDK-nı qurun, sonra **Android** ixrac profilini seçin.

## Sınaq

Oyun ayarlarında balans və rəqəmli seçimlər ikonlarla göstərilir. Bölmə adları və vacib statuslar qısa saxlanılır. Ümumi interfeys qaydası master planın Əlavə A hissəsindədir.

1. Oyun ayarlarında giriş haqqını, sürəti və əl ölçüsünü seçin, sonra **Payla** düyməsinə toxunun. Sıx və qısa əli eyni rəqiblə müqayisə edin.
2. **6♣** kartına toxunun, sonra qaldırılmış karta təkrar toxunaraq hücum edin. Eyni kartı masaya sürükləmək də mümkündür. **9♠** ilə cəhd edin və ya kartı hədəfdən kənara buraxın. Azərbaycan dilində səbəb görünəcək.
3. Rəqib **6♣** kartını **8♣** ilə vurur. **Bitdi** düyməsinə toxunun. Rəqib **6♥** ilə hücum edir. **7♥** kartını birbaşa onun üzərinə sürükləyin. Müdafiə kartı bir qədər sağa və aşağı oturur və altdakı kartın dəyəri ilə işarəsi görünür.
4. Rəqibin **J♦** hücumundan sonra **Götür** düyməsinə toxunun. Valet ələ keçir və sınaq tamamlanır. **Yenidən başla** eyni paylamanı bərpa edir. **Masa ayarları** sınaq bitəndə hazırlıq ekranına qaytarır. Müdafiə zamanı **Götür** düyməsi görünür. Yuxarı paneldə **Çıxış**, səs və qısa qaydalar var.

## Masa görünüşünün sınağı

Godot-da **F5** düyməsini basın, sonra **Payla** seçin. Oyun pəncərəsini birbaşa sınaq vəziyyətində açmaq üçün layihə qovluğundan bu əmrləri icra edin.

- `godot -- --preview-attack` — müdafiə kartı masaya qoyulandan sonra **Bitdi** düyməsi.
- `godot -- --preview-defend` — oynana bilən **7♥** və **Götür** düyməsi.
- `godot -- --preview-full` — masada altı cüt və əldə 15 kart olan görünüş sınağı.

Hər paylamada masanın yuxarı kənarında bir və ya iki çayxana əşyası görünür. Sınaq quruluşunda **R** düyməsi ilə bütün düzülüşlərə növbə ilə baxın. Pəncərənin ölçüsünü dəyişərək masanı müxtəlif ekranlarda yoxlayın.

Kəsik və jest zolağı üçün ayrılmış sahəni kompüterdə sınaqdan keçirmək üçün, məsələn, `godot --resolution 390x910 -- --preview-full --safe-insets=8,43,8,34` əmrini işlədin. Rəqəmlər sol, üst, sağ və alt boşluqlardır.

Yuxarıdakı 100 fiş göstəricisi sınaq dəyəridir. Səs düyməsi ümumi səsi idarə edir. Sürətli söhbət ikonu gələcək imkan üçün yer saxlayır.

## Nəyə baxmalı

- **Məxmər çayxana** — təsdiqlənmiş düzülüş. Oval çərçivədə İçərişəhər və Qız qalasının axşam fonu ilə taxta haşiyəli məxmər masa, aşağıda yelpik əl və gediş düymələri, aktiv profil nişanında qızılı halqa. Fonda yerli şəkil və bir işıq animasiyası var. Kadr sürəti üç saniyə ərzində 50 FPS-dən aşağı qalarsa, işıq sabitləşir.

`Mərhələ 1/Qız qalası.png` və `Mərhələ 1/Qısa əl.png` masanı sıx və qısa əllə göstərir. `Mərhələ 1/Sınaq.mp4` sınaq gedişlərini göstərir.

## Manat və jeton sınağı

Hər açılışda 10 sınaq manatı və 5 jeton verilir. **Payla** və **Yenidən başla** seçilən giriş haqqını tutur (1, 2 və ya 5 sınaq manatı). Kartı masaya qoyandan sonra rəqibin cavabından əvvəl aşağı sağdakı əyri ox ikonuna toxunun. İkonun yanındakı jeton simvolu və **1** rəqəmi əməliyyatın qiymətidir. Kart əvvəlki yerinə qayıdır və eyni gedişin qalan vaxtı bərpa olunur. Rəqib cavab verəndə əməliyyat bağlanır. Bu balanslar yerli sınaq üçündür və tətbiq yenidən açıldıqda sıfırlanır.

## Növbə vaxtı

Aktiv profil nişanında dolu rəng, azalan halqa və saniyə sayı görünür. Hər gediş üçün normal sürətdə 18 saniyə, sürətli rejimdə 12 saniyə verilir. Vaxt bitəndə yerli sınaq tamamlanır və yenidən başlatmaq olur. Android cihazında növbə sizə keçəndə 75 ms vibrasiya göndərilir.

## Təhvil

Sonrakı çat üçün xülasə — Mərhələ 1 Godot 4 və GDScript-də yerli ssenari ilə qurulub. `scripts/scenario.gd` ssenarinin vəziyyətini, `scripts/deck.gd` ortaq kart görünüşünü, `scripts/table_theme.gd` rəngləri və `assets/mətn.csv` ekran mətnlərini saxlayır. MVP üçün Məxmər çayxananın düzülüşü təsdiqlənib. Real Android telefonunda bir əllə istifadə və sıx əl sınağı açıqdır. Cari iş sabit gedişli Mərhələ 1 prototipidir. Tam matç, yerli bot və çevirmə bu quruluşda hələ yoxdur.
