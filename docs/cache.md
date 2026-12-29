# Native compilation cache

On Apple Silicon, use `armarc cache FILE.exe ROOT` to keep the linked executable across runs. ArmArc still validates the PE, lifts its instructions, emits assembly and checks the toolchain on every call. A hit skips assembly and linking. The command never launches the generated program.

From the project root, try the included fixtures with a private cache directory.

```sh
./scripts/build.sh
cache_dir=$(mktemp -d)
./bin/armarc cache fixtures/loop.exe "$cache_dir"    # miss
./bin/armarc cache fixtures/loop.exe "$cache_dir"    # hit, same path
./bin/armarc cache fixtures/nested.exe "$cache_dir"  # miss, different path
./bin/armarc cache fixtures/loop.exe "$cache_dir"    # hit, original path
```

Check the command's exit status before using its output. On success, the last two lines of stdout contain `hit` or `miss` and the program path. A cold build also prints a `Built` line. The path can contain spaces and is relative to the caller's working directory if ROOT is relative. A rejected input or failed build returns a nonzero exit status.

## Reuse and invalidation

ArmArc uses Blood's BLAKE3 implementation to fingerprint the complete module, generated assembly, cache and ABI versions, Blood version, Clang version, SDK build, link command, host architecture, CPU family, ARM64 and NEON support, and macOS build. It also fingerprints the values of `MACOSX_DEPLOYMENT_TARGET`, `SDKROOT`, `DEVELOPER_DIR`, `LIBRARY_PATH`, `CCC_OVERRIDE_OPTIONS` and `LD_RUNPATH_SEARCH_PATHS` when set.

Identical bytes at a new path can reuse an entry. Editing one byte at the same path changes the key. If you change an untracked toolchain setting or replace libraries in place, use a fresh root. When changing the ABI, compiler version or linker arguments, update `CACHE_VERSION` and `CACHE_LINK` in [cache.blood](../runtime/cache.blood) to match [compiler.blood](../runtime/compiler.blood).

## Recovery and trust

Use a private directory under trusted parents. Anyone with write access can replace both the executable and its metadata. The fingerprints detect accidental changes and cannot authenticate a writer.

A per-key file lock serializes builders. Each build gets a new directory named `<key>-<generation>`. ArmArc publishes a `ready` record atomically after a successful link. On lookup, it compares the saved assembly byte for byte, checks the program's owner-execute bit and digest, and verifies the whole record. The program must be a nonempty regular file no larger than 64 MiB. ArmArc skips incomplete, damaged or symlinked entries and builds a fresh generation when needed. It never prunes old entries.

Run `./scripts/cache-test.sh` after building to check cold and warm launches, changed inputs, concurrent builders and recovery. See [cache measurements](cache-results.md) for the test workload and timing method.
