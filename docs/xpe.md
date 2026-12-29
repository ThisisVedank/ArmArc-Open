# Windows image loading

The Blood loader reads PE data into guest memory at the preferred Windows image base. It does not request executable host memory, open DLLs, bind symbols or invoke the program. Import resolution, instruction validation and execution are separate stages.

## API

[`xinspect(data)`](../engine/xpe.blood) reads the PE headers, section table and ordinary imports without allocating the guest image. It accepts structurally valid PE32 and PE32+ headers, including other CPU architectures. `XInspection` gives the machine number, subsystem, preferred base, absolute entry address, image size in bytes, section count, lowercased DLL names, named or ordinal imports and loader blockers.

An unreadable header, address overflow, overlapping mappings or truncated section produces an error. For an unsupported image, inspection preserves the metadata it can read and reports blockers. A malformed import table can leave the symbol list incomplete. Empty blockers indicate that the image can be mapped. A guest can still require unknown APIs or unsupported instructions.

[`xload(data)`](../engine/xpe.blood) runs the same checks and refuses blocked images before allocation. Its `XModule` holds the preferred base, absolute entry address, a byte vector indexed by relative virtual address, one permission byte per 4 KiB page and the unbound imports. For a guest address `va`, first check `va >= base`. The offset is then `va - base`. Check the entire access range and all covered pages before using it.

## Mapping rules

| Property | Current behavior |
| --- | --- |
| Executables | AMD64 PE32+ user-mode Windows GUI and console images |
| Dimensions | Up to 96 sections, 128 MiB of mapped image data and 16 standard directory entries |
| Address space | Preferred base aligned to 64 KiB and at least 64 KiB. Reserve 64 MiB above the image below the host dispatch gate at `0x7fff00000000`. |
| Alignment | Power-of-two file alignment from 512 to 65,536 bytes. Section alignment must be a power of two at least 4 KiB and at least as large as file alignment. |
| Entry | The first instruction starts in file-backed executable section data. Writable executable pages are refused. |
| Page bits | Read 1, write 2, execute 4. Headers are read-only. Unmapped pages have zero permissions. Permissions apply to the whole page. |
| Section bytes | Copy up to the section's virtual size and available initialized bytes. Fill virtual tails and BSS with zeroes. Never copy raw alignment padding or overlays into the image. |

The [import parser](../engine/xpe_imports.blood) follows the [Microsoft PE format](https://learn.microsoft.com/en-us/windows/win32/debug/pe-format) for descriptor, lookup and address tables. It uses only file-backed bytes and validates the terminators, including the declared IAT extent when present. The lookup and address tables must use aligned slots and cannot overlap their descriptors. A missing lookup table is permitted when the address table itself contains the original thunks. The parser limits ordinary imports to 512 descriptors and 16,384 functions. DLL and function names must contain printable ASCII and fit within 260 and 512 bytes respectively.

Every `XImport` carries its absolute guest slot address, lowercased DLL and original symbol spelling. The address table must be readable and non-executable. Writable slots retain their permissions, so a compiler cannot assume that they always contain the initial binding. Ordinals appear as `#number` in the inspection report and prevent direct loading.

The loader does not relocate images, initialize TLS, process bound or delayed imports, start a managed runtime, implement Control Flow Guard, or emulate the full Windows loader. It does not authenticate the executable. Use trusted inputs.

## Checks

The [loader tests](../engine/xpe_tests.blood) use a synthetic three-section image. They cover truncation at every byte, section aliases, preferred address limits, missing entry data, page permissions, virtual tails, malformed thunks, multiple DLLs and inspection of unsupported architectures. Run them from the repository root.

```sh
(cd engine && ../.tools/blood test -k xpe --release)
```

The initial comparison against LLVM covered 39 fixture and holdout executables, plus the Prism Run and Aster Windows builds. The base, absolute entry address, image size and named imports matched for all 41 files. This check covers image metadata only.

To repeat the comparison for one binary, run `xcrun llvm-objdump -p games/skyline/prism.exe`. Add the reported entry RVA to ImageBase to get the absolute entry address. DLL order and symbol spelling should match after lowercasing each DLL name.
