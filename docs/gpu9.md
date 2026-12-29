# Direct3D 9 triangles on Metal

[Gpu9](../engine/gpu9.blood) renders one cleared, opaque frame per submission. The Windows API layer copies the guest's pretransformed triangle lists into a host byte vector. Blood validates the stream and copies it into a reusable Metal buffer. The [opaque pipeline](../engine/gpu9_metal.blood) reads five 32-bit words per vertex. The [batch pipeline](../engine/gpu9_texture.blood) also handles texture coordinates and alpha blending. The guest never receives a Metal object or host address.

## Input and rasterization

Use `D3DFVF_XYZRHW | D3DFVF_DIFFUSE` with a little-endian triangle list. Each vertex contains four IEEE 754 float32 values followed by a packed `0xAARRGGBB` color. Adding `D3DFVF_TEX1` appends normalized U and V as two float32 values, increasing the packed stride from 20 to 28 bytes. Supply the clear color in the same packed color format. An empty list clears the whole target.

Both axes must be 1 to 4,096 pixels. Each frame can contain up to 65,536 triangles. The [shared validator](../engine/d3d9_vertex.blood) rejects nonfinite coordinates and limits the absolute values of X, Y and Z to `2^48` to keep clip coordinates representable. Reciprocal W must be in the inclusive range `[2^-48, 2^48]`.

Direct3D 9 [samples pixel centers at integers and uses the top-left fill rule](https://learn.microsoft.com/en-us/windows/win32/direct3d9/rasterization-rules). The shader adds half a pixel before converting screen coordinates to Metal clip space. It also flips the Y axis. A vertex at Windows pixel center `(0, 0)` maps to the center of the top-left Metal pixel.

```text
w = 1 / rhw
clip_x = ( 2 * (x + 0.5) / width  - 1) * w
clip_y = (-2 * (y + 0.5) / height + 1) * w
clip_z = z * w
clip_w = w
```

Metal clips in Z and interpolates diffuse RGBA and UV with perspective correction. Direct3D 9 exposes [device-dependent interpolation capabilities](https://learn.microsoft.com/en-us/windows/win32/api/d3d9caps/ns-d3d9caps-d3dcaps9). The COM layer handles culling before it sends triangles to Metal. This renderer has no depth test or guest shader execution.

## Ordered batches and textures

`gpu9_submit_batches` and `gpu9_draw_batches` accept the packed vertices, an ordered list of [D9Batch descriptors](../engine/d3d9_batch.blood) and a buffer of immutable texture snapshots. The renderer validates the complete frame before issuing any draws. Empty batches select the original opaque path and require an empty texture buffer.

- `first` and `texture` are byte offsets. `count` counts vertices. Batches can mix both strides and must cover the stream in order without gaps. Each batch contains a positive multiple of three vertices.
- A textured batch references one single-level BGRA8 image. The first reference to a new image starts immediately after the previous one. Later draws can reuse its offset and dimensions. An edit creates a new snapshot, so earlier draws keep their pixels.
- A frame can contain 4,096 batches and 16 MiB of texture snapshots. One image may span at most 4,096 pixels on either axis and 1,048,576 pixels in total. Absolute U and V values must be at most 65,536.

The [resource cache](../engine/gpu9_batch.blood) compares dimensions and exact pixel bytes before reusing a texture. A changed image gets a new Metal texture. In-flight commands keep a reference to the previous texture until they complete. The renderer creates the sampler and blend pipeline variants on first use. Within a render pass it rebinds only changed state. Consecutive draws with the same stride advance the starting vertex without another uniform upload.

### Sampling and blending

Metal samples normalized coordinates with independent wrap or clamp addressing on U and V. Each of the minification and magnification filters can use point or bilinear sampling. The color and alpha stage operations can separately select the texture, select the diffuse color or multiply the two. The default textured batch multiplies RGB and takes alpha from the texture.

For each RGB component, `S` is the incoming stage result, `A` is the incoming alpha and `D` is the existing target value. The BGRA8Unorm target clamps the result to the interval from 0 to 1.

| Batch blend | D3D9 factors | RGB result |
| --- | --- | --- |
| 0 | Blending disabled | `S` |
| 1 | SRCALPHA, INVSRCALPHA | `S * A + D * (1 - A)` |
| 2 | ONE, INVSRCALPHA | `S + D * (1 - A)` |
| 3 | SRCALPHA, ONE | `S * A + D` |
| 4 | ONE, ONE | `S + D` |

The clear sets alpha to 255. Batch draws write RGB only. This keeps the unused high byte of the [X8R8G8B8 render target](https://learn.microsoft.com/en-us/windows/win32/direct3d9/d3dformat) opaque on macOS while source alpha still affects blending.

## Host integration

Call these functions with `GpuKit`. Keep one owner per target. Pass the instance by mutable borrow until `gpu9_close` consumes it.

- `gpu9_create(width, height)` allocates the target, queue, pipeline and three vertex buffers. Setup errors include compiler diagnostics when Metal supplies them.
- `gpu9_submit` validates and commits the frame. It waits only before reusing a busy vertex buffer. The presenter can sample the texture on the same [command queue](https://developer.apple.com/documentation/metal/mtlcommandqueue) immediately after submission. Enqueue that read before the next frame writes to the same texture.
- `gpu9_draw` submits and waits for a complete frame, then copies top-down BGRA into exactly `4 * width * height` bytes. Failure leaves the destination unchanged.
- `gpu9_drain` waits for outstanding render commands, records available GPU timestamps and reports asynchronous failures. Read `last_error` when a call returns false. The window has its own drain for presentation commands.
- `gpu9_close` releases the resources after pending work completes. Drain explicitly first if the caller needs the final status or timing counters.

The three upload buffers start at 3,932,160 bytes each, or 11.25 MiB in total. A larger UV frame grows only the slot it needs, up to 5,505,024 bytes per slot. The unpadded target adds four bytes per pixel.

### CPU readback

When the host requests BGRA pixels, the renderer encodes a [Metal blit](https://developer.apple.com/documentation/metal/mtlblitcommandencoder) after the render pass in the same command buffer. This copies the texture to a shared buffer with consecutive rows. After completion, Blood copies those bytes into the caller's slice. The GPU transfer and the render pass share one CPU wait.

The first readback allocates the shared buffer, another four bytes per pixel. Subsequent readbacks reuse it. The host can still use `getBytes` if the shared buffer or blit encoder is unavailable. A later direct submission invalidates the staged image. Window-only runs skip the staging allocation and CPU pixel copy.

## Timing

Read counters after draining. Subtract the initial totals if measuring a warm run. `frames` counts committed render commands, including clear-only frames.

| Counter | Interval |
| --- | --- |
| `encode_ns` | CPU validation, upload and command encoding, excluding slot retirement |
| `submit_ns` | CPU time inside Metal commit |
| `wait_ns` | Checking for completion and waiting when needed |
| `readback_ns` | CPU copy into the output slice after the render command finishes |
| `gpu_ns` | Sum of positive Metal GPU end minus start intervals, including blits |
| `gpu_samples` | Commands that supplied such an interval |

Divide `gpu_ns` by `gpu_samples` only when the sample count is positive. CPU and GPU work can overlap. Measure elapsed time separately for throughput, and include guest execution and presentation when reporting game frame rate.

## Verification

From the repository root on an Apple Silicon Mac with a Metal device, run the native engine tests with Metal validation enabled.

```sh
cd engine
MTL_DEBUG_LAYER=1 BLOOD_NO_VERDICT_CACHE=1 ../.tools/blood test --engine native --release -k D3D9 --show-output
```

[Pixel tests](../engine/gpu9_tests.blood) check shared edges, fractional coordinates, perspective weights, clipping, draw order, malformed input, maximum uploads, compiler diagnostics and reuse of in-flight buffers. A separate [software rasterizer](../engine/gpu9_reference_tests.blood) computes coverage and color weights with integer arithmetic for integral coordinates and constant RHW. Its full-image comparison allows a one-level rounding difference per RGB channel and requires exact alpha.

[Sampler tests](../engine/gpu9_sample_tests.blood) use an independent integer reference for all 16 sampler configurations and all 45 combinations of stage operations and blend modes. They check both readback paths against one another. [Texture tests](../engine/gpu9_texture_tests.blood) exercise perspective, draw order and texture changes across frames. [Batch tests](../engine/gpu9_batch_tests.blood) cover input limits and recovery from malformed data.

The [texture validation report](d3d9.md#texture-validation) compares the original four-row outputs from [Windows](../validation/textures/windows.txt) and [ArmArc](../validation/textures/armarc.txt). All 96 RGB components matched across 32 sampled pixels, including the bilinear and blended samples. Twenty words differed in the unused high byte.

## Compare readback methods

The [readback benchmark](../engine/gpu9_timing_tests.blood) runs 2,048 synthetic triangles on the same render target through each path. Each pair alternates which method goes first. The test discards two warm-up pairs, records ten pairs and compares every byte in each pair's final images. A reserved corner pixel identifies the last frame.

Run this from the repository root with Metal validation disabled. Blood prints each batch total and per-resolution medians.

```sh
cd engine
ARMARC_GPU9_BENCH=1 BLOOD_NO_VERDICT_CACHE=1 ../.tools/blood test \
  --engine native --release -k 'D3D9 staged readback' --show-output --timeout 120
```

`paired_speedup_milli` is 1,000 times the median of the paired time ratios. For example, 2,500 means the staged path completed the timed work 2.5 times as fast. The timed interval includes validation, rendering, synchronization and the CPU copy. It excludes setup, guest translation, display and frame pacing. Both paths use Blood and the same shaders. This benchmark measures the effect of changing the transfer method.

### Measured results

On an Apple M4 Pro with 24 GiB of memory, macOS 26.5.1 and Blood 0.0.25, the shared-buffer path finished sooner in all 120 measured pairs. These release runs used the 2,048-triangle test above without Metal validation. Other builds ran on the same machine, so timings varied between runs.

| Resolution | Frames per batch | Median getBytes | Median blit | Median paired speedup | Range of three run medians |
| --- | ---: | ---: | ---: | ---: | ---: |
| 768 × 432 | 96 | 1.169 ms | 0.442 ms | 2.82× | 2.67 to 3.05× |
| 1280 × 720 | 72 | 2.332 ms | 0.420 ms | 5.61× | 4.43 to 7.04× |
| 1920 × 1080 | 48 | 2.724 ms | 0.667 ms | 4.29× | 4.08 to 4.44× |
| 3840 × 2160 | 16 | 5.158 ms | 2.325 ms | 2.33× | 2.20 to 2.82× |

Each resolution pools 30 measured pairs from three runs. The time columns are medians of batch times divided by the number of frames. The speedup column takes the median of individual pair ratios, so it can differ from the ratio of the time columns. The normal window path already avoids readback. These gains apply to callers that request CPU pixels.
