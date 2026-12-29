# Reference x64 interpreter

[The interpreter](../engine/xref.blood) executes the instructions in a [validated graph](xlift.md) directly in Blood. It gives the ARM64 backend a second implementation to compare against. Both share the loader, decoder, guest memory layout and host services. A matching result alone cannot rule out a bug in one of those shared components.

## State and execution

Call `xreference(ops, pcmap, mut regs, mut memory, perms)` with `XSTATE` words from [the guest ABI](../engine/abi.blood). The first 16 words are the integer registers in x86 ModR/M order. The low and high halves of XMM register `n` live at `24 + 2*n` and `25 + 2*n`. All instruction addresses, branch targets and memory operands are absolute guest addresses. The host keeps guest bytes in a slice beginning at `XBASE`, with `XLIMIT` as the exclusive upper bound.

The interpreter starts at `XRIP`. It checks the current PC against the graph before charging `XLEFT`. The next sequential entry and the most recent transfer target can be reused after verifying their addresses. Other transfers go through `pcmap`. The lifter validates executable pages before the host calls the interpreter.

| Return code | State on return |
| --- | --- |
| `XUNMAPPED` | `XRIP` is absent from the graph. The missing instruction costs nothing. The host decides whether the target is a registered service, a return or an error. |
| `XBUDGET` | The instruction at `XRIP` is mapped but has no remaining budget. The host may add budget and resume. |
| `XFAULT` | `XRIP` and `XFAULT_PC` identify the charged instruction. `XFAULT_ADDR` is the first byte of the failing access, or zero for a divide exception or breakpoint. |
| `XUNSUPPORTED` | The supplied instruction or register layout is unsupported. Unknown byte encodings normally fail in the decoder before execution. |
| `XRANDOM` | RDRAND has consumed one budget unit. The host supplies bits to `xrandom_finish` at the current PC. The helper writes the register, sets CF and advances `XRIP` without charging again. |

CALL pushes its return address onto the guest stack. RET pops the target and applies any encoded stack adjustment. Imports use the same guest stack as other calls. No guest address is a callable host pointer.

## Memory and repeated instructions

[Memory checks](../engine/xref_memory.blood) cover both the virtual range and the backing slice. Each 4 KiB permission byte uses bit values 1 for reads, 2 for writes and 4 for execution. A write to an executable page always faults. The interpreter validates every page touched by a single access before writing its first byte. A read-modify-write needs both permissions.

REP MOVS and REP STOS consume one budget unit per element, with a minimum of one when RCX starts at zero. A zero count performs no memory access. Successful iterations update the applicable RSI and RDI pointers, decrement RCX and keep `XRIP` at the instruction until completion. A failed iteration consumes its step but leaves its count and pointers unchanged. Earlier iterations remain visible. This also preserves x86 ordering for overlapping copies. The direction bit controls pointer movement.

## Arithmetic and CPU limits

[Integer operations](../engine/xref_arithmetic.blood) track CF, PF, ZF, SF and OF. Narrow writes preserve the untouched bits of their parent register. A 32-bit write clears the upper half. [Multiplication and division](../engine/xref_product.blood) use a pair of 64-bit words for full-width products and dividends. Overflowing or zero-divisor DIV and IDIV leave the destination registers unchanged.

The [SSE and SSE2 implementation](../engine/xref_simd.blood) handles the legacy forms accepted by [the decoder](../engine/xdecode_simd.blood). It assumes the default floating-point rounding mode, masked exceptions and gradual underflow. It does not model guest changes to MXCSR, sticky exception flags, x87 or AVX. MIN and MAX select the second input on unordered comparisons and zero ties. Aligned packed memory forms require a 16-byte boundary. MOVUPS, MOVUPD and MOVDQU allow unaligned access.

[CPUID](../engine/xref_system.blood) reports the synthetic vendor string `ArmArcArmArc`, basic leaf 1 as the maximum, and only ECX bit 30 on leaf 1 for the RDRAND host service. Other leaves return zero. The host must supply randomness for ordinary runs. Tests can inject fixed bits through the same completion helper.

## Verification

From the repository root, run the focused suite with the installed Blood toolchain.

```sh
cd engine
../.tools/blood check
../.tools/blood test --engine native --release -k reference
../.tools/blood test --engine native --guard -k reference
```

The tests cover [branches, guest memory and stack faults](../engine/xref_tests.blood), [integer arithmetic](../engine/xref_arithmetic_tests.blood), [vector operations](../engine/xref_simd_tests.blood) and [host events and string instructions](../engine/xref_system_tests.blood). Compare only architecturally defined flags when checking an external x86 result. For example, a shift by more than one leaves OF undefined.

For an end-to-end comparison, use a built `bin/armarc-engine` and the two original Windows fixtures. Run these commands from the repository root.

```bash
set -eo pipefail
for backend in interpret run
do
    ./bin/armarc-engine "$backend" games/skyline/prism.exe --verify | cmp - games/skyline/verify.txt
    ./bin/armarc-engine "$backend" games/aster/aster.exe --verify | cmp - games/aster/verify.txt
done
```

[Prism Run](../games/skyline/README.md) verifies the software framebuffer. [Aster](../games/aster/README.md) checks game state and submitted vertices. Aster's digest does not cover final Metal pixels. A headless replay also excludes interactive window presentation and user input latency.

To compare interactive play, set `ARMARC_INPUT` to [Prism Run's keyboard recording](../games/skyline/input.tsv) or [Aster's recording](../games/aster/input.tsv), set `ARMARC_TRACE=1`, and omit `--verify`. Each backend writes a tab-separated frame index and checksum to standard error. The Prism Run replay produces 270 framebuffer checksums and the Aster replay produces 292 vertex checksums. Compare the complete traces between backends, then check the selected frames against the games' independent [Prism Run](../games/skyline/input-frames.tsv) and [Aster](../games/aster/input-frames.tsv) values.
