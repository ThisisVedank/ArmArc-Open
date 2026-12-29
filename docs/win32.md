# Windows API subset

The [Win32 service layer](../engine/win32.blood) implements named Windows x64 imports in Blood. It produces events for the host. It never opens a Windows DLL or passes a guest address to a native API. Programs that require a C runtime, custom window procedures, multiple threads or unrestricted Windows services will need a different execution path.

## Contract with the host

Call `win_init` after setting the guest entry stack pointer and installing a separate readable, writable heap. Pass the entire command line including the executable name and any quoting. The initial stack pointer ends in 8 modulo 16. The heap starts on a 16-byte boundary and excludes import tables, the stack and any Direct3D reservation. The program receives both a NUL-terminated byte string and a UTF-16LE copy. The byte string uses UTF-8 for non-ASCII characters, independent of Windows code pages.

Resolve imports by exact function name and lowercase DLL name through `win_supported`. The service reads RCX, RDX, R8 and R9, followed by stack arguments beginning 40 bytes above RSP. The caller normally allocates 32 bytes of home space and aligns RSP to 16 bytes before CALL, per Microsoft's [Windows x64 calling convention](https://learn.microsoft.com/en-us/cpp/build/x64-calling-convention?view=msvc-170). These virtual services read only the return slot and declared stack arguments. They accept an 8-byte aligned RSP within the guest stack for hand-written callers, including a tail jump that reuses the initial return address. The services never write the home slots. The host pops the return address after a successful returning call.

Update `keys` with a 256-byte array indexed by Windows virtual key. Update `millis` and `elapsed_ns` from the same monotonic clock. The events returned by `win_call` determine the next host action.

| Event | Host action |
| --- | --- |
| 0 | Resume execution. The service writes a result to RAX for functions with a return value. |
| 1 | Present `pixels` at `width` by `height`. Pixels are tightly packed, top-down, opaque BGRA. |
| 2 | End execution with the low 32 bits of `exit_code`. |
| 3 | Wait for `sleep_ms` or advance a virtual clock in a test. |
| 4 | Deliver `output` as raw bytes, then clear it. |
| 7 | Supply console input with `win_console_resume`. Do not pop a second return address. |

An error stops execution with a diagnostic. The service validates each entire memory span and every affected 4 KiB guest page. Callers must keep the same image base and allocation layout throughout execution. These checks do not make the runtime a sandbox.

## Console, clocks and heap

* KERNEL32 supports GetCommandLineA/W, GetModuleHandleA/W for the current module, GetLastError, SetLastError and ExitProcess. GetStdHandle accepts STD_INPUT_HANDLE and STD_OUTPUT_HANDLE. Synchronous [WriteFile](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-writefile) writes only to stdout and requires a null OVERLAPPED. A supplied count pointer must be writable. ArmArc accepts a null count pointer for console output. A flush event can carry up to 64 MiB.
* GetTickCount and WINMM timeGetTime return the low 32 bits of elapsed milliseconds. GetTickCount64 returns all 64 bits. QueryPerformanceCounter returns elapsed nanoseconds, with [QueryPerformanceFrequency](https://learn.microsoft.com/en-us/windows/win32/api/profileapi/nf-profileapi-queryperformancefrequency) fixed at one billion ticks per second. Sleep accepts up to 10 seconds per call.
* The [process heap](../engine/win32_heap.blood) supports GetProcessHeap, HeapAlloc, HeapReAlloc, HeapFree and HeapSize. Live blocks have 16-byte alignment and metadata held outside guest memory. The service limits the heap to 4,096 concurrent blocks and never grows beyond the host-supplied range. It supports zero-fill and in-place resize requests, including preservation of the original block on allocation failure. Free and size queries require the exact address of a live allocation. A free releases a block for reuse. The pages remain mapped, as with other ordinary small-block allocators.

### Console input

[ReadFile](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-readfile) reads only standard input with a null OVERLAPPED. It stops at a line ending or the requested byte count, up to 1 MiB per call. The service converts LF, CR and CRLF to CRLF, including when the guest reads one byte at a time. Unread bytes stay queued. [ReadConsoleInputW](https://learn.microsoft.com/en-us/windows/console/readconsoleinput) writes up to 4,096 [INPUT_RECORD](https://learn.microsoft.com/en-us/windows/console/input-record-str) entries per call. A single key produces a down and an up event. Each 20-byte record carries a UTF-16 code unit, a repeat count of one, a virtual key and a scan code when available. The service understands ESC followed by `[A`, `[B`, `[C` or `[D` as arrow input. It also handles letters, digits, Return, Backspace, Tab, Space and Escape. Other text uses VK_PACKET.

When the queue runs out, event 7 asks for bytes. `console_kind` is 1 for a line and 2 for a key. Pass a UTF-8 line or a complete key sequence to `win_console_resume`, along with the guest registers, memory, permissions and an EOF flag. It can return 7 again for incomplete input. On completion it sets RAX and returns 0. At EOF, ReadFile reports zero bytes and ReadConsoleInputW reports failure with zero records. A further read stops with a diagnostic to bound loops that ignore EOF. The service holds at most 2 MiB of normalized input and never opens files or receives host descriptors.

For a reproducible clock, the host can supply a fixed `elapsed_ns` and set `millis` to the same value divided by one million before each import. The service layer reads only those fields for its clock APIs.

## Read-only game resources

The guest starts with no files. To give one trusted program access to a directory, use a dedicated folder containing only resources the program may read. Every regular file in that folder and its subdirectories, including dotfiles, becomes visible. For example, from the repository root run

```sh
ARMARC_ASSETS="$PWD/Game Data" ./bin/armarc-engine run "/path/to/Game.exe"
```

The [loader](../engine/win32_assets_load.blood) takes one snapshot before the first guest instruction. It opens the root and each child relative to a pinned directory descriptor with symlink following disabled. It checks file identity, type, link count, size and timestamps around each read. A failed load discards the snapshot. Later reads use only memory, so changes to host files require restarting the guest. Use the physical path to the root, including on systems where `/tmp` and `/var` are symbolic links.

* Choose an absolute or relative subdirectory without parent components. Files must be regular, with a single hard link. The loader rejects symlinks, special files, nested mounts and names that collide after simple Unicode case folding.
* The entire snapshot can contain 4,096 entries including directories, at most 32 MiB per file and 128 MiB in total. A guest path can have 16 components, each up to 255 UTF-8 bytes, and 1,023 UTF-8 bytes overall.
* [CreateFileA/W](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-createfilea) accepts relative names with either path separator and OPEN_EXISTING. A names use UTF-8 and W names use UTF-16. Drives, absolute and network names, device aliases, alternate streams, parent components and trailing dots or spaces fail. The lookup folds simple Unicode case without modifying normalization forms.
* Supply GENERIC_READ for data or zero for metadata only. The supported flags are NORMAL, READONLY, RANDOM_ACCESS and SEQUENTIAL_SCAN. Supply null security attributes and template. The service enforces read sharing and up to 128 live handles. Create, truncate, write, delete-on-close and overlapped operations are unavailable.
* [ReadFile](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-readfile) reads up to 32 MiB synchronously per request and preserves binary data. Each handle tracks its own position. EOF returns success with a zero byte count. GetFileSize and GetFileSizeEx query length. [SetFilePointer](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-setfilepointer) and [SetFilePointerEx](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-setfilepointerex) can seek past EOF without extending the file. CloseHandle releases the virtual file handle. Check GetLastError after a failure.

## Window and input

USER32 supports a single top-level CreateWindowExA or CreateWindowExW with the built-in STATIC class. Window strings must terminate within 1,024 bytes for A or 1,024 UTF-16 code units for W. Invalid UTF-16 strings stop window creation. GetClientRect reports the requested logical dimensions. AdjustWindowRect and AdjustWindowRectEx preserve menu-free client dimensions because the Mac hosts its own window decorations. GetDC and ReleaseDC track references to the window's drawing context. IsWindow and DestroyWindow track its lifetime.

GetKeyState and [GetAsyncKeyState](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-getasynckeystate) expose the current high bit. The asynchronous low bit records a newly observed press since the previous poll of that key. PeekMessageA/W handles PostQuitMessage and PM_REMOVE. TranslateMessage and DispatchMessageA/W validate a guest MSG. They do not dispatch custom callbacks or synthesize a Windows keyboard message queue. Use polled input for this subset.

## Graphics

GDI32 [StretchDIBits](https://learn.microsoft.com/en-us/windows/win32/api/wingdi/nf-wingdi-stretchdibits) accepts 24-bit and 32-bit BI_RGB bitmaps, DIB_RGB_COLORS and SRCCOPY. It supports 40-, 108- and 124-byte headers, DWORD row padding, [both row orientations](https://learn.microsoft.com/en-us/windows/win32/api/wingdi/ns-wingdi-bitmapinfoheader), source crops and signed destination positions. Negative extents for mirroring, palettes, compressed images and bitfields are unsupported.

The first full-frame stretch can retain the source dimensions for nearest-neighbor scaling on the GPU. Partial draws use a persistent canvas with clipping and nearest-neighbor sampling. The maximum source dimension is 8,192 pixels and the area cap is 16,777,216 pixels. A failed validation leaves the previous image intact.

[SetDIBitsToDevice](https://learn.microsoft.com/en-us/windows/win32/api/wingdi/nf-wingdi-setdibitstodevice) accepts a full image starting at scan line zero. [BitBlt](https://learn.microsoft.com/en-us/windows/win32/api/wingdi/nf-wingdi-bitblt) and StretchBlt copy a selected memory bitmap using SRCCOPY. The source rectangle must fit inside the bitmap. The destination can be a memory DC or the window DC. Only window draws produce a presentation event. Overlapping memory draws preserve the original source pixels.

### Offscreen drawing

[CreateCompatibleDC](https://learn.microsoft.com/en-us/windows/win32/api/wingdi/nf-wingdi-createcompatibledc) accepts a live DC or NULL. Select a bitmap before drawing. [CreateDIBSection](https://learn.microsoft.com/en-us/windows/win32/api/wingdi/nf-wingdi-createdibsection) returns a guest address for pixel access and supports uncompressed 24-bit and 32-bit RGB without a file mapping. CreateCompatibleBitmap uses 32-bit pixels for a window DC or the channel count of the selected bitmap for a memory DC. This subset does not implement the stock monochrome bitmap's pixels.

[SelectObject](https://learn.microsoft.com/en-us/windows/win32/api/wingdi/nf-wingdi-selectobject) returns the previous bitmap handle. A bitmap can belong to at most one memory DC at a time. Restore the original handle or call DeleteDC before calling DeleteObject on the bitmap. Each process has space for 128 live memory DCs and 256 live bitmaps. Bitmap storage counts against the guest heap. Only DeleteObject can release it.

[GetDIBits](https://learn.microsoft.com/en-us/windows/win32/api/wingdi/nf-wingdi-getdibits) accepts a deselected bitmap and a 40-byte BITMAPINFOHEADER. A null pixel buffer and zero bit depth query its dimensions and format. Supplying a pixel buffer reads the complete image at the original size, in 24-bit or 32-bit RGB with either row orientation. Memory operations finish before the API returns, so GdiFlush succeeds without deferred work.

## Optional validation

Run [`./validation/gdi/check.sh`](../validation/gdi/check.sh) from the repository root on an Apple Silicon Mac with Clang and LLVM's `lld-link`. Set `LLD_LINK` if the linker is outside PATH. The script also checks the Rust toolchain for LLVM's linker. It builds [a freestanding Windows test program](../validation/gdi/backbuffer.c), runs it on the interpreter and native translator, then verifies both native captures against expected PPM hashes. A nonzero guest status identifies the failed source line. All generated binaries stay under the temporary build directory.

The [asset check](../validation/assets/check.sh) uses the same tools. Its [standalone reader](../validation/assets/reader.c) tests binary reads, sharing rules, independent seeks, write denial and missing paths in both CPU modes. The script also checks that an omitted snapshot hides local files and rejects linked or oversized resources.
