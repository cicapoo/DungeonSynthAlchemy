// MARK: - LumaBreathing.metal
// Dual-Purpose Shader Architecture:
//
// 1. PREVIEW (SwiftUI): Use [[stitchable]] lumaPulse via .colorEffect()
//    - Real-time 60fps animation driven by TimelineView
//    - Automatic time parameter from sin(time * speed)
//
// 2. EXPORT (ImageProcessor): Use lumaBreathingKernel_v4 in Shaders.metal
//    - Same algorithm, MTLComputeCommandEncoder based
//    - Static snapshot at export time (t=0 for still, animated for video)
//
// Both use IDENTICAL math to ensure Preview matches Export exactly.
// Algorithm: Rec.709 luma → smoothstep mask → multiplicative boost

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// MARK: - Core Algorithm (shared logic)
// Computes the luma pulse effect on a single pixel
// This is the "source of truth" algorithm used by both stitchable and compute versions

/// Luma pulse core: applies breathing glow to bright areas
/// @param rgb Input color (sRGB space)
/// @param amount Pulse strength (typically sin(time * speed) * intensity)
/// @param threshold Brightness cutoff (0.0-1.0, higher = only brightest areas)
/// @return Boosted color with glow applied
inline half3 lumaPulseCore(half3 rgb, half amount, half threshold) {
    // Perceptual luminance (Rec.709)
    half luma = dot(rgb, half3(0.2126h, 0.7152h, 0.0722h));

    // Normalized ramp from threshold to max brightness
    half denominator = max(half(1.0) - threshold, half(0.0001));
    half t = clamp((luma - threshold) / denominator, half(0.0), half(1.0));
    
    // Smoothstep (Hermite interpolation) for soft transition
    half mask = t * t * (half(3.0) - half(2.0) * t);
    
    // Multiplicative pulse (boosts based on existing brightness)
    half pulse = amount * luma * mask;
    
    // Additive blend, clamped to prevent overflow
    return min(rgb + rgb * pulse, half3(1.0h));
}

// MARK: - SwiftUI Stitchable Shader (Preview)
// Used via: Image(...).colorEffect(ShaderLibrary.lumaPulse(.float(intensity), .float(speed), .float(threshold), .float(time)))

/// Animated luma pulse effect
/// @param position Pixel position (unused, required by colorEffect)
/// @param color Input pixel color
/// @param intensity Effect strength (0.0-2.0)
/// @param speed Animation speed multiplier (0.1-3.0)
/// @param threshold Brightness cutoff (0.0-1.0, higher = only brightest areas)
/// @param time Animation time (for breathing animation)
[[ stitchable ]] half4 lumaPulse(float2 position, half4 color, float intensity, float speed, float threshold, float time) {
    // Calculate breathing amount using speed parameter (oscillates 0.0 to 1.0)
    float breathAmount = sin(time * speed) * 0.5 + 0.5;
    float amount = intensity * breathAmount;

    half3 boosted = lumaPulseCore(color.rgb, half(amount), half(threshold));
    return half4(boosted, color.a);
}

// MARK: - SwiftUI Layer Effect (Chroma Shift)
// Used via: Image(...).layerEffect(ShaderLibrary.chromaShiftLayer(.float2(offset)), maxSampleOffset: ...))

[[ stitchable ]] half4 chromaShiftLayer(float2 position, SwiftUI::Layer layer, float2 offset) {
    half4 red = layer.sample(position - offset);
    half4 green = layer.sample(position);
    half4 blue = layer.sample(position + offset);
    return half4(red.r, green.g, blue.b, green.a);
}

// MARK: - VHS Noise Effect  
// Used via: .colorEffect(ShaderLibrary.vhsNoise(.float(intensity), .float(time)))

// Simple hash for noise generation
inline float vhsHash(float2 p, float seed) {
    float3 p3 = fract(float3(p.x, p.y, p.x + p.y) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33 + seed);
    return fract((p3.x + p3.y) * p3.z);
}

[[ stitchable ]] half4 vhsNoise(float2 position, half4 color, float intensity, float time) {
    // Generate animated noise
    float noise = vhsHash(position * 0.01, time * 10.0);
    
    // Create horizontal bands of noise (VHS-style)
    float bandNoise = vhsHash(float2(floor(position.y / 8.0), time), time);
    float band = step(0.95 - intensity * 0.3, bandNoise);
    
    // Combine noises
    float combinedNoise = mix(noise, band, 0.5) * intensity * 0.15;
    
    // Add noise to color
    half3 noisy = color.rgb + half(combinedNoise - intensity * 0.075);
    
    return half4(clamp(noisy, half3(0.0), half3(1.0)), color.a);
}

// MARK: - Vignette Effect
// Used via: .colorEffect(ShaderLibrary.vignetteEffect(.float(intensity), .float2(size)))

[[ stitchable ]] half4 vignetteEffect(float2 position, half4 color, float intensity, float2 size) {
    // Normalize coordinates
    float2 uv = position / size;
    float2 centered = uv * 2.0 - 1.0;
    
    // Calculate distance from center
    float dist = length(centered);
    
    // Smooth vignette falloff
    float vignette = smoothstep(1.2, 0.5, dist);
    vignette = mix(1.0, vignette, intensity);
    
    return half4(color.rgb * half(vignette), color.a);
}

// MARK: - Film Grain Effect
// Used via: .colorEffect(ShaderLibrary.filmGrain(.float(amount), .float(time)))

[[ stitchable ]] half4 filmGrain(float2 position, half4 color, float amount, float time) {
    // Generate random noise
    float noise = vhsHash(position, time * 100.0);
    
    // Convert to signed noise (-0.5 to 0.5)
    float grain = (noise - 0.5) * amount * 0.3;
    
    // Add grain to all channels
    half3 grainy = color.rgb + half(grain);
    
    return half4(clamp(grainy, half3(0.0), half3(1.0)), color.a);
}

// MARK: - Glitch Horizontal Shift
// Used via: .distortionEffect(ShaderLibrary.glitchShift(.float(intensity), .float(time), .float2(size)), maxSampleOffset: ...)

[[ stitchable ]] float2 glitchShift(float2 position, float intensity, float time, float2 size) {
    // Create random horizontal bands
    float band = floor(position.y / 8.0);
    float random = vhsHash(float2(band, floor(time * 10.0)), time);
    
    // Only shift some bands
    float shift = 0.0;
    if (random > 0.9 - intensity * 0.3) {
        shift = (vhsHash(float2(band * 7.1, time), 0.0) - 0.5) * intensity * 50.0;
    }
    
    return float2(position.x + shift, position.y);
}


// NOTE: Compute kernel version (lumaBreathingKernel_v4) is in ImageProcessing/Shaders.metal
// It uses the same algorithm as lumaPulseCore for consistency.
