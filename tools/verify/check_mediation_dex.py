#!/usr/bin/env python3
"""Check actual DEX class definitions, not references or manifest metadata."""
import struct
import sys
import zipfile

REQUIRED = {
    b"Lcom/unity3d/ads/UnityAds;": "Unity Ads SDK",
    b"Lcom/google/ads/mediation/unity/UnityMediationAdapter;": "Unity Ads mediation adapter",
    b"Lcom/google/ads/mediation/facebook/FacebookMediationAdapter;": "Meta Audience Network mediation adapter",
    b"Lcom/google/ads/mediation/applovin/AppLovinMediationAdapter;": "AppLovin mediation adapter",
    b"Lcom/google/ads/mediation/mintegral/MintegralMediationAdapter;": "Mintegral mediation adapter",
    b"Lcom/google/ads/mediation/vungle/VungleMediationAdapter;": "Liftoff mediation adapter",
    b"Lcom/google/ads/mediation/pangle/PangleMediationAdapter;": "Pangle mediation adapter",
}

def definitions(dex):
    if not dex.startswith(b"dex\n"):
        raise ValueError("Invalid DEX header")
    u32 = lambda offset: struct.unpack_from("<I", dex, offset)[0]
    strings, types, count, classes = (u32(x) for x in (60, 68, 96, 100))
    for index in range(count):
        class_idx = u32(classes + 32 * index)
        string_idx = u32(types + 4 * class_idx)
        start = u32(strings + 4 * string_idx)
        # string_data_item begins with a ULEB128 length, then MUTF-8 data.
        while dex[start] & 0x80:
            start += 1
        start += 1
        end = dex.index(b"\0", start)
        yield dex[start:end]

def check(path):
    found = set()
    with zipfile.ZipFile(path) as archive:
        for name in archive.namelist():
            if name.endswith(".dex"):
                for descriptor in definitions(archive.read(name)):
                    if descriptor in REQUIRED:
                        found.add(descriptor)
    for descriptor, label in REQUIRED.items():
        print(f"{label}: {'present' if descriptor in found else 'MISSING'}")
    return found == set(REQUIRED)

if __name__ == "__main__":
    sys.exit(0 if check(sys.argv[1]) else 1)
