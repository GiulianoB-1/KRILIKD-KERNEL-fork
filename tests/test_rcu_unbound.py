#!/usr/bin/env python3
from __future__ import annotations

import hashlib
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PATCH = ROOT / ".github/actions/rcu-unbound/patches/0001-linux6.12-rcu-unbound.patch"
PATCH_SHA256 = "fc9816990d8b9f85a388f7bfd80c16fc3171b819d47c27c39c05b9a032847927"


class RcuUnbound(unittest.TestCase):
    def test_reviewed_patch_touches_only_tree_c(self):
        raw = PATCH.read_bytes()
        self.assertEqual(hashlib.sha256(raw).hexdigest(), PATCH_SHA256)
        text = raw.decode()
        self.assertIn("WQ_MEM_RECLAIM | WQ_UNBOUND", text)
        self.assertNotIn("/lib/modules", text)
        paths = {line[6:] for line in text.splitlines() if line.startswith("--- a/")}
        self.assertEqual(paths, {"kernel/rcu/tree.c"})

    def test_fail_closed_apply_and_wiring(self):
        script = (ROOT / ".github/scripts/rcu_unbound_apply.sh").read_text()
        self.assertIn('git apply --check "$PATCH"', script)
        self.assertIn('git apply "$PATCH"', script)
        self.assertNotIn("|| true", script)
        self.assertNotIn("patch -p", script)
        action = (ROOT / ".github/actions/rcu-unbound/action.yml").read_text()
        self.assertIn("sha256sum", action)
        self.assertIn("rcu_unbound_apply.sh", action)
        build = (ROOT / ".github/workflows/build.yml").read_text()
        self.assertIn("uses: ./.github/actions/rcu-unbound", build)
        self.assertIn("inputs.version == 'android16-6.12'", build)

    def test_apply_rejects_non_612_before_touching_tree(self):
        with tempfile.TemporaryDirectory() as td:
            tree = Path(td)
            (tree / "kernel" / "rcu").mkdir(parents=True)
            (tree / "kernel" / "rcu" / "tree.c").write_text("unchanged\n")
            (tree / "Makefile").write_text("VERSION = 6\nPATCHLEVEL = 18\n")
            proc = subprocess.run(
                ["bash", str(ROOT / ".github/scripts/rcu_unbound_apply.sh"), str(tree), str(PATCH)],
                text=True, capture_output=True, env=dict(os.environ),
            )
            self.assertNotEqual(proc.returncode, 0)
            self.assertIn("wired for Linux 6.12 only", proc.stderr)
            self.assertEqual((tree / "kernel" / "rcu" / "tree.c").read_text(), "unchanged\n")


if __name__ == "__main__":
    unittest.main()
