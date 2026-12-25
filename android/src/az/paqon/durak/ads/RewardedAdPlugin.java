package az.paqon.durak.ads;

import android.app.Activity;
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
                    () -> emitSignal("reward_status", "consent"),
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
                UserMessagingPlatform.showPrivacyOptionsForm(activity,
                        error -> emitSignal("reward_status", error == null ? "consent" : "failed"));
            }
        });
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
                        requestRewarded(activity, token);
                    }), error -> finish("failed"));
        });
    }

    private void requestRewarded(Activity activity, String token) {
        if (initialized) {
            load(activity, token);
            return;
        }
        // UMP canRequestAds is not vendor consent. Adapter 4.16.6.0 lacks TCF forwarding.
        for (String key : new String[]{"gdpr.consent", "privacy.consent"}) {
            MetaData privacy = new MetaData(activity);
            if (!privacy.set(key, false)) {
                Log.w(getPluginName(), "Unity privacy configuration failed");
                finish("failed");
                return;
            }
            privacy.commit();
        }
        MobileAds.initialize(activity, status -> runOnUiThread(() -> {
            initialized = true;
            load(activity, token);
        }));
    }

    private void load(Activity activity, String token) {
        RewardedAd.load(activity, unitId(), new AdRequest.Builder().build(), new RewardedAdLoadCallback() {
            @Override public void onAdFailedToLoad(LoadAdError error) {
                Log.w(getPluginName(), "Reward load: " + error.getCode());
                finish("failed");
            }

            @Override public void onAdLoaded(RewardedAd ad) {
                if (activity.isFinishing() || activity.isDestroyed() || activity != getActivity()) {
                    finish("failed");
                    return;
                }
                ad.setServerSideVerificationOptions(new ServerSideVerificationOptions.Builder()
                        .setCustomData(token).build());
                ad.setFullScreenContentCallback(new FullScreenContentCallback() {
                    @Override public void onAdDismissedFullScreenContent() { finish("closed"); }
                    @Override public void onAdFailedToShowFullScreenContent(AdError error) {
                        Log.w(getPluginName(), "Reward show: " + error.getCode());
                        finish("failed");
                    }
                });
                // The server alone credits the wallet. This only prompts a profile refresh.
                ad.show(activity, reward -> emitSignal("reward_status", "earned"));
            }
        });
    }

    private void finish(String status) {
        busy = false;
        emitSignal("reward_status", status);
    }
}
