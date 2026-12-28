#!/usr/bin/env python3
from __future__ import annotations

import hashlib
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PATCH = ROOT / ".github/actions/kernfs-stackbuf/patches/0001-linux6.12-kernfs-stackbuf.patch"
PATCH_SHA256 = "735292e8b3d9983d26570d62e5402fe2d88fa90a85573d0b97e9be1c3188ad3f"


class KernfsStackbuf(unittest.TestCase):
    def test_reviewed_patch_touches_only_kernfs(self):
        raw = PATCH.read_bytes()
        self.assertEqual(hashlib.sha256(raw).hexdigest(), PATCH_SHA256)
        text = raw.decode()
        self.assertIn("char buf_onstack[SZ_64]", text)
        self.assertIn("#include <linux/sizes.h>", text)
        self.assertIn("else if (buf != buf_onstack)", text)
        self.assertNotIn("/lib/modules", text)
        paths = {line[6:] for line in text.splitlines() if line.startswith("--- a/")}
        self.assertEqual(paths, {"fs/kernfs/file.c"})

    def test_fail_closed_apply_and_wiring(self):
        script = (ROOT / ".github/scripts/kernfs_stackbuf_apply.sh").read_text()
        self.assertIn('git apply --check "$PATCH"', script)
        self.assertIn('git apply "$PATCH"', script)
        self.assertNotIn("|| true", script)
        self.assertNotIn("patch -p", script)
        action = (ROOT / ".github/actions/kernfs-stackbuf/action.yml").read_text()
        self.assertIn("sha256sum", action)
        self.assertIn("kernfs_stackbuf_apply.sh", action)
        build = (ROOT / ".github/workflows/build.yml").read_text()
        self.assertIn("uses: ./.github/actions/kernfs-stackbuf", build)
        self.assertIn("inputs.version == 'android16-6.12'", build)

    def test_apply_rejects_non_612_before_touching_tree(self):
        with tempfile.TemporaryDirectory() as td:
            tree = Path(td)
            (tree / "fs" / "kernfs").mkdir(parents=True)
            (tree / "fs" / "kernfs" / "file.c").write_text("unchanged\n")
            (tree / "Makefile").write_text("VERSION = 6\nPATCHLEVEL = 18\n")
            proc = subprocess.run(
                ["bash", str(ROOT / ".github/scripts/kernfs_stackbuf_apply.sh"), str(tree), str(PATCH)],
                text=True, capture_output=True, env=dict(os.environ),
            )
            self.assertNotEqual(proc.returncode, 0)
            self.assertIn("wired for Linux 6.12 only", proc.stderr)
            self.assertEqual((tree / "fs" / "kernfs" / "file.c").read_text(), "unchanged\n")


if __name__ == "__main__":
    unittest.main()
