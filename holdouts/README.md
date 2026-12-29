# Windows compatibility holdouts

These synthetic AMD64 console programs were written after the original decoder, interpreter and native generator benchmarks. They exercise the documented subset and stay outside the optimization benchmarks. They provide a small regression suite for cache reuse and invalidation. They do not measure compatibility with commercial games.

| File | Calculation | Expected result |
| --- | --- | ---: |
| `gcd.exe` | Euclidean subtraction on 1071 and 462 | 21 |
| `gcd_update.exe` | Same program with first operand 1070 | 2 |
| `fibonacci.exe` | 47 rounds of the Fibonacci recurrence starting at 0 and 1 | 2971215073 |
| `byte_order.exe` | Reverse the bytes of 0x11223344 with BSWAP | Inspection only |

The two GCD files differ at exactly one byte. To test invalidation, compile the first file twice, then replace the **test copy** at the same path with the second file and compile again. The old code would return 21, so a result of 2 distinguishes a correct update. Each conditional jump has its own comparison because the current decoder requires one. The first GCD draft shared flags between jumps and was rejected by the existing validator. The assembly was adjusted without changing the translator.

The tab-separated manifest records unsigned 32-bit results or `reject`. Native process exit codes carry only the low byte. Fibonacci therefore exits with 225. The byte-order case should pass header inspection but fail translation because BSWAP is outside the supported subset.

## Reproduce

Run these commands from the project root.

```sh
./holdouts/rebuild.sh --check
./holdouts/oracle.sh
```

The first command compares a fresh COFF assembly and link against the committed PE files. Run without `--check` to replace the fixture binaries. Set `CLANG` and `LLD_LINK` to override the tools. Link timestamps are fixed to zero for reproducibility within one toolchain.

The optional oracle builds each original assembly body as x86-64 Mach-O. A wrapper checks all 32 bits in EAX before returning to the shell, including 0x44332211 for BSWAP. On Apple Silicon it requires Rosetta. This independently checks the assembly semantics without ArmArc. It does not exercise the Windows loader.
