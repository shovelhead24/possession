"""Run with python -B tools/tests/test_departments.py. Uses only disposable Git repositories."""
from datetime import date, timedelta
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from project_audit import AREAS


class Sessions(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
        self.env.update(GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull)
        self.git("init", "-q", "-b", "main")
        self.git("config", "user.name", "Test")
        self.git("config", "user.email", "test@example.invalid")
        for path in ("tools/departments.py", "tools/project_audit.py", "tools/hooks/pre-commit"):
            (self.root / path).parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(ROOT / path, self.root / path)
        for area in AREAS:
            self.write(f"docs/departments/{area}.md",
                       "# Brief\n## Current evidence\n## Interfaces\n## Next acceptance check\n## Maintenance\n")
        self.register = "docs/departments/world-files.json"
        self.write(self.register, json.dumps({"a.gd": "world", "b.gd": "physics"}))
        self.write("game/world/a.gd", "first")
        self.write("game/world/b.gd", "second")
        self.write("game/.godot/cache", "cached")
        self.commit("baseline")

    def write(self, name, data):
        file = self.root / name
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(data, encoding="utf-8")
        return file

    def command(self, *args, ok=True):
        result = subprocess.run(args, cwd=self.root, env=self.env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, encoding="utf-8", errors="replace", timeout=45)
        self.assertEqual(result.returncode == 0, ok, result.stdout)
        return result.stdout

    def git(self, *args, **kwargs):
        return self.command("git", *args, **kwargs)

    def cli(self, *args, **kwargs):
        return self.command(sys.executable, "-B", "tools/departments.py", *args, **kwargs)

    def commit(self, message):
        self.git("add", "--all")
        self.git("commit", "-q", "-m", message)

    def note(self, slug="example", full=False):
        self.cli("draft", slug, "--lead", "world")
        path = next(self.root.glob("docs/handovers/*-" + slug + ".md"))
        body = path.read_text(encoding="utf-8").replace("TODO", "Recorded")
        if full:
            body = body.replace("world | checked", "world | reviewed")
        return self.write(path, body)

    def test_checkpoint_index_and_resume(self):
        self.write("game/world/a.gd", "changed")
        self.assertIn("Missing department review world", self.cli("check", ok=False))
        self.note(full=True)
        self.git("add", "game/world/a.gd")
        self.assertIn("Missing handover", self.cli("check", "--staged", ok=False))
        self.git("add", "docs/handovers")
        self.write("game/world/b.gd", "unstaged")
        self.cli("check", "--staged")
        self.assertIn("Missing department review physics", self.cli("check", ok=False))
        self.git("commit", "-qm", "closed")
        self.assertIn("example.md", self.cli("start", "world"))
        self.commit("checkpoint")
        self.assertIn("Missing department review physics", self.cli("check", "--staged", ok=False))
        second = self.note("second")
        self.cli("check")
        self.commit("close checkpoint")
        self.cli("check")
        self.assertIn("second.md", self.cli("start", "physics"))
        second.write_text("changed history", encoding="utf-8")
        self.assertIn("Preserve published records", self.cli("check", ok=False))

    def test_transfer_and_untracked_source(self):
        self.write("game/world/new space.gd", "new")
        self.assertIn("Unowned source new space.gd", self.cli("check", ok=False))
        (self.root / "game/world/a.gd").unlink()
        self.assertIn("Stale ownership a.gd", self.cli("check", ok=False))
        self.write(self.register, json.dumps({"new space.gd": "ui", "b.gd": "combat"}))
        report = self.cli("check", ok=False)
        for area in ("architecture", "ui", "physics", "combat", "world"):
            self.assertIn("Missing department review " + area, report)
        self.note()
        self.cli("check")

    def test_metadata_and_review(self):
        self.write("game/.godot/cache", "refreshed")
        self.write("game/world/a.gd.uid", "metadata")
        self.cli("check")
        self.git("add", "game/world/a.gd.uid")
        self.assertIn("Missing department review architecture", self.cli("check", "--staged", ok=False))
        path = self.note(full=True)
        old = date.today() - timedelta(days=31)
        path.rename(path.with_name(str(old) + "-example.md"))
        self.commit("old review")
        line = next(s for s in self.cli("start").splitlines() if s.startswith("Full review"))
        self.assertIn("world", line)
        self.write("game/world/a.gd", "newer")
        self.note("fresh", full=True)
        self.commit("refresh")
        line = next(s for s in self.cli("start").splitlines() if s.startswith("Full review"))
        self.assertNotIn("world", line)

    def test_hook_and_incomplete_notes(self):
        self.cli("install-hook")
        self.cli("install-hook")
        self.write("game/world/a.gd", "change")
        self.commit("checkpoint")
        self.cli("draft", "test", "--lead", "world")
        self.git("add", "docs/handovers")
        self.assertIn("TODO", self.git("commit", "-m", "incomplete", ok=False))
        path = next(self.root.glob("docs/handovers/*.md"))
        self.write(path, path.read_text(encoding="utf-8").replace("TODO", "Recorded"))
        self.commit("complete")
        self.cli("check")

    def test_existing_hook_and_duplicate_draft(self):
        hook = self.write(".git/hooks/pre-commit", "existing")
        self.cli("install-hook", ok=False)
        self.assertEqual(hook.read_text(), "existing")
        self.git("config", "core.hooksPath", "custom")
        self.assertIn("custom", self.cli("install-hook", ok=False))
        path = self.note()
        body = path.read_text(encoding="utf-8")
        self.cli("draft", "example", "--lead", "world", ok=False)
        self.assertEqual(path.read_text(encoding="utf-8"), body)
        self.write("docs/departments/world.md", "brief erased")
        self.assertIn("Incomplete brief", self.cli("check", ok=False))


if __name__ == "__main__":
    unittest.main(verbosity=2)
