#!/usr/bin/env bash
# Compile small early-boot vendor modules, offline only. No device actions.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="$ROOT/op15-vendor-probe"
KERNEL="$ROOT/kernel"
PKG="$KERNEL/op15_vendor_probe"
PIN=d56830f69fa7cdda22716d65c8a7c89848938cf2
BASE="https://raw.githubusercontent.com/OnePlusOSS/android_kernel_oneplus_sm8850/$PIN"
mkdir -p "$OUT" "$PKG"
printf 'OFFLINE ONLY. Do not flash or load these modules.\nOnePlus source: CPH2749_16.0.10.601(EX01)\nPin: %s\n' "$PIN" > "$OUT/STATUS.txt"
cd "$KERNEL"
git -C common rev-parse HEAD > "$OUT/common-head.txt"
printf '%s\n' "$KERNEL_SOURCE_COMMIT" > "$OUT/common-upstream-pin.txt"
test "$KERNEL_SOURCE_COMMIT" = 3f64345c5c3bf8856c439626106c431ac24b4454
test -s "$ROOT/op15-abi-evidence/Module.symvers"
test -s "$ROOT/kernel-final.config"
grep -qx CONFIG_MODVERSIONS=y "$ROOT/kernel-final.config"
grep -qx CONFIG_ARM64_4K_PAGES=y "$ROOT/kernel-final.config"
cp "$ROOT/op15-abi-evidence/Module.symvers" "$OUT/"
cp "$ROOT/kernel-final.config" "$OUT/"
# Verify each downloaded GPL source file against the inventory's pinned Git blob.
fetch() {
  local path="$1" expected="$2" name
  name="$(basename "$path")"
  curl --fail --silent --show-error --location --retry 3 "$BASE/$path" --output "$PKG/$name"
  test "$(git hash-object "$PKG/$name")" = "$expected"
  printf '%s\t%s\n' "$expected" "$path" >> "$OUT/source-blobs.tsv"
}
fetch drivers/power/reset/qcom-reboot-reason.c 697cfcfe6e2365b6b9c95b6a30c3c944aa6f9dd8
fetch drivers/dma-buf/heaps/deferred-free-helper.c af348df9d5154315f1744b899218b746cfe8aece
fetch drivers/dma-buf/heaps/deferred-free-helper.h 11940328ce3f14500c684bc1d97696f6af2b6c6d
fetch drivers/mailbox/qcom-ipcc.c 8a106eccad5eda305c704bda118c48216067d577

# Linux 6.18 has a void platform_driver.remove callback; remove_new was
# the transitional alias. Preserve the original blob verification above,
# apply only the confirmed API rename, and archive the exact source diff.
cp "$PKG/qcom-ipcc.c" "$OUT/qcom-ipcc.original.c"
python3 - "$PKG/qcom-ipcc.c" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
s = p.read_text()
old = ".remove_new = qcom_ipcc_remove,"
new = ".remove = qcom_ipcc_remove,"
assert s.count(old) == 1 and s.count(new) == 0
assert "static void qcom_ipcc_remove(struct platform_device *pdev)" in s
p.write_text(s.replace(old, new, 1))
PY
diff_rc=0
diff -u --label a/drivers/mailbox/qcom-ipcc.c --label b/drivers/mailbox/qcom-ipcc.c \
  "$OUT/qcom-ipcc.original.c" "$PKG/qcom-ipcc.c" > "$OUT/qcom-ipcc-6.18.patch" || diff_rc=$?
test "$diff_rc" = 1
sha256sum "$PKG/qcom-ipcc.c" > "$OUT/qcom-ipcc-patched.sha256"

# A control proves that external module compilation itself works.
cat > "$PKG/probe-control.c" <<'EOF'
// SPDX-License-Identifier: GPL-2.0-only
#include <linux/init.h>
#include <linux/module.h>
static int __init probe_init(void) { return 0; }
static void __exit probe_exit(void) {}
module_init(probe_init);
module_exit(probe_exit);
MODULE_LICENSE("GPL");
EOF
cat > "$PKG/BUILD.bazel" <<'EOF'
load("//build/kernel/kleaf:kernel.bzl", "ddk_module")

ddk_module(
    name = "control",
    srcs = ["probe-control.c"],
    out = "probe-control.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "reboot_reason",
    srcs = ["qcom-reboot-reason.c"],
    out = "qcom-reboot-reason.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "deferred_free",
    srcs = ["deferred-free-helper.c", "deferred-free-helper.h"],
    out = "deferred-free-helper.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "ipcc",
    srcs = ["qcom-ipcc.c"],
    out = "qcom-ipcc.ko",
    kernel_build = "//common:kernel_aarch64",
)
EOF
cp "$PKG/BUILD.bazel" "$OUT/"
cp "$PKG/probe-control.c" "$OUT/"
printf 'target\tbuild_rc\tabi_rc\n' > "$OUT/results.tsv"
failed=0
for entry in control:probe-control reboot_reason:qcom-reboot-reason deferred_free:deferred-free-helper ipcc:qcom-ipcc; do
  target="$(echo "$entry" | cut -d: -f1)"
  mod="$(echo "$entry" | cut -d: -f2)"
  rc=0
  abi_rc=not_run
  tools/bazel build --config=fast --disk_cache=/home/runner/.cache/bazel \
    --verbose_failures "//op15_vendor_probe:$target" 2>&1 | tee "$OUT/$target-build.log" || rc=$?
  if [[ "$rc" == 0 ]]; then
    ko="$(find -L bazel-bin/op15_vendor_probe -type f -name "$mod.ko" -print -quit || true)"
    if [[ -n "$ko" && -s "$ko" ]]; then
      cp "$ko" "$OUT/$mod.ko"
      abi_rc=0
      python3 "$ROOT/.github/scripts/op15-probe-abi.py" "$OUT/$mod.ko" "$OUT/Module.symvers" \
        > "$OUT/$target-abi.json" 2> "$OUT/$target-abi.stderr" || abi_rc=$?
    else
      rc=99
    fi
  fi
  printf '%s\t%s\t%s\n' "$target" "$rc" "$abi_rc" | tee -a "$OUT/results.tsv"
  if [[ "$rc" != 0 || "$abi_rc" != 0 ]]; then failed=1; fi
done
# Check the kernel symbol version table was not changed during external builds.
cmp "$OUT/Module.symvers" "$KERNEL/bazel-bin/common/kernel_aarch64/Module.symvers"
(cd "$OUT" && find . -maxdepth 1 -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS)
cat "$OUT/results.tsv"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  {
    echo '### OP15 6.18 offline vendor probes'
    echo 'Source, compiler and symbol versions only. NOT permission to boot or flash.'
    echo '~~~'
    cat "$OUT/results.tsv"
    echo '~~~'
  } >> "$GITHUB_STEP_SUMMARY"
fi
exit "$failed"
