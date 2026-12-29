# Offscreen Direct3D 11 trace replay

This Blood package translates a small, explicit Direct3D 11 command stream into Metal render commands. It renders two triangles per rectangle and checks every channel of the resulting 64 × 32 RGBA8 image. The trace uses a fixed pipeline with original Metal shaders. It does not load a PE, intercept Direct3D calls, read vendor capture formats or translate DXBC.

## Run on an Apple Silicon Mac

From the repository root, after `./scripts/setup.sh`, run the following.

```sh
mkdir -p bin
(
  cd renderer
  MTL_DEBUG_LAYER=1 ../.tools/blood test --engine native --release
  ../.tools/blood check
  ../.tools/blood lint
  ../.tools/blood build -o ../bin/armarc-render
)
MTL_DEBUG_LAYER=1 ./bin/armarc-render
MTL_DEBUG_LAYER=1 ./bin/armarc-render renderer/overlap.trace
MTL_DEBUG_LAYER=1 ./bin/armarc-render renderer/bands.trace
```

Omit the environment variable for timings without Metal API validation. No window or display capture is involved. A missing device, shader error, failed command buffer or pixel mismatch produces a nonzero exit. Input errors return status 2.

## Capture format

The UTF-8 text file contains one command per line with decimal arguments. Whitespace separates fields. Blank lines and lines starting with `#` are ignored. A trace may contain up to 256 commands and 64 KiB.

| Command | Interpretation |
| --- | --- |
| `ClearRenderTargetView R G B` | Clear the only color attachment at the start of the pass. RGB channels are bytes, alpha is always 255. |
| `UpdateSubresource left top right bottom R G B` | Replace the rectangle and color constants. Bounds are integral pixel coordinates with an upper-left origin. The right and bottom edges are exclusive. |
| `Draw 6 0` | Submit a triangle list with six vertex IDs, starting at zero. Draws reuse the last constants until the next update. |

The first command must clear the target. At least one update must precede the first draw. Empty rectangles, out-of-bounds geometry, unknown commands, extra arguments and any other vertex ranges are rejected before submission. The capture carries data only. It cannot specify pointers or shaders.

The default run alternates the [overlapping rectangles](overlap.trace) and a version with different colors. The [bands capture](bands.trace) exercises three draws, full-width and full-height rectangles, and a one-pixel update at the bottom right. An explicit file repeats that same capture on every iteration.

## Verification and timing

A CPU reference fills half-open rectangles directly into a byte array in draw order. The GPU instead uses a vertex shader to map corner coordinates to clip space, a fragment shader to output the current color, and rasterization with no blending, depth or multisampling. The Metal encoder snapshots each update with `setVertexBytes` and `setFragmentBytes`. Before each submission the test sets every texel to transparent black. The expected image is opaque everywhere, so a skipped submission cannot pass using a previous frame. The CPU reads the shared texture after completion and compares all 8,192 bytes. A mismatch reports the first coordinate, channel and both values.

After one verified warm-up, the executable reports totals for eight serial submissions.

| Field | Interval |
| --- | --- |
| `encode_total_ns` | Host time to set the clear value, allocate a command buffer, encode the render pass and close the encoder. |
| `submit_total_ns` | Host time inside `commit`. |
| `wait_total_ns` | Host time inside `waitUntilCompleted`. |
| `gpu_render_total_ns` | Sum of Metal GPU end minus start timestamps for render-only command buffers, or `unavailable` when timestamps are missing. |

GPU and host intervals overlap. Do not add GPU time to host time. The measured intervals exclude initial shader and pipeline compilation, trace parsing, CPU rasterization, texture reset and readback verification. This small serial workload does not measure game frame rates. MetalFX is independent of this render pass.
