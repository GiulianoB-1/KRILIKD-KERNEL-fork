#!/usr/bin/env python3
from __future__ import annotations

import hashlib
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PATCH = ROOT / ".github/actions/fair-sultan/patches/0001-linux6.12-fair-sultan.patch"
PATCH_SHA256 = "e55979b42f0bac7e4481c24183ff5319e044aaf97a63be02ea6a085e92238e2a"


class FairSultan(unittest.TestCase):
    def test_reviewed_patch_touches_only_fair_and_pelt(self):
        raw = PATCH.read_bytes()
        self.assertEqual(hashlib.sha256(raw).hexdigest(), PATCH_SHA256)
        text = raw.decode()
        self.assertIn("#define LOAD_AVG_PERIOD 16", text)
        self.assertIn("#define LOAD_AVG_MAX 24130", text)
        self.assertNotIn("/lib/modules", text)
        paths = {line[6:] for line in text.splitlines() if line.startswith("--- a/")}
        self.assertEqual(paths, {"kernel/sched/fair.c", "kernel/sched/sched-pelt.h"})

    def test_fail_closed_apply_and_wiring(self):
        script = (ROOT / ".github/scripts/fair_sultan_apply.sh").read_text()
        self.assertIn('git apply --check "$PATCH"', script)
        self.assertIn('git apply "$PATCH"', script)
        self.assertNotIn("|| true", script)
        self.assertNotIn("patch -p", script)
        action = (ROOT / ".github/actions/fair-sultan/action.yml").read_text()
        self.assertIn("sha256sum", action)
        self.assertIn("fair_sultan_apply.sh", action)
        build = (ROOT / ".github/workflows/build.yml").read_text()
        self.assertIn("uses: ./.github/actions/fair-sultan", build)
        self.assertIn("contains(inputs.feature_set, 'FAIR')", build)
        step = build[build.index("- name: Apply Sultan sched/fair"):]
        step = step[:step.index("- name: ", 10)]
        self.assertIn("inputs.version == 'android16-6.12'", step)

    def test_apply_rejects_non_612_before_touching_tree(self):
        with tempfile.TemporaryDirectory() as td:
            tree = Path(td)
            (tree / "kernel" / "sched").mkdir(parents=True)
            (tree / "kernel" / "sched" / "fair.c").write_text("unchanged\n")
            (tree / "kernel" / "sched" / "sched-pelt.h").write_text("#define LOAD_AVG_PERIOD 32\n")
            (tree / "Makefile").write_text("VERSION = 6\nPATCHLEVEL = 18\n")
            proc = subprocess.run(
                ["bash", str(ROOT / ".github/scripts/fair_sultan_apply.sh"), str(tree), str(PATCH)],
                text=True, capture_output=True, env=dict(os.environ),
            )
            self.assertNotEqual(proc.returncode, 0)
            self.assertIn("wired for Linux 6.12 only", proc.stderr)
            self.assertEqual((tree / "kernel" / "sched" / "fair.c").read_text(), "unchanged\n")


if __name__ == "__main__":
    unittest.main()
