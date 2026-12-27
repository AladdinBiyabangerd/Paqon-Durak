package com.godot.game;

import android.app.Activity;
import android.util.Log;
import com.google.android.play.core.appupdate.AppUpdateManagerFactory;
import com.google.android.play.core.install.model.UpdateAvailability;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

public final class PlayUpdatePlugin extends GodotPlugin {
    private volatile int availableCode = -1;

    public PlayUpdatePlugin(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "PaqonUpdate"; }
    @UsedByGodot public int installedCode() { return BuildConfig.VERSION_CODE; }
    @UsedByGodot public int availableCode() { return availableCode; }

    @UsedByGodot public void checkPlay() {
        Activity activity = getActivity();
        if (activity == null) {
            availableCode = 0;
            return;
        }
        activity.runOnUiThread(() -> {
            try {
                AppUpdateManagerFactory.create(activity).getAppUpdateInfo()
                    .addOnSuccessListener(info -> availableCode =
                        info.updateAvailability() == UpdateAvailability.UPDATE_AVAILABLE
                            ? info.availableVersionCode() : 0)
                    .addOnFailureListener(this::unavailable);
            } catch (RuntimeException error) {
                unavailable(error);
            }
        });
    }

    private void unavailable(Exception error) {
        availableCode = 0;
        Log.w("PaqonUpdate", "Play update check unavailable", error);
    }
}
