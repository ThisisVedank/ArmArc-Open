# ArmArc v0.2

ArmArc runs a limited subset of Windows x64 programs on Apple Silicon. A Blood interpreter and an ARM64 emitter consume the same validated instructions. The tests compare observable results from both paths with known answers. The compiler has no game profiles.

## Windows execution

### Loader and execution limits

Inspection accepts regular files up to 256 MiB. It reads AMD64 PE32+ headers, ordinary imports and up to 16 MiB of the entry section starting at the entry point. Ambiguous mappings, truncated headers and overlapping reachable instructions fail validation. The inspector can still report DLLs when translation fails.

Translation accepts at most 16 sections and 1 MiB of readable, non-executable data. Sections use their preferred virtual addresses. Zero-filled tails are visible, file alignment padding is excluded and read-only sections reject stores. A single access can straddle a 4 KiB boundary within one mapping. It cannot span two mappings, wrap around the address space or reach the host by treating a guest integer as a pointer. The loader rejects TLS initialization, bound imports and delayed imports. It supplies no relocation service, Windows process environment or C runtime.

Both paths start at the PE entry with a budget of one million guest instructions. A conditional branch must immediately follow a CMP or TEST on every path. The program cannot jump directly into the branch. Status 124 indicates a runtime fault or exhaustion and can also occur as a normal return. The interpreter's eval command distinguishes the two by printing the full unsigned return value only on normal completion.

### Selection and observable effects

The import-free integer backend accepts up to 16,384 reachable operations on seven 32-bit registers. It handles direct calls, returns and 128 tagged slots shared between guest values and compiler-owned return continuations. The reference emitter charges per instruction. The optimized emitter can charge a block early because the only observable effect is the final status. Blocks split at 4,095 instructions and keep each comparison with its branch.

Imported programs and inputs outside that first subset go to the x64 memory backend. It supports up to 1,024 reachable operations, 16 general registers, four- and eight-byte loads and stores, LEA, selected integer operations, JE, JNE and JMP. It resolves RIP-relative calls through a validated, read-only import table. It does not support general indirect calls. The stack is a separate 64 KiB mapping. Entry RSP reserves 40 bytes at the top and must be restored on return.

Every instruction on this path consumes budget just before it executes. The two emit modes are identical here. A write at instruction 1,000,000 must succeed. A write one instruction later must have no effect. The [budget fixtures](../winfixtures/budget.inc) check this distinction. Earlier output also survives a subsequent guest fault.

### Windows services

Calls require a 16-byte aligned stack and at least 32 bytes of caller-reserved home space. Only three named KERNEL32 imports are implemented.

* GetStdHandle accepts STD_OUTPUT_HANDLE and returns a synthetic handle.
* WriteFile accepts that handle, a bounded nonempty buffer, a writable DWORD for the byte count and a null fifth argument on the stack. The total output limit is 64 KiB. The native program writes to stdout. The interpreter collects output and the run command forwards it at completion.
* ExitProcess ends execution with the low 32 bits of RCX. macOS exposes the low eight bits to the parent process.

The [Windows workflow](../.github/workflows/windows.yml) executes six explicitly selected programs on a Windows runner. It compares status and unmodified stdout bytes with the [same manifest](../winfixtures/cases.tsv) used on macOS. Nine other programs check ArmArc-specific fault behavior only.

## Graphics

The [renderer](../renderer/README.md) maps a text trace with ClearRenderTargetView, UpdateSubresource and Draw to one offscreen Metal pass. An independent CPU implementation checks every color channel of every pixel. The renderer measures encoding, commit, wait and GPU timestamps separately. The [scene test](../scripts/scene.sh) feeds it bytes emitted by the compiled Windows fixture. This interface is a file. A real game's Direct3D calls and shader bytecode cannot enter it yet.

The [MetalFX probe](../metalfx/README.md) queries spatial and temporal scaling and frame interpolation. The trace carries color only. Depth, motion, timing and camera state would be needed for temporal effects. The app does not enable these effects or measure display pacing.

## Compatibility and caching

The [cache](cache.md) reuses linked artifacts by module and assembly content, ABI, toolchain, flags and host details. It validates the program and source before reuse. See [launch measurements](cache-results.md) for cold, warm and modified inputs. The [holdouts](../holdouts/README.md) exercise three accepted programs and one inspection-only BSWAP program.

The interpreter is independently selectable for accepted programs. It uses the same decoded subset as native compilation, so falling back to it on an unknown instruction cannot increase coverage. A runtime decoder for newly discovered targets would need explicit validation and a state transfer contract. Unsupported code stays inspection-only. The current project has no dynamic code generation, general Windows environment, sandbox, driver support or anti-cheat integration. Use trusted inputs and private cache roots.
