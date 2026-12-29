#!/usr/bin/env bash
# Apply the reviewed rcu grace-period unbound workqueue patch (android14-6.1, android15-6.6, android16-6.12) atomically.
# Usage: rcu_unbound_apply.sh <kernel/common> <patch>
set -euo pipefail

COMMON="${1:?kernel/common directory}"
PATCH="$(readlink -f "${2:?patch file}")"
die() { echo "rcu-unbound: $*" >&2; exit 1; }

[ -s "$PATCH" ] || die "patch is missing or empty: $PATCH"
cd "$COMMON"
[ -f kernel/rcu/tree.c ] || die "$COMMON is not a kernel tree (kernel/rcu/tree.c absent)"
grep -q '^VERSION = 6$' Makefile && grep -qE '^PATCHLEVEL = (1|6|12)$' Makefile \
  || die "rcu-unbound is wired for Linux 6.1, 6.6 and 6.12 only"
LEVEL="$(sed -n 's/^PATCHLEVEL = //p' Makefile)"
[ "$(basename "$PATCH")" = "0001-linux6.${LEVEL}-rcu-unbound.patch" ] || die "patch $(basename "$PATCH") is not for Linux 6.$LEVEL"
! grep -qF 'rcu_gp", WQ_MEM_RECLAIM | WQ_UNBOUND' kernel/rcu/tree.c || die "tree already carries unbound rcu_gp"
! grep -q '/lib/modules' "$PATCH" || die "desktop host-module targets must not enter an Android in-tree patch"

# git apply is atomic: a failed check or apply leaves no partially patched tree.
git apply --check "$PATCH"
git apply "$PATCH"

grep -qF 'rcu_gp", WQ_MEM_RECLAIM | WQ_UNBOUND, 0);' kernel/rcu/tree.c || die "unbound rcu_gp missing after apply"
# 6.1 and 6.6 also have the expedited-GP queue; 6.12 dropped it.
! grep -qF 'alloc_workqueue("rcu_par_gp", WQ_MEM_RECLAIM, 0)' kernel/rcu/tree.c || die "rcu_par_gp is still bound after apply"
echo "rcu-unbound: applied; rcu_gp workqueue is unbound"
