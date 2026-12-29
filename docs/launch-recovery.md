# Launch checks and recovery

Selecting a game checks both engines. Native ARM64 normally takes priority when the game passes inspection. A previous native failure can change that choice. The library still lets you select either engine that passed its check.

## When a file changes

After confirmation, Play checks the entire executable and the selected ArmArc engine or Wine helper against their SHA-256 digests from inspection. A change cancels that launch and repeats both checks. Review the new result and press Play again. The check detects replacements that preserve size and modification time. Large executables take longer because the launcher reads their full contents in bounded chunks.

The launcher gives the expected game digest to both helpers through `ARMARC_EXPECTED_SHA256`. The native engine checks the bytes it will translate. The launcher also supplies the digest when exporting a Mac app.

Before a Wine launch the library asks the helper for current loader and prefix status. If Wine disappeared, the library disables Play for Wine. After reinstalling it, check compatibility again. The helper verifies the game digest before launching Wine. Wine then opens the original path so relative DLL and asset paths work. A concurrent replacement between that check and Wine opening the path remains possible. Only run trusted programs.

## After native play stops

When a game reaches a known unsupported native service, the engine can report a compatibility failure. The library checks both routes again. If the same game and native engine are still installed and Wine is available, the library offers **Start with Wine**. Cancel is the default. A confirmed retry starts a separate process with its own Wine prefix. Unsaved progress cannot transfer.

The library remembers the most recent native compatibility failure per library entry in the optional `failures` list in `library.json`. The entry key and digests of both the executable and native engine must match. Rechecking or restarting ArmArc preserves the choice. If Wine is unavailable, select Native ARM64 explicitly to retry. A successful native exit clears a matching record. Removing an import removes its record.

## Engine signal

Each native Play generates 16 random bytes. The launcher supplies their lowercase hexadecimal form in `ARMARC_LAUNCH_TOKEN`. For an unsupported service the engine ends its diagnostics with a separate line containing `ARMARC_COMPAT_V1=` followed by that value. The launcher requires both the exact final line and exit status 124. It removes the line from the displayed report. Ordinary program exits, signals, timeouts and missing or mismatched markers cannot request a Wine retry. The token correlates a launch with a diagnostic. It provides no isolation from malicious code.

See the [launcher regression suite](../validation/launch/README.md) for the executable replacement, engine change, unsupported service, matching guest exit code and missing loader checks.
