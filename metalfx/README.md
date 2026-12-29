# MetalFX capability probe

Run this independently of the renderer. The probe asks the default GPU whether it supports each MetalFX descriptor. It creates no textures and measures no frames.

From the project root on an Apple Silicon Mac with macOS 15 or later, run the following commands.

```sh
./scripts/setup.sh
cd metalfx
mkdir -p .blood
../.tools/blood test --engine native --release
../.tools/blood check
../.tools/blood lint
../.tools/blood build -o .blood/metalfx-probe
MTL_DEBUG_LAYER=1 .blood/metalfx-probe
```

The Blood FFI calls `MTLCreateSystemDefaultDevice`, resolves each descriptor class with `objc_lookUpClass`, then asks the class for `supportsDevice:`. Each status has a distinct meaning.

* `supported` means the device passed the capability query. A particular format and resolution still need a successful effect allocation.
* `unsupported` means the API exists and the device returned false.
* `unavailable` means the descriptor class is absent. This is expected for frame interpolation before macOS 26.

Exit code 1 indicates a missing or unidentified default GPU. Exit code 2 indicates a missing scaler descriptor, which is unexpected on the supported OS versions. A device can report a feature as unsupported and still complete the probe successfully.

## What the renderer would need

| Feature | First macOS release | Renderer inputs and configuration |
| --- | --- | --- |
| [Spatial scaling](https://developer.apple.com/documentation/metalfx/mtlfxspatialscalerdescriptor) | 13 | A color texture, source and destination dimensions, formats and the color processing mode. |
| [Temporal scaling](https://developer.apple.com/documentation/metalfx/mtlfxtemporalscalerdescriptor) | 13 | Color, depth and motion textures, pixel jitter, motion vector scale and depth convention. Reset history on a camera cut. Configure exposure or reactive masks when used. |
| [Frame interpolation](https://developer.apple.com/documentation/metalfx/interpolating-frames-with-metalfx) | 26 | Current and previous rendered color, depth, motion to the previous frame, jitter, frame interval in seconds, camera near and far planes, vertical field of view in degrees and aspect ratio. Reset history on discontinuities. UI can be supplied separately. |

For all three, allocate a private destination texture and match the descriptor's pixel formats and texture usage flags. Check whether the render path supplies the inputs before enabling an effect. A trace with only color draw calls cannot provide the depth or motion needed for temporal effects. The probe does not establish compatibility with a specific game, DLSS integration, frame generation quality or frame rate.

## Local verification

Apple M4 Pro, macOS 26.5.1, Blood 0.0.25, Metal API validation enabled.

```text
device="Apple M4 Pro" probe=capability_only
spatial=supported temporal=supported frame_interpolation=supported
```
