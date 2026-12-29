# Interactive Windows console

Use `./bin/armarc-engine play /path/to/trusted.exe` for a supported x64 program that reads standard input. The first console read or write opens a resizable AppKit window. Click the window if macOS leaves it in the background. A guest that writes only to stdout keeps the regular output stream.

The renderer uses the pinned Blood `vt` package to parse individual writes. A UTF-8 scalar or an ANSI color sequence can span several Windows calls. The fixed 90-column, 32-row grid scales with the window. It handles cursor movement and visibility, color resets, 16-color and 256-color palettes, RGB foregrounds and backgrounds, bold text, underline, strikeout, wide characters and combining marks. AppKit supplies monospaced fonts and fallback glyphs. A screenshot of a console can differ from Windows because fonts and palettes differ.

## Input

- For `ReadFile`, type a line and press Return. Backspace edits the line. The window echoes the text and sends UTF-8 with a line ending to the [Win32 service](win32.md). The interactive editor accepts up to 4,096 UTF-8 bytes per line.
- For `ReadConsoleInputW`, the window sends individual keys without echo. Arrow keys pass through as ANSI sequences. The Win32 service creates Windows key-down and key-up records.
- Escape, Control-C, Command-W, Command-Q and the close button end the session. After a normal exit the last screen stays visible until Return or close.
- To replay without a window, pipe input to `armarc-engine run` or `armarc-engine interpret`. Both return the original stdout bytes, including escape sequences.

Only events for the console's own key window enter the queue. It holds up to 512 key events. The renderer disables scrollback and image storage. It discards protocol events such as clipboard requests and title changes. It has no shell or file-opening action. This interface does not isolate untrusted executables.

## Verification

From the repository root, run the following command on a Mac with a graphical user session.

```sh
(cd engine && BLOOD_NO_VERDICT_CACHE=1 ../.tools/blood test --engine native --release -k 'console ')
```

The tests use a hidden AppKit window. They check UTF-8 and ANSI data split across writes, bitmap pixels for colored backgrounds, glyphs and a cursor, line editing across a wrap, and the CRLF bytes and arrow records delivered to guest memory. They send no keyboard events to other applications.
