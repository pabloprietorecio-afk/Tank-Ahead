#!/usr/bin/env python3
"""Fail packaging checks when Unity Ads SDK or its GMA adapter is absent."""
import sys
import zipfile

def check(path):
    markers = {
        "Unity Ads SDK": b"Lcom/unity3d/ads/UnityAds;",
        "Unity Ads mediation adapter": b"Lcom/google/ads/mediation/unity/UnityMediationAdapter;",
    }
    found = {name: False for name in markers}
    with zipfile.ZipFile(path) as archive:
        for name in archive.namelist():
            if name.endswith(".dex"):
                dex = archive.read(name)
                for label, marker in markers.items():
                    found[label] |= marker in dex
    for label, present in found.items():
        print(f"{label}: {'present' if present else 'MISSING'}")
    return all(found.values())

if __name__ == "__main__":
    sys.exit(0 if check(sys.argv[1]) else 1)
