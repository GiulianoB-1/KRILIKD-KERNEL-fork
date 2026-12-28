#!/usr/bin/env bash
# Apply the reviewed rcu grace-period unbound workqueue patch (android16-6.12) atomically.
# Usage: rcu_unbound_apply.sh <kernel/common> <patch>
set -euo pipefail

COMMON="${1:?kernel/common directory}"
PATCH="$(readlink -f "${2:?patch file}")"
die() { echo "rcu-unbound: $*" >&2; exit 1; }

[ -s "$PATCH" ] || die "patch is missing or empty: $PATCH"
cd "$COMMON"
[ -f kernel/rcu/tree.c ] || die "$COMMON is not a kernel tree (kernel/rcu/tree.c absent)"
grep -q '^VERSION = 6$' Makefile && grep -q '^PATCHLEVEL = 12$' Makefile \
  || die "rcu-unbound is wired for Linux 6.12 only"
! grep -qF 'rcu_gp", WQ_MEM_RECLAIM | WQ_UNBOUND' kernel/rcu/tree.c || die "tree already carries unbound rcu_gp"
! grep -q '/lib/modules' "$PATCH" || die "desktop host-module targets must not enter an Android in-tree patch"

# git apply is atomic: a failed check or apply leaves no partially patched tree.
git apply --check "$PATCH"
git apply "$PATCH"

grep -qF 'rcu_gp", WQ_MEM_RECLAIM | WQ_UNBOUND, 0);' kernel/rcu/tree.c || die "unbound rcu_gp missing after apply"
echo "rcu-unbound: applied; rcu_gp workqueue is unbound"
