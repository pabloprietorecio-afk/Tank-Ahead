#!/usr/bin/env python3
"""Install the renderer selector into an extracted Godot Android Gradle template."""
from pathlib import Path
import shutil
import sys

template = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("android/build")
app = template / "src/main/java/com/godot/game/GodotApp.java"
src = app.read_text()
needle = "public class GodotApp extends GodotActivity {"
hook = """
	@Override
	public java.util.List<String> getCommandLine() {
		final String soc = android.os.Build.VERSION.SDK_INT >= 31 ? android.os.Build.SOC_MODEL : "";
		final boolean useOpenGles = RenderCompatibility.useOpenGles(
				android.os.Build.MANUFACTURER, android.os.Build.MODEL, soc,
				android.os.Build.BOARD, android.os.Build.HARDWARE);
		return RenderCompatibility.select(super.getCommandLine(), useOpenGles);
	}
"""
if src.count(needle) != 1:
    raise SystemExit(f"Unsupported GodotApp template: {app}")
if hook not in src:
    if "getCommandLine(" in src:
        raise SystemExit(f"Unexpected existing renderer startup hook: {app}")
    app.write_text(src.replace(needle, needle + hook, 1))
shutil.copyfile(Path(__file__).with_name("RenderCompatibility.java"), app.with_name("RenderCompatibility.java"))
