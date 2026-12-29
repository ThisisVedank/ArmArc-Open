# Guest virtual memory and CRT buffers

[The memory service](../engine/virtual.blood) handles six Win64 imports. It uses the existing guest byte array and guest page permissions. No call maps memory into the Mac process, changes host page protections or accesses another process.

## Allocations

When a program imports `kernel32.dll!VirtualAlloc`, [guest setup](../engine/process.blood) sets aside a guarded 64 MiB region. The bytes are already part of the guest image, so enabling this service can add 64 MiB to a session even if the program only reserves a few pages. Pages start inaccessible.

- `MEM_RESERVE` claims an address range. An unspecified address uses the first available 64 KiB boundary. A supplied reservation address rounds down to that granularity. The end rounds up to the next 4 KiB page boundary.
- `MEM_COMMIT` activates the intersecting pages inside one reservation. A null address also reserves the space. `MEM_RESERVE | MEM_COMMIT` works in one call. Newly committed pages read as zero. Recommitting a live page preserves its data.
- `PAGE_READONLY` and `PAGE_READWRITE` select guest access. A reservation without a commit also accepts `PAGE_NOACCESS`. Executable pages, guard flags, large pages and other allocation modes are unsupported.
- `kernel32.dll!VirtualFree` with `MEM_DECOMMIT` removes access to pages within a reservation. A zero byte count at the base decommits the entire reservation. `MEM_RELEASE` requires that base and a zero byte count, and makes the address range available again.

The model follows the page and reservation rules in Microsoft's [VirtualAlloc](https://learn.microsoft.com/en-us/windows/win32/api/memoryapi/nf-memoryapi-virtualalloc) and [VirtualFree](https://learn.microsoft.com/en-us/windows/win32/api/memoryapi/nf-memoryapi-virtualfree) documentation. ArmArc returns a null guest pointer when no automatic placement fits. Invalid explicit ranges, incompatible flags and release errors stop execution with a diagnostic. This subset does not set `GetLastError`, expose `VirtualProtect` or implement executable allocations.

## CRT operations

The following `msvcrt.dll` calls work on any suitable guest buffer, even without a virtual allocation region. Each operation accepts at most 64 MiB. ArmArc checks the entire source and destination with [win_span](../engine/win32_memory.blood) before writing. Guest code pages cannot be destinations.

| Function | Behavior |
| --- | --- |
| `memset` | Fill with the low byte of the second argument. Return the destination pointer. |
| `memcpy` | Copy between disjoint spans. Reject overlap. Return the destination pointer. |
| `memmove` | Copy in the direction that preserves overlapping input. Return the destination pointer. |
| `memcmp` | Compare unsigned bytes. Return a negative, zero or positive 32-bit integer in EAX. |

Zero-length calls touch no memory. Copies use bounded 64-bit loads and stores plus a byte tail. They allocate no temporary buffer proportional to the transfer size. The service reads RCX, RDX, R8 and R9 as appropriate and writes RAX.

## Reproduce the checks

```sh
cd engine
BLOOD_NO_VERDICT_CACHE=1 ../.tools/blood test --engine native --guard -k 'virtual memory'
ARMARC_VIRTUAL_BENCH=1 BLOOD_NO_VERDICT_CACHE=1 ../.tools/blood test --engine native --release --show-output -k 'virtual memory'
```

[The tests](../engine/virtual_tests.blood) cover page boundaries, reallocation, exhaustion, guard pages, invalid descriptors, read-only data, unsafe flags, unsupported imports and 1,625 move cases with overlapping, identical and disjoint ranges. The optional timing run performs 15 transfers of 32 MiB per function in one process. Times include argument setup and page checks. Allocation and guest instruction execution are outside the measurement. The two copy tests use disjoint ranges and the comparison reads equal buffers.

| Operation | Median time (ms) |
| --- | ---: |
| `memset` | 0.423 |
| `memcpy` | 1.634 |
| `memmove` | 1.638 |
| `memcmp` | 0.916 |

Measured on an Apple M4 Pro running macOS 26.5.1 with Blood 0.0.25 in release mode. Other development work was active. Game performance depends on how much time the program spends in these calls.
