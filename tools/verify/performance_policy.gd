extends SceneTree
## Run: godot --headless --path . --script res://tools/verify/performance_policy.gd
var checks := 0
var failures := 0

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("PERFORMANCE: " + label)

func _initialize() -> void:
	var p := PerformanceProfile
	check(p.classify("Adreno (TM) 610", 7600, 8, false, true) == p.LOW, "eight-core budget GPU is low")
	check(p.classify("Adreno 740", 3000, 8, false, true) == p.LOW, "RAM overrides GPU")
	check(p.classify("Adreno 740", 8000, 8, true, true) == p.LOW, "compatibility is low")
	check(p.classify("Adreno 740", 8000, 8, false, true, true) == p.LOW, "Android low-RAM flag")
	check(p.classify("Unknown GPU", 8000, 8, false, true) == p.MEDIUM, "unknown GPU conservative")
	check(p.classify("Adreno (TM) 740", 7800, 8, false, true) == p.HIGH, "modern flagship gets maximum")
	check(p.classify("Mali-G710", 7800, 8, false, true) == p.UPPER, "upper-mid GPU")
	check(p.classify("Mali-G52 MC2", 7800, 8, false, true) == p.LOW, "TECNO Spark 10 Pro 8 GB is low")
	check(p.classify("Mali G52", 3800, 8, false, true) == p.LOW, "TECNO Spark 10 Pro 4 GB is low")
	check(p.classify("Immortalis-G720", 12000, 8, false, true) == p.HIGH, "flagship retains high graphics")
	check(p.classify("Adreno 740", 0, 8, false, true) == p.MEDIUM, "unknown RAM conservative")
	check(p.target_fps(p.LOW, 0, 60.0) == 30, "low cap")
	check(p.target_fps(p.UPPER, 0, 90.0) == 45, "45 FPS on 90 Hz")
	check(p.target_fps(p.UPPER, 0, 60.0) == 30, "30 FPS on 60 Hz")
	check(p.target_fps(p.HIGH, 0, 120.0) == 60, "high cap")
	check(p.target_fps(p.HIGH, 2, 120.0) == 30, "degraded cap")
	check(p.render_scale(p.HIGH, 0) == 1.0, "native maximum quality")
	check(is_equal_approx(p.render_scale(p.LOW, 0), 0.70), "low starts at low resolution")
	check(p.render_scale(p.LOW, 4) >= 0.55, "minimum scale")
	check(p.scenery(p.HIGH, 2) == 1 and p.scenery(p.HIGH, 4) == 0, "subsequent mission detail")
	check(not p.shadows(p.HIGH, 1) and p.shadows(p.HIGH, 0), "shadow reduction")
	check(p.effects(p.HIGH, 2) == 0, "particles reduction")
	var budget := PerformanceProfile.new()
	var stage := 0
	for i in 4:
		stage = budget.update(0.5, 15.0, 30, -1, false, stage)
	check(stage == 1, "sustained slow for two seconds reduces quality")
	for i in 12:
		stage = budget.update(0.5, 15.0, 30, -1, false, stage)
	check(stage == p.MAX_STAGE, "all stages in eight seconds")
	budget = PerformanceProfile.new()
	stage = budget.update(0.5, 60.0, 60, 3, false, 0)
	check(stage == 2, "thermal severe acts immediately")
	stage = budget.update(0.5, 30.0, 30, 4, false, stage)
	check(stage == 3, "critical thermal reduces further")
	stage = budget.update(0.5, 30.0, 30, 0, true, stage)
	check(stage == p.MAX_STAGE, "memory pressure acts immediately")
	budget = PerformanceProfile.new()
	stage = 2
	for i in 119:
		stage = budget.update(0.5, 30.0, 30, 0, false, stage)
	check(stage == 2 and not budget.recovery_ready(stage), "no early recovery")
	stage = budget.update(0.5, 30.0, 30, 0, false, stage)
	check(stage == 2 and budget.recovery_ready(stage), "60 seconds earns recovery but does not raise in mission")
	for i in 240:
		stage = budget.update(0.5, 30.0, 30, 0, false, stage)
	check(stage == 2, "never raises during long stable mission")
	check(p.boundary_stage(stage, budget.recovery_ready(stage), 0, false) == 1, "one stage restored between missions")
	check(p.boundary_stage(stage, true, 2, false) == 2, "heat prevents recovery")
	check(p.boundary_stage(stage, true, 0, true) == 2, "memory pressure prevents recovery")
	check(p.boundary_stage(stage, false, 0, false) == 2, "no unearned recovery")
	stage = budget.update(0.5, 30.0, 30, 0, false, stage, true)
	check(not budget.recovery_ready(stage), "stutter cancels recovery")
	budget = PerformanceProfile.new()
	stage = 0
	for i in 240:
		stage = budget.update(0.5, 30.0, 30, -1, false, stage)
	check(stage == 0, "stable capped 30 FPS not mistaken for lag")
	budget = PerformanceProfile.new()
	for i in 4:
		stage = budget.update(0.5, 30.0, 30, 0, false, stage, true)
	check(stage == 1, "repeated long frames reduce quality despite good average FPS")
	var cache := {"a": 1, "b": 2, "c": 3}
	p.trim_cache(cache, 2)
	check(cache.size() == 2 and cache.has("c") and not cache.has("a"), "bounded cache evicts oldest")
	print("PERFORMANCE RESULT: %d checks; %d failures" % [checks, failures])
	quit(1 if failures else 0)
