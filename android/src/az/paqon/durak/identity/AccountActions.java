package az.paqon.durak.identity;

import android.app.Activity;
import android.util.Log;
import androidx.core.content.ContextCompat;
import androidx.credentials.ClearCredentialStateRequest;
import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.exceptions.ClearCredentialException;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.auth.FirebaseUser;
import com.google.firebase.auth.AuthCredential;

final class AccountActions {
    interface Result { void complete(String value); }

    static void deletionToken(FirebaseUser user, AuthCredential credential, Result done) {
        if (user == null || (user.isAnonymous() != (credential == null))) {
            done.complete("");
            return;
        }
        if (credential == null) {
            freshToken(user, done);
            return;
        }
        user.reauthenticate(credential).addOnCompleteListener(task -> {
            if (task.isSuccessful()) freshToken(user, done);
            else done.complete("");
        });
    }

    private static void freshToken(FirebaseUser user, Result done) {
        user.getIdToken(true).addOnCompleteListener(task -> {
            FirebaseUser current = FirebaseAuth.getInstance().getCurrentUser();
            String token = task.isSuccessful() && current != null && current.getUid().equals(user.getUid())
                    ? task.getResult().getToken() : null;
            done.complete(token == null ? "" : token);
        });
    }

    static void signOut(Activity activity, Runnable done) {
        FirebaseAuth.getInstance().signOut();
        CredentialManager.create(activity).clearCredentialStateAsync(
                new ClearCredentialStateRequest(), null, ContextCompat.getMainExecutor(activity),
                new CredentialManagerCallback<Void, ClearCredentialException>() {
                    @Override public void onResult(Void ignored) { done.run(); }
                    @Override public void onError(ClearCredentialException error) {
                        Log.w("Paqon", "Credential provider session could not be cleared");
                        done.run();
                    }
                });
    }
}
