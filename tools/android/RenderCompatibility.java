package com.godot.game;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;

/** Exact hardware workaround; unknown devices keep the project's Vulkan default. */
final class RenderCompatibility {
    private RenderCompatibility() {}

    private static String key(String value) {
        return value == null ? "" : value.trim().toUpperCase(Locale.ROOT);
    }

    static boolean useOpenGles(String manufacturer, String model, String soc, String board, String hardware) {
        // SM-G990 includes regional/dual-SIM identifiers; do not assume every variant is Qualcomm.
        if (!"SAMSUNG".equals(key(manufacturer)) || !key(model).matches("SM-G990[A-Z0-9]{0,3}(/DS)?")) {
            return false;
        }
        String socKey = key(soc);
        if ("SM8350".equals(socKey) || "LAHAINA".equals(socKey)) {
            return true;
        }
        // Some firmwares do not expose SOC_MODEL. Accept only the exact Snapdragon 888 board.
        return (socKey.isEmpty() || "UNKNOWN".equals(socKey))
                && ("LAHAINA".equals(key(board)) || "LAHAINA".equals(key(hardware)));
    }

    static List<String> select(List<String> original, boolean compatible) {
        if (!compatible) {
            return original;
        }
        int end = original.size();
        for (int i = 0; i < original.size(); i++) {
            String arg = original.get(i);
            if ("--".equals(arg) || "++".equals(arg)) {
                end = i;
                break;
            }
            if ("--rendering-method".equals(arg) || "--rendering-driver".equals(arg)
                    || arg.startsWith("--rendering-method=") || arg.startsWith("--rendering-driver=")) {
                return original;
            }
        }
        List<String> selected = new ArrayList<>(original);
        selected.addAll(end, Arrays.asList("--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3"));
        return selected;
    }
}
