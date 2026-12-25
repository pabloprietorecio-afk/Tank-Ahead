extends Node

func _ready() -> void:
	var failures: Array[String] = []
	var cases := [
		[0, 150000, 270000, true, 0, false],
		[1, 149999, 270000, true, 0, false],
		[1, 150000, 270000, true, 0, true],
		[1, 150000, 269999, true, 0, false],
		[1, 150000, 270000, false, 0, false],
		[2, 150000, 270000, false, 0, true],
		[2, 150000, 270000, false, 4, false],
	]
	for c in cases:
		if Ads.interstitial_due(c[0], c[1], c[2], c[3], c[4]) != c[5]:
			failures.append("frequency " + str(c))
	if Ads.interstitial_load_due(0, 29999, 270000) or not Ads.interstitial_load_due(0, 30000, 270000):
		failures.append("first preload")
	if Ads.interstitial_load_due(0, 150000, 270000, false) or not Ads.interstitial_load_due(1, 150000, 150000, false):
		failures.append("subsequent preload")
	Ads._play_ms = 150000
	Ads._since_ad = 1
	Ads._first_shown = true
	Ads._daily_shown = 3
	Ads._mark_ad()
	Ads._play_ms = 0
	Ads._since_ad = 0
	Ads._first_shown = false
	Ads._daily_shown = 0
	Ads._last_ad_unix = 0
	Ads._load_policy()
	if Ads._play_ms != 150000 or Ads._since_ad != 1 or not Ads._first_shown or Ads._daily_shown != 3 or Ads._elapsed_ms() > 2000:
		failures.append("persistent policy/cooldown")
	var calls := [0]
	GameSession.mode = GameSession.Mode.TUTORIAL
	Ads.interstitial_then(func() -> void: calls[0] += 1)
	if calls[0] != 1 or Ads._since_ad != 1:
		failures.append("tutorial bypass")
	GameSession.mode = GameSession.Mode.STORY
	Ads.interstitial_then(func() -> void: calls[0] += 1)
	if calls[0] != 2 or Ads._since_ad != 2:
		failures.append("no-fill continues")
	if not GameSession.claim_daily_supply(100) or GameSession.claim_daily_supply(100) or not GameSession.daily_supply_pending():
		failures.append("daily once")
	GameSession.mode = GameSession.Mode.SURVIVAL
	if GameSession.consume_daily_supply() or not GameSession.daily_supply_pending():
		failures.append("competition excluded")
	GameSession.mode = GameSession.Mode.STORY
	if not GameSession.consume_reward_support() or GameSession.consume_reward_support() or GameSession.claim_daily_supply(100) or GameSession.claim_daily_supply(99) or not GameSession.claim_daily_supply(101):
		failures.append("consume, date rollover, rollback")
	var conf := AdmobAndroidExportConfig.new()
	if conf.load_export_config_from_file() != OK:
		failures.append("adapter config")
	else:
		var tags := MediationNetwork.generate_tag_list(conf.enabled_mediation_networks).split(",")
		for tag in ["unity", "meta", "applovin", "mintegral", "liftoff", "pangle"]:
			if not tags.has(tag):
				failures.append("adapter missing " + tag)
	if failures.is_empty():
		print("MONETIZATION_POLICY_OK: frequency, preload, caps, persistence, no-fill, tutorial, daily supply, mediation")
	else:
		push_error(str(failures))
	get_tree().quit(0 if failures.is_empty() else 1)
