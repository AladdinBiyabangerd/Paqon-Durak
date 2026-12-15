package az.paqon.durak.identity;

import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.auth.FirebaseUser;
import com.google.firebase.firestore.DocumentReference;
import com.google.firebase.firestore.DocumentSnapshot;
import com.google.firebase.firestore.FieldValue;
import com.google.firebase.firestore.FirebaseFirestore;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.HashSet;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

public final class GuestIdentityPlugin extends GodotPlugin {
    private static final int MAX_NAME_ATTEMPTS = 8;
    private boolean inProgress;

    public GuestIdentityPlugin(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "PaqonGuestIdentity";
    }

    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> signals = new HashSet<>();
        signals.add(new SignalInfo("guest_identity_result", String.class, String.class, String.class));
        signals.add(new SignalInfo("id_token_result", String.class));
        return signals;
    }

    @UsedByGodot
    public void requestIdToken() {
        runOnUiThread(() -> {
            FirebaseUser user = FirebaseAuth.getInstance().getCurrentUser();
            if (user == null) {
                emitSignal("id_token_result", "");
                return;
            }
            user.getIdToken(false).addOnCompleteListener(task -> {
                String token = task.isSuccessful() ? task.getResult().getToken() : null;
                emitSignal("id_token_result", token == null ? "" : token);
            });
        });
    }

    @UsedByGodot
    public void ensureGuestIdentity() {
        runOnUiThread(this::ensureIdentity);
    }

    private void ensureIdentity() {
        if (inProgress) return;
        inProgress = true;

        FirebaseAuth auth;
        try {
            auth = FirebaseAuth.getInstance();
        } catch (IllegalStateException error) {
            finish("", "", "firebase_unavailable");
            return;
        }
        FirebaseUser current = auth.getCurrentUser();
        if (current != null) {
            reserveNickname(current.getUid(), MAX_NAME_ATTEMPTS);
            return;
        }
        auth.signInAnonymously().addOnCompleteListener(result -> {
            FirebaseUser user = result.isSuccessful() ? result.getResult().getUser() : null;
            if (user == null) {
                finish("", "", "guest_sign_in_failed");
                return;
            }
            reserveNickname(user.getUid(), MAX_NAME_ATTEMPTS);
        });
    }

    private void reserveNickname(String uid, int attempts) {
        FirebaseFirestore firestore = FirebaseFirestore.getInstance();
        DocumentReference owner = firestore.collection("nickOwners").document(uid);
        String nickname = GuestNickname.generate();
        String key = nickname.toLowerCase(Locale.ROOT);
        DocumentReference reservation = firestore.collection("nicknames").document(key);

        firestore.runTransaction(transaction -> {
            DocumentSnapshot existing = transaction.get(owner);
            if (existing.exists()) return existing.getString("nickname");
            if (transaction.get(reservation).exists()) return "";

            Map<String, Object> nameFields = new HashMap<>();
            nameFields.put("nickname", nickname);
            nameFields.put("createdAt", FieldValue.serverTimestamp());

            Map<String, Object> reservationFields = new HashMap<>(nameFields);
            reservationFields.put("uid", uid);
            nameFields.put("key", key);
            transaction.set(reservation, reservationFields);
            transaction.set(owner, nameFields);
            return nickname;
        }).addOnCompleteListener(result -> {
            String stored = result.isSuccessful() ? result.getResult() : null;
            if (stored == null) {
                finish("", "", "nickname_unavailable");
            } else if (!stored.isEmpty()) {
                finish(uid, stored, "");
            } else if (attempts > 1) {
                reserveNickname(uid, attempts - 1);
            } else {
                finish("", "", "nickname_unavailable");
            }
        });
    }

    private void finish(String uid, String nickname, String errorCode) {
        inProgress = false;
        emitSignal("guest_identity_result", uid, nickname, errorCode);
    }
}
