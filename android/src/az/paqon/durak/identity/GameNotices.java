package az.paqon.durak.identity;

import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.Build;

import androidx.core.app.NotificationCompat;

import java.util.ArrayDeque;
import java.util.Map;
import java.util.concurrent.atomic.AtomicReference;

final class GameNotices {
    private static final String PREFS = "paqon_notices";
    private static final String PROMOS = "paqon_promos";
    private static final String FRIENDS = "paqon_friends";
    private static final String TABLES = "paqon_tables";
    private static final AtomicReference<String> opened = new AtomicReference<>();

    static void setup(Context context) {
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationManager manager = context.getSystemService(NotificationManager.class);
            manager.createNotificationChannel(new NotificationChannel(PROMOS, "Bonuslar və yeniliklər", NotificationManager.IMPORTANCE_DEFAULT));
            manager.createNotificationChannel(new NotificationChannel(FRIENDS, "Dostlar", NotificationManager.IMPORTANCE_DEFAULT));
            manager.createNotificationChannel(new NotificationChannel(TABLES, "Aktiv oyunlar", NotificationManager.IMPORTANCE_HIGH));
        }
    }

    static void language(Context context, String language) {
        context.getSharedPreferences(PREFS, 0).edit().putString("language", language).apply();
    }

    static void accept(Intent intent) {
        String id = intent.getStringExtra(PREFS);
        intent.removeExtra(PREFS);
        if (id != null && id.matches("[0-9a-f-]{36}")) opened.set(id);
    }

    private static String receiptUser;
    private static final ArrayDeque<String> receipts = new ArrayDeque<>();

    static synchronized void acknowledge(Context context, String uid, String event) {
        SharedPreferences prefs = context.getSharedPreferences(PREFS, 0);
        if (!uid.equals(prefs.getString("receipt_" + event, ""))) return;
        prefs.edit().remove("receipt_" + event).apply();
        receipts.remove(event);
    }

    static synchronized String consume(Context context, String uid) {
        String id = opened.getAndSet(null);
        SharedPreferences prefs = context.getSharedPreferences(PREFS, 0);
        if (id == null) {
            if (!uid.equals(receiptUser)) {
                receiptUser = uid;
                receipts.clear();
                for (String key : prefs.getAll().keySet()) {
                    if (key.startsWith("receipt_") && uid.equals(prefs.getString(key, ""))) {
                        receipts.add(key.substring(8));
                    }
                }
            }
            while (!receipts.isEmpty()) {
                String event = receipts.removeFirst();
                if (prefs.getLong("end_" + event, 0) > System.currentTimeMillis()) return "received|" + event;
                acknowledge(context, uid, event);
            }
            return "";
        }
        String key = "route_" + id;
        String route = prefs.getString(key, "");
        prefs.edit().remove(key).apply();
        if (!uid.equals(prefs.getString("uid_" + id, "")) ||
                prefs.getLong("end_" + id, 0) <= System.currentTimeMillis()) return "";
        return route;
    }

    static void joined(Context context, String target) {
        NotificationManager manager = context.getSystemService(NotificationManager.class);
        manager.cancel("paqon_tournaments" + target, 1);
        manager.cancel(TABLES + target, 1);
    }

    static synchronized void show(Context context, Map<String,String> data, Intent open) {
        String kind = data.get("type"), id = data.get("event_id"), target = data.get("target");
        if (kind == null || target == null || id == null || !id.matches("[0-9a-f-]{36}")) return;
        long expires, at;
        try {
            expires = Long.parseLong(data.get("expires"));
            at = Long.parseLong(data.get("at"));
        } catch (NumberFormatException invalid) {
            android.util.Log.w("Paqon", "Invalid notification timestamp");
            return;
        }
        long now = System.currentTimeMillis();
        SharedPreferences prefs = context.getSharedPreferences(PREFS, 0);
        if (expires <= now || prefs.contains("end_" + id)) return;
        boolean inbox = kind.equals("inbox");
        String language = prefs.getString("language", "az");
        String body = inbox ? localized(data, "body_", language) : NoticeText.message(kind, language, data.get("sender"), at);
        String title = inbox ? localized(data, "title_", language) : "Paqon Durak";
        if (body.isEmpty() || title.isEmpty()) return;
        boolean update = kind.equals("app_update");
        boolean bonus = kind.equals("bonus") || kind.equals("vip_bonus");
        boolean promo = bonus || update || kind.equals("vip_expiry") || kind.equals("comeback")
                || kind.equals("news") || kind.equals("promotion");
        if (promo || (inbox && "news".equals(data.get("category")))) {
            int hour = java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY);
            if (hour < 9 || hour >= 22) return;
            if (update && at <= com.godot.game.BuildConfig.VERSION_CODE) return;
        }
        boolean friend = kind.startsWith("friend_");
        boolean reconnect = kind.equals("reconnect");
        String channel = friend ? FRIENDS : reconnect ? TABLES : "paqon_tournaments";
        String route = friend ? "friends|" : "cup_open|" + target;
        if (kind.equals("game_invite")) {
            channel = "paqon_invites";
            route = "invite|" + target;
        }
        if (promo) {
            channel = PROMOS;
            route = bonus ? "bonus|" : kind.equals("vip_expiry") ? "vip|" : "news|";
        }
        if (kind.equals("cup_prize") || kind.equals("cup_refund")) route = "balance|";
        if (reconnect && target.matches("[0-9a-f]{32}")) route = "resume|" + target;
        SharedPreferences.Editor edit = prefs.edit();
        if (inbox) {
            setup(context);
            NotificationManager manager = context.getSystemService(NotificationManager.class);
            if ((Build.VERSION.SDK_INT >= 24 && !manager.areNotificationsEnabled()) ||
                    (Build.VERSION.SDK_INT >= 26 &&
                    manager.getNotificationChannel(PROMOS).getImportance() == NotificationManager.IMPORTANCE_NONE)) {
                android.util.Log.i("Paqon", "Inbox notifications disabled by system settings");
                return;
            }
            channel = PROMOS;
            route = "inbox|" + id;
            edit.putString("receipt_" + id, data.get("recipient"));
            if (data.get("recipient").equals(receiptUser)) receipts.add(id);
        }
        for (String key : prefs.getAll().keySet()) {
            if (key.startsWith("end_") && prefs.getLong(key, 0) <= now) {
                String old = key.substring(4);
                edit.remove(key).remove("receipt_" + old).remove("route_" + old).remove("uid_" + old);
            }
        }
        edit.putLong("end_" + id, expires).putString("uid_" + id, data.get("recipient"))
                .putString("route_" + id, route).apply();
        if (PaqonMessagingService.presentInGame(kind, target, data.get("sender"))) return;
        if (update) {
            open = new Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=az.paqon.durak"));
        } else {
            open.setAction(PREFS + "." + id).putExtra(PREFS, id)
                    .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        }
        PendingIntent action = PendingIntent.getActivity(context, id.hashCode(), open,
                PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        int icon = context.getApplicationInfo().icon;
        if (inbox) {
            icon = com.godot.game.R.drawable.notice_bell;
            if ("gift".equals(data.get("icon"))) icon = com.godot.game.R.drawable.notice_gift;
            if ("cup".equals(data.get("icon"))) icon = com.godot.game.R.drawable.notice_cup;
        }
        NotificationCompat.Builder builder = new NotificationCompat.Builder(context, channel)
                .setSmallIcon(icon).setContentTitle(title)
                .setContentText(body).setStyle(new NotificationCompat.BigTextStyle().bigText(body))
                .setVisibility(NotificationCompat.VISIBILITY_PRIVATE).setContentIntent(action)
                .setTimeoutAfter(expires - now).setAutoCancel(true)
                .setPriority(friend || promo || inbox ? NotificationCompat.PRIORITY_DEFAULT : NotificationCompat.PRIORITY_HIGH);
        String tag = friend || reconnect ? channel + target : channel + target + (kind.equals("cup_walkover") ? "_win" : "");
        context.getSystemService(NotificationManager.class).notify(tag, 1, builder.build());
    }

    private static String localized(Map<String, String> data, String key, String language) {
        String value = data.get(key + language);
        if (value == null || value.isEmpty()) value = data.get(key + "az");
        return value == null ? "" : value;
    }
}
