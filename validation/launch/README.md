# Launcher recovery regression

Run `./validation/launch/check.sh` from the project root on an Apple Silicon Mac with a graphical login. The script uses the project's Blood toolchain, Clang, and LLVM lld-link. Set `LLD_LINK` if the linker is outside PATH and the Rust toolchain. To exercise existing binaries, pass the engine and compatibility helper as the two arguments.

The script builds three small x64 programs with matching imports. A null module query succeeds. A named module query reaches a native compatibility failure. The third program deliberately exits with status 124, the same code as the failure. The command tests also check the instruction budget, launch tokens, matching digests and rejected file changes.

A separate build of the library drives its Play and Recheck actions in a hidden window. The test entry point uses only the generated programs. Two cases enable the retry dialog path in this temporary build and simulate choosing Cancel or Start with Wine. Both check the button order and warning about lost progress. Launch logs verify that canceling leaves Wine untouched and accepting starts it exactly once. Fresh launcher processes check that the saved failure survives a restart and that replacing the game or the engine invalidates it.

The compatibility helper calls a test executable in place of Wine so the checks can simulate loader removal. This suite verifies routing and process behavior. Use `./compat/smoke.sh` separately for Wine execution. The interactive confirmation dialog still needs a manual check.

Each invocation prints its own directory under `build/`. It contains the guest files, isolated catalogue, native cache, loader, temporary library package and process logs.
