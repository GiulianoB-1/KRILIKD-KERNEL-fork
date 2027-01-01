#!/usr/bin/env bash
# Phase 9b: additional OEM foundation modules, offline DDK validation only.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
KERNEL="$ROOT/kernel"
OUT="$ROOT/op15-vendor-probe"
PKG="$KERNEL/op15_phase9"
PIN=d56830f69fa7cdda22716d65c8a7c89848938cf2
BASE="https://raw.githubusercontent.com/OnePlusOSS/android_kernel_oneplus_sm8850/$PIN"
mkdir -p "$PKG" "$OUT"
cd "$KERNEL"
printf '%s\n' 'Phase 9b: shared-memory, PIL, Gunyah trace, ADC, SCMI. No load or flash.' > "$OUT/phase9-status.txt"
fetch() {
  local path="$1" sha="$2" dest="$3"
  mkdir -p "$PKG/$(dirname "$dest")"
  curl -fsSL --retry 3 "$BASE/$path" -o "$PKG/$dest"
  test "$(git hash-object "$PKG/$dest")" = "$sha"
  printf '%s\t%s\t%s\n' "$sha" "$path" "$dest" >> "$OUT/phase9-source-blobs.tsv"
}
fetch drivers/rpmsg/qcom_smd.c 8d9b4d06c4219ab82d1b01579131cabdd076c69a qcom_smd.c
fetch drivers/soc/qcom/smp2p_sleepstate.c 529862ab4560d78e68ad8b16de3c976a6eb9c2c9 smp2p_sleepstate.c
fetch drivers/remoteproc/qcom_pil_info.c 417ba77a52b81c4a2fe89128bde846ed9581c88a qcom_pil_info.c
fetch drivers/remoteproc/qcom_pil_info.h e92c46b311ae3fa5397e4a6b2b046089ec9f603c qcom_pil_info.h
fetch drivers/virt/gunyah/gunyah_trace.c fd8c94e85492efa910adea8dd5e3c2440ac2171b gunyah_trace.c
fetch drivers/virt/gunyah/gunyah_trace.h 8341908387458d6996ecead4e9d50af49405b21c gunyah_trace.h
fetch drivers/virt/gunyah/hcall_trace.h 3dda4e975fe881013e474fd9df9f21438652770a hcall_trace.h
fetch arch/arm64/include/asm/gunyah.h 4adf24977fd18f963910bec1ca77c8b1eac70a88 arch/arm64/include/asm/gunyah.h
fetch drivers/iio/adc/qcom-vadc-common.c 9e50b95698660b8c86f42cb27eaa7d27e2fd58e9 qcom-vadc-common.c
fetch include/linux/iio/adc/qcom-vadc-common.h d0dc57e95d893d26267372e6597f09a885d439cc include/linux/iio/adc/qcom-vadc-common.h
fetch include/linux/adc-tm-clients.h e2c53459dd42b6e5f028c56150873968fc7becd2 include/linux/adc-tm-clients.h
fetch drivers/firmware/arm_scmi/qcom_scmi_vendor.c 3bc04fbaf6013370cf7ede51d4f5e0f40d21f878 qcom_scmi_vendor.c
fetch include/linux/qcom_scmi_vendor.h 440a08a5e55c30699794618677025dd7bf7f5214 include/linux/qcom_scmi_vendor.h
# Phase 9b: adapt the platform driver's callback field and use the pinned
# OEM ADC public layout explicitly, rather than shadowing the global header.
# Keep all ADC calibration constants, enums, structures and algorithms intact.
python3 - "$KERNEL" "$PKG" "$OUT" "$KERNEL_SOURCE_COMMIT" <<'PY'
import difflib,re,subprocess,sys
from pathlib import Path
kernel,pkg,out=map(Path,sys.argv[1:4])
commit=sys.argv[4]
platform=subprocess.check_output(["git","-C",str(kernel/"common"),"show",f"{commit}:include/linux/platform_device.h"],text=True)
assert re.search(r"void\s*\(\*remove\)\s*\(struct platform_device\s*\*\s*(?:\w+)?\s*\)",platform), "Expected 6.18 void platform remove callback"
def patch(rel,old,new):
    p=pkg/rel
    src=p.read_text()
    assert src.count(old)==1,(rel,old)
    dst=src.replace(old,new,1)
    p.write_text(dst)
    (out/("phase9b-"+rel.replace("/","_")+".patch")).write_text("".join(difflib.unified_diff(
        src.splitlines(keepends=True),dst.splitlines(keepends=True),fromfile="a/"+rel,tofile="b/"+rel)))
smd=(pkg/"qcom_smd.c").read_text()
assert re.search(r"static void qcom_smd_remove\(struct platform_device\s*\*\s*pdev\)",smd)
patch("qcom_smd.c",".remove_new = qcom_smd_remove,",".remove = qcom_smd_remove,")
adc="include/linux/iio/adc/qcom-vadc-common.h"
hdr=(pkg/adc).read_text()
assert all(x in hdr for x in ("SCALE_HW_CALIB_CUR","full_scale_code_raw","PMIC5_SMB1398_TEMP_CONSTANT","PMIC5_PM2250_S3_DIE_TEMP_CONSTANT","PMIC5_GEN3_USB_IN_I_SCALE_FACTOR","R_PU_10K","struct adc_tm_config"))
patch("qcom-vadc-common.c","#include <linux/iio/adc/qcom-vadc-common.h>","#include \"include/linux/iio/adc/qcom-vadc-common.h\"")
patch(adc,"#include <linux/adc-tm-clients.h>","#include \"../../adc-tm-clients.h\"")
PY
# Use the same SMEM public contract as the verified provider (Phase 7).
h=include/linux/soc/qcom/smem.h
fetch "$h" fb5a2efed9e2f43959ee914b47da2402529e9c71 "$h"
cmp "$PKG/$h" "$KERNEL/op15_phase7/$h"
cmp "$PKG/arch/arm64/include/asm/gunyah.h" "$KERNEL/op15_phase7/arch/arm64/include/asm/gunyah.h"
# Stage the EXACT candidate kernel private headers. Recursively stage quoted
# local header dependencies too; do not copy the OEM private type layouts.
python3 - "$KERNEL" "$PKG" "$OUT" "$KERNEL_SOURCE_COMMIT" <<'PY'
import subprocess, sys, re
from pathlib import Path
kernel,pkg,out = map(Path,sys.argv[1:4])
commit=sys.argv[4]
common=kernel/"common"
def stage(rel,seen,records):
    if rel in seen:
        return
    seen.add(rel)
    src=common/rel
    raw=subprocess.check_output(["git","-C",str(common),"show",f"{commit}:{rel}"])
    assert src.read_bytes()==raw,rel
    dst=pkg/rel
    dst.parent.mkdir(parents=True,exist_ok=True)
    dst.write_bytes(raw)
    sha=subprocess.check_output(["git","hash-object",str(dst)],text=True).strip()
    records.append(f"{sha}\t{rel}\n")
    for h in re.findall(r'^\s*#\s*include\s*"([^"]+\.h)"',raw.decode(),re.M):
        for cand in (src.parent/h,common/h):
            if cand.is_file():
                stage(str(cand.resolve().relative_to(common.resolve())),seen,records)
                break
for name,header in [
    ("qcom_smd","drivers/rpmsg/rpmsg_internal.h"),
    ("qcom_scmi_vendor","drivers/firmware/arm_scmi/common.h")
]:
    records=[]
    try:
        stage(header,set(),records)
    except (OSError,ValueError,AssertionError,subprocess.CalledProcessError) as e:
        (out/f"phase9-{name}-blocked.txt").write_text(f"Exact candidate private headers unavailable: {e}\n")
    (out/f"phase9-{name}-private-headers.tsv").write_text("".join(records))
PY
printf '%s\n' 'This is a source/ABI probe, not a deployment configuration. SMP2P physical firmware channel binding and SCMI CPUCP transport/softdep remain runtime gates; preserve them. No synthetic provider, symbol CRC rewrite or forced loading. Ramdump is deferred: two stock exports absent from the pinned qcom_ramdump.c; identify real source providers first.' > "$OUT/phase9-notes.txt"
cat > "$PKG/smem.defconfig" <<'EOF'
CONFIG_QCOM_SMEM=m
EOF
cat > "$PKG/smd.defconfig" <<'EOF'
CONFIG_QCOM_SMEM=m
CONFIG_RPMSG_QCOM_SMD=m
EOF
# The OEM public header gates declarations on this config. Use its real
# dependencies if the candidate tree does not already define the option.
smd_kconfig=""
if ! git -C common grep -q -E '^config RPMSG_QCOM_SMD$' "$KERNEL_SOURCE_COMMIT" -- drivers/rpmsg/Kconfig; then
  cat > "$PKG/smd.Kconfig" <<'EOF'
config RPMSG_QCOM_SMD
	tristate "Qualcomm Shared Memory Driver (SMD)"
	depends on MAILBOX
	depends on QCOM_SMEM
	select RPMSG
EOF
  smd_kconfig='    kconfig = "smd.Kconfig",'
fi
cat > "$PKG/BUILD.bazel" <<'EOF'
load("//build/kernel/kleaf:kernel.bzl", "ddk_module")

ddk_module(
    name = "qcom_smd",
    srcs = ["qcom_smd.c"],
    hdrs = ["include/linux/soc/qcom/smem.h"] + glob(["drivers/rpmsg/**/*.h"]),
    includes = [".","include"],
    deps = ["//op15_phase7:smem"],
    # SMD_KCONFIG_MARKER
    defconfig = "smd.defconfig",
    out = "qcom_smd.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "smp2p_sleepstate",
    srcs = ["smp2p_sleepstate.c"],
    hdrs = ["include/linux/soc/qcom/smem.h"],
    includes = [".","include"],
    deps = ["//op15_phase7:smem"],
    defconfig = "smem.defconfig",
    out = "smp2p_sleepstate.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "qcom_pil_info",
    srcs = ["qcom_pil_info.c","qcom_pil_info.h"],
    includes = ["."],
    out = "qcom_pil_info.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "gunyah_trace",
    srcs = ["gunyah_trace.c","gunyah_trace.h","hcall_trace.h"],
    hdrs = ["arch/arm64/include/asm/gunyah.h"],
    includes = [".","arch/arm64/include"],
    out = "gunyah_trace.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "qcom_vadc_common",
    srcs = ["qcom-vadc-common.c"],
    hdrs = ["include/linux/iio/adc/qcom-vadc-common.h","include/linux/adc-tm-clients.h"],
    includes = [".","include"],
    out = "qcom-vadc-common.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "qcom_scmi_vendor",
    srcs = ["qcom_scmi_vendor.c"],
    hdrs = ["include/linux/qcom_scmi_vendor.h"] + glob(["drivers/firmware/arm_scmi/**/*.h"]),
    includes = [".","include"],
    out = "qcom_scmi_vendor.ko",
    kernel_build = "//common:kernel_aarch64",
)
EOF
sed -i "s|    # SMD_KCONFIG_MARKER|$smd_kconfig|" "$PKG/BUILD.bazel"
cat > "$OUT/phase9-stock-contract.json" <<'EOF'
{
  "qcom_smd": {
    "module": "qcom_smd.ko",
    "deps": [
      "smem"
    ],
    "exports": [
      "qcom_smd_register_edge",
      "qcom_smd_unregister_edge"
    ],
    "required_provider_imports": {
      "smem": [
        "qcom_smem_get",
        "qcom_smem_get_free_space",
        "qcom_smem_is_available"
      ]
    }
  },
  "smp2p_sleepstate": {
    "module": "smp2p_sleepstate.ko",
    "deps": [
      "smem"
    ],
    "exports": [],
    "required_provider_imports": {
      "smem": [
        "qcom_smem_alloc",
        "qcom_smem_get"
      ]
    }
  },
  "qcom_pil_info": {
    "module": "qcom_pil_info.ko",
    "deps": [],
    "exports": [
      "qcom_pil_info_store",
      "qcom_pil_timeouts_disabled"
    ],
    "required_provider_imports": {}
  },
  "gunyah_trace": {
    "module": "gunyah_trace.ko",
    "deps": [],
    "exports": [],
    "required_provider_imports": {}
  },
  "qcom_vadc_common": {
    "module": "qcom-vadc-common.ko",
    "deps": [],
    "exports": [
      "adc_tm_absolute_rthr_gen3",
      "adc_tm_scale_therm_voltage_100k_gen3",
      "qcom_adc5_avg_samples_from_dt",
      "qcom_adc5_decimation_from_dt",
      "qcom_adc5_hw_scale",
      "qcom_adc5_hw_settle_time_from_dt",
      "qcom_adc5_prescaling_from_dt",
      "qcom_adc_tm5_gen2_temp_res_scale",
      "qcom_adc_tm5_temp_volt_scale",
      "qcom_vadc_decimation_from_dt",
      "qcom_vadc_scale"
    ],
    "required_provider_imports": {}
  },
  "qcom_scmi_vendor": {
    "module": "qcom_scmi_vendor.ko",
    "deps": [],
    "exports": [],
    "required_provider_imports": {}
  }
}
EOF
cp "$PKG/BUILD.bazel" "$OUT/phase9-BUILD.bazel"
for f in "$PKG"/*.defconfig; do cp "$f" "$OUT/phase9-$(basename "$f")"; done
printf 'target\tbuild_rc\tabi_rc\tstock_contract_rc\n' > "$OUT/phase9-results.tsv"
failed=0
test -s "$OUT/phase7-smem-exports.symvers"
test -s "$OUT/cpucp-abi.json"
while read -r target module deps; do
  if [[ -f "$OUT/phase9-$target-blocked.txt" ]]; then
    printf '%s\tblocked\tnot_run\tnot_run\n' "$target" | tee -a "$OUT/phase9-results.tsv"
    failed=1
    continue
  fi
  dep_tables=()
  if [[ "$deps" == smem ]]; then
    dep_tables+=("$OUT/phase7-smem-exports.symvers")
  elif [[ "$deps" != "-" ]]; then
    echo "Unknown dependency set: $deps" >&2
    exit 1
  fi
  rc=0
  abi_rc=not_run
  contract_rc=not_run
  tools/bazel build --config=fast --disk_cache=/home/runner/.cache/bazel \
    --verbose_failures "//op15_phase9:$target" 2>&1 | tee "$OUT/phase9-$target-build.log" || rc=$?
  if [[ "$rc" == 0 ]]; then
    ko="bazel-bin/op15_phase9/$target/$module"
    exports="bazel-bin/op15_phase9/$target/${target}_Module.symvers"
    if [[ -s "$ko" && -f "$exports" ]]; then
      cp "$ko" "$OUT/phase9-$module"
      cp "$exports" "$OUT/phase9-$target-exports.symvers"
      abi_rc=0
      python3 "$ROOT/.github/scripts/op15-probe-abi.py" "$OUT/phase9-$module" "$OUT/Module.symvers" "${dep_tables[@]}" \
        > "$OUT/phase9-$target-abi.json" 2> "$OUT/phase9-$target-abi.stderr" || abi_rc=$?
      if [[ "$abi_rc" == 0 ]]; then
        contract_rc=0
        python3 - "$OUT" "$target" <<'PY' > "$OUT/phase9-$target-contract.json" || contract_rc=$?
import json, sys, subprocess
from pathlib import Path
out=Path(sys.argv[1])
target=sys.argv[2]
expected=json.loads((out/"phase9-stock-contract.json").read_text())[target]
report=json.loads((out/f"phase9-{target}-abi.json").read_text())
exports={l.split()[1] for l in (out/f"phase9-{target}-exports.symvers").read_text().splitlines()}
refs={r["name"]:r for r in report["refs"]}
missing_exports=sorted(set(expected["exports"])-exports)
missing_links={}
for provider,symbols in expected["required_provider_imports"].items():
    table={l.split()[1]:l.split()[2] for l in (out/f"phase7-{provider}-exports.symvers").read_text().splitlines()}
    missing_links[provider]=[s for s in symbols if s not in table or s not in refs or refs[s]["provider"]!=table[s]]
required_core={
    "qcom_smd":["rpmsg_register_device","rpmsg_unregister_device"],
    "smp2p_sleepstate":["qcom_smem_state_get","qcom_smem_state_update_bits","register_pm_notifier"],
    "qcom_pil_info":["of_find_compatible_node","of_address_to_resource"],
    "gunyah_trace":["gunyah_get_info"],
    "qcom_scmi_vendor":["scmi_protocol_register","scmi_protocol_unregister"]
}.get(target,[])
missing_core=[s for s in required_core if s not in refs or refs[s]["provider"]!="vmlinux"]
missing_softdep=[]
if target=="qcom_scmi_vendor":
    mi=subprocess.check_output(["readelf","-p",".modinfo",str(out/f"phase9-{expected['module']}")],text=True)
    if "softdep=pre: qcom_cpucp" not in mi:
        missing_softdep=["qcom_cpucp"]
ok=not missing_exports and not any(missing_links.values()) and not missing_core and not missing_softdep
print(json.dumps(dict(target=target,missing_stock_exports=missing_exports,missing_stock_provider_links=missing_links,missing_core_links=missing_core,missing_softdep=missing_softdep,**{"pass":ok}),indent=2))
sys.exit(0 if ok else 1)
PY
      fi
    else
      rc=99
    fi
  fi
  printf '%s\t%s\t%s\t%s\n' "$target" "$rc" "$abi_rc" "$contract_rc" | tee -a "$OUT/phase9-results.tsv"
  if [[ "$rc" != 0 || "$abi_rc" != 0 || "$contract_rc" != 0 ]]; then failed=1; fi
done < <(python3 - "$OUT/phase9-stock-contract.json" <<'PY'
import sys,json
for target,row in json.load(open(sys.argv[1])).items():
    print(target,row["module"],",".join(row["deps"]) or "-")
PY
)
cmp "$OUT/Module.symvers" "$KERNEL/bazel-bin/common/kernel_aarch64/Module.symvers"
cat "$OUT/phase9-results.tsv"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  { echo '### OP15 Phase 9b: foundation probes (offline only)'; echo '~~~'; cat "$OUT/phase9-results.tsv"; echo '~~~'; } >> "$GITHUB_STEP_SUMMARY"
fi
exit "$failed"
