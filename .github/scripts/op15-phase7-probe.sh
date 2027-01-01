#!/usr/bin/env bash
# Phase 7b: dependency-aware vendor DDK probes. Offline only; never load or flash.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
KERNEL="$ROOT/kernel"
OUT="$ROOT/op15-vendor-probe"
PKG="$KERNEL/op15_phase7"
PIN=d56830f69fa7cdda22716d65c8a7c89848938cf2
BASE="https://raw.githubusercontent.com/OnePlusOSS/android_kernel_oneplus_sm8850/$PIN"
mkdir -p "$PKG" "$OUT"
cd "$KERNEL"
printf '%s\n' 'Offline Phase 7b: SMEM, SoC info, Gunyah transport, IOMMU logging. No flash.' > "$OUT/phase7-status.txt"
fetch() {
  local path="$1" sha="$2" dest="$3"
  mkdir -p "$PKG/$(dirname "$dest")"
  curl -fsSL --retry 3 "$BASE/$path" -o "$PKG/$dest"
  test "$(git hash-object "$PKG/$dest")" = "$sha"
  printf '%s\t%s\t%s\n' "$sha" "$path" "$dest" >> "$OUT/phase7-source-blobs.tsv"
}
fetch drivers/soc/qcom/debug_symbol.c bb568a72103a770a7b2e6bc4f21548efd0803854 debug_symbol.c
fetch drivers/soc/qcom/debug_symbol.h 8c7cdcfeb70f9c051da178e5fcb8132d60b4df3d debug_symbol.h
fetch drivers/soc/qcom/smem.c cf2495d1cfe9e9744dd8ab3bd3907c1e6cdbcf30 smem.c
fetch include/linux/soc/qcom/smem.h fb5a2efed9e2f43959ee914b47da2402529e9c71 include/linux/soc/qcom/smem.h
fetch include/linux/soc/qcom/socinfo.h 97b8ed0254148e13aa9d401a9675b4274426b3bf include/linux/soc/qcom/socinfo.h
fetch drivers/soc/qcom/socinfo.c 353e8bf5875b698124272c85f84691a43f8597aa socinfo.c
fetch include/soc/qcom/socinfo.h b2f12cd74e072463211999221aaafcfb040d58d6 include/soc/qcom/socinfo.h
fetch include/dt-bindings/arm/qcom,ids.h 7747388928b9a6cf9f735f6540f71ecd168e7bec include/dt-bindings/arm/qcom,ids.h
fetch arch/arm64/gunyah/gh_arm.c f18118f677621a757982a800fbda7d72a02d8d86 gh_arm.c
fetch arch/arm64/gunyah/irq.c 12bfa9ec78b7d8d20ae4aadf69efee3bee4e6f10 irq.c
fetch arch/arm64/gunyah/reset.c dce70d28614c474f4bf01c4690affc93ae46391a reset.c
fetch arch/arm64/gunyah/reset.h 401d9546210fcc8cd045dd388189228015330e6d reset.h
fetch include/linux/gunyah/gh_rm_drv.h 2dac943be1b87c494200ef4e3946d176ca332d9c include/linux/gunyah/gh_rm_drv.h
fetch include/linux/gunyah/gh_common.h ee94c3245d0ad4a95aabd87f9e0f89f35dce7e74 include/linux/gunyah/gh_common.h
fetch arch/arm64/include/asm/gunyah.h 4adf24977fd18f963910bec1ca77c8b1eac70a88 arch/arm64/include/asm/gunyah.h
fetch drivers/virt/gunyah/gh_dbl.c e41dee9a211659e7e979c45d0c86f4347f066986 gh_dbl.c
fetch drivers/virt/gunyah/hcall_dbl.h 83dfb6a5310afe073bbf4346d371fd60029c1d2b hcall_dbl.h
fetch include/linux/gunyah/gh_errno.h b2fe40eadac3cb95192767f73e0f79bbc4950855 include/linux/gunyah/gh_errno.h
fetch include/linux/gunyah/gh_dbl.h c55595eff2f34ffeaed1e7a87e14b8c7d5488992 include/linux/gunyah/gh_dbl.h
fetch include/linux/gunyah/hcall_common.h 847dcaeb2246d152f1db71d923c95fb1e1e5a788 include/linux/gunyah/hcall_common.h
fetch arch/arm64/include/asm/gunyah/hcall.h 125b51c09d204eedc8dd7a46aae2bd9d2b7cee2a arch/arm64/include/asm/gunyah/hcall.h
fetch drivers/virt/gunyah/gh_msgq.c 7f3d0cca032a29476312129b07016e38cb6f5eec gh_msgq.c
fetch drivers/virt/gunyah/hcall_msgq.h 7541e0cb146b5f8c7406df17fb013af7f183df43 hcall_msgq.h
fetch include/linux/gunyah/gh_msgq.h af8fd5025e4f96e46304a67b5f84066792590d85 include/linux/gunyah/gh_msgq.h
fetch drivers/iommu/iommu-logger.c d8e6b8be25b793b57681864d9219884038ff9b13 iommu-logger.c
fetch drivers/iommu/iommu-logger.h e5dadb16fee712224343f8f78055432358e9ab76 iommu-logger.h
fetch include/linux/qcom-io-pgtable.h dd515e7b19e49b5120619633ed5a3f21a6640fb7 include/linux/qcom-io-pgtable.h
# Private layout must come from the exact 6.18 source, not the OEM 6.12 tree.
h=drivers/android/debug_kinfo.h
mkdir -p "$PKG/$(dirname "$h")"
if git -C common cat-file -e "$KERNEL_SOURCE_COMMIT:$h"; then
  git -C common show "$KERNEL_SOURCE_COMMIT:$h" > "$PKG/$h"
  cmp "$PKG/$h" "$KERNEL/common/$h"
  printf '%s\t%s\n' "$(git hash-object "$PKG/$h")" "$h" > "$OUT/phase7-common-headers.tsv"
else
  echo "Exact 6.18 private debug_kinfo.h unavailable: do not substitute the 6.12 layout." > "$OUT/phase7-debug_symbol-blocked.txt"
fi
# Adapt only the platform remove member; both original callbacks already return void.
python3 - "$PKG" "$OUT" "$KERNEL/common/include/linux/platform_device.h" <<'PY'
import difflib, re, sys
from pathlib import Path
pkg, out, header = map(Path, sys.argv[1:])
if re.search(r'\bvoid\s*\(\*remove\)\s*\(', header.read_text()) and '(*remove_new)' not in header.read_text():
    for name, callback in (('smem.c','qcom_smem_remove'),('socinfo.c','qcom_socinfo_remove')):
        p = pkg / name
        old = p.read_text()
        assert re.search(r'static void '+callback+r'\(', old)
        anchor = '.remove_new = '+callback
        assert old.count(anchor)==1
        new = old.replace(anchor, '.remove = '+callback, 1)
        p.write_text(new)
        (out / ('phase7-'+name+'.patch')).write_text(''.join(difflib.unified_diff(old.splitlines(keepends=True),new.splitlines(keepends=True),fromfile='a/'+name,tofile='b/'+name)))
PY
# Phase 7b: the OEM SoC-info record is a firmware wire format. Select the
# exact pinned vendor record and ID table locally in the two consumers.
# Do not overlay or change any common kernel headers. Keep normal compiler checks.
python3 - "$PKG" "$OUT" <<'PY'
import difflib, re, sys
from pathlib import Path
pkg, out = map(Path, sys.argv[1:])
def edit(name, edits):
    p = pkg / name
    old = p.read_text()
    new = old
    for before, after in edits:
        assert new.count(before) == 1, (name, before)
        new = new.replace(before, after, 1)
    p.write_text(new)
    (out / ("phase7b-" + name.replace("/", "_") + ".patch")).write_text("".join(difflib.unified_diff(
        old.splitlines(keepends=True), new.splitlines(keepends=True),
        fromfile="a/" + name, tofile="b/" + name)))
wire = "#include <linux/soc/qcom/socinfo.h>\n"
local_wire = '#include "include/linux/soc/qcom/socinfo.h"\n'
ids = "#include <dt-bindings/arm/qcom,ids.h>\n"
local_ids = '#include "include/dt-bindings/arm/qcom,ids.h"\n'
# Move the explicit local firmware layout ahead of other includes so a shared
# include guard cannot silently select the common-tree version instead.
edit("smem.c", [
    (wire, ""),
    ("#include <linux/hwspinlock.h>\n", local_wire + "#include <linux/hwspinlock.h>\n"),
])
soc = (pkg / "socinfo.c").read_text()
assert len(re.findall(r"\bsocinfo_enumerate_partinfo_details\b", soc)) == 2
assert not re.search(r"EXPORT_SYMBOL(?:_GPL)?\(socinfo_enumerate_partinfo_details\)", soc)
edit("socinfo.c", [
    (wire, ""),
    (ids, ""),
    ("#include <linux/debugfs.h>\n", local_wire + local_ids + "#include <linux/debugfs.h>\n"),
    ("#include <soc/qcom/socinfo.h>\n", '#include "include/soc/qcom/socinfo.h"\n'),
    ("void socinfo_enumerate_partinfo_details(void)\n", "static void socinfo_enumerate_partinfo_details(void)\n"),
])
# This real GPL-exported function is present in stock; add its matching
# declaration to the module-local vendor public interface.
assert "EXPORT_SYMBOL_GPL(socinfo_get_package_type);" in soc
assert "uint32_t socinfo_get_package_type(void)\n{" in soc
edit("include/soc/qcom/socinfo.h", [
    ("uint32_t socinfo_get_id(void);\n", "uint32_t socinfo_get_id(void);\nuint32_t socinfo_get_package_type(void);\n")
])
# gh_msgq_alloc_entry is defined and called only within the message-queue
# translation unit. Its type and body are unchanged.
msg = (pkg / "gh_msgq.c").read_text()
assert len(re.findall(r"\bgh_msgq_alloc_entry\b", msg)) == 3
assert not re.search(r"EXPORT_SYMBOL(?:_GPL)?\(gh_msgq_alloc_entry\)", msg)
edit("gh_msgq.c", [
    ("struct gh_msgq_cap_table *gh_msgq_alloc_entry(int label)\n",
     "static struct gh_msgq_cap_table *gh_msgq_alloc_entry(int label)\n"),
])
PY
printf '%s\n' 'Phase 7b: explicit OEM SMEM wire-format and SoC IDs; add exact prototype for exported package type; private helpers static. Do not load; review firmware record bounds and hypervisor compatibility before runtime.' > "$OUT/phase7b-notes.txt"
# Phase 8b: declare the real exported memory-append API in the OEM header.
# The source implementing it and the original header are blob-pinned.
python3 - "$PKG" "$OUT" <<'PY'
import difflib, sys
from pathlib import Path
pkg, out = map(Path, sys.argv[1:])
p = pkg / "include/linux/gunyah/gh_rm_drv.h"
old = p.read_text()
anchor = "int gh_rm_mem_release(gh_memparcel_handle_t handle, u8 flags);"
assert old.count(anchor) == 1
assert "gh_rm_mem_append(" not in old
assert old.index("struct gh_sgl_entry {") < old.index(anchor)
assert old.index("#if IS_ENABLED(CONFIG_GH_RM_DRV)") < old.index(anchor)
decl = "int gh_rm_mem_append(gh_memparcel_handle_t handle, u8 flags,\n\t\tstruct gh_sgl_entry *sgl_entries, u32 n_sgl_entries);"
new = old.replace(anchor, anchor + "\n" + decl, 1)
p.write_text(new)
(out / "phase8b-gh_rm_drv.h.patch").write_text("".join(difflib.unified_diff(
    old.splitlines(keepends=True), new.splitlines(keepends=True),
    fromfile="a/include/linux/gunyah/gh_rm_drv.h", tofile="b/include/linux/gunyah/gh_rm_drv.h")))
PY
# The isolated DDK configuration preserves the pinned Canoe vendor features.
# No legacy private core header overlays, forced symbols, or core config edits.
cat > "$PKG/debug_symbol.Kconfig" <<'EOF'
config QCOM_DEBUG_SYMBOL
	tristate "Enable Debug Symbol Support"
	depends on ANDROID_DEBUG_KINFO
EOF
cat > "$PKG/debug_symbol.defconfig" <<'EOF'
CONFIG_QCOM_DEBUG_SYMBOL=m
EOF
cat > "$PKG/smem.defconfig" <<'EOF'
CONFIG_QCOM_SMEM=m
EOF
cat > "$PKG/socinfo.defconfig" <<'EOF'
CONFIG_QCOM_SMEM=m
CONFIG_QCOM_SOCINFO=m
EOF
cat > "$PKG/gh_arm_drv.Kconfig" <<'EOF'
config GH_ARM64_DRV
	tristate "Gunyah arm64 support"
	depends on ARM64
EOF
cat > "$PKG/gh_arm_drv.defconfig" <<'EOF'
CONFIG_GH_ARM64_DRV=m
EOF
cat > "$PKG/gh_dbl.Kconfig" <<'EOF'
config GH_DBL
	tristate "Gunyah Doorbell driver"

config QTVM_WITH_AVF
	bool "Vendor support for QTVMs being launched with AVF"
	depends on GUNYAH
EOF
cat > "$PKG/gh_dbl.defconfig" <<'EOF'
CONFIG_GH_DBL=m
CONFIG_QTVM_WITH_AVF=y
EOF
cat > "$PKG/gh_msgq.Kconfig" <<'EOF'
config GH_MSGQ
	tristate "Gunyah Message Queue driver"

config QTVM_WITH_AVF
	bool "Vendor support for QTVMs being launched with AVF"
	depends on GUNYAH
EOF
cat > "$PKG/gh_msgq.defconfig" <<'EOF'
CONFIG_GH_MSGQ=m
CONFIG_QTVM_WITH_AVF=y
EOF
cat > "$PKG/iommu_logger.Kconfig" <<'EOF'
config QTI_IOMMU_SUPPORT
	tristate "Support for QTI iommu drivers"

config IOMMU_IO_PGTABLE_FAST
	bool "Fast ARMv7/v8 Long Descriptor Format"
	depends on (ARM || ARM64) && IOMMU_DMA
EOF
cat > "$PKG/iommu_logger.defconfig" <<'EOF'
CONFIG_QTI_IOMMU_SUPPORT=m
CONFIG_IOMMU_IO_PGTABLE_FAST=y
EOF
cat > "$PKG/BUILD.bazel" <<'EOF'
load("//build/kernel/kleaf:kernel.bzl", "ddk_module")

package(default_visibility = ["//op15_phase8:__pkg__", "//op15_phase9:__pkg__"])

ddk_module(
    name = "debug_symbol",
    srcs = ["debug_symbol.c","debug_symbol.h","drivers/android/debug_kinfo.h"],
    includes = [".","include"],
    kconfig = "debug_symbol.Kconfig",
    defconfig = "debug_symbol.defconfig",
    out = "debug_symbol.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "smem",
    srcs = ["smem.c"],
    hdrs = ["include/linux/soc/qcom/smem.h","include/linux/soc/qcom/socinfo.h"],
    includes = [".","include"],
    defconfig = "smem.defconfig",
    out = "smem.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "socinfo",
    srcs = ["socinfo.c"],
    hdrs = ["include/linux/soc/qcom/smem.h","include/linux/soc/qcom/socinfo.h","include/soc/qcom/socinfo.h","include/dt-bindings/arm/qcom,ids.h"],
    includes = [".","include"],
    deps = [":smem"],
    defconfig = "socinfo.defconfig",
    out = "socinfo.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "gh_arm_drv",
    srcs = ["gh_arm.c","irq.c","reset.c","reset.h"],
    hdrs = ["include/linux/gunyah/gh_rm_drv.h","include/linux/gunyah/gh_common.h","arch/arm64/include/asm/gunyah.h"],
    includes = [".","include","arch/arm64/include"],
    kconfig = "gh_arm_drv.Kconfig",
    defconfig = "gh_arm_drv.defconfig",
    out = "gh_arm_drv.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "gh_dbl",
    srcs = ["gh_dbl.c","hcall_dbl.h"],
    hdrs = ["include/linux/gunyah/gh_errno.h","include/linux/gunyah/gh_dbl.h","include/linux/gunyah/gh_common.h","include/linux/gunyah/hcall_common.h","arch/arm64/include/asm/gunyah/hcall.h"],
    includes = [".","include","arch/arm64/include"],
    kconfig = "gh_dbl.Kconfig",
    defconfig = "gh_dbl.defconfig",
    out = "gh_dbl.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "gh_msgq",
    srcs = ["gh_msgq.c","hcall_msgq.h"],
    hdrs = ["include/linux/gunyah/gh_errno.h","include/linux/gunyah/gh_msgq.h","include/linux/gunyah/gh_common.h","include/linux/gunyah/hcall_common.h","arch/arm64/include/asm/gunyah/hcall.h"],
    includes = [".","include","arch/arm64/include"],
    kconfig = "gh_msgq.Kconfig",
    defconfig = "gh_msgq.defconfig",
    out = "gh_msgq.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "iommu_logger",
    srcs = ["iommu-logger.c","iommu-logger.h"],
    hdrs = ["include/linux/qcom-io-pgtable.h"],
    includes = [".","include"],
    kconfig = "iommu_logger.Kconfig",
    defconfig = "iommu_logger.defconfig",
    out = "iommu-logger.ko",
    kernel_build = "//common:kernel_aarch64",
)

EOF
cat > "$OUT/phase7-stock-contract.json" <<'EOF'
{
  "debug_symbol": {
    "module": "debug_symbol.ko",
    "deps": [],
    "exports": [
      "debug_symbol_available",
      "debug_symbol_lookup_name"
    ],
    "required_provider_imports": {}
  },
  "smem": {
    "module": "smem.ko",
    "deps": [],
    "exports": [
      "qcom_smem_alloc",
      "qcom_smem_bust_hwspin_lock_by_host",
      "qcom_smem_get",
      "qcom_smem_get_feature_code",
      "qcom_smem_get_free_space",
      "qcom_smem_get_soc_id",
      "qcom_smem_is_available",
      "qcom_smem_virt_to_phys"
    ],
    "required_provider_imports": {}
  },
  "socinfo": {
    "module": "socinfo.ko",
    "deps": [
      "smem"
    ],
    "exports": [
      "socinfo_get_cluster_info",
      "socinfo_get_feature_code",
      "socinfo_get_id",
      "socinfo_get_id_string",
      "socinfo_get_package_type",
      "socinfo_get_part_count",
      "socinfo_get_part_info",
      "socinfo_get_partinfo_chip_id",
      "socinfo_get_partinfo_part_name",
      "socinfo_get_partinfo_vulkan_id",
      "socinfo_get_pcode",
      "socinfo_get_serial_number",
      "socinfo_get_subpart_info"
    ],
    "required_provider_imports": {
      "smem": [
        "qcom_smem_get"
      ]
    }
  },
  "gh_arm_drv": {
    "module": "gh_arm_drv.ko",
    "deps": [],
    "exports": [
      "gh_arch_validate_vm_exited_notif",
      "gh_get_irq",
      "gh_get_virq",
      "gh_put_irq",
      "gh_put_virq"
    ],
    "required_provider_imports": {}
  },
  "gh_dbl": {
    "module": "gh_dbl.ko",
    "deps": [],
    "exports": [
      "gh_dbl_populate_cap_info",
      "gh_dbl_read_and_clean",
      "gh_dbl_reset",
      "gh_dbl_reset_cap_info",
      "gh_dbl_rx_register",
      "gh_dbl_rx_unregister",
      "gh_dbl_send",
      "gh_dbl_set_mask",
      "gh_dbl_tx_register",
      "gh_dbl_tx_unregister"
    ],
    "required_provider_imports": {}
  },
  "gh_msgq": {
    "module": "gh_msgq.ko",
    "deps": [],
    "exports": [
      "gh_msgq_populate_cap_info",
      "gh_msgq_recv",
      "gh_msgq_recv_killable",
      "gh_msgq_register",
      "gh_msgq_reset_cap_info",
      "gh_msgq_send",
      "gh_msgq_unregister"
    ],
    "required_provider_imports": {}
  },
  "iommu_logger": {
    "module": "iommu-logger.ko",
    "deps": [],
    "exports": [
      "iommu_logger_register",
      "iommu_logger_unregister"
    ],
    "required_provider_imports": {}
  }
}
EOF
cp "$PKG/BUILD.bazel" "$OUT/phase7-BUILD.bazel"
for f in "$PKG"/*.Kconfig "$PKG"/*.defconfig; do cp "$f" "$OUT/phase7-$(basename "$f")"; done
printf 'target\tbuild_rc\tabi_rc\tstock_contract_rc\n' > "$OUT/phase7-results.tsv"
failed=0
declare -A passed
# Providers come before consumers; dependency failures block only their users.
while read -r target module deps; do
  blocked=0
  if [[ -f "$OUT/phase7-$target-blocked.txt" ]]; then blocked=1; fi
  dep_tables=()
  if [[ "$deps" != "-" ]]; then
    IFS=, read -ra direct <<< "$deps"
    for dep in "${direct[@]}"; do
      if [[ "${passed[$dep]:-0}" != 1 ]]; then blocked=1; fi
      dep_tables+=("$OUT/phase7-$dep-exports.symvers")
    done
  fi
  if [[ "$blocked" == 1 ]]; then
    printf '%s\tblocked\tnot_run\tnot_run\n' "$target" | tee -a "$OUT/phase7-results.tsv"
    failed=1
    continue
  fi
  rc=0
  abi_rc=not_run
  contract_rc=not_run
  tools/bazel build --config=fast --disk_cache=/home/runner/.cache/bazel \
    --verbose_failures "//op15_phase7:$target" 2>&1 | tee "$OUT/phase7-$target-build.log" || rc=$?
  if [[ "$rc" == 0 ]]; then
    ko="bazel-bin/op15_phase7/$target/$module"
    exports="bazel-bin/op15_phase7/$target/${target}_Module.symvers"
    if [[ -s "$ko" && -f "$exports" ]]; then
      cp "$ko" "$OUT/phase7-$module"
      cp "$exports" "$OUT/phase7-$target-exports.symvers"
      abi_rc=0
      python3 "$ROOT/.github/scripts/op15-probe-abi.py" "$OUT/phase7-$module" "$OUT/Module.symvers" "${dep_tables[@]}" \
        > "$OUT/phase7-$target-abi.json" 2> "$OUT/phase7-$target-abi.stderr" || abi_rc=$?
      if [[ "$abi_rc" == 0 ]]; then
        contract_rc=0
        python3 - "$OUT" "$target" <<'PY' > "$OUT/phase7-$target-contract.json" || contract_rc=$?
import json
import sys
from pathlib import Path
out = Path(sys.argv[1])
target = sys.argv[2]
expected = json.loads((out / "phase7-stock-contract.json").read_text())[target]
report = json.loads((out / f"phase7-{target}-abi.json").read_text())
exports = {l.split()[1] for l in (out / f"phase7-{target}-exports.symvers").read_text().splitlines()}
missing_exports = sorted(set(expected["exports"]) - exports)
refs = {r["name"]: r for r in report["refs"]}
missing_links = {}
for provider, symbols in expected["required_provider_imports"].items():
    table = {l.split()[1]: l.split()[2] for l in (out / f"phase7-{provider}-exports.symvers").read_text().splitlines()}
    missing_links[provider] = [s for s in symbols if s not in table or s not in refs or refs[s]["provider"] != table[s]]
ok = not missing_exports and not any(missing_links.values())
print(json.dumps({"target": target, "missing_stock_exports": missing_exports, "missing_stock_provider_links": missing_links, "pass": ok}, indent=2))
sys.exit(0 if ok else 1)
PY
      fi
    else
      rc=99
    fi
  fi
  printf '%s\t%s\t%s\t%s\n' "$target" "$rc" "$abi_rc" "$contract_rc" | tee -a "$OUT/phase7-results.tsv"
  if [[ "$rc" == 0 && "$abi_rc" == 0 && "$contract_rc" == 0 ]]; then passed[$target]=1; else failed=1; fi
done < <(python3 - "$OUT/phase7-stock-contract.json" <<'PY'
import sys,json
for target, row in json.load(open(sys.argv[1])).items():
    print(target, row["module"], ",".join(row["deps"]) or "-")
PY
)
cmp "$OUT/Module.symvers" "$KERNEL/bazel-bin/common/kernel_aarch64/Module.symvers"
cat "$OUT/phase7-results.tsv"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  { echo '### OP15 Phase 7b: shared-memory, SoC, Gunyah transport and IOMMU diagnostics (offline only)'; echo '~~~'; cat "$OUT/phase7-results.tsv"; echo '~~~'; } >> "$GITHUB_STEP_SUMMARY"
fi
exit "$failed"
