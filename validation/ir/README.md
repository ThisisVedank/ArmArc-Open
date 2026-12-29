# Native execution checks

Run [check.sh](check.sh) from the repository root on Apple Silicon with the Xcode command line tools installed. It builds an isolated copy of the engine under `build/`, runs the lifter tests, then assembles and executes synthetic x64 programs through both ARM64 emitters. No Windows binaries or Rosetta are required.

```sh
./validation/ir/check.sh
./validation/ir/check.sh 1
./validation/ir/check.sh 53 405 24 512
```

Arguments are the seed, program index, trial index and instruction budget. Omit any trailing arguments to run all choices for them. Seeds run from 1 through 2147483646 and default to 53. Indices start at zero. The last command replays a loop that writes to a read-only page. A mismatch prints the first differing value, a preview of the x64 bytes and the exact replay command.

## What runs

The default corpus contains 469 programs and 179,680 cases. Each case has one initial machine state and budget. The [driver](oracle.blood) compares two native runs, eager and optimized, against the Blood interpreter. The exit, fault and budget counters count cases. Deferrals and services count individual native handoffs, so a case can contribute several.

* The first 256 programs each run with 128 states, a 256-instruction budget and a second shorter budget. Each full run must return to the sentinel. These programs mix loops, branches, calls, scalar floating-point comparisons and integer instructions.
* [Directed programs](ir_cases.blood) exercise all 16 conditions, indirect calls, stack frames, partial register writes and transfers between XMM and integer registers. Division cases include zero divisors, quotient overflow and divisors that alias an output. Shifts use immediate counts and CL, including counts that mask to zero.
* [Memory and stack fixtures](ir_state.blood) place reads and writes at page boundaries, across adjacent writable pages, in read-only data, at guard pages and outside the guest image. String cases run in both directions with overlapping ranges, zero counts, partial budgets and faults partway through a copy or fill.
* [Loop fixtures](ir_loops.blood) cover indexed copy and fill loops with lengths near vector boundaries, overlapping buffers and invalid addresses. Other loops change 13 general-purpose registers across backedges, memory checks and XMM transfers. They end with `XCHG` instructions that overwrite their own base or index register. The fixtures use all 16 base registers and all four index scales.
* Long straight-line programs put operations on either side of the 128-instruction region boundary.

## What must match

Both native runs must agree with the interpreter on status, PC, remaining budget, fault PC and address, every integer and XMM register, and all guest memory bytes. At a fault, budget stop or host handoff, only arithmetic flags that no continuation can read may differ. The [independent backward scan](ir_live.blood) computes which flags can still be read without consulting the optimizer's masks. The direction flag always has to match. At a terminal transfer all flags must match.

The optimized emitter can return `XDEFER` when a region costs more than the remaining budget. Before falling back to the interpreter, the driver replays the prefix from its initial state and compares the handoff itself. It applies the same check to `CPUID` and `RDRAND`, accounting for the instruction already charged. Each run uses the same random sample.

For selected guard-page accesses, stack pushes, divide-by-zero cases and interrupted string operations, [the fault checks](ir_faults.blood) also calculate the expected result directly from the fixture layout. They verify the stop just before the fault as well as the failed attempt.

The decoder and lifted graph are shared. An encoding mistake common to all three executions can pass. These checks measure agreement with the interpreter, including its treatment of undefined x86 results. For a separate comparison against x64 arithmetic, see [the arithmetic checks](../arith/).
