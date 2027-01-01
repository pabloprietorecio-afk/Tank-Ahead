extends Node
## Run as a scene so Godot initializes the game's autoloads.
var checks := 0
var failures := 0

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("PERFORMANCE_RUNTIME: " + label)

func _ready() -> void:
	var marks := TrackMarks.new()
	add_child(marks)
	marks.build(Fronts.Id.NORMANDY)
	check(marks._rings[0].visible_instance_count == 0 and marks._rings[1].visible_instance_count == 0, "unused track slots not rendered")
	marks.stamp(Transform3D.IDENTITY, 1.0, 0.6, 1.5, true)
	check(marks._rings[0].visible_instance_count == 2 and marks._rings[1].visible_instance_count == 0, "only player tracks become visible")
	for i in TrackMarks.OTHER_MARKS / 2 + 5:
		marks.stamp(Transform3D.IDENTITY, 1.0, 0.6, 1.5, false)
	check(marks._rings[1].visible_instance_count == TrackMarks.OTHER_MARKS and marks._next[1] == 10, "track ring wraps without showing invalid slots")
	GameSettings.reset_performance_diagnostics()
	GameSettings.record_performance_sample(30.0, 90.0, 2, get_viewport())
	GameSettings.record_performance_sample(29.0, 40.0, 0, get_viewport())
	var report := GameSettings.performance_diagnostics()
	check(report.contains("mission max 90.0 ms") and report.contains("mission slow frames: 2"), "diagnostics retain worst frame and cumulative hitches")
	GameSettings.reset_performance_diagnostics()
	check(not GameSettings.performance_diagnostics().contains("Last gameplay"), "reset clears the previous attempt")
	marks.queue_free()
	await get_tree().process_frame
	print("PERFORMANCE_RUNTIME checks=%d failures=%d" % [checks, failures])
	get_tree().quit(1 if failures else 0)
