# Dawn Crossing

[Dawn Crossing](crossing.exe) is an original Windows x64 Direct3D 11 program. A folded paper plane crosses a lake at sunrise. Every frame uses one immutable vertex buffer, one vertex shader and two pixel shaders. All artwork and shader bytecode are in the executable.

## Run on Windows

Use Command Prompt for byte-preserving redirection. Run from the repository root.

```bat
certutil -hashfile validation\d11\crossing.exe SHA256
validation\d11\crossing.exe --verify > crossing-output.txt
echo %ERRORLEVEL%
validation\d11\crossing.exe --verify --warp > crossing-warp.txt
echo %ERRORLEVEL%
fc /b crossing-output.txt crossing-warp.txt
validation\d11\crossing.exe --demo
```

The executable has SHA-256 `a7bb01c723c489d6d3b9589ea1aff1cfe438735087a0fd1cf88ce517b5fbfd9a`. With no options or with `--verify`, it creates a hidden render window, draws frame 90 and reads the pixels back before presenting. The default tries a hardware device first and falls back to WARP on failure. Add `--warp` to request the Windows software rasterizer directly. Both paths require feature level 11_0.

`--demo` draws 180 frames with a 16 ms sleep after each present. Close the window or press Escape to stop early. The demo writes nothing to stdout.

The recorded [Windows output](windows.txt) has SHA-256 `e020c160666f62c4c25eaeb9a53e283622396f907b4670663e26c52ec454e831`. Two default runs and two explicit WARP runs on the Windows laptop produced identical bytes. The default run does not report which driver succeeded.

## Check on macOS

Run the following commands from the project root with a D3D11-enabled ArmArc engine.

```sh
./validation/d11/check.sh ./bin/armarc-engine
./bin/armarc-engine play validation/d11/crossing.exe --demo
```

[The check](check.sh) compares the output of both ArmArc CPU paths with the Windows reference, including the explicit WARP request. ArmArc renders both requests through Metal. It also runs the entire demo headlessly and checks all 180 vertex tags against the original arrays in [scene.h](scene.h). Use `play` to see the window.

For each frame, start with 2166136261. Read the 32-bit words of `sky`, `hills`, `shore` and the selected 18 vertices of `motion` in draw order. XOR each word into the running value, multiply by 16777619 and keep the low 32 bits. The check hashes the 180 lines of zero-based frame numbers, a tab, the eight-digit lowercase tag and LF. The independent arm64 and x86-64 builds of those vertex arrays gave SHA-256 `5b34e3eb9c9e62eee7c8c3ba5bb64e42b7ec11545d562bd5c3a2965811fce5e3`.

## What the samples test

[The client](crossing.c) calls [D3D11CreateDeviceAndSwapChain](https://learn.microsoft.com/en-us/windows/win32/api/d3d11/nf-d3d11-d3d11createdeviceandswapchain) and uses ordinary [Windows SDK COM slots](https://github.com/microsoft/win32metadata/blob/main/generation/WinSDK/RecompiledIdlHeaders/um/d3d11.h). It creates one 512 × 288 RGBA8 UNORM target and a CPU-readable staging texture. After drawing, it calls [CopyResource](https://learn.microsoft.com/en-us/windows/win32/api/d3d11/nf-d3d11-id3d11devicecontext-copyresource), [Map](https://learn.microsoft.com/en-us/windows/win32/api/d3d11/nf-d3d11-id3d11devicecontext-map) and Unmap. The read uses the returned row pitch.

Each output word is a little-endian 32-bit pixel written as eight lowercase hexadecimal digits in `aabbggrr` order. Each line has six words separated by spaces and ends with LF. There are 30 samples and 270 bytes total. The coordinates are in `capture` in [crossing.c](crossing.c).

| Row | What to check |
| --- | --- |
| 1 | Clear border, interpolated sky and sun, warm light on a ridge |
| 2 | Hills rendered by the second pixel shader, which swaps red and blue and halves RGB |
| 3 | Dark pines and foreground geometry after restoring the first pixel shader |
| 4 | Three points on the plane, a back-face culling check and two reflections |
| 5 | Water, shoreline and the opposite clear border |

The fourth sample in row 4 lies inside a counterclockwise green triangle. Default back-face culling should leave the water visible there. Matching the 30 samples checks selected pixels at one animation step. It does not establish full-frame equality or a frame rate.

Exit codes 10 through 13 indicate window or device setup failure. Codes 14 through 16 cover the target, view and staging texture. Codes 17 through 21 cover shader creation, input layout and vertex buffer. Codes 22 through 26 cover mapping, pitch, stdout, presentation and window destruction.

## Rebuild on macOS

The PE needs Clang, LLVM LLD and `xxd`. The build embeds the original [vertex](vertex.dxbc), [pixel](pixel.dxbc) and [alternate pixel](swizzle.dxbc) shaders. It requires neither Wine nor a Windows SDK.

```sh
./validation/d11/rebuild.sh --check
```

The byte comparison uses the checked-in PE. Omit `--check` to replace it with a local build. Set `CLANG` and `LLD_LINK` to choose different executables. Other compiler versions can produce different bytes.

To rebuild the shaders independently, use Wine 11.23 and the optional [D3DCompile client](compile.c). The script runs only the compiler client in a fresh, private Wine prefix. Set `D11_WINE` to the absolute path of a Wine binary next to its wineserver if the local ArmArc tools are unavailable.

```sh
./validation/d11/shaders.sh --check
./validation/d11/shaders.sh --compile validation/d11/scene.hlsl PSMain ps_5_0 > build/d11-guest-lab/ps.dxbc
```

[scene.hlsl](scene.hlsl) contains all three entry points. VSMain targets `vs_5_0`. PSMain and PSSwizzle target `ps_5_0`. The compiler receives zero flags. Different HLSL compilers may emit different DXBC for the same source.

On the M4 Pro used here, Wine 11.23 compiled all three shaders but reported a maximum Direct3D feature level of 9_3 with its OpenGL and Vulkan renderers. The game exited with status 12 on both. The Windows reference comes from the Windows laptop.
