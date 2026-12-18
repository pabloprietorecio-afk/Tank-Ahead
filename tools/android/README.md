# Android renderer compatibility

Before every Gradle export, unpack the Godot Android template and run
`python3 tools/android/install_render_compatibility.py android/build`. The maintained
selector runs before Godot initializes its graphical surface. Only the Samsung
SM-G990 family with a confirmed Snapdragon 888 (SM8350 / Lahaina) gets
the known-working OpenGL ES backend; other devices, including Exynos variants,
keep the project's renderer. An explicit engine renderer argument takes precedence.
The detection is local and does not send device data.

Run the selector test with JDK 17+:

```sh
out=$(mktemp -d)
javac -d "$out" tools/android/RenderCompatibility{,Test}.java
java -cp "$out" com.godot.game.RenderCompatibilityTest
```

Actual build verification on affected hardware: the Android log should say
`renderingDevice: opengl3` / `renderer: gl_compatibility` without launch overrides,
and the player, enemies, convoy, buildings and aircraft should stay visible in a
live mission. On an unaffected Vulkan-capable control handset the engine should
continue using `vulkan` / `mobile`. The standalone non-Gradle presets do not
include Java hooks.
