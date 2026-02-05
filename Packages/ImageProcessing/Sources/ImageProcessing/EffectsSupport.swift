import CoreGraphics
import Foundation
import Metal
import MetalKit
import UIKit

// MARK: - Media Selection

public enum MediaSelection: Equatable {
    case image(Data)
    case video(URL)
}

// MARK: - Shader Effect Types

public enum ShaderDitherType: String, CaseIterable, Sendable {
    case bayer
    case noise
    case atkinsonApprox
}

public struct ShaderEffectsSettings: Equatable, Sendable {
    public var chromatic = ChromaticSettings()
    public var curvature = CurvatureSettings()
    public var jitter = JitterSettings()
    public var warp = WarpSettings()
    public var scanlineGlitch = ScanlineGlitchSettings()
    public var noise = NoiseSettings()
    public var wave = WaveSettings()
    public var beams = BeamsSettings()
    public var grid = GridSettings()
    public var dot = DotSettings()
    public var sepia = SepiaSettings()
    public var tint = TintSettings()
    public var ritual = RitualSettings()
    public var blur = BlurSettings()
    public var tone = ToneMappingSettings()

    /// Dungeon shader dither selector (separate from unified DitherSettings)
    public var ditherType: ShaderDitherType = .bayer

    /// v5.0.2: Toggle for vignette curve effect
    public var vignetteRoundnessEnabled: Bool = false
    /// Controls vignette edge curve (0.0...1.0)
    public var vignetteRoundness: Float = 0.5

    /// Debug/diagnostics
    public var showProfiler: Bool = false

    public init() {}

    public mutating func enforceMinimums() {
        chromatic.offset = max(0, chromatic.offset)
        curvature.warp = max(0, curvature.warp)
        jitter.intensity = max(0, jitter.intensity)
        warp.amount = max(0, warp.amount)
        scanlineGlitch.intensity = max(0, scanlineGlitch.intensity)
        scanlineGlitch.frequency = max(0, scanlineGlitch.frequency)
        noise.intensity = max(0, noise.intensity)
        wave.amplitude = max(0, wave.amplitude)
        wave.frequency = max(0, wave.frequency)
        beams.intensity = max(0, beams.intensity)
        grid.size = max(1, grid.size)
        grid.opacity = min(max(0, grid.opacity), 1)
        dot.scale = max(0, dot.scale)
        sepia.intensity = min(max(0, sepia.intensity), 1)
        tint.r = min(max(0, tint.r), 1)
        tint.g = min(max(0, tint.g), 1)
        tint.b = min(max(0, tint.b), 1)
        ritual.threshold = max(0.001, ritual.threshold)
        ritual.ditherScale = max(1, ritual.ditherScale)
        blur.strength = min(max(0, blur.strength), 1)
        tone.solarizeAmount = min(max(0, tone.solarizeAmount), 1)
        vignetteRoundness = min(max(0, vignetteRoundness), 1)
    }
}

public extension ShaderEffectsSettings {
    var hasActiveEffects: Bool {
        chromatic.isEnabled ||
        curvature.isEnabled ||
        jitter.isEnabled ||
        warp.isEnabled ||
        scanlineGlitch.isEnabled ||
        noise.isEnabled ||
        wave.isEnabled ||
        beams.isEnabled ||
        grid.isEnabled ||
        dot.isEnabled ||
        sepia.isEnabled ||
        tint.isEnabled ||
        ritual.isEnabled ||
        blur.isEnabled ||
        tone.negativeEnabled ||
        (tone.solarizeEnabled && tone.solarizeAmount > 0.001) ||
        vignetteRoundnessEnabled
    }
}

public struct ChromaticSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var offset: Float = 0.002

    public init(isEnabled: Bool = false, offset: Float = 0.002) {
        self.isEnabled = isEnabled
        self.offset = offset
    }
}

public struct CurvatureSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var warp: Float = 0.0

    public init(isEnabled: Bool = false, warp: Float = 0.0) {
        self.isEnabled = isEnabled
        self.warp = warp
    }
}

public struct JitterSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var intensity: Float = 0.0

    public init(isEnabled: Bool = false, intensity: Float = 0.0) {
        self.isEnabled = isEnabled
        self.intensity = intensity
    }
}

public struct WarpSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var amount: Float = 0.0

    public init(isEnabled: Bool = false, amount: Float = 0.0) {
        self.isEnabled = isEnabled
        self.amount = amount
    }
}

public struct ScanlineGlitchSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var intensity: Float = 0.0
    public var frequency: Float = 1.0

    public init(isEnabled: Bool = false, intensity: Float = 0.0, frequency: Float = 1.0) {
        self.isEnabled = isEnabled
        self.intensity = intensity
        self.frequency = frequency
    }
}

public struct NoiseSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var intensity: Float = 0.0

    public init(isEnabled: Bool = false, intensity: Float = 0.0) {
        self.isEnabled = isEnabled
        self.intensity = intensity
    }
}

public struct WaveSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var amplitude: Float = 0.0
    public var frequency: Float = 1.0

    public init(isEnabled: Bool = false, amplitude: Float = 0.0, frequency: Float = 1.0) {
        self.isEnabled = isEnabled
        self.amplitude = amplitude
        self.frequency = frequency
    }
}

public struct BeamsSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var intensity: Float = 0.0

    public init(isEnabled: Bool = false, intensity: Float = 0.0) {
        self.isEnabled = isEnabled
        self.intensity = intensity
    }
}

public struct GridSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var size: Float = 16.0
    public var opacity: Float = 0.2

    public init(isEnabled: Bool = false, size: Float = 16.0, opacity: Float = 0.2) {
        self.isEnabled = isEnabled
        self.size = size
        self.opacity = opacity
    }
}

public struct DotSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var scale: Float = 12.0

    public init(isEnabled: Bool = false, scale: Float = 12.0) {
        self.isEnabled = isEnabled
        self.scale = scale
    }
}

public struct SepiaSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var intensity: Float = 0.5

    public init(isEnabled: Bool = false, intensity: Float = 0.5) {
        self.isEnabled = isEnabled
        self.intensity = intensity
    }
}

public struct TintSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var r: Float = 1.0
    public var g: Float = 1.0
    public var b: Float = 1.0

    public init(isEnabled: Bool = false, r: Float = 1.0, g: Float = 1.0, b: Float = 1.0) {
        self.isEnabled = isEnabled
        self.r = r
        self.g = g
        self.b = b
    }
}

public struct RitualSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var threshold: Float = 0.5
    public var ditherScale: Float = 2.0

    public init(isEnabled: Bool = false, threshold: Float = 0.5, ditherScale: Float = 2.0) {
        self.isEnabled = isEnabled
        self.threshold = threshold
        self.ditherScale = ditherScale
    }
}

public struct BlurSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var strength: Float = 0.0

    public init(isEnabled: Bool = false, strength: Float = 0.0) {
        self.isEnabled = isEnabled
        self.strength = strength
    }
}

public struct ToneMappingSettings: Equatable, Sendable {
    public var negativeEnabled: Bool = false
    public var solarizeEnabled: Bool = false  // v5.0.2: Toggle for solarize effect
    public var solarizeAmount: Float = 0.5

    public init(negativeEnabled: Bool = false, solarizeEnabled: Bool = false, solarizeAmount: Float = 0.5) {
        self.negativeEnabled = negativeEnabled
        self.solarizeEnabled = solarizeEnabled
        self.solarizeAmount = solarizeAmount
    }
}

// MARK: - Metal Support + Validation

public struct MetalSupport {
    public let supportsArgumentBuffers: Bool
    public let supportsIndirectCommandBuffers: Bool
    public let supportsModernFeatures: Bool
    public let maxTexture3D: Int
    public let maxProcessingDimension: Int
    public let maxTexture2D: Int
    public let isSimulator: Bool

    public static func detect(device: MTLDevice) -> MetalSupport {
        #if targetEnvironment(simulator)
        let isSim = true
        #else
        let isSim = false
        #endif
        // MTLDevice doesn't expose max texture dimensions on all SDKs.
        // Use conservative defaults and allow future refinement.
        let max2D = 8192
        let max3D = 256
        let maxProcessing = max2D

        return MetalSupport(
            supportsArgumentBuffers: !isSim,
            supportsIndirectCommandBuffers: !isSim,
            supportsModernFeatures: !isSim,
            maxTexture3D: max3D,
            maxProcessingDimension: maxProcessing,
            maxTexture2D: max2D,
            isSimulator: isSim
        )
    }

    public func getErrors() -> [String] { [] }
    public func getWarnings() -> [String] { [] }
}

public enum SimulatorCompatibility {
    public struct SimulatorCapabilities {
        public let supportsArgumentBuffers: Bool
        public let supportsIndirectCommandBuffers: Bool
        public let supportsModernFeatures: Bool
    }

    public static func getCapabilities() -> SimulatorCapabilities {
        SimulatorCapabilities(
            supportsArgumentBuffers: false,
            supportsIndirectCommandBuffers: false,
            supportsModernFeatures: false
        )
    }
}

public struct MetalValidationReport {
    public let errors: [String]
    public let warnings: [String]
}

public enum MetalFeatureValidator {
    public static func validateDeviceCapabilities(_ device: MTLDevice) -> MetalValidationReport {
        MetalValidationReport(errors: [], warnings: [])
    }
}

public final class MetalTextureHeap {
    public init(device: MTLDevice) {
        _ = device
    }
}

// MARK: - Texture Helpers

public enum ProgressiveTextureLoader {
    public static func makeTexture(
        from image: CGImage,
        device: MTLDevice,
        commandQueue: MTLCommandQueue,
        usage: MTLTextureUsage
    ) -> MTLTexture? {
        _ = commandQueue
        let loader = MTKTextureLoader(device: device)
        let options: [MTKTextureLoader.Option: Any] = [
            .SRGB: false,
            .textureUsage: usage.rawValue
        ]
        return try? loader.newTexture(cgImage: image, options: options)
    }

    public static func optimizeForGPUAccess(texture: MTLTexture, commandQueue: MTLCommandQueue) {
        _ = texture
        _ = commandQueue
    }
}

public enum PreviewSizing {
    public static func drawableSize(
        viewSize: CGSize,
        screenScale: CGFloat,
        resolutionScale: Float,
        maxDimension: Int
    ) -> CGSize {
        var width = Float(viewSize.width * screenScale) * resolutionScale
        var height = Float(viewSize.height * screenScale) * resolutionScale
        let maxSide = max(width, height)
        if maxSide > 0, maxDimension > 0, maxSide > Float(maxDimension) {
            let scale = Float(maxDimension) / maxSide
            width *= scale
            height *= scale
        }
        return CGSize(width: max(1, CGFloat(width)), height: max(1, CGFloat(height)))
    }

    public static func aspectFitScale(sourceSize: CGSize, targetSize: CGSize) -> SIMD2<Float> {
        guard sourceSize.width > 0, sourceSize.height > 0 else {
            return SIMD2<Float>(1, 1)
        }
        let scale = min(targetSize.width / sourceSize.width, targetSize.height / sourceSize.height)
        return SIMD2<Float>(Float(scale), Float(scale))
    }
}

// MARK: - Shared Texture

public struct SharedTextureResult {
    public let texture: MTLTexture
    public let sharedHandleData: Data?
}

public enum MetalSharedTexture {
    public static func makeTexture(device: MTLDevice, descriptor: MTLTextureDescriptor) -> SharedTextureResult? {
        guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }
        return SharedTextureResult(texture: texture, sharedHandleData: nil)
    }

    public static func makeTexture(device: MTLDevice, handleData: Data) -> MTLTexture? {
        _ = device
        _ = handleData
        return nil
    }

    public static func saveHandleDataToFile(_ data: Data, url: URL) throws {
        try data.write(to: url)
    }

    public static func loadHandleDataFromFile(url: URL) throws -> Data {
        try Data(contentsOf: url)
    }
}
