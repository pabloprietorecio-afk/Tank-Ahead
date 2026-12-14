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
import java.util.HashSet;
import java.util.Set;

public final class TankGames extends GodotPlugin {
    private static final String SLOT = "tank-service-v1";
    public TankGames(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "TankGames"; }
    @Override public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> signals = new HashSet<>();
        signals.add(new SignalInfo("games_result", String.class, String.class));
        signals.add(new SignalInfo("cloud_result", String.class, String.class, String.class, String.class));
        return signals;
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
    private void cloud(String request, String event, String player, String data) {
        runOnRenderThread(() -> emitSignal("cloud_result", request, event, player, data));
    }

    // Only the explicit Google Play Games button may prompt for sign-in.
    @UsedByGodot public void snapshot(String request, boolean interactive, String owner,
                                     String expected, String replacement) {
        Activity a = getActivity();
        if (a == null) { cloud(request, "error", "", ""); return; }
        a.runOnUiThread(() -> {
            PlayGamesSdk.initialize(a);
            com.google.android.gms.games.GamesSignInClient auth = PlayGames.getGamesSignInClient(a);
            (interactive ? auth.signIn() : auth.isAuthenticated())
                .addOnFailureListener(e -> cloud(request, "error", "", ""))
                .addOnSuccessListener(result -> {
                    if (!result.isAuthenticated()) { cloud(request, "error", "", ""); return; }
                    PlayGames.getPlayersClient(a).getCurrentPlayerId()
                        .addOnFailureListener(e -> cloud(request, "error", "", ""))
                        .addOnSuccessListener(player -> {
                            if (player == null || player.isEmpty()) {
                                cloud(request, "error", "", "");
                            } else if (!owner.isEmpty() && !owner.equals(player)) {
                                cloud(request, "conflict", "", "");
                            } else {
                                openSnapshot(PlayGames.getSnapshotsClient(a), request, player, expected, replacement);
                            }
                        });
                });
        });
    }

    private void openSnapshot(SnapshotsClient client, String request, String player,
                              String expected, String replacement) {
        client.open(SLOT, true, SnapshotsClient.RESOLUTION_POLICY_MANUAL)
            .addOnFailureListener(e -> cloud(request, "error", player, "")).addOnSuccessListener(result -> {
                if (result.isConflict()) {
                    client.discardAndClose(result.getConflict().getSnapshot());
                    client.discardAndClose(result.getConflict().getConflictingSnapshot());
                    cloud(request, "conflict", player, "");
                    return;
                }
                Snapshot save = result.getData();
                if (save == null) { cloud(request, "error", player, ""); return; }
                try {
                    byte[] bytes = save.getSnapshotContents().readFully();
                    String current = bytes == null ? "" : new String(bytes, StandardCharsets.UTF_8);
                    if (replacement.isEmpty() || !current.equals(expected)) {
                        client.discardAndClose(save);
                        cloud(request, "preview", player, current);
                        return;
                    }
                    if (!save.getSnapshotContents().writeBytes(replacement.getBytes(StandardCharsets.UTF_8))) {
                        client.discardAndClose(save);
                        cloud(request, "error", player, "");
                        return;
                    }
                    client.commitAndClose(save, new SnapshotMetadataChange.Builder()
                        .setDescription("A Tank Story").build())
                        .addOnSuccessListener(meta -> cloud(request, "saved", player, ""))
                        .addOnFailureListener(e -> cloud(request, "error", player, ""));
                } catch (Exception e) {
                    client.discardAndClose(save);
                    cloud(request, "error", player, "");
                }
            });
    }
}
