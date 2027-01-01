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

# Phase 5 independent vendor driver batch.
fetch drivers/soc/qcom/cmd-db.c ce6f603901b5b177a3e964a1bf47054f82a002f2
fetch drivers/hwspinlock/qcom_hwspinlock.c 0d36e3f32ebfb88b9b930bd97cf90fdb3121a73a
fetch drivers/interconnect/icc-clk.c f788db15cd76a9917984c17629b3dacfa1ca8d4a
fetch drivers/interconnect/qcom/icc-debug.c a4bd46bb2f7102746d11c9615f5e3e632aca59d2
fetch drivers/soc/qcom/qcom_sdei.c 15646529ab5eae54fbf76d9a1c53ef781c274daa
fetch drivers/soc/qcom/qcom_cpucp.c 0295df7cccbad6ff4a63c6657103deabcd885b57
fetch drivers/soc/qcom/qcom_dynamic_ramoops.c 5ed8764c399e6baa40385bcc076bbad95381032f
fetch drivers/rtc/rtc-pm8xxx.c 75aef224291dc84d75af7bd529b47f22fa97fef3
fetch drivers/crypto/qcom-rng.c 09419e79e34c6bf7f3a507f64c3970cb4d25a2c1
fetch drivers/clk/clk-scmi.c d86a02563f6c8c329a820748dd0966ba2bc0992e
fetch drivers/soc/qcom/cpu_phys_log_map.c 8fc0841bea3483fa48003c2221fa849367891e57
fetch drivers/nvmem/qcom-spmi-sdam.c 9aa8f42faa4c93532cf8c70ea992a4fbb005d006

# Phase 5: repeat the already-verified 6.18 platform callback rename only
# on two other drivers that use the identical void callback signature.
port_remove() {
  local path="$1" callback="$2" name diff_rc=0
  name="$(basename "$path")"
  cp "$PKG/$name" "$OUT/$name.original.c"
  python3 - "$PKG/$name" "$callback" <<'PY'
from pathlib import Path
import re
import sys
p = Path(sys.argv[1])
callback = sys.argv[2]
s = p.read_text()
assert f"static void {callback}(struct platform_device *pdev)" in s
pattern = r"\.remove_new(?=\s*=\s*" + re.escape(callback) + r"\s*,)"
s, count = re.subn(pattern, ".remove", s)
assert count == 1
p.write_text(s)
PY
  diff -u --label "a/$path" --label "b/$path" "$OUT/$name.original.c" "$PKG/$name" > "$OUT/$name-6.18.patch" || diff_rc=$?
  test "$diff_rc" = 1
  sha256sum "$PKG/$name" >> "$OUT/phase5-patched.sha256"
}
port_remove drivers/rtc/rtc-pm8xxx.c pm8xxx_remove
port_remove drivers/crypto/qcom-rng.c qcom_rng_remove

# Phase 5b: use the actual 6.18 internal headers (never the 6.12 copies).
# Explicit DDK srcs bring these files into the sandbox. Also prove they match
# the working kernel tree, in case an applied patch changed them.
for h in drivers/hwspinlock/hwspinlock_internal.h drivers/interconnect/internal.h; do
  mkdir -p "$PKG/$(dirname "$h")"
  git -C common show "$KERNEL_SOURCE_COMMIT:$h" > "$PKG/$h"
  cmp "$PKG/$h" "$KERNEL/common/$h"
  printf '%s\t%s\n' "$(git hash-object "$PKG/$h")" "$h" >> "$OUT/6.18-private-header-blobs.tsv"
done

# These OEM functions already have real definitions in the pinned drivers.
# Add matching prototypes, not stub implementations or disabled diagnostics.
cat > "$PKG/op15_vendor_decls.h" <<'EOF'
// SPDX-License-Identifier: GPL-2.0-only
#ifndef OP15_VENDOR_DECLS_H
#define OP15_VENDOR_DECLS_H
#include <linux/types.h>
struct icc_provider;
bool cmd_db_is_standalone(void);
int qcom_sdei_shared_reset(void);
int cpu_logical_to_phys(int cpu);
int qcom_icc_debug_register(struct icc_provider *provider);
int qcom_icc_debug_unregister(struct icc_provider *provider);
#endif
EOF
cp "$PKG/op15_vendor_decls.h" "$OUT/"
python3 - "$PKG" "$OUT" <<'PY'
from pathlib import Path
import difflib
import sys

pkg, out = map(Path, sys.argv[1:3])
edits = {
    "cmd-db.c": ("#include <soc/qcom/cmd-db.h>", ["bool cmd_db_is_standalone(void)"]),
    "qcom_sdei.c": ("#include <uapi/linux/psci.h>", ["int qcom_sdei_shared_reset(void)"]),
    "cpu_phys_log_map.c": ("#include <linux/of.h>", ["int cpu_logical_to_phys(int cpu)"]),
    "icc-debug.c": ('#include "drivers/interconnect/internal.h"', [
        "int qcom_icc_debug_register(struct icc_provider *provider)",
        "int qcom_icc_debug_unregister(struct icc_provider *provider)",
    ]),
}
for name, (anchor, signatures) in edits.items():
    p = pkg / name
    original = p.read_text()
    assert original.count(anchor) == 1
    for signature in signatures:
        assert original.count(signature) == 1, (name, signature)
    patched = original.replace(anchor, anchor + '\n#include "op15_vendor_decls.h"', 1)
    p.write_text(patched)
    diff = "".join(difflib.unified_diff(
        original.splitlines(keepends=True), patched.splitlines(keepends=True),
        fromfile="a/" + name, tofile="b/" + name,
    ))
    (out / (name + ".phase5b.patch")).write_text(diff)
PY

# Command DB exists in the common Kconfig but is disabled in the GKI config.
# Enable it as a module ONLY in the DDK target's isolated config. The real
# kernel build and its Module.symvers must remain unchanged.
grep -qx '# CONFIG_QCOM_COMMAND_DB is not set' "$ROOT/kernel-final.config"
printf '%s\n' 'CONFIG_QCOM_COMMAND_DB=m' > "$PKG/cmd_db.defconfig"
cp "$PKG/cmd_db.defconfig" "$OUT/"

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

ddk_module(
    name = "cmd_db",
    srcs = ["cmd-db.c", "op15_vendor_decls.h"],
    defconfig = "cmd_db.defconfig",
    out = "cmd-db.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "hwspinlock",
    srcs = ["qcom_hwspinlock.c", "drivers/hwspinlock/hwspinlock_internal.h"],
    out = "qcom_hwspinlock.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "icc_clk",
    srcs = ["icc-clk.c"],
    out = "icc-clk.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "icc_debug",
    srcs = ["icc-debug.c", "drivers/interconnect/internal.h", "op15_vendor_decls.h"],
    out = "icc-debug.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "sdei",
    srcs = ["qcom_sdei.c", "op15_vendor_decls.h"],
    out = "qcom_sdei.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "cpucp",
    srcs = ["qcom_cpucp.c"],
    out = "qcom_cpucp.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "ramoops",
    srcs = ["qcom_dynamic_ramoops.c"],
    out = "qcom_dynamic_ramoops.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "rtc",
    srcs = ["rtc-pm8xxx.c"],
    out = "rtc-pm8xxx.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "rng",
    srcs = ["qcom-rng.c"],
    out = "qcom-rng.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "scmi_clk",
    srcs = ["clk-scmi.c"],
    out = "clk-scmi.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "cpu_phys_map",
    srcs = ["cpu_phys_log_map.c", "op15_vendor_decls.h"],
    out = "cpu_phys_log_map.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "nvmem_sdam",
    srcs = ["qcom-spmi-sdam.c"],
    out = "nvmem_qcom-spmi-sdam.ko",
    kernel_build = "//common:kernel_aarch64",
)
EOF
cp "$PKG/BUILD.bazel" "$OUT/"
cp "$PKG/probe-control.c" "$OUT/"
printf 'target\tbuild_rc\tabi_rc\n' > "$OUT/results.tsv"
failed=0
for entry in control:probe-control reboot_reason:qcom-reboot-reason deferred_free:deferred-free-helper ipcc:qcom-ipcc cmd_db:cmd-db hwspinlock:qcom_hwspinlock icc_clk:icc-clk icc_debug:icc-debug sdei:qcom_sdei cpucp:qcom_cpucp ramoops:qcom_dynamic_ramoops rtc:rtc-pm8xxx rng:qcom-rng scmi_clk:clk-scmi cpu_phys_map:cpu_phys_log_map nvmem_sdam:nvmem_qcom-spmi-sdam; do
  target="$(echo "$entry" | cut -d: -f1)"
  mod="$(echo "$entry" | cut -d: -f2)"
  rc=0
  abi_rc=not_run
  tools/bazel build --config=fast --disk_cache=/home/runner/.cache/bazel \
    --verbose_failures "//op15_vendor_probe:$target" 2>&1 | tee "$OUT/$target-build.log" || rc=$?
  if [[ "$rc" == 0 ]]; then
    ko="bazel-bin/op15_vendor_probe/$target/$mod.ko"
    if [[ -n "$ko" && -s "$ko" ]]; then
      cp "$ko" "$OUT/$mod.ko"
      # Retain each newly built export/CRC table for the later dependency graph.
      exports="bazel-bin/op15_vendor_probe/$target/${target}_Module.symvers"
      if [[ -f "$exports" ]]; then cp "$exports" "$OUT/$target-exports.symvers"; fi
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
# Phase 6 retains the full Phase 5b regression and adds dependent modules.
if [[ "$failed" == 0 ]]; then
  bash "$ROOT/.github/scripts/op15-phase6-probe.sh" || failed=1
else
  printf "%s\n" "Phase 6 blocked by Phase 5b regression." > "$OUT/phase6-status.txt"
fi
# Phase 7a: retain the full Phase 6c regression and add foundations.
if [[ "$failed" == 0 ]]; then
  bash "$ROOT/.github/scripts/op15-phase7-probe.sh" || failed=1
else
  printf "%s\n" "Phase 7a blocked by a prior regression." > "$OUT/phase7-status.txt"
fi
# Phase 8a: provider dependencies from all preceding validated probes.
if [[ "$failed" == 0 ]]; then
  bash "$ROOT/.github/scripts/op15-phase8-probe.sh" || failed=1
else
  printf "%s\n" "Phase 8a blocked by a prior regression." > "$OUT/phase8-status.txt"
fi
# Phase 9a: only run after the full Phase 8c regression.
if [[ "$failed" == 0 ]]; then
  bash "$ROOT/.github/scripts/op15-phase9-probe.sh" || failed=1
else
  printf '%s\n' "Phase 9 blocked by a prior regression." > "$OUT/phase9-status.txt"
fi
# Phase 10a: SCM provider after all preceding offline regression gates.
if [[ "$failed" == 0 ]]; then
  bash "$ROOT/.github/scripts/op15-phase10-probe.sh" || failed=1
else
  printf '%s\n' "Phase 10 blocked by a prior regression." > "$OUT/phase10-status.txt"
fi
# Phase 11a: downstream SCM and additional foundation providers.
if [[ "$failed" == 0 ]]; then
  bash "$ROOT/.github/scripts/op15-phase11-probe.sh" || failed=1
else
  printf '%s\n' "Phase 11 blocked by a prior regression." > "$OUT/phase11-status.txt"
fi
# Phase 12a: stock-contract providers only after the complete Phase 11b regression.
if [[ "$failed" == 0 ]]; then
  bash "$ROOT/.github/scripts/op15-phase12-probe.sh" || failed=1
else
  printf '%s\n' "Phase 12 blocked by a prior regression." > "$OUT/phase12-status.txt"
fi
# Check the kernel symbol version table was not changed during external builds.
cmp "$OUT/Module.symvers" "$KERNEL/bazel-bin/common/kernel_aarch64/Module.symvers"
(cd "$OUT" && find . -maxdepth 1 -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS)
cat "$OUT/results.tsv"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  {
    echo '### OP15 Phase 5b regression: 6.18 offline vendor probes'
    echo 'Source, compiler and symbol versions only. NOT permission to boot or flash.'
    echo '~~~'
    cat "$OUT/results.tsv"
    echo '~~~'
  } >> "$GITHUB_STEP_SUMMARY"
fi
exit "$failed"
