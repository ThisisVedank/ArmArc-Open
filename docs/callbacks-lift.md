# Discovering Win64 window procedures

A window procedure can be reachable only through a pointer passed to USER32. The ordinary [control-flow lifter](xlift.md) follows direct calls and branches, so it may miss this function. [`xcallback_graph`](../engine/xcalls.blood) adds window procedures to an existing validated graph before code generation.

## Recognized registrations

The pass runs only for modules importing `RegisterClassA`, `RegisterClassW`, `RegisterClassExA` or `RegisterClassExW` from `user32.dll`. It examines calls and tail jumps already present in the graph. A registration must use a known import slot directly, through a single direct jump thunk, or through a register loaded from that slot.

The first Win64 argument, RCX, points to the class structure. Both class layouts have an eight-byte `lpfnWndProc` field at offset 8. The pass traces the address of that field backward through up to 48 instructions in one basic block. A typical compiler sequence looks like this.

```asm
lea rax, [rip + wndproc]
mov qword ptr [rsp + 0xa8], rax
lea rcx, [rsp + 0xa0]
call qword ptr [rip + __imp_RegisterClassW]
```

The last complete store to the field must supply a RIP-relative code address or a literal pointer. Register copies are allowed. A 32-bit register constant is accepted when the write zero-extends it and a subsequent full-width store supplies all eight bytes. An unrelated code address, an arbitrary integer constant or a partial write cannot establish a callback.

A class object in immutable image data can also supply the pointer. When the argument resolves to an absolute address, the pass reads just the aligned eight-byte field. The common 72-byte portion of the class must lie entirely on read-only, non-executable pages. A writable global needs an explicit field store in the instruction sequence. The pass never searches tables or the entire image for pointer values.

## Validation and limits

Every newly identified address must lie inside the image on a nonwritable executable page. The pass runs `xlift_bound` with the previous block entries, new roots and original terminal import slots. A joint lift checks all instruction boundaries, reachable direct transfers and page permissions, including overlaps with earlier code. It rebuilds instruction indices, block entries and flag liveness together. Unsupported callback instructions or an invalid identified root fail the lift.

Duplicate pointers add no extra roots. A module can supply up to 64 distinct window procedure addresses and four rounds of nested registration. The ordinary graph limit still applies. The pass stops tracing through calls, merged control flow, uncertain memory aliases and unmodeled register changes. Runtime-generated pointers and unresolved indirect jumps may therefore remain outside the graph.

Discovery never invokes guest code. At dispatch, the runtime must check the actual guest address against the validated graph's block entries. A successful lift alone does not establish that the program's imports, message dispatch or drawing operations work.

## Tests

The [synthetic tests](../engine/xcalls_tests.blood) cover stack and global class layouts, direct and register imports, thunks, literal pointers, stale values, aliasing, overlapping instructions, terminal imports and resource limits. Run these from the repository root.

```sh
cd engine
BLOOD_NO_VERDICT_CACHE=1 ../.tools/blood test --engine native --release -k xcalls
```

For a local AMD64 PE, set `ARMARC_XCALL_PE` to the absolute file path and `ARMARC_XCALL_RVA` to the decimal offset of the procedure from the preferred image base. Run the following from `engine` after setting both variables. The test checks that the address becomes a new validated block and prints the instruction counts before and after discovery. It reads the file without executing it or binding host libraries.

```sh
export ARMARC_XCALL_PE ARMARC_XCALL_RVA
BLOOD_NO_VERDICT_CACHE=1 ../.tools/blood test --engine native --release \
  --show-output -k 'xcalls validates a specified callback'
```
