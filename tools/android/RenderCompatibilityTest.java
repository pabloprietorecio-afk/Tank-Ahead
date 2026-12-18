package com.godot.game;

import java.util.ArrayList;
import java.util.List;

public final class RenderCompatibilityTest {
    private static void check(boolean value, String test) {
        if (!value) {
            throw new AssertionError(test);
        }
    }

    public static void main(String[] args) {
        int cases = 0;
        for (String model : List.of("SM-G990B", "SM-G990B/DS", "SM-G990B2", "SM-G990U1", "SM-G990W", "SM-G9900")) {
            check(RenderCompatibility.useOpenGles("Samsung", model, "SM8350", "", "qcom"), model);
            cases++;
        }
        check(RenderCompatibility.useOpenGles(" samsung ", "sm-g990b", "lahaina", "", ""), "normalize fields");
        check(RenderCompatibility.useOpenGles("Samsung", "SM-G990B", "unknown", "lahaina", "qcom"), "known board fallback");
        check(!RenderCompatibility.useOpenGles("Samsung", "SM-G990E", "EXYNOS2100", "lahaina", ""), "positive Exynos must win");
        check(!RenderCompatibility.useOpenGles("Samsung", "SM-G990E", null, "universal2100", "exynos2100"), "Exynos no soc field");
        check(!RenderCompatibility.useOpenGles("Samsung", "SM-G990B", null, "qcom", "qcom"), "generic Qualcomm insufficient");
        check(!RenderCompatibility.useOpenGles("Samsung", "SM-G991B", "SM8350", "lahaina", ""), "ordinary S21 untouched");
        check(!RenderCompatibility.useOpenGles("Xiaomi", "SM-G990B", "SM8350", "lahaina", ""), "other vendors untouched");
        check(!RenderCompatibility.useOpenGles(null, null, null, null, null), "missing fields fall back to Vulkan default");

        List<String> argsIn = new ArrayList<>(List.of("--fullscreen", "--", "--rendering-method", "test-user-argument"));
        List<String> expected = List.of("--fullscreen", "--rendering-method", "gl_compatibility",
                "--rendering-driver", "opengl3", "--", "--rendering-method", "test-user-argument");
        check(RenderCompatibility.select(argsIn, true).equals(expected), "insert before Godot user arguments");
        check(argsIn.size() == 4, "must not mutate upstream startup args");
        check(RenderCompatibility.select(argsIn, false) == argsIn, "outside allowlist, flags unchanged");
        check(RenderCompatibility.select(expected, true) == expected, "selection should be idempotent");
        List<String> explicit = List.of("--rendering-driver", "vulkan", "--rendering-method", "mobile");
        check(RenderCompatibility.select(explicit, true) == explicit, "respect explicit native override");
        check(RenderCompatibility.select(List.of(), true).equals(expected.subList(1, 5)), "ordinary app launch");
        check(RenderCompatibility.select(List.of("++", "--rendering-driver", "user"), true)
                .equals(List.of("--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3",
                        "++", "--rendering-driver", "user")), "Godot's second user-argument separator");
        System.out.println("RENDER_COMPATIBILITY_OK " + (cases + 15) + " cases");
    }
}
