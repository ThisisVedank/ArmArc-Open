# x86-64 inputs

Each assembly source defines one synthetic entry point for the translator. Its PE32+ file has a single code section, no imports and no runtime dependencies. Inside ArmArc, a return ends the sample and yields the low byte of EAX as a process status. The sources are the fixtures' entire implementation.

`cases.tsv` pairs each filename with an expected exit status or `reject`. Use these files only through the bounded runtime tests. The endless loop must hit the instruction limit and return status 124. The legacy unsupported.exe input now translates through the x64 path. Its null read must terminate with a guest fault.

The signed and unsigned cases compare the same two bit patterns. The carry case checks that `TEST` clears x86 CF, which affects the following unsigned jump. The forward case jumps over 130 single-byte NOPs to require a 32-bit branch displacement.

Run `./scripts/fixtures.sh` from the project root to rebuild with Clang and LLVM LLD. Set `CLANG` and `LLD_LINK` to override their locations. If no standalone `lld-link` is on PATH, the script looks for the one packaged with an installed Rust toolchain. The checked-in binaries were built with Apple Clang 17 and LLD 22.1.2. Link timestamps are zeroed for repeatable builds within a toolchain.

## Calls and stack checks

The runtime models calls and saved registers with a single 128-slot stack. Only a return address can be consumed by a nested `ret`. Only a saved register value can be consumed by `pop`. A top-level `ret` with an empty stack ends the program.

* `multiply` calls a subroutine for 9 × 8 and increments the result after returning. `nested` interleaves two calls with register saves and restores, returning 62.
* `full` fills every slot with one return address and 127 values, then checks the order of every pop. The low byte of their sum is 192. Use an instruction budget of at least 2,000 for this case.
* `overflow` recurses indefinitely. `mixed_overflow` attempts 128 register saves with one return address on the stack. Both should stop at the stack limit with status 124.
* `invalid_ret` tries to return through a register value. `invalid_pop` tries to pop a return address. `underflow` pops from an empty stack. Each must stop with status 124.

The sum fixture executes a 120,000-iteration loop. The interpreter and native benchmark check all 32 bits of its result, 2905092704. The shell sees only the low byte.

The call_sum fixture computes the same sum with a subroutine on every iteration. Its extra call and return change how frequently ARM64 code must check the instruction budget.
