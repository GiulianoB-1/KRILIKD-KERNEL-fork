# rcu grace-period unbound workqueue

Source: `WildKernels/kernel_patches`, tree `9200df190a872d735d2c8ea41c691926bb094539`,
file `common/rcu_unbound_6.12.patch`.
Upstream: Sultan Alsawaf, `kerneltoast/android_kernel_google_tensynos`
("rcu: Make the grace period workers unbound again", short `450861b`).
Vendored patch SHA-256:
`fc9816990d8b9f85a388f7bfd80c16fc3171b819d47c27c39c05b9a032847927`.

One-line change in `kernel/rcu/tree.c`: the `rcu_gp` workqueue (Tree SRCU and expedited
grace periods) is allocated `WQ_MEM_RECLAIM | WQ_UNBOUND` instead of `WQ_MEM_RECLAIM`, so its
workers are not pinned to the CPU that queued them and the scheduler can place them where it
is cheapest. On this base `rcu_par_gp_wq` no longer exists, so only `rcu_gp_wq` is changed.

`rcu_gp_wq` is an internal static variable: no exported symbol, struct layout or KMI change,
so signed vendor modules keep loading. Built into the kernel Image. The 6.12 benefit is
modest (expedited GPs already route through a dedicated worker) but the risk is near zero.
Always applied for android14-6.1 (AOSP and OnePlus source), android15-6.6 and android16-6.12.

Applied with `git apply --check` then `git apply` (fail-closed). Host CI compilation is not
physical OnePlus 15 validation.

## 6.1 and 6.6

The same change from the same series, tree `68c7cbdc396edf237dd27fbda653236846e931c5`:

| Patch | Upstream file | SHA-256 |
|---|---|---|
| `0001-linux6.1-rcu-unbound.patch` | `common/rcu_unbound_6.1.patch` | `9f17423c8cebac4226155ad25b055c909fcac0b7b111aae7d16c15b5afa20bb0` |
| `0001-linux6.6-rcu-unbound.patch` | `common/rcu_unbound_6.6.patch` | `9888339f96838f6a65a5235c0114b0d6f687b28284bd25b7a0300ee3c83711cf` |

These bases still have `rcu_par_gp_wq` (built only without `CONFIG_RCU_EXP_KTHREAD`), so it is made unbound too.

Checked with `git apply --check` on the released sources: AOSP 6.1.157 and 6.6.118, and the OnePlus sm8650 6.1.157 tree.
