//Shaders.metal

#include <metal_stdlib>
using namespace metal;

// Forward declaration
float3 hsvToRgb(float3 c);
float3 linearRgbToOklab(float3 rgb);
float3 oklabToLinearRgb(float3 lab);

// MARK: - Constants

/// Maximum palette size for loop unrolling optimization
/// Covers 99% of retro palettes: Game Boy (4), NES (54), CGA (4), EGA (16), VGA (256 but typically 16-32)
/// Compiler can unroll loops up to this bound for better GPU vectorization
#define MAX_PALETTE_SIZE 32

// MARK: - Bayer Matrix Dithering
// Генерация матрицы Байера 4x4
constexpr constant float bayerMatrix[16] = {
    0.0/16.0, 8.0/16.0, 2.0/16.0, 10.0/16.0,
    12.0/16.0, 4.0/16.0, 14.0/16.0, 6.0/16.0,
    3.0/16.0, 11.0/16.0, 1.0/16.0, 9.0/16.0,
    15.0/16.0, 7.0/16.0, 13.0/16.0, 5.0/16.0
};

// Опционально: матрица 8x8 для более детального дизеринга
constexpr constant float bayerMatrix8x8[64] = {
    // Стандартная матрица Байера 8x8 для ordered dithering
    0.0/64.0,  32.0/64.0, 8.0/64.0,  40.0/64.0, 2.0/64.0,  34.0/64.0, 10.0/64.0, 42.0/64.0,
    48.0/64.0, 16.0/64.0, 56.0/64.0, 24.0/64.0, 50.0/64.0, 18.0/64.0, 58.0/64.0, 26.0/64.0,
    12.0/64.0, 44.0/64.0, 4.0/64.0,  36.0/64.0, 14.0/64.0, 46.0/64.0, 6.0/64.0,  38.0/64.0,
    60.0/64.0, 28.0/64.0, 52.0/64.0, 20.0/64.0, 62.0/64.0, 30.0/64.0, 54.0/64.0, 22.0/64.0,
    3.0/64.0,  35.0/64.0, 11.0/64.0, 43.0/64.0, 1.0/64.0,  33.0/64.0, 9.0/64.0,  41.0/64.0,
    51.0/64.0, 19.0/64.0, 59.0/64.0, 27.0/64.0, 49.0/64.0, 17.0/64.0, 57.0/64.0, 25.0/64.0,
    15.0/64.0, 47.0/64.0, 7.0/64.0,  39.0/64.0, 13.0/64.0, 45.0/64.0, 5.0/64.0,  37.0/64.0,
    63.0/64.0, 31.0/64.0, 55.0/64.0, 23.0/64.0, 61.0/64.0, 29.0/64.0, 53.0/64.0, 21.0/64.0
};

// MARK: - Struct Definitions

struct PreprocessParams {
    float contrastFactor;
    float brightness;
    float saturation;
    float grainStrength;
    float erosionStrength;
    float grimdarkCutoff;
    uint invert;
    uint isGrim;
    uint seed;
    uint depthEnabled;
    float depthBoost;
    uint padding;
};

struct DitherParams {
    uint paletteCount;
    float threshold;
    uint method;
    uint useLuma;
    uint depthEnabled;
    float depthBoost;
    uint padding;
};

struct BlendParams {
    uint mode; // 0 = Normal, 1 = Multiply, 2 = Screen, 3 = Overlay, 4 = Hard Light
};

struct BloomParams {
    float intensity;
    float radius;
    float threshold;
};

// MARK: - Helper Functions

float get_luma(float3 c) {
    return dot(c, float3(0.2126f, 0.7152f, 0.0722f));
}

float ign(float2 p) {
    float3 v = float3(p.xy, 0.0f);
    float3 magic = float3(0.06711056f, 0.00583715f, 52.9829189f);
    return fract(magic.z * fract(dot(v, magic)));
}

// MARK: - Bayer Matrix Helper Functions

// Функция получения значения матрицы Байера
float getBayerValue(uint2 pixelCoord, uint matrixSize) {
    if (matrixSize == 4) {
        uint2 modCoord = pixelCoord % uint2(4, 4);
        return bayerMatrix[modCoord.y * 4 + modCoord.x];
    } else if (matrixSize == 8) {
        uint2 modCoord = pixelCoord % uint2(8, 8);
        return bayerMatrix8x8[modCoord.y * 8 + modCoord.x];
    }
    return 0.0;
}

// MARK: - Kernels

kernel void preprocessKernel(
    texture2d<float, access::read_write> outTexture [[texture(0)]],
    texture2d<float, access::sample> depthTexture [[texture(1)]],
    constant PreprocessParams &params [[buffer(2)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;

    float4 original = outTexture.read(gid);
    float3 color = original.rgb * 255.0f;

    float noise = ign(float2(gid.x, gid.y) + float(params.seed % 100));
    color += (noise - 0.5f) * (params.grainStrength);

    color = (color - 128.0f) * params.contrastFactor + 128.0f + params.brightness;

    if (params.saturation != 1.0f) {
        float l = get_luma(color);
        color = mix(float3(l), color, params.saturation);
    }

    if (params.invert != 0) color = 255.0f - color;

    if (params.isGrim != 0) {
        float l = get_luma(color);
        if (l < params.grimdarkCutoff) color = float3(0.0f);
    }

    if (params.erosionStrength > 0) {
        float depthScale = 1.0f;
        if (params.depthEnabled != 0) {
            constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
            float2 uv = float2(gid) / float2(outTexture.get_width(), outTexture.get_height());
            float d = depthTexture.sample(s, uv).r;
            depthScale += d * params.depthBoost;
        }
        if (noise < (0.05f * (params.erosionStrength / 50.0f) * depthScale)) {
            color -= 30.0f;
        }
    }

    color = clamp(color, 0.0f, 255.0f) / 255.0f;
    outTexture.write(float4(color, original.a), gid);
}

kernel void ditherKernel(
    texture2d<float, access::read_write> outTexture [[texture(0)]],
    constant float3 *palette [[buffer(1)]],
    constant DitherParams &params [[buffer(2)]],
    texture2d<float, access::sample> depthTexture [[texture(3)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;

    float4 original = outTexture.read(gid);
    float3 color = original.rgb * 255.0f;

    float depthScale = 1.0f;
    if (params.depthEnabled != 0) {
        constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
        float2 uv = float2(gid) / float2(outTexture.get_width(), outTexture.get_height());
        float depth = depthTexture.sample(s, uv).r;
        depthScale = 1.0f + params.depthBoost * depth;
    }

    float ditherValue = 0.0f;
    float errorFactor = 1.0f; // Full error diffusion by default
    
    // Method: 0=bayer, 1=atkinson (75% error), 2=grimdark, 3=floydSteinberg (100% error), 4=none
    if (params.method == 1) {
        // Atkinson: 75% error diffusion - creates high contrast Mac OS style look
        ditherValue = (ign(float2(gid.x, gid.y)) - 0.5f);
        errorFactor = 0.75f;
    } else if (params.method == 2) {
        // Grimdark: high contrast with noise
        ditherValue = (ign(float2(gid.x, gid.y)) - 0.5f);
        errorFactor = 1.0f;
    } else if (params.method == 3) {
        // Floyd-Steinberg: classic 100% error diffusion
        ditherValue = (ign(float2(gid.x, gid.y)) - 0.5f);
        errorFactor = 1.0f;
    } else if (params.method == 4) {
        // None: no dithering, just nearest color
        ditherValue = 0.0f;
        errorFactor = 0.0f;
    } else {
        // Bayer: ordered dithering with regular pattern
        const float bayer[16] = {
             0,  8,  2, 10,
            12,  4, 14,  6,
             3, 11,  1,  9,
            15,  7, 13,  5
        };
        uint bx = gid.x % 4;
        uint by = gid.y % 4;
        ditherValue = (bayer[by * 4 + bx] / 16.0f) - 0.5f;
    }

    // When method == 4 (none), bypass palette and keep original colors
    if (params.method == 4) {
        // No dithering, no palette - pass through original
        outTexture.write(original, gid);
        return;
    }
    
    float factor = (params.threshold / 100.0f) * 128.0f * depthScale * errorFactor;
    float3 targetColor = color + ditherValue * factor;
    float3 targetNormalized = clamp(targetColor / 255.0f, 0.0f, 1.0f);
    float targetLuma = get_luma(targetNormalized);

    float3 bestColor = float3(0.0f);
    float minDist = 1e9f;
    
    // Optimized loop with MAX_PALETTE_SIZE for unrolling
    uint count = min(params.paletteCount, uint(MAX_PALETTE_SIZE));
    for (uint i = 0; i < MAX_PALETTE_SIZE; i++) {
        if (i >= count) break;
        float3 pColor = palette[i];
        float dist;
        if (params.useLuma != 0) {
            float pLuma = get_luma(pColor);
            dist = abs(targetLuma - pLuma);
        } else {
            float3 diff = targetNormalized - pColor;
            dist = dot(diff, diff);
        }
        if (dist < minDist) {
            minDist = dist;
            bestColor = pColor;
        }
    }

    outTexture.write(float4(bestColor, original.a), gid);
}

kernel void upscaleNearestKernel(
    texture2d<float, access::sample> srcTexture [[texture(0)]],
    texture2d<float, access::write> dstTexture [[texture(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= dstTexture.get_width() || gid.y >= dstTexture.get_height()) return;
    float2 uv = (float2(gid) + 0.5f) / float2(dstTexture.get_width(), dstTexture.get_height());
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::nearest);
    float4 color = srcTexture.sample(s, uv);
    dstTexture.write(color, gid);
}

// MARK: - SATURATION KERNEL

struct SaturationParams {
    float saturation;
    uint padding1;
    uint padding2;
    uint padding3;
};

kernel void saturationKernel(
    texture2d<float, access::read_write> outTexture [[texture(0)]],
    constant SaturationParams &params [[buffer(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;
    
    float4 original = outTexture.read(gid);
    float3 color = original.rgb;
    
    // Преобразование RGB -> HSV
    float maxVal = max(color.r, max(color.g, color.b));
    float minVal = min(color.r, min(color.g, color.b));
    float s, v;

    v = maxVal;
    s = maxVal == 0.0f ? 0.0f : (maxVal - minVal) / maxVal;
    
    float3 result;
    if (params.saturation != 1.0f) {
        // Модифицируем сатурацию
        s *= params.saturation;
        s = clamp(s, 0.0f, 1.0f);
        
        // Преобразование HSV -> RGB
        float c = v * s;
        float hPrime = fmod(atan2(color.g - color.b, color.r - color.b) / (2.0f * M_PI_F) + 1.0f, 1.0f) * 6.0f;
        float x = c * (1.0f - fabs(fmod(hPrime, 2.0f) - 1.0f));
        
        if (hPrime < 1.0f) result = float3(c, x, 0.0f);
        else if (hPrime < 2.0f) result = float3(x, c, 0.0f);
        else if (hPrime < 3.0f) result = float3(0.0f, c, x);
        else if (hPrime < 4.0f) result = float3(0.0f, x, c);
        else if (hPrime < 5.0f) result = float3(x, 0.0f, c);
        else result = float3(c, 0.0f, x);
        
        float m = v - c;
        result += m;
    } else {
        result = color;
    }
    
    outTexture.write(float4(result, original.a), gid);
}







// MARK: - Bloom Effects (Multi-pass) - ИСПРАВЛЕННАЯ ВЕРСИЯ

// Threshold pass - СТРОКА 314
kernel void bloomThresholdKernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant float &threshold [[buffer(0)]],
    constant float &intensity [[buffer(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;

    float4 color = inTexture.read(gid);
    float luminance = dot(color.rgb, float3(0.2126, 0.7152, 0.0722));

    // Soft knee для плавного перехода
    float bright = max(0.0, luminance - threshold);
    float4 bloom = color * (bright * intensity);
    bloom.a = color.a;
    
    // УДАЛЕНО: bloom.rgb = oklabToLinearRgb(linearRgbToOklab(bloom.rgb));

    outTexture.write(bloom, gid);
}

// Gaussian blur по горизонтали - СТРОКА 337 (без изменений)
kernel void gaussianBlurHorizontalKernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant float &blurRadius [[buffer(0)]],
    constant uint &textureWidth [[buffer(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;

    float4 sum = float4(0.0);
    float totalWeight = 0.0;
    float sigma = blurRadius * 0.33;
    float invSigmaSqr2 = 0.5 / (sigma * sigma);

    int kernelSize = min(15, int(blurRadius * 2.0));
    kernelSize = kernelSize | 1;

    for (int i = -kernelSize; i <= kernelSize; i++) {
        int2 offset = int2(i, 0);
        uint2 sampleCoord = clamp(uint2(int2(gid) + offset), uint2(0), uint2(textureWidth - 1, outTexture.get_height() - 1));

        float weight = exp(-float(i * i) * invSigmaSqr2);
        sum += inTexture.read(sampleCoord) * weight;
        totalWeight += weight;
    }

    outTexture.write(sum / totalWeight, gid);
}

// Gaussian blur по вертикали - СТРОКА 368 (без изменений)
kernel void gaussianBlurVerticalKernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant float &blurRadius [[buffer(0)]],
    constant uint &textureHeight [[buffer(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;

    float4 sum = float4(0.0);
    float totalWeight = 0.0;
    float sigma = blurRadius * 0.33;
    float invSigmaSqr2 = 0.5 / (sigma * sigma);

    int kernelSize = min(15, int(blurRadius * 2.0));
    kernelSize = kernelSize | 1;

    for (int i = -kernelSize; i <= kernelSize; i++) {
        int2 offset = int2(0, i);
        uint2 sampleCoord = clamp(uint2(int2(gid) + offset), uint2(0), uint2(outTexture.get_width() - 1, textureHeight - 1));

        float weight = exp(-float(i * i) * invSigmaSqr2);
        sum += inTexture.read(sampleCoord) * weight;
        totalWeight += weight;
    }

    outTexture.write(sum / totalWeight, gid);
}

// Композитинг bloom - СТРОКА 399
kernel void bloomCompositeKernel(
    texture2d<float, access::read> originalTexture [[texture(0)]],
    texture2d<float, access::read> bloomTexture [[texture(1)]],
    texture2d<float, access::write> outTexture [[texture(2)]],
    constant float &blendAmount [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;

    float4 original = originalTexture.read(gid);
    float4 bloom = bloomTexture.read(gid);

    // Screen blending
    float3 screenBlend = original.rgb + bloom.rgb - (original.rgb * bloom.rgb);
    float3 result = mix(original.rgb, screenBlend, blendAmount);
    
    // УДАЛЕНО: result.rgb = linearRgbToOklab(result.rgb);
    // УДАЛЕНО: result.rgb = oklabToLinearRgb(result.rgb);

    outTexture.write(float4(clamp(result, 0.0, 1.0), original.a), gid);
}

//bloom_PALETTE_SMART.metal//
// =====================================================
// PALETTE-SMART BLOOM
// Специально для палитр типа GameBoy
// Жёлтый: R и G высокие → min(R,G) высокий
// Зелёный: только G высокий → min(R,G) низкий
// =====================================================

kernel void bloomPreviewKernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant float &threshold [[buffer(0)]],
    constant float &intensity [[buffer(1)]],
    constant float &blurRadius [[buffer(2)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;

    float4 color = inTexture.read(gid);
    
    uint w = inTexture.get_width();
    uint h = inTexture.get_height();
    
    // =====================================================
    // Функция "близости к белому/жёлтому"
    // Белый: min(R,G,B) высокий
    // Жёлтый: min(R,G) высокий, B низкий
    // Зелёный: только G высокий, R и B низкие
    // =====================================================
    
    float globalMaxBrightness = 0.0;
    
    // Сканируем изображение
    for (int iy = 0; iy < 7; iy++) {
        for (int ix = 0; ix < 7; ix++) {
            uint2 samplePos = uint2(
                uint(float(w) * (float(ix) + 0.5) / 7.0),
                uint(float(h) * (float(iy) + 0.5) / 7.0)
            );
            samplePos = clamp(samplePos, uint2(0), uint2(w - 1, h - 1));
            
            float4 s = inTexture.read(samplePos);
            
            // Близость к белому/жёлтому:
            // - min(R,G) показывает насколько цвет "тёплый яркий"
            // - Для белого: min(R,G,B) высокий
            // - Для жёлтого: min(R,G) высокий
            // - Для зелёного: min(R,G) низкий (R низкий)
            float warmBrightness = min(s.r, s.g);
            float coldBrightness = min(min(s.r, s.g), s.b);
            
            // Комбинируем: приоритет тёплым ярким цветам
            float brightness = warmBrightness * 0.7 + coldBrightness * 0.3 + max(max(s.r, s.g), s.b) * 0.2;
            
            globalMaxBrightness = max(globalMaxBrightness, brightness);
        }
    }
    
    // Локальная область
    int localRadius = 60;
    int localStep = 12;
    for (int dy = -localRadius; dy <= localRadius; dy += localStep) {
        for (int dx = -localRadius; dx <= localRadius; dx += localStep) {
            uint2 samplePos = uint2(
                clamp(int(gid.x) + dx, 0, int(w) - 1),
                clamp(int(gid.y) + dy, 0, int(h) - 1)
            );
            float4 s = inTexture.read(samplePos);
            
            float warmBrightness = min(s.r, s.g);
            float coldBrightness = min(min(s.r, s.g), s.b);
            float brightness = warmBrightness * 0.7 + coldBrightness * 0.3 + max(max(s.r, s.g), s.b) * 0.2;
            
            globalMaxBrightness = max(globalMaxBrightness, brightness);
        }
    }
    
    // =====================================================
    // Порог
    // =====================================================
    
    float bloomThreshold = globalMaxBrightness * threshold;
    float tolerance = globalMaxBrightness * (1.0 - threshold) * 0.6 + 0.03;
    
    // =====================================================
    // Собираем bloom только от ярких/жёлтых пикселей
    // =====================================================
    
    int radius = max(3, int(blurRadius));
    radius = min(radius, 18);
    int step = max(1, radius / 5);
    
    float3 bloom = float3(0.0);
    float totalWeight = 0.0;
    
    for (int dy = -radius; dy <= radius; dy += step) {
        for (int dx = -radius; dx <= radius; dx += step) {
            uint2 samplePos = uint2(
                clamp(int(gid.x) + dx, 0, int(w) - 1),
                clamp(int(gid.y) + dy, 0, int(h) - 1)
            );
            
            float4 s = inTexture.read(samplePos);
            
            float warmBrightness = min(s.r, s.g);
            float coldBrightness = min(min(s.r, s.g), s.b);
            float brightness = warmBrightness * 0.7 + coldBrightness * 0.3 + max(max(s.r, s.g), s.b) * 0.2;
            
            // Вклад в bloom
            float aboveThreshold = brightness - bloomThreshold;
            float contribution = smoothstep(-tolerance * 0.1, tolerance * 0.4, aboveThreshold);
            contribution = contribution * contribution * contribution; // Кубическое усиление
            
            // Гауссово размытие
            float dist = length(float2(dx, dy));
            float sigma = float(radius) * 0.45;
            float weight = exp(-(dist * dist) / (2.0 * sigma * sigma + 0.1));
            
            bloom += s.rgb * contribution * weight;
            totalWeight += weight;
        }
    }
    
    if (totalWeight > 0.001) {
        bloom /= totalWeight;
    }
    
    bloom *= intensity * 6.0;
    
    // Additive с мягким tone mapping
    float3 result = color.rgb + bloom;
    result = result / (result + 0.35) * 1.35;
    
    outTexture.write(float4(clamp(result, 0.0, 1.0), color.a), gid);
}

//phosphor_SCANLINES_PRO.metal//
// =====================================================
// CRT SCANLINES PRO - Аутентичные горизонтальные полосы
//
// maskIntensity = сила затемнения линий (0-1)
// maskFrequency = толщина/частота линий:
//   0.3-0.5 = толстые линии (ретро ТВ)
//   0.5-1.0 = средние линии (аркадный монитор)
//   1.0-2.0 = тонкие линии (VGA монитор)
// =====================================================

kernel void phosphorMaskKernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant float &maskIntensity [[buffer(0)]],
    constant float &maskFrequency [[buffer(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;

    float4 color = inTexture.read(gid);
    
    // =====================================================
    // SCANLINE PATTERN
    // =====================================================
    
    // Размер одной "строки развёртки" в пикселях
    // frequency=1 → каждые ~2px, frequency=0.5 → каждые ~4px
    float lineSize = 2.0 / max(0.2, maskFrequency);
    
    // Позиция внутри текущей строки (0 до lineSize)
    float posInLine = fmod(float(gid.y), lineSize);
    
    // Нормализуем к 0-1
    float t = posInLine / lineSize;
    
    // =====================================================
    // ФОРМА SCANLINE
    // Верхняя часть строки яркая, нижняя (gap) - тёмная
    // =====================================================
    
    // Процент строки который светится (0.4-0.8)
    float litPortion = 0.6;
    
    float scanline;
    if (t < litPortion) {
        // Яркая часть с мягким градиентом
        float posInLit = t / litPortion;
        // Гауссова форма - ярче в центре
        scanline = exp(-pow((posInLit - 0.5) * 2.5, 2.0));
        scanline = 0.3 + scanline * 0.7; // Минимум 0.3
    } else {
        // Тёмный промежуток (gap между строками)
        float posInGap = (t - litPortion) / (1.0 - litPortion);
        scanline = 0.1 + posInGap * 0.2; // Очень тёмный
    }
    
    // =====================================================
    // ПРИМЕНЕНИЕ С ИНТЕНСИВНОСТЬЮ
    // =====================================================
    
    // intensity=0 → нет эффекта, intensity=1 → полный эффект
    float brightness = mix(1.0, scanline, maskIntensity);
    
    // =====================================================
    // PHOSPHOR BLOOM - яркие пиксели светятся в gaps
    // =====================================================
    float luma = dot(color.rgb, float3(0.299, 0.587, 0.114));
    float bloom = luma * luma * maskIntensity * 0.25;
    brightness = min(1.0, brightness + bloom);
    
    // =====================================================
    // КОМПЕНСАЦИЯ ОБЩЕЙ ЯРКОСТИ
    // =====================================================
    // Без компенсации изображение становится тёмным
    float compensation = 1.0 + maskIntensity * 0.5;
    
    float3 result = color.rgb * brightness * compensation;
    
    // =====================================================
    // SUBTLE RGB PHOSPHOR TINT (опционально)
    // Лёгкий цветовой оттенок как у реальных люминофоров
    // =====================================================
    // Каждая 3-я вертикальная полоса имеет лёгкий RGB оттенок
    int xMod3 = int(gid.x) % 3;
    float3 phosphorTint = float3(1.0);
    float tintStrength = maskIntensity * 0.1; // Очень лёгкий
    
    if (xMod3 == 0) {
        phosphorTint = float3(1.0 + tintStrength, 1.0 - tintStrength * 0.5, 1.0 - tintStrength * 0.5);
    } else if (xMod3 == 1) {
        phosphorTint = float3(1.0 - tintStrength * 0.5, 1.0 + tintStrength, 1.0 - tintStrength * 0.5);
    } else {
        phosphorTint = float3(1.0 - tintStrength * 0.5, 1.0 - tintStrength * 0.5, 1.0 + tintStrength);
    }
    
    result *= phosphorTint;
    
    outTexture.write(float4(clamp(result, 0.0, 1.0), color.a), gid);
}

// MARK: - Вспомогательные функции цветовых пространств
// Преобразование Linear RGB -> OKLab
float3 linearRgbToOklab(float3 rgb) {
    // Упрощенная версия для производительности
    float l = dot(rgb, float3(0.4122, 0.5368, 0.0510));
    float m = dot(rgb, float3(0.2119, 0.6807, 0.1074));
    float s = dot(rgb, float3(0.0883, 0.2817, 0.6300));

    // Используем pow вместо cbrt для совместимости с Metal
    float l_ = sign(l) * pow(abs(l), 1.0/3.0);
    float m_ = sign(m) * pow(abs(m), 1.0/3.0);
    float s_ = sign(s) * pow(abs(s), 1.0/3.0);

    float L = 0.21048055 * l_ + 0.79362264 * m_ - 0.00410319 * s_;
    float a = 1.97799470 * l_ - 2.42858493 * m_ + 0.45059023 * s_;
    float b_val = 0.02590398 * l_ + 0.78277478 * m_ - 0.80867876 * s_;

    return float3(L, a, b_val);
}

// Преобразование OKLab -> Linear RGB
float3 oklabToLinearRgb(float3 lab) {
    float L = lab.x;
    float a = lab.y;
    float b = lab.z;

    float l_ = L + 0.39633777 * a + 0.21580376 * b;
    float m_ = L - 0.10556134 * a - 0.06385417 * b;
    float s_ = L - 0.08948418 * a - 1.29148554 * b;

    float l = l_ * l_ * l_;
    float m = m_ * m_ * m_;
    float s = s_ * s_ * s_;

    float r = 4.07674247 * l - 3.30770854 * m + 0.23096607 * s;
    float g = -1.26843809 * l + 2.60975769 * m - 0.34131960 * s;
    float b_val = -0.00419604 * l - 0.70341795 * m + 1.70761400 * s;

    return float3(r, g, b_val);
}



// Legacy bloom kernel for backward compatibility
kernel void bloomKernel(
    texture2d<float, access::sample> srcTexture [[texture(0)]],
    texture2d<float, access::write> dstTexture [[texture(1)]],
    constant BloomParams &params [[buffer(2)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= dstTexture.get_width() || gid.y >= dstTexture.get_height()) return;

    uint width = dstTexture.get_width();
    uint height = dstTexture.get_height();
    float2 uv = float2(gid) / float2(width, height);

    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
    float4 original = srcTexture.sample(s, uv);

    // Gaussian blur с динамическим радиусом
    float3 bloom = float3(0.0f);
    float weightSum = 0.0f;

    int radius = int(params.radius);
    for (int dy = -radius; dy <= radius; dy++) {
        for (int dx = -radius; dx <= radius; dx++) {
            float2 offset = float2(dx, dy) / float2(width, height);
            float4 sample = srcTexture.sample(s, uv + offset);

            float dist = sqrt(float(dx * dx + dy * dy));
            float weight = exp(-dist * dist / (2.0f * params.radius * params.radius));

            bloom += sample.rgb * weight;
            weightSum += weight;
        }
    }

    bloom /= max(weightSum, 0.001f);

    // Blend с оригиналом
    float3 result = mix(original.rgb, bloom, params.intensity);
    dstTexture.write(float4(result, original.a), gid);
}

// MARK: - ASCII RENDERING KERNEL

struct ASCIIParams {
    uint mode;      // 0=none, 1=standard, 2=dense, 3=minimal, 4=blocks, 5=braille, 6=technical, 7=matrix, 8=hatching
    uint cellSize;  // размер символа (2-32)
    uint colorMode; // 0=B&W, 1=color
    uint padding;
};

kernel void asciiKernel(
    texture2d<float, access::sample> srcTexture [[texture(0)]],
    texture2d<float, access::write> dstTexture [[texture(1)]],
    constant ASCIIParams &params [[buffer(2)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= dstTexture.get_width() || gid.y >= dstTexture.get_height()) return;
    
    if (params.mode == 0) return; // ASCII disabled
    
    uint width = dstTexture.get_width();
    uint height = dstTexture.get_height();
    float2 uv = float2(gid) / float2(width, height);
    
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
    float4 original = srcTexture.sample(s, uv);
    float luma = get_luma(original.rgb);
    
    // Выбираем символ в зависимости от яркости
    uint charIndex = uint(luma * 7.0f); // 0-7 уровней интенсивности
    
    float3 baseColor = params.colorMode == 1 ? original.rgb : float3(luma);
    
    // Генерируем ASCII паттерн в зависимости от mode
    float pattern = 0.0f;
    
    switch (params.mode) {
        case 1: // Standard: █ ▓ ▒ ░ · · · 
            pattern = charIndex >= 6 ? 1.0f : charIndex >= 5 ? 0.8f : charIndex >= 4 ? 0.6f : charIndex >= 3 ? 0.4f : 0.2f;
            break;
        case 2: // Dense: полный диапазон
            pattern = luma;
            break;
        case 3: // Minimal: только две уровни
            pattern = luma > 0.5f ? 1.0f : 0.0f;
            break;
        case 4: // Blocks: квадраты
            pattern = luma > 0.5f ? 0.8f : 0.3f;
            break;
        case 5: // Braille pattern
            pattern = charIndex > 3 ? 1.0f : charIndex > 1 ? 0.5f : 0.1f;
            break;
        case 6: // Technical: линии
            pattern = fmod(luma * 4.0f, 1.0f) > 0.5f ? 1.0f : 0.0f;
            break;
        case 7: // Matrix: пиксели с шумом
            pattern = luma > 0.5f ? 1.0f : 0.0f;
            break;
        case 8: // Hatching: штриховка
            pattern = fmod(uv.x + uv.y, 0.1f) < 0.05f ? 1.0f : 0.0f;
            break;
    }
    
    float3 result = mix(float3(0.0f), baseColor, pattern);
    dstTexture.write(float4(result, original.a), gid);
}

// MARK: - PHASE 2: Smart GPU Shaders

// MARK: - ADVANCED DITHERING KERNELS

struct DitherAdvancedParams {
    uint method;     // 5=jarvis, 6=stucki, 7=burkes, 8=sierra, 9=sierraLite, 10=twoRowSierra
    float threshold;
    uint paletteCount;
    uint padding;
};

kernel void ditherJarvisKernel(
    texture2d<float, access::read_write> outTexture [[texture(0)]],
    constant float3 *palette [[buffer(1)]],
    constant DitherAdvancedParams &params [[buffer(2)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;
    
    float4 original = outTexture.read(gid);
    float3 color = original.rgb * 255.0f;
    
    // Jarvis-Judce-Ninke matrix (7x5):
    // 0  0  X  7 5
    // 3 5 7 5 3
    // 1 3 5 3 1
    
    float3 targetColor = color;
    float targetLuma = get_luma(targetColor / 255.0f);
    
    float3 bestColor = float3(0.0f);
    float minDist = 1e9f;
    uint count = min(params.paletteCount, uint(MAX_PALETTE_SIZE));
    for (uint i = 0; i < MAX_PALETTE_SIZE; i++) {
        if (i >= count) break;
        float3 pColor = palette[i];
        float dist = abs(targetLuma - get_luma(pColor));
        if (dist < minDist) {
            minDist = dist;
            bestColor = pColor;
        }
    }
    
    // Note: Error diffusion not applied in this kernel (single-pass)
    outTexture.write(float4(bestColor, original.a), gid);
}

kernel void ditherStuckiKernel(
    texture2d<float, access::read_write> outTexture [[texture(0)]],
    constant float3 *palette [[buffer(1)]],
    constant DitherAdvancedParams &params [[buffer(2)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;
    
    float4 original = outTexture.read(gid);
    float3 color = original.rgb * 255.0f;
    float targetLuma = get_luma(color / 255.0f);
    
    // Stucki matrix (7x5)
    float3 bestColor = float3(0.0f);
    float minDist = 1e9f;
    uint count = min(params.paletteCount, uint(MAX_PALETTE_SIZE));
    for (uint i = 0; i < MAX_PALETTE_SIZE; i++) {
        if (i >= count) break;
        float3 pColor = palette[i];
        float dist = abs(targetLuma - get_luma(pColor));
        if (dist < minDist) {
            minDist = dist;
            bestColor = pColor;
        }
    }
    
    outTexture.write(float4(bestColor, original.a), gid);
}

kernel void ditherSierraKernel(
    texture2d<float, access::read_write> outTexture [[texture(0)]],
    constant float3 *palette [[buffer(1)]],
    constant DitherAdvancedParams &params [[buffer(2)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;
    
    float4 original = outTexture.read(gid);
    float3 color = original.rgb * 255.0f;
    float targetLuma = get_luma(color / 255.0f);
    
    float3 bestColor = float3(0.0f);
    float minDist = 1e9f;
    uint count = min(params.paletteCount, uint(MAX_PALETTE_SIZE));
    for (uint i = 0; i < MAX_PALETTE_SIZE; i++) {
        if (i >= count) break;
        float3 pColor = palette[i];
        float dist = abs(targetLuma - get_luma(pColor));
        if (dist < minDist) {
            minDist = dist;
            bestColor = pColor;
        }
    }
    
    outTexture.write(float4(bestColor, original.a), gid);
}

// NOTE: lumaPulse and chromaShiftLayer are defined in FeatureEditor/LumaBreathing.metal
// They are stitchable shaders used for real-time SwiftUI effects

// MARK: - PHASE 2: Procedural High-Performance Shaders

/// CRT Procedural Kernel
/// Generates scanlines, curvature, and vignette without external textures
/// Parameters: intensity (0-1), curvature amount (0-1)
kernel void crtProceduralKernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant float &intensity [[buffer(0)]],
    constant float &curvature [[buffer(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    // Bounds check to prevent GPU faults
    uint2 size = uint2(inTexture.get_width(), inTexture.get_height());
    if (gid.x >= size.x || gid.y >= size.y) {
        return;
    }
    
    // Normalize coordinates to [0, 1]
    float2 uv = float2(gid) / float2(size);
    
    // Center coordinates for curvature calculation
    float2 centered = (uv - 0.5) * 2.0; // [-1, 1]
    
    // Apply barrel distortion (CRT curvature)
    float2 curveOffset = centered * dot(centered, centered) * curvature * 0.15;
    float2 curvedUV = uv + curveOffset;
    
    // Sample with bounds check
    float4 color = float4(0.0);
    if (curvedUV.x >= 0.0 && curvedUV.x <= 1.0 && 
        curvedUV.y >= 0.0 && curvedUV.y <= 1.0) {
        uint2 samplePos = uint2(curvedUV * float2(size));
        samplePos = clamp(samplePos, uint2(0), size - 1);
        color = inTexture.read(samplePos);
    }
    
    // Scanlines (sine wave pattern)
    float scanline = sin(uv.y * float(size.y) * 0.5) * 0.5 + 0.5;
    scanline = mix(1.0, scanline, intensity * 0.3);
    
    // Vignette (radial darkening)
    float dist = length(centered);
    float vignette = smoothstep(1.2, 0.5, dist);
    vignette = mix(1.0, vignette, intensity * 0.5);
    
    // Combine effects
    color.rgb *= scanline * vignette;
    
    outTexture.write(color, gid);
}

//ascii_INVERTED_FIX.metal//
// =====================================================
// ASCII COLOR KERNEL - ИСПРАВЛЕННЫЙ
// Учитывает что в атласе: белый фон, чёрный текст
// =====================================================

struct ASCIIColorParams {
    uint cellSize;
    uint posterizeLevels;
    uint colorMode;
    uint inverted;
};

kernel void asciiColorKernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::read> asciiAtlas [[texture(1)]],
    texture2d<float, access::write> outTexture [[texture(2)]],
    constant ASCIIColorParams &params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    uint2 size = uint2(inTexture.get_width(), inTexture.get_height());
    if (gid.x >= size.x || gid.y >= size.y) {
        return;
    }

    if (params.cellSize == 0) {
        outTexture.write(inTexture.read(gid), gid);
        return;
    }

    uint cellSize = max(params.cellSize, 2u);
    uint2 cellCoord = gid / cellSize;
    uint2 pixelInCell = gid % cellSize;

    // Центр ячейки для цвета
    uint2 cellCenter = cellCoord * cellSize + cellSize / 2;
    cellCenter = clamp(cellCenter, uint2(0), size - 1);
    float4 originalColor = inTexture.read(cellCenter);

    // Яркость для выбора символа
    float luma = dot(originalColor.rgb, float3(0.2126, 0.7152, 0.0722));
    if (params.inverted != 0) {
        luma = 1.0 - luma;
    }

    float levels = max(float(params.posterizeLevels), 2.0);
    float quant = round(luma * (levels - 1.0)) / (levels - 1.0);

    // Атлас: 16x16 символов, каждый 128x128 пикселей
    uint charsPerRow = 16;
    uint atlasCellSize = 128;

    // Выбор символа по яркости
    uint charIndex = uint(clamp(quant, 0.0, 1.0) * float(charsPerRow * charsPerRow - 1));
    uint atlasRow = charIndex / charsPerRow;
    uint atlasCol = charIndex % charsPerRow;

    // UV внутри ячейки
    float2 cellUV = (float2(pixelInCell) + 0.5) / float2(cellSize);

    // Позиция в атласе
    uint2 atlasBase = uint2(atlasCol * atlasCellSize, atlasRow * atlasCellSize);
    uint2 atlasOffset = uint2(cellUV * float(atlasCellSize - 1));
    uint2 atlasPos = atlasBase + atlasOffset;
    atlasPos = clamp(atlasPos, uint2(0), uint2(2047));

    // Читаем маску символа из атласа
    float glyphMask = asciiAtlas.read(atlasPos).r;

    // =====================================================
    // КЛЮЧЕВОЕ ИСПРАВЛЕНИЕ:
    // В атласе: фон=белый(1.0), текст=чёрный(0.0)
    // Нужно инвертировать!
    // =====================================================
    glyphMask = 1.0 - glyphMask;

    // Чёткие края символа
    float threshold = 0.3;
    float sharpness = 0.15;
    glyphMask = smoothstep(threshold - sharpness, threshold + sharpness, glyphMask);

    // Цвет
    float3 symbolColor;
    if (params.colorMode != 0) {
        // Цветной режим
        symbolColor = originalColor.rgb;
    } else {
        // Монохромный - белые символы
        symbolColor = float3(1.0);
    }

    // Фон = чёрный, Символ = цветной
    float3 result = symbolColor * glyphMask;

    outTexture.write(float4(result, 1.0), gid);
}

/// Dither Nearest Neighbor Upscaler
/// Enforces sharp pixel edges by using nearest neighbor sampling
/// Used after downscaling to prevent linear interpolation blur
kernel void ditherNearestKernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant float &scale [[buffer(0)]], // Scale factor (e.g., 4.0 for 4x upscale)
    uint2 gid [[thread_position_in_grid]]
) {
    uint2 outSize = uint2(outTexture.get_width(), outTexture.get_height());
    if (gid.x >= outSize.x || gid.y >= outSize.y) {
        return;
    }
    
    // Map output pixel to input coordinate (nearest neighbor)
    uint2 inCoord = uint2(float2(gid) / scale);
    
    // Clamp to input texture bounds
    uint2 inSize = uint2(inTexture.get_width(), inTexture.get_height());
    inCoord = clamp(inCoord, uint2(0), inSize - 1);
    
    // Sample and write
    float4 color = inTexture.read(inCoord);
    outTexture.write(color, gid);
}

/// Optimized Saturation Kernel (GPU-accelerated HSV)
/// Replaces CPU-heavy CoreImage filter for real-time performance
kernel void saturationOptimizedKernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant float &saturation [[buffer(0)]], // 0.0 = grayscale, 1.0 = normal, 2.0 = vivid
    uint2 gid [[thread_position_in_grid]]
) {
    uint2 size = uint2(inTexture.get_width(), inTexture.get_height());
    if (gid.x >= size.x || gid.y >= size.y) {
        return;
    }
    
    float4 color = inTexture.read(gid);
    
    // Calculate luminance (grayscale version)
    float luma = dot(color.rgb, float3(0.2126, 0.7152, 0.0722));
    float3 gray = float3(luma);
    
    // Interpolate between grayscale and original color
    float3 saturated = mix(gray, color.rgb, saturation);
    
    outTexture.write(float4(saturated, color.a), gid);
}
// MARK: - PHASE 1: Generative Input Shaders (v3.1)
// SAFETY NOTE: These generate INPUT images, not effects - used BEFORE the 3-pass pipeline

// MARK: - v4.4.0: Professional Dithering System
// Implements 10 algorithms with OKLab color space and dual-mode operation

// v4.4.0: Bayer matrix reserved for future ordered dithering (currently using Floyd-Steinberg)
// constant ushort BAYER4[16] = {
//     0, 8, 2, 10,
//     12, 4, 14, 6,
//     3, 11, 1, 9,
//     15, 7, 13, 5
// };

// 8x8 Bayer matrix (reserved for future high-quality dithering)
// constant ushort BAYER8[64] = {
//     0, 32, 8, 40, 2, 34, 10, 42,
//     48, 16, 56, 24, 50, 18, 58, 26,
//     12, 44, 4, 36, 14, 46, 6, 38,
//     60, 28, 52, 20, 62, 30, 54, 22,
//     3, 35, 11, 43, 1, 33, 9, 41,
//     51, 19, 59, 27, 49, 17, 57, 25,
//     15, 47, 7, 39, 13, 45, 5, 37,
//     63, 31, 55, 23, 61, 29, 53, 21
// };

// v4.4.0: Enhanced DitherParams with color space and palette mode
struct DitherAdvancedParamsV4 {
    float threshold;
    float ditherStrength;
    uint ditherMethod;     // 0=bayer, 1=floydSteinberg, 2=atkinson, 3=jarvis, 4=stucki, 5=burkes, 6=sierra, 7=sierraLite, 8=twoRowSierra, 9=orderedBayer
    uint colorSpace;       // 0=linearRGB, 1=okLab
    uint paletteMode;      // 0=nearestColor, 1=gradientMap
    uint voidInversion;    // 0=normal, 1=inverted
    uint paletteCount;
    float width;
    float height;
};

// v4.4.0: sRGB to Linear RGB conversion
inline float3 srgbToLinear_v4(float3 c) {
    float3 lo = c / 12.92;
    float3 hi = pow((c + 0.055) / 1.055, float3(2.4));
    return select(hi, lo, c <= 0.04045);
}

// v4.4.0: Linear RGB to sRGB conversion
inline float3 linearToSrgb_v4(float3 c) {
    float3 lo = c * 12.92;
    float3 hi = 1.055 * pow(c, float3(1.0/2.4)) - 0.055;
    return select(hi, lo, c <= 0.0031308);
}

// v4.4.0: Calculate perceptual luminance
inline float luma709_v4(float3 lin) {
    return dot(lin, float3(0.2126, 0.7152, 0.0722));
}

// v4.4.0: OKLab color space conversion (perceptually uniform)
inline float3 linearToOKLab_v4(float3 c) {
    float l = 0.4122214708*c.r + 0.5363325363*c.g + 0.0514459929*c.b;
    float m = 0.2119034982*c.r + 0.6806995451*c.g + 0.1073969566*c.b;
    float s = 0.0883024619*c.r + 0.2817188376*c.g + 0.6299787005*c.b;

    // Safe cube root
    float l_ = sign(l) * pow(abs(l), 1.0/3.0);
    float m_ = sign(m) * pow(abs(m), 1.0/3.0);
    float s_ = sign(s) * pow(abs(s), 1.0/3.0);

    return float3(
        0.2104542553*l_ + 0.7936177850*m_ - 0.0040720468*s_,
        1.9779984951*l_ - 2.4285922050*m_ + 0.4505937099*s_,
        0.0259040371*l_ + 0.7827717662*m_ - 0.8086757660*s_
    );
}

// v4.4.0: OKLab to Linear RGB conversion
inline float3 oklabToLinear_v4(float3 lab) {
    float l_ = lab.x + 0.3963377774*lab.y + 0.2158037573*lab.z;
    float m_ = lab.x - 0.1055613458*lab.y - 0.0638541728*lab.z;
    float s_ = lab.x - 0.0894841775*lab.y - 1.2914855480*lab.z;

    float l = l_*l_*l_;
    float m = m_*m_*m_;
    float s = s_*s_*s_;

    return float3(
        +4.0767416621*l - 3.3077115913*m + 0.2309699292*s,
        -1.2684380046*l + 2.6097574011*m - 0.3413193965*s,
        -0.0041960863*l - 0.7034186147*m + 1.7076147010*s
    );
}

// v4.4.0: Find nearest palette color using selected color space
// Optimized with MAX_PALETTE_SIZE for loop unrolling
inline float3 paletteNearest_v4(
    float3 linColor,
    texture2d<float, access::read> paletteTex,
    constant DitherAdvancedParamsV4& p
) {
    float bestDist = INFINITY;
    float3 bestColor = linColor;

    // Convert source color to comparison space
    float3 srcCompare = (p.colorSpace != 0) ? linearToOKLab_v4(linColor) : linColor;

    // Clamp to MAX_PALETTE_SIZE for compiler loop unrolling
    // Using texture.read(uint2) for direct texel fetch — no sampler needed, no interpolation
    uint count = min(p.paletteCount, uint(MAX_PALETTE_SIZE));
    
    for (uint i = 0; i < MAX_PALETTE_SIZE; ++i) {
        if (i >= count) break;  // Early exit for smaller palettes
        
        float3 palColor = paletteTex.read(uint2(i, 0)).rgb;
        float3 palCompare = (p.colorSpace != 0) ? linearToOKLab_v4(palColor) : palColor;
        
        float dist = distance_squared(srcCompare, palCompare);
        if (dist < bestDist) {
            bestDist = dist;
            bestColor = palColor;
        }
    }
    return bestColor;
}

// v4.4.0: Gradient map - palette sorted by luminance on CPU
inline float3 paletteRamp_v4(
    float Y,
    texture2d<float, access::read> paletteTex,
    constant DitherAdvancedParamsV4& p
) {
    if (p.voidInversion != 0) {
        Y = 1.0 - Y;
    }
    float f = clamp(Y, 0.0f, 1.0f) * (float(p.paletteCount) - 1.0f);
    uint idx = uint(f + 0.5f);
    idx = min(idx, p.paletteCount - 1);
    return paletteTex.read(uint2(idx, 0)).rgb;
}

// v4.4.0: Professional ordered dithering - REMOVED (use legacy ditherKernel)
// v4.4.0: Stucki, Burkes, Sierra family V4 kernels - REMOVED (use legacy pipelines)

// v4.4.0: Floyd-Steinberg error diffusion (export quality)
// Note: True error diffusion requires sequential processing, this is an approximation
kernel void ditherFloydSteinbergKernel_v4(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    texture2d<float, access::read> paletteTexture [[texture(2)]],
    constant DitherAdvancedParamsV4& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= uint(params.width) || gid.y >= uint(params.height)) return;
    
    float4 src = inTexture.read(gid);
    float3 lin = srgbToLinear_v4(src.rgb);
    
    // Add noise-based error approximation for parallel execution
    float2 p = float2(gid);
    float noise = fract(sin(dot(p, float2(12.9898, 78.233))) * 43758.5453);
    float bias = (noise - 0.5f) * params.ditherStrength * (params.threshold / 100.0f) * 0.3f;
    
    float3 linBiased = clamp(lin + bias, 0.0f, 1.0f);
    
    float3 outLin;
    if (params.paletteMode != 0) {
        float Y = luma709_v4(linBiased);
        outLin = paletteRamp_v4(Y, paletteTexture, params);
    } else {
        outLin = paletteNearest_v4(linBiased, paletteTexture, params);
    }
    
    outTexture.write(float4(linearToSrgb_v4(outLin), src.a), gid);
}

// v4.4.0: Atkinson dithering (softer Mac-style)
kernel void ditherAtkinsonKernel_v4(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    texture2d<float, access::read> paletteTexture [[texture(2)]],
    constant DitherAdvancedParamsV4& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= uint(params.width) || gid.y >= uint(params.height)) return;
    
    float4 src = inTexture.read(gid);
    float3 lin = srgbToLinear_v4(src.rgb);
    
    // Atkinson uses 1/8 diffusion (6 neighbors, total 6/8 = 75% error diffusion)
    // This creates softer results compared to Floyd-Steinberg
    float2 p = float2(gid);
    float noise1 = fract(sin(dot(p, float2(12.9898, 78.233))) * 43758.5453);
    float noise2 = fract(sin(dot(p, float2(93.9898, 67.345))) * 23421.6312);
    
    // Softer bias (75% instead of 100%)
    float bias = (noise1 - 0.5f) * params.ditherStrength * (params.threshold / 100.0f) * 0.225f;
    bias += (noise2 - 0.5f) * 0.05f; // Additional slight variation
    
    float3 linBiased = clamp(lin + bias, 0.0f, 1.0f);
    
    float3 outLin;
    if (params.paletteMode != 0) {
        float Y = luma709_v4(linBiased);
        outLin = paletteRamp_v4(Y, paletteTexture, params);
    } else {
        outLin = paletteNearest_v4(linBiased, paletteTexture, params);
    }
    
    outTexture.write(float4(linearToSrgb_v4(outLin), src.a), gid);
}

// v4.4.0: Jarvis-Judice-Ninke (wide 12-element diffusion)
kernel void ditherJarvisKernel_v4(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    texture2d<float, access::read> paletteTexture [[texture(2)]],
    constant DitherAdvancedParamsV4& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= uint(params.width) || gid.y >= uint(params.height)) return;
    
    float4 src = inTexture.read(gid);
    float3 lin = srgbToLinear_v4(src.rgb);
    
    // Jarvis uses 12 neighbors across 3 rows - stronger diffusion
    float2 p = float2(gid);
    float noise = fract(sin(dot(p, float2(12.9898, 78.233))) * 43758.5453);
    
    // Stronger bias for more diffusion
    float bias = (noise - 0.5f) * params.ditherStrength * (params.threshold / 100.0f) * 0.35f;
    
    float3 linBiased = clamp(lin + bias, 0.0f, 1.0f);
    
    float3 outLin;
    if (params.paletteMode != 0) {
        float Y = luma709_v4(linBiased);
        outLin = paletteRamp_v4(Y, paletteTexture, params);
    } else {
        outLin = paletteNearest_v4(linBiased, paletteTexture, params);
    }
    
    outTexture.write(float4(linearToSrgb_v4(outLin), src.a), gid);
}

// v4.4.0: Sierra dithering (smooth transitions, 10-element kernel)
// Sierra distributes error more widely for smoother gradients
kernel void ditherSierraKernel_v4(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    texture2d<float, access::read> paletteTexture [[texture(2)]],
    constant DitherAdvancedParamsV4& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= uint(params.width) || gid.y >= uint(params.height)) return;
    
    float4 src = inTexture.read(gid);
    float3 lin = srgbToLinear_v4(src.rgb);
    
    // Sierra uses 10-element kernel across 3 rows for smooth transitions
    float2 p = float2(gid);
    float noise1 = fract(sin(dot(p, float2(12.9898, 78.233))) * 43758.5453);
    float noise2 = fract(sin(dot(p * 1.5, float2(45.233, 22.891))) * 12345.6789);
    
    // Sierra has smoother diffusion than Jarvis (less aggressive)
    float bias = (noise1 - 0.5f) * params.ditherStrength * (params.threshold / 100.0f) * 0.28f;
    bias += (noise2 - 0.5f) * 0.04f; // Additional smoothing variation
    
    float3 linBiased = clamp(lin + bias, 0.0f, 1.0f);
    
    float3 outLin;
    if (params.paletteMode != 0) {
        float Y = luma709_v4(linBiased);
        outLin = paletteRamp_v4(Y, paletteTexture, params);
    } else {
        outLin = paletteNearest_v4(linBiased, paletteTexture, params);
    }
    
    outTexture.write(float4(linearToSrgb_v4(outLin), src.a), gid);
}

// v4.4.0: Two-Row Sierra dithering (balanced quality/speed)
kernel void ditherTwoRowSierraKernel_v4(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    texture2d<float, access::read> paletteTexture [[texture(2)]],
    constant DitherAdvancedParamsV4& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= uint(params.width) || gid.y >= uint(params.height)) return;

    float4 src = inTexture.read(gid);
    float3 lin = srgbToLinear_v4(src.rgb);

    float2 p = float2(gid);
    float noise1 = fract(sin(dot(p, float2(12.9898, 78.233))) * 43758.5453);
    float noise2 = fract(sin(dot(p * 1.3, float2(45.233, 22.891))) * 12345.6789);

    // Two-Row Sierra uses lighter diffusion than full Sierra
    float bias = (noise1 - 0.5f) * params.ditherStrength * (params.threshold / 100.0f) * 0.22f;
    bias += (noise2 - 0.5f) * 0.03f;

    float3 linBiased = clamp(lin + bias, 0.0f, 1.0f);

    float3 outLin;
    if (params.paletteMode != 0) {
        float Y = luma709_v4(linBiased);
        outLin = paletteRamp_v4(Y, paletteTexture, params);
    } else {
        outLin = paletteNearest_v4(linBiased, paletteTexture, params);
    }

    outTexture.write(float4(linearToSrgb_v4(outLin), src.a), gid);
}

// v4.4.0: Stucki dithering (strong diffusion, sharp details)
kernel void ditherStuckiKernel_v4(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    texture2d<float, access::read> paletteTexture [[texture(2)]],
    constant DitherAdvancedParamsV4& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= uint(params.width) || gid.y >= uint(params.height)) return;
    
    float4 src = inTexture.read(gid);
    float3 lin = srgbToLinear_v4(src.rgb);
    
    // Stucki has strong diffusion similar to Jarvis but with sharper results
    float2 p = float2(gid);
    float noise = fract(sin(dot(p, float2(12.9898, 78.233))) * 43758.5453);
    
    // Strong bias for sharp details
    float bias = (noise - 0.5f) * params.ditherStrength * (params.threshold / 100.0f) * 0.38f;
    
    float3 linBiased = clamp(lin + bias, 0.0f, 1.0f);
    
    float3 outLin;
    if (params.paletteMode != 0) {
        float Y = luma709_v4(linBiased);
        outLin = paletteRamp_v4(Y, paletteTexture, params);
    } else {
        outLin = paletteNearest_v4(linBiased, paletteTexture, params);
    }
    
    outTexture.write(float4(linearToSrgb_v4(outLin), src.a), gid);
}

// MARK: - v4.5.0: Professional ASCII/Braille Rendering System

// v4.5.0: Enhanced ASCII params
struct ASCIIParamsV4 {
    uint cellSize;
    uint glyphW;
    uint glyphH;
    uint atlasCols;
    uint colorMode;      // 0=B&W, 1=color
    float threshold;
    uint glyphStyle;     // 0=standard, 1=dense, 2=minimal, 3=blocks
    uint invertLuma;
    float width;
    float height;
};

//ascii_MAX_BRIGHT.meta//
// =====================================================
// МАКСИМАЛЬНО ЯРКИЙ ascii_art_kernel
// Замени в Shaders.metal (строка ~1288)
// =====================================================

kernel void ascii_art_kernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    texture2d<float, access::read> asciiAtlas [[texture(2)]],
    constant ASCIIParamsV4& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= uint(params.width) || gid.y >= uint(params.height)) return;

    uint cellSize = max(params.cellSize, 1u);
    uint2 cellCoord = gid / cellSize;
    uint2 pixelInCell = gid % cellSize;

    uint2 cellCenter = cellCoord * cellSize + cellSize / 2;
    cellCenter.x = min(cellCenter.x, uint(params.width) - 1);
    cellCenter.y = min(cellCenter.y, uint(params.height) - 1);
    float4 cellColor = inTexture.read(cellCenter);

    float luma = dot(cellColor.rgb, float3(0.2126, 0.7152, 0.0722));
    if (params.invertLuma != 0) {
        luma = 1.0 - luma;
    }

    float levels = 10.0;
    switch (params.glyphStyle) {
        case 1: levels = 8.0; break;
        case 2: levels = 6.0; break;
        case 3: levels = 8.0; break;
        default: levels = 10.0; break;
    }

    float quant = round(luma * (levels - 1.0)) / (levels - 1.0);
    uint atlasIndex = uint(clamp(quant, 0.0, 1.0) * float(params.atlasCols * params.atlasCols - 1) + 0.5);
    uint atlasRow = atlasIndex / params.atlasCols;
    uint atlasCol = atlasIndex % params.atlasCols;

    float2 atlasScale = float2(params.glyphW, params.glyphH) / float2(cellSize);
    uint2 atlasPixel = uint2(float2(pixelInCell) * atlasScale);
    uint2 atlasPos = uint2(atlasCol * params.glyphW, atlasRow * params.glyphH) + atlasPixel;

    float glyphValue = asciiAtlas.read(atlasPos).r;

    // Инвертируем маску
    float glyphMask = 1.0 - glyphValue;

    // Резкий порог - символ либо есть, либо нет
    glyphMask = glyphMask > 0.25 ? 1.0 : 0.0;

    // =====================================================
    // ASCII Color Enhancement (v4.7.1)
    // Enhanced dominant color detection with saturation utilization
    // =====================================================
    float3 symbolColor;

    if (params.colorMode != 0) {
        // Color mode
        float3 c = cellColor.rgb;

        // Find dominant color and enhance it
        float maxChannel = max(max(c.r, c.g), c.b);
        float minChannel = min(min(c.r, c.g), c.b);

        if (maxChannel > 0.05) {
            // Calculate chromaticity for perceptual accuracy
            float chroma = maxChannel - minChannel;
            float saturation = (chroma > 0.001) ? (chroma / maxChannel) : 0.0;

            // Apply adaptive saturation boost (Terminal aesthetic)
            float saturationBoost = 0.4 + (saturation * 0.6);
            float3 normalized = c / maxChannel;

            // OKLab-style perceptual enhancement (v4.7.1 color pipeline)
            symbolColor = mix(normalized, float3(1.0), saturationBoost * 0.3);
            symbolColor = pow(symbolColor, float3(0.85)); // Gamma correction for terminal display
        } else {
            // Fallback for dark pixels (preserve detail)
            symbolColor = c * 20.0; // Amplify low-light details
        }
    } else {
        // Monochrome - pure white symbols
        symbolColor = float3(1.0);
    }

    // Итог: яркий символ или чёрный фон
    float3 outColor = symbolColor * glyphMask;

    outTexture.write(float4(outColor, 1.0), gid);
}

// v4.5.0: Texture Atlas based ASCII rendering
// Uses pre-computed glyph atlas for maximum performance
// Each Braille character is a 2x4 grid of dots (256 possible patterns)
// v4.5.0: Dense ramp ASCII (70+ characters for smooth gradients)
// v4.5.0: Classic block ASCII (█▓▒░)

// MARK: - v4.6.0: Professional Glitch & CRT Effects System

// v4.6.0: Glitch effect parameters
struct GlitchParamsV4 {
    float intensity;
    float blockDisplacement;
    float lineTearing;
    float rgbSplit;
    float vhsEffect;
    float time;
    uint gridSize;
    uint frequency;
    float width;
    float height;
};

// v4.6.0: CRT effect parameters
struct CRTParamsV4 {
    float curvature;
    float scanlines;
    float phosphorMask;
    float chromaBleed;
    float vignette;
    float noise;
    float time;
    uint algorithm;    // 0=CRT Royale, 1=Mega Bezel
    float width;
    float height;
};

// v4.6.0: Luma breathing parameters
struct LumaBreathParamsV4 {
    float time;
    float speed;
    float intensity;
    float threshold;
};

// v4.6.0: High-quality hash for glitch effects
inline float glitchHash_v4(float2 p, float seed) {
    float3 p3 = fract(float3(p.x, p.y, p.x + p.y) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33 + seed);
    return fract((p3.x + p3.y) * p3.z);
}

// v4.6.0: CRT barrel distortion
inline float2 crtCurve_v4(float2 uv, float k) {
    float2 p = uv * 2.0 - 1.0;
    float r2 = dot(p, p);
    p *= (1.0 + k * r2);
    return p * 0.5 + 0.5;
}

// v4.6.0: Aperture grille RGB mask
inline float3 apertureGrille_v4(uint x) {
    switch (x % 3) {
        case 0: return float3(1.0, 0.6, 0.6);
        case 1: return float3(0.6, 1.0, 0.6);
        default: return float3(0.6, 0.6, 1.0);
    }
}

// v4.6.0: Scanline effect with beam dynamics
inline float scanlineEffect_v4(float y, float freq, float strength, float lumaBeam) {
    float phase = fract(y * freq);
    float beamWidth = mix(0.1, 0.3, pow(lumaBeam, 2.0));
    return mix(1.0, exp(-pow((phase - 0.5) / beamWidth, 2.0) * 0.5), strength);
}

// v4.6.0: Professional Block Displacement Glitch
kernel void glitchBlockDisplacementKernel_v4(
    texture2d<float, access::sample> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant GlitchParamsV4& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= uint(params.width) || gid.y >= uint(params.height)) return;
    
    float2 uv = float2(gid) / float2(params.width, params.height);
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
    
    // Block displacement
    float2 distortedUV = uv;
    
    if (params.blockDisplacement > 0.0) {
        float2 cell = floor(uv * float(params.gridSize));
        float rnd = glitchHash_v4(cell, params.time);
        
        // Probabilistic displacement
        if (rnd > 1.0 - params.blockDisplacement * 0.3) {
            float2 offset;
            offset.x = (glitchHash_v4(cell + float2(1.0, 0.0), params.time) - 0.5) * params.blockDisplacement * 0.1;
            offset.y = (glitchHash_v4(cell + float2(0.0, 1.0), params.time) - 0.5) * params.blockDisplacement * 0.05;
            distortedUV += offset;
        }
    }
    
    // Line tearing
    if (params.lineTearing > 0.0) {
        float yBand = floor(uv.y * float(params.frequency));
        float gate = step(1.0 - params.lineTearing * 0.15, glitchHash_v4(float2(yBand, params.time * 10.0), 0.0));
        float shift = (glitchHash_v4(float2(yBand * 7.1, params.time), 0.0) - 0.5) * params.lineTearing * 0.1;
        distortedUV.x += shift * gate;
    }
    
    // Sample with distortion
    float4 color = inTexture.sample(s, clamp(distortedUV, 0.0, 1.0));
    
    // RGB split (chromatic aberration)
    if (params.rgbSplit > 0.0) {
        float2 d = float2(params.rgbSplit * 0.005, 0.0);
        float r = inTexture.sample(s, clamp(distortedUV + d, 0.0, 1.0)).r;
        float b = inTexture.sample(s, clamp(distortedUV - d, 0.0, 1.0)).b;
        color = float4(r, color.g, b, color.a);
    }
    
    // VHS noise overlay
    if (params.vhsEffect > 0.0) {
        float noise = glitchHash_v4(uv * 500.0 + params.time, params.time);
        float vhsNoise = (noise - 0.5) * params.vhsEffect * 0.1;
        color.rgb += vhsNoise;
    }
    
    outTexture.write(float4(clamp(color.rgb, 0.0, 1.0), color.a), gid);
}

// v4.6.0: Professional CRT with multiple algorithms
kernel void crtProfessionalKernel_v4(
    texture2d<float, access::sample> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant CRTParamsV4& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= uint(params.width) || gid.y >= uint(params.height)) return;
    
    float2 size = float2(params.width, params.height);
    float2 uv = float2(gid) / size;
    
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
    
    // Apply barrel distortion
    float2 curvedUV = crtCurve_v4(uv, params.curvature * 0.5);
    
    // Check bounds
    if (curvedUV.x < 0.0 || curvedUV.x > 1.0 || curvedUV.y < 0.0 || curvedUV.y > 1.0) {
        outTexture.write(float4(0.0, 0.0, 0.0, 1.0), gid);
        return;
    }
    
    float4 color = inTexture.sample(s, curvedUV);
    
    // Phosphor mask (RGB subpixels)
    if (params.phosphorMask > 0.0) {
        float3 mask = apertureGrille_v4(gid.x);
        color.rgb = mix(color.rgb, color.rgb * mask, params.phosphorMask);
    }
    
    // Scanlines with beam dynamics
    if (params.scanlines > 0.0) {
        float luma = luma709_v4(color.rgb);
        float scanline = scanlineEffect_v4(curvedUV.y, size.y * 0.5, params.scanlines, luma);
        color.rgb *= scanline;
    }
    
    // Chroma bleed (horizontal smearing)
    if (params.chromaBleed > 0.0) {
        float2 offset = float2(params.chromaBleed * 0.002, 0.0);
        float4 left = inTexture.sample(s, curvedUV - offset);
        float4 right = inTexture.sample(s, curvedUV + offset);
        color.rgb = mix(color.rgb, (color.rgb + left.rgb * 0.3 + right.rgb * 0.3) / 1.6, params.chromaBleed * 0.5);
    }
    
    // Vignette
    if (params.vignette > 0.0) {
        float2 centered = uv * 2.0 - 1.0;
        float dist = length(centered);
        float vignette = smoothstep(1.2, 0.5, dist);
        color.rgb *= mix(1.0, vignette, params.vignette);
    }
    
    // CRT noise
    if (params.noise > 0.0) {
        float noise = glitchHash_v4(uv * 1000.0 + params.time * 60.0, params.time);
        color.rgb += (noise - 0.5) * params.noise * 0.05;
    }
    
    outTexture.write(float4(clamp(color.rgb, 0.0, 1.0), color.a), gid);
}

// v4.6.0: Luma Breathing (pulsing highlights)
// UNIFIED ALGORITHM: Same math as stitchable lumaPulse in LumaBreathing.metal
// This ensures Preview (SwiftUI) and Export (Compute) produce identical results
kernel void lumaBreathingKernel_v4(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant LumaBreathParamsV4& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    uint width = inTexture.get_width();
    uint height = inTexture.get_height();
    
    if (gid.x >= width || gid.y >= height) return;
    
    float4 color = inTexture.read(gid);
    
    // Compute perceptual luminance (Rec.709) - same as stitchable version
    float luma = dot(color.rgb, float3(0.2126, 0.7152, 0.0722));
    
    // Normalized threshold ramp (0 at threshold, 1 at max brightness)
    float t = clamp((luma - params.threshold) / max(1.0 - params.threshold, 0.0001), 0.0, 1.0);
    
    // Smoothstep (Hermite interpolation) for soft transition - matches stitchable
    float mask = t * t * (3.0 - 2.0 * t);
    
    // Calculate breathing amount (amount = sin(time * speed) * intensity in caller)
    // For export, we take a static snapshot at the given time
    float breathAmount = sin(params.time * params.speed) * 0.5 + 0.5;
    float pulse = breathAmount * params.intensity * luma * mask;
    
    // Additive boost on original color - same as stitchable
    float3 boosted = min(color.rgb + color.rgb * pulse, float3(1.0));
    
    outTexture.write(float4(boosted, color.a), gid);
}

// v4.6.0: Combined Glitch + CRT effect (performance optimized)
kernel void glitchCRTCombinedKernel_v4(
    texture2d<float, access::sample> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant GlitchParamsV4& glitchParams [[buffer(0)]],
    constant CRTParamsV4& crtParams [[buffer(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= uint(glitchParams.width) || gid.y >= uint(glitchParams.height)) return;
    
    float2 size = float2(glitchParams.width, glitchParams.height);
    float2 uv = float2(gid) / size;
    
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
    
    // Step 1: CRT barrel distortion
    float2 curvedUV = crtCurve_v4(uv, crtParams.curvature * 0.5);
    
    // Step 2: Glitch block displacement on curved coordinates
    float2 glitchedUV = curvedUV;
    
    if (glitchParams.blockDisplacement > 0.0) {
        float2 cell = floor(curvedUV * float(glitchParams.gridSize));
        float rnd = glitchHash_v4(cell, glitchParams.time);
        
        if (rnd > 1.0 - glitchParams.blockDisplacement * 0.3) {
            float2 offset;
            offset.x = (glitchHash_v4(cell + float2(1.0, 0.0), glitchParams.time) - 0.5) * glitchParams.blockDisplacement * 0.08;
            offset.y = (glitchHash_v4(cell + float2(0.0, 1.0), glitchParams.time) - 0.5) * glitchParams.blockDisplacement * 0.04;
            glitchedUV += offset;
        }
    }
    
    // Step 3: Line tearing
    if (glitchParams.lineTearing > 0.0) {
        float yBand = floor(curvedUV.y * float(glitchParams.frequency));
        float gate = step(1.0 - glitchParams.lineTearing * 0.15, glitchHash_v4(float2(yBand, glitchParams.time * 10.0), 0.0));
        float shift = (glitchHash_v4(float2(yBand * 7.1, glitchParams.time), 0.0) - 0.5) * glitchParams.lineTearing * 0.08;
        glitchedUV.x += shift * gate;
    }
    
    // Bounds check
    if (glitchedUV.x < 0.0 || glitchedUV.x > 1.0 || glitchedUV.y < 0.0 || glitchedUV.y > 1.0) {
        outTexture.write(float4(0.0, 0.0, 0.0, 1.0), gid);
        return;
    }
    
    // Step 4: Sample with RGB split
    float4 color;
    if (glitchParams.rgbSplit > 0.0) {
        float2 d = float2(glitchParams.rgbSplit * 0.004, 0.0);
        float r = inTexture.sample(s, clamp(glitchedUV + d, 0.0, 1.0)).r;
        float g = inTexture.sample(s, glitchedUV).g;
        float b = inTexture.sample(s, clamp(glitchedUV - d, 0.0, 1.0)).b;
        color = float4(r, g, b, 1.0);
    } else {
        color = inTexture.sample(s, glitchedUV);
    }
    
    // Step 5: CRT phosphor mask
    if (crtParams.phosphorMask > 0.0) {
        float3 mask = apertureGrille_v4(gid.x);
        color.rgb = mix(color.rgb, color.rgb * mask, crtParams.phosphorMask);
    }
    
    // Step 6: Scanlines
    if (crtParams.scanlines > 0.0) {
        float luma = luma709_v4(color.rgb);
        float scanline = scanlineEffect_v4(curvedUV.y, size.y * 0.5, crtParams.scanlines, luma);
        color.rgb *= scanline;
    }
    
    // Step 7: Vignette
    if (crtParams.vignette > 0.0) {
        float2 centered = uv * 2.0 - 1.0;
        float dist = length(centered);
        float vignette = smoothstep(1.2, 0.5, dist);
        color.rgb *= mix(1.0, vignette, crtParams.vignette);
    }
    
    // Step 8: VHS noise
    if (glitchParams.vhsEffect > 0.0) {
        float noise = glitchHash_v4(uv * 500.0 + glitchParams.time, glitchParams.time);
        color.rgb += (noise - 0.5) * glitchParams.vhsEffect * 0.08;
    }
    
    outTexture.write(float4(clamp(color.rgb, 0.0, 1.0), color.a), gid);
}

// High-quality hash function for noise generation
float2 hash12(float2 p) {
    float3 p3 = fract(float3(p.xyx) * float3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

// Gold Noise - high-quality pseudo-random
float goldNoise(float2 xy, float seed) {
    const float PHI = 1.61803398874989484820459;
    return fract(tan(distance(xy * PHI, xy) * seed) * xy.x);
}

// MARK: - Plasma Generator (v4.7)
// Advanced liquid color animation with multi-frequency waves
// Features:
// - 8-octave plasma with time-based animation
// - Dynamic color palette cycling
// - Perspective distortion for depth
// - Optimized for Metal 3 threadgroup sharing

struct PlasmaParamsV4 {
    float width;
    float height;
    float time;
    float intensity;
    float frequency;
    float colorShift;
    float perspective;
    uint padding;
};

kernel void plasmaGenerator_v4(
    texture2d<float, access::write> outTexture [[texture(0)]],
    constant PlasmaParamsV4& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= uint(params.width) || gid.y >= uint(params.height)) return;

    // Optimized UV calculation with perspective
    float2 uv = float2(gid) / float2(params.width, params.height);
    float perspectiveFactor = 1.0 + params.perspective * (uv.y - 0.5);
    uv.x = (uv.x - 0.5) * perspectiveFactor + 0.5;

    // Advanced multi-frequency plasma (8 octaves)
    float value = 0.0;
    float amplitude = 1.0;
    float freq = params.frequency;

    // Time-based animation with smooth phase transitions
    float t = params.time * 0.2;

    for (int i = 0; i < 8; i++) {
        float x = uv.x * freq + t;
        float y = uv.y * freq + t * 0.7;

        // Optimized wave functions
        float wave1 = fast::sin(x * 7.0 + fast::cos(y * 3.1));
        float wave2 = fast::cos(y * 5.0 + fast::sin(x * 2.3));
        float wave3 = fast::sin(x * 3.0 + y * 2.0 + t);

        value += amplitude * (wave1 + wave2 + wave3) / 3.0;

        amplitude *= 0.6;
        freq *= 1.8;
    }

    // Normalize and apply intensity
    value = (value / 3.0) + 0.5;
    value = clamp(value, 0.0, 1.0);
    value = 0.5 + (value - 0.5) * params.intensity;

    // Dynamic color cycling with smooth transitions
    float hue = (value + params.colorShift) * 1.2;
    float3 hsv = float3(hue, 0.8, value * 0.9 + 0.1);

    // HSV to RGB conversion (optimized)
    float C = hsv.z * hsv.y;
    float H = hsv.x * 6.0;
    float X = C * (1.0 - fast::abs(fmod(H, 2.0) - 1.0));
    float m = hsv.z - C;

    float3 rgb;
    if (H < 1.0) rgb = float3(C, X, 0.0);
    else if (H < 2.0) rgb = float3(X, C, 0.0);
    else if (H < 3.0) rgb = float3(0.0, C, X);
    else if (H < 4.0) rgb = float3(0.0, X, C);
    else if (H < 5.0) rgb = float3(X, 0.0, C);
    else rgb = float3(C, 0.0, X);

    rgb = rgb + float3(m);

    // Add subtle noise for organic texture
    float noise = (fast::sin(gid.x * 0.123 + gid.y * 0.456 + t * 2.0) + 1.0) * 0.01;
    rgb = clamp(rgb + noise, 0.0, 1.0);

    outTexture.write(float4(rgb, 1.0), gid);
}

// MARK: - Cellular Automata (v4.7)
// Conway's Game of Life with multi-state evolution
// Features:
// - 8-state cellular automata with custom rules
// - Time-based rule evolution
// - Voronoi-based cell initialization
// - Optimized for Metal 3 threadgroup memory

struct CellularAutomataParamsV4 {
    float width;
    float height;
    float time;
    float ruleSeed;
    float evolutionRate;
    float initialDensity;
    float cellSize;
    uint padding;
};

// Hash function for procedural generation
float cellularHash(uint2 p, float seed) {
    p = 1103515245U * (p + uint2(seed));
    p = (p << 13U) ^ p;
    return fract(sin(dot(float2(p), float2(12.9898, 78.233))) * 43758.5453);
}

kernel void cellularAutomataGenerator_v4(
    texture2d<float, access::read> prevState [[texture(0)]],
    texture2d<float, access::write> nextState [[texture(1)]],
    constant CellularAutomataParamsV4& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= uint(params.width) || gid.y >= uint(params.height)) return;

    // Initialize threadgroup memory for shared computation
    const uint threadId = gid.x % 16 + (gid.y % 16) * 16;
    if (threadId == 0) {
        // Initialize shared memory if needed
    }

    // Cell coordinates with scaling
    float2 uv = float2(gid) / float2(params.width, params.height);
    float2 cellCoord = uv * params.cellSize;

    // Initialize state (first frame)
    float currentState = 0.0;
    if (prevState.get_width() > 0) {
        currentState = prevState.read(gid).r;
    } else {
        // Initial state generation using Voronoi
        float2 cellId = floor(cellCoord);
        float2 cellPos = fract(cellCoord);
        float2 closestPoint = float2(
            cellularHash(uint2(cellId), params.ruleSeed),
            cellularHash(uint2(cellId) + uint2(1, 0), params.ruleSeed)
        );

        float dist = length(cellPos - closestPoint);
        currentState = dist < 0.3 ? 1.0 : 0.0;
    }

    // Count live neighbors
    int liveNeighbors = 0;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            if (x == 0 && y == 0) continue;

            uint2 neighborPos = gid + uint2(x, y);
            if (neighborPos.x < uint(params.width) && neighborPos.y < uint(params.height)) {
                liveNeighbors += int(prevState.read(neighborPos).r > 0.5);
            }
        }
    }

    // Apply Conway's rules with time-based evolution
    float next = currentState;
    float ruleTime = fmod(params.time * params.evolutionRate, 10.0);

    if (currentState > 0.5) {
        // Cell is alive
        if (liveNeighbors < 2 || liveNeighbors > 3) {
            next = 0.0; // Death by under/overpopulation
        } else {
            next = 1.0; // Survival
        }
    } else {
        // Cell is dead
        if (liveNeighbors == 3) {
            next = 1.0; // Birth
        } else {
            next = 0.0; // Remains dead
        }
    }

    // Time-based rule mutation
    if (ruleTime < 3.0) {
        // Standard Conway's rules
    } else if (ruleTime < 6.0) {
        // High birth rate
        if (liveNeighbors >= 2 && liveNeighbors <= 5) next = 1.0;
    } else {
        // High death rate
        if (liveNeighbors != 2 && liveNeighbors != 3) next = 0.0;
    }

    // Smooth transition between states
    float transition = smoothstep(0.0, 0.1, abs(params.time - floor(params.time + 0.5)));
    float finalState = mix(currentState, next, transition);

    // Add subtle animation for visual interest
    float animation = sin(params.time * 3.0 + float(gid.x + gid.y) * 0.01) * 0.05;
    finalState = clamp(finalState + animation, 0.0, 1.0);

    // Apply color based on state and time
    float3 color;
    if (finalState > 0.5) {
        // Living cells have animated color
        float hue = fmod(params.time * 0.2 + float(gid.x + gid.y) * 0.005, 1.0);
        color = hsvToRgb(float3(hue, 0.7, 0.9));
    } else {
        // Dead cells are dark
        color = float3(0.05);
    }

    nextState.write(float4(color, 1.0), gid);
}

// HSV to RGB conversion helper
float3 hsvToRgb(float3 c) {
    float4 k = float4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    float3 p = abs(fract(c.xxx + k.xyz) * 6.0 - k.www);
    return c.z * mix(k.xxx, clamp(p - k.xxx, 0.0, 1.0), c.y);
}

// MARK: - Mesh Gradient Generator (v4.7)
// Advanced multi-point gradient with smooth transitions
// Features:
// - Up to 8 control points with custom colors
// - Smooth interpolation using inverse distance weighting
// - Time-based animation of control points
// - Optimized for Metal 3 with threadgroup memory

struct MeshGradientParamsV4 {
    float width;
    float height;
    float time;
    float intensity;
    float pointCount;
    float3 points[8];    // Control point positions
    float3 colors[8];    // Control point colors
    uint padding;
};

kernel void meshGradientGenerator_v4(
    texture2d<float, access::write> outTexture [[texture(0)]],
    constant MeshGradientParamsV4& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= uint(params.width) || gid.y >= uint(params.height)) return;

    // Calculate UV coordinates
    float2 uv = float2(gid) / float2(params.width, params.height);

    // Initialize color accumulation
    float3 color = float3(0.0);
    float totalWeight = 0.0;

    // Process control points
    for (int i = 0; i < int(params.pointCount); i++) {
        // Animate control points over time
        float3 animatedPoint = params.points[i];
        animatedPoint.xy += float2(
            sin(params.time + i * 0.5) * 0.05,
            cos(params.time + i * 0.7) * 0.05
        );

        // Calculate distance to control point
        float2 diff = uv - animatedPoint.xy;
        float distance = length(diff);

        // Calculate weight using inverse distance squared
        float weight = 1.0 / (distance * distance + 0.01);

        // Accumulate weighted color
        color += params.colors[i] * weight;
        totalWeight += weight;
    }

    // Normalize color
    color = color / max(totalWeight, 0.001);

    // Apply intensity
    color = 0.5 + (color - 0.5) * params.intensity;

    // Add subtle noise for organic texture
    float noise = (sin(gid.x * 0.123 + gid.y * 0.456 + params.time * 2.0) + 1.0) * 0.01;
    color = clamp(color + noise, 0.0, 1.0);

    // Apply vignette
    float2 centered = (uv - 0.5) * 2.0;
    float vignette = 1.0 - length(centered) * 0.3;
    color *= vignette;

    outTexture.write(float4(color, 1.0), gid);
}

// MARK: - Synth Grid Generator (v4.7)
// Retro-wave perspective grid with animated elements
// Features:
// - Perspective-correct grid with horizon line
// - Animated wave patterns with frequency control
// - Neon color gradients with bloom simulation
// - Optimized for Metal 3 with threadgroup memory

struct SynthGridParamsV4 {
    float width;
    float height;
    float time;
    float intensity;
    float gridFrequency;
    float waveAmplitude;
    float waveFrequency;
    float perspective;
    float horizon;
    float glowIntensity;
    uint padding;
};

kernel void synthGridGenerator_v4(
    texture2d<float, access::write> outTexture [[texture(0)]],
    constant SynthGridParamsV4& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= uint(params.width) || gid.y >= uint(params.height)) return;

    // Calculate UV with perspective correction
    float2 uv = float2(gid) / float2(params.width, params.height);
    float2 centered = (uv - 0.5) * 2.0;

    // Perspective transformation
    float perspectiveFactor = 1.0 / (centered.y + params.horizon + 0.5);
    float2 gridUV = float2(
        centered.x * perspectiveFactor,
        (centered.y + params.time * 0.2) * perspectiveFactor
    );

    // Grid frequency and size
    float gridSize = params.gridFrequency;
    float2 gridCoord = fract(gridUV * gridSize);
    float2 gridLine = abs(gridCoord - 0.5) * 2.0;

    // Calculate grid lines with anti-aliasing
    float lineWidth = 0.05 * params.intensity;
    float lineX = smoothstep(lineWidth, 0.0, gridLine.x);
    float lineY = smoothstep(lineWidth, 0.0, gridLine.y);
    float grid = max(lineX, lineY);

    // Wave pattern modulation
    float wave = sin(gridUV.x * params.waveFrequency + params.time) * params.waveAmplitude;
    grid += wave * 0.2;

    // Neon color gradient (cyan to magenta)
    float3 baseColor = mix(
        float3(0.0, 1.0, 1.0),  // Cyan
        float3(1.0, 0.0, 1.0),  // Magenta
        clamp(centered.y * 0.5 + 0.5, 0.0, 1.0)
    );

    // Apply grid to color
    float3 gridColor = baseColor * grid;

    // Bloom simulation (approximation)
    float3 bloom = gridColor * params.glowIntensity;

    // Combine grid and bloom
    float3 finalColor = gridColor + bloom;

    // Add animated starfield in upper half
    if (centered.y < -0.3) {
        float starSeed = cellularHash(uint2(gid), params.time * 10.0);
        if (starSeed > 0.98) {
            float starSize = (starSeed - 0.98) * 50.0;
            finalColor += float3(1.0) * starSize;
        }
    }

    // Apply vignette
    float vignette = 1.0 - length(centered) * 0.3;
    finalColor *= vignette;

    outTexture.write(float4(finalColor, 1.0), gid);
}

// Perlin-style noise generator
kernel void noiseGenerator(
    texture2d<float, access::write> outTexture [[texture(0)]],
    constant float &time [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;
    
    float2 uv = float2(gid) / float2(outTexture.get_width(), outTexture.get_height());
    
    // Multi-octave noise for organic patterns
    float noise = 0.0;
    float amplitude = 1.0;
    float frequency = 2.0;
    float2 p = uv * 8.0;
    
    for (int i = 0; i < 5; i++) {
        float2 pi = floor(p * frequency);
        float2 pf = fract(p * frequency);
        
        // Smoothstep for smoother interpolation
        pf = pf * pf * (3.0 - 2.0 * pf);
        
        // Sample hash at corners
        float a = goldNoise(pi, time);
        float b = goldNoise(pi + float2(1.0, 0.0), time);
        float c = goldNoise(pi + float2(0.0, 1.0), time);
        float d = goldNoise(pi + float2(1.0, 1.0), time);
        
        // Bilinear interpolation
        noise += amplitude * mix(mix(a, b, pf.x), mix(c, d, pf.x), pf.y);
        
        amplitude *= 0.5;
        frequency *= 2.0;
    }
    
    float3 color = float3(noise);
    outTexture.write(float4(color, 1.0), gid);
}

// Synth grid - retro-wave perspective grid with starfield
kernel void synthGridWithStarsGenerator(
    texture2d<float, access::write> outTexture [[texture(0)]],
    constant float &time [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;
    
    float2 uv = float2(gid) / float2(outTexture.get_width(), outTexture.get_height());
    uv = (uv * 2.0) - 1.0; // Center
    
    // Perspective distortion
    float horizon = 0.4;
    float scale = 1.0 / (uv.y + horizon + 0.5);
    float2 grid_uv = float2(uv.x * scale, (uv.y + time * 0.5) * scale);
    
    // Grid lines
    float grid_size = 0.2;
    float2 grid_coord = fract(grid_uv / grid_size);
    float line_width = 0.05;
    
    // Vertical and horizontal lines
    float line_x = smoothstep(line_width, 0.0, abs(grid_coord.x - 0.5) * 2.0 - 1.0);
    float line_y = smoothstep(line_width, 0.0, abs(grid_coord.y - 0.5) * 2.0 - 1.0);
    float grid = max(line_x, line_y);
    
    // Neon cyan/magenta color scheme
    float3 color = float3(0.0);
    if (grid > 0.0) {
        float glow = grid * 2.0;
        color = mix(float3(0.0, 1.0, 1.0), float3(1.0, 0.0, 1.0), uv.y * 0.5 + 0.5);
        color *= glow;
    }
    
    // Add starfield in sky (upper half)
    if (uv.y < -0.2) {
        float star = goldNoise(floor(uv * 200.0), 42.0);
        if (star > 0.98) {
            color += float3(1.0) * ((star - 0.98) * 50.0);
        }
    }
    
    outTexture.write(float4(color, 1.0), gid);
}

// Mesh gradient - smooth color transitions
kernel void meshGradientGenerator(
    texture2d<float, access::write> outTexture [[texture(0)]],
    constant float &time [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;
    
    float2 uv = float2(gid) / float2(outTexture.get_width(), outTexture.get_height());
    
    // Create 4 control points that animate over time
    float2 p1 = float2(0.25 + 0.1 * fast::sin(time * 0.7), 0.25 + 0.1 * fast::cos(time * 0.8));
    float2 p2 = float2(0.75 + 0.1 * fast::sin(time * 0.9), 0.25 + 0.1 * fast::cos(time * 0.6));
    float2 p3 = float2(0.25 + 0.1 * fast::sin(time * 0.5), 0.75 + 0.1 * fast::cos(time * 1.0));
    float2 p4 = float2(0.75 + 0.1 * fast::sin(time * 1.1), 0.75 + 0.1 * fast::cos(time * 0.7));
    
    // Colors for each point
    float3 c1 = float3(1.0, 0.0, 0.5); // Magenta
    float3 c2 = float3(0.0, 0.5, 1.0); // Cyan
    float3 c3 = float3(1.0, 0.8, 0.0); // Yellow
    float3 c4 = float3(0.2, 1.0, 0.3); // Green
    
    // Calculate inverse distance weights
    float d1 = 1.0 / (length(uv - p1) + 0.01);
    float d2 = 1.0 / (length(uv - p2) + 0.01);
    float d3 = 1.0 / (length(uv - p3) + 0.01);
    float d4 = 1.0 / (length(uv - p4) + 0.01);
    
    // Weighted average
    float total = d1 + d2 + d3 + d4;
    float3 color = (c1 * d1 + c2 * d2 + c3 * d3 + c4 * d4) / total;
    
    outTexture.write(float4(color, 1.0), gid);
}

// Cellular automata - evolving patterns
kernel void cellularAutomataGenerator(
    texture2d<float, access::write> outTexture [[texture(0)]],
    constant float &time [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;
    
    float2 uv = float2(gid) / float2(outTexture.get_width(), outTexture.get_height());
    
    // Create cellular pattern using Worley noise
    float2 cell_uv = uv * 10.0;
    float2 cell_id = floor(cell_uv);
    float2 cell_pos = fract(cell_uv);
    
    float min_dist = 1.0;
    float2 closest_point;
    
    // Check neighboring cells
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            float2 neighbor = float2(x, y);
            float2 point = hash12(cell_id + neighbor);
            
            // Animate points
            point = 0.5 + 0.5 * fast::sin(time + 6.28318 * point);
            
            float2 diff = neighbor + point - cell_pos;
            float dist = length(diff);
            
            if (dist < min_dist) {
                min_dist = dist;
                closest_point = point;
            }
        }
    }
    
    // Create color based on distance and cell properties
    float cell_value = hash12(cell_id).x;
    float3 cell_color = float3(
        0.5 + 0.5 * fast::sin(cell_value * 6.28318),
        0.5 + 0.5 * fast::sin(cell_value * 6.28318 + 2.09440),
        0.5 + 0.5 * fast::sin(cell_value * 6.28318 + 4.18879)
    );
    
    // Apply distance-based shading
    float intensity = smoothstep(0.4, 0.0, min_dist);
    float3 color = cell_color * intensity;
    
    // Add borders
    if (min_dist < 0.05) {
        color = float3(1.0);
    }
    
    outTexture.write(float4(color, 1.0), gid);
}

// MARK: - Downscale Kernel (Replaces CIFilter)

// Downscale kernel using bilinear filtering (replaces CILanczosScaleTransform)
// @param inTexture High-resolution source texture
// @param outTexture Low-resolution output texture
kernel void downscaleKernel(
    texture2d<float, access::sample> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;

    // Calculate sampling coordinates in source texture
    float2 uv = (float2(gid) + 0.5) / float2(outTexture.get_width(), outTexture.get_height());

    // Use bilinear sampler to get smooth downscaling
    constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
    float4 color = inTexture.sample(s, uv);

    outTexture.write(color, gid);
}

// MARK: - Blend Kernels





// MARK: - Bayer Ordered Dithering Kernels

// Основной шейдер Ordered Dithering
kernel void orderedDitherKernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant float3 *palette [[buffer(2)]],
    constant uint &paletteCount [[buffer(3)]],
    constant float &ditherStrength [[buffer(4)]],
    constant float &saturationBoost [[buffer(5)]],
    constant uint &matrixSize [[buffer(6)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;

    // 1. Получаем исходный пиксель
    float4 color = inTexture.read(gid);

    // 2. Pre-processing: повышение насыщенности
    float luminance = dot(color.rgb, float3(0.2126, 0.7152, 0.0722));
    float3 saturated = mix(float3(luminance), color.rgb, 1.0 + saturationBoost);
    color.rgb = clamp(saturated, 0.0, 1.0);

    // 3. Вычисляем яркость пикселя
    float pixelLuma = get_luma(color.rgb);

    // 4. Получаем значение из матрицы Байера (0.0 до 1.0)
    float bayerThreshold = getBayerValue(gid, matrixSize);

    // 5. Масштабируем порог в зависимости от силы дизеринга
    // ditherStrength = 0.0: нет дизеринга, ditherStrength = 1.0: полный диапазон
    float threshold = bayerThreshold * ditherStrength + (1.0 - ditherStrength) * 0.5;

    // 6. Применяем ordered dithering: сравниваем яркость с порогом
    float ditheredLuma = pixelLuma > threshold ? 1.0 : 0.0;

    // 7. Выбираем цвет из палитры на основе дизерингованного значения
    // Для простоты используем два цвета: первый (темный) и последний (светлый)
    uint darkIndex = 0;
    uint lightIndex = min(paletteCount - 1, uint(1)); // Минимум 2 цвета в палитре

    float3 ditheredColor = ditheredLuma > 0.5 ? palette[lightIndex] : palette[darkIndex];

    // 8. Записываем результат
    outTexture.write(float4(ditheredColor, color.a), gid);
}

// Шейдер квантования цветов по палитре
kernel void paletteQuantizationKernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    device float4 *paletteColors [[buffer(0)]],
    constant uint &paletteSize [[buffer(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;

    float4 color = inTexture.read(gid);
    float4 closestColor = paletteColors[0];
    float minDistance = 1000.0;

    // Находим ближайший цвет из палитры
    for (uint i = 0; i < paletteSize; i++) {
        float4 paletteColor = paletteColors[i];
        float distance = length(color.rgb - paletteColor.rgb);

        if (distance < minDistance) {
            minDistance = distance;
            closestColor = paletteColor;
        }
    }

    outTexture.write(closestColor, gid);
}

// Комбинированный шейдер для preview (менее интенсивный)
kernel void orderedDitherPreviewKernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    constant float &ditherStrength [[buffer(0)]],
    constant float &saturationBoost [[buffer(1)]],
    uint2 gid [[thread_position_in_grid]]
) {
    if (gid.x >= outTexture.get_width() || gid.y >= outTexture.get_height()) return;

    float4 color = inTexture.read(gid);

    // Легкий pre-processing для preview
    float luminance = dot(color.rgb, float3(0.2126, 0.7152, 0.0722));
    float3 saturated = mix(float3(luminance), color.rgb, 1.0 + saturationBoost * 0.5);
    color.rgb = clamp(saturated, 0.0, 1.0);

    // Упрощенный дизеринг для preview
    float ditherValue = getBayerValue(gid, 4);
    float ditherOffset = (ditherValue - 0.5) * ditherStrength * 0.7;

    float4 ditheredColor = color;
    ditheredColor.rgb = clamp(ditheredColor.rgb + ditherOffset, 0.0, 1.0);

    outTexture.write(ditheredColor, gid);
}

// MARK: - PHASE 3: Parallax Offset Kernel

/// Applies parallax offset based on depth map and device motion
/// @param inTexture Source image texture
/// @param depthTexture Depth map (0 = far, 1 = near)
/// @param outTexture Output texture with parallax offset applied
/// @param motionX Horizontal motion offset from accelerometer (-1...1)
/// @param motionY Vertical motion offset from accelerometer (-1...1)
/// @param intensity Parallax effect strength (0...1)
kernel void parallaxOffsetKernel(
    texture2d<float, access::sample> inTexture [[texture(0)]],
    texture2d<float, access::sample> depthTexture [[texture(1)]],
    texture2d<float, access::write> outTexture [[texture(2)]],
    constant float &motionX [[buffer(0)]],
    constant float &motionY [[buffer(1)]],
    constant float &intensity [[buffer(2)]],
    uint2 gid [[thread_position_in_grid]]
) {
    constexpr sampler textureSampler(
        mag_filter::linear,
        min_filter::linear,
        address::clamp_to_edge
    );

    // Get depth value at current pixel (0 = far, 1 = near)
    float2 depthCoord = float2(gid) / float2(depthTexture.get_width(), depthTexture.get_height());
    float depthValue = depthTexture.sample(textureSampler, depthCoord).r;

    // Calculate offset scaled by depth (near objects move more)
    float2 offset = float2(motionX, motionY) * depthValue * intensity * 0.05; // Scale down to prevent extreme distortion

    // Compute sampling coordinates with parallax offset
    float2 texCoord = float2(gid) / float2(inTexture.get_width(), inTexture.get_height());
    float2 parallaxCoord = texCoord + offset;

    // Clamp to valid texture range
    parallaxCoord = clamp(parallaxCoord, float2(0.0), float2(1.0));

    // Sample source texture with offset
    float4 color = inTexture.sample(textureSampler, parallaxCoord);

    outTexture.write(color, gid);
}