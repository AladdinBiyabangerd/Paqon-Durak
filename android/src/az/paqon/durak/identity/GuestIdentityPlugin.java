package az.paqon.durak.identity;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import java.io.IOException;

import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.CustomCredential;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.exceptions.GetCredentialCancellationException;
import androidx.credentials.exceptions.GetCredentialException;
import androidx.credentials.exceptions.NoCredentialException;
import androidx.core.content.ContextCompat;

import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;
import com.google.firebase.auth.AuthCredential;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.auth.FirebaseAuthUserCollisionException;
import com.google.firebase.auth.GoogleAuthProvider;
import com.google.firebase.auth.FirebaseUser;
import com.google.firebase.firestore.DocumentReference;
import com.google.firebase.firestore.DocumentSnapshot;
import com.google.firebase.firestore.FieldValue;
import com.google.firebase.firestore.FirebaseFirestore;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.HashMap;
import java.util.HashSet;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

public final class GuestIdentityPlugin extends GodotPlugin {
    private final Runnable noticeListener = () ->
            runOnRenderThread(() -> emitSignal("notice_available"));

    @Override
    public void onMainResume() {
        PaqonMessagingService.listener.set(noticeListener);
        PaqonMessagingService.foreground = true;
    }

    @Override
    public void onMainPause() {
        PaqonMessagingService.foreground = false;
        PaqonMessagingService.listener.compareAndSet(noticeListener, null);
    }

    @UsedByGodot
    public void enableInvites() {
        runOnUiThread(() -> PaqonMessagingService.setup(getActivity()));
    }

    @UsedByGodot
    public void refreshDeviceToken() {
        PaqonMessagingService.refreshToken();
    }

    @UsedByGodot
    public String deviceToken() {
        return PaqonMessagingService.token;
    }

    @UsedByGodot
    public String consumeInvite() {
        return PaqonMessagingService.consume();
    }

    @UsedByGodot
    public String noticeZone() {
        return java.util.TimeZone.getDefault().getID();
    }

    @UsedByGodot
    public void notificationLanguage(String language) {
        GameNotices.language(getActivity(), language);
    }

    @UsedByGodot
    public String consumeNotice(String uid) {
        return GameNotices.consume(getActivity(), uid);
    }

    @UsedByGodot
    public void acknowledgeNotice(String uid, String event) {
        GameNotices.acknowledge(getActivity(), uid, event);
    }

    @UsedByGodot
    public void joinedTable(String target) {
        GameNotices.joined(getActivity(), target);
    }

    private static final int PICK_PHOTO = 4291;

    @UsedByGodot
    public String googlePhotoUrl() {
        FirebaseUser user = FirebaseAuth.getInstance().getCurrentUser();
        Uri url = user == null ? null : user.getPhotoUrl();
        return url != null && "https".equals(url.getScheme()) && url.getHost() != null
                && url.getHost().endsWith(".googleusercontent.com") ? url.toString() : "";
    }

    @UsedByGodot
    public void pickProfilePhoto() {
        runOnUiThread(() -> {
            try {
                getActivity().startActivityForResult(new Intent(Intent.ACTION_GET_CONTENT)
                        .setType("image/*").addCategory(Intent.CATEGORY_OPENABLE), PICK_PHOTO);
            } catch (android.content.ActivityNotFoundException | SecurityException error) {
                emitSignal("profile_photo", "error");
            }
        });
    }

    @Override
    public void onMainActivityResult(int code, int result, Intent data) {
        if (code != PICK_PHOTO) return;
        if (result != Activity.RESULT_OK || data == null || data.getData() == null) {
            emitSignal("profile_photo", "");
            return;
        }
        Activity activity = getActivity();
        new Thread(() -> {
            try {
                String image = ProfilePhoto.read(activity.getContentResolver(), data.getData());
                runOnRenderThread(() -> emitSignal("profile_photo", image));
            } catch (IOException | RuntimeException error) {
                runOnRenderThread(() -> emitSignal("profile_photo", "error"));
            }
        }, "PaqonPhoto").start();
    }

    private static final int MAX_NAME_ATTEMPTS = 8;
    private boolean inProgress;
    private boolean deleting;

    @UsedByGodot
    public String appVersion() {
        Activity activity = getActivity();
        try {
            return activity.getPackageManager().getPackageInfo(activity.getPackageName(), 0).versionName;
        } catch (android.content.pm.PackageManager.NameNotFoundException e) {
            android.util.Log.w("Paqon", "Unable to resolve app version");
            return "—";
        }
    }

    @UsedByGodot
    public void prepareDeletion() {
        runOnUiThread(() -> {
            FirebaseUser user = FirebaseAuth.getInstance().getCurrentUser();
            if (inProgress || user == null) {
                emitSignal("deletion_token", "");
                return;
            }
            deleting = true;
            if (user.isAnonymous()) {
                inProgress = true;
                AccountActions.deletionToken(user, null, this::finishDeletionToken);
            } else {
                chooseGoogleAccount();
            }
        });
    }

    private void finishDeletionToken(String token) {
        deleting = false;
        inProgress = false;
        emitSignal("deletion_token", token);
    }

    @UsedByGodot
    public void leaveAccount() {
        runOnUiThread(() -> {
            if (inProgress) {
                emitSignal("session_ended", false);
                return;
            }
            pendingGoogleAccount = null;
            inProgress = true;
            AccountActions.signOut(getActivity(), () -> {
                inProgress = false;
                emitSignal("session_ended", true);
                ensureIdentity();
            });
        });
    }
    private AuthCredential pendingGoogleAccount;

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
        signals.add(new SignalInfo("guest_identity_result",
                String.class, String.class, String.class, String.class));
        signals.add(new SignalInfo("google_sign_in_status", String.class));
        signals.add(new SignalInfo("id_token_result", String.class));
        signals.add(new SignalInfo("profile_photo", String.class));
        signals.add(new SignalInfo("deletion_token", String.class));
        signals.add(new SignalInfo("session_ended", Boolean.class));
        signals.add(new SignalInfo("notice_available"));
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
    public void continueWithGoogle() {
        runOnUiThread(this::chooseGoogleAccount);
    }

    @UsedByGodot
    public void resolveGoogleConflict(boolean switchAccount) {
        runOnUiThread(() -> {
            AuthCredential credential = pendingGoogleAccount;
            pendingGoogleAccount = null;
            if (!switchAccount || credential == null || inProgress) return;
            inProgress = true;
            FirebaseAuth.getInstance().signInWithCredential(credential)
                    .addOnCompleteListener(result -> {
                        if (result.isSuccessful() && result.getResult().getUser() != null) {
                            reserveNickname(result.getResult().getUser(), MAX_NAME_ATTEMPTS);
                        } else {
                            googleFailed("google_failed");
                        }
                    });
        });
    }

    private void chooseGoogleAccount() {
        if (inProgress) {
            emitSignal("google_sign_in_status", "google_busy");
            return;
        }
        Activity activity = getActivity();
        if (activity == null) {
            googleFailed("google_failed");
            return;
        }
        int clientId = activity.getResources().getIdentifier(
                "default_web_client_id", "string", activity.getPackageName());
        if (clientId == 0) {
            googleFailed("google_unavailable");
            return;
        }
        inProgress = true;
        pendingGoogleAccount = null;
        GetCredentialRequest request = new GetCredentialRequest.Builder()
                .addCredentialOption(new GetSignInWithGoogleOption.Builder(activity.getString(clientId)).build())
                .build();
        CredentialManager.create(activity).getCredentialAsync(activity, request, null,
                ContextCompat.getMainExecutor(activity), new CredentialManagerCallback<GetCredentialResponse, GetCredentialException>() {
                    @Override
                    public void onResult(GetCredentialResponse response) {
                        if (!(response.getCredential() instanceof CustomCredential)
                                || !GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL.equals(response.getCredential().getType())) {
                            googleFailed("google_failed");
                            return;
                        }
                        String token;
                        try {
                            token = GoogleIdTokenCredential.createFrom(response.getCredential().getData()).getIdToken();
                        } catch (Exception error) {
                            googleFailed("google_failed");
                            return;
                        }
                        authenticateGoogle(GoogleAuthProvider.getCredential(token, null));
                    }

                    @Override
                    public void onError(GetCredentialException error) {
                        if (error instanceof GetCredentialCancellationException) {
                            googleFailed("google_cancelled");
                        } else {
                            googleFailed(error instanceof NoCredentialException ? "google_no_account" : "google_failed");
                        }
                    }
                });
    }

    private void authenticateGoogle(AuthCredential credential) {
        FirebaseAuth auth = FirebaseAuth.getInstance();
        FirebaseUser user = auth.getCurrentUser();
        if (deleting) {
            AccountActions.deletionToken(user, credential, this::finishDeletionToken);
            return;
        }
        boolean linkGuest = user != null && user.isAnonymous();
        var task = linkGuest ? user.linkWithCredential(credential) : auth.signInWithCredential(credential);
        task.addOnCompleteListener(result -> {
            if (result.isSuccessful() && result.getResult().getUser() != null) {
                reserveNickname(result.getResult().getUser(), MAX_NAME_ATTEMPTS);
            } else if (linkGuest && result.getException() instanceof FirebaseAuthUserCollisionException) {
                FirebaseAuthUserCollisionException collision = (FirebaseAuthUserCollisionException) result.getException();
                pendingGoogleAccount = collision.getUpdatedCredential() == null
                        ? credential : collision.getUpdatedCredential();
                googleFailed("google_conflict");
            } else {
                googleFailed("google_failed");
            }
        });
    }

    private void googleFailed(String errorCode) {
        if (deleting) {
            finishDeletionToken(errorCode.equals("google_cancelled") ? "cancel" : "");
            return;
        }
        inProgress = false;
        emitSignal("google_sign_in_status", errorCode);
    }

    @UsedByGodot
    public void ensureGuestIdentity() {
        runOnUiThread(this::ensureIdentity);
    }

    @UsedByGodot
    public int fontScalePercent() {
        Activity activity = getActivity();
        if (activity == null) return 100;
        return Math.round(activity.getResources().getConfiguration().fontScale * 100);
    }

    @UsedByGodot
    public boolean isOffline() {
        Activity activity = getActivity();
        if (activity == null) return false;
        android.net.ConnectivityManager network =
                activity.getSystemService(android.net.ConnectivityManager.class);
        return network != null && network.getActiveNetwork() == null;
    }

    private void ensureIdentity() {
        if (inProgress) return;
        inProgress = true;
        if (isOffline()) {
            finish(null, "", "offline");
            return;
        }

        FirebaseAuth auth;
        try {
            auth = FirebaseAuth.getInstance();
        } catch (IllegalStateException error) {
            finish(null, "", "firebase_unavailable");
            return;
        }
        FirebaseUser current = auth.getCurrentUser();
        if (current != null) {
            reserveNickname(current, MAX_NAME_ATTEMPTS);
            return;
        }
        auth.signInAnonymously().addOnCompleteListener(result -> {
            FirebaseUser user = result.isSuccessful() ? result.getResult().getUser() : null;
            if (user == null) {
                finish(null, "", result.getException() instanceof com.google.firebase.FirebaseNetworkException
                        ? "offline" : "guest_sign_in_failed");
                return;
            }
            reserveNickname(user, MAX_NAME_ATTEMPTS);
        });
    }

    private void reserveNickname(FirebaseUser user, int attempts) {
        String uid = user.getUid();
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
                finish(user, "", "nickname_unavailable");
            } else if (!stored.isEmpty()) {
                finish(user, stored, "");
            } else if (attempts > 1) {
                reserveNickname(user, attempts - 1);
            } else {
                finish(user, "", "nickname_unavailable");
            }
        });
    }

    private void finish(FirebaseUser user, String nickname, String errorCode) {
        inProgress = false;
        String provider = user == null ? "" : user.isAnonymous() ? "guest" : "google";
        emitSignal("guest_identity_result", user == null ? "" : user.getUid(), nickname, provider, errorCode);
    }
}
