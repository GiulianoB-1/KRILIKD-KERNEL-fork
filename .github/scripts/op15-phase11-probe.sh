#!/usr/bin/env bash
# Phase 11b: downstream SCM, display/USB and QMI providers. Offline only.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
KERNEL="$ROOT/kernel"
OUT="$ROOT/op15-vendor-probe"
PKG="$KERNEL/op15_phase11"
PIN=d56830f69fa7cdda22716d65c8a7c89848938cf2
BASE="https://raw.githubusercontent.com/OnePlusOSS/android_kernel_oneplus_sm8850/$PIN"
mkdir -p "$PKG" "$OUT"
cd "$KERNEL"
printf '%s\n' 'Phase 11b: offline source and ABI probes. No boot or flash.' > "$OUT/phase11-status.txt"
printf '%s\n' "$BASE" > "$OUT/phase11-source-origins.txt"
fetch() {
  local path="$1" sha="$2" dest="$3"
  mkdir -p "$PKG/$(dirname "$dest")"
  curl -fsSL --retry 3 "$BASE/$path" -o "$PKG/$dest"
  test "$(git hash-object "$PKG/$dest")" = "$sha"
  printf '%s\t%s\t%s\n' "$sha" "$path" "$dest" >> "$OUT/phase11-source-blobs.tsv"
}
fetch drivers/soc/qcom/mdt_loader.c 0d55595c79cc4e81941e362bba2a6bbc432c02f5 mdt_loader.c
fetch include/linux/soc/qcom/mdt_loader.h f6b4dfc1d456bb72359d190834a2e54a10394064 include/linux/soc/qcom/mdt_loader.h
fetch drivers/soc/qcom/panel_event_notifier.c 94591a00501b12bb8f824c5588d3ff86fb21ee34 panel_event_notifier.c
fetch include/linux/soc/qcom/panel_event_notifier.h 7b0da2fe675ad8d81fd1d3a932d0beb52040004f include/linux/soc/qcom/panel_event_notifier.h
fetch drivers/usb/repeater/repeater.c a21200075b210ade26a9042e5db5edff31859078 repeater.c
fetch include/linux/usb/repeater.h 7280a0a3a1a7c24b824d265d15bd6112a98bc04d include/linux/usb/repeater.h
fetch drivers/usb/redriver/redriver.c 41d13c89924b803a44bd6a6076c384262bbd2e3b redriver.c
fetch include/linux/usb/redriver.h 12632184315d74ee38066f87dee3b96206006b83 include/linux/usb/redriver.h
fetch drivers/perf/arm_smmu_pmu.c 551092a627119bb8fc8483e069e269a7db72b52e arm_smmu_pmu.c
fetch drivers/soc/qcom/secure_buffer.c b99a1ed1e9cde6f3bcc0a46a266b31b072fdbe87 secure_buffer.c
fetch drivers/soc/qcom/trace_secure_buffer.h 4f70f269251377139121073359855cd8c55d53ec trace_secure_buffer.h
fetch drivers/soc/qcom/qmi_interface.c cf550c9c80b32b438e4cd0d9dbf140e9f7ae9910 qmi_interface.c
fetch drivers/soc/qcom/qmi_encdec.c bec7917f6f33c4318afba471ade1d2d29cc65ea2 qmi_encdec.c
fetch include/linux/soc/qcom/qmi.h e0d8115a4b2c6394d4f2426eb05739862674aecf include/linux/soc/qcom/qmi.h
fetch drivers/soc/qcom/Kconfig 82776a929f4b4e460ff037018343c1f5186c50cb proof/drivers/soc/qcom/Kconfig
fetch drivers/usb/repeater/Kconfig c1b8ce62c586a6ec4b3c4e209022fc11144c0e89 proof/drivers/usb/repeater/Kconfig
fetch drivers/usb/redriver/Kconfig 7832439317742a2c8b08220c9650e97e86722be1 proof/drivers/usb/redriver/Kconfig
# Use Phase 10b's exact validated public header set for downstream SCM users.
# No alternate secure-memory implementations or fabricated declarations.
while IFS= read -r -d '' h; do
  rel="${h#"$KERNEL/op15_phase10/"}"
  mkdir -p "$PKG/$(dirname "$rel")"
  cp "$h" "$PKG/$rel"
  cmp "$h" "$PKG/$rel"
  printf '%s\t%s\n' "$(git hash-object "$h")" "$rel" >> "$OUT/phase11-phase10-headers.tsv"
done < <(find "$KERNEL/op15_phase10/include" -type f -name '*.h' -print0)
# Explicitly select pinned headers; keep existing type layouts and algorithms.
# Trace re-inclusion path is the DDK directory, not the OEM source tree.
python3 - "$PKG" "$OUT" <<'PY'
import difflib,os,re,sys
from pathlib import Path
pkg,out=map(Path,sys.argv[1:])
for p in sorted(pkg.glob("*")):
    if p.suffix not in (".c",".h"): continue
    old=p.read_text()
    def local(m):
        h=pkg/"include"/m.group(1)
        return '#include "'+os.path.relpath(h,p.parent)+'"' if h.is_file() else m.group(0)
    new=re.sub(r'^#include <([^>]+)>',local,old,flags=re.M)
    if p.name=="trace_secure_buffer.h":
        anchor="#define TRACE_INCLUDE_PATH ../../drivers/soc/qcom/"
        assert new.count(anchor)==1
        new=new.replace(anchor,"#define TRACE_INCLUDE_PATH .",1)
    if old!=new:
        p.write_text(new)
        (out/("phase11-"+p.name+".patch")).write_text("".join(difflib.unified_diff(old.splitlines(keepends=True),new.splitlines(keepends=True),fromfile="a/"+p.name,tofile="b/"+p.name)))
PY
# Phase 11b: Linux 6.18 compatibility fixes for the two failed sources.
# Preserve the SMMU event callback and secure-buffer page count/order.
# nth_page() was removed upstream; the target uses a linear vmemmap and
# the candidate scatterlist iterator itself uses page-pointer arithmetic.
grep -qx 'CONFIG_SPARSEMEM_VMEMMAP=y' "$OUT/kernel-final.config"
python3 - "$PKG" "$OUT" "$KERNEL_SOURCE_COMMIT" <<'PY'
from pathlib import Path
import difflib,re,subprocess,sys
pkg,out=map(Path,sys.argv[1:3])
commit=sys.argv[3]
header=subprocess.check_output(["git","-C","common","show",f"{commit}:include/linux/scatterlist.h"],text=True)
proof=re.search(r"static inline struct page\s*\*\s*sg_page_iter_page\s*\([^)]*\)\s*\{\s*return\s+sg_page\(piter->sg\)\s*\+\s*piter->sg_pgoffset\s*;\s*\}",header)
assert proof, "Candidate scatterlist page arithmetic was not verified"
(out/"phase11b-scatterlist-proof.txt").write_text(commit+"\n"+proof.group(0)+"\n")
def patch(name,old,new):
    p=pkg/name
    src=p.read_text()
    assert src.count(old)==1,(name,old)
    dst=src.replace(old,new,1)
    p.write_text(dst)
    (out/("phase11b-"+name+".patch")).write_text("".join(difflib.unified_diff(src.splitlines(keepends=True),dst.splitlines(keepends=True),fromfile="a/"+name,tofile="b/"+name)))
s=(pkg/"arm_smmu_pmu.c").read_text()
assert len(re.findall(r"\bsmmu_pmu_event_show\b",s))==2
assert re.search(r"__ATTR\(_name,\s*0444,\s*smmu_pmu_event_show,\s*NULL\)",s)
assert not re.search(r"EXPORT_SYMBOL(?:_[A-Z]+)*\(\s*smmu_pmu_event_show\b",s)
patch("arm_smmu_pmu.c","ssize_t smmu_pmu_event_show(struct device *dev,","static ssize_t smmu_pmu_event_show(struct device *dev,")
s=(pkg/"secure_buffer.c").read_text()
assert re.search(r"for_each_sg\(table->sgl,\s*sg,\s*table->nents,\s*i\)\s*\{\s*npages\s*=\s*sg->length\s*/\s*PAGE_SIZE;\s*if\s*\(sg->length\s*%\s*PAGE_SIZE\)\s*npages\+\+;\s*while\s*\(npages--\)\s*set_page_private\(nth_page\(sg_page\(sg\),\s*npages\),\s*flag\);",s)
patch("secure_buffer.c","set_page_private(nth_page(sg_page(sg), npages), flag);","set_page_private(sg_page(sg) + npages, flag);")
PY
# Reuse an actual candidate Kconfig definition when available. When absent,
# extract the exact OEM declaration (including dependencies) from pinned Kconfig.
# Hidden symbols are selected through an isolated probe only.
python3 - "$PKG" "$OUT" "$KERNEL_SOURCE_COMMIT" <<'PY'
from pathlib import Path
import re,subprocess,sys
pkg,out=map(Path,sys.argv[1:3])
commit=sys.argv[3]
configs={
 "mdt_loader":("QCOM_MDT_LOADER","drivers/soc/qcom/Kconfig"),
 "secure_buffer":("QCOM_SECURE_BUFFER","drivers/soc/qcom/Kconfig"),
 "panel_event_notifier":("QCOM_PANEL_EVENT_NOTIFIER","drivers/soc/qcom/Kconfig"),
 "repeater":("USB_REPEATER","drivers/usb/repeater/Kconfig"),
 "redriver":("USB_REDRIVER","drivers/usb/redriver/Kconfig"),
 "qmi_helpers":("QCOM_QMI_HELPERS","drivers/soc/qcom/Kconfig"),
}
for name,(symbol,rel) in configs.items():
    found=subprocess.run(["git","-C","common","grep","-n","-E",r"^(menu)?config "+symbol+r"[ \t]*$",commit,"--","*Kconfig*"],capture_output=True,text=True)
    assert found.returncode in (0,1),found.stderr
    definition=""
    if found.returncode==1:
        text=(pkg/"proof"/rel).read_text()
        matches=re.findall(r"(?ms)^config "+symbol+r"\s*\n.*?(?=^(?:config |menuconfig |endmenu\b|source )|\Z)",text)
        assert len(matches)==1,(symbol,len(matches))
        # Preserve OEM Kconfig declaration and dependencies; strip trailing
        # unrelated comments or blank lines only if needed by Kconfig.
        definition=matches[0].rstrip()+"\n\n"
    else:
        (out/f"phase11-{name}-candidate-config.txt").write_text(found.stdout)
    sel="OP15_PROBE_"+name.upper()
    kc=definition+f'config {sel}\n\ttristate "Offline {name} module probe"\n\tselect {symbol}\n'
    dc=f"CONFIG_{sel}=m\nCONFIG_{symbol}=m\n"
    (pkg/f"{name}.Kconfig").write_text(kc)
    (pkg/f"{name}.defconfig").write_text(dc)
    (out/f"phase11-{name}.Kconfig").write_text(kc)
    (out/f"phase11-{name}.defconfig").write_text(dc)
PY
cat > "$PKG/BUILD.bazel" <<'EOF'
load("//build/kernel/kleaf:kernel.bzl", "ddk_module")

ddk_module(
    name = "mdt_loader",
    srcs = ["mdt_loader.c"],
    hdrs = ["include/linux/soc/qcom/mdt_loader.h"] + glob(["include/linux/firmware/qcom/**/*.h","include/linux/gunyah/**/*.h","include/linux/qtee_shmbridge.h","include/linux/qti-lcp-ppddr.h","include/soc/qcom/**/*.h","include/dt-bindings/firmware/**/*.h"]),
    includes = [".","include"],
    deps = ["//op15_phase10:qcom_scm"],
    kconfig = "mdt_loader.Kconfig",
    defconfig = "mdt_loader.defconfig",
    out = "mdt_loader.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "arm_smmu_pmu",
    srcs = ["arm_smmu_pmu.c"],
    hdrs = [] + glob(["include/linux/firmware/qcom/**/*.h","include/linux/gunyah/**/*.h","include/linux/qtee_shmbridge.h","include/linux/qti-lcp-ppddr.h","include/soc/qcom/**/*.h","include/dt-bindings/firmware/**/*.h"]),
    includes = [".","include"],
    deps = ["//op15_phase10:qcom_scm"],
    out = "arm_smmu_pmu.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "secure_buffer",
    srcs = ["secure_buffer.c","trace_secure_buffer.h"],
    hdrs = [] + glob(["include/linux/firmware/qcom/**/*.h","include/linux/gunyah/**/*.h","include/linux/qtee_shmbridge.h","include/linux/qti-lcp-ppddr.h","include/soc/qcom/**/*.h","include/dt-bindings/firmware/**/*.h"]),
    includes = [".","include"],
    deps = ["//op15_phase8:gh_rm_drv","//op15_phase10:qcom_scm"],
    kconfig = "secure_buffer.Kconfig",
    defconfig = "secure_buffer.defconfig",
    out = "secure_buffer.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "panel_event_notifier",
    srcs = ["panel_event_notifier.c"],
    hdrs = ["include/linux/soc/qcom/panel_event_notifier.h"],
    includes = [".","include"],
    kconfig = "panel_event_notifier.Kconfig",
    defconfig = "panel_event_notifier.defconfig",
    out = "panel_event_notifier.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "repeater",
    srcs = ["repeater.c"],
    hdrs = ["include/linux/usb/repeater.h"],
    includes = [".","include"],
    kconfig = "repeater.Kconfig",
    defconfig = "repeater.defconfig",
    out = "repeater.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "redriver",
    srcs = ["redriver.c"],
    hdrs = ["include/linux/usb/redriver.h"],
    includes = [".","include"],
    kconfig = "redriver.Kconfig",
    defconfig = "redriver.defconfig",
    out = "redriver.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "qmi_helpers",
    visibility = ["//op15_phase12:__pkg__"],
    srcs = ["qmi_interface.c","qmi_encdec.c"],
    hdrs = ["include/linux/soc/qcom/qmi.h"],
    includes = [".","include"],
    kconfig = "qmi_helpers.Kconfig",
    defconfig = "qmi_helpers.defconfig",
    out = "qmi_helpers.ko",
    kernel_build = "//common:kernel_aarch64",
)

EOF
cp "$PKG/BUILD.bazel" "$OUT/phase11-BUILD.bazel"
cat > "$OUT/phase11-stock-contract.json" <<'EOF'
{
  "mdt_loader": {
    "module": "mdt_loader.ko",
    "deps": [
      "qcom_scm"
    ],
    "exports": [
      "qcom_mdt_get_size",
      "qcom_mdt_load",
      "qcom_mdt_load_no_init",
      "qcom_mdt_pas_init",
      "qcom_mdt_read_metadata"
    ],
    "required_provider_imports": {
      "qcom_scm": [
        "qcom_scm_pas_init_image",
        "qcom_scm_pas_mem_setup",
        "qcom_scm_pas_metadata_release",
        "qcom_scm_pas_shutdown"
      ]
    }
  },
  "arm_smmu_pmu": {
    "module": "arm_smmu_pmu.ko",
    "deps": [
      "qcom_scm"
    ],
    "exports": [],
    "required_provider_imports": {
      "qcom_scm": [
        "qcom_scm_io_writel"
      ]
    }
  },
  "secure_buffer": {
    "module": "secure_buffer.ko",
    "deps": [
      "gh_rm_drv",
      "qcom_scm"
    ],
    "exports": [
      "hyp_assign_table",
      "msm_secure_get_vmid_perms",
      "msm_secure_vmid_to_string"
    ],
    "required_provider_imports": {
      "gh_rm_drv": [
        "gh_rm_needs_hyp_assign"
      ],
      "qcom_scm": [
        "qcom_scm_assign_mem_regions"
      ]
    }
  },
  "panel_event_notifier": {
    "module": "panel_event_notifier.ko",
    "deps": [],
    "exports": [
      "panel_event_notification_trigger",
      "panel_event_notifier_register",
      "panel_event_notifier_unregister"
    ],
    "required_provider_imports": {}
  },
  "repeater": {
    "module": "repeater.ko",
    "deps": [],
    "exports": [
      "devm_usb_get_repeater_by_node",
      "devm_usb_get_repeater_by_phandle",
      "usb_add_repeater_dev",
      "usb_get_repeater_by_node",
      "usb_get_repeater_by_phandle",
      "usb_put_repeater",
      "usb_remove_repeater_dev"
    ],
    "required_provider_imports": {}
  },
  "redriver": {
    "module": "redriver.ko",
    "deps": [],
    "exports": [
      "usb_add_redriver",
      "usb_get_redriver_by_phandle",
      "usb_put_redriver",
      "usb_redriver_gadget_pullup_enter",
      "usb_redriver_gadget_pullup_exit",
      "usb_redriver_host_powercycle",
      "usb_redriver_notify_connect",
      "usb_redriver_notify_disconnect",
      "usb_redriver_release_lanes",
      "usb_remove_redriver"
    ],
    "required_provider_imports": {}
  },
  "qmi_helpers": {
    "module": "qmi_helpers.ko",
    "deps": [],
    "exports": [
      "qmi_add_lookup",
      "qmi_add_server",
      "qmi_decode_message",
      "qmi_encode_message",
      "qmi_handle_init",
      "qmi_handle_release",
      "qmi_response_type_v01_ei",
      "qmi_send_indication",
      "qmi_send_request",
      "qmi_send_response",
      "qmi_txn_cancel",
      "qmi_txn_init",
      "qmi_txn_wait"
    ],
    "required_provider_imports": {}
  }
}
EOF
printf '%s\n' 'Offline only. QMI still requires the real QRTR transport at runtime. SCM/PAS, secure-buffer ownership and SMMU secure programming require separate firmware, DT and device validation. Panel notifier client/event layout and callback lifecycle require consumer checks. LLCC deferred: publicly available source lacks the stock socinfo_get_subpart_info link. No fake providers, disabled diagnostics, forced loading or flashing.' > "$OUT/phase11-notes.txt"
printf 'target\tbuild_rc\tabi_rc\tstock_contract_rc\n' > "$OUT/phase11-results.tsv"
failed=0
while read -r target module deps; do
  tables=()
  if [[ "$deps" != "-" ]]; then
    tables+=("$OUT/phase10-qcom_scm-exports.symvers" "$OUT/phase8-gh_rm_drv-exports.symvers")
    for leaf in gh_arm_drv gh_dbl gh_msgq; do tables+=("$OUT/phase7-$leaf-exports.symvers"); done
    for table in "${tables[@]}"; do test -s "$table"; done
  fi
  rc=0; abi_rc=not_run; contract_rc=not_run
  tools/bazel build --config=fast --disk_cache=/home/runner/.cache/bazel --verbose_failures "//op15_phase11:$target" 2>&1 | tee "$OUT/phase11-$target-build.log" || rc=$?
  if [[ "$rc" == 0 ]]; then
    ko="bazel-bin/op15_phase11/$target/$module"
    exports="bazel-bin/op15_phase11/$target/${target}_Module.symvers"
    if [[ -s "$ko" && -f "$exports" ]]; then
      cp "$ko" "$OUT/phase11-$module"
      cp "$exports" "$OUT/phase11-$target-exports.symvers"
      abi_rc=0
      python3 "$ROOT/.github/scripts/op15-probe-abi.py" "$OUT/phase11-$module" "$OUT/Module.symvers" "${tables[@]}" > "$OUT/phase11-$target-abi.json" 2> "$OUT/phase11-$target-abi.stderr" || abi_rc=$?
      if [[ "$abi_rc" == 0 ]]; then
        contract_rc=0
        python3 - "$OUT" "$target" <<'PY' > "$OUT/phase11-$target-contract.json" || contract_rc=$?
import json,sys
from pathlib import Path
out=Path(sys.argv[1]); target=sys.argv[2]
expected=json.loads((out/"phase11-stock-contract.json").read_text())[target]
report=json.loads((out/f"phase11-{target}-abi.json").read_text())
exports={l.split()[1] for l in (out/f"phase11-{target}-exports.symvers").read_text().splitlines()}
missing=sorted(set(expected["exports"])-exports)
extra=sorted(exports-set(expected["exports"]))
refs={r["name"]:r for r in report["refs"]}
links={}
for dep,names in expected["required_provider_imports"].items():
    phase="phase10" if dep=="qcom_scm" else "phase8"
    provider={l.split()[1]:l.split()[2] for l in (out/f"{phase}-{dep}-exports.symvers").read_text().splitlines()}
    links[dep]=[n for n in names if n not in provider or n not in refs or refs[n]["provider"]!=provider[n] or refs[n]["status"]!="match"]
actual_deps={d.replace("-","_") for d in report["depends"].split(",") if d}
missing_deps=sorted(set(expected["deps"])-actual_deps)
ok=not missing and not any(links.values()) and not missing_deps
print(json.dumps({"target":target,"missing_stock_exports":missing,"additional_exports":extra,"missing_stock_provider_links":links,"missing_stock_direct_dependencies":missing_deps,"pass":ok,"scope":"Offline only; runtime requirements not verified."},indent=2))
sys.exit(0 if ok else 1)
PY
      fi
    else
      rc=99
    fi
  fi
  printf '%s\t%s\t%s\t%s\n' "$target" "$rc" "$abi_rc" "$contract_rc" | tee -a "$OUT/phase11-results.tsv"
  if [[ "$rc" != 0 || "$abi_rc" != 0 || "$contract_rc" != 0 ]]; then failed=1; fi
done < <(python3 - "$OUT/phase11-stock-contract.json" <<'PY'
import json,sys
for t,m in json.load(open(sys.argv[1])).items():
    print(t,m["module"],",".join(m["deps"]) or "-")
PY
)
cmp "$OUT/Module.symvers" "$KERNEL/bazel-bin/common/kernel_aarch64/Module.symvers"
cat "$OUT/phase11-results.tsv"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  { echo '### OP15 Phase 11b: downstream providers (offline only)'; echo '~~~'; cat "$OUT/phase11-results.tsv"; echo '~~~'; } >> "$GITHUB_STEP_SUMMARY"
fi
exit "$failed"
