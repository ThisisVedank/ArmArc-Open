# AMD64 instruction decoder

[`xdecode(data, pc)`](../engine/xdecode.blood) decodes one instruction from the start of a byte slice. `pc` is its absolute guest virtual address. The decoder reads at most 15 bytes and returns `None` for truncated, overlong or unsupported forms. It never follows a pointer or reads another guest location. The [lifter](xlift.md) checks fetch permissions and follows control flow.

## Operand conventions

The decoder produces an [`XIns`](../engine/ir.blood) in Intel operand order. `size` includes all prefixes and trailing immediates. An ordinary binary operation updates `dst` using `src`. A single explicit operand goes in `dst`, including the divisor in `div` and the target in `call`. Three-operand `imul` computes `src * aux`. Double shifts and shuffles use `aux` for the count or control byte.

| `XArg.tag` | Meaning |
| --- | --- |
| 0 | No operand |
| 1 | Integer register 0–15 in x86 encoding order |
| 2 | Immediate in `value`. Direct branches carry an absolute target |
| 3 | Memory at `reg + index * scale + value` modulo 2⁶⁴ |
| 4 | AH, CH, DH or BH, selected by `reg` 0–3 |
| 5 | XMM0–XMM15 |

In a memory operand, 16 means an absent register and base 17 is the RIP immediately after this instruction. The decoder sign-extends displacements and narrower signed immediates. `width` is the effective operand size in bytes. For a scalar XMM operation it identifies the lane or transfer size. The instruction determines whether the remaining lanes survive. Any REX prefix selects SPL, BPL, SIL and DIL in place of the four high-byte registers.

## Integer coverage

* Data movement includes `mov` with immediate, register, ModR/M and absolute-offset forms, `movzx`, `movsx`, `lea`, `xchg` and `bswap`. The 32- and 64-bit destination forms of MOVSXD and the accumulator extensions CBW, CWDE and CDQE decode as `movsx`.
* Arithmetic and logic include `add`, `adc`, `sub`, `sbb`, `cmp`, `and`, `or`, `xor`, `test`, `inc`, `dec`, `neg`, `not`, `mul`, all three `imul` forms, `div`, `idiv`, `cwd`, `cdq` and `cqo`.
* Bit operations include `shl`, `shr`, `sar`, `shld`, `shrd`, `rol`, `ror` and register-based `bt`. Memory bit strings are unsupported.
* Stack and control flow include word and qword `push` and `pop`, `leave`, near `call`, `jmp`, `ret` with optional stack adjustment and all 16 `jcc`, `setcc` and `cmovcc` conditions. `cc` holds the x86 condition nibble or 16 for instructions without a condition code. `loop` uses an absolute target and tests RCX after decrementing it. `int3` is an explicit trap.
* `cpuid` has implicit register operands. `rdrand` takes a 16-, 32- or 64-bit register destination. Decoding either instruction makes no host CPU query.
* The string forms `lods`, `stos`, `rep_movs` and `rep_stos` use 1-, 2-, 4- or 8-byte elements. Their operands name the accumulator, memory at RSI or memory at RDI. Index updates and the RCX count for repeated forms are implicit. The integer string move and scalar double-precision XMM move have distinct names in the IR.
* The decoder accepts single- and multi-byte `nop`, including compiler padding. PAUSE and ENDBR64 decode as no-ops. REP RET decodes as `ret`.

## Legacy SSE and SSE2 coverage

[`xsimd_operation`](../engine/xdecode_simd.blood) selects the SIMD path. Most forms have a tag 5 operand. CVTTSS2SI and CVTTSD2SI can convert straight from memory to a general-purpose register, so the predicate also checks those mnemonics.

| Family | Supported mnemonics |
| --- | --- |
| Transfers | `movaps`, `movapd`, `movups`, `movupd`, `movdqa`, `movdqu`, `movss`, `movsd`, `movd`, `movq` |
| Floating-point arithmetic | `add`, `sub`, `mul`, `div`, `sqrt`, `min` and `max`, each with `ss`, `sd`, `ps` and `pd` suffixes |
| Scalar comparisons | `comiss`, `comisd`, `ucomiss`, `ucomisd`. Only these SIMD forms update the tracked integer flags |
| Bitwise logic | `andps`, `andpd`, `andnps`, `andnpd`, `orps`, `orpd`, `xorps`, `xorpd`, `pand`, `pandn`, `por`, `pxor` |
| Conversions | `cvtsi2ss`, `cvtsi2sd`, `cvttss2si`, `cvttsd2si`, `cvtss2sd`, `cvtsd2ss`, `cvtdq2ps`, `cvttps2dq` |
| Packed integers | `paddd`, `paddq`, `psubd`, `pcmpeqd`, `pcmpgtd`, `psrad`, `packssdw`, `packsswb` |
| Interleaving and shuffles | `punpcklbw`, `punpckldq`, `punpcklqdq`, `pshufd`, `pshuflw`, `pshufhw`, `shufps`, `pextrw` |

PSRAD takes its immediate byte or packed register/memory operand in `src`. The SSE2 PEXTRW form extracts from an XMM register to a 32-bit integer register and keeps the selector in `aux`.

The subset excludes x87, MMX, VEX and EVEX instructions, LOCK prefixes, string comparisons and scans, far transfers, privileged instructions and segment-relative or 32-bit memory addressing. It rejects operand-size overrides on near calls, returns and near branches with a four-byte displacement. The decoder accepts the occasional CS or address-size prefix only on padding. The XMM load form of `F3 0F 7E` accepts REX register extensions with W clear. The decoder rejects the redundant W variant because Apple LLVM interprets it as an MMX transfer.

## Verify a compiler listing

The [integer](../engine/xdecode_tests.blood) and [SIMD](../engine/xdecode_simd_tests.blood) tests exercise valid and truncated encodings, addressing modes and unsupported neighbors. A deterministic test tries all 65,536 possible first two bytes with varying tails. To compare compiled instructions with Apple LLVM, first build the sample games and run the following from the repository root.

```sh
mkdir -p build
xcrun objdump -d -M intel --print-imm-hex \
  games/skyline/prism.exe games/aster/aster.exe > build/xdecode-listing.txt
cd engine
BLOOD_NO_VERDICT_CACHE=1 ARMARC_XDECODE_AUDIT="$PWD/../build/xdecode-listing.txt" \
  ../.tools/blood test --engine native --release --show-output -k 'LLVM listing'
```

The [audit](../engine/xdecode_audit_tests.blood) accepts a UTF-8 listing up to 16 MiB and compares instruction lengths, normalized mnemonics, conditions and operands. It accepts equivalent signed and unsigned literals, handles implicit count-one shifts and ignores decorative NOP operands. Unknown instructions, unsupported instructions, empty listings and mismatches fail the test. Without the environment variable, the test uses only built-in cases.

This comparison never runs the executable. A linear disassembly can include padding or embedded data and miss code outside the listed sections. Use LLVM's `--start-address` and `--stop-address` to isolate a known code range when symbols place data in the same section. A match says nothing about runtime API support, generated ARM64 behavior or game performance.

## Check generated encodings

The [generated test](../engine/xdecode_oracle_tests.blood) uses Xcode command-line tools on macOS. It creates a temporary Windows COFF object from accepted instruction bytes and asks LLVM to disassemble it. A separator NOP after each instruction makes length errors visible. The ordinary test samples 256 pairs of bytes after each of 32 prefix combinations. For the full sweep, run this from the repository root.

```sh
cd engine
BLOOD_NO_VERDICT_CACHE=1 ARMARC_XDECODE_STRESS=1 \
  ../.tools/blood test --engine native --release --show-output -k 'generated encodings'
```

The full sweep tries all 65,536 pairs after each prefix with deterministic trailing bytes. It skips duplicate second bytes when the instruction ends before that byte. The reported count excludes separator NOPs. The check tests agreement on accepted forms. The compiler listing check above also catches required forms that the decoder rejects.
