# Integer code generation on Apple Silicon

The [Blood emitter](../engine/arm_math.blood) translates decoded x64 integer instructions into AArch64 assembly. It runs during compilation. The generated arithmetic needs no interpreter or runtime helper calls.

## Register contract

[The instruction emitter](../engine/arm_emit.blood) resolves and checks guest memory. It loads the destination, source and third operand into `x0`, `x1` and `x2`, zero-extended from their decoded widths. `arm_math_mask` leaves an ordinary result in `x0`. The caller writes the requested number of bytes and clears the upper half on a 32-bit register write. CMP, TEST and BT have no destination write. BT currently accepts only a register bit base and wraps the index at the operand width.

`x19` points to sixteen 64-bit guest register slots in ModRM order. The [implicit product and division forms](../engine/arm_math_product.blood) and CWD, CDQ and CQO update AX, DX or their wider forms directly. The emitter preserves `x8` for the caller's checked store address. DIV and IDIV branch to `Lfault` on a zero divisor or an out-of-range quotient before changing either register. For a 128-bit dividend the generated code uses UDIV when the upper magnitude is zero. A nonzero upper half needs a 64-step division.

## Flags and conditions

`x25` carries CF, PF, ZF, SF and OF in their x86 bit positions. The [lifter](xlift.md) supplies a mask of these five bits needed after each instruction. A zero mask lets the emitter omit output flags. ADC and SBB still read the incoming carry. INC and DEC preserve it. Arithmetic always preserves the direction flag, DF, which guest string operations use to choose the direction of a copy.

The [shift code](../engine/arm_math_shift.blood) preserves flags for a zero masked count. For a count above one it keeps the old OF because x86 leaves that bit undefined.

When `arm_uses_immediate` is true, the emitter knows the shift or rotate count at compile time. The caller can omit loading the immediate operand. SHLD and SHRD still read their source register. A masked-zero immediate emits no arithmetic. A nonzero immediate lets 32-bit and 64-bit double shifts use EXTR to select the requested bits from a pair of registers.

`arm_condition` produces zero or one in `x3` for any of the 16 condition codes. `arm_jump_false` uses a nearby numeric label to skip an unconditional branch. [Fused selection](../engine/arm_math_select.blood) can translate a CMP or TEST followed by a register SETcc or CMOVcc directly into an ARM condition and a register write. The caller must check that the second instruction has no external entry, the budget covers both instructions and no flags are live afterward. A byte write to AH through BH changes only the second byte of the corresponding slot. A 32-bit CMOVcc clears the upper half even when the condition is false.

## Reproduce the checks

On an Apple Silicon Mac with Xcode Command Line Tools, run the focused engine tests from the repository root.

```sh
./scripts/setup.sh
(cd engine && ../.tools/blood test --engine native --release \
    -k 'native ARM64 arithmetic' -k 'fused select' -k 'math rejects')
```

The [native suite](../engine/arm_math_tests.blood) assembles and runs 45 arithmetic cases including divide faults. It checks all 16 conditions and branches against six flag states, then runs [6,400 fused selections](../engine/arm_math_select_tests.blood) against an independent truth table. The [shift tests](../engine/arm_math_shift_tests.blood) compare immediate and CL counts in 1,326 cases, including masked-zero counts. The immediate tests put a different count in the runtime register to detect accidental reads.

For a second comparison, run the following command on a Mac with Rosetta installed. The script exits with status 77 if that prerequisite is missing. Rosetta is optional for the engine tests.

```sh
./validation/arith/check.sh
```

The [Blood generator](../validation/arith/oracle.blood) feeds reproducible boundary values and seeded inputs to two Mach-O programs. One runs x86-64 instructions under Rosetta. The other runs the emitter's ARM64 instructions directly. The comparison covers destination bytes, RAX, RDX, DF and defined live flags. It excludes undefined double-shift results and uses nonfaulting divisors. The native suite tests fault paths separately.

| Workload | Compared rows |
| --- | ---: |
| 188 single-instruction variants, 766,172 defined cases repeated under 32 masks | 24,517,504 |
| 640 fused variants with 4,096 inputs each | 2,621,440 |
| Total | 27,138,944 |

Each output line reports a case count and an error count. A mismatch prints the first failing input per variant and exits unsuccessfully. The counts measure agreement with Rosetta on these inputs. They give no estimate of game speed or compatibility.
