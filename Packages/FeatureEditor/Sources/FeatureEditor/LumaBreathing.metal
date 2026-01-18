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
// Used via: Image(...).colorEffect(ShaderLibrary.lumaPulse(.float(intensity), .float(threshold), .float(time)))

/// Animated luma pulse effect
/// @param position Pixel position (unused, required by colorEffect)
/// @param color Input pixel color
/// @param intensity Effect strength (0.0-1.0)
/// @param threshold Brightness cutoff (0.0-1.0, higher = only brightest areas)
/// @param time Animation time (for breathing animation)
[[ stitchable ]] half4 lumaPulse(float2 position, half4 color, float intensity, float threshold, float time) {
    // Calculate breathing amount (oscillates 0.0 to 1.0)
    float breathAmount = sin(time * 2.0) * 0.5 + 0.5;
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

// MARK: - CRT Scanlines Effect
// Used via: .colorEffect(ShaderLibrary.crtScanlines(.float(intensity), .float(lineWidth), .float(time)))

[[ stitchable ]] half4 crtScanlines(float2 position, half4 color, float intensity, float lineWidth, float time) {
    // Animated scanline position
    float scanY = position.y + time * 50.0;
    
    // Create scanline pattern
    float line = fmod(scanY, lineWidth * 2.0);
    float scanline = step(lineWidth, line);
    
    // Darken every other line
    half darken = half(mix(1.0 - intensity * 0.5, 1.0, scanline));
    
    return half4(color.rgb * darken, color.a);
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

// MARK: - CRT Curvature (Barrel Distortion)
// Used via: .distortionEffect(ShaderLibrary.crtCurvature(.float(amount), .float2(size)), maxSampleOffset: ...)

[[ stitchable ]] float2 crtCurvature(float2 position, float amount, float2 size) {
    // Normalize to -1..1
    float2 uv = (position / size) * 2.0 - 1.0;
    
    // Apply barrel distortion
    float r2 = dot(uv, uv);
    uv *= (1.0 + amount * r2 * 0.5);
    
    // Convert back to pixel coordinates
    return (uv * 0.5 + 0.5) * size;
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

// MARK: - ═══════════════════════════════════════════════════════════════════
// MARK: - CRT LITE: Unified CRT Simulation (Single Pass)
// MARK: - ═══════════════════════════════════════════════════════════════════
//
// Combines ALL CRT effects in ONE shader pass for maximum performance:
// - Barrel distortion (curved screen)
// - Chromatic aberration (RGB bleed)
// - Animated scanlines (rolling shutter)
// - Corner vignette
//
// Usage: .layerEffect(ShaderLibrary.crtSimulation(.boundingRect, .float(time)), maxSampleOffset: CGSize(width: 10, height: 10))

// Helper: Barrel distortion warp
float2 crtWarpUV(float2 uv, float curvature) {
    // Shift center to (0,0)
    float2 dc = uv - 0.5;
    // Distance from center
    float d = length(dc);
    // Barrel warp: stronger at edges
    float2 warped = dc * (1.0 + curvature * (d * d));
    // Shift back
    return warped + 0.5;
}

// Helper: Corner vignette
float crtVignette(float2 uv, float intensity) {
    float2 d = uv - 0.5;
    return 1.0 - dot(d, d) * intensity;
}

/// Unified CRT simulation - ALL effects in one pass
/// @param position Pixel position
/// @param layer Source layer for sampling
/// @param bounds View bounds (width, height in .zw)
/// @param time Animation time (for rolling scanlines)
/// @param curvature Barrel distortion amount (0.0-0.2 typical)
/// @param scanlineIntensity Scanline darkness (0.0-1.0)
/// @param rgbBleed Chromatic aberration amount (0.0-0.01 typical)
/// @param vignetteIntensity Corner darkening (0.0-2.0)
[[ stitchable ]] half4 crtSimulation(
    float2 position,
    SwiftUI::Layer layer,
    float4 bounds,
    float time,
    float curvature,
    float scanlineIntensity,
    float rgbBleed,
    float vignetteIntensity
) {
    // 1. Normalize coordinates (0.0 ... 1.0)
    float2 uv = position / float2(bounds.z, bounds.w);
    
    // 2. Apply barrel distortion (curved screen)
    float2 warpedUV = crtWarpUV(uv, curvature);
    
    // Out of bounds = black (simulates CRT bezel)
    if (warpedUV.x < 0.0 || warpedUV.x > 1.0 || warpedUV.y < 0.0 || warpedUV.y > 1.0) {
        return half4(0.0h, 0.0h, 0.0h, 1.0h);
    }
    
    // 3. Chromatic aberration (RGB channel shift)
    float2 distFromCenter = warpedUV - 0.5;
    float2 offset = distFromCenter * rgbBleed;
    
    // Convert UV back to pixel coordinates for layer.sample
    float2 pixelR = (warpedUV - offset) * float2(bounds.z, bounds.w);
    float2 pixelG = warpedUV * float2(bounds.z, bounds.w);
    float2 pixelB = (warpedUV + offset) * float2(bounds.z, bounds.w);
    
    half4 colorR = layer.sample(pixelR);
    half4 colorG = layer.sample(pixelG);
    half4 colorB = layer.sample(pixelB);
    
    half4 finalColor = half4(colorR.r, colorG.g, colorB.b, colorG.a);
    
    // 4. Animated scanlines (rolling shutter effect)
    // 800.0 = line density, time * 10.0 = scroll speed
    float scanline = sin((warpedUV.y * 800.0) - (time * 10.0));
    // Map [-1, 1] to [0.9, 1.0] for subtle darkening
    scanline = (1.0 - scanlineIntensity * 0.1) + scanlineIntensity * 0.1 * scanline;
    
    finalColor.rgb *= half(scanline);
    
    // 5. Corner vignette
    half vig = half(crtVignette(warpedUV, vignetteIntensity));
    finalColor.rgb *= vig;
    
    return finalColor;
}

// NOTE: Compute kernel version (lumaBreathingKernel_v4) is in ImageProcessing/Shaders.metal
// It uses the same algorithm as lumaPulseCore for consistency.