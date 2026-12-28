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
Always applied for android16-6.12 (CPH2745/SM8850).

Applied with `git apply --check` then `git apply` (fail-closed). Host CI compilation is not
physical OnePlus 15 validation.
