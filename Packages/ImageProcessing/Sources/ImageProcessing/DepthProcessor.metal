//DepthProcessor.metal

#include <metal_stdlib>
using namespace metal;

// MARK: - Depth Processing Parameters

struct DepthNormalizeParams {
    float minDepth;
    float maxDepth;
    bool invert;
    uint padding1;
    uint padding2;
    uint padding3;
};

// MARK: - Depth Normalization Kernel

kernel void normalize_depth(
    texture2d<half, access::read> inDepth [[texture(0)]],
    texture2d<half, access::write> outDepth [[texture(1)]],
    constant DepthNormalizeParams &params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outDepth.get_width() || gid.y >= outDepth.get_height()) return;

    // Read depth value (assuming single channel)
    half depth = inDepth.read(gid).r;

    // Normalize to 0...1 range
    half range = params.maxDepth - params.minDepth;
    half normalized = (depth - params.minDepth) / max(range, 0.001h);

    // Clamp to valid range
    normalized = clamp(normalized, 0.0h, 1.0h);

    // Invert if requested (for disparity to depth conversion)
    if (params.invert) {
        normalized = 1.0h - normalized;
    }

    // Write normalized depth as grayscale
    outDepth.write(half4(normalized, normalized, normalized, 1.0h), gid);
}

// MARK: - Depth Filtering Kernel (Edge-Aware Gaussian Blur)

kernel void gaussian_blur_depth(
    texture2d<half, access::read> inDepth [[texture(0)]],
    texture2d<half, access::read> colorTexture [[texture(1)]],
    texture2d<half, access::write> outDepth [[texture(2)]],
    constant float &blurRadius [[buffer(0)]],
    constant float &edgeThreshold [[buffer(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outDepth.get_width() || gid.y >= outDepth.get_height()) return;

    int radius = int(blurRadius);
    if (radius <= 0) {
        // No blur, just copy
        half4 color = inDepth.read(gid);
        outDepth.write(color, gid);
        return;
    }

    float2 size = float2(inDepth.get_width(), inDepth.get_height());
    float2 uv = float2(gid) / size;

    half3 sum = half3(0.0h);
    float weightSum = 0.0;

    // Read center color for edge comparison
    half3 centerColor = colorTexture.read(gid).rgb;

    // Gaussian kernel with edge-aware filtering
    for (int dy = -radius; dy <= radius; dy++) {
        for (int dx = -radius; dx <= radius; dx++) {
            float2 offset = float2(dx, dy) / size;
            float2 sampleUV = uv + offset;

            // Clamp to texture bounds
            sampleUV = clamp(sampleUV, float2(0.0), float2(1.0));

            uint2 sampleGid = uint2(sampleUV * size);
            sampleGid = clamp(sampleGid, uint2(0), uint2(size) - 1);

            half4 sample = inDepth.read(sampleGid);

            // Gaussian weight
            float dist = length(float2(dx, dy));
            float sigma = float(radius) / 3.0;
            float weight = exp(-dist * dist / (2.0 * sigma * sigma));

            // Edge-aware weight based on color difference
            half3 sampleColor = colorTexture.read(sampleGid).rgb;
            float colorDiff = length(sampleColor - centerColor);
            float edgeWeight = exp(-colorDiff / edgeThreshold);

            // Combine weights
            weight *= edgeWeight;

            sum += half3(sample.rgb) * half(weight);
            weightSum += weight;
        }
    }

    half3 result = sum / half(max(weightSum, 0.001));
    outDepth.write(half4(result, 1.0h), gid);
}

// MARK: - Depth Inversion Kernel

kernel void invert_depth(
    texture2d<half, access::read> inDepth [[texture(0)]],
    texture2d<half, access::write> outDepth [[texture(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outDepth.get_width() || gid.y >= outDepth.get_height()) return;

    half4 color = inDepth.read(gid);
    half3 inverted = 1.0h - color.rgb;
    outDepth.write(half4(inverted, color.a), gid);
}