#!/usr/bin/env bash
# Apply the reviewed Sultan schedutil optimizations (android16-6.12) atomically.
# Usage: schedutil_sultan_apply.sh <kernel/common> <patch>
set -euo pipefail

COMMON="${1:?kernel/common directory}"
PATCH="$(readlink -f "${2:?patch file}")"
die() { echo "schedutil-sultan: $*" >&2; exit 1; }

[ -s "$PATCH" ] || die "patch is missing or empty: $PATCH"
cd "$COMMON"
[ -f kernel/sched/cpufreq_schedutil.c ] || die "$COMMON is not a kernel tree (kernel/sched/cpufreq_schedutil.c absent)"
grep -q '^VERSION = 6$' Makefile && grep -q '^PATCHLEVEL = 12$' Makefile \
  || die "schedutil-sultan is wired for Linux 6.12 only"
! grep -q 'sugov_should_rate_limit' kernel/sched/cpufreq_schedutil.c || die "tree already carries the schedutil optimizations"
! grep -q '/lib/modules' "$PATCH" || die "desktop host-module targets must not enter an Android in-tree patch"

# git apply is atomic: a failed check or apply leaves no partially patched tree.
git apply --check "$PATCH"
git apply "$PATCH"

grep -q 'sugov_should_rate_limit' kernel/sched/cpufreq_schedutil.c || die "rate-limit helper missing after apply"
grep -q 'tunables->rate_limit_us = 2000;' kernel/sched/cpufreq_schedutil.c || die "2000us default rate limit missing after apply"
grep -q 'mult_frac(100, freq - h_freq, l_freq - h_freq)' kernel/sched/cpufreq_schedutil.c || die "close-frequency step-down missing after apply"
echo "schedutil-sultan: applied; schedutil governor tuning in place (active only when schedutil governs)"
