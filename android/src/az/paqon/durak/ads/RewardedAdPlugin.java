package az.paqon.durak.ads;

import android.app.Activity;
import android.net.ConnectivityManager;
import android.util.Log;
import com.godot.game.BuildConfig;
import com.google.android.gms.ads.AdError;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.FullScreenContentCallback;
import com.google.android.gms.ads.LoadAdError;
import com.google.android.gms.ads.MobileAds;
import com.google.android.gms.ads.rewarded.RewardedAd;
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback;
import com.google.android.gms.ads.rewarded.ServerSideVerificationOptions;
import com.google.android.ump.ConsentInformation;
import com.google.android.ump.ConsentRequestParameters;
import com.google.android.ump.UserMessagingPlatform;
import com.unity3d.ads.metadata.MetaData;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;
import java.util.Collections;
import java.util.Set;

public final class RewardedAdPlugin extends GodotPlugin {
    private boolean busy;
    private boolean initialized;
    private boolean consentUpdated;
    private boolean eligible;
    private boolean loading;
    private RewardedAd cached;
    private long loadedAt;
    private int privacyGeneration;
    private final android.os.Handler retries = new android.os.Handler(android.os.Looper.getMainLooper());
    private final Runnable retry = this::preloadIfAllowed;
    private int failures;
    private long retryAt;
    private static final long[] BACKOFF_MS = {5000, 15000, 60000};
    private String requestedToken;
    private static final long MAX_AGE_MS = 55 * 60_000L;

    public RewardedAdPlugin(Godot godot) { super(godot); }

    @Override public String getPluginName() { return "PaqonRewardedAds"; }

    @Override public Set<SignalInfo> getPluginSignals() {
        return Collections.singleton(new SignalInfo("reward_status", String.class));
    }

    @UsedByGodot public String unitId() {
        return BuildConfig.REWARDED_UNIT;
    }

    @UsedByGodot public void refreshConsent() {
        runOnUiThread(() -> {
            Activity activity = getActivity();
            if (activity == null || unitId().isEmpty()) return;
            ConsentInformation info = UserMessagingPlatform.getConsentInformation(activity);
            info.requestConsentInfoUpdate(activity, new ConsentRequestParameters.Builder().build(),
                    () -> {
                        consentUpdated = true;
                        emitSignal("reward_status", "consent");
                        preloadIfAllowed();
                    },
                    error -> Log.w(getPluginName(), "Consent update: " + error.getErrorCode()));
        });
    }

    @UsedByGodot public boolean privacyRequired() {
        Activity activity = getActivity();
        return activity != null && !unitId().isEmpty() &&
                UserMessagingPlatform.getConsentInformation(activity).getPrivacyOptionsRequirementStatus()
                == ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED;
    }

    @UsedByGodot public void privacyOptions() {
        runOnUiThread(() -> {
            Activity activity = getActivity();
            if (!busy && activity != null && privacyRequired()) {
                privacyGeneration++;
                cached = null;
                consentUpdated = false;
                UserMessagingPlatform.showPrivacyOptionsForm(activity, error -> {
                    consentUpdated = error == null;
                    emitSignal("reward_status", error == null ? "consent" : "failed");
                    preloadIfAllowed();
                });
            }
        });
    }

    @UsedByGodot public void setPreloadEnabled(boolean enabled) {
        runOnUiThread(() -> {
            eligible = enabled;
            if (!enabled) retries.removeCallbacks(retry);
            if (enabled) preloadIfAllowed();
        });
    }

    private boolean allowed(Activity activity) {
        return activity != null && activity == getActivity() && !activity.isFinishing()
                && !activity.isDestroyed() && !unitId().isEmpty() && consentUpdated
                && UserMessagingPlatform.getConsentInformation(activity).canRequestAds();
    }

    private boolean unmetered(Activity activity) {
        ConnectivityManager network = activity.getSystemService(ConnectivityManager.class);
        return network != null && network.getActiveNetwork() != null && !network.isActiveNetworkMetered();
    }

    private void preloadIfAllowed() {
        Activity activity = getActivity();
        if (!eligible || busy || loading || !allowed(activity) || !unmetered(activity)) return;
        if (cached != null && android.os.SystemClock.elapsedRealtime() - loadedAt < MAX_AGE_MS) return;
        if (failures > BACKOFF_MS.length) return;
        retries.removeCallbacks(retry);
        long wait = retryAt - android.os.SystemClock.elapsedRealtime();
        if (wait > 0) {
            retries.postDelayed(retry, wait);
            return;
        }
        cached = null;
        requestRewarded(activity);
    }

    @UsedByGodot public void showRewarded(String token) {
        runOnUiThread(() -> {
            if (busy) return;
            busy = true;
            Activity activity = getActivity();
            if (activity == null || unitId().isEmpty() || token.isEmpty()) {
                finish("failed");
                return;
            }
            ConsentInformation info = UserMessagingPlatform.getConsentInformation(activity);
            info.requestConsentInfoUpdate(activity, new ConsentRequestParameters.Builder().build(),
                    () -> UserMessagingPlatform.loadAndShowConsentFormIfRequired(activity, error -> {
                        if (error != null || !info.canRequestAds()) {
                            finish("failed");
                            return;
                        }
                        consentUpdated = true;
                        requestedToken = token;
                        if (!allowed(activity)) {
                            finish("failed");
                        } else if (cached != null && android.os.SystemClock.elapsedRealtime() - loadedAt < MAX_AGE_MS) {
                            present(activity);
                        } else if (!loading) {
                            cached = null;
                            requestRewarded(activity);
                        }
                    }), error -> finish("failed"));
        });
    }

    private void requestRewarded(Activity activity) {
        loading = true;
        if (initialized) {
            load(activity);
            return;
        }
        // UMP canRequestAds is not vendor consent. Adapter 4.16.6.0 lacks TCF forwarding.
        for (String key : new String[]{"gdpr.consent", "privacy.consent"}) {
            MetaData privacy = new MetaData(activity);
            if (!privacy.set(key, false)) {
                Log.w(getPluginName(), "Unity privacy configuration failed");
                loadFailed();
                return;
            }
            privacy.commit();
        }
        MobileAds.initialize(activity, status -> runOnUiThread(() -> {
            initialized = true;
            load(activity);
        }));
    }

    private void loadFailed() {
        loading = false;
        if (requestedToken != null) {
            finish("failed");
        } else if (eligible && ++failures <= BACKOFF_MS.length) {
            retryAt = android.os.SystemClock.elapsedRealtime() + BACKOFF_MS[failures - 1];
            preloadIfAllowed();
        }
    }

    private void load(Activity activity) {
        // Connectivity can change while the ads SDK initializes.
        if (requestedToken == null && allowed(activity) && !unmetered(activity)) {
            loading = false;
            return;
        }
        if (!allowed(activity) || (!eligible && requestedToken == null)) {
            loadFailed();
            return;
        }
        int generation = privacyGeneration;
        RewardedAd.load(activity, unitId(), new AdRequest.Builder().build(), new RewardedAdLoadCallback() {
            @Override public void onAdFailedToLoad(LoadAdError error) {
                Log.w(getPluginName(), "Reward load: " + error.getCode());
                loadFailed();
            }

            @Override public void onAdLoaded(RewardedAd ad) {
                loading = false;
                if (generation != privacyGeneration || !allowed(activity)) {
                    loadFailed();
                    return;
                }
                failures = 0;
                retryAt = 0;
                retries.removeCallbacks(retry);
                loadedAt = android.os.SystemClock.elapsedRealtime();
                cached = ad;
                if (requestedToken != null) present(activity);
            }
        });
    }

    private void present(Activity activity) {
        RewardedAd ad = cached;
        cached = null;
        ad.setServerSideVerificationOptions(new ServerSideVerificationOptions.Builder()
                .setCustomData(requestedToken).build());
        requestedToken = null;
        ad.setFullScreenContentCallback(new FullScreenContentCallback() {
            @Override public void onAdShowedFullScreenContent() { emitSignal("reward_status", "opened"); }
            @Override public void onAdDismissedFullScreenContent() { finish("closed"); }
            @Override public void onAdFailedToShowFullScreenContent(AdError error) {
                Log.w(getPluginName(), "Reward show: " + error.getCode());
                finish("failed");
            }
        });
        // The server alone credits the wallet. This only prompts a profile refresh.
        ad.show(activity, reward -> emitSignal("reward_status", "earned"));
    }

    private void finish(String status) {
        requestedToken = null;
        busy = false;
        emitSignal("reward_status", status);
    }
}
