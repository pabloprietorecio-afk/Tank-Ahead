#!/usr/bin/env python3
"""Gate that prevents gallery-only branches from reaching scene materials again."""
from pathlib import Path
import re
import subprocess

root = Path(__file__).resolve().parents[2]
includes = re.compile(r'^\s*#include "res://([^"]+)"\s*$', re.M)

def expand(path: Path, stack=()) -> str:
    if path in stack:
        raise ValueError(f"Recursive shader include: {path}")
    return includes.sub(
        lambda m: expand(root / m[1], (*stack, path)), path.read_text()
    )

def preprocess(path: Path) -> str:
    return subprocess.check_output(
        ["cpp", "-P", "-"], input=expand(path), text=True
    )

total = 0
for path in sorted((root / "shaders").rglob("*.gdshader")):
    source = preprocess(path)
    gallery = path.name == "historical_armor.gdshader"
    for marker in (
        r"\buniform float recon_patina\b",
        *(rf"\bif\s*\(mode\s*==\s*{n}\)" for n in (4, 5, 6)),
    ):
        if bool(re.search(marker, source)) != gallery:
            raise SystemExit(f"{path.name}: scope regression for {marker}")
    total += 1
print(f"MATERIAL_SCOPE_OK {total} shader entry points")
