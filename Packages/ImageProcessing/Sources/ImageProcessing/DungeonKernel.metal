#include <metal_stdlib>
using namespace metal;

struct VertexIn {
    float2 position [[attribute(0)]];
    float2 uv [[attribute(1)]];
};

struct VertexOut {
    float4 position [[position]];
    float2 uv;
};

struct Settings {
    float data[256];
};

struct FragmentArgs {
    texture2d<float, access::sample> uTexture [[id(0)]];
    texture2d<float, access::sample> uDitherTexture [[id(1)]];
    texture3d<float, access::sample> uPaletteLUT [[id(2)]];
    constant Settings* settings [[id(3)]];
    sampler samp [[id(4)]];
};

constant float kPi = 3.14159265359;

float s(constant Settings &settings, uint idx) {
    return settings.data[idx];
}

float3 paletteColor(constant Settings &settings, uint idx) {
    uint base = 68 + idx * 4;
    return float3(settings.data[base], settings.data[base + 1], settings.data[base + 2]);
}

float hash21(float2 p) {
    return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453123);
}

float noise2d(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float a = hash21(i);
    float b = hash21(i + float2(1.0, 0.0));
    float c = hash21(i + float2(0.0, 1.0));
    float d = hash21(i + float2(1.0, 1.0));
    float2 u = f * f * (3.0 - 2.0 * f);
    return mix(a, b, u.x) + (c - a) * u.y * (1.0 - u.x) + (d - b) * u.x * u.y;
}

vertex VertexOut dungeonVertex(VertexIn in [[stage_in]]) {
    VertexOut out;
    out.position = float4(in.position, 0.0, 1.0);
    out.uv = float2(in.uv.x, 1.0 - in.uv.y);
    return out;
}

float3 mapToPalette(
    float3 color,
    float paletteSize,
    texture3d<float, access::sample> lut,
    sampler samp
) {
    if (paletteSize < 0.5) {
        return color;
    }
    return lut.sample(samp, clamp(color, 0.0, 1.0)).rgb;
}

float3 getAdjustedSample(
    float2 uv,
    texture2d<float, access::sample> tex,
    sampler samp,
    constant Settings &settings
) {
    float chromaticEnabled = s(settings, 17);
    float chromaticOffset = s(settings, 18);
    float3 col;
    if (chromaticEnabled > 0.5) {
        float r = tex.sample(samp, uv + float2(chromaticOffset, 0.0)).r;
        float g = tex.sample(samp, uv).g;
        float b = tex.sample(samp, uv - float2(chromaticOffset, 0.0)).b;
        col = float3(r, g, b);
    } else {
        col = tex.sample(samp, uv).rgb;
    }

    float brightness = s(settings, 7);
    float contrast = s(settings, 8);
    float saturation = s(settings, 9);
    col *= brightness;
    col = (col - 0.5) * contrast + 0.5;

    float luma = dot(col, float3(0.299, 0.587, 0.114));
    col = mix(float3(luma), col, saturation);

    float solarizeAmount = s(settings, 65);
    if (solarizeAmount > 0.0) {
        float3 solar = 4.0 * col * (1.0 - col);
        col = mix(col, solar, solarizeAmount);
    }

    float negativeEnabled = s(settings, 64);
    if (negativeEnabled > 0.5) {
        col = 1.0 - col;
    }

    return col;
}

float4 dungeonFragmentImpl(
    VertexOut in,
    texture2d<float, access::sample> uTexture,
    texture2d<float, access::sample> uDitherTexture,
    texture3d<float, access::sample> uPaletteLUT,
    constant Settings &settings,
    sampler samp
) {
    float2 uv = in.uv;
    float2 res = max(float2(s(settings, 0), s(settings, 1)), float2(1.0));
    float time = s(settings, 2);
    float pSize = max(s(settings, 6), 1.0);

    float scanlineGlitchEnabled = s(settings, 56);
    float scanlineGlitchIntensity = s(settings, 57);
    float scanlineGlitchFrequency = s(settings, 58);
    if (scanlineGlitchEnabled > 0.5) {
        float lineId = floor(uv.y * res.y / pSize);
        float timeStep = floor(time * scanlineGlitchFrequency);
        float lineChance = hash21(float2(lineId, timeStep));
        if (lineChance < scanlineGlitchIntensity) {
            uv.x += (hash21(float2(lineId, time)) - 0.5) * scanlineGlitchIntensity * 0.15;
        }
    }

    float jitterEnabled = s(settings, 34);
    float jitterIntensity = s(settings, 35);
    if (jitterEnabled > 0.5) {
        float microJitter = (hash21(float2(time, 0.0)) - 0.5) * jitterIntensity * 0.004;
        float macroJitter = (hash21(float2(floor(time * 4.0), 1.0)) - 0.5) * jitterIntensity * 0.015;
        uv.x += microJitter + macroJitter;
        uv.y += (hash21(float2(time, 2.0)) - 0.5) * jitterIntensity * 0.002;
    }

    float waveEnabled = s(settings, 26) > 0.0 ? 1.0 : 0.0;
    float waveAmplitude = s(settings, 26);
    float waveFrequency = s(settings, 27);
    if (waveEnabled > 0.0001) {
        uv.y += sin((uv.x + time) * waveFrequency * 2.0 * kPi) * waveAmplitude;
    }

    float glitchEnabled = s(settings, 28);
    float glitchIntensity = s(settings, 29);
    if (glitchEnabled > 0.5) {
        float band = floor(uv.y * res.y / max(1.0, pSize * 2.0));
        float glitch = hash21(float2(band, floor(time * 6.0)));
        if (glitch < glitchIntensity) {
            uv.x += (hash21(float2(band, time)) - 0.5) * glitchIntensity * 0.12;
        }
    }

    float warpEnabled = s(settings, 48);
    float warpAmount = s(settings, 49);
    if (warpEnabled > 0.5) {
        float2 center = uv - 0.5;
        uv = uv + center * dot(center, center) * warpAmount;
    }

    float curvatureEnabled = s(settings, 19);
    float curvatureWarp = s(settings, 20);
    if (curvatureEnabled > 0.5) {
        float2 center = uv - 0.5;
        uv = uv + center * dot(center, center) * curvatureWarp;
    }

    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
        return float4(0.0, 0.0, 0.0, 1.0);
    }

    float2 pixelatedUv = floor(uv * res / pSize) * pSize / res;

    float3 baseColor = getAdjustedSample(pixelatedUv, uTexture, samp, settings);

    float2 texel = 1.0 / res;
    float3 blurColor = (
        getAdjustedSample(pixelatedUv + texel * float2(-1.0, 0.0), uTexture, samp, settings) +
        getAdjustedSample(pixelatedUv + texel * float2(1.0, 0.0), uTexture, samp, settings) +
        getAdjustedSample(pixelatedUv + texel * float2(0.0, -1.0), uTexture, samp, settings) +
        getAdjustedSample(pixelatedUv + texel * float2(0.0, 1.0), uTexture, samp, settings) +
        baseColor
    ) / 5.0;

    float blurEnabled = s(settings, 50);
    float blurStrength = s(settings, 51);
    if (blurEnabled > 0.5) {
        baseColor = mix(baseColor, blurColor, clamp(blurStrength, 0.0, 1.0));
    }

    float detail = s(settings, 10);
    if (detail > 1.0) {
        baseColor = clamp(baseColor + (baseColor - blurColor) * (detail - 1.0), 0.0, 1.0);
    } else if (detail < 1.0) {
        baseColor = mix(blurColor, baseColor, detail);
    }

    float ditherStrength = s(settings, 4);
    float ditherType = s(settings, 5);
    if (ditherStrength > 0.0) {
        float threshold = hash21(uv * res);
        uint2 pixelIdx = uint2(floor(uv * res / max(1.0, pSize)));
        if (ditherType < 0.5) {
            threshold = uDitherTexture.read(pixelIdx % uint2(8, 8)).r;
        } else if (ditherType > 1.5) {
            constexpr float atkinson[16] = {
                0.0, 0.5, 0.125, 0.625,
                0.75, 0.25, 0.875, 0.375,
                0.1875, 0.6875, 0.0625, 0.5625,
                0.9375, 0.4375, 0.8125, 0.3125
            };
            uint idx = (pixelIdx.y % 4) * 4 + (pixelIdx.x % 4);
            threshold = atkinson[idx];
        }
        baseColor = clamp(baseColor + (threshold - 0.5) * ditherStrength, 0.0, 1.0);
    }

    float paletteSize = s(settings, 63);
    float ritualEnabled = s(settings, 60);
    float3 result;

    if (ritualEnabled > 0.5) {
        float luma = dot(baseColor, float3(0.299, 0.587, 0.114));
        float dScale = max(2.0, s(settings, 62));
        uint2 pixelIdx = uint2(floor(uv * res / (pSize * dScale)));
        float dThreshold = uDitherTexture.read(pixelIdx % uint2(8, 8)).r;
        float bitValue = step(dThreshold, luma * (1.0 / max(0.001, s(settings, 61))) * 0.5);
        if (paletteSize > 1.5) {
            float3 dark = paletteColor(settings, 0);
            float3 light = paletteColor(settings, uint(paletteSize - 1.0));
            result = mix(dark, light, bitValue);
        } else {
            result = float3(bitValue);
        }
    } else {
        result = mapToPalette(clamp(baseColor, 0.0, 1.0), paletteSize, uPaletteLUT, samp);
    }

    float scanlinesEnabled = s(settings, 11);
    float scanlineIntensity = s(settings, 12);
    float scanlineThickness = s(settings, 13);
    if (scanlinesEnabled > 0.5) {
        float density = max(scanlineThickness * 2.0, 0.1);
        float scanPos = (uv.y * res.y) / density;
        float scan = abs(fract(scanPos + 0.5) - 0.5) * 2.0;
        scan = pow(scan, 2.0);
        result *= mix(1.0, scan, scanlineIntensity);
    }

    float vignetteEnabled = s(settings, 14);
    float vignetteIntensity = s(settings, 15);
    float vignetteRoundness = s(settings, 16);
    if (vignetteEnabled > 0.5) {
        float dist = distance(uv, float2(0.5, 0.5));
        float vignette = smoothstep(vignetteRoundness, 0.9, dist);
        result *= mix(1.0, 1.0 - vignetteIntensity, vignette);
    }

    float tintEnabled = s(settings, 30);
    if (tintEnabled > 0.5) {
        result *= float3(s(settings, 31), s(settings, 32), s(settings, 33));
    }

    float sepiaEnabled = s(settings, 41);
    float sepiaIntensity = s(settings, 42);
    if (sepiaEnabled > 0.5) {
        float3 sepia = float3(
            dot(result, float3(0.393, 0.769, 0.189)),
            dot(result, float3(0.349, 0.686, 0.168)),
            dot(result, float3(0.272, 0.534, 0.131))
        );
        result = mix(result, sepia, sepiaIntensity);
    }

    float gridEnabled = s(settings, 43);
    float gridSize = max(1.0, s(settings, 44));
    float gridOpacity = s(settings, 45);
    if (gridEnabled > 0.5) {
        float2 grid = abs(fract((uv * res) / gridSize) - 0.5);
        float line = step(min(grid.x, grid.y), 0.02);
        result = mix(result, result * (1.0 - gridOpacity), line);
    }

    float beamsEnabled = s(settings, 46);
    float beamsIntensity = s(settings, 47);
    if (beamsEnabled > 0.5) {
        float beam = sin(uv.y * res.y * 0.05 + time * 2.0) * 0.5 + 0.5;
        result += beam * beamsIntensity;
    }

    float bloomEnabled = s(settings, 36);
    float bloomIntensity = s(settings, 37);
    float bloomThreshold = s(settings, 38);
    if (bloomEnabled > 0.5) {
        float lum = dot(result, float3(0.299, 0.587, 0.114));
        float bloom = max(0.0, lum - bloomThreshold) * bloomIntensity;
        result += bloom;
    }

    float dotEnabled = s(settings, 39);
    float dotScale = s(settings, 40);
    if (dotEnabled > 0.5) {
        float dots = sin(uv.x * res.x * dotScale) * sin(uv.y * res.y * dotScale);
        float mask = smoothstep(0.2, 0.8, dots * 0.5 + 0.5);
        result *= mask;
    }

    float breathingEnabled = s(settings, 52);
    float breathingSpeed = s(settings, 53);
    float breathingIntensity = s(settings, 54);
    if (breathingEnabled > 0.5) {
        float wave = sin(time * breathingSpeed) * 0.5 + 0.5;
        result += result * wave * breathingIntensity;
    }

    float grainEnabled = s(settings, 21);
    float grainIntensity = s(settings, 22);
    if (grainEnabled > 0.5) {
        float grain = (hash21(uv + fract(time)) - 0.5) * grainIntensity;
        result += grain;
    }

    float noiseEnabled = s(settings, 23);
    float noiseIntensity = s(settings, 24);
    if (noiseEnabled > 0.5) {
        float n = (noise2d(uv * res + time) - 0.5) * noiseIntensity;
        result += n;
    }

    return float4(clamp(result, 0.0, 1.0), 1.0);
}

fragment float4 dungeonFragment(
    VertexOut in [[stage_in]],
    texture2d<float, access::sample> uTexture [[texture(0)]],
    texture2d<float, access::sample> uDitherTexture [[texture(1)]],
    texture3d<float, access::sample> uPaletteLUT [[texture(2)]],
    constant Settings &settings [[buffer(0)]],
    sampler samp [[sampler(0)]]
) {
    return dungeonFragmentImpl(in, uTexture, uDitherTexture, uPaletteLUT, settings, samp);
}

fragment float4 dungeonFragmentArgs(
    VertexOut in [[stage_in]],
    constant FragmentArgs &args [[buffer(0)]]
) {
    return dungeonFragmentImpl(
        in,
        args.uTexture,
        args.uDitherTexture,
        args.uPaletteLUT,
        *args.settings,
        args.samp
    );
}

kernel void buildPaletteLUT(
    texture3d<float, access::write> outTexture [[texture(0)]],
    constant float3 *paletteColors [[buffer(0)]],
    constant uint &paletteCount [[buffer(1)]],
    uint3 gid [[thread_position_in_grid]]
) {
    const uint width = outTexture.get_width();
    const uint height = outTexture.get_height();
    const uint depth = outTexture.get_depth();
    if (gid.x >= width || gid.y >= height || gid.z >= depth) {
        return;
    }

    float3 color = float3(gid) / float3(max(1u, width - 1), max(1u, height - 1), max(1u, depth - 1));
    float3 closest = color;

    if (paletteCount > 0) {
        float minDist = 1e9;
        for (uint i = 0; i < paletteCount; i++) {
            float3 p = paletteColors[i];
            float dist = dot(color - p, color - p);
            if (dist < minDist) {
                minDist = dist;
                closest = p;
            }
        }
    }

    outTexture.write(float4(closest, 1.0), gid);
}
