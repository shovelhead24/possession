"""Possession session records. Python 3.10+, Git, no game or network access."""
import argparse
from collections import defaultdict
from datetime import date
import json
from pathlib import Path
import re
import subprocess
import sys

from project_audit import AREAS, ROOT, SUFFIXES

REGISTER = "docs/departments/world-files.json"
LOG = "docs/handovers/"
WORLD = "game/world/"
SECTIONS = ("Scope", "Findings", "Evidence", "Status", "Next", "Departments")
REVIEW_DAYS = 30
BASELINE = date(2026, 12, 10)
NAME = re.compile(r"(\d{4}-\d\d-\d\d)-([a-z0-9]+(?:-[a-z0-9]+)*)\.md")
NOISE = (".uid", ".import")


def git(*args):
    proc = subprocess.run(["git", "--no-optional-locks", *args], cwd=ROOT, capture_output=True)
    if proc.returncode:
        raise ValueError(proc.stderr.decode(errors="replace").strip() or f"git {args[0]} failed")
    return proc.stdout.decode("utf-8-sig")


def paths(*args):
    return set(git(*args).rstrip("\0").split("\0")) - {""}


def brief(area):
    return f"docs/departments/{area}.md"


def owners(path, before, after):
    """Include both sides of ownership transfers, deletions and renames."""
    if path.startswith(WORLD) and Path(path).suffix in SUFFIXES:
        key = path[len(WORLD):]
        return {mapping[key] for mapping in (before, after) if key in mapping}
    if path.startswith("docs/departments/") and Path(path).stem in AREAS:
        return {Path(path).stem}
    if path.startswith(("game/benchmarks/", "game/tests/", "tools/tests/", "logs/")):
        return {"qa"}
    if path.startswith(("game/mocks/dem/", "tools/dem/", "game/assets/showcases/")):
        return {"world"}
    if path.startswith(("game/assets/", "assets/", "model-workshop/", "scripts/model-worker/",
                        "game/pipeline/", "game/world/materials/")):
        return {"art"}
    if path.startswith(("game/addons/", "tools/")):
        return {"tools"}
    if path.startswith("prototypes/first-operation/"):
        return {"operations"}
    return {"architecture"}


def parse_record(path, text):
    text = text.replace("\r\n", "\n")
    match = NAME.fullmatch(Path(path).name)
    if not match or date.fromisoformat(match[1]) > date.today():
        raise ValueError("use YYYY-MM-DD-short-name.md with a valid date through today")
    if "TODO" in text or not re.match(r"^# \S", text):
        raise ValueError("finish the title and all TODOs")
    lead = re.search(r"^Lead (\w+)$", text, re.M)
    base = re.search(r"^Base ([a-f0-9]{40})$", text, re.M)
    if not lead or lead[1] not in AREAS or not base:
        raise ValueError("supply a department lead and full base revision")
    chunks = re.split(r"^## (.+)$", text, flags=re.M)
    if tuple(chunks[1::2]) != SECTIONS or not all(s.strip() for s in chunks[2::2]):
        raise ValueError("complete the six draft sections in order")
    fields = dict(zip(chunks[1::2], chunks[2::2]))
    for key in ("Implemented", "Tested", "Visual", "Player approval"):
        if not re.search(r"^- " + key + r" — \S", fields["Status"], re.M):
            raise ValueError("missing status for " + key)
    reviews = {}
    for line in fields["Departments"].strip().splitlines():
        row = re.fullmatch(r"- (\w+) \| (updated|checked|reviewed) \| (\S.*)", line)
        if not row or row[1] not in AREAS or row[1] in reviews:
            raise ValueError("expected one '- department | updated/checked/reviewed | reason' per owner")
        reviews[row[1]] = row[2]
    if lead[1] not in reviews:
        raise ValueError("include the lead in Departments")
    return base[1], reviews, fields["Next"].strip()


def history(area=None, include_reviews=True):
    """Resume from the newest committed record, including after a fresh clone."""
    latest, shown, reviewed = None, False, {}
    commits = git("log", "--first-parent", "--no-renames", "--diff-filter=A",
                  "--format=@%H", "--name-only", "--", LOG + "*.md")
    for line in commits.splitlines():
        if line.startswith("@"):
            commit = line[1:]
        elif line.startswith(LOG):
            try:
                _, rows, next_step = parse_record(line, git("show", commit + ":" + line))
            except ValueError as exc:
                print(f"Invalid record {line} ({exc})", file=sys.stderr)
                continue
            if latest is None:
                latest = commit
                if not include_reviews:
                    return latest, {}
            if not shown and (not area or area in rows):
                print(f"Resume {line} ({commit[:10]})\n{next_step}")
                shown = True
            for key, mode in rows.items():
                if mode == "reviewed":
                    reviewed.setdefault(key, date.fromisoformat(Path(line).name[:10]))
        if shown and len(reviewed) == len(AREAS):
            break
    return latest, reviewed


def inspect(base, staged):
    args = ["diff", "--no-renames", "--name-only", "-z"]
    if staged:
        args.append("--cached")
    changes = paths(*args, base, "--")
    if not staged:
        changes |= paths("ls-files", "-z", "--others", "--exclude-standard")
    if paths("ls-files", "-u", "-z"):
        raise ValueError("resolve Git conflicts before checking ownership")

    def read(path):
        if staged:
            return git("show", ":" + path)
        return (ROOT / path).read_text(encoding="utf-8-sig")

    before = json.loads(git("show", base + ":" + REGISTER))
    after = json.loads(read(REGISTER))
    world = paths("ls-files", "-z", "--", WORLD)
    if not staged:
        world |= {p for p in changes if p.startswith(WORLD)}
        world = {p for p in world if (ROOT / p).is_file()}
    expected = {p[len(WORLD):] for p in world if Path(p).suffix in SUFFIXES}
    errors = ["Unowned source " + p for p in sorted(expected - after.keys())]
    errors += ["Stale ownership " + p for p in sorted(after.keys() - expected)]
    errors += ["Unknown owner for " + p for p, a in after.items() if a not in AREAS]
    for area in sorted(AREAS):
        try:
            content = read(brief(area))
            if any("\n## " + section + "\n" not in content.replace("\r\n", "\n")
                   for section in ("Current evidence", "Interfaces", "Next acceptance check", "Maintenance")):
                errors.append("Incomplete brief " + brief(area))
        except (OSError, ValueError):
            errors.append("Missing brief " + brief(area))

    # Keep the noisy editor refresh out of a worktree report. Include explicitly
    # staged metadata and committed metadata so deliberate changes are reviewed.
    if not staged:
        included = paths("diff", "--cached", "--no-renames", "--name-only", "-z", base, "--")
        noise = {p for p in changes - included if p.startswith("game/.godot/") or p.endswith(NOISE)}
        changes -= noise
        if noise:
            print(f"Set aside {len(noise)} unstaged engine metadata paths. Check git status separately.")
    touched = defaultdict(set)
    notes = {}
    previous = paths("ls-tree", "-r", "--name-only", "-z", base, "--", LOG)
    for path in sorted(changes):
        if path.startswith(LOG):
            if path in previous:
                errors.append("Preserve published records. Add a correction for " + path)
            else:
                try:
                    notes[path] = parse_record(path, read(path))
                except (ValueError, OSError) as exc:
                    errors.append(f"{path} ({exc})")
            continue
        for owner in owners(path, before, after):
            touched[owner].add(path)
    for key in before.keys() | after.keys():
        if before.get(key) != after.get(key):
            for owner in owners(WORLD + key, before, after):
                touched[owner].add(REGISTER)
    return touched, changes, notes, errors


def draft(slug, lead, base, touched, changes):
    name = f"{date.today()}-{slug}.md"
    if not NAME.fullmatch(name):
        raise ValueError("use lowercase words separated by hyphens")
    target = ROOT / LOG / name
    target.parent.mkdir(parents=True, exist_ok=True)
    branch = git("branch", "--show-current").strip() or "detached HEAD"
    body = [f"# {slug.replace('-', ' ').capitalize()}", "", "Lead " + lead, "Base " + base,
            "", "## Scope", "", branch + " — TODO scene, reproduction and expected result",
            "", "## Findings", "", "TODO changes, reasons, failed approaches and constraints",
            "", "## Evidence", "", "TODO commands, fixtures, measurements, warnings and limitations",
            "", "## Status", "", "- Implemented — TODO", "- Tested — TODO", "- Visual — TODO",
            "- Player approval — TODO", "", "## Next", "", "TODO next experiment, risks and rollback",
            "", "## Departments", ""]
    for key in sorted(set(touched) | {lead}):
        mode = "updated" if brief(key) in changes else "checked"
        body.append(f"- {key} | {mode} | TODO what changed or why the brief still applies")
    with target.open("x", encoding="utf-8", newline="\n") as out:
        out.write("\n".join(body) + "\n")
    print("Created", target.relative_to(ROOT).as_posix())


def install_hook():
    """Only add a local hook when the default slot is free. Preserve LFS and custom hooks."""
    config = subprocess.run(["git", "config", "--get", "core.hooksPath"], cwd=ROOT, capture_output=True)
    if config.returncode != 1:
        raise ValueError("custom Git hook path or configuration error. Use check --staged directly")
    target = ROOT / git("rev-parse", "--git-path", "hooks/pre-commit").strip()
    content = (ROOT / "tools/hooks/pre-commit").read_text(encoding="utf-8")
    if target.exists() and target.read_text(encoding="utf-8") == content:
        print("Department hook already installed")
        return
    target.parent.mkdir(parents=True, exist_ok=True)
    with target.open("x", encoding="utf-8", newline="\n") as out:
        out.write(content)
    target.chmod(0o755)
    print("Installed", target)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action", required=True)
    sub.add_parser("install-hook")
    sub.add_parser("start").add_argument("area", nargs="?", choices=sorted(AREAS))
    make = sub.add_parser("draft")
    make.add_argument("slug")
    make.add_argument("--lead", required=True, choices=sorted(AREAS))
    for cmd in (make, sub.add_parser("check")):
        cmd.add_argument("--staged", action="store_true", help="read only the index and committed work")
    args = parser.parse_args()
    if args.action == "install-hook":
        install_hook()
        return 0
    head = git("rev-parse", "HEAD").strip()
    print("Possession", git("branch", "--show-current").strip() or "detached", head[:10])
    latest, reviews = history(getattr(args, "area", None), args.action == "start")
    base = latest or head
    if args.action == "start":
        due = [a for a in sorted(AREAS) if (date.today() - reviews.get(a, BASELINE)).days >= REVIEW_DAYS]
        print("Full review due every", REVIEW_DAYS, "days. Due now", ", ".join(due) or "none")
        if args.area:
            print("Read", brief(args.area))
        print("Read STATUS.md, docs/departments/README.md and docs/engineering/workflow.md")
    staged = getattr(args, "staged", False)
    touched, changes, notes, errors = inspect(base, staged)
    print("Since", base[:10], "through", "index" if staged else "working tree")
    for area, files in sorted(touched.items()):
        print(f"  {area} ({len(files)})", ", ".join(sorted(files)[:4]))
    if args.action == "draft":
        if errors:
            raise ValueError("\n".join(errors))
        draft(args.slug, args.lead, base, touched, changes)
        return 0
    covered = set()
    for path, (revision, rows, _) in notes.items():
        print("Pending", path)
        if revision != base:
            errors.append(f"{path} has a different base. Reconcile intervening work before closing.")
        covered.update(rows)
        for key, mode in rows.items():
            if mode != "reviewed" and (mode == "updated") != (brief(key) in changes):
                errors.append(f"{path} check {key} disposition against {brief(key)}")
    if touched and not any(p.startswith(LOG) for p in changes):
        errors.append("Missing handover. Run python -B tools/departments.py draft short-name --lead AREA")
    if notes or not any(p.startswith(LOG) for p in changes):
        for key in sorted(set(touched) - covered):
            errors.append("Missing department review " + key)
    for message in errors:
        print("Open:", message)
    if args.action == "start":
        if not changes:
            print("No outstanding tracked work or new sources.")
        return 0
    print("INCOMPLETE" if errors else "PASS (record and ownership checks only)")
    return int(bool(errors))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, TypeError) as exc:
        sys.exit(f"Department check failed ({exc})")
