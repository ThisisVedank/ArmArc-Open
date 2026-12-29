# Reachable x64 code and flag liveness

The [lifter](../engine/xlift.blood) takes a loaded guest image, one permission byte per 4 KiB page, a base address and one or more absolute guest entry points. Callers supply known callback entry points as additional roots. The lifter does not scan the image for byte patterns that look like instructions.

[Callback discovery](../engine/xcalls.blood) runs separately after the first lift. It follows straight-line setup for the imported Win32 `RegisterClass` and `RegisterClassEx` functions, including their ANSI and Unicode forms. A candidate address must flow into the window procedure field and point into executable, nonwritable guest memory. The pass examines up to 48 preceding instructions within a basic block, accepts up to 64 distinct addresses and allows four rounds of new roots. It calls `xlift_bound` again with the expanded roots so the same overlap and permission checks apply.

## What the graph contains

* `ops` contains each reachable instruction once in ascending address order.
* `pcmap` maps every decoded absolute PC to its index in `ops`.
* `blocks` includes each root, direct target, conditional fallthrough and ordinary call continuation. It also includes the address after a host-serviced `CPUID` or `RDRAND`.
* `flags[i]` gives the x86 flag bits that the native emitter must preserve or produce after instruction `i`. It is a mask of future demand. An instruction may still need to read a flag when this mask is zero.

The lifter follows direct calls and jumps and explores both sides of conditional branches, including `LOOP`. Returns, indirect jumps and `INT3` traps end the current path. An indirect call contributes a continuation. Dynamic destinations require separate runtime dispatch.

The basic `xlift` entry assumes all calls can return. `xlift_bound` also accepts a set of absolute IAT slot addresses for imports that the host knows cannot return. It omits a continuation for a RIP-relative call through such a slot or a direct call to a single `JMP [RIP+disp]` import thunk. The thunk stays in the graph. The entire eight-byte slot must be mapped, readable and nonwritable. The caller supplies the binding guarantee.

A fetch contains at most 15 consecutive bytes from executable, nonwritable pages. A valid instruction may cross a page boundary. Trying to fetch beyond the end of a mapping, entering a non-executable page or starting in the middle of an already reachable instruction rejects the graph. The limit is 100,000 distinct instructions. Unsupported encodings report the address and up to 15 available bytes.

## Flag analysis

The [backward pass](../engine/xlift_flags.blood) tracks carry, parity, zero, sign and overflow using their RFLAGS positions. It starts with flags each instruction reads, then propagates new demands to all predecessors until no values change. Each edge carries at most five new bits, even for cycles. Direct jumps use linked lists of predecessors. Sequential edges need only a fallthrough marker.

For each instruction, the mask after it is the union of masks needed before its successors. The mask before it includes all flags it reads plus any required outputs it does not replace. Calls, returns, traps and unknown transfers conservatively keep all five flags. Unknown integer operations conservatively read all five. Scalar XMM comparisons and `RDRAND` replace all five. Other supported XMM operations, string operations, `LOOP` and `CPUID` leave them unchanged.

For example, in `CMP → INC → ADC → XOR → RET`, ADC still reads the carry from CMP through INC even though XOR discards all of ADC's output flags. A shift by CL can have a count of zero and leave every flag intact. An immediate count of one lets the emitter omit earlier writes to flags the shift replaces. The [tests](../engine/xlift_tests.blood) cover all 16 conditions, backedges, mixed branch demands, partial writes and permission boundaries.

An [independent test](../engine/xlift_oracle_tests.blood) generates 64 cyclic x64 programs and computes their flag demands by repeatedly scanning every instruction. It compares the resulting mask at every PC with the worklist implementation.

## Reproduce the native comparison

On an Apple Silicon Mac, run [`./validation/ir/check.sh`](../validation/ir/check.sh) from the repository root. An optional decimal seed from 1 through 2147483646 selects a different corpus. The default is 53.

The [driver](../validation/ir/oracle.blood) starts with 256 randomized x64 programs. Each runs from 128 initial states under both a 256-instruction budget and a shorter budget. These loops cover direct calls, integer operations, scalar floating-point comparisons, branches and unaligned memory operands. The [validation guide](../validation/ir/README.md) lists additional directed tests and explains how to replay a single case.

The eager and optimized ARM64 emitters must match the interpreter on the exit status, PC, remaining budget, fault details, integer and XMM registers and guest memory. At a fault, budget stop or host handoff, the [independent backward scan](../validation/ir/ir_live.blood) determines which arithmetic flags a continuation can observe. Those flags and the direction flag must match. A terminal return requires exact agreement on every flag.

If a compiled region exceeds the remaining budget, the optimized emitter can return `XDEFER`. The driver replays the executed prefix in the interpreter and checks the state at the handoff before allowing the interpreter to continue. It also checks the state at `CPUID` and `RDRAND` and supplies identical random samples to all three executions.

The driver works in a new directory under `build/` and uses the production native cache code. It needs no downloaded guest executables. Agreement checks the two emitters against ArmArc's interpreter. A decoder error shared by all three paths can still pass.
