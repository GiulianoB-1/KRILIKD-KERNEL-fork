#!/usr/bin/env bash
# Apply the reviewed force-schedutil governor redirect (android16-6.12) atomically.
# Opt-in only (FORCESU token). Usage: force_schedutil_apply.sh <kernel/common> <patch>
set -euo pipefail

COMMON="${1:?kernel/common directory}"
PATCH="$(readlink -f "${2:?patch file}")"
die() { echo "force-schedutil: $*" >&2; exit 1; }

[ -s "$PATCH" ] || die "patch is missing or empty: $PATCH"
cd "$COMMON"
[ -f drivers/cpufreq/cpufreq.c ] || die "$COMMON is not a kernel tree (drivers/cpufreq/cpufreq.c absent)"
grep -q '^VERSION = 6$' Makefile && grep -q '^PATCHLEVEL = 12$' Makefile \
  || die "force-schedutil is wired for Linux 6.12 only"
! grep -q 'strcpy(str_governor, "schedutil")' drivers/cpufreq/cpufreq.c || die "tree already carries the governor redirect"
! grep -q '/lib/modules' "$PATCH" || die "desktop host-module targets must not enter an Android in-tree patch"

# git apply is atomic: a failed check or apply leaves no partially patched tree.
git apply --check "$PATCH"
git apply "$PATCH"

grep -q 'strcmp(str_governor, "schedutil")' drivers/cpufreq/cpufreq.c || die "governor allowlist missing after apply"
grep -q 'strcpy(str_governor, "schedutil")' drivers/cpufreq/cpufreq.c || die "governor redirect missing after apply"
echo "force-schedutil: applied; non-schedutil governor requests redirect to schedutil (performance/powersave preserved)"
