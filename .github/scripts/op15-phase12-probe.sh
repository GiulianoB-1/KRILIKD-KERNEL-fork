#!/usr/bin/env bash
# Phase 12b: PDR, DMA mapping, GPIO and protected-memory providers. Offline only.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
KERNEL="$ROOT/kernel"
OUT="$ROOT/op15-vendor-probe"
PKG="$KERNEL/op15_phase12"
PIN=d56830f69fa7cdda22716d65c8a7c89848938cf2
BASE="https://raw.githubusercontent.com/OnePlusOSS/android_kernel_oneplus_sm8850/$PIN"
mkdir -p "$PKG" "$OUT"
cd "$KERNEL"
printf '%s\n' 'Phase 12b: offline source and ABI probes. No boot or flash.' > "$OUT/phase12-status.txt"
printf '%s\n' "$BASE" > "$OUT/phase12-source-origins.txt"
fetch() {
  local path="$1" sha="$2" dest="$3"
  mkdir -p "$PKG/$(dirname "$dest")"
  curl -fsSL --retry 3 "$BASE/$path" -o "$PKG/$dest"
  test "$(git hash-object "$PKG/$dest")" = "$sha"
  printf '%s\t%s\t%s\n' "$sha" "$path" "$dest" >> "$OUT/phase12-source-blobs.tsv"
}
fetch drivers/soc/qcom/qcom_pdr_msg.c bf3e4a47165e39b7aea850cdd6d2344ce4a18d65 qcom_pdr_msg.c
fetch drivers/soc/qcom/pdr_internal.h 8d17f7fb79e782a9ab0696666c39de3cfc989795 pdr_internal.h
fetch include/linux/soc/qcom/pdr.h 246db34248801aca44cf340ad08cae55e2367a6b include/linux/soc/qcom/pdr.h
fetch drivers/pinctrl/qcom/pinctrl-msm.c 2766491dd70a90097423155ab3e93a21e501afeb pinctrl-msm.c
fetch drivers/pinctrl/qcom/pinctrl-msm.h f9ff85038856cd7dc4f924584b4a37258803b715 pinctrl-msm.h
fetch include/linux/pinctrl/qcom-pinctrl.h aeb218285f7f82368af57ee69b0183b87370e98e include/linux/pinctrl/qcom-pinctrl.h
fetch drivers/iommu/msm_dma_iommu_mapping.c 5f88ec06853a6ac0f611b9e16c4f76a2635a73fd msm_dma_iommu_mapping.c
fetch include/linux/msm_dma_iommu_mapping.h 6d20be4f91bf7eeea55e5832136d7a16882821fd include/linux/msm_dma_iommu_mapping.h
fetch include/linux/qcom-dma-mapping.h 09be7d411eaee267cd8313c404adf8b329aef2d1 include/linux/qcom-dma-mapping.h
fetch drivers/soc/qcom/mem-prot.c 90ba5f020332c9d6f6c70c38f63097537f7fec3c mem-prot.c
fetch include/linux/mem-prot.h 8d22c358c0d81c4799c065834cc03ef68b25cd53 include/linux/mem-prot.h
fetch include/linux/dma-mapping-fast.h d3b0156de02c05d352518dbe4be977905f444042 include/linux/dma-mapping-fast.h
fetch include/linux/io-pgtable-fast.h ef2351096a573849aafc75e49aed41f2353e431d include/linux/io-pgtable-fast.h
fetch drivers/virt/gunyah/gh_rm_heap_manager.c f847c68f1c91eb2aeca9f800880c492df7badf13 gh_rm_heap_manager.c
fetch include/linux/gunyah/gh_rm_heap_manager.h ecd18a62a8ad5d796cce94bea3c7643439664ca9 include/linux/gunyah/gh_rm_heap_manager.h
fetch include/linux/firmware/qcom/qcom_scm.h 4dbaedef26d63bf33929ffd97140ea97c2e6df38 proof/qcom_scm-6.12.h
fetch drivers/soc/qcom/Kconfig 82776a929f4b4e460ff037018343c1f5186c50cb proof/drivers/soc/qcom/Kconfig
fetch drivers/dma-buf/heaps/Kconfig 81657f9e2a0914aeebc46ab9bcd59094f604c8b5 proof/drivers/dma-buf/heaps/Kconfig
fetch drivers/iommu/Kconfig 1af8d32e1e05ee81eb3676582a05deb918834945 proof/drivers/iommu/Kconfig
fetch drivers/pinctrl/qcom/Kconfig 8dc2cde8805dc9d7300d9e327da13ee10cd8ae47 proof/drivers/pinctrl/qcom/Kconfig
fetch drivers/virt/gunyah/Kconfig bb5342a05ea8bb9bfdd4971d4b90e24af9aa4796 proof/drivers/virt/gunyah/Kconfig
# Stage the exact previously validated public headers, not alternate layouts.
for phase in 10; do
  while IFS= read -r -d '' h; do
    rel="${h#"$KERNEL/op15_phase$phase/"}"
    mkdir -p "$PKG/$(dirname "$rel")"
    cp "$h" "$PKG/$rel"
    cmp "$h" "$PKG/$rel"
    printf '%s\t%s\t%s\n' "$phase" "$(git hash-object "$h")" "$rel" >> "$OUT/phase12-shared-headers.tsv"
  done < <(find "$KERNEL/op15_phase$phase/include" -type f -name '*.h' -print0)
done
for h in include/linux/gunyah/gh_errno.h include/linux/gunyah/gh_common.h include/linux/gunyah/gh_rm_drv.h include/linux/gunyah/gh_vm.h gh_rm_drv_private.h drivers/virt/gunyah/rsc_mgr.h; do
  mkdir -p "$PKG/$(dirname "$h")"
  cp "$KERNEL/op15_phase8/$h" "$PKG/$h"
  cmp "$KERNEL/op15_phase8/$h" "$PKG/$h"
  printf '%s\t%s\t%s\n' 8 "$(git hash-object "$PKG/$h")" "$h" >> "$OUT/phase12-shared-headers.tsv"
done
h=include/linux/soc/qcom/qmi.h
mkdir -p "$PKG/$(dirname "$h")"
cp "$KERNEL/op15_phase11/$h" "$PKG/$h"
cmp "$KERNEL/op15_phase11/$h" "$PKG/$h"
printf '%s\t%s\t%s\n' 11 "$(git hash-object "$PKG/$h")" "$h" >> "$OUT/phase12-shared-headers.tsv"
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
    ("pinctrl_msm","drivers/pinctrl/core.h"),
    ("pinctrl_msm_pinconf","drivers/pinctrl/pinconf.h"),
    ("pinctrl_msm_utils","drivers/pinctrl/pinctrl-utils.h")
]:
    records=[]
    try:
        stage(header,set(),records)
    except (OSError,ValueError,AssertionError,subprocess.CalledProcessError) as e:
        (out/f"phase12-{name}-blocked.txt").write_text(f"Exact candidate private headers unavailable: {e}\n")
    (out/f"phase12-{name}-private-headers.tsv").write_text("".join(records))
PY
# Select only pinned local headers for OEM declarations. Preserve provider headers.
python3 - "$PKG" "$OUT" <<'PY'
from pathlib import Path
import difflib,os,re,sys
pkg,out=map(Path,sys.argv[1:])
files=[pkg/x for x in ["qcom_pdr_msg.c","pdr_internal.h","include/linux/soc/qcom/pdr.h","pinctrl-msm.c","pinctrl-msm.h","include/linux/pinctrl/qcom-pinctrl.h","msm_dma_iommu_mapping.c","include/linux/msm_dma_iommu_mapping.h","include/linux/qcom-dma-mapping.h","mem-prot.c","include/linux/mem-prot.h","include/linux/dma-mapping-fast.h","include/linux/io-pgtable-fast.h","gh_rm_heap_manager.c","include/linux/gunyah/gh_rm_heap_manager.h"]]
for p in files:
    old=p.read_text()
    def local(m):
        h=pkg/"include"/m.group(1)
        return '#include "'+os.path.relpath(h,p.parent)+'"' if h.is_file() else m.group(0)
    new=re.sub(r'^#include <([^>]+)>',local,old,flags=re.M)
    if p.name=="gh_rm_heap_manager.c":
        anchor='#include "mem-prot.h"'
        assert new.count(anchor)==1
        new=new.replace(anchor,'#include "include/linux/mem-prot.h"',1)
        # Same OEM public function declarations, matched to this implementation.
        new=new.replace('#include "include/linux/mem-prot.h"','#include "include/linux/mem-prot.h"\n#include "include/linux/gunyah/gh_rm_heap_manager.h"',1)
    if new!=old:
        p.write_text(new)
        (out/("phase12-"+str(p.relative_to(pkg)).replace("/","_")+".patch")).write_text("".join(difflib.unified_diff(old.splitlines(keepends=True),new.splitlines(keepends=True),fromfile="a/"+str(p.relative_to(pkg)),tofile="b/"+str(p.relative_to(pkg)))))
PY
# Phase 12b: make the two compiler-diagnosed API fixes only. Prove the
# GPIO changes against the exact candidate and preserve the stock exports.
python3 - "$PKG" "$OUT" "$KERNEL_SOURCE_COMMIT" <<'PY'
from pathlib import Path
import difflib,re,subprocess,sys
pkg,out=map(Path,sys.argv[1:3])
commit=sys.argv[3]
def candidate(rel):
    raw=subprocess.check_output(["git","-C","common","show",f"{commit}:{rel}"],text=True)
    assert Path("common",rel).read_text()==raw,rel
    return raw
pin=candidate("include/linux/pinctrl/pinconf-generic.h")
gpio=candidate("include/linux/gpio/driver.h")
msm=candidate("drivers/pinctrl/qcom/pinctrl-msm.c")
assert re.search(r"(?m)^\s*PIN_CONFIG_LEVEL\s*,",pin)
assert not re.search(r"(?m)^\s*PIN_CONFIG_OUTPUT\s*,",pin)
assert re.search(r"int\s*\(\*set\)\s*\(struct gpio_chip \*\w+,\s*unsigned int \w+,\s*int \w+\)",gpio)
def fn(src):
    m=re.search(r"(?ms)^static (?:void|int) msm_gpio_set\(struct gpio_chip \*chip, unsigned(?: int)? offset, int value\)\n\{.*?^\}",src)
    assert m, "Expected msm_gpio_set callback"
    return m.group(0)
def patch(rel,transform):
    p=pkg/rel
    old=p.read_text()
    new=transform(old)
    assert new!=old,rel
    p.write_text(new)
    (out/("phase12b-"+rel.replace("/","_")+".patch")).write_text("".join(difflib.unified_diff(old.splitlines(keepends=True),new.splitlines(keepends=True),fromfile="a/"+rel,tofile="b/"+rel)))
def gpio_port(src):
    old=fn(src)
    assert old.startswith("static void msm_gpio_set(")
    assert old.endswith("raw_spin_unlock_irqrestore(&pctrl->lock, flags);\n}")
    new=old.replace("static void msm_gpio_set(struct gpio_chip *chip, unsigned offset, int value)","static int msm_gpio_set(struct gpio_chip *chip, unsigned int offset, int value)",1)
    assert new!=old
    new=new[:-2]+"\n\n\treturn 0;\n}"
    # The MMIO operations and lock handling are the same as in Linux 6.18.
    normalize=lambda t: re.sub(r"\s+","",t)
    assert normalize(new)==normalize(fn(msm)), "Candidate GPIO implementation differs; review manually"
    src,n=re.subn(r"\bPIN_CONFIG_OUTPUT\b","PIN_CONFIG_LEVEL",src)
    assert n==3
    assert len(re.findall(r"\bPIN_CONFIG_LEVEL\b",msm))>=3
    assert src.count(old)==1
    return src.replace(old,new,1)
patch("pinctrl-msm.c",gpio_port)
(out/"phase12b-gpio-candidate-proof.txt").write_text(commit+"\n"+fn(msm)+"\n"+re.search(r"int\s*\(\*set\)\s*\(struct gpio_chip \*\w+,\s*unsigned int \w+,\s*int \w+\)",gpio).group(0)+"\n")
# These two functions already exist and are exported by stock. Declare them
# in the public OEM header; no static conversion or dropped exports.
src=(pkg/"pinctrl-msm.c").read_text()
for name in ("debug_pintctrl_msm_enable","debug_pintctrl_msm_disable"):
    assert src.count("void "+name+"(void)\n{")==1
    assert src.count("EXPORT_SYMBOL("+name+");")==1
def declare(src):
    assert src.count("\n#endif /* __LINUX_PINCTRL_MSM_H__ */")==1
    return src.replace("\n#endif /* __LINUX_PINCTRL_MSM_H__ */","\nvoid debug_pintctrl_msm_enable(void);\nvoid debug_pintctrl_msm_disable(void);\n\n#endif /* __LINUX_PINCTRL_MSM_H__ */",1)
patch("include/linux/pinctrl/qcom-pinctrl.h",declare)
# The existing heap driver uses the firmware VMID. Recover that exact
# constant from both pinned OnePlus headers, not a fabricated replacement.
name="QCOM_SCM_VMID_GH_RM"
def vmid(p):
    v=re.findall(r"(?m)^#define\s+"+name+r"\s+(0x[0-9A-Fa-f]+|[0-9]+)\s*$",p.read_text())
    assert len(v)==1,(p,v)
    return v[0]
old=vmid(pkg/"proof/qcom_scm-6.12.h")
new=vmid(pkg/"include/linux/firmware/qcom/qcom_scm.h")
assert int(old,0)==int(new,0)
(out/"phase12b-heap-vmid-proof.txt").write_text("Pinned OEM header: "+old+"\nPhase 10 SCM header: "+new+"\n")
def heap(src):
    anchor='#include "include/linux/gunyah/gh_rm_heap_manager.h"'
    assert src.count(anchor)==1
    assert src.count("rm_heap_manager->rm_vmid = QCOM_SCM_VMID_GH_RM;")==1
    block="\n/* Exact, cross-checked OEM firmware ID. */\n#ifndef "+name+"\n#define "+name+" "+new+"\n#elif "+name+" != "+new+"\n#error \"Conflicting firmware RM VMID\"\n#endif\n"
    return src.replace(anchor,anchor+"\n"+block,1)
patch("gh_rm_heap_manager.c",heap)
PY
# Real OEM config declarations, where absent from the exact common candidate.
# All configs below are isolated DDK settings, not the deployment kernel config.
python3 - "$PKG" "$OUT" "$KERNEL_SOURCE_COMMIT" <<'PY'
from pathlib import Path
import re,subprocess,sys
pkg,out=map(Path,sys.argv[1:3])
commit=sys.argv[3]
configs={"qcom_pdr_msg":[["QCOM_PDR_MSG","drivers/soc/qcom/Kconfig"]],"msm_dma_iommu_mapping":[["QCOM_DMABUF_HEAPS","drivers/dma-buf/heaps/Kconfig"],["QCOM_LAZY_MAPPING","drivers/iommu/Kconfig"]],"pinctrl_msm":[["PINCTRL_MSM","drivers/pinctrl/qcom/Kconfig"]],"mem_prot":[["MEM_PROT","drivers/soc/qcom/Kconfig"]],"gh_rm_heap_manager":[["GH_RM_HEAP_MANAGER","drivers/virt/gunyah/Kconfig"]]}
for name,symbols in configs.items():
    definitions=[]
    for symbol,rel in symbols:
        found=subprocess.run(["git","-C","common","grep","-n","-E",r"^(menu)?config "+symbol+r"[ \t]*$",commit,"--","*Kconfig*"],capture_output=True,text=True)
        assert found.returncode in (0,1),found.stderr
        if found.returncode==1:
            txt=(pkg/"proof"/rel).read_text()
            matches=re.findall(r"(?ms)^config "+symbol+r"[ \t]*\n.*?(?=^(?:config |menuconfig |endmenu\b|endif\b|source |if )|\Z)",txt)
            assert len(matches)==1,(symbol,len(matches))
            definitions.append(matches[0].rstrip()+"\n")
        else:
            (out/f"phase12-{name}-{symbol}-candidate-config.txt").write_text(found.stdout)
    sel="OP15_PROBE_"+name.upper()
    kc="\n".join(definitions)+f'\nconfig {sel}\n\ttristate "Offline {name} module probe"\n'+"".join(f"\tselect {sym}\n" for sym,_ in symbols)
    dc=f"CONFIG_{sel}=m\n"+"".join(f"CONFIG_{sym}=m\n" for sym,_ in symbols)
    for dest in (pkg,out):
        prefix="" if dest==pkg else "phase12-"
        (dest/f"{prefix}{name}.Kconfig").write_text(kc)
        (dest/f"{prefix}{name}.defconfig").write_text(dc)
PY
cat > "$PKG/BUILD.bazel" <<'EOF'
load("//build/kernel/kleaf:kernel.bzl", "ddk_module")

ddk_module(
    name = "qcom_pdr_msg",
    srcs = ["qcom_pdr_msg.c","pdr_internal.h"],
    hdrs = ["include/linux/soc/qcom/pdr.h","include/linux/soc/qcom/qmi.h"],
    includes = [".","include"],
    deps = ["//op15_phase11:qmi_helpers"],
    kconfig = "qcom_pdr_msg.Kconfig",
    defconfig = "qcom_pdr_msg.defconfig",
    out = "qcom_pdr_msg.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "msm_dma_iommu_mapping",
    srcs = ["msm_dma_iommu_mapping.c"],
    hdrs = ["include/linux/msm_dma_iommu_mapping.h","include/linux/qcom-dma-mapping.h"],
    includes = [".","include"],
    deps = [],
    kconfig = "msm_dma_iommu_mapping.Kconfig",
    defconfig = "msm_dma_iommu_mapping.defconfig",
    out = "msm_dma_iommu_mapping.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "pinctrl_msm",
    srcs = ["pinctrl-msm.c","pinctrl-msm.h"],
    hdrs = ["include/linux/pinctrl/qcom-pinctrl.h"] + glob(["drivers/pinctrl/**/*.h"]) + glob(["include/linux/firmware/qcom/**/*.h","include/linux/gunyah/**/*.h","include/linux/qtee_shmbridge.h","include/linux/qti-lcp-ppddr.h","include/soc/qcom/**/*.h","include/dt-bindings/firmware/**/*.h"]),
    includes = [".","include"],
    deps = ["//op15_phase10:qcom_scm"],
    kconfig = "pinctrl_msm.Kconfig",
    defconfig = "pinctrl_msm.defconfig",
    out = "pinctrl-msm.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "mem_prot",
    srcs = ["mem-prot.c"],
    hdrs = ["include/linux/mem-prot.h","include/linux/dma-mapping-fast.h","include/linux/io-pgtable-fast.h"] + glob(["include/linux/firmware/qcom/**/*.h","include/linux/gunyah/**/*.h","include/linux/qtee_shmbridge.h","include/linux/qti-lcp-ppddr.h","include/soc/qcom/**/*.h","include/dt-bindings/firmware/**/*.h"]),
    includes = [".","include"],
    deps = ["//op15_phase10:qcom_scm"],
    kconfig = "mem_prot.Kconfig",
    defconfig = "mem_prot.defconfig",
    out = "mem-prot.ko",
    kernel_build = "//common:kernel_aarch64",
)

ddk_module(
    name = "gh_rm_heap_manager",
    srcs = ["gh_rm_heap_manager.c","gh_rm_drv_private.h"],
    hdrs = ["include/linux/mem-prot.h","drivers/virt/gunyah/rsc_mgr.h"] + glob(["include/linux/firmware/qcom/**/*.h","include/linux/gunyah/**/*.h","include/linux/qtee_shmbridge.h","include/linux/qti-lcp-ppddr.h","include/soc/qcom/**/*.h","include/dt-bindings/firmware/**/*.h"]),
    includes = [".","include"],
    deps = ["//op15_phase8:gh_rm_drv",":mem_prot"],
    kconfig = "gh_rm_heap_manager.Kconfig",
    defconfig = "gh_rm_heap_manager.defconfig",
    out = "gh_rm_heap_manager.ko",
    kernel_build = "//common:kernel_aarch64",
)
EOF
cp "$PKG/BUILD.bazel" "$OUT/phase12-BUILD.bazel"
cat > "$OUT/phase12-stock-contract.json" <<'EOF'
{
  "qcom_pdr_msg": {
    "module": "qcom_pdr_msg.ko",
    "deps": [
      "qmi_helpers"
    ],
    "exports": [
      "servreg_location_entry_ei",
      "servreg_get_domain_list_req_ei",
      "servreg_get_domain_list_resp_ei",
      "servreg_register_listener_req_ei",
      "servreg_register_listener_resp_ei",
      "servreg_restart_pd_req_ei",
      "servreg_restart_pd_resp_ei",
      "servreg_state_updated_ind_ei",
      "servreg_set_ack_req_ei",
      "servreg_set_ack_resp_ei",
      "servreg_loc_pfr_req_ei",
      "servreg_loc_pfr_resp_ei"
    ],
    "required_provider_imports": {
      "qmi_helpers": [
        "qmi_response_type_v01_ei"
      ]
    }
  },
  "msm_dma_iommu_mapping": {
    "module": "msm_dma_iommu_mapping.ko",
    "deps": [],
    "exports": [
      "msm_dma_map_sg_attrs",
      "msm_dma_unmap_sg_attrs",
      "msm_dma_unmap_all_for_dev",
      "msm_dma_buf_freed"
    ],
    "required_provider_imports": {}
  },
  "pinctrl_msm": {
    "module": "pinctrl-msm.ko",
    "deps": [
      "qcom_scm"
    ],
    "exports": [
      "msm_pinctrl_dev_pm_ops",
      "debug_pintctrl_msm_enable",
      "debug_pintctrl_msm_disable",
      "noirq_msm_pinctrl_dev_pm_ops",
      "msm_gpio_mpm_wake_set",
      "msm_gpio_get_pin_address",
      "msm_qup_write",
      "msm_qup_read",
      "msm_spare_write",
      "msm_spare_read",
      "msm_pinctrl_probe",
      "msm_pinctrl_remove"
    ],
    "required_provider_imports": {
      "qcom_scm": [
        "qcom_scm_io_readl",
        "qcom_scm_io_writel"
      ]
    }
  },
  "mem_prot": {
    "module": "mem-prot.ko",
    "deps": [
      "qcom_scm"
    ],
    "exports": [
      "mem_prot_pool_free",
      "mem_prot_pool_alloc"
    ],
    "required_provider_imports": {
      "qcom_scm": [
        "qcom_scm_cfg_pddr_protected_region"
      ]
    }
  },
  "gh_rm_heap_manager": {
    "module": "gh_rm_heap_manager.ko",
    "deps": [
      "gh_rm_drv",
      "mem_prot"
    ],
    "exports": [
      "gh_rm_heap_get_total_heap_added",
      "gh_rm_heap_get_hyp_heap_free",
      "gh_rm_heap_shrink",
      "gh_rm_heap_memlend_prealloc"
    ],
    "required_provider_imports": {
      "gh_rm_drv": [
        "gh_rm_add_heap_memory",
        "gh_rm_heap_query",
        "gh_rm_remove_heap_memory",
        "gh_rm_vm_get_hyp_res",
        "ghd_rm_mem_lend",
        "ghd_rm_mem_reclaim"
      ],
      "mem_prot": [
        "mem_prot_pool_alloc",
        "mem_prot_pool_free"
      ]
    }
  }
}
EOF
printf '%s\n' 'Offline only. Pinctrl/IRQ, DMA ownership, DDR protection and Gunyah heap lifetimes require firmware, DT and device validation. ICE and full IOMMU utility composite deferred for source and API investigation. No forced loading, fake providers or flashing.' > "$OUT/phase12-notes.txt"
printf 'target\tbuild_rc\tabi_rc\tstock_contract_rc\n' > "$OUT/phase12-results.tsv"
failed=0
while read -r target module deps; do
  tables=()
  if [[ "$deps" != "-" ]]; then
    tables+=("$OUT/phase10-qcom_scm-exports.symvers" "$OUT/phase8-gh_rm_drv-exports.symvers" "$OUT/phase11-qmi_helpers-exports.symvers")
    for leaf in gh_arm_drv gh_dbl gh_msgq; do tables+=("$OUT/phase7-$leaf-exports.symvers"); done
    if [[ "$target" == gh_rm_heap_manager && -s "$OUT/phase12-mem_prot-exports.symvers" ]]; then
      tables+=("$OUT/phase12-mem_prot-exports.symvers")
    fi
    for table in "${tables[@]}"; do test -s "$table"; done
  fi
  rc=0; abi_rc=not_run; contract_rc=not_run
  tools/bazel build --config=fast --disk_cache=/home/runner/.cache/bazel --verbose_failures "//op15_phase12:$target" 2>&1 | tee "$OUT/phase12-$target-build.log" || rc=$?
  if [[ "$rc" == 0 ]]; then
    ko="bazel-bin/op15_phase12/$target/$module"
    exports="bazel-bin/op15_phase12/$target/${target}_Module.symvers"
    if [[ -s "$ko" && -f "$exports" ]]; then
      cp "$ko" "$OUT/phase12-$module"
      cp "$exports" "$OUT/phase12-$target-exports.symvers"
      abi_rc=0
      python3 "$ROOT/.github/scripts/op15-probe-abi.py" "$OUT/phase12-$module" "$OUT/Module.symvers" "${tables[@]}" > "$OUT/phase12-$target-abi.json" 2> "$OUT/phase12-$target-abi.stderr" || abi_rc=$?
      if [[ "$abi_rc" == 0 ]]; then
        contract_rc=0
        python3 - "$OUT" "$target" <<'PY' > "$OUT/phase12-$target-contract.json" || contract_rc=$?
import json,sys
from pathlib import Path
out=Path(sys.argv[1]); target=sys.argv[2]
expected=json.loads((out/"phase12-stock-contract.json").read_text())[target]
report=json.loads((out/f"phase12-{target}-abi.json").read_text())
exports={l.split()[1] for l in (out/f"phase12-{target}-exports.symvers").read_text().splitlines()}
missing=sorted(set(expected["exports"])-exports)
extra=sorted(exports-set(expected["exports"]))
refs={r["name"]:r for r in report["refs"]}
links={}
for dep,names in expected["required_provider_imports"].items():
    phase={"qcom_scm":"phase10","gh_rm_drv":"phase8","qmi_helpers":"phase11","mem_prot":"phase12"}[dep]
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
  printf '%s\t%s\t%s\t%s\n' "$target" "$rc" "$abi_rc" "$contract_rc" | tee -a "$OUT/phase12-results.tsv"
  if [[ "$rc" != 0 || "$abi_rc" != 0 || "$contract_rc" != 0 ]]; then failed=1; fi
done < <(python3 - "$OUT/phase12-stock-contract.json" <<'PY'
import json,sys
for t,m in json.load(open(sys.argv[1])).items():
    print(t,m["module"],",".join(m["deps"]) or "-")
PY
)
cmp "$OUT/Module.symvers" "$KERNEL/bazel-bin/common/kernel_aarch64/Module.symvers"
cat "$OUT/phase12-results.tsv"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  { echo '### OP15 Phase 12b: downstream providers (offline only)'; echo '~~~'; cat "$OUT/phase12-results.tsv"; echo '~~~'; } >> "$GITHUB_STEP_SUMMARY"
fi
exit "$failed"
