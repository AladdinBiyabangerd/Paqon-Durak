package az.paqon.durak.identity;

import android.Manifest;
import android.app.Activity;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Build;
import android.util.Log;
import androidx.core.content.ContextCompat;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.auth.FirebaseUser;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.FirebaseMessagingService;
import com.google.firebase.messaging.RemoteMessage;
import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.atomic.AtomicReference;

public final class PaqonMessagingService extends FirebaseMessagingService {
    private static final String CHANNEL = "paqon_invites";
    private static final String EXTRA = "paqon_invite_id";
    private static final AtomicReference<String> pending = new AtomicReference<>("");
    private static final String CUP_CHANNEL = "paqon_tournaments";
    private static final String CUP_EXTRA = "paqon_cup_id";
    private static final AtomicReference<String> cup = new AtomicReference<>("");
    static final AtomicReference<Runnable> listener = new AtomicReference<>();
    static volatile boolean foreground;

    private static void wakeGame() {
        Runnable callback = listener.get();
        if (callback != null) callback.run();
    }
    private static volatile boolean requestingToken;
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
        refreshToken();
    }

    static synchronized void refreshToken() {
        if (requestingToken) return;
        requestingToken = true;
        FirebaseMessaging.getInstance().getToken().addOnCompleteListener(task -> {
            requestingToken = false;
            if (task.isSuccessful()) {
                token = task.getResult();
                wakeGame();
            }
            else Log.w("Paqon", "FCM registration unavailable");
        });
    }

    @Override
    public void onNewToken(String value) {
        token = value;
        wakeGame();
    }

    public static void acceptIntent(Intent intent) {
        if (intent == null) return;
        GameNotices.accept(intent);
        if (intent.hasExtra(CUP_EXTRA)) {
            String id = intent.getStringExtra(CUP_EXTRA);
            intent.removeExtra(CUP_EXTRA);
            if (id != null && id.matches("[0-9a-f-]{36}")) cup.set("cup_open|" + id);
        }
        if (intent.hasExtra(EXTRA)) consumeIntentExtra(intent);
        wakeGame();
    }

    private static void consumeIntentExtra(Intent intent) {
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
        String type = data.get("type");
        boolean tournament = "cup_started".equals(type);
        boolean legacy = tournament || "game_invite".equals(type);
        if (!(foreground && legacy) && Build.VERSION.SDK_INT >= 33 && ContextCompat.checkSelfPermission(this,
                Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            Log.i("Paqon", "System notification permission disabled");
            return;
        }
        if (legacy && !data.containsKey("event_id")) {
            String id = data.get(tournament ? "tournament_id" : "invite_id");
            if (id == null || !id.matches("[0-9a-f-]{36}")) return;
            data = new HashMap<>(data);
            data.put("event_id", id);
            data.put("target", id);
            data.put("at", "0");
            long sent = message.getSentTime() > 0 ? message.getSentTime() : System.currentTimeMillis();
            data.put("expires", Long.toString(sent + (tournament ? 900000 : 60000)));
        }
        GameNotices.show(this, data, new Intent(this, com.godot.game.GodotApp.class));
        wakeGame();
    }

    static boolean presentInGame(String kind, String id, String sender) {
        if (!foreground) return false;
        if ("cup_started".equals(kind)) cup.compareAndSet("", "cup_started|" + id);
        else if ("game_invite".equals(kind)) pending.set(id + "|" + (sender == null || sender.isEmpty() ? "Paqon" : sender));
        else return false;
        return true;
    }
}
