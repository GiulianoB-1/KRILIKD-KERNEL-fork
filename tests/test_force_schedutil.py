#!/usr/bin/env python3
from __future__ import annotations

import hashlib
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PATCH = ROOT / ".github/actions/force-schedutil/patches/0001-linux6.12-force-schedutil.patch"
PATCH_SHA256 = "ce7a02f218a88f4e3223d3699cc9801753486681fe7550bbf07192910c90429f"


class ForceSchedutil(unittest.TestCase):
    def test_reviewed_patch_touches_only_cpufreq(self):
        raw = PATCH.read_bytes()
        self.assertEqual(hashlib.sha256(raw).hexdigest(), PATCH_SHA256)
        text = raw.decode()
        self.assertIn('strcpy(str_governor, "schedutil")', text)
        self.assertNotIn("/lib/modules", text)
        paths = {line[6:] for line in text.splitlines() if line.startswith("--- a/")}
        self.assertEqual(paths, {"drivers/cpufreq/cpufreq.c"})

    def test_is_opt_in_not_implied_by_all(self):
        build = (ROOT / ".github/workflows/build.yml").read_text()
        self.assertIn("uses: ./.github/actions/force-schedutil", build)
        step = build[build.index("- name: Apply force-schedutil"):]
        step = step[:step.index("- name: ", 10)]
        if_line = next(l for l in step.splitlines() if l.strip().startswith("if:"))
        self.assertIn("contains(inputs.feature_set, 'FORCESU')", if_line)
        # The gating expression must NOT be implied by feature_set == 'All': opt-in only.
        self.assertNotIn("== 'All'", if_line)
        self.assertIn("inputs.version == 'android16-6.12'", if_line)

    def test_fail_closed_apply(self):
        script = (ROOT / ".github/scripts/force_schedutil_apply.sh").read_text()
        self.assertIn('git apply --check "$PATCH"', script)
        self.assertIn('git apply "$PATCH"', script)
        self.assertNotIn("|| true", script)
        self.assertNotIn("patch -p", script)
        with tempfile.TemporaryDirectory() as td:
            tree = Path(td)
            (tree / "drivers" / "cpufreq").mkdir(parents=True)
            (tree / "drivers" / "cpufreq" / "cpufreq.c").write_text("unchanged\n")
            (tree / "Makefile").write_text("VERSION = 6\nPATCHLEVEL = 18\n")
            proc = subprocess.run(
                ["bash", str(ROOT / ".github/scripts/force_schedutil_apply.sh"), str(tree), str(PATCH)],
                text=True, capture_output=True, env=dict(os.environ),
            )
            self.assertNotEqual(proc.returncode, 0)
            self.assertIn("wired for Linux 6.12 only", proc.stderr)
            self.assertEqual((tree / "drivers" / "cpufreq" / "cpufreq.c").read_text(), "unchanged\n")


if __name__ == "__main__":
    unittest.main()
