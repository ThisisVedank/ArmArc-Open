# Direct3D 11 shaders on Metal

Two Windows x64 programs exercise this renderer. [Dawn Crossing](../validation/d11/README.md) draws four triangle lists with two pixel shaders. [Moonmoth](../validation/d11sprite/README.md) draws textured sprites and changes the sampler between draws. Both programs copy the back buffer into a staging texture and read the result through Direct3D 11.

## Rendering a frame

The [Direct3D 11 bridge](../engine/d11_draw.blood) validates the guest's draw ranges and packs each vertex. The first four float32 values are `POSITION0`. The next four are `COLOR0`. A vertex shader that reads `TEXCOORD0` gets two more floats. This makes each record 32 or 40 bytes. All draws in a cleared frame use the same stride. Adjacent draws can share a batch if the linked shaders and sampler match.

The [translator](../engine/d11shader.blood) reads DXBC and links a vertex and pixel shader into Metal source. Only the translated program reaches the [renderer](../engine/d11gpu.blood). The guest cannot submit raw Metal source. The renderer compiles `d11_vertex` and `d11_fragment` on the device that owns the command queue. It caches each pipeline by the full linked source.

One render pass clears the target and draws all batches in order. A frame with no vertices and no batches only clears. Metal uses a full-target viewport, clockwise front faces, back-face culling and perspective interpolation. The vertex shader supplies clip-space positions directly. Metal clips depth to `0 ≤ z ≤ w` even without a depth buffer.

## Texture sampling

The [guest bridge](../engine/d11_texture.blood) copies one immutable RGBA8 UNORM texture row by row using the source pitch. It omits any padding when it passes the pixels to the [Metal texture code](../engine/d11gpu_texture.blood). A pixel shader can sample a shader resource view at `t0` with a point sampler at `s0`. Both axes must clamp to the edge or both must wrap. The pixel shader can use interpolated UVs or compute its own coordinates. Sampling therefore works with either vertex stride.

The renderer checks each batch against the linked vertex stride and shader resource requirements before it encodes any draws. It caches one sampler per address mode. It reuses the Metal texture while its dimensions and bytes match the prior upload. A changed image gets a new allocation so earlier queued draws can finish reading their original texture.

## Display and readback

The [presenter](../engine/presenter.blood) selects one of two paths.

* `d11gpu_submit` uploads the vertices once to a shared Metal buffer. The renderer rotates between three buffers and waits for the previous use of a slot before writing to it. For a visible window, `window_present_gpu` samples the BGRA target on the same queue and presents it with opaque alpha. Direct display requires no CPU pixel copy.
* `d11gpu_draw` requests a blit into a shared staging buffer and waits for command completion. If staging is unavailable, the [shared Metal code](../engine/gpu9.blood) reads the texture directly. The result contains tightly packed, top-down BGRA8 pixels with the shader's alpha. [CopyResource](../engine/d11_staging.blood) swaps red and blue for an RGBA8 guest texture. BGRA8 guests receive the bytes unchanged.

## Limits and failure behavior

| Input | Limit |
| --- | --- |
| Render target | One single-sample RGBA8 or BGRA8 UNORM target, 1 to 4,096 pixels per axis |
| Guest staging texture | At most 1 MiB |
| Sampled texture | One immutable RGBA8 image per cleared frame, one mip level, up to 2,048 pixels per axis and 1,048,576 texels total |
| Cleared frame | Up to 65,535 vertices in complete triangle lists and 64 ordered batches |
| Vertex components | Finite float32 values between −65,536 and 65,536 |
| Program | At most 256 KiB of linked Metal source and 64 cached pipelines per renderer |

The renderer rejects gaps, overlaps, invalid sizes and nonfinite values before touching a buffer. It prepares all pipelines before issuing any draw. If a later pipeline fails, it releases the pipelines added for that frame and preserves the previous target. A failed submission leaves the caller's readback bytes untouched. Check `gpu.surface.last_error` for the reason. Call `gpu9_drain` to check asynchronous work before closing with `d11gpu_close`.

The supported path uses non-indexed triangle lists with no depth attachment or blending. It supports point filtering only. The translator and bridge reject unsupported shader instructions and Direct3D calls.

## Verification

Run from the repository root on an Apple Silicon Mac with the local Blood toolchain.

```sh
mkdir -p bin
(
  cd engine
  MTL_DEBUG_LAYER=1 BLOOD_NO_VERDICT_CACHE=1 ../.tools/blood test --engine native --release -k 'D3D11 Metal'
  ../.tools/blood build --release -o ../bin/armarc-engine
)
./validation/d11/check.sh
./validation/d11sprite/check.sh
```

The [GPU tests](../engine/d11gpu_tests.blood) cover the exact frame limits, shader changes, perspective interpolation, culling, malformed inputs, pipeline rollback and direct offscreen display. They also compare staged and direct texture reads across changing frames. The [texture tests](../engine/d11gpu_texture_tests.blood) cover address modes, odd row widths, sampler changes, invalid bindings and image replacement with queued draws. The [COM test](../engine/d11gpu_guest_tests.blood) checks both guest channel orders through Draw, CopyResource and Map.

In Dawn Crossing, the interpreter and native emitter both matched [30 Windows samples](../validation/d11/windows.txt) on frame 90 and the expected vertex trace over all 180 frames. The native headless demo required no readback.

In Moonmoth, both execution paths matched [48 Windows samples](../validation/d11sprite/windows.txt) and [the Windows WARP frame digest](../validation/d11sprite/rgba.sha256) for all 98,304 pixels. The Windows default device request produced the same samples but a different full-frame digest. ArmArc uses Metal for both the default and WARP device requests. These checks measure output correctness for the two workloads. They do not measure a display frame rate.
