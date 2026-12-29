# Combining comparisons and branches

When a CMP or TEST is followed immediately by a direct Jcc, ArmArc can use an ARM condition directly. Both instructions must be in the same basic block. The second instruction cannot have another incoming edge, and no flag produced by the pair may still be needed afterwards. The compiler checks those conditions for every pair. The same rules allow register-only SETcc and CMOVcc.

[The branch emitter](../engine/fused.blood) covers all 16 conditions at widths of 1, 2, 4 and 8 bytes. It takes zero-extended operands in x0 and x1. The 8-bit and 16-bit signed comparisons use shifted operands so that the ARM sign and overflow bits describe the narrower calculation. For unsigned CMP, ARM uses carry to indicate no borrow. TEST clears carry and overflow. Parity uses an XOR reduction of the low byte.

The generated conditional instruction skips an unconditional branch when the condition is false. The short branch only spans one instruction, even if the guest target is further away than an ARM conditional can reach. The jump destination always comes from the validated block map.

The [branch tests](../engine/fused_tests.blood) check rejection, all 128 combinations of operation, condition and width, and a compiled ARM64 program with distant targets. The [select tests](../engine/arm_math_select_tests.blood) cover partial writes including the high-byte registers. The optional [differential runner](../validation/arith/check.sh) compares actual ARM64 output with execution of x86-64 instructions through Rosetta.

```sh
cd engine
../.tools/blood test --engine native --release -k 'fused'
```
