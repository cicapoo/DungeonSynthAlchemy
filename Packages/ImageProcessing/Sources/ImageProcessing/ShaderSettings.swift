import CoreGraphics
import Foundation

struct ShaderSettingsBuffer {
    private(set) var values: [Float] = Array(repeating: 0, count: 256)

    mutating func update(
        settings: ProcessingSettings,
        resolution: CGSize,
        time: Float,
        supportsAdvancedFeatures: Bool,
        effectDepthLimit: Int
    ) {
        var effects = settings.shaderEffects
        effects.enforceMinimums()

        let palColors = Array(settings.palette.colors.prefix(16))

        var enabledScanlines = supportsAdvancedFeatures ? settings.postEffects.scanlines.isEnabled : false
        var enabledChromatic = supportsAdvancedFeatures ? effects.chromatic.isEnabled : false
        var enabledCurvature = supportsAdvancedFeatures ? effects.curvature.isEnabled : false
        var enabledGlitch = supportsAdvancedFeatures ? (settings.mainEffect == .glitch) : false
        var enabledJitter = supportsAdvancedFeatures ? effects.jitter.isEnabled : false
        var enabledBloom = supportsAdvancedFeatures ? settings.postEffects.bloom.isEnabled : false
        var enabledBlur = supportsAdvancedFeatures ? effects.blur.isEnabled : false
        var enabledWarp = supportsAdvancedFeatures ? effects.warp.isEnabled : false
        var enabledScanlineGlitch = supportsAdvancedFeatures ? effects.scanlineGlitch.isEnabled : false

        var enabledNoise = effects.noise.isEnabled
        var enabledGrain = settings.postEffects.grain.isEnabled
        var enabledWave = effects.wave.isEnabled
        var enabledBeams = effects.beams.isEnabled
        var enabledGrid = effects.grid.isEnabled
        var enabledDot = effects.dot.isEnabled
        var enabledVignette = settings.postEffects.vignette.isEnabled
        var enabledSepia = effects.sepia.isEnabled
        var enabledNegative = effects.tone.negativeEnabled
        var enabledSolarize = effects.tone.solarizeAmount > 0.001
        var enabledRitual = effects.ritual.isEnabled
        var enabledTint = effects.tint.isEnabled

        if effectDepthLimit > 0 {
            struct Effect {
                let id: String
                let cost: Int
            }
            let costs: [String: Int] = [
                "blur": 2, "bloom": 2, "warp": 2,
                "scanlines": 1, "chromatic": 1, "curvature": 1,
                "glitch": 1, "jitter": 1, "scanlineGlitch": 1,
                "noise": 1, "grain": 1, "wave": 1,
                "beams": 1, "grid": 1, "dot": 1,
                "vignette": 1, "sepia": 1, "negative": 1,
                "solarize": 1, "ritual": 1, "tint": 1
            ]

            var enabled: [String: Bool] = [
                "blur": enabledBlur,
                "bloom": enabledBloom,
                "warp": enabledWarp,
                "scanlines": enabledScanlines,
                "chromatic": enabledChromatic,
                "curvature": enabledCurvature,
                "glitch": enabledGlitch,
                "jitter": enabledJitter,
                "scanlineGlitch": enabledScanlineGlitch,
                "noise": enabledNoise,
                "grain": enabledGrain,
                "wave": enabledWave,
                "beams": enabledBeams,
                "grid": enabledGrid,
                "dot": enabledDot,
                "vignette": enabledVignette,
                "sepia": enabledSepia,
                "negative": enabledNegative,
                "solarize": enabledSolarize,
                "ritual": enabledRitual,
                "tint": enabledTint
            ]

            var totalCost = 0
            for (id, isEnabled) in enabled where isEnabled {
                totalCost += costs[id, default: 1]
            }

            if totalCost > effectDepthLimit {
                let disableOrder = [
                    "grain", "noise", "jitter", "wave", "scanlines",
                    "chromatic", "curvature", "glitch", "scanlineGlitch",
                    "beams", "grid", "dot", "vignette", "sepia",
                    "negative", "solarize", "ritual", "tint",
                    "blur", "bloom", "warp"
                ]
                for id in disableOrder {
                    guard totalCost > effectDepthLimit else { break }
                    if enabled[id] == true {
                        enabled[id] = false
                        totalCost -= costs[id, default: 1]
                    }
                }
            }

            enabledBlur = enabled["blur"] ?? false
            enabledBloom = enabled["bloom"] ?? false
            enabledWarp = enabled["warp"] ?? false
            enabledScanlines = enabled["scanlines"] ?? false
            enabledChromatic = enabled["chromatic"] ?? false
            enabledCurvature = enabled["curvature"] ?? false
            enabledGlitch = enabled["glitch"] ?? false
            enabledJitter = enabled["jitter"] ?? false
            enabledScanlineGlitch = enabled["scanlineGlitch"] ?? false
            enabledNoise = enabled["noise"] ?? false
            enabledGrain = enabled["grain"] ?? false
            enabledWave = enabled["wave"] ?? false
            enabledBeams = enabled["beams"] ?? false
            enabledGrid = enabled["grid"] ?? false
            enabledDot = enabled["dot"] ?? false
            enabledVignette = enabled["vignette"] ?? false
            enabledSepia = enabled["sepia"] ?? false
            enabledNegative = enabled["negative"] ?? false
            enabledSolarize = enabled["solarize"] ?? false
            enabledRitual = enabled["ritual"] ?? false
            enabledTint = enabled["tint"] ?? false
        }

        let scanlineIntensity = enabledScanlines ? settings.postEffects.scanlines.darkness : 0
        let scanlineThickness = enabledScanlines ? settings.postEffects.scanlines.lineSize : 0.5
        let chromaticOffset = enabledChromatic ? effects.chromatic.offset : 0
        let curvatureWarp = enabledCurvature ? effects.curvature.warp : 0
        let glitchIntensity = enabledGlitch ? settings.glitchSettings.intensity : 0
        let jitterIntensity = enabledJitter ? effects.jitter.intensity : 0
        let bloomIntensity = enabledBloom ? settings.postEffects.bloom.intensity : 0
        let blurStrength = enabledBlur ? effects.blur.strength : 0
        let warpAmount = enabledWarp ? effects.warp.amount : 0
        let scanlineGlitchIntensity = enabledScanlineGlitch ? effects.scanlineGlitch.intensity : 0
        let scanlineGlitchFrequency = enabledScanlineGlitch ? effects.scanlineGlitch.frequency : 0

        let brightness = Float(settings.brightness) / 100.0 + 1.0
        let contrast = Float(settings.contrast) / 100.0 + 1.0
        let saturation = settings.saturation
        let detail = Float(settings.maskIntensity)
        let usePixelation = settings.mainEffect == .dither
        let pixelSize = usePixelation ? Float(settings.pixelSize) : 1
        let ditherStrength = usePixelation ? settings.ditherSettings.strength : 0
        var offset = 0
        values[offset] = Float(resolution.width); offset += 1
        values[offset] = Float(resolution.height); offset += 1
        values[offset] = time; offset += 1
        values[offset] = 0; offset += 1

        values[offset] = ditherStrength; offset += 1
        values[offset] = ditherTypeValue(effects.ditherType); offset += 1
        values[offset] = pixelSize; offset += 1
        values[offset] = brightness; offset += 1

        values[offset] = contrast; offset += 1
        values[offset] = saturation; offset += 1
        values[offset] = detail; offset += 1
        values[offset] = enabledScanlines ? 1 : 0; offset += 1

        values[offset] = scanlineIntensity; offset += 1
        values[offset] = scanlineThickness; offset += 1
        values[offset] = enabledVignette ? 1 : 0; offset += 1
        values[offset] = enabledVignette ? settings.postEffects.vignette.intensity : 0; offset += 1

        values[offset] = effects.vignetteRoundness; offset += 1
        values[offset] = enabledChromatic ? 1 : 0; offset += 1
        values[offset] = chromaticOffset; offset += 1
        values[offset] = enabledCurvature ? 1 : 0; offset += 1

        values[offset] = curvatureWarp; offset += 1
        values[offset] = enabledGrain ? 1 : 0; offset += 1
        values[offset] = enabledGrain ? settings.postEffects.grain.amount : 0; offset += 1
        values[offset] = enabledNoise ? 1 : 0; offset += 1

        let waveAmplitude = enabledWave ? effects.wave.amplitude : 0
        let waveFrequency = enabledWave ? effects.wave.frequency : 0
        values[offset] = enabledNoise ? effects.noise.intensity : 0; offset += 1
        values[offset] = 0; offset += 1
        values[offset] = waveAmplitude; offset += 1
        values[offset] = waveFrequency; offset += 1

        values[offset] = enabledGlitch ? 1 : 0; offset += 1
        values[offset] = glitchIntensity; offset += 1
        values[offset] = enabledTint ? 1 : 0; offset += 1
        values[offset] = enabledTint ? effects.tint.r : 0; offset += 1

        values[offset] = enabledTint ? effects.tint.g : 0; offset += 1
        values[offset] = enabledTint ? effects.tint.b : 0; offset += 1
        values[offset] = enabledJitter ? 1 : 0; offset += 1
        values[offset] = jitterIntensity; offset += 1

        values[offset] = enabledBloom ? 1 : 0; offset += 1
        values[offset] = bloomIntensity; offset += 1
        values[offset] = settings.postEffects.bloom.threshold; offset += 1
        values[offset] = enabledDot ? 1 : 0; offset += 1

        values[offset] = enabledDot ? effects.dot.scale : 0; offset += 1
        values[offset] = enabledSepia ? 1 : 0; offset += 1
        values[offset] = enabledSepia ? effects.sepia.intensity : 0; offset += 1
        values[offset] = enabledGrid ? 1 : 0; offset += 1

        values[offset] = enabledGrid ? effects.grid.size : 0; offset += 1
        values[offset] = enabledGrid ? effects.grid.opacity : 0; offset += 1
        values[offset] = enabledBeams ? 1 : 0; offset += 1
        values[offset] = enabledBeams ? effects.beams.intensity : 0; offset += 1

        values[offset] = enabledWarp ? 1 : 0; offset += 1
        values[offset] = warpAmount; offset += 1
        values[offset] = enabledBlur ? 1 : 0; offset += 1
        values[offset] = blurStrength; offset += 1

        values[offset] = settings.postEffects.lumaBreathingEnabled ? 1 : 0; offset += 1
        values[offset] = settings.postEffects.lumaBreathingSpeed; offset += 1
        values[offset] = settings.postEffects.lumaBreathingIntensity; offset += 1
        values[offset] = effects.showProfiler ? 1 : 0; offset += 1

        values[offset] = enabledScanlineGlitch ? 1 : 0; offset += 1
        values[offset] = scanlineGlitchIntensity; offset += 1
        values[offset] = scanlineGlitchFrequency; offset += 1
        values[offset] = 0; offset += 1

        values[offset] = enabledRitual ? 1 : 0; offset += 1
        values[offset] = enabledRitual ? effects.ritual.threshold : 0; offset += 1
        values[offset] = enabledRitual ? effects.ritual.ditherScale : 0; offset += 1
        values[offset] = Float(palColors.count); offset += 1

        values[offset] = enabledNegative ? 1 : 0; offset += 1
        values[offset] = enabledSolarize ? effects.tone.solarizeAmount : 0; offset += 1
        values[offset] = 0; offset += 1
        values[offset] = 0; offset += 1

        for index in 0..<16 {
            let color: SIMD3<Float>
            if palColors.indices.contains(index) {
                if let u32 = palColors[index] as? UInt32 {
                    let r = Float((u32 >> 16) & 0xFF) / 255.0
                    let g = Float((u32 >> 8) & 0xFF) / 255.0
                    let b = Float(u32 & 0xFF) / 255.0
                    color = SIMD3<Float>(r, g, b)
                } else if let simd = palColors[index] as? SIMD3<Float> {
                    color = simd
                } else {
                    color = SIMD3<Float>(0, 0, 0)
                }
            } else {
                color = SIMD3<Float>(0, 0, 0)
            }
            values[offset] = color.x; offset += 1
            values[offset] = color.y; offset += 1
            values[offset] = color.z; offset += 1
            values[offset] = 1.0; offset += 1
        }
    }

    private func ditherTypeValue(_ type: ShaderDitherType) -> Float {
        switch type {
        case .bayer:
            return 0
        case .noise:
            return 1
        case .atkinsonApprox:
            return 2
        }
    }
}
