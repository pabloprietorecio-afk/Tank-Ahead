package com.pabloprieto.games;

import android.app.Activity;
import com.google.android.gms.games.PlayGames;
import com.google.android.gms.games.leaderboard.LeaderboardVariant;
import com.google.android.gms.games.PlayGamesSdk;
import com.google.android.gms.games.SnapshotsClient;
import com.google.android.gms.games.snapshot.Snapshot;
import com.google.android.gms.games.snapshot.SnapshotMetadataChange;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;
import java.nio.charset.StandardCharsets;
import java.util.Collections;
import java.util.Set;

public final class TankGames extends GodotPlugin {
    private static final String SLOT = "tank-service-v1";
    public TankGames(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "TankGames"; }
    @Override public Set<SignalInfo> getPluginSignals() {
        return Collections.singleton(new SignalInfo("games_result", String.class, String.class));
    }
    private void report(String event, String value) {
        runOnRenderThread(() -> emitSignal("games_result", event, value));
    }
    private void fail(Exception e) { report("error", ""); }

    @UsedByGodot public void login() {
        Activity a = getActivity();
        if (a == null) { report("error", ""); return; }
        a.runOnUiThread(() -> {
            PlayGamesSdk.initialize(a);
            PlayGames.getGamesSignInClient(a).signIn().addOnSuccessListener(result ->
                report(result.isAuthenticated() ? "ready" : "error", "")
            ).addOnFailureListener(this::fail);
        });
    }
    @UsedByGodot public void unlock(String id) {
        PlayGames.getAchievementsClient(getActivity()).unlock(id);
    }
    @UsedByGodot public void submit(String id, int value) {
        PlayGames.getLeaderboardsClient(getActivity()).submitScore(id, value);
    }
    @UsedByGodot public void showWeekly(String id) {
        Activity a = getActivity();
        PlayGames.getLeaderboardsClient(a)
            .getLeaderboardIntent(id, LeaderboardVariant.TIME_SPAN_WEEKLY, LeaderboardVariant.COLLECTION_PUBLIC)
            .addOnSuccessListener(intent -> a.startActivityForResult(intent, 9031))
            .addOnFailureListener(this::fail);
    }
    private void readRank(String id, String event) {
        Activity a = getActivity();
        if (a == null) return;
        PlayGames.getLeaderboardsClient(a)
            .loadCurrentPlayerLeaderboardScore(id, LeaderboardVariant.TIME_SPAN_WEEKLY, LeaderboardVariant.COLLECTION_PUBLIC)
            .addOnSuccessListener(result -> {
                if (result.isStale()) { report(event + "_error", ""); return; }
                report(event, result.get() == null || result.get().getRank() <= 0
                    ? "" : result.get().getDisplayRank());
            }).addOnFailureListener(e -> report(event + "_error", ""));
    }
    @UsedByGodot public void weeklyRank(String id) {
        readRank(id, "weekly_rank");
    }
    @UsedByGodot public void finishWeekly(String id, int value) {
        PlayGames.getLeaderboardsClient(getActivity()).submitScoreImmediate(id, value)
            .addOnSuccessListener(result -> readRank(id, "finish_rank"))
            .addOnFailureListener(e -> report("finish_rank_error", ""));
    }
    @UsedByGodot public void showGames(boolean boards) {
        Activity a = getActivity();
        (boards ? PlayGames.getLeaderboardsClient(a).getAllLeaderboardsIntent()
                : PlayGames.getAchievementsClient(a).getAchievementsIntent())
            .addOnSuccessListener(intent -> a.startActivityForResult(intent, 9031))
            .addOnFailureListener(this::fail);
    }
    // Read before writing. A concurrent change always requires another explicit choice.
    @UsedByGodot public void snapshot(String expected, String replacement) {
        SnapshotsClient client = PlayGames.getSnapshotsClient(getActivity());
        client.open(SLOT, true, SnapshotsClient.RESOLUTION_POLICY_MANUAL)
            .addOnFailureListener(this::fail).addOnSuccessListener(result -> {
                if (result.isConflict()) {
                    client.discardAndClose(result.getConflict().getSnapshot());
                    client.discardAndClose(result.getConflict().getConflictingSnapshot());
                    report("conflict", "");
                    return;
                }
                Snapshot save = result.getData();
                if (save == null) { report("error", ""); return; }
                try {
                    byte[] bytes = save.getSnapshotContents().readFully();
                    String current = bytes == null ? "" : new String(bytes, StandardCharsets.UTF_8);
                    if (replacement.isEmpty() || !current.equals(expected)) {
                        client.discardAndClose(save);
                        report("preview", current);
                        return;
                    }
                    if (!save.getSnapshotContents().writeBytes(replacement.getBytes(StandardCharsets.UTF_8))) {
                        client.discardAndClose(save);
                        report("error", "");
                        return;
                    }
                    client.commitAndClose(save, new SnapshotMetadataChange.Builder()
                        .setDescription("A Tank Story").build())
                        .addOnSuccessListener(meta -> report("saved", ""))
                        .addOnFailureListener(this::fail);
                } catch (Exception e) {
                    client.discardAndClose(save);
                    fail(e);
                }
            });
    }
}
