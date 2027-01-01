#!/usr/bin/env bash
# Phase 8c: dependency-aware vendor DDK probes. Offline only; never load or flash.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
KERNEL="$ROOT/kernel"
OUT="$ROOT/op15-vendor-probe"
PKG="$KERNEL/op15_phase8"
PIN=d56830f69fa7cdda22716d65c8a7c89848938cf2
BASE="https://raw.githubusercontent.com/OnePlusOSS/android_kernel_oneplus_sm8850/$PIN"
mkdir -p "$PKG" "$OUT"
cd "$KERNEL"
printf '%s\n' 'Offline Phase 8c: Gunyah Resource Manager and dependent driver probes. No flash.' > "$OUT/phase8-status.txt"
fetch() {
  local path="$1" sha="$2" dest="$3"
  mkdir -p "$PKG/$(dirname "$dest")"
  curl -fsSL --retry 3 "$BASE/$path" -o "$PKG/$dest"
  test "$(git hash-object "$PKG/$dest")" = "$sha"
  printf '%s\t%s\t%s\n' "$sha" "$path" "$dest" >> "$OUT/phase8-source-blobs.tsv"
}
fetch drivers/virt/gunyah/gh_ctrl.c 0483874ec8d03636750c724ac7b84544256241a0 gh_ctrl.c
fetch drivers/virt/gunyah/hcall_ctrl.h 14f15145fec6e94f0a15df06e22cbc50af102423 hcall_ctrl.h
fetch include/linux/gunyah/gh_ctrl.h b8a2eb010537d96e3635b12acbf9f6bfd4591191 include/linux/gunyah/gh_ctrl.h
fetch include/linux/gunyah/gh_errno.h b2fe40eadac3cb95192767f73e0f79bbc4950855 include/linux/gunyah/gh_errno.h
fetch include/linux/gunyah/gh_common.h ee94c3245d0ad4a95aabd87f9e0f89f35dce7e74 include/linux/gunyah/gh_common.h
fetch include/linux/gunyah/hcall_common.h 847dcaeb2246d152f1db71d923c95fb1e1e5a788 include/linux/gunyah/hcall_common.h
fetch arch/arm64/include/asm/gunyah/hcall.h 125b51c09d204eedc8dd7a46aae2bd9d2b7cee2a arch/arm64/include/asm/gunyah/hcall.h
fetch drivers/virt/gunyah/gh_rm_core.c 12c232d801365c542f88552e00947b1621c22637 gh_rm_core.c
fetch drivers/virt/gunyah/gh_rm_iface.c 4c9aaf6f2459c742c60ea0539936a3fe9d029dfc gh_rm_iface.c
fetch include/trace/events/gunyah.h a35148210dbbfc278e4c2461545b128c5b30c31e gh_rm_trace.h
fetch drivers/virt/gunyah/gh_rm_drv_private.h f6684cfdc83453b972f5d9cde03817d25510bd6e gh_rm_drv_private.h
fetch include/linux/gunyah/gh_vm.h 825183f6900ff05c550f0f2c792c318cfedebeb5 include/linux/gunyah/gh_vm.h
fetch include/soc/qcom/secure_buffer.h aadbf48fe4e6ad223dd6c70481498ad9e8f656da include/soc/qcom/secure_buffer.h
fetch drivers/virt/gunyah/gh_mem_notifier.c a0ecd10c61210925ebda839b00e4f6c1e1d477f3 gh_mem_notifier.c
fetch include/linux/gunyah/gh_mem_notifier.h a7a3ef6fde49797827e40368384108751ff6b66b include/linux/gunyah/gh_mem_notifier.h
fetch drivers/virt/gunyah/gh_irq_lend.c dc175973df46c9b5f87a7f389815cc59db823eae gh_irq_lend.c
fetch include/linux/gunyah/gh_irq_lend.h b4ee4df1292227a3eb93c86429f56a5afd3f3347 include/linux/gunyah/gh_irq_lend.h
fetch drivers/virt/gunyah/gh_rm_booster.c f72fd86a52f1db7126a403d3e4229bef94638b8c gh_rm_booster.c
fetch drivers/virt/gunyah/gh_rm_booster.h 52b61fdc31b95c5611ceaded6fed098328512f46 gh_rm_booster.h
fetch drivers/virt/gunyah/gh_vcpu_mgr.c 3cf2f2cc4b8d18b8052aaf7dd34c1d4c586f5e9d gh_vcpu_mgr.c
fetch drivers/virt/gunyah/gh_vcpu_mgr.h 12db666227bc64d121e9c95c6fc81ec4d6ec6d6d gh_vcpu_mgr.h
fetch drivers/virt/gunyah/gh_vcpu_mgr_trace.h 503eb1aba2137581bec8a2e8dabe697d6e01c878 gh_vcpu_mgr_trace.h
fetch include/linux/firmware/qcom/qcom_scm.h 4dbaedef26d63bf33929ffd97140ea97c2e6df38 proof/qcom_scm.h
# Phase 8c: provide the exact same OEM API header to each consumer's
# hermetic DDK sandbox. Transitive module dependencies alone do not stage it.
rm_header=include/linux/gunyah/gh_rm_drv.h
cp "$KERNEL/op15_phase7/$rm_header" "$PKG/$rm_header"
cmp "$KERNEL/op15_phase7/$rm_header" "$PKG/$rm_header"
for h in include/linux/gunyah/gh_common.h include/linux/gunyah/gh_errno.h include/linux/gunyah/hcall_common.h arch/arm64/include/asm/gunyah/hcall.h; do
  cmp "$KERNEL/op15_phase7/$h" "$PKG/$h"
done
printf '%s\t%s\n' "$(git hash-object "$PKG/$rm_header")" "$rm_header (patched Phase 7 provider header)" > "$OUT/phase8c-shared-headers.tsv"
# This is the kernel's private Resource Manager contract. Never substitute the
# 6.12 private layout or a synthetic header to make compilation succeed.
h=drivers/virt/gunyah/rsc_mgr.h
mkdir -p "$PKG/$(dirname "$h")"
if git -C common cat-file -e "$KERNEL_SOURCE_COMMIT:$h" && test -f "$KERNEL/common/include/linux/gunyah_qtvm.h"; then
  git -C common show "$KERNEL_SOURCE_COMMIT:$h" > "$PKG/$h"
  cmp "$PKG/$h" "$KERNEL/common/$h"
  printf '%s\t%s\n' "$(git hash-object "$PKG/$h")" "$h" > "$OUT/phase8-common-headers.tsv"
  qtvm=include/linux/gunyah_qtvm.h
  git -C common show "$KERNEL_SOURCE_COMMIT:$qtvm" | cmp - "$KERNEL/common/$qtvm"
  printf '%s\t%s\n' "$(git hash-object "$KERNEL/common/$qtvm")" "$qtvm" >> "$OUT/phase8-common-headers.tsv"
else
  echo 'Exact 6.18 Gunyah private/public header unavailable; block RM and dependent probes.' > "$OUT/phase8-gh_rm_drv-blocked.txt"
fi
# Select OEM trace events locally, avoiding the core trace filename collision.
# Preserve the trace names and meanings, no changes to the kernel trace ABI.
# Import only firmware protocol constants from the pinned SCM public header.
python3 - "$PKG" "$OUT" <<'PY'
import difflib, re, sys
from pathlib import Path
pkg, out = map(Path, sys.argv[1:])
def edit(name, edits):
    p = pkg / name
    old = p.read_text()
    new = old
    for a,b in edits:
        assert new.count(a) == 1, (name,a)
        new = new.replace(a,b,1)
    p.write_text(new)
    (out / ("phase8-" + name.replace("/", "_") + ".patch")).write_text("".join(difflib.unified_diff(
        old.splitlines(keepends=True),new.splitlines(keepends=True),fromfile="a/"+name,tofile="b/"+name)))
edit("gh_rm_iface.c", [
    ("#include <linux/firmware/qcom/qcom_scm.h>\n", '#include <linux/firmware/qcom/qcom_scm.h>\n#include "op15-scm-vmids.h"\n'),
    ("#include <trace/events/gunyah.h>", '#include "gh_rm_trace.h"')
])
edit("gh_rm_trace.h", [
    ("#include <trace/define_trace.h>", "#undef TRACE_INCLUDE_PATH\n#define TRACE_INCLUDE_PATH .\n#undef TRACE_INCLUDE_FILE\n#define TRACE_INCLUDE_FILE gh_rm_trace\n#include <trace/define_trace.h>")
])
# Verify the declaration introduced in the phase 7 vendor header matches the
# real provider's function exactly; do not convert an exported API to static.
iface = (pkg / "gh_rm_iface.c").read_text()
decl = "int gh_rm_mem_append(gh_memparcel_handle_t handle, u8 flags,\n\t\tstruct gh_sgl_entry *sgl_entries, u32 n_sgl_entries)"
assert decl + "\n{" in iface
assert "EXPORT_SYMBOL_GPL(gh_rm_mem_append);" in iface
header = (pkg.parent / "op15_phase7/include/linux/gunyah/gh_rm_drv.h").read_text()
assert header.count(decl + ";") == 1
proof = (pkg / "proof/qcom_scm.h").read_text()
lines = []
for name in ("QCOM_SCM_VMID_HLOS","QCOM_SCM_VMID_SOCCP","QCOM_SCM_VMID_OEMVM","QCOM_SCM_VMID_TVM"):
    val = re.findall(r"(?m)^#define\s+"+name+r"\s+(0x[0-9a-fA-F]+|[0-9]+)\s*$", proof)
    assert len(val) == 1, (name,val)
    lines += ["#ifndef "+name, "#define "+name+" "+val[0], "#elif "+name+" != "+val[0], '#error "Conflicting firmware VMID: '+name+'"', "#endif"]
header = "/* Pinned OEM firmware VMIDs, not a core header replacement. */\n"+"\n".join(lines)+"\n"
(pkg / "op15-scm-vmids.h").write_text(header)
(out / "phase8-op15-scm-vmids.h").write_text(header)
PY
printf '%s\n' 'Offline only. Resource Manager binding, notifier registration/cleanup, firmware record bounds, hypervisor protocol and VM resource ownership require separate runtime review. No load or flash.' > "$OUT/phase8-notes.txt"
cat > "$PKG/gh_ctrl.Kconfig" <<'EOF'
config GH_CTRL
	tristate "Create Gunyah entries under /sys/hypervisor"
	depends on SYSFS
	select SYS_HYPERVISOR
EOF
cat > "$PKG/gh_ctrl.defconfig" <<'EOF'
CONFIG_GH_CTRL=m
EOF
cat > "$PKG/gh_rm_drv.Kconfig" <<'EOF'
config GH_RM_DRV
	tristate "Gunyah Resource Manager driver"
EOF
cat > "$PKG/gh_rm_drv.defconfig" <<'EOF'
CONFIG_GH_RM_DRV=m
EOF
cat > "$PKG/gh_mem_notifier.Kconfig" <<'EOF'
config GH_MEM_NOTIFIER
	tristate "Gunyah Memory Resource Notification Framework"
	depends on GH_RM_DRV
EOF
cat > "$PKG/gh_mem_notifier.defconfig" <<'EOF'
CONFIG_GH_RM_DRV=m
CONFIG_GH_MEM_NOTIFIER=m
EOF
cat > "$PKG/gh_irq_lend.Kconfig" <<'EOF'
config GH_IRQ_LEND
	tristate "Gunyah IRQ Lending Framework"
	depends on GH_RM_DRV
EOF
cat > "$PKG/gh_irq_lend.defconfig" <<'EOF'
CONFIG_GH_RM_DRV=m
CONFIG_QTVM_WITH_AVF=y
CONFIG_GH_IRQ_LEND=m
EOF
cat > "$PKG/gh_rm_booster.Kconfig" <<'EOF'
config GH_RM_BOOSTER
	tristate "Gunyah RM booster driver"
	depends on GH_RM_DRV
EOF
cat > "$PKG/gh_rm_booster.defconfig" <<'EOF'
CONFIG_GH_RM_DRV=m
CONFIG_GH_RM_BOOSTER=m
EOF
cat > "$PKG/gh_vcpu_mgr.Kconfig" <<'EOF'
config GH_VCPU_MGR
	tristate "Manage Secondary VM's vCPU"
	depends on GUNYAH
EOF
cat > "$PKG/gh_vcpu_mgr.defconfig" <<'EOF'
CONFIG_GH_RM_DRV=m
CONFIG_GH_VCPU_MGR=m
EOF
cat > "$PKG/BUILD.bazel" <<'EOF'
load("//build/kernel/kleaf:kernel.bzl", "ddk_module")

ddk_module(
    name = "gh_ctrl",
    srcs = ["gh_ctrl.c","hcall_ctrl.h"],
    hdrs = ["include/linux/gunyah/gh_ctrl.h","include/linux/gunyah/gh_errno.h","include/linux/gunyah/gh_common.h","include/linux/gunyah/hcall_common.h","arch/arm64/include/asm/gunyah/hcall.h"],
    includes = [".","include","arch/arm64/include"],
    kconfig = "gh_ctrl.Kconfig",
    defconfig = "gh_ctrl.defconfig",
    out = "gh_ctrl.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "gh_rm_drv",
    visibility = ["//op15_phase10:__pkg__", "//op15_phase11:__pkg__", "//op15_phase12:__pkg__"],
    srcs = ["gh_rm_core.c","gh_rm_iface.c","gh_rm_trace.h","op15-scm-vmids.h"],
    hdrs = ["gh_rm_drv_private.h","include/linux/gunyah/gh_vm.h","include/soc/qcom/secure_buffer.h","drivers/virt/gunyah/rsc_mgr.h"],
    includes = [".","include"],
    deps = ["//op15_phase7:gh_arm_drv","//op15_phase7:gh_dbl","//op15_phase7:gh_msgq"],
    kconfig = "gh_rm_drv.Kconfig",
    defconfig = "gh_rm_drv.defconfig",
    out = "gh_rm_drv.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "gh_mem_notifier",
    srcs = ["gh_mem_notifier.c"],
    hdrs = ["include/linux/gunyah/gh_rm_drv.h","include/linux/gunyah/gh_common.h","include/linux/gunyah/gh_mem_notifier.h"],
    includes = [".","include"],
    deps = [":gh_rm_drv"],
    kconfig = "gh_mem_notifier.Kconfig",
    defconfig = "gh_mem_notifier.defconfig",
    out = "gh_mem_notifier.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "gh_irq_lend",
    srcs = ["gh_irq_lend.c"],
    hdrs = ["include/linux/gunyah/gh_rm_drv.h","include/linux/gunyah/gh_common.h","include/linux/gunyah/gh_irq_lend.h","include/linux/gunyah/gh_vm.h","gh_rm_drv_private.h","drivers/virt/gunyah/rsc_mgr.h"],
    includes = [".","include"],
    deps = [":gh_rm_drv","//op15_phase7:gh_dbl"],
    kconfig = "gh_irq_lend.Kconfig",
    defconfig = "gh_irq_lend.defconfig",
    out = "gh_irq_lend.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "gh_rm_booster",
    srcs = ["gh_rm_booster.c","gh_rm_booster.h"],
    hdrs = ["include/linux/gunyah/gh_rm_drv.h","include/linux/gunyah/gh_common.h","include/linux/gunyah/gh_errno.h","include/linux/gunyah/hcall_common.h","arch/arm64/include/asm/gunyah/hcall.h","gh_rm_drv_private.h","drivers/virt/gunyah/rsc_mgr.h"],
    includes = [".","include","arch/arm64/include"],
    deps = [":gh_rm_drv"],
    kconfig = "gh_rm_booster.Kconfig",
    defconfig = "gh_rm_booster.defconfig",
    out = "gh_rm_booster.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "gh_vcpu_mgr",
    srcs = ["gh_vcpu_mgr.c","gh_vcpu_mgr.h","gh_vcpu_mgr_trace.h"],
    hdrs = ["include/linux/gunyah/gh_rm_drv.h","include/linux/gunyah/gh_common.h","include/linux/gunyah/gh_errno.h","include/linux/gunyah/hcall_common.h","arch/arm64/include/asm/gunyah/hcall.h","include/linux/gunyah/gh_vm.h"],
    includes = [".","include","arch/arm64/include"],
    deps = [":gh_rm_drv"],
    kconfig = "gh_vcpu_mgr.Kconfig",
    defconfig = "gh_vcpu_mgr.defconfig",
    out = "gh_vcpu_mgr.ko",
    kernel_build = "//common:kernel_aarch64",
)

EOF
cat > "$OUT/phase8-stock-contract.json" <<'EOF'
{
  "gh_ctrl": {
    "module": "gh_ctrl.ko",
    "deps": [],
    "exports": [
      "gh_get_virt_time_offset"
    ],
    "required_provider_imports": {}
  },
  "gh_rm_drv": {
    "module": "gh_rm_drv.ko",
    "deps": [
      "gh_arm_drv",
      "gh_dbl",
      "gh_msgq"
    ],
    "exports": [
      "gh_get_image_name",
      "gh_get_vm_name",
      "gh_rm_add_heap_memory",
      "gh_rm_all_res_populated_cb",
      "gh_rm_console_close",
      "gh_rm_console_flush",
      "gh_rm_console_open",
      "gh_rm_console_write",
      "gh_rm_get_this_vmid",
      "gh_rm_get_vm_id_info",
      "gh_rm_get_vm_name",
      "gh_rm_get_vminfo",
      "gh_rm_heap_query",
      "gh_rm_ipa_reserve",
      "gh_rm_irq_to_virq",
      "gh_rm_mem_accept",
      "gh_rm_mem_append",
      "gh_rm_mem_donate",
      "gh_rm_mem_notify",
      "gh_rm_mem_qcom_lookup_sgl",
      "gh_rm_mem_release",
      "gh_rm_minidump_deregister_slot",
      "gh_rm_minidump_get_info",
      "gh_rm_minidump_get_slot_from_name",
      "gh_rm_minidump_register_range",
      "gh_rm_needs_hyp_assign",
      "gh_rm_needs_scm_assign",
      "gh_rm_populate_hyp_res",
      "gh_rm_register_notifier",
      "gh_rm_remove_heap_memory",
      "gh_rm_reset_vcpu_affinity_cb",
      "gh_rm_reset_vpm_grp_cb",
      "gh_rm_set_vcpu_affinity_cb",
      "gh_rm_set_virtio_mmio_cb",
      "gh_rm_set_vpm_grp_cb",
      "gh_rm_set_wdog_manage_cb",
      "gh_rm_unpopulate_hyp_res",
      "gh_rm_unregister_notifier",
      "gh_rm_unset_virtio_mmio_cb",
      "gh_rm_virq_to_irq",
      "gh_rm_vm_alloc_vmid",
      "gh_rm_vm_auth_image",
      "gh_rm_vm_config_image",
      "gh_rm_vm_dealloc_vmid",
      "gh_rm_vm_get_hyp_res",
      "gh_rm_vm_get_status",
      "gh_rm_vm_irq_accept",
      "gh_rm_vm_irq_accept_notify",
      "gh_rm_vm_irq_lend",
      "gh_rm_vm_irq_lend_notify",
      "gh_rm_vm_irq_reclaim",
      "gh_rm_vm_irq_release",
      "gh_rm_vm_irq_release_notify",
      "gh_rm_vm_set_app_status",
      "gh_rm_vm_set_debug",
      "gh_rm_vm_set_os_status",
      "gh_rm_vm_set_status",
      "gh_rm_vm_set_time_base",
      "gh_rm_vm_set_vm_status",
      "ghd_rm_get_vmid",
      "ghd_rm_mem_lend",
      "ghd_rm_mem_reclaim",
      "ghd_rm_mem_share",
      "ghd_rm_vm_init",
      "ghd_rm_vm_reset",
      "ghd_rm_vm_start",
      "ghd_rm_vm_stop"
    ],
    "required_provider_imports": {
      "gh_arm_drv": [
        "gh_get_irq",
        "gh_put_irq"
      ],
      "gh_dbl": [
        "gh_dbl_populate_cap_info",
        "gh_dbl_reset_cap_info"
      ],
      "gh_msgq": [
        "gh_msgq_populate_cap_info",
        "gh_msgq_reset_cap_info"
      ]
    }
  },
  "gh_mem_notifier": {
    "module": "gh_mem_notifier.ko",
    "deps": [
      "gh_rm_drv"
    ],
    "exports": [
      "gh_mem_notifier_register",
      "gh_mem_notifier_unregister"
    ],
    "required_provider_imports": {
      "gh_rm_drv": [
        "gh_rm_register_notifier",
        "gh_rm_unregister_notifier"
      ]
    }
  },
  "gh_irq_lend": {
    "module": "gh_irq_lend.ko",
    "deps": [
      "gh_rm_drv"
    ],
    "exports": [
      "gh_irq_accept",
      "gh_irq_accept_notify",
      "gh_irq_lend",
      "gh_irq_lend_notify",
      "gh_irq_lend_v2",
      "gh_irq_reclaim",
      "gh_irq_release",
      "gh_irq_release_notify",
      "gh_irq_wait_for_lend",
      "gh_irq_wait_for_lend_v2"
    ],
    "required_provider_imports": {
      "gh_rm_drv": [
        "gh_rm_get_vm_name",
        "gh_rm_irq_to_virq",
        "gh_rm_register_notifier",
        "gh_rm_unregister_notifier",
        "gh_rm_virq_to_irq",
        "gh_rm_vm_irq_accept",
        "gh_rm_vm_irq_accept_notify",
        "gh_rm_vm_irq_lend",
        "gh_rm_vm_irq_lend_notify",
        "gh_rm_vm_irq_reclaim",
        "gh_rm_vm_irq_release",
        "gh_rm_vm_irq_release_notify",
        "ghd_rm_get_vmid"
      ]
    }
  },
  "gh_rm_booster": {
    "module": "gh_rm_booster.ko",
    "deps": [
      "gh_rm_drv"
    ],
    "exports": [],
    "required_provider_imports": {
      "gh_rm_drv": [
        "gh_rm_register_notifier",
        "gh_rm_unregister_notifier",
        "gh_rm_vm_get_hyp_res"
      ]
    }
  },
  "gh_vcpu_mgr": {
    "module": "gh_vcpu_mgr.ko",
    "deps": [
      "gh_rm_drv"
    ],
    "exports": [
      "gh_poll_vcpu_run"
    ],
    "required_provider_imports": {
      "gh_rm_drv": [
        "gh_rm_all_res_populated_cb",
        "gh_rm_get_vm_name",
        "gh_rm_reset_vcpu_affinity_cb",
        "gh_rm_set_vcpu_affinity_cb",
        "gh_rm_set_wdog_manage_cb",
        "ghd_rm_get_vmid",
        "ghd_rm_vm_stop"
      ]
    }
  }
}
EOF
cp "$PKG/BUILD.bazel" "$OUT/phase8-BUILD.bazel"
for f in "$PKG"/*.Kconfig "$PKG"/*.defconfig; do cp "$f" "$OUT/phase8-$(basename "$f")"; done
printf 'target\tbuild_rc\tabi_rc\tstock_contract_rc\n' > "$OUT/phase8-results.tsv"
failed=0
declare -A passed
# The full Phase 7b regression passed in this same job.
for dep in gh_arm_drv gh_dbl gh_msgq; do
  test -s "$OUT/phase7-$dep-exports.symvers"
  passed[$dep]=1
done
provider_table() {
  case "$1" in
    gh_arm_drv|gh_dbl|gh_msgq) printf '%s/phase7-%s-exports.symvers\n' "$OUT" "$1";;
    *) printf '%s/phase8-%s-exports.symvers\n' "$OUT" "$1";;
  esac
}
# Providers come before consumers; dependency failures block only their users.
while read -r target module deps; do
  blocked=0
  if [[ -f "$OUT/phase8-$target-blocked.txt" ]]; then blocked=1; fi
  dep_tables=()
  if [[ "$deps" != "-" ]]; then
    IFS=, read -ra direct <<< "$deps"
    for dep in "${direct[@]}"; do
      if [[ "${passed[$dep]:-0}" != 1 ]]; then blocked=1; fi
      dep_tables+=("$(provider_table "$dep")")
      if [[ "$dep" == gh_rm_drv ]]; then
        for leaf in gh_arm_drv gh_dbl gh_msgq; do
          dep_tables+=("$(provider_table "$leaf")")
        done
      fi
    done
  fi
  if [[ "$blocked" == 1 ]]; then
    printf '%s\tblocked\tnot_run\tnot_run\n' "$target" | tee -a "$OUT/phase8-results.tsv"
    failed=1
    continue
  fi
  rc=0
  abi_rc=not_run
  contract_rc=not_run
  tools/bazel build --config=fast --disk_cache=/home/runner/.cache/bazel \
    --verbose_failures "//op15_phase8:$target" 2>&1 | tee "$OUT/phase8-$target-build.log" || rc=$?
  if [[ "$rc" == 0 ]]; then
    ko="bazel-bin/op15_phase8/$target/$module"
    exports="bazel-bin/op15_phase8/$target/${target}_Module.symvers"
    if [[ -s "$ko" && -f "$exports" ]]; then
      cp "$ko" "$OUT/phase8-$module"
      cp "$exports" "$OUT/phase8-$target-exports.symvers"
      abi_rc=0
      python3 "$ROOT/.github/scripts/op15-probe-abi.py" "$OUT/phase8-$module" "$OUT/Module.symvers" "${dep_tables[@]}" \
        > "$OUT/phase8-$target-abi.json" 2> "$OUT/phase8-$target-abi.stderr" || abi_rc=$?
      if [[ "$abi_rc" == 0 ]]; then
        contract_rc=0
        python3 - "$OUT" "$target" <<'PY' > "$OUT/phase8-$target-contract.json" || contract_rc=$?
import json
import sys
from pathlib import Path
out = Path(sys.argv[1])
target = sys.argv[2]
expected = json.loads((out / "phase8-stock-contract.json").read_text())[target]
report = json.loads((out / f"phase8-{target}-abi.json").read_text())
exports = {l.split()[1] for l in (out / f"phase8-{target}-exports.symvers").read_text().splitlines()}
missing_exports = sorted(set(expected["exports"]) - exports)
refs = {r["name"]: r for r in report["refs"]}
missing_links = {}
for provider, symbols in expected["required_provider_imports"].items():
    phase = "phase7" if provider in ("gh_arm_drv", "gh_dbl", "gh_msgq") else "phase8"
    table = {l.split()[1]: l.split()[2] for l in (out / f"{phase}-{provider}-exports.symvers").read_text().splitlines()}
    missing_links[provider] = [s for s in symbols if s not in table or s not in refs or refs[s]["provider"] != table[s]]
# Guard the stock direct core Gunyah links as well: enabling a vendor
# header's disabled-config fallback must not silently remove VM functionality.
required_core = {
    "gh_rm_drv": ["gunyah_rm_call", "gunyah_rm_notifier_register", "gunyah_rm_notifier_unregister", "gunyah_qtvm_register_notifier"],
    "gh_irq_lend": ["gunyah_qtvm_register_notifier", "gunyah_qtvm_unregister_notifier"],
    "gh_vcpu_mgr": ["gunyah_vm_get", "gunyah_vm_put", "gunyah_hypercall_vcpu_run"],
}.get(target, [])
missing_core = [n for n in required_core if n not in refs or refs[n]["provider"] != "vmlinux"]
ok = not missing_exports and not any(missing_links.values()) and not missing_core
print(json.dumps({"target": target, "missing_stock_exports": missing_exports, "missing_stock_provider_links": missing_links, "missing_stock_core_gunyah_links": missing_core, "pass": ok}, indent=2))
sys.exit(0 if ok else 1)
PY
      fi
    else
      rc=99
    fi
  fi
  printf '%s\t%s\t%s\t%s\n' "$target" "$rc" "$abi_rc" "$contract_rc" | tee -a "$OUT/phase8-results.tsv"
  if [[ "$rc" == 0 && "$abi_rc" == 0 && "$contract_rc" == 0 ]]; then passed[$target]=1; else failed=1; fi
done < <(python3 - "$OUT/phase8-stock-contract.json" <<'PY'
import sys,json
for target, row in json.load(open(sys.argv[1])).items():
    print(target, row["module"], ",".join(row["deps"]) or "-")
PY
)
cmp "$OUT/Module.symvers" "$KERNEL/bazel-bin/common/kernel_aarch64/Module.symvers"
cat "$OUT/phase8-results.tsv"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  { echo '### OP15 Phase 8c: Gunyah Resource Manager and dependent driver probes (offline only)'; echo '~~~'; cat "$OUT/phase8-results.tsv"; echo '~~~'; } >> "$GITHUB_STEP_SUMMARY"
fi
exit "$failed"

