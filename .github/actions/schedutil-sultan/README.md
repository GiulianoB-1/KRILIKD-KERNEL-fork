# Sultan schedutil optimizations

Source: `WildKernels/kernel_patches`, tree `9200df190a872d735d2c8ea41c691926bb094539`,
file `common/schedutil_6.12.patch`.
Upstream: Sultan Alsawaf, `kerneltoast/android_kernel_google_tensynos`
(commits `7a34bea`, `2098d80`, `df27789`, `e57e985`, `627184a`, `56040db`).
Vendored patch SHA-256:
`0c6169e9ab0b427aed1093d429724a39931df95bfc2386a7df52078e12dba5fa`.

Edits only `kernel/sched/cpufreq_schedutil.c` (the schedutil governor):
- bypass the rate limit when scaling **up** under frequency-invariant utilization, keep it for
  frequency **reductions** (quicker ramp-up, same down-shift damping);
- amend an in-progress frequency request instead of waiting a full interval;
- pick the frequency step below the computed one when it is within 20% (less overshoot, so
  less energy and heat for the same work);
- allow a single-CPU frequency drop without the "recently idle" hold;
- let the sugov kthread float across related CPUs when the policy allows DVFS from any CPU;
- set the default rate limit to 2000us.

**Scope and risk.** schedutil is not the active governor on a stock OnePlus boot (the OPLUS
build runs its walt/uag governor), so this tuning is **dormant** until something selects the
schedutil governor at runtime — the ASB governor lever, or the opt-in `force-schedutil`
action. `struct sugov_cpu` is file-local and no exported/KMI symbol changes, so signed vendor
modules keep loading. The patch drops the **call site** of the
`trace_android_rvh_set_sugov_update` vendor hook inside the schedutil path; the tracepoint
symbol itself is untouched, and the path runs only when schedutil governs, so a stock-governor
boot is unaffected.

Gated by the opt-in `SCHEDUTIL` feature token (also applied on `feature_set == 'All'`), 6.12
only. Applied with `git apply --check` then `git apply` (fail-closed). Host CI compilation is
not physical OnePlus 15 validation.
