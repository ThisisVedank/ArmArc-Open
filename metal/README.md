# ArmArc Metal probe

Run on an Apple silicon Mac with a Metal device and the local Blood 0.0.25 toolchain.
From the repository root, run these commands.

```sh
cd metal
mkdir -p .blood
../.tools/blood test --engine native
../.tools/blood check
../.tools/blood lint
../.tools/blood build -o .blood/metal-probe
.blood/metal-probe
```

For a separate run with Metal API validation, use `MTL_DEBUG_LAYER=1 .blood/metal-probe`. Validation adds overhead.

Blood calls Metal and the Objective-C runtime through system FFI. The probe creates the default device and a command queue. Each command buffer encodes one 4 MiB blit between shared buffers. It waits for completion, checks the command status and compares every destination byte against the original CPU data. The two source patterns differ at every byte, so a skipped copy leaves the wrong data. A missing GPU, allocation failure, command failure or mismatch produces a nonzero exit status. The native tests also require a Metal device.

The probe verifies one warm-up copy before timing eight copies. It reports both totals in nanoseconds.

- `commit_wait_total_ns` sums the host intervals from just before commit through the return of `waitUntilCompleted`. This includes scheduling and synchronization. It excludes encoding and verification.
- `gpu_total_ns` sums Metal's `GPUEndTime - GPUStartTime` intervals for those command buffers. The probe prints `unavailable` if any interval lacks a positive start or duration.

The two clocks cover overlapping work. Do not add the totals. The probe reuses buffers and waits after every submission. Cache effects and CPU readback between submissions can affect the timings. These measurements describe this serial copy workload only. They do not estimate peak memory bandwidth, rendering speed or game performance.
