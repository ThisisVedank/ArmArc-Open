# Moonmoth

[Moonmoth](sprite.exe) is a self-contained Windows x64 Direct3D 11 test. It draws one frame into a hidden 384 × 256 window, reads the back buffer into a staging texture and exits. It requires feature level 11_0. The executable includes the artwork, geometry and compiled shaders.

## What it draws

[The original pixel art](atlas.h) fills a 32 × 32 RGBA8 UNORM texture. Each immutable source row contains 128 bytes of pixels and 16 bytes of magenta padding. Direct3D must honor the [source row pitch](https://learn.microsoft.com/en-us/windows/win32/api/d3d11/ns-d3d11-d3d11_subresource_data). A [default shader resource view](https://learn.microsoft.com/en-us/windows/win32/api/d3d11/nf-d3d11-id3d11device-createshaderresourceview) exposes the full texture at t0.

Both draws use one vertex buffer with 40-byte records. Each record contains four position floats, four color floats and two UV floats. [The pixel shader](sprite.hlsl) multiplies every sampled channel by the interpolated vertex color, including alpha. Blending is disabled.

* The first draw uses point sampling with clamp at s0. It draws the large moth, the two upper cards and a warm-to-cool gradient. UVs beyond the tile repeat the edge texels.
* The second draw changes [the sampler](https://learn.microsoft.com/en-us/windows/win32/api/d3d11/nf-d3d11-id3d11devicecontext-pssetsamplers) to point sampling with wrap. It draws the two lower cards, the reverse gradient and the repeating bottom strip. The right card spans U values below zero and V values above one.

The two gradients sample the same texel at coordinates one tile apart on each axis. Their opposite vertex tints test color interpolation separately from texture addressing.

## Run on Windows

Use Command Prompt for binary redirection. Run these commands from the repository root.

```bat
certutil -hashfile validation\d11sprite\sprite.exe SHA256
validation\d11sprite\sprite.exe --verify > moonmoth.txt
echo %ERRORLEVEL%
validation\d11sprite\sprite.exe --verify --warp > moonmoth-warp.txt
echo %ERRORLEVEL%
fc /b moonmoth.txt validation\d11sprite\windows.txt
fc /b moonmoth.txt moonmoth-warp.txt
validation\d11sprite\sprite.exe --rgba > moonmoth.rgba
echo %ERRORLEVEL%
certutil -hashfile moonmoth.rgba SHA256
validation\d11sprite\sprite.exe --rgba --warp > moonmoth-warp.rgba
echo %ERRORLEVEL%
certutil -hashfile moonmoth-warp.rgba SHA256
```

The executable has SHA-256 `b710f56282d63e4cedba49184a54a8d1a746a57c48d9af60aa9e1ea2bab85928`. The default tries a hardware device first and falls back to WARP on failure. Add `--warp` to request the Windows software rasterizer explicitly.

With no arguments or with `--verify`, [the program](sprite.c) writes 48 samples as six rows of eight lowercase hexadecimal words. Each word shows the little-endian pixel in `aabbggrr` order. The output has 432 bytes including one LF per row. `--rgba` writes all 98,304 pixels in top-down RGBA order. It honors the mapped row pitch and strips padding, giving exactly 393,216 bytes.

Exit code 0 means the calls and output completed. Codes 10 through 14 indicate window, device or target setup failure. Codes 15 through 18 identify texture, view or sampler creation. Codes 19 through 22 identify vertex buffer, shader or layout creation. Codes 23 through 27 cover mapping, pitch, stdout, presentation and window destruction.

## Windows reference

The Windows laptop produced identical 48-sample reports with both driver requests. Their SHA-256 is `6cb1315ee351783428d4283293276c7d9edf8c24e9ee29876cd5043e09095808`. The full frames differed.

| Device request | SHA-256 of the 393,216-byte RGBA frame |
| --- | --- |
| Windows default | `03551f5c1e0a858a58c6985e0b390e554ea78275986c7ff74a73194bb374d692` |
| Windows WARP | `82a0588ead5ad05e6120f0b71642f942924596a9f4dd1b06454a9b9d5fddbed7` |

The default request does not identify which driver succeeded. [The Windows difference report](windows-default-delta.csv) records 352 changed pixels out of 98,304. It lists the two colors in byte order as `RRGGBBAA`. All changes occur in 22 vertical runs on the two gradients, with inclusive rows 184 through 199. At each pixel one channel was one unit lower on the default device. The changes affected 256 red, 64 green and 32 blue values. Alpha matched throughout.

[The Blood reference check](reference/main.blood) requires a byte-exact WARP frame before it reads the difference report. It verifies the original RGBA value at each recorded pixel and applies the changes in memory. The result must match the full Windows default SHA-256. This comparison runs separately from rendering and leaves the captured frames unchanged.

## Run on macOS

Install the project's pinned Blood toolchain and build the engine first. Run these commands from the repository root.

```sh
./validation/d11sprite/check.sh ./bin/armarc-engine
./validation/d11sprite/rebuild.sh --check
```

[The headless check](check.sh) runs both the interpreter and the ARM64 translation with default and explicit WARP requests. ArmArc uses Metal for both device requests. It checks the 48 [Windows samples](windows.txt) and the [SHA-256 of the WARP frame](rgba.sha256). It compares a PPM capture of the presented frame with the WARP RGB pixels. It then runs the [Blood tests](reference/tests.blood) and verifies the Windows default reconstruction. It prints nothing on success. On failure it keeps the outputs under `build/d11-guest-lab/sprite`.

The executable rebuild requires Clang, LLVM LLD and `xxd`. It shares [Win64 ABI declarations](../d11/win64.h) with Dawn Crossing and uses its own Direct3D setup, draws and readback. Omit `--check` to replace the executable with a local build. Different compiler versions can change the bytes.

The [vertex](vertex.dxbc) and [pixel](pixel.dxbc) shaders were compiled with Wine 11.23 D3DCompile using VSMain and PSMain at shader model 5.0. To reproduce them separately, run `./validation/d11sprite/rebuild.sh --check-shaders`. This optional step uses the [private Wine prefix helper](../d11/shaders.sh).
