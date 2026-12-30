#!/usr/bin/env bash
# Phase 6: dependency-aware vendor DDK probes. Offline only; never load or flash.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
KERNEL="$ROOT/kernel"
OUT="$ROOT/op15-vendor-probe"
PKG="$KERNEL/op15_phase6"
PIN=d56830f69fa7cdda22716d65c8a7c89848938cf2
BASE="https://raw.githubusercontent.com/OnePlusOSS/android_kernel_oneplus_sm8850/$PIN"
mkdir -p "$PKG" "$OUT"
cd "$KERNEL"
printf '%s\n' 'Offline Phase 6: regulator, PMIC and UFS PHY dependencies. No flash.' > "$OUT/phase6-status.txt"
fetch() {
  local path="$1" sha="$2" dest="$3"
  mkdir -p "$PKG/$(dirname "$dest")"
  curl -fsSL --retry 3 "$BASE/$path" -o "$PKG/$dest"
  test "$(git hash-object "$PKG/$dest")" = "$sha"
  printf '%s\t%s\t%s\n' "$sha" "$path" "$dest" >> "$OUT/phase6-source-blobs.tsv"
}
fetch drivers/regulator/debug-regulator.c 2da6c42115a9f161baabf68f1e4b16f8483df372 debug-regulator.c
fetch drivers/regulator/proxy-consumer.c 9a909a149574fece924320f13956a3b0a0f34a51 proxy-consumer.c
fetch drivers/clk/qcom/gdsc-regulator.c 0ee719a6a31fb0178ed69104b15192bd73826d5a gdsc-regulator.c
fetch drivers/clk/qcom/gdsc-debug.h 293910bcf41a91bfac5562f7c65c140a5913f2bd gdsc-debug.h
fetch drivers/clk/qcom/trace-gdsc.h a24b330f60b24dc77a40868306280aec43fb2a64 trace-gdsc.h
fetch drivers/regulator/stub-regulator.c 08e503fdcc0f773a16e93e0ff1da8335902a628b stub-regulator.c
fetch drivers/regulator/qcom-amoled-regulator.c 0e80c12515be992664f6e0048c7ea795a9a6e89f qcom-amoled-regulator.c
fetch drivers/base/regmap/qti-regmap-debugfs.c 3da89d75b1a81a9617094e18653c3e6ecf4c31cb qti-regmap-debugfs.c
fetch drivers/mfd/qcom-spmi-pmic.c a70c08606e5af06dea11b03abf266b28ead4a9dd qcom-spmi-pmic.c
fetch drivers/phy/qualcomm/phy-qcom-ufs.c b6014b30407d69215fb206776e7a5e2bc42092fd phy-qcom-ufs.c
fetch drivers/phy/qualcomm/phy-qcom-ufs-i.h cd8bf5199a812404b32e300e6915fba264cbea3e phy-qcom-ufs-i.h
fetch drivers/phy/qualcomm/phy-qcom-ufs-qmp-v4-canoe.c 4dbdb0c97ab55cba7ec2ffcd7727b4d007c7ff05 phy-qcom-ufs-qmp-v4-canoe.c
fetch drivers/phy/qualcomm/phy-qcom-ufs-qmp-v4-canoe.h 31d7272ac0df99e1836a40eaffa06d56e3ae515f phy-qcom-ufs-qmp-v4-canoe.h
fetch include/linux/regulator/debug-regulator.h 4a54a2c4beb06af9dd077d4cf077ecee3bf44d28 include/linux/regulator/debug-regulator.h
fetch include/linux/regulator/proxy-consumer.h 62135f3cdd13eb35d132b8b2dcd151dd85ff5cad include/linux/regulator/proxy-consumer.h
fetch include/linux/mailbox/qmp.h 1f681e321a6b661403ec28a52506b318769cd9d1 include/linux/mailbox/qmp.h
fetch include/linux/qti-regmap-debugfs.h 4f3d5480309e51a32714468bb159ecd7aedc0829 include/linux/qti-regmap-debugfs.h
fetch include/linux/phy/phy-qcom-ufs.h 411b53c6eb07497146d12852ac210a007f3a2624 include/linux/phy/phy-qcom-ufs.h
# Private headers must be from the exact 6.18 tree, not from the vendor 6.12 common tree.
for h in drivers/regulator/internal.h drivers/base/regmap/internal.h; do
  mkdir -p "$PKG/$(dirname "$h")"
  git -C common show "$KERNEL_SOURCE_COMMIT:$h" > "$PKG/$h"
  cmp "$PKG/$h" "$KERNEL/common/$h"
  printf '%s\t%s\n' "$(git hash-object "$PKG/$h")" "$h" >> "$OUT/phase6-common-headers.tsv"
done
# Vendor-only Kconfig declarations mirror the source registry's config dependencies.
# Existing COMMON_CLK_QCOM and MFD_SPMI_PMIC symbols are adjusted only in isolated
# diagnostic DDK configs, never in the core build. No debugfs register writes enabled.
cat > "$PKG/proxy_consumer.Kconfig" <<'EOF'
config REGULATOR_PROXY_CONSUMER
	tristate "Boot time regulator proxy consumer support"
EOF
cat > "$PKG/proxy_consumer.defconfig" <<'EOF'
CONFIG_REGULATOR_PROXY_CONSUMER=m
EOF
cat > "$PKG/debug_regulator.Kconfig" <<'EOF'
config REGULATOR_DEBUG_CONTROL
	tristate "Regulator debug control support"
	depends on DEBUG_FS
EOF
cat > "$PKG/debug_regulator.defconfig" <<'EOF'
CONFIG_REGULATOR_DEBUG_CONTROL=m
EOF
cat > "$PKG/gdsc_regulator.Kconfig" <<'EOF'
config QCOM_GDSC_REGULATOR
	tristate "GDSC regulator driver"
	depends on COMMON_CLK_QCOM
EOF
cat > "$PKG/gdsc_regulator.defconfig" <<'EOF'
CONFIG_COMMON_CLK_QCOM=m
CONFIG_QCOM_GDSC_REGULATOR=m
EOF
cat > "$PKG/qti_regmap_debugfs.Kconfig" <<'EOF'
config REGMAP_QTI_DEBUGFS
	tristate "Regmap QTI debug feature support"
	depends on REGMAP && DEBUG_FS
EOF
cat > "$PKG/qti_regmap_debugfs.defconfig" <<'EOF'
CONFIG_REGMAP_QTI_DEBUGFS=m
EOF
cat > "$PKG/qcom_spmi_pmic.defconfig" <<'EOF'
CONFIG_MFD_SPMI_PMIC=m
EOF

cat > "$PKG/BUILD.bazel" <<'EOF'
load("//build/kernel/kleaf:kernel.bzl", "ddk_module")

ddk_module(
    name = "proxy_consumer",
    srcs = ["proxy-consumer.c"],
    hdrs = ["include/linux/regulator/proxy-consumer.h"],
    includes = [".", "include"],
    kconfig = "proxy_consumer.Kconfig",
    defconfig = "proxy_consumer.defconfig",
    out = "proxy-consumer.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "debug_regulator",
    srcs = ["debug-regulator.c","drivers/regulator/internal.h"],
    hdrs = ["include/linux/regulator/debug-regulator.h"],
    includes = [".", "include"],
    kconfig = "debug_regulator.Kconfig",
    defconfig = "debug_regulator.defconfig",
    out = "debug-regulator.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "gdsc_regulator",
    srcs = ["gdsc-regulator.c","gdsc-debug.h","trace-gdsc.h","drivers/regulator/internal.h","include/linux/mailbox/qmp.h"],
    includes = [".", "include"],
    deps = [":proxy_consumer",":debug_regulator"],
    kconfig = "gdsc_regulator.Kconfig",
    defconfig = "gdsc_regulator.defconfig",
    out = "gdsc-regulator.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "stub_regulator",
    srcs = ["stub-regulator.c"],
    includes = [".", "include"],
    deps = [":debug_regulator"],
    out = "stub-regulator.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "qcom_amoled_regulator",
    srcs = ["qcom-amoled-regulator.c"],
    includes = [".", "include"],
    deps = [":debug_regulator"],
    out = "qcom-amoled-regulator.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "qti_regmap_debugfs",
    srcs = ["qti-regmap-debugfs.c","drivers/base/regmap/internal.h"],
    hdrs = ["include/linux/qti-regmap-debugfs.h"],
    includes = [".", "include"],
    kconfig = "qti_regmap_debugfs.Kconfig",
    defconfig = "qti_regmap_debugfs.defconfig",
    out = "qti-regmap-debugfs.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "qcom_spmi_pmic",
    srcs = ["qcom-spmi-pmic.c"],
    includes = [".", "include"],
    deps = [":qti_regmap_debugfs"],
    defconfig = "qcom_spmi_pmic.defconfig",
    out = "qcom-spmi-pmic.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "phy_qcom_ufs",
    srcs = ["phy-qcom-ufs.c"],
    hdrs = ["phy-qcom-ufs-i.h","include/linux/phy/phy-qcom-ufs.h"],
    includes = [".", "include"],
    out = "phy-qcom-ufs.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "phy_qcom_ufs_qmp_v4_canoe",
    srcs = ["phy-qcom-ufs-qmp-v4-canoe.c","phy-qcom-ufs-qmp-v4-canoe.h"],
    includes = [".", "include"],
    deps = [":phy_qcom_ufs"],
    out = "phy-qcom-ufs-qmp-v4-canoe.ko",
    kernel_build = "//common:kernel_aarch64",
)

EOF
cat > "$OUT/phase6-stock-contract.json" <<'EOF'
{
  "proxy_consumer": {
    "module": "proxy-consumer.ko",
    "deps": [],
    "exports": [
      "devm_regulator_proxy_consumer_register",
      "devm_regulator_proxy_consumer_unregister",
      "regulator_proxy_consumer_register",
      "regulator_proxy_consumer_sync_state",
      "regulator_proxy_consumer_unregister"
    ],
    "required_provider_imports": {}
  },
  "debug_regulator": {
    "module": "debug-regulator.ko",
    "deps": [],
    "exports": [
      "devm_regulator_debug_register",
      "devm_regulator_debug_unregister",
      "get_suspend_regulator_list",
      "regulator_debug_register",
      "regulator_debug_unregister"
    ],
    "required_provider_imports": {}
  },
  "gdsc_regulator": {
    "module": "gdsc-regulator.ko",
    "deps": [
      "proxy_consumer",
      "debug_regulator"
    ],
    "exports": [
      "gdsc_debug_print_regs"
    ],
    "required_provider_imports": {
      "proxy_consumer": [
        "devm_regulator_proxy_consumer_register",
        "regulator_proxy_consumer_sync_state"
      ],
      "debug_regulator": [
        "devm_regulator_debug_register"
      ]
    }
  },
  "stub_regulator": {
    "module": "stub-regulator.ko",
    "deps": [
      "debug_regulator"
    ],
    "exports": [],
    "required_provider_imports": {
      "debug_regulator": [
        "devm_regulator_debug_register"
      ]
    }
  },
  "qcom_amoled_regulator": {
    "module": "qcom-amoled-regulator.ko",
    "deps": [
      "debug_regulator"
    ],
    "exports": [],
    "required_provider_imports": {
      "debug_regulator": [
        "devm_regulator_debug_register"
      ]
    }
  },
  "qti_regmap_debugfs": {
    "module": "qti-regmap-debugfs.ko",
    "deps": [],
    "exports": [
      "devm_regmap_qti_debugfs_register",
      "devm_regmap_qti_debugfs_unregister",
      "regmap_qti_debugfs_register",
      "regmap_qti_debugfs_unregister"
    ],
    "required_provider_imports": {}
  },
  "qcom_spmi_pmic": {
    "module": "qcom-spmi-pmic.ko",
    "deps": [
      "qti_regmap_debugfs"
    ],
    "exports": [
      "qcom_pmic_get"
    ],
    "required_provider_imports": {
      "qti_regmap_debugfs": [
        "devm_regmap_qti_debugfs_register"
      ]
    }
  },
  "phy_qcom_ufs": {
    "module": "phy-qcom-ufs.ko",
    "deps": [],
    "exports": [
      "get_ufs_qcom_phy",
      "ufs_qcom_phy_calibrate",
      "ufs_qcom_phy_ctrl_rx_linecfg",
      "ufs_qcom_phy_dbg_register_dump",
      "ufs_qcom_phy_dbg_register_save",
      "ufs_qcom_phy_disable_vreg",
      "ufs_qcom_phy_dump_regs",
      "ufs_qcom_phy_generic_probe",
      "ufs_qcom_phy_get_reset",
      "ufs_qcom_phy_get_tx_hs_equalizer",
      "ufs_qcom_phy_init_clks",
      "ufs_qcom_phy_init_vregulators",
      "ufs_qcom_phy_power_off",
      "ufs_qcom_phy_power_on",
      "ufs_qcom_phy_save_controller_version",
      "ufs_qcom_phy_save_regs",
      "ufs_qcom_phy_set_device_id",
      "ufs_qcom_phy_set_src_clk_h8_enter",
      "ufs_qcom_phy_set_src_clk_h8_exit",
      "ufs_qcom_phy_set_tx_lane_enable",
      "ufs_qcom_phy_tx_hs_equalizer_config",
      "ufs_qcom_phy_write_tbl"
    ],
    "required_provider_imports": {}
  },
  "phy_qcom_ufs_qmp_v4_canoe": {
    "module": "phy-qcom-ufs-qmp-v4-canoe.ko",
    "deps": [
      "phy_qcom_ufs"
    ],
    "exports": [],
    "required_provider_imports": {
      "phy_qcom_ufs": [
        "get_ufs_qcom_phy",
        "ufs_qcom_phy_disable_vreg",
        "ufs_qcom_phy_dump_regs",
        "ufs_qcom_phy_generic_probe",
        "ufs_qcom_phy_get_reset",
        "ufs_qcom_phy_init_clks",
        "ufs_qcom_phy_init_vregulators",
        "ufs_qcom_phy_power_off",
        "ufs_qcom_phy_power_on",
        "ufs_qcom_phy_save_regs",
        "ufs_qcom_phy_write_tbl"
      ]
    }
  }
}
EOF
cp "$PKG/BUILD.bazel" "$OUT/phase6-BUILD.bazel"
for f in "$PKG"/*.Kconfig "$PKG"/*.defconfig; do cp "$f" "$OUT/phase6-$(basename "$f")"; done
printf 'target\tbuild_rc\tabi_rc\tstock_contract_rc\n' > "$OUT/phase6-results.tsv"
failed=0
declare -A passed
# Providers come before consumers; dependency failures block only their users.
while read -r target module deps; do
  blocked=0
  dep_tables=()
  if [[ "$deps" != "-" ]]; then
    IFS=, read -ra direct <<< "$deps"
    for dep in "${direct[@]}"; do
      if [[ "${passed[$dep]:-0}" != 1 ]]; then blocked=1; fi
      dep_tables+=("$OUT/phase6-$dep-exports.symvers")
    done
  fi
  if [[ "$blocked" == 1 ]]; then
    printf '%s\tblocked\tnot_run\tnot_run\n' "$target" | tee -a "$OUT/phase6-results.tsv"
    failed=1
    continue
  fi
  rc=0
  abi_rc=not_run
  contract_rc=not_run
  tools/bazel build --config=fast --disk_cache=/home/runner/.cache/bazel \
    --verbose_failures "//op15_phase6:$target" 2>&1 | tee "$OUT/phase6-$target-build.log" || rc=$?
  if [[ "$rc" == 0 ]]; then
    ko="bazel-bin/op15_phase6/$target/$module"
    exports="bazel-bin/op15_phase6/$target/${target}_Module.symvers"
    if [[ -s "$ko" && -f "$exports" ]]; then
      cp "$ko" "$OUT/phase6-$module"
      cp "$exports" "$OUT/phase6-$target-exports.symvers"
      abi_rc=0
      python3 "$ROOT/.github/scripts/op15-probe-abi.py" "$OUT/phase6-$module" "$OUT/Module.symvers" "${dep_tables[@]}" \
        > "$OUT/phase6-$target-abi.json" 2> "$OUT/phase6-$target-abi.stderr" || abi_rc=$?
      if [[ "$abi_rc" == 0 ]]; then
        contract_rc=0
        python3 - "$OUT" "$target" <<'PY' > "$OUT/phase6-$target-contract.json" || contract_rc=$?
import json
import sys
from pathlib import Path
out = Path(sys.argv[1])
target = sys.argv[2]
expected = json.loads((out / "phase6-stock-contract.json").read_text())[target]
report = json.loads((out / f"phase6-{target}-abi.json").read_text())
exports = {l.split()[1] for l in (out / f"phase6-{target}-exports.symvers").read_text().splitlines()}
missing_exports = sorted(set(expected["exports"]) - exports)
refs = {r["name"]: r for r in report["refs"]}
missing_links = {}
for provider, symbols in expected["required_provider_imports"].items():
    table = {l.split()[1]: l.split()[2] for l in (out / f"phase6-{provider}-exports.symvers").read_text().splitlines()}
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
  printf '%s\t%s\t%s\t%s\n' "$target" "$rc" "$abi_rc" "$contract_rc" | tee -a "$OUT/phase6-results.tsv"
  if [[ "$rc" == 0 && "$abi_rc" == 0 && "$contract_rc" == 0 ]]; then passed[$target]=1; else failed=1; fi
done < <(python3 - "$OUT/phase6-stock-contract.json" <<'PY'
import sys,json
for target, row in json.load(open(sys.argv[1])).items():
    print(target, row["module"], ",".join(row["deps"]) or "-")
PY
)
cmp "$OUT/Module.symvers" "$KERNEL/bazel-bin/common/kernel_aarch64/Module.symvers"
cat "$OUT/phase6-results.tsv"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  { echo '### OP15 Phase 6: dependent driver probes (offline only)'; echo '~~~'; cat "$OUT/phase6-results.tsv"; echo '~~~'; } >> "$GITHUB_STEP_SUMMARY"
fi
exit "$failed"
