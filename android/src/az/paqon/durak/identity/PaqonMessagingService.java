package az.paqon.durak.identity;

import android.Manifest;
import android.app.Activity;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Build;
import android.util.Log;
import androidx.core.app.NotificationCompat;
import androidx.core.content.ContextCompat;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.auth.FirebaseUser;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.FirebaseMessagingService;
import com.google.firebase.messaging.RemoteMessage;
import java.util.Map;
import java.util.concurrent.atomic.AtomicReference;

public final class PaqonMessagingService extends FirebaseMessagingService {
    private static final String CHANNEL = "paqon_invites";
    private static final String EXTRA = "paqon_invite_id";
    private static final AtomicReference<String> pending = new AtomicReference<>("");
    private static final String CUP_CHANNEL = "paqon_tournaments";
    private static final String CUP_EXTRA = "paqon_cup_id";
    private static final AtomicReference<String> cup = new AtomicReference<>("");
    static volatile boolean foreground;
    static volatile String token = "";

    static void setup(Activity activity) {
        GameNotices.setup(activity);
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel channel = new NotificationChannel(CHANNEL, "Oyun dəvətləri",
                    NotificationManager.IMPORTANCE_HIGH);
            activity.getSystemService(NotificationManager.class).createNotificationChannel(channel);
            activity.getSystemService(NotificationManager.class).createNotificationChannel(
                    new NotificationChannel(CUP_CHANNEL, "Turnirlər", NotificationManager.IMPORTANCE_HIGH));
        }
        if (Build.VERSION.SDK_INT >= 33 && activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED) {
            android.content.SharedPreferences prefs = activity.getSharedPreferences(CHANNEL, MODE_PRIVATE);
            if (!prefs.getBoolean("asked", false)) {
                prefs.edit().putBoolean("asked", true).apply();
                activity.requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, 4292);
            }
        }
        FirebaseMessaging.getInstance().getToken().addOnCompleteListener(task -> {
            if (task.isSuccessful()) token = task.getResult();
            else Log.w("Paqon", "FCM registration unavailable");
        });
    }

    @Override
    public void onNewToken(String value) {
        token = value;
    }

    public static void acceptIntent(Intent intent) {
        if (intent == null) return;
        GameNotices.accept(intent);
        if (intent.hasExtra(CUP_EXTRA)) {
            String id = intent.getStringExtra(CUP_EXTRA);
            intent.removeExtra(CUP_EXTRA);
            if (id != null && id.matches("[0-9a-f-]{36}")) cup.set("cup_open|" + id);
        }
        if (!intent.hasExtra(EXTRA)) return;
        String id = intent.getStringExtra(EXTRA);
        intent.removeExtra(EXTRA);
        if (id != null && id.matches("[0-9a-f-]{36}")) pending.set(id);
    }

    static String consume() {
        String event = cup.getAndSet("");
        return event.isEmpty() ? pending.getAndSet("") : event;
    }

    @Override
    public void onMessageReceived(RemoteMessage message) {
        Map<String, String> data = message.getData();
        FirebaseUser user = FirebaseAuth.getInstance().getCurrentUser();
        if (user == null || !user.getUid().equals(data.get("recipient"))) return;
        boolean tournament = "cup_started".equals(data.get("type"));
        if (!tournament && !"game_invite".equals(data.get("type"))) {
            if (Build.VERSION.SDK_INT >= 33 && ContextCompat.checkSelfPermission(this,
                    Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return;
            GameNotices.show(this, data, new Intent(this, com.godot.game.GodotApp.class));
            return;
        }
        String id = data.get(tournament ? "tournament_id" : "invite_id");
        if (id == null || !id.matches("[0-9a-f-]{36}")) return;
        String name = data.get("sender");
        if (name == null || name.isEmpty()) name = "Dostun";
        if (foreground) {
            if (tournament) cup.compareAndSet("", "cup_started|" + id);
            else pending.set(id + "|" + name);
            return;
        }
        if (Build.VERSION.SDK_INT >= 33 && ContextCompat.checkSelfPermission(this,
                Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return;
        Intent open = new Intent(this, com.godot.game.GodotApp.class)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP)
                .putExtra(tournament ? CUP_EXTRA : EXTRA, id);
        PendingIntent action = PendingIntent.getActivity(this, id.hashCode(), open,
                PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        NotificationCompat.Builder notification = new NotificationCompat.Builder(this, tournament ? CUP_CHANNEL : CHANNEL)
                .setSmallIcon(getApplicationInfo().icon).setContentTitle("Paqon Durak")
                .setContentText(tournament ? "Turnir başladı. Oyun cədvəlinə bax." : name + " səni oyuna dəvət edir")
                .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
                .setPriority(NotificationCompat.PRIORITY_HIGH).setContentIntent(action)
                .setTimeoutAfter(tournament ? 900000 : 60000).setAutoCancel(true);
        getSystemService(NotificationManager.class).notify(id, 1, notification.build());
    }
}
