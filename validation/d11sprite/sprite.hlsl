Texture2D<float4> atlas : register(t0);
SamplerState nearest : register(s0);

struct Fragment {
    float4 position : SV_POSITION;
    float4 color : COLOR0;
    float2 uv : TEXCOORD0;
};

Fragment VSMain(float4 position : POSITION0, float4 color : COLOR0, float2 uv : TEXCOORD0) {
    Fragment result;
    result.position = position;
    result.color = color;
    result.uv = uv;
    return result;
}

float4 PSMain(Fragment input) : SV_TARGET0 {
    return atlas.Sample(nearest, input.uv) * input.color;
}
