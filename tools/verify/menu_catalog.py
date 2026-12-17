"""Validate menu lookups, campaign briefings and historical files before Android export."""
import ast
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
I18N = ROOT / "core/i18n"
STRING = r'"(?:[^"\\]|\\.)*"'
ENTRY = re.compile(r"^\s*(" + STRING + r"):\s*(" + STRING + ")", re.MULTILINE)
LOOKUP = re.compile(r"\bLoc\.t\(\s*(" + STRING + r")")
FORMAT = re.compile(r"%(?:%|[.0-9+\-]*[dfs])")
TOKEN = re.compile(r"\{\w+\}")


def verify():
    sources = {}
    for folder in ("ui", "levels", "core", "entities", "data"):
        for path in (ROOT / folder).rglob("*.gd"):
            if path.parent == I18N:
                continue
            for key in LOOKUP.findall(path.read_text()):
                sources[ast.literal_eval(key)] = path
    campaign = ROOT / "data/missions/campaign.gd"
    for key in re.findall(r'"(?:title|briefing)"\s*:\s*(' + STRING + ")", campaign.read_text()):
        sources[ast.literal_eval(key)] = campaign
    for vehicle in (ROOT / "data/tanks").glob("*.tres"):
        for value in re.findall(r"^(?:history|description) = (" + STRING + ")", vehicle.read_text(), re.M):
            sources[ast.literal_eval(value)] = vehicle
    common = {ast.literal_eval(key) for key in re.findall(
        r"^\s*(" + STRING + r"):\s*\[", (I18N / "loc.gd").read_text(), re.M)}
    tables = sorted(I18N.glob("*_table.gd"))
    assert len(tables) == 9
    errors = []
    for path in tables:
        catalog = {ast.literal_eval(k): ast.literal_eval(v) for k, v in ENTRY.findall(path.read_text())}
        for key in sorted(sources.keys() - common - catalog.keys()):
            errors.append(f"{path.name}: missing {key!r} from {sources[key].relative_to(ROOT)}")
        for key, value in catalog.items():
            if not value.strip() or FORMAT.findall(key) != FORMAT.findall(value) or set(TOKEN.findall(key)) != set(TOKEN.findall(value)):
                errors.append(f"{path.name}: invalid translation or placeholders for {key!r}")
    if errors:
        raise SystemExit("\n".join(errors))
    print(f"MENU_CATALOG_OK ({len(sources)} source strings, Spanish and {len(tables)} translations)")


if __name__ == "__main__":
    verify()
