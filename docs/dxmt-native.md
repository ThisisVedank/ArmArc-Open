# Native DXMT validation on Apple Silicon

Set `ARMARC_DXMT` for a single invocation of `armarc-engine` to try the native Direct3D 11 backend. Its value must be the absolute path of a trusted ARM64 `d3d11.dylib`. Leave it unset to use ArmArc's built-in Metal renderer. A missing library on the requested DXMT path stops the guest.

ArmArc runs the Windows executable and handles its Windows imports. The Blood adapter passes checked draw batches, shader bytecode, vertices, texture data and sampler state to the native DXMT device. It copies the pixels back to ArmArc for staging reads and presentation. ArmArc still owns the window. This path exercises the [existing D3D11 subset](d11gpu.md). It does not supply arbitrary Windows DLLs or a full Direct3D driver.

## Build the libraries

Run from the repository root on an Apple Silicon Mac with Xcode command line tools, the Xcode Metal toolchain, `uv`, `zstd` and a Metal GPU.

```sh
./scripts/engine.sh
dxmt=$(./validation/dxmt/setup.sh) &&
    ARMARC_DXMT="$dxmt" ./validation/dxmt/check.sh ./bin/armarc-engine
```

[Setup](../validation/dxmt/setup.sh) builds DXMT separately. The engine has no link-time dependency on it. The script writes progress to stderr and prints the absolute library path to stdout. Keep `d3d11.dylib`, `dxgi.dylib` and `winemetal.dylib` together in the generated `lib` directory. The script uses relative loader paths and verifies the local signatures and architecture. It leaves a fresh build directory under `build/dxmt` with logs, dependencies and SHA-256 values. Reuse the resulting path on later runs.

The script pins [DXMT](https://github.com/3Shain/dxmt/tree/f9bff574266e135291e00099de2268738b1f72ce), its [DirectX headers](https://github.com/misyltoad/mingw-directx-headers/tree/9df86f2341616ef1888ae59919feaa6d4fad693d), the conda-forge LLVM 15.0.7 archive for macOS ARM64, Meson 1.13.1 and Ninja 1.13.2. It verifies the source and LLVM archive digests before unpacking. All three libraries compile from source. The archives, build tools and generated binaries stay outside version control.

### On a Mac without the Metal compiler

Use `--ci-shaders` with the two ZIP files from the [matching upstream CI run](https://github.com/3Shain/dxmt/actions/runs/49259587116). On the original lab machine the retained archives already exist.

```sh
dxmt=$(./validation/dxmt/setup.sh --ci-shaders build/dec28-lab/native-dxmt) &&
    ARMARC_DXMT="$dxmt" ./validation/dxmt/check.sh
```

To obtain those archives elsewhere, use an authenticated GitHub CLI while the artifacts are available.

```sh
mkdir -p build/dxmt
archives=$(mktemp -d "$PWD/build/dxmt/ci.XXXXXXXX")
gh api repos/3Shain/dxmt/actions/artifacts/16738250395/zip >"$archives/macos.zip" &&
    gh api repos/3Shain/dxmt/actions/artifacts/16738525341/zip >"$archives/mac-cross.zip" &&
    dxmt=$(./validation/dxmt/setup.sh --ci-shaders "$archives") &&
    ARMARC_DXMT="$dxmt" ./validation/dxmt/check.sh
```

This option checks both ZIP digests, extracts three AIR resources and one Metal library, and checks all four digests. It substitutes those files into the generated Ninja build before DXMT's header generation. The CI executables never run. These byte offsets belong to that specific artifact pair. If the downloads expire, use the Xcode Metal toolchain.

## What the check verifies

[The check](../validation/dxmt/check.sh) saves a new directory under `build/dxmt` with per-process output, dyld images, hashes and diagnostics. Use a local developer build for which macOS permits `DYLD_PRINT_LIBRARIES`. A missing trace fails the check.

* With DXMT disabled, the built-in renderer must still reproduce the full Moonmoth reference without loading DXMT. An explicitly requested missing library must yield a load error and no pixels.
* With DXMT enabled, the interpreter and native ARM64 runner must load all three specified libraries and Metal without Wine. The trace must show feature level 11_0, successful per-render releases and one final device release. A staging copy and a Present produce two renders for the one-frame tests.
* [Moonmoth](../validation/d11sprite/README.md) must match 48 Windows samples, all 393,216 RGBA bytes of the Windows WARP image and the RGB capture. The host requests a hardware device. WARP supplies the reference pixels.
* [Dawn Crossing](../validation/d11/README.md) must match 30 Windows samples and all 180 vertex tags in a separate headless demo on both CPU paths. Its four guest Draw calls produce three batches per render. Every demo must finish all 180 renders with one device.
* The 91st demo image must match the complete image rendered in isolation for the same simulation step. Set `ARMARC_DXMT_WINDOW_TEST=1` to also run all 180 frames in a Mac window. The script enables `ARMARC_STATS=1` to collect a diagnostic for each render. Normal play omits those per-frame messages.

## Observations on the M4 Pro

The source build with the four pinned CI shader resources passed these checks on macOS 26.5.1. The Xcode Metal compiler was unavailable on that Mac. The native DXMT build warned about unavailable D3DKMT adapter and Windows thread services.

We also compared the 512 by 288 RGB captures from the native DXMT adapter with ArmArc's built-in renderer. On Dawn Crossing frames 1, 91 and 180, respectively, 102, 122 and 122 of the 147,456 pixels differed. Every difference was one level in a single channel. Windows supplied 30 samples for this scene, so we cannot tell which renderer is closer elsewhere.

The demo tags check vertex input over time. They do not measure displayed FPS. The release checks cover the reported COM reference counts. Long-session memory use and direct DXMT swap-chain presentation remain untested.
