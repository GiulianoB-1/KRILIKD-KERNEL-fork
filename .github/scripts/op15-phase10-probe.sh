#!/usr/bin/env bash
# Phase 10b: SCM provider source/ABI probe only. Never load or flash.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
KERNEL="$ROOT/kernel"
OUT="$ROOT/op15-vendor-probe"
PKG="$KERNEL/op15_phase10"
PIN=0cfd948c0d9507d0bc04706f6f919a25787c2d89
COMMON_PIN=150cab866c6632d4b38d7cc323169b2fd9c9660d
BASE="https://raw.githubusercontent.com/OnePlusOSS/android_kernel_oneplus_sm8850/$PIN"
COMMON_BASE="https://raw.githubusercontent.com/OnePlusOSS/android_kernel_common_oneplus_sm8850/$COMMON_PIN"
mkdir -p "$PKG" "$OUT"
cd "$KERNEL"
printf '%s\n' "Phase 10b: SCM offline only. Sibling OP15T source, not exact OP15 Android 17 source." > "$OUT/phase10-status.txt"
printf '%s\n' "$BASE" "$COMMON_BASE" > "$OUT/phase10-source-origins.txt"
fetch() {
  local base="$1" path="$2" sha="$3" dest="$4"
  mkdir -p "$PKG/$(dirname "$dest")"
  curl -fsSL --retry 3 "$base/$path" -o "$PKG/$dest"
  test "$(git hash-object "$PKG/$dest")" = "$sha"
  printf '%s\t%s\t%s\t%s\n' "$base" "$sha" "$path" "$dest" >> "$OUT/phase10-source-blobs.tsv"
}
# The older OP15 source lacks four stock exports. Use the public SM8850
# sibling revision with their actual implementations; retain provenance.
fetch "$BASE" drivers/firmware/qcom/qcom_scm.c cd44f248187d76bcc7883f29331f46f19e3d1375 qcom_scm.c
fetch "$BASE" drivers/firmware/qcom/qcom_scm.h a96bd84e73a875454cb90b8b806ace868147725e qcom_scm.h
fetch "$BASE" drivers/firmware/qcom/qcom_scm-smc.c cb9d0a26e8206b2d65852a394a7b986e8f4597ea qcom_scm-smc.c
fetch "$BASE" drivers/firmware/qcom/qcom_scm-legacy.c c3f5fe6014d4336da7ed8ce609186f2f1f13a442 qcom_scm-legacy.c
fetch "$BASE" drivers/firmware/qcom/qcom_tzmem.c 05bdeaedb5aa904c5bfd09394e75debf747a6786 qcom_tzmem.c
fetch "$BASE" drivers/firmware/qcom/qcom_tzmem.h 8fa8a3eb940e2837c5daf9e836a5aad97d38406f qcom_tzmem.h
fetch "$BASE" drivers/firmware/qcom/qtee_shmbridge.c 6850814b1ee4803affc1c36b23f7d1979b101d98 qtee_shmbridge.c
fetch "$BASE" drivers/firmware/qcom/qtee_shmbridge_internal.h 1458fa0825ed34076130ded3d630a1d838e6323c qtee_shmbridge_internal.h
fetch "$BASE" drivers/firmware/qcom/lcp-ppddr-internal.h ee7a902ff2ad4a1cc4840e49d86c47c3ddc078ee lcp-ppddr-internal.h
fetch "$BASE" include/linux/firmware/qcom/qcom_scm.h 07219e8cb2cc28a8aefd87b2c70802f9563651b7 include/linux/firmware/qcom/qcom_scm.h
fetch "$BASE" include/linux/firmware/qcom/qcom_tzmem.h 48ac0e5454c7fcb1f763d4881e284ad07cad40b6 include/linux/firmware/qcom/qcom_tzmem.h
fetch "$BASE" include/linux/firmware/qcom/qcom_scm_hab.h ed826089e4c260570090658fc279d1f623ea2e1f include/linux/firmware/qcom/qcom_scm_hab.h
fetch "$BASE" include/linux/qtee_shmbridge.h a71fa2d8c0a76a4704061276179535a11a5ebcd9 include/linux/qtee_shmbridge.h
fetch "$BASE" include/linux/qti-lcp-ppddr.h 98d4bd266041809cc8ec9be4620b483b8faf3661 include/linux/qti-lcp-ppddr.h
fetch "$BASE" include/soc/qcom/qseecom_scm.h 7f7eb3c307f28659cee7e896883f2682545c8f7a include/soc/qcom/qseecom_scm.h
fetch "$BASE" include/soc/qcom/secure_buffer.h 827a531766a87aaa873615f44f177b2962d4bb57 include/soc/qcom/secure_buffer.h
fetch "$COMMON_BASE" include/dt-bindings/firmware/qcom,scm.h 6de8b08e1e799b2915588c2e74f686a7defcf173 include/dt-bindings/firmware/qcom,scm.h
# Keep the exact validated RM public header, including Phase 7 declaration.
for h in include/linux/gunyah/gh_rm_drv.h include/linux/gunyah/gh_common.h include/linux/gunyah/gh_errno.h; do
  mkdir -p "$PKG/$(dirname "$h")"
  cp "$KERNEL/op15_phase8/$h" "$PKG/$h"
  printf '%s\t%s\n' "$(git hash-object "$PKG/$h")" "$h" >> "$OUT/phase10-rm-headers.tsv"
done
# Explicit local OEM public contracts avoid accidental fallback to upstream
# declarations. No changed firmware calls, ownership rules or data layouts.
python3 - "$PKG" "$OUT" <<'PY'
from pathlib import Path
import os, re, difflib, sys
pkg,out=map(Path,sys.argv[1:])
for p in sorted(pkg.rglob("*")):
    if p.suffix not in (".c", ".h"):
        continue
    old=p.read_text()
    def local(m):
        h=pkg/"include"/m.group(1)
        return '#include "'+os.path.relpath(h,p.parent)+'"' if h.is_file() else m.group(0)
    new=re.sub(r'^#include <([^>]+)>',local,old,flags=re.M)
    if p.name=="qcom_scm.c":
        assert new.count("#include <include/linux/arm-smccc.h>\n")==1
        assert "#include <linux/arm-smccc.h>" in new
        new=new.replace("#include <include/linux/arm-smccc.h>\n","",1)
    if old!=new:
        rel=str(p.relative_to(pkg))
        p.write_text(new)
        (out/("phase10-"+rel.replace("/","_")+".patch")).write_text("".join(difflib.unified_diff(old.splitlines(keepends=True),new.splitlines(keepends=True),fromfile="a/"+rel,tofile="b/"+rel)))
PY
# Phase 10b: 6.18 requires declarations for non-static functions.
# Keep both original functions and linkage. The source definitions, not
# guessed signatures, are the authority; no warning suppression or exports.
python3 - "$PKG" "$OUT" <<'PY'
import difflib,re,sys
from pathlib import Path
pkg,out=map(Path,sys.argv[1:])
source=(pkg/"qcom_scm.c").read_text()
p=pkg/"qcom_scm.h"
old=p.read_text()
declarations=[
    "int __qcom_scm_get_feat_version(struct device *dev, u64 feat_id, u64 *version)",
    "void qcom_scm_halt_spmi_pmic_arbiter(void)",
]
for decl in declarations:
    assert source.count(decl+"\n{")==1,decl
    assert decl+";" not in old,decl
    name=re.search(r"\b(\w+)\(",decl).group(1)
    assert not re.search(r"EXPORT_SYMBOL(?:_[A-Z]+)*\(\s*"+name+r"\s*[,)]",source),name
anchor="struct qcom_tzmem_pool *qcom_scm_get_tzmem_pool(void);\n"
assert old.count(anchor)==1
new=old.replace(anchor,anchor+"\n"+"\n".join(d+";" for d in declarations)+"\n",1)
p.write_text(new)
(out/"phase10b-scm-prototypes.patch").write_text("".join(difflib.unified_diff(old.splitlines(keepends=True),new.splitlines(keepends=True),fromfile="a/qcom_scm.h",tofile="b/qcom_scm.h")))
PY
# Candidate Kconfig is authoritative. SCM is hidden and must be selected
# by the isolated probe target; SHMBRIDGE is necessary for stock TZMem exports.
git -C common show "$KERNEL_SOURCE_COMMIT:drivers/firmware/qcom/Kconfig" > "$OUT/phase10-candidate-scm.Kconfig"
cat > "$PKG/qcom_scm.Kconfig" <<'EOF'
config OP15_SCM_PROBE
	tristate "Offline OnePlus SCM module probe"
	select QCOM_SCM
EOF
cat > "$PKG/qcom_scm.defconfig" <<'EOF'
CONFIG_OP15_SCM_PROBE=m
CONFIG_QCOM_SCM=m
CONFIG_QCOM_TZMEM=m
CONFIG_QCOM_TZMEM_MODE_SHMBRIDGE=y
# CONFIG_QCOM_TZMEM_MODE_GENERIC is not set
CONFIG_GH_RM_DRV=m
EOF
cat > "$PKG/BUILD.bazel" <<'EOF'
load("//build/kernel/kleaf:kernel.bzl", "ddk_module")

ddk_module(
    name = "qcom_scm",
    visibility = ["//op15_phase11:__pkg__", "//op15_phase12:__pkg__"],
    srcs = ["qcom_scm.c","qcom_scm-smc.c","qcom_scm-legacy.c","qcom_tzmem.c","qtee_shmbridge.c","qcom_scm.h","qcom_tzmem.h","qtee_shmbridge_internal.h","lcp-ppddr-internal.h"],
    hdrs = glob(["include/**/*.h"]),
    includes = [".","include"],
    deps = ["//op15_phase8:gh_rm_drv"],
    kconfig = "qcom_scm.Kconfig",
    defconfig = "qcom_scm.defconfig",
    out = "qcom-scm.ko",
    kernel_build = "//common:kernel_aarch64",
)
EOF
cp "$PKG/BUILD.bazel" "$OUT/phase10-BUILD.bazel"
cp "$PKG/qcom_scm.Kconfig" "$OUT/phase10-qcom_scm.Kconfig"
cp "$PKG/qcom_scm.defconfig" "$OUT/phase10-qcom_scm.defconfig"
cat > "$OUT/phase10-stock-contract.json" <<'EOF'
{
  "module": "qcom-scm.ko",
  "source": "OnePlus 15T SM8850 sibling",
  "exports": [
    "devm_qcom_tzmem_pool_new",
    "qcom_scm_assign_dump_table_region",
    "qcom_scm_assign_mem",
    "qcom_scm_assign_mem_regions",
    "qcom_scm_camera_protect_all",
    "qcom_scm_camera_protect_phy_lanes",
    "qcom_scm_camera_update_camnoc_qos",
    "qcom_scm_cfg_pddr_protected_region",
    "qcom_scm_clear_ice_key",
    "qcom_scm_config_cpu_errata",
    "qcom_scm_config_set_ice_key",
    "qcom_scm_cpu_power_down",
    "qcom_scm_create_shm_bridge",
    "qcom_scm_dcvs_ca_available",
    "qcom_scm_dcvs_core_available",
    "qcom_scm_dcvs_init_ca_v2",
    "qcom_scm_dcvs_init_v2",
    "qcom_scm_dcvs_reset",
    "qcom_scm_dcvs_update",
    "qcom_scm_dcvs_update_ca_v2",
    "qcom_scm_dcvs_update_v2",
    "qcom_scm_delete_shm_bridge",
    "qcom_scm_derive_sw_secret",
    "qcom_scm_disable_sdi",
    "qcom_scm_enable_shm_bridge",
    "qcom_scm_get_download_mode",
    "qcom_scm_get_sec_dump_state",
    "qcom_scm_get_tz_feat_id_version",
    "qcom_scm_get_tz_log_feat_id",
    "qcom_scm_gpu_init_regs",
    "qcom_scm_hdcp_available",
    "qcom_scm_hdcp_req",
    "qcom_scm_ice_available",
    "qcom_scm_ice_invalidate_key",
    "qcom_scm_ice_set_key",
    "qcom_scm_invoke_ack_doorbell",
    "qcom_scm_invoke_callback_response",
    "qcom_scm_invoke_smc",
    "qcom_scm_invoke_smc_legacy",
    "qcom_scm_io_readl",
    "qcom_scm_io_reset",
    "qcom_scm_io_writel",
    "qcom_scm_iommu_secure_ptbl_init",
    "qcom_scm_iommu_secure_ptbl_size",
    "qcom_scm_iommu_set_cp_pool_size",
    "qcom_scm_iommu_set_pt_format",
    "qcom_scm_is_available",
    "qcom_scm_is_mode_switch_available",
    "qcom_scm_is_secure_wdog_trigger_available",
    "qcom_scm_kgsl_dcvs_tuning",
    "qcom_scm_kgsl_init_regs",
    "qcom_scm_kgsl_set_smmu_aperture",
    "qcom_scm_kgsl_set_smmu_lpac_aperture",
    "qcom_scm_lmh_dcvsh",
    "qcom_scm_lmh_dcvsh_available",
    "qcom_scm_lmh_fetch_data",
    "qcom_scm_lmh_profile_change",
    "qcom_scm_mem_protect_region_id",
    "qcom_scm_mem_protect_sd_ctrl",
    "qcom_scm_mem_protect_video_var",
    "qcom_scm_ocmem_lock",
    "qcom_scm_ocmem_lock_available",
    "qcom_scm_ocmem_unlock",
    "qcom_scm_pas_auth_and_reset",
    "qcom_scm_pas_init_image",
    "qcom_scm_pas_mem_setup",
    "qcom_scm_pas_metadata_release",
    "qcom_scm_pas_shutdown",
    "qcom_scm_pas_shutdown_retry",
    "qcom_scm_pas_supported",
    "qcom_scm_phy_update_scm_level_shifter",
    "qcom_scm_qseecom_call",
    "qcom_scm_qsmmu500_wait_safe_toggle",
    "qcom_scm_query_encrypted_log_feature",
    "qcom_scm_query_log_status",
    "qcom_scm_query_tz_time",
    "qcom_scm_register_qsee_log_buf",
    "qcom_scm_request_encrypted_log",
    "qcom_scm_restore_sec_cfg",
    "qcom_scm_restore_sec_cfg_available",
    "qcom_scm_sec_wdog_deactivate",
    "qcom_scm_sec_wdog_trigger",
    "qcom_scm_set_cold_boot_addr",
    "qcom_scm_set_download_mode",
    "qcom_scm_set_gic_cpuclass",
    "qcom_scm_set_remote_state",
    "qcom_scm_set_warm_boot_addr",
    "qcom_scm_shm_bridge_create",
    "qcom_scm_shm_bridge_delete",
    "qcom_scm_shm_bridge_enable",
    "qcom_scm_smmu_notify_secure_lut",
    "qcom_scm_spin_cpu",
    "qcom_scm_spmi_permission_switch",
    "qcom_tzmem_alloc",
    "qcom_tzmem_enable",
    "qcom_tzmem_free",
    "qcom_tzmem_pool_free",
    "qcom_tzmem_pool_new",
    "qcom_tzmem_shm_bridge_create",
    "qcom_tzmem_shm_bridge_delete",
    "qcom_tzmem_to_phys",
    "qtee_shmbridge_allocate_shm",
    "qtee_shmbridge_deregister",
    "qtee_shmbridge_flush_shm_buf",
    "qtee_shmbridge_free_shm",
    "qtee_shmbridge_inv_shm_buf",
    "qtee_shmbridge_is_enabled",
    "qtee_shmbridge_query",
    "qtee_shmbridge_register"
  ],
  "required_rm_imports": [
    "gh_rm_needs_scm_assign",
    "gh_rm_get_this_vmid"
  ]
}
EOF
printf '%s\n' 'This is a source/ABI probe only. Exact stock Android 17 SCM sources are not available. The sibling-source TZMem ownership and shared memory protocol, firmware/TrustZone compatibility, secure storage, reset and VM ownership require further verification. Do not boot, flash or force-load this module. No stub implementations, CRC overrides, or changes to secure firmware calls.' > "$OUT/phase10-notes.txt"
deps=("$OUT/phase8-gh_rm_drv-exports.symvers")
for leaf in gh_arm_drv gh_dbl gh_msgq; do
  deps+=("$OUT/phase7-$leaf-exports.symvers")
done
for dep in "${deps[@]}"; do test -s "$dep"; done
printf 'target\tbuild_rc\tabi_rc\tstock_contract_rc\n' > "$OUT/phase10-results.tsv"
rc=0
abi_rc=not_run
contract_rc=not_run
tools/bazel build --config=fast --disk_cache=/home/runner/.cache/bazel --verbose_failures //op15_phase10:qcom_scm 2>&1 | tee "$OUT/phase10-qcom_scm-build.log" || rc=$?
if [[ "$rc" == 0 ]]; then
  ko=bazel-bin/op15_phase10/qcom_scm/qcom-scm.ko
  exports=bazel-bin/op15_phase10/qcom_scm/qcom_scm_Module.symvers
  if [[ -s "$ko" && -s "$exports" ]]; then
    cp "$ko" "$OUT/phase10-qcom-scm.ko"
    cp "$exports" "$OUT/phase10-qcom_scm-exports.symvers"
    abi_rc=0
    python3 "$ROOT/.github/scripts/op15-probe-abi.py" "$OUT/phase10-qcom-scm.ko" "$OUT/Module.symvers" "${deps[@]}" > "$OUT/phase10-qcom_scm-abi.json" 2> "$OUT/phase10-qcom_scm-abi.stderr" || abi_rc=$?
    if [[ "$abi_rc" == 0 ]]; then
      contract_rc=0
      python3 - "$OUT" <<'PY' > "$OUT/phase10-qcom_scm-contract.json" || contract_rc=$?
import json,sys
from pathlib import Path
out=Path(sys.argv[1])
expected=json.loads((out/"phase10-stock-contract.json").read_text())
report=json.loads((out/"phase10-qcom_scm-abi.json").read_text())
exports={l.split()[1] for l in (out/"phase10-qcom_scm-exports.symvers").read_text().splitlines()}
rm={l.split()[1]:l.split()[2] for l in (out/"phase8-gh_rm_drv-exports.symvers").read_text().splitlines()}
refs={r["name"]:r for r in report["refs"]}
missing=sorted(set(expected["exports"])-exports)
extras=sorted(exports-set(expected["exports"]))
missing_links=[s for s in expected["required_rm_imports"] if s not in rm or s not in refs or refs[s]["provider"]!=rm[s] or refs[s]["status"]!="match"]
ok=not missing and not missing_links and "gh_rm_drv" in report["depends"].split(",")
print(json.dumps({"stock_export_count":len(expected["exports"]),"matched_stock_exports":len(expected["exports"])-len(missing),"missing_stock_exports":missing,"additional_exports":extras,"missing_stock_rm_links":missing_links,"depends":report["depends"],"pass":ok,"scope":"Names and candidate CRCs only. No firmware/runtime guarantee."},indent=2))
sys.exit(0 if ok else 1)
PY
    fi
  else
    rc=99
  fi
fi
printf '%s\t%s\t%s\t%s\n' qcom_scm "$rc" "$abi_rc" "$contract_rc" | tee -a "$OUT/phase10-results.tsv"
cmp "$OUT/Module.symvers" "$KERNEL/bazel-bin/common/kernel_aarch64/Module.symvers"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  { echo '### OP15 Phase 10b: SCM provider (offline only)'; echo '~~~'; cat "$OUT/phase10-results.tsv"; echo '~~~'; } >> "$GITHUB_STEP_SUMMARY"
fi
[[ "$rc" == 0 && "$abi_rc" == 0 && "$contract_rc" == 0 ]]
