# SSE and SSE2 on Apple Silicon

The [Blood emitter](../engine/arm_simd.blood) translates 78 legacy x86-64 SIMD mnemonics to ARM64. ArmArc chooses a path at compilation time. On a host that exposes `hw.optional.arm.FEAT_AFP`, the default path keeps XMM registers in NEON registers and uses Arm's alternative floating-point behavior. Set `ARMARC_AFP=0` to keep registers live with portable floating-point instructions. Set `ARMARC_OPT=0` to load and write back XMM state at each instruction. This last switch also disables other engine optimizations.

## Instruction coverage

| Family | Supported instructions |
| --- | --- |
| Transfers | MOVAPS, MOVAPD, MOVUPS, MOVUPD, MOVDQA, MOVDQU, MOVSS, MOVSD, MOVD, MOVQ |
| Floating point | ADD, SUB, MUL, DIV, SQRT, MIN and MAX with SS, SD, PS or PD suffixes |
| Comparison | COMISS, COMISD, UCOMISS, UCOMISD |
| Conversion | CVTSI2SS, CVTSI2SD, CVTTSS2SI, CVTTSD2SI, CVTSS2SD, CVTSD2SS, CVTDQ2PS, CVTTPS2DQ |
| Bitwise logic | XORPS, XORPD, PXOR, ANDPS, ANDPD, PAND, ANDNPS, ANDNPD, PANDN, ORPS, ORPD, POR |
| Shuffle and extraction | SHUFPS, PSHUFD, PSHUFLW, PSHUFHW, PEXTRW, PUNPCKLBW, PUNPCKLDQ, PUNPCKLQDQ |
| Packed integer arithmetic | PCMPEQD, PCMPGTD, PADDD, PADDQ, PSUBD, PSRAD, PACKSSDW, PACKSSWB |

The [decoder](../engine/xdecode_simd.blood) accepts a subset of legacy encodings. The emitter rejects unsupported operand shapes before writing assembly. MMX, AVX, AVX-512, arbitrary MXCSR changes, unmasked floating-point traps and guest sticky exception flags remain outside this path.

## Register and memory contract

XMM register `n` occupies two little-endian 64-bit words at guest slots `24 + 2*n` and `25 + 2*n`. The [native dispatcher](../engine/arm_emit.blood) loads only the XMM registers referenced by the graph into `v16` through `v31`. It writes them back on every exit, including instruction limits, memory faults and transfer to the interpreter. Emitted code must preserve these registers across block transfers. A host call must first return through the common exit. SIMD code uses `v0` through `v7` as temporary registers and leaves the Darwin callee-saved vectors alone.

The caller checks the complete memory range and page permissions. `x8` contains the checked host pointer, `x14` the guest address and `x19` the state pointer. Packed memory operands require 16-byte alignment except MOVUPS, MOVUPD and MOVDQU. A fault reports the original guest address before the instruction modifies registers or memory. The comparison instructions update CF, PF, ZF, SF and OF in `x25` while preserving the direction flag.

The [shuffle emitter](../engine/arm_simd_shuffle.blood) recognizes common broadcasts, interleaves, rotations and zeroing instructions. For other permutations it reads the original operands before replacing an overlapping destination. Register MOVSS and MOVSD preserve high lanes. Memory loads of those instructions and MOVD or MOVQ into XMM clear high lanes.

The [integer emitter](../engine/arm_simd_integer.blood) and [interpreter](../engine/xref_simd_integer.blood) narrow signed lanes with saturation for PACKSSDW and PACKSSWB. PSRAD accepts both immediate and variable counts. Variable shifts read all 64 low bits and clamp before narrowing to the NEON shift count, so 256 still sign-fills each lane. PSHUFLW and PSHUFHW copy the unselected half from their source, even when the destination is different. PEXTRW uses the low three selector bits and zero-extends the extracted word.

## Floating-point behavior

The guest uses round-to-nearest-even, masked exceptions, signed zero and gradual underflow. The [floating-point emitter](../engine/arm_simd_float.blood) implements x86 results for unordered comparisons, MIN and MAX ties, NaN payload priority and invalid truncation. Invalid CVTT returns the signed integer minimum. The dispatcher saves and restores the caller's FPCR and FPSR.

On CPUs with FEAT_AFP, FPCR value 6 sets AH and NEP. AH selects the alternative NaN and min/max behavior. NEP lets scalar arithmetic preserve the upper lanes of its first source. A scalar SQRT with distinct operands still needs a lane insertion. FZ and FIZ stay clear so small inputs and results retain subnormal values. See the [Arm FPCR register description](https://support.arm.com/documentation/ddi0601/2023-12/AArch64-Registers/FPCR--Floating-point-Control-Register). The portable path sets FPCR to zero and emits explicit corrections where Arm and x86 differ.

## Verification

Run from the project root on an Apple Silicon Mac with the pinned Blood compiler and Apple command-line tools. The first two commands after `cd` require no Rosetta installation. The full audit and timing tests also require Rosetta.

```sh
cd engine
../.tools/blood check
../.tools/blood test --engine native --release -k SIMD
ARMARC_SIMD_AUDIT=1 ../.tools/blood test --engine native --release --show-output -k 'ARM64 SIMD matches'
ARMARC_SIMD_BENCH=1 ../.tools/blood test --engine native --release --show-output -k 'SIMD loop timing'
```

The [differential test](../engine/arm_simd_oracle_tests.blood) sends the same x86 machine bytes to the decoder and an x86-64 executable under Rosetta. It compares the Blood interpreter, per-instruction ARM64, portable live ARM64, the FEAT_AFP path when supported, and Rosetta. A row contains both 128-bit operands, a 16-byte memory slot, RAX and the tracked flags, including DF. The default run covers 16 rows per encoding against the interpreter.

The full audit checked **1,130,496 instruction and input cases** on an M4 Pro. Each implementation consumed the same rows.

- 269 register, memory, immediate and alias variants × 4,096 rows produced 1,101,824 results. The [input generator](../engine/arm_simd_cases_tests.blood) includes every pair of 40 edge values for each precision and seeded random bits. Cases include both signed zeros, subnormals, infinities, quiet and signaling NaNs, integer conversion boundaries, signed saturation limits and oversized shift counts.
- All 256 immediate values ran through each of four shuffle instructions in three operand forms, plus PEXTRW and immediate PSRAD. The 14 forms × 256 controls × 8 rows produced 28,672 results.

A separate [native dispatcher test](../engine/arm_simd_tick_tests.blood) checks all guest state and memory on normal exits, budget stops, interpreter handoff and faults. It starts with host flush-to-zero, default NaNs and a nondefault rounding mode. The guest generates invalid floating-point results and saturates packed integers. The test verifies that the dispatcher restores FPCR and FPSR, including the cumulative saturation flag. The fault cases cover a misaligned store, a store that straddles a read-only page and an out-of-range load.

## Windows game replay

Follow the [Water Sort setup](native-search.md) to build the engine. From the repository root, run the [external workload](../external/native/water-sort.sh) to check an unmodified Windows game against recorded input.

```sh
./external/native/water-sort.sh --matrix
./external/native/water-sort.sh --compare
```

The matrix compares captures and 15 frame checksums across compiler settings. Its `freestanding-Os` build exercises byte interleaving, word shuffles, signed packing, integer comparison, wide addition and word extraction during puzzle setup, painting and solving. Separate pours test the unsolvable warning and a valid move. Undo must restore the original image byte for byte.

The comparison runs the same guest with `ARMARC_OPT=0` and `ARMARC_OPT=1`. This measures the combined effect of native optimizations on a headless Win32 replay. Use the loops below to isolate changes to SIMD translation.

## Loop timings

The [timing test](../engine/arm_simd_bench_tests.blood) ran on an Apple M4 Pro with macOS 26.5.1 and Blood 0.0.25. Values are median nanoseconds per 16-byte input row across 12 trials. Lower is faster. The scalar loop reads and writes only the low 32 bits.

| Workload | Per-instruction state | Portable live | Live with FEAT_AFP | x86-64 via Rosetta |
| --- | ---: | ---: | ---: | ---: |
| Four-component matrix multiply | 6.873 | 3.106 | 1.080 | 1.069 |
| Packed integer shuffle and logic | 6.189 | 0.678 | 0.676 | 0.676 |
| Byte interleave, sign extension, compare and saturating pack | 9.339 | 1.260 | 1.258 | 1.679 |
| Scalar square, square root and integer conversion | 7.488 | 1.960 | 1.147 | 1.178 |

Each trial warms up for 128 passes and times 4,096 passes over 1,024 rows. The test rotates execution order and checks the final 16 KiB output against the interpreter on every trial. The ARM64 bodies use prechecked memory pointers. The timed section includes loop control and excludes compilation, process launch, guest dispatch, page checks, operating system services and graphics.

Keeping registers live reduced the cost of all four loops. The packing loop processed 1.33 times as many rows per second as Rosetta in both live modes. The other three loops had similar timings under FEAT_AFP and Rosetta. Small differences can change with system load. These results describe isolated instruction bodies. They do not measure game frame rates or attribute a speedup to the implementation language.
