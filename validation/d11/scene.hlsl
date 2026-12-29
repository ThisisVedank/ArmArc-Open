// Clip-space positions and linear RGBA vertex colors.
struct Fragment {
    float4 position : SV_POSITION;
    float4 color : COLOR0;
};

Fragment VSMain(float4 position : POSITION0, float4 color : COLOR0) {
    Fragment result;
    result.position = position;
    result.color = color;
    return result;
}

float4 PSMain(Fragment input) : SV_TARGET0 {
    return input.color;
}

float4 PSSwizzle(Fragment input) : SV_TARGET0 {
    return float4(input.color.bgr * 0.5, input.color.a);
}
