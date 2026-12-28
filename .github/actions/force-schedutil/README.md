# force-schedutil governor redirect (opt-in)

Source: `WildKernels/kernel_patches`, tree `9200df190a872d735d2c8ea41c691926bb094539`,
file `common/cpufreq_force_schedutil_6.12.patch`.
Upstream: none — this is a WildKernels addition (signed off by `fatalcoder524`); there is no
mainline/kerneltoast equivalent.
Vendored patch SHA-256:
`ce7a02f218a88f4e3223d3699cc9801753486681fe7550bbf07192910c90429f`.

Edits only `drivers/cpufreq/cpufreq.c`: in `store_scaling_governor()` (the sysfs write path),
any governor request other than `schedutil`/`performance`/`powersave` is redirected to
`schedutil`. This keeps the Sultan-tuned schedutil governor active on a device whose vendor
code selects the OPLUS `uag`/`walt` governor at boot, while leaving `performance`/`powersave`
switching (PowerHAL power modes) and sched_ext (scx) intact. Only the sysfs store path is
intercepted; internal `cpufreq_set_policy()` callers are unaffected.

**Off by default, opt-in.** This is the most invasive of the scheduler patches: it overrides
the vendor's governor choice across the whole power/thermal stack, so it is gated by the
opt-in `FORCESU` feature token and is **never** implied by `feature_set == 'All'` (like the
`EXECGATE` token). 6.12 only.

The reversible, everyday way to "enable schedutil from ASB" is the ASB governor lever, which
writes `schedutil` to `scaling_governor` at runtime (no reflash, fully reversible) and relies
only on the Step-3 `schedutil-sultan` tuning being compiled in. `force-schedutil` is the hard
build-time option for the case where vendor code keeps reverting that runtime choice; pair it
with `schedutil-sultan` and validate thermal + battery A/B on-device before relying on it.

Applied with `git apply --check` then `git apply` (fail-closed). Host CI compilation is not
physical OnePlus 15 validation.
