"""Read-only, offline checks for the Wilderness handover. Never launches Godot."""
import argparse
import collections
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
DEPTS = ROOT / "docs/departments"
WORLD = ROOT / "game/world"
SCENE = "game/world/wilderness_demo.tscn"
SUFFIXES = {".gd", ".gdshader", ".gdshaderinc", ".tscn", ".json"}
AREAS = set("architecture world environment rendering physics characters combat "
            "intelligence operations art tools qa ui".split())


def load(path):
    return path.read_text(encoding="utf-8-sig")


def catalogue():
    """Literal source hints only. A missing hint cannot certify a safe run."""
    items = []
    for directory, pattern in [("game/benchmarks", "*.gd"), ("game/tests", "*.gd"),
                               ("prototypes/first-operation", "test_*.gd")]:
        for f in sorted((ROOT / directory).glob(pattern)):
            code = load(f)
            items.append({
                "path": f.relative_to(ROOT).as_posix(),
                "scene_literals": sorted(set(re.findall(r'res://[^"\s\']+\.tscn', code))),
                "absolute_path_hint": bool(re.search(r'[a-zA-Z]:[\\/](?!/)|/Users/|/home/', code)),
                "user_data_hint": "user://" in code or "get_user_data_dir" in code,
                "write_hint": bool(re.search(r'\.save[_\(]|ResourceSaver\.save|FileAccess\.(WRITE|READ_WRITE)|\.remove_absolute', code)),
                "timeout_hint": "timeout" in code.lower(),
                "scene_tree": bool(re.search(r"(?m)^extends\s+SceneTree\b", code)),
                "argument_hints": sorted(set(re.findall(r'--[a-z][a-z0-9-]+', code))),
            })
    return items


def verify():
    issues = []
    ownership = json.loads(load(DEPTS / "world-files.json"))
    sources = {f.relative_to(WORLD).as_posix() for f in WORLD.rglob("*")
               if f.is_file() and f.suffix in SUFFIXES}
    for path in sorted(sources - ownership.keys()):
        issues.append("Unowned game/world file: " + path)
    for path in sorted(ownership.keys() - sources):
        issues.append("Stale game/world entry: " + path)
    for path, owner in ownership.items():
        if owner not in AREAS:
            issues.append("Unknown department for " + path)
    for area in AREAS:
        if area not in ownership.values():
            issues.append("No registered world files for " + area)
    docs = [DEPTS / (a + ".md") for a in sorted(AREAS)]
    docs += [ROOT / f for f in ("STATUS.md", "ROADMAP.md", "docs/departments/README.md",
             "docs/engineering/workflow.md", "docs/engineering/recovery.md",
             "docs/engineering/validation.md", "docs/engineering/departments.md",
             "docs/design/current.md", "docs/design/decisions.md", "AGENTS.md")]
    for f in docs:
        if not f.is_file():
            issues.append("Missing " + str(f))
            continue
        for link in re.findall(r'\]\(([^)]+)\)', load(f)):
            if ":" not in link and not (f.parent / link.split("#")[0]).exists():
                issues.append(f"{f.name} has broken link {link}")
    for f in [ROOT / SCENE, WORLD / "wilderness_demo.gd", ROOT / "game/project.godot"]:
        if not f.is_file():
            issues.append("Missing " + str(f))
    if (ROOT / SCENE).is_file() and "res://world/wilderness_demo.gd" not in load(ROOT / SCENE):
        issues.append("Recheck Wilderness scene script")
    brief = json.loads(load(WORLD / "wilderness_demo_brief.json"))
    if not brief.get("iteration") or not brief.get("controls"):
        issues.append("Missing briefing iteration or controls")
    config = load(ROOT / "game/project.godot")
    if 'config/name="Possession"' not in config or 'run/main_scene="res://world/wilderness_demo.tscn"' not in config:
        issues.append("Recheck Possession project identity and default scene")
    return issues, ownership


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--catalogue", action="store_true", help="print script inventory as JSON")
    parser.add_argument("--terrain", action="store_true", help="also check core local DEM inputs")
    args = parser.parse_args()
    if args.catalogue:
        print(json.dumps(catalogue(), indent=2))
        return 0
    issues, ownership = verify()
    if args.terrain:
        dem = ROOT / "game/mocks/dem"
        meta = json.loads(load(dem / "millstreet.json"))
        if (dem / "millstreet.r16").stat().st_size != int(meta["w"]) * int(meta["h"]) * 2:
            issues.append("Millstreet elevation size disagrees with metadata")
        for file in ("millstreet_512.r16", "millstreet_sat.dat"):
            if not (dem / file).is_file() or not (dem / file).stat().st_size:
                issues.append("Missing or empty " + file)
    print("game/world assignments:", len(ownership), dict(sorted(collections.Counter(ownership.values()).items())))
    print("Top-level benchmark, test and original operation scripts:", len(catalogue()))
    for issue in issues:
        print(issue, file=sys.stderr)
    print("FAIL" if issues else "PASS (static checks only)")
    return int(bool(issues))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError) as error:
        sys.exit("Cannot complete audit: " + str(error))
