class_name PerformanceProfile
extends RefCounted
## Pure policy, shared by live settings and the regression test. RAM is physical MiB.
## Unknown Android GPUs start conservatively; the CPU core count alone never grants high quality.
const LOW := 0
const MEDIUM := 1
const UPPER := 2
const HIGH := 3
const MAX_STAGE := 4

static func classify(gpu: String, ram_mb: int, cores: int, compatibility: bool, android: bool, low_ram: bool = false) -> int:
	if compatibility or low_ram or cores <= 4:
		return LOW
	if not android:
		return HIGH if cores > 6 else MEDIUM
	if ram_mb > 0 and ram_mb < 3500:
		return LOW
	var name := gpu.to_lower().replace("(tm)", "").replace("(r)", "").replace("  ", " ").replace("mali ", "mali-")
	for weak in ["adreno 505", "adreno 506", "adreno 509", "adreno 510", "adreno 610", "adreno 612", "adreno 613", "adreno 616", "adreno 618", "adreno 619", "adreno 710", "mali-g31", "mali-g51", "mali-g52", "mali-g57", "powervr"]:
		if name.contains(weak):
			return LOW
	if ram_mb < 5500 or cores < 7:
		return MEDIUM
	for fast in ["adreno 730", "adreno 740", "adreno 750", "adreno 830", "adreno 840", "immortalis-g715", "immortalis-g720", "immortalis-g925", "immortalis-g1"]:
		if name.contains(fast):
			return HIGH
	for upper in ["adreno 640", "adreno 650", "adreno 660", "adreno 720", "adreno 725", "adreno 732", "mali-g68", "mali-g77", "mali-g78", "mali-g610", "mali-g710", "mali-g715", "mali-g720"]:
		if name.contains(upper):
			return UPPER
	return MEDIUM

static func scenery(tier: int, stage: int) -> int:
	var initial: int = [0, 1, 2, 2][clampi(tier, LOW, HIGH)]
	return mini(initial, 0 if stage >= 4 else (1 if stage >= 2 else 2))

static func effects(tier: int, stage: int) -> int:
	var initial: int = [0, 1, 1, 2][clampi(tier, LOW, HIGH)]
	return mini(initial, 0 if stage >= 2 else (1 if stage >= 1 else 2))

static func shadows(tier: int, stage: int) -> bool:
	return tier == HIGH and stage == 0

static func render_scale(tier: int, stage: int) -> float:
	var initial: float = [0.70, 0.80, 0.90, 1.0][clampi(tier, LOW, HIGH)]
	var factor: float = [1.0, 0.88, 0.78, 0.68, 0.60][clampi(stage, 0, MAX_STAGE)]
	return maxf(0.55, initial * factor)

static func target_fps(tier: int, stage: int, refresh: float) -> int:
	if stage >= 2 or tier <= MEDIUM:
		return 30
	if tier == HIGH:
		return 60
	# 45 only on displays where it is evenly paced; otherwise 30.
	return 45 if absf(refresh - 90.0) < 3.0 else 30

static func trim_cache(cache: Dictionary, capacity: int) -> void:
	# Nodes retain their own references. Evicting a cache entry does not delete live geometry.
	while cache.size() > capacity:
		cache.erase(cache.keys()[0])

## State machine uses wall-clock seconds. A mission may only lower quality; recovery
## is earned here but applied by GameSettings at a scene boundary.
## Temperature uses Android thermal status (0 none ... 6 shutdown, -1 unavailable).
var slow_seconds := 0.0
var stable_seconds := 0.0

func update(elapsed: float, fps: float, target: int, thermal: int, memory_pressure: bool, stage: int, stuttering: bool = false) -> int:
	elapsed = clampf(elapsed, 0.0, 1.0)
	if thermal >= 3 or memory_pressure:
		slow_seconds = 0.0
		stable_seconds = 0.0
		return maxi(stage, MAX_STAGE if memory_pressure else (3 if thermal >= 4 else 2))
	if fps < float(target) * 0.85 or thermal >= 2 or stuttering:
		slow_seconds += elapsed
		stable_seconds = 0.0
	elif fps >= float(target) * 0.96:
		stable_seconds = minf(stable_seconds + elapsed, 60.0)
		slow_seconds = maxf(slow_seconds - elapsed, 0.0)
	else:
		stable_seconds = 0.0
		slow_seconds = maxf(slow_seconds - elapsed * 0.5, 0.0)
	if slow_seconds >= 2.0 and stage < MAX_STAGE:
		slow_seconds = 0.0
		return stage + 1
	return stage


func recovery_ready(stage: int) -> bool:
	return stage > 0 and stable_seconds >= 60.0


static func boundary_stage(stage: int, earned: bool, thermal: int, memory_pressure: bool) -> int:
	return maxi(stage - 1, 0) if earned and thermal < 2 and not memory_pressure else stage
