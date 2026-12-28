#!/usr/bin/env python3
from __future__ import annotations

import hashlib
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PATCH = ROOT / ".github/actions/schedutil-sultan/patches/0001-linux6.12-schedutil-sultan.patch"
PATCH_SHA256 = "0c6169e9ab0b427aed1093d429724a39931df95bfc2386a7df52078e12dba5fa"


class SchedutilSultan(unittest.TestCase):
    def test_reviewed_patch_touches_only_schedutil(self):
        raw = PATCH.read_bytes()
        self.assertEqual(hashlib.sha256(raw).hexdigest(), PATCH_SHA256)
        text = raw.decode()
        self.assertIn("sugov_should_rate_limit", text)
        self.assertIn("tunables->rate_limit_us = 2000;", text)
        self.assertNotIn("/lib/modules", text)
        paths = {line[6:] for line in text.splitlines() if line.startswith("--- a/")}
        self.assertEqual(paths, {"kernel/sched/cpufreq_schedutil.c"})

    def test_fail_closed_apply_and_opt_in_wiring(self):
        script = (ROOT / ".github/scripts/schedutil_sultan_apply.sh").read_text()
        self.assertIn('git apply --check "$PATCH"', script)
        self.assertIn('git apply "$PATCH"', script)
        self.assertNotIn("|| true", script)
        self.assertNotIn("patch -p", script)
        action = (ROOT / ".github/actions/schedutil-sultan/action.yml").read_text()
        self.assertIn("sha256sum", action)
        self.assertIn("schedutil_sultan_apply.sh", action)
        build = (ROOT / ".github/workflows/build.yml").read_text()
        self.assertIn("uses: ./.github/actions/schedutil-sultan", build)
        # Opt-in token, also on for 'All', and 6.12 only.
        self.assertIn("contains(inputs.feature_set, 'SCHEDUTIL')", build)
        step = build[build.index("- name: Apply Sultan schedutil optimizations"):]
        step = step[:step.index("- name: ", 10)]
        self.assertIn("inputs.version == 'android16-6.12'", step)

    def test_apply_rejects_non_612_before_touching_tree(self):
        with tempfile.TemporaryDirectory() as td:
            tree = Path(td)
            (tree / "kernel" / "sched").mkdir(parents=True)
            (tree / "kernel" / "sched" / "cpufreq_schedutil.c").write_text("unchanged\n")
            (tree / "Makefile").write_text("VERSION = 6\nPATCHLEVEL = 18\n")
            proc = subprocess.run(
                ["bash", str(ROOT / ".github/scripts/schedutil_sultan_apply.sh"), str(tree), str(PATCH)],
                text=True, capture_output=True, env=dict(os.environ),
            )
            self.assertNotEqual(proc.returncode, 0)
            self.assertIn("wired for Linux 6.12 only", proc.stderr)
            self.assertEqual((tree / "kernel" / "sched" / "cpufreq_schedutil.c").read_text(), "unchanged\n")


if __name__ == "__main__":
    unittest.main()
