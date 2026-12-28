# Sultan sched/fair and PELT optimizations

Source: `WildKernels/kernel_patches`, tree `9200df190a872d735d2c8ea41c691926bb094539`,
file `common/fair_6.12.patch`.
Upstream: Sultan Alsawaf, `kerneltoast/android_kernel_google_tensynos`
(commits `60d154f`, `bf7443e`, `5dca47b`, `9fdc36b`, `95cae7f`).
Vendored patch SHA-256:
`e55979b42f0bac7e4481c24183ff5319e044aaf97a63be02ea6a085e92238e2a`.

Edits `kernel/sched/fair.c` and `kernel/sched/sched-pelt.h`:
- set `sysctl_sched_migration_cost` to 0 (cores share the DSU cache, so cross-core migration
  is cheap — migrate sooner for responsiveness);
- iterate idle CPUs in plain ascending order during idle load balance;
- drop the throughput-only rule that pins tasks onto big CPUs and ignores power;
- do not needlessly migrate a lone task to a higher-capacity CPU, and drop the matching
  nohz-balancer kick;
- reduce the PELT half-life from 32ms to 16ms (`LOAD_AVG_PERIOD` 32->16,
  `LOAD_AVG_MAX` 47742->24130) so utilisation tracks load about twice as fast — quicker ramp
  to the right frequency/CPU for the owner's "more responsive" goal, and quicker decay back
  down when idle.

**Always active** (not governor-gated): these are the CFS/EAS load-balance paths and the PELT
table, in effect whenever the kernel runs this build. No exported symbol, struct layout or KMI
change (a `const_debug` scalar, static functions, and a generated header table), so signed
vendor modules keep loading. On a WALT-governed OPLUS build some of these fair.c paths may be
bypassed by vendor hooks, which only reduces both the effect and the risk.

The PELT half-life is changed at compile time here (the reversible runtime alternative,
`kernel.sched_pelt_multiplier`, is not guaranteed to exist on the OPLUS android16-6.12 source).
Gated by the `FAIR` feature token (also applied on `feature_set == 'All'`), 6.12 only. Applied
with `git apply --check` then `git apply` (fail-closed). Host CI compilation is not physical
OnePlus 15 validation.
