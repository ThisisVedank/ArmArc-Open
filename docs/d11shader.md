# Translating Direct3D 11 shaders to Metal

[Moonmoth](../validation/d11sprite/README.md) draws textured sprites with a vertex tint. [Dawn Crossing](../validation/d11/README.md) uses vertex colors and switches between two pixel shaders. Both Windows programs pass compiled DXBC to the same [Blood translator](../engine/d11shader.blood). ArmArc reads the instructions at shader creation, links the two stages when a draw needs them and lets the [Metal renderer](d11gpu.md) compile and cache the linked source.

## Vertex records and stage linkage

`d11_translate(bytes, vertex)` returns the validated signatures, a flag for pixel sampling and the generated Metal stage. It accepts shader models 4.0, 4.1 and 5.0. The caller selects the expected stage and the translator checks it against the program header.

| Stage | Supported semantics at index zero |
| --- | --- |
| Vertex input | `POSITION` and `COLOR` as float4, optional `TEXCOORD` as float2 |
| Vertex output | `SV_POSITION` and `COLOR` as float4, optional `TEXCOORD` as float2 |
| Pixel input | A subset of those vertex outputs |
| Pixel output | One float4 `SV_TARGET` at register zero |

[Signature records](../engine/d11shader_container.blood) may arrive in any order. The bridge packs the input into 32 bytes for position and color or 40 bytes with UV. Metal's packed vector types keep the UV format at 40 bytes even when consecutive records start at different alignments.

`d11_link(vs, ps)` checks every pixel input against the vertex outputs by register, semantic, index, system value and component mask. The [signature masks](https://learn.microsoft.com/en-us/windows/win32/api/d3d11shader/ns-d3d11shader-d3d11_signature_parameter_desc) identify which lanes a shader can read or leaves unwritten. For a float2 output, the declared mask is `xy` and the unwritten mask is `zw`. A shader cannot write an undeclared output, read an uninitialized temporary component or return a partial result.

## Texture sampling

The [Moonmoth pixel shader](../validation/d11sprite/sprite.hlsl) samples one texture and multiplies the result by the interpolated RGBA color. The [sample translator](../engine/d11shader_sample.blood) reads the DXBC declarations and operands independently of the multiply instruction.

1. `dcl_resource` declares a two-dimensional texture with four floating-point return channels at `t0`. `dcl_sampler` declares an ordinary sampler at `s0`.
2. [`sample`](https://learn.microsoft.com/en-us/windows/win32/direct3dhlsl/sample--sm4---asm-) reads two normalized coordinates after the address swizzle. Metal samples `texture(0)` with `sampler(0)`. The translator applies the texture operand's channel swizzle before the destination write mask. It also accepts the matching shader model 5 [extended dimension and return tokens](https://github.com/microsoft/DirectX-Headers/blob/main/include/directx/D3D12TokenizedProgramFormat.hpp).
3. `mul` tints all four channels, including alpha. This draw has no framebuffer blending.

The vertex format and texture bindings are independent. A shader can calculate coordinates from a color register on the 32-byte path. A 40-byte vertex can also feed a pixel shader that ignores UV. Only an executed sample sets `D11Shader.textured` and requires both bindings.

The [device bridge](../engine/d11_texture.blood) supports one immutable RGBA8 UNORM Texture2D per cleared frame. It has one mip level, one array slice and at most 1,048,576 texels, with each axis between 1 and 2,048. Each draw can select point sampling with both axes clamped or both wrapped. Other texture formats, filtering modes, comparison samplers, explicit mip selection, sample offsets, arrays and vertex texture fetches are unsupported.

## Instruction and container limits

The [program reader](../engine/d11shader_program.blood) handles straight-line float programs. It accepts declarations before executable code, a no-op and a single final return. The [operand reader](../engine/d11shader_operands.blood) supports immediate register indices, scalar and vector float constants, lane selection, swizzles, negation, absolute value and masked writes.

| Operation | Supported instructions |
| --- | --- |
| Move and arithmetic | `mov`, `add`, `mul`, `div`, `mad`, `min`, `max` |
| Products | `dp2`, `dp3`, `dp4` |
| Powers and roots | `exp`, `log`, `sqrt`, `rsq` |
| Fraction and rounding | `frc`, `round_ne`, `round_ni`, `round_pi`, `round_z` |
| Texture | Pixel `sample` on `t0` and `s0` |

[Arithmetic instructions](../engine/d11shader_math.blood) support saturation. The translator uses Metal float operations, including fused multiply-add for `mad`. Exact results can vary with hardware and rounding. Programs using branching, loops, integer arithmetic, indirect indices, constant buffers, other shader stages, DXIL or shader model 5.1 and later are outside this subset.

A DXBC container must fit in 1 MiB and contain 3 to 32 nonoverlapping parts. ArmArc needs one `ISGN`, one `OSGN` and one `SHDR` or `SHEX`. It checks the ranges of supported metadata parts but does not use their contents or verify the DXBC digest.

Each stage allows at most 8,192 words and 512 instructions including declarations and return. Input, output and temporary register indices range from 0 to 31. Linked Metal source is limited to 256 KiB. Unsupported signatures or instructions return a diagnostic before Metal compilation.

## Verification

Run the translator, Direct3D 11 bridge and Metal tests from the repository root on Apple Silicon.

```sh
(
  cd engine
  MTL_DEBUG_LAYER=1 BLOOD_NO_VERDICT_CACHE=1 ../.tools/blood test \
    --engine native --release -k DXBC -k D11 -k D3D11 --show-output
)
./validation/d11sprite/check.sh ./bin/armarc-engine
./validation/d11/check.sh ./bin/armarc-engine
```

The [sample tests](../engine/d11shader_sample_tests.blood) load the original sprite bytecode and exercise missing declarations, malformed operands and mismatched stages. A [GPU test](../engine/d11shader_sample_gpu_tests.blood) computes UV from the color register, swaps red and blue and checks all 15 pixels after tinting.

On the M4 Pro, the interpreter and ARM64 execution paths matched all 48 [Moonmoth sample words](../validation/d11sprite/windows.txt) for both device requests. The 393,216-byte RGBA frame matched the [Windows WARP reference](../validation/d11sprite/rgba.sha256). Windows' default device request produced a different full-image hash. ArmArc uses Metal for both requests. See the [Windows comparison](../validation/d11sprite/README.md#windows-reference) for both hashes.
