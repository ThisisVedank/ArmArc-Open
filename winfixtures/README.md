# Windows x64 startup fixtures

Run `./winfixtures/rebuild.sh` from the project root to regenerate these PE32+ console programs with Clang and LLVM LLD. The script finds an existing `lld-link` or one bundled with an installed Rust toolchain. Set `CLANG` and `LLD_LINK` to override the tools. The only import library is generated locally from `kernel32.def`. The binaries use no C runtime.

Each row of `cases.tsv` gives the filename, the expected exit status or `fault` for a guest fault, and the exact standard output in hexadecimal. A dash means no output. ArmArc reports guest faults with status 124. Check the output even on faults.

## Programs for Windows comparison

Run only the numeric-status rows when comparing with Windows. Capture raw stdout bytes with a pipe. WriteFile sends LF directly without CRLF conversion.

| Program | Expected behavior |
| --- | --- |
| hello | Write 14 bytes from read-only data and return the count from a stack slot. |
| mutable | Modify a writable buffer to produce BLOOD followed by LF. Read the count from a separate global and return 46. |
| split | Save a handle across two calls, write 3 bytes then 4 bytes, verify both counts and return 7. |
| high_regs | Carry across 32 bits, then zero the upper half via a 32-bit register write. Return 93. |
| cross_page | Write and read a 64-bit value four bytes before a 4 KiB page boundary within a 4,100-byte data section. Return 75. |
| scene | Send the exact bytes of the [bands trace](../renderer/bands.trace) to a pipe, check the byte count, and exit with status 0. |

## ArmArc-only negative cases

These inputs deliberately violate the guest ABI, memory bounds or instruction budget. Do not run them directly on Windows.

| Program | Expected fault |
| --- | --- |
| bad_alignment | Misaligned stack pointer at ExitProcess. |
| bad_shadow | Only 16 bytes remain for a required 32-byte home area. |
| bad_address | A qword read would wrap past the top of the address space. |
| bad_cross | The last four bytes of an eight-byte load fall outside the data section. |
| bad_store | Attempted write to read-only data. |
| bad_fifth | Unsupported non-null OVERLAPPED argument. No output may be committed. |
| bad_after_write | Null read after a successful WriteFile. The earlier three output bytes remain observable. |
| budget_last | Write a single exclamation mark on instruction 1,000,000. The next instruction exceeds the limit. |
| budget_late | One extra NOP delays the write until instruction 1,000,001. Output must be empty. |
