package az.paqon.durak.identity;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

final class NoticeText {
    private NoticeText() {}

    static String message(String kind, String language, String name, long at) {
        int i = "en".equals(language) ? 1 : "ru".equals(language) ? 2 : "tr".equals(language) ? 3 : 0;
        String time = kind.startsWith("cup_") && at > 0 ? new SimpleDateFormat("dd.MM HH:mm", Locale.ROOT).format(new Date(at * 1000)) : "";
        switch (kind) {
            case "game_invite":
                if (name == null || name.isEmpty()) name = new String[]{"Dostun", "A friend", "Друг", "Arkadaşın"}[i];
                return name + new String[]{" səni oyuna dəvət edir.", " invited you to play.",
                        " приглашает вас в игру.", " seni oyuna davet ediyor."}[i];
            case "cup_started":
                return new String[]{"Turnir başladı. Oyun cədvəlinə bax.", "Tournament started. Check the schedule.",
                        "Турнир начался. Проверьте расписание.", "Turnuva başladı. Maç takvimine bak."}[i];
            case "bonus":
                return new String[]{"Gündəlik bonusun hazırdır. Fişlərini götür!", "Your daily bonus is ready. Collect your chips!",
                        "Ежедневный бонус готов. Заберите фишки!", "Günlük bonusun hazır. Fişlerini al!"}[i];
            case "vip_bonus":
                return new String[]{"500 VIP fişini götür!", "Collect your 500 VIP chips!",
                        "Заберите 500 VIP-фишек!", "500 VIP fişini al!"}[i];
            case "vip_expiry":
                String end = new SimpleDateFormat("dd.MM HH:mm", Locale.ROOT).format(new Date(at * 1000));
                return new String[]{"VIP müddətinin sonu · ", "VIP period ends · ",
                        "Конец периода VIP · ", "VIP süresi bitiyor · "}[i] + end;
            case "comeback":
                return new String[]{"Kartlar hazırdır. Bir əl oynayaq?", "The cards are ready. Play a hand?",
                        "Карты готовы. Сыграем партию?", "Kartlar hazır. Bir el oynayalım mı?"}[i];
            case "app_update":
                return new String[]{"Yeni versiya Google Play-dədir.", "A new version is on Google Play.",
                        "Новая версия доступна в Google Play.", "Yeni sürüm Google Play’de."}[i];
            case "promotion":
            case "news":
                return new String[]{"Oyunda yeniliklər var.", "See what’s new in the game.",
                        "Узнайте, что нового в игре.", "Oyundaki yeniliklere göz at."}[i];
            case "friend_request":
                return name + new String[]{" sənə dostluq sorğusu göndərdi.", " sent you a friend request.",
                        " хочет добавить вас в друзья.", " sana arkadaşlık isteği gönderdi."}[i];
            case "friend_accepted":
                return name + new String[]{" dostluq sorğunu qəbul etdi.", " accepted your friend request.",
                        " принимает вашу заявку в друзья.", " arkadaşlık isteğini kabul etti."}[i];
            case "reconnect":
                return new String[]{"Bağlantı kəsildi. Tez masaya qayıt!", "Disconnected. Return to the table now!",
                        "Связь прервана. Вернитесь за стол!", "Bağlantı kesildi. Hemen masaya dön!"}[i];
            case "cup_offer":
                return new String[]{"Rəqibin oyun vaxtı təklif etdi. Vaxt seç.", "Your opponent proposed a match time. Choose a time.",
                        "Соперник предложил время игры. Выберите время.", "Rakibin oyun saati önerdi. Saat seç."}[i];
            case "cup_counter":
                return new String[]{"Rəqibin yeni oyun vaxtı təklif etdi.", "Your opponent suggested a different time.",
                        "Соперник предложил другое время.", "Rakibin yeni bir saat önerdi."}[i];
            case "cup_confirmed":
                return time + new String[]{" · Vaxt təsdiqləndi", " · Match confirmed",
                        " · Игра подтверждена", " · Saat onaylandı"}[i];
            case "cup_auto":
                return time + new String[]{" · Vaxt avtomatik təyin edildi", " · Match scheduled automatically",
                        " · Время назначено автоматически", " · Saat otomatik belirlendi"}[i];
            case "cup_soon":
                long minutes = Math.max(1, (at - System.currentTimeMillis() / 1000 + 59) / 60);
                return String.format(Locale.ROOT, new String[]{"Oyuna %d dəqiqə qaldı · %s", "Match in %d min · %s",
                        "До игры %d мин · %s", "Maça %d dakika kaldı · %s"}[i], minutes, time);
            case "cup_due":
                return new String[]{"Oyun vaxtıdır! Masaya qoşul.", "Your match is starting. Join the table!",
                        "Время игры! Займите место за столом.", "Oyun zamanı! Masaya katıl."}[i];
            case "cup_waiting":
                return new String[]{"Rəqibin masada səni gözləyir.", "Your opponent is waiting at the table.",
                        "Соперник ждёт вас за столом.", "Rakibin masada seni bekliyor."}[i];
            case "cup_last":
                long left = Math.max(1, (at - System.currentTimeMillis() / 1000 + 59) / 60);
                return String.format(Locale.ROOT, new String[]{"Son %d dəqiqə! Qoşulmasan məğlub sayılacaqsan.", "Last %d min! Join now to avoid forfeiting.",
                        "Осталось %d мин! Войдите, чтобы избежать поражения.", "Son %d dakika! Katılmazsan hükmen yenilirsin."}[i], left);
            case "cup_round":
                return new String[]{"Növbəti mərhələ açıldı. Rəqibin bəllidir.", "Next round is open. Check your opponent.",
                        "Новый раунд открыт. Ваш соперник определён.", "Yeni tur açıldı. Rakibin belli oldu."}[i];
            case "cup_prize":
                return new String[]{"Çempionsan! Mükafatın balansına əlavə edildi.", "Champion! Your prize has been credited.",
                        "Вы чемпион! Приз зачислен на баланс.", "Şampiyonsun! Ödülün bakiyene eklendi."}[i];
            case "cup_refund":
                return new String[]{"Turnir dayandı. Giriş haqqın qaytarıldı.", "Tournament stopped. Your entry fee was refunded.",
                        "Турнир остановлен. Взнос возвращён.", "Turnuva durduruldu. Giriş ücretin iade edildi."}[i];
            case "cup_walkover":
                return new String[]{"Rəqibin vaxtında qoşulmadı. Qalib gəldin!", "Your opponent did not join in time. You won!",
                        "Соперник не явился вовремя. Вы победили!", "Rakibin zamanında katılmadı. Kazandın!"}[i];
            default:
                return "";
        }
    }
}
