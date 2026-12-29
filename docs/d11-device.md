# Direct3D 11 guest device

ArmArc runs two original Windows x64 graphics programs through the same Blood device. [Dawn Crossing](../validation/d11/README.md) switches pixel shaders between triangle lists. [Moonmoth](../validation/d11sprite/README.md) samples an immutable texture twice with different address modes. Both programs submit DXBC and read rendered pixels through staging textures. These tests cover a subset of Direct3D 11. A game can request other methods even if it accepts feature level 11_0.

## Device and swap chain

The [loader](../engine/process.blood) binds [D3D11CreateDeviceAndSwapChain](https://learn.microsoft.com/en-us/windows/win32/api/d3d11/nf-d3d11-d3d11createdeviceandswapchain). The [device](../engine/d11_device.blood) accepts one default adapter, an immediate context, SDK version 7 and a hardware or WARP request. Both requests use Metal on macOS. The caller can omit the feature-level list or include 11_0. The only optional creation flags are `SINGLETHREADED` and `BGRA_SUPPORT`.

The swap chain needs a nonzero window handle, explicit dimensions of 1 to 4,096 per axis, one render-target buffer and windowed discard presentation. The buffer format is RGBA8 or BGRA8 UNORM. Use sample count one and quality zero. `GetBuffer` exposes buffer zero as an `ID3D11Texture2D`. Create a render-target view of it, bind one target without depth, set a full-target viewport with depth range 0 to 1 and clear before drawing. `Present` accepts interval zero or one with no flags. The host controls presentation timing. Clear again before the next frame.

## Inputs, resources and draws

| Guest operation | Supported configuration |
| --- | --- |
| `CreateBuffer` | Up to four initialized vertex buffers of at most 4 MiB each. Use DEFAULT or IMMUTABLE with vertex binding only. |
| `CreateInputLayout` | Four live layouts. One per-vertex stream at slot zero. Use `POSITION0` and `COLOR0` as float4, optionally `TEXCOORD0` as float2. |
| Shader creation | Eight live shaders per stage. The [DXBC translator](d11shader.md) accepts a bounded instruction set and rejects unsupported stages. |
| `Draw` | Triangle lists with a start vertex and up to 65,535 vertices across a cleared frame. Each attribute must be finite and within ±65,536. |
| `CreateTexture2D` | One immutable RGBA8 UNORM shader resource, one mip, slice and sample. Each dimension is 1 to 2,048 with at most 1,048,576 texels total. A separate staging texture can hold the back buffer. |
| `CreateShaderResourceView` | A null descriptor selects the whole immutable texture. An explicit Texture2D descriptor can select its sole mip. |
| `CreateSamplerState` | Up to four distinct point samplers. Use clamp on both U and V or wrap on both, zero mip bias and a finite LOD range containing zero. W accepts clamp or wrap. |

The [input assembler](../engine/d11_input.blood) checks the layout against the vertex shader signature. It accepts aligned offsets, reordered elements, `D3D11_APPEND_ALIGNED_ELEMENT` and padded source records with strides of 32 to 2,048 bytes. [Draw](../engine/d11_draw.blood) packs each vertex into 32 bytes or 40 with UV. All draws between clears need the same packed stride. Consecutive draws share a batch only when they use the same linked shader and sampler. A frame can contain 64 batches.

The [texture upload](../engine/d11_texture.blood) uses [SysMemPitch](https://learn.microsoft.com/en-us/windows/win32/api/d3d11/ns-d3d11-d3d11_subresource_data) to locate rows. It copies only the RGBA bytes. A sampling pixel shader needs a resource view at `t0` and an explicit sampler at `s0`, even when it computes coordinates without UV input. Set and get one slot through `PSSetShaderResources`, `PSSetSamplers` and their corresponding getters. Pass a pointer to a null interface to unbind. A sampled frame retains its pixels across releases and sampler changes. Clear before drawing with a replacement image.

## Readback and limits

[CopyResource](https://learn.microsoft.com/en-us/windows/win32/api/d3d11/nf-d3d11-id3d11devicecontext-copyresource) copies the current back buffer to a matching CPU_READ staging texture of at most 262,144 pixels. The [Metal renderer](d11gpu.md) supplies top-down BGRA8. The [staging code](../engine/d11_staging.blood) converts to the requested channel order and exposes a read-only snapshot. Map subresource zero in READ mode with flags zero. Row pitch is four bytes per pixel times width. Unmap before copying again or releasing the final staging or context reference.

The [COM bridge](../engine/d11.blood) reserves one read-only guest page for objects and vtables plus 256 pages for staging. Guest pointers reference simulated addresses. The bridge checks page permissions, method slots and live references on calls. `ClearState` releases pipeline bindings while preserving submitted geometry and the staging snapshot. Unsupported calls stop execution with a diagnostic. Examples include indexed draws, dynamic updates, multiple sampled textures per frame, mip chains, linear filtering and custom blend or depth state.

## Reproduce the checks

Run these commands from the repository root with the pinned Blood compiler and a Metal device.

```sh
(
  cd engine
  MTL_DEBUG_LAYER=1 ../.tools/blood test --engine native --release -k D11 -k D3D11 -k DXBC
  ../.tools/blood build --release -o ../build/d11-engine
)
./validation/d11/check.sh ./build/d11-engine
./validation/d11sprite/check.sh ./build/d11-engine
```

The scripts run both CPU paths and both driver requests. Dawn Crossing checks 30 Windows samples and 180 frame tags derived from the guest's vertices. Moonmoth checks 48 samples shared by the two Windows runs and the entire 393,216-byte RGBA image against the [explicit WARP reference](../validation/d11sprite/README.md#windows-reference). The default Windows request produced a different full-frame hash.
