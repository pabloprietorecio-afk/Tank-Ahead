# Monetización — candidato posterior a 0.2.102

## Policy
- Interstitial after a natural results exit (win or defeat), after 150 seconds of active cumulative play and at least one completed match; then two ends and 270 seconds since any full-screen ad. Maximum 4 interstitials per UTC day. Never in tutorial, in combat or at mission start. Persist policy across sessions.
- One cached rewarded ad, prefetched during story play. The continuation dialog waits up to 20 seconds for availability, starts a 15-second decision timer when ready, and always permits declining. No reward without the matched SDK earned callback.
- Daily free repair kit, saved locally; only campaign, never world competition. Optional further repair, trial and existing opt-in grants remain. Premium purchase is unchanged.
- Configured adapters: Unity, Meta, AppLovin, Mintegral, Liftoff, Pangle. CI must inspect actual DEX definitions. Packaging does not certify external mediation account approval, consent or fill.
- Local anonymous diagnostic counters (no transmission or user identifiers). The existing hidden ads-status panel displays interstitial funnel counts. For aggregate product analytics a consent-aware service/project still needs to be provisioned; AdMob reports alone are not player-funnel telemetry.

## Device acceptance checklist (use Google test ads / registered test device only)
1. First launch without consent/with consent; choose tutorial promptly; confirm no ad during tutorial and no form over battle. Reopen menu, confirm SDK readiness; verify ad inspector for all six adapters, both formats.
2. Finish the first story battle after at least 150s, on victory and defeat. Close results via menu/retry. Validate one impression where loaded; no fill or airplane mode must allow navigation without delay beyond show watchdog.
3. Restart app and repeat: persisted progress, 2 results and 270s interval, daily cap 4, rewarded cooldown and premium exclusion.
4. Force defeat with rewarded preloaded and delayed: ready button, 15s decision after ready, decline always available; dismiss before earning (no reward); earn and close (one recovery). Repeat late callbacks and no-fill.
5. Check graphics/memory and startup on a low-memory device, verify adapters' GDPR setup/consent and store listings. Confirm daily gift is spent once, does not affect competition and survives process restart.
6. Compare seven days with baseline by app version: AdMob requests, matched requests, impressions, show rate, reward impressions, revenue, D1/D7, ANR, and device-tier metrics; do not conclude effectiveness from simulated callbacks.

## Follow-on commercial products
A new paid camouflage/insignia collection and new historical campaign expansion require original tested art/missions, a separate Google Play one-time product, localized pricing, verification of restored/refunded purchases and purchase testing. Do not market unbuilt content or create overlapping entitlements for existing Premium buyers. These are separate release items. Existing weekly global competition is kept independent of purchasable advantages.
