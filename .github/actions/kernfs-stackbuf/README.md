# kernfs small-write on-stack buffer

Source: `WildKernels/kernel_patches`, tree `9200df190a872d735d2c8ea41c691926bb094539`,
file `common/kernfs_stackbuf_6.12.patch`.
Upstream: Sultan Alsawaf, `kerneltoast/android_kernel_google_tensynos`
("kernfs: Avoid dynamic memory allocation for small write_iter() buffers", short `7798189`).
Vendored patch SHA-256:
`735292e8b3d9983d26570d62e5402fe2d88fa90a85573d0b97e9be1c3188ad3f`.

The patch edits only the static function `kernfs_fop_write_iter()` in `fs/kernfs/file.c`.
Writes shorter than 64 bytes use a 64-byte on-stack buffer instead of `kmalloc`/the
preallocated buffer; the free/unlock path is guarded (`else if (buf != buf_onstack)`) so the
stack buffer is never freed or unlocked. It adds `#include <linux/sizes.h>` for `SZ_64`.
Small `sysfs`/`procfs`/`cgroup` writes — the common case — then avoid a per-write allocation.

No exported symbol, struct layout or KMI symbol changes: the GKI vendor-module interface is
unchanged and signed vendor modules keep loading. The change is compiled into the kernel
Image (it is not a module and has no runtime toggle, because it alters no behavior beyond
avoiding a small allocation).

Applied with `git apply --check` then `git apply` (fail-closed: a rejected patch aborts the
build and leaves no partially patched tree). Always applied for android14-6.1 (AOSP and OnePlus source), android15-6.6 and android16-6.12.

Host patch application and CI compilation are not physical OnePlus 15 validation.

## 6.1 and 6.6

The same change from the same series, tree `68c7cbdc396edf237dd27fbda653236846e931c5`:

| Patch | Upstream file | SHA-256 |
|---|---|---|
| `0001-linux6.1-kernfs-stackbuf.patch` | `common/kernfs_stackbuf_6.1.patch` | `29b0deec5773ab3dd9fc5a67d7bc0290aff77f225c4756ac3e0f621a882be227` |
| `0001-linux6.6-kernfs-stackbuf.patch` | `common/kernfs_stackbuf_6.6.patch` | `814e1723705de0600bee67dea3258740ceb7ce59d699f3aa9f8dc144b6f20885` |

Checked with `git apply --check` on the released sources: AOSP 6.1.157 and 6.6.118, and the OnePlus sm8650 6.1.157 tree.
