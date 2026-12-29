# Guarded x64 switch tables

[Switch discovery](../engine/xswitch.blood) runs after [window procedure discovery](callbacks-lift.md). It adds case addresses to the graph so the original indirect jump can reach them. Guest code still performs the comparison, table read and address calculation. The dispatcher checks the resulting address against validated block entries.

## Recognized instructions

Clang targeting the Microsoft x64 ABI can emit a sequence like this one for an eight-way switch.

```asm
lea     ecx, [r14 - 0x200]
cmp     ecx, 7
ja      default_case
lea     rdx, [rip + table]
movsxd  rcx, dword ptr [rdx + 4*rcx]
add     rcx, rdx
jmp     rcx
```

The unsigned branch must follow a register comparison with an immediate. The in-range path can fall through after `ja` or `jae`, or branch to the dispatch after `jbe` or `jb`. Inclusive bounds give one more entry than the compared value. Strict bounds give exactly that many entries.

A 32-bit comparison only checks the low half of a 64-bit index. The pass requires a preceding 32-bit write to that register in the same block, or a 32-bit register copy of the checked value at the start of dispatch. The dispatch block must have one known incoming edge. The table base, scaled index, signed load, addition and jump must agree on the registers they use. A second entry into the sequence invalidates the proof.

## Validation and limits

The pass reads only the bounded table identified by the RIP-relative `lea`. Each four-byte entry holds a signed displacement relative to the start of the table. The entire table must be four-byte aligned, file-backed within one PE section and on readable, nonwritable, nonexecutable pages. It cannot overlap an import slot that the loader may patch.

Each target must lie in file-backed executable code on a nonwritable page. Duplicate targets share a block. The lifter keeps all old roots and terminal imports, then lifts all new cases together. It checks instruction boundaries, direct transfers and newly reachable code spans. After each expansion, it checks that the new paths still respect the original guards.

An unrecognized indirect jump adds no blocks. A recognized table with an invalid entry, overlapping instruction or newly ambiguous guard fails the lift. Limits are 1,024 entries per site, 64 sites, 4,096 entries across all sites and eight rounds of nested discovery. The 100,000-instruction graph limit also applies. Absolute pointer tables, runtime-generated tables and switches that need wider data flow analysis remain unresolved.

## Reproduce the checks

Run the [synthetic tests](../engine/xswitch_tests.blood) from the repository root.

```sh
cd engine
BLOOD_NO_VERDICT_CACHE=1 ../.tools/blood test --engine native --release -k xswitch
```

To inspect an existing AMD64 PE, run the following from `engine` with its absolute path. The test requires at least one recognized switch and checks that every entry resolves to a validated block. It reads the PE without executing guest code.

```sh
ARMARC_XSWITCH_PE=/absolute/path/to/program.exe BLOOD_NO_VERDICT_CACHE=1 \
  ../.tools/blood test --engine native --release --show-output \
  -k 'xswitch validates switch cases'
```
