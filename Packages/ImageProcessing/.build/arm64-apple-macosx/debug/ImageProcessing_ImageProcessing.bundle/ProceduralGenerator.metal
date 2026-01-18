//ProceduralGenerator.metal

#include <metal_stdlib>
using namespace metal;

// MARK: - Forward Declarations

float perlin(float2 p);

// MARK: - Parameter Structures

struct GradientParams {
    uint width;
    uint height;
    float3 color0;
    float3 color1;
};

struct RadialGradientParams {
    uint width;
    uint height;
    float centerX;
    float centerY;
    float3 innerColor;
    float3 outerColor;
};

struct NoiseParams {
    uint width;
    uint height;
    float scale;
    float2 offset;
};

struct CheckerboardParams {
    uint width;
    uint height;
    uint cellSize;
    float3 color0;
    float3 color1;
};

// MARK: - Plasma Generator Parameters

struct PlasmaParams {
    float width;
    float height;
    float time; // Animation time
    float intensity; // 0.0-1.0
};

// MARK: - Synth Grid Generator Parameters

struct SynthGridParams {
    float width;
    float height;
    float time; // Animation time
    float intensity; // 0.0-1.0
};

// MARK: - Professional Perlin Noise Parameters

struct NoiseParamsV4 {
    float width;
    float height;
    float scale;
    float time;
    float intensity;
    float octaves;
    float persistence;
};



// MARK: - Gradient Shaders

kernel void generate_linear_gradient(texture2d<half, access::write> outTexture [[texture(0)]],
                                     constant GradientParams* params [[buffer(0)]],
                                     uint2 gid [[thread_position_in_grid]])
{
    float t = float(gid.x) / float(params->width);
    float3 color = mix(params->color0, params->color1, t);
    outTexture.write(half4(half3(color), 1.0h), gid);
}

kernel void generate_radial_gradient(texture2d<half, access::write> outTexture [[texture(0)]],
                                     constant RadialGradientParams* params [[buffer(0)]],
                                     uint2 gid [[thread_position_in_grid]])
{
    float2 center = float2(params->centerX, params->centerY);
    float2 uv = float2(gid) / float2(params->width, params->height);
    float distance = length(uv - center);
    float t = smoothstep(0.0, 1.0, distance);
    float3 color = mix(params->innerColor, params->outerColor, t);
    outTexture.write(half4(half3(color), 1.0h), gid);
}

// MARK: - Noise Shaders

kernel void generate_perlin_noise(texture2d<half, access::write> outTexture [[texture(0)]],
                                  constant NoiseParams* params [[buffer(0)]],
                                  uint2 gid [[thread_position_in_grid]])
{
    float2 uv = float2(gid) / float2(params->width, params->height);
    float noise = perlin(uv * params->scale + params->offset);
    float3 color = float3(noise, noise, noise);
    outTexture.write(half4(half3(color), 1.0h), gid);
}

// MARK: - Checkerboard Shader

kernel void generate_checkerboard(texture2d<half, access::write> outTexture [[texture(0)]],
                                  constant CheckerboardParams* params [[buffer(0)]],
                                  uint2 gid [[thread_position_in_grid]])
{
    int size = int(params->cellSize);
    int x = int(gid.x) / size;
    int y = int(gid.y) / size;
    float3 color = (x + y) % 2 == 0 ? params->color0 : params->color1;
    outTexture.write(half4(half3(color), 1.0h), gid);
}

// MARK: - Plasma Generator
// Animated liquid colors with multiple sine waves

kernel void plasmaGenerator(texture2d<half, access::write> outTexture [[texture(0)]],
                            constant PlasmaParams* params [[buffer(0)]],
                            uint2 gid [[thread_position_in_grid]])
{
    if (gid.x >= uint(params->width) || gid.y >= uint(params->height)) return;

    float2 uv = float2(gid) / float2(params->width, params->height);
    uv = (uv * 2.0) - 1.0; // Center coordinate system

    // Multiple sine waves create plasma effect
    float v = 0.0;
    v += fast::sin((uv.x * 10.0) + params->time);
    v += fast::sin((uv.y * 10.0) - params->time);
    v += fast::sin((uv.x * 10.0 + uv.y * 10.0) + params->time);

    // Normalize to 0-1 range
    v = (v / 3.0) + 0.5;
    v = clamp(v, 0.0, 1.0);

    // Apply intensity
    v = 0.5 + (v - 0.5) * params->intensity;

    // Create colorful plasma
    float3 color;
    color.r = v;
    color.g = fast::sin(v * 3.14159 + params->time);
    color.b = 1.0 - v;

    outTexture.write(half4(half3(color), 1.0h), gid);
}

// MARK: - Synth Grid Generator
// Retro-wave perspective grid with animation

kernel void gridGenerator(texture2d<half, access::write> outTexture [[texture(0)]],
                          constant SynthGridParams* params [[buffer(0)]],
                          uint2 gid [[thread_position_in_grid]])
{
    if (gid.x >= uint(params->width) || gid.y >= uint(params->height)) return;

    float2 uv = float2(gid) / float2(params->width, params->height);
    uv = (uv * 2.0) - 1.0; // Center

    // Perspective distortion
    float horizon = 0.4;
    float scale = 1.0 / (uv.y + horizon + 0.5);

    // Animated grid UV
    float2 grid_uv = float2(uv.x * scale, (uv.y + params->time * 0.5) * scale);

    // Grid lines
    float grid_size = 0.2;
    float2 grid_coord = fract(grid_uv / grid_size);
    float line_width = 0.05;

    // Vertical and horizontal lines
    float line_x = smoothstep(line_width, 0.0, abs(grid_coord.x - 0.5) * 2.0 - 1.0);
    float line_y = smoothstep(line_width, 0.0, abs(grid_coord.y - 0.5) * 2.0 - 1.0);
    float grid = max(line_x, line_y);

    // Neon color scheme
    float3 color = float3(0.0);
    if (grid > 0.0) {
        float glow = grid * 2.0;
        color = mix(float3(0.0, 1.0, 1.0), float3(1.0, 0.0, 1.0), uv.y * 0.5 + 0.5);
        color *= glow;
    }

    outTexture.write(half4(half3(color), 1.0h), gid);
}

// MARK: - Professional Perlin Noise
// With multiple octaves and animation support

// Professional hash function
float hash12(float2 p, float time) {
    float3 a = float3(p.x, p.y, time);
    a = fract(a * 103.141592653);
    a *= 17.0;
    a.x += a.y * a.z;
    a.y += a.z * a.x;
    a.z += a.x * a.y;
    return fract(a.x + a.y + a.z);
}

float fbm(float2 p, float time, int octaves, float persistence) {
    float value = 0.0;
    float amplitude = 1.0;
    float frequency = 1.0;

    for (int i = 0; i < octaves; i++) {
        float c = hash12(p * frequency, time);
        value += amplitude * c;
        amplitude *= persistence;
        frequency *= 2.0;
    }

    return value;
}

kernel void generate_perlin_noise_v4(texture2d<half, access::write> outTexture [[texture(0)]],
                                     constant NoiseParamsV4* params [[buffer(0)]],
                                     uint2 gid [[thread_position_in_grid]])
{
    if (gid.x >= uint(params->width) || gid.y >= uint(params->height)) return;

    float2 uv = float2(gid) / float2(params->width, params->height);
    float noise = fbm(uv * params->scale, params->time,
                     int(params->octaves), params->persistence);

    // Apply intensity and normalize
    noise = 0.5 + (noise - 0.5) * params->intensity;
    noise = clamp(noise, 0.0, 1.0);

    float3 color = float3(noise);
    outTexture.write(half4(half3(color), 1.0h), gid);
}

// MARK: - Utility Functions

float perlin(float2 p) {
    // Simple Perlin noise implementation
    float2 i = floor(p);
    float2 f = fract(p);
    float2 u = f * f * (3.0 - 2.0 * f);

    float a = dot(i, float2(127.1, 311.7));
    float b = dot(i + float2(1.0, 0.0), float2(127.1, 311.7));
    float c = dot(i + float2(0.0, 1.0), float2(127.1, 311.7));
    float d = dot(i + float2(1.0, 1.0), float2(127.1, 311.7));

    return mix(mix(fract(sin(a) * 43758.5453), fract(sin(b) * 43758.5453), u.x),
               mix(fract(sin(c) * 43758.5453), fract(sin(d) * 43758.5453), u.x),
               u.y);
}