#!/usr/bin/env bash
# Apply the reviewed kernfs small-write on-stack buffer (android14-6.1, android15-6.6, android16-6.12) atomically.
# Usage: kernfs_stackbuf_apply.sh <kernel/common> <patch>
set -euo pipefail

COMMON="${1:?kernel/common directory}"
PATCH="$(readlink -f "${2:?patch file}")"
die() { echo "kernfs-stackbuf: $*" >&2; exit 1; }

[ -s "$PATCH" ] || die "patch is missing or empty: $PATCH"
cd "$COMMON"
[ -f fs/kernfs/file.c ] || die "$COMMON is not a kernel tree (fs/kernfs/file.c absent)"
grep -q '^VERSION = 6$' Makefile && grep -qE '^PATCHLEVEL = (1|6|12)$' Makefile \
  || die "kernfs-stackbuf is wired for Linux 6.1, 6.6 and 6.12 only"
LEVEL="$(sed -n 's/^PATCHLEVEL = //p' Makefile)"
[ "$(basename "$PATCH")" = "0001-linux6.${LEVEL}-kernfs-stackbuf.patch" ] || die "patch $(basename "$PATCH") is not for Linux 6.$LEVEL"
! grep -q 'buf_onstack' fs/kernfs/file.c || die "tree already carries the kernfs stack buffer"
! grep -q '/lib/modules' "$PATCH" || die "desktop host-module targets must not enter an Android in-tree patch"

# git apply is atomic: a failed check or apply leaves no partially patched tree.
git apply --check "$PATCH"
git apply "$PATCH"

grep -q 'char buf_onstack\[SZ_64\]' fs/kernfs/file.c || die "on-stack buffer missing after apply"
grep -q '#include <linux/sizes.h>' fs/kernfs/file.c || die "SZ_64 include missing after apply"
grep -q 'else if (buf != buf_onstack)' fs/kernfs/file.c || die "free-path guard missing after apply"
echo "kernfs-stackbuf: applied; small kernfs writes avoid kmalloc"
