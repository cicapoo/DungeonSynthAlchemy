import MetalKit
import MetalPerformanceShaders
import SwiftUI
import CoreImage

@MainActor
public final class ImageProcessor {
    public enum ProcessingError: Error {
        case metalUnavailable
        case unsupportedDevice
        case invalidImage
    }

    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let metalDitherer: MetalDitherer?
    private let imageGenerator: ImageGenerator?
    private let ciContext = CIContext()
    private let maxBaseDimension: CGFloat
    private let syncManager: UniversalSynchronizationManager?
    private let texturePool: TexturePool

    public init?() {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue() else {
            print("[ImageProcessor] Metal is not supported on this device")
            return nil
        }
        guard Self.supportsRequiredFeatures(device) else {
            print("[ImageProcessor] Metal feature set not supported")
            return nil
        }
        self.device = device
        self.commandQueue = queue
        self.metalDitherer = MetalDitherer(device: device)
        self.imageGenerator = try? ImageGenerator(device: device)
        self.maxBaseDimension = Self.baseMaxDimension(for: device)
        self.syncManager = UniversalSynchronizationManager(device: device)
        self.texturePool = TexturePool(device: device)
    }

    // MARK: - Main Processing Method

    public func process(image: UIImage, settings: ProcessingSettings, depthData: Data?) async throws -> UIImage {
        guard let metalDitherer = metalDitherer else {
            throw ProcessingError.metalUnavailable
        }
        try Task.checkCancellation()

        var sourceImage = image
        if settings.generativeSettings.source != .none,
           let generator = imageGenerator {
            let targetSize: CGSize
            if let cgImage = image.cgImage {
                targetSize = CGSize(width: cgImage.width, height: cgImage.height)
            } else {
                targetSize = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
            }
            if let generated = try? await generator.generateUIImage(
                source: settings.generativeSettings.source,
                size: targetSize,
                time: settings.exportTime ?? 0.0,
                settings: settings.generativeSettings
            ) {
                sourceImage = generated
            }
        }
        try Task.checkCancellation()

        let preparedImage = try prepareImage(sourceImage)
        let effectiveSettings = adjustSettingsForThermals(settings)

        return try autoreleasepool {
            try Task.checkCancellation()
            // Convert UIImage to MTLTexture
            guard let cgImage = preparedImage.cgImage,
                  let texture = try? metalDitherer.texture(from: cgImage) else {
                throw ProcessingError.invalidImage
            }

            var processedTexture = texture
            let originalSize = CGSize(width: processedTexture.width, height: processedTexture.height)
            var didDownscale = false

            // Process depth data if available and parallax is enabled
            var depthTexture: MTLTexture? = nil
            if let depthData = depthData, settings.parallaxEnabled {
                // Note: DepthManager.shared.extractDepth would go here if it existed
                // For now, we'll skip depth processing as the method doesn't exist
                print("[ImageProcessor] Depth data provided but depth processing not implemented")
            }

            if let preprocessed = metalDitherer.applyPreprocess(
                to: processedTexture,
                settings: settings,
                depthTexture: depthTexture
            ) {
                processedTexture = preprocessed
            }
            try Task.checkCancellation()

            if effectiveSettings.pixelSize > 1,
               effectiveSettings.mainEffect == .dither {
                let scale = max(1, effectiveSettings.pixelSize)
                let targetWidth = max(1, processedTexture.width / scale)
                let targetHeight = max(1, processedTexture.height / scale)
                if let downscaled = metalDitherer.downscale(
                    texture: processedTexture,
                    to: CGSize(width: targetWidth, height: targetHeight)
                ) {
                    processedTexture = downscaled
                    didDownscale = true
                }
            }
            try Task.checkCancellation()

            // Apply main effect
            // v4.8.0: Unified dithering path via DitherEffect.swift
            switch effectiveSettings.mainEffect {
            case .dither:
                // v4.8.1: Unified Bayer ordered dithering with palette from Palette tab
                let ditherResult = metalDitherer.applyDither(
                    to: processedTexture,
                    settings: effectiveSettings.ditherSettings,
                    paletteColors: effectiveSettings.palette.colors,  // Use palette from Palette tab
                    isPreview: effectiveSettings.exportTime == nil  // Use preview mode when not exporting
                ) ?? processedTexture
                processedTexture = ditherResult

            case .ascii:
                let asciiResult = metalDitherer.applyASCIIColor(
                    to: processedTexture,
                    settings: effectiveSettings.asciiSettings,
                    paletteColors: effectiveSettings.palette.colors
                ) ?? processedTexture
                processedTexture = asciiResult

            case .glitch:
                let glitchResult = metalDitherer.applyProfessionalGlitch(
                    to: processedTexture,
                    glitchSettings: effectiveSettings.glitchSettings,
                    time: effectiveSettings.exportTime ?? 0.0
                ) ?? processedTexture
                processedTexture = glitchResult

            case .original:
                // No additional processing for original
                break
            }
            try Task.checkCancellation()

            // Apply post-effects in order
            for effectType in PostEffects.effectOrder {
                switch effectType {
                case .bloom where effectiveSettings.postEffects.bloom.isEnabled:
                    if let bloomResult = metalDitherer.applyAdvancedBloom(
                        to: processedTexture,
                        settings: BloomSettings(
                            isEnabled: effectiveSettings.postEffects.bloom.isEnabled,
                            threshold: effectiveSettings.postEffects.bloom.threshold,
                            intensity: effectiveSettings.postEffects.bloom.intensity,
                            blurRadius: effectiveSettings.postEffects.bloom.blurRadius,
                            blendAmount: effectiveSettings.postEffects.bloom.blendAmount
                        )
                    ) {
                        processedTexture = bloomResult
                    }

                case .scanlines where effectiveSettings.postEffects.scanlines.isEnabled:
                    if let scanlinesResult = metalDitherer.applyScanlines(
                        to: processedTexture,
                        settings: effectiveSettings.postEffects.scanlines
                    ) {
                        processedTexture = scanlinesResult
                    }

                case .lumaBreathing where effectiveSettings.postEffects.lumaBreathingEnabled:
                    if let lumaResult = metalDitherer.applyLumaBreathing(
                        to: processedTexture,
                        speed: effectiveSettings.postEffects.lumaBreathingSpeed,
                        intensity: effectiveSettings.postEffects.lumaBreathingIntensity,
                        threshold: effectiveSettings.postEffects.lumaBreathingThreshold,
                        time: effectiveSettings.exportTime ?? 0.0
                    ) {
                        processedTexture = lumaResult
                    }

                default:
                    continue
                }
            }
            try Task.checkCancellation()

            if didDownscale,
               let upscaled = metalDitherer.applyDitherNearestUpscale(
                to: processedTexture,
                scale: Float(effectiveSettings.pixelSize),
                targetWidth: Int(originalSize.width),
                targetHeight: Int(originalSize.height)
               ) {
                processedTexture = upscaled
            }
            try Task.checkCancellation()

            if effectiveSettings.requiresShaderPass,
               let shaderResult = metalDitherer.applyDungeonShaderEffects(
                to: processedTexture,
                settings: effectiveSettings.shaderPassSettings()
               ) {
                processedTexture = shaderResult
            }
            try Task.checkCancellation()

            // Convert back to UIImage
            guard let finalImage = metalDitherer.convertTextureToUIImage(processedTexture) else {
                throw ProcessingError.invalidImage
            }

            if effectiveSettings.maskIntensity > 0,
               let ciImage = CIImage(image: finalImage),
               let filter = CIFilter(name: "CISharpenLuminance") {
                filter.setValue(ciImage, forKey: kCIInputImageKey)
                filter.setValue(min(2.0, max(0.0, effectiveSettings.maskIntensity * 2.0)), forKey: kCIInputSharpnessKey)
                if let outputImage = filter.outputImage,
                   let cgImage = ciContext.createCGImage(outputImage, from: outputImage.extent) {
                    return UIImage(cgImage: cgImage, scale: finalImage.scale, orientation: finalImage.imageOrientation)
                }
            }

            return finalImage
        }
    }

    private static func supportsRequiredFeatures(_ device: MTLDevice) -> Bool {
        #if os(iOS)
        let supportsFamily = device.supportsFamily(.apple6) || device.supportsFamily(.apple5) || device.supportsFamily(.apple4)
        #else
        let supportsFamily = device.supportsFamily(.mac1) || device.supportsFamily(.mac2)
        #endif
        if !supportsFamily {
            return false
        }
        if #available(iOS 14.0, macOS 11.0, *) {
            if !device.supportsFunctionPointers {
                return false
            }
        }
        return true
    }

    private static func baseMaxDimension(for device: MTLDevice) -> CGFloat {
        let memory = ProcessInfo.processInfo.physicalMemory
        let baseMax: CGFloat = memory >= 6_000_000_000 ? 4096 : 2048
        if #available(iOS 16.0, macOS 10.12, *) {
            let workingSet = Double(device.recommendedMaxWorkingSetSize)
            if workingSet > 0 {
                let workingSetDimension = CGFloat(sqrt(workingSet / 4.0))
                return min(baseMax, workingSetDimension)
            }
        }
        return baseMax
    }

    private func prepareImage(_ image: UIImage) throws -> UIImage {
        guard let cgImage = image.cgImage, cgImage.width > 0, cgImage.height > 0 else {
            throw ProcessingError.invalidImage
        }
        let maxDimension = adjustedMaxDimension()
        let currentMax = CGFloat(max(cgImage.width, cgImage.height))
        guard currentMax > 0 else {
            throw ProcessingError.invalidImage
        }
        if currentMax > maxDimension {
            return scaleImage(image, to: maxDimension)
        }
        let maxPixels = maxAllowedPixels()
        let currentPixels = Double(cgImage.width * cgImage.height)
        if currentPixels > maxPixels {
            let targetDimension = CGFloat(sqrt(maxPixels))
            return scaleImage(image, to: targetDimension)
        }
        return image
    }

    private func adjustedMaxDimension() -> CGFloat {
        let thermal = ProcessInfo.processInfo.thermalState
        let thermalScale: CGFloat
        switch thermal {
        case .serious, .critical:
            thermalScale = 0.5
        case .fair:
            thermalScale = 0.75
        default:
            thermalScale = 1.0
        }
        let lowPowerScale: CGFloat = ProcessInfo.processInfo.isLowPowerModeEnabled ? 0.75 : 1.0
        return maxBaseDimension * thermalScale * lowPowerScale
    }

    private func maxAllowedPixels() -> Double {
        let memory = Double(ProcessInfo.processInfo.physicalMemory)
        let budget = memory * 0.08
        let bytesPerPixel = 4.0
        return budget / bytesPerPixel
    }

    private func scaleImage(_ image: UIImage, to maxDimension: CGFloat) -> UIImage {
        let scale = maxDimension / max(image.size.width, image.size.height)
        let newSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    private func adjustSettingsForThermals(_ settings: ProcessingSettings) -> ProcessingSettings {
        var adjusted = settings
        let thermal = ProcessInfo.processInfo.thermalState
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        if thermal == .serious || thermal == .critical || lowPower {
            adjusted.postEffects.bloom.blurRadius = min(adjusted.postEffects.bloom.blurRadius, 8.0)
            adjusted.postEffects.bloom.intensity = min(adjusted.postEffects.bloom.intensity, 1.0)
            adjusted.postEffects.lumaBreathingIntensity = min(adjusted.postEffects.lumaBreathingIntensity, 0.6)
        }
        return adjusted
    }
}

// MARK: - Legacy Methods (for compatibility)
// NOTE: blendImages, blendWithMask, normalizeDepthMap removed - not implemented in MetalDitherer

// MARK: - Helper Extensions

extension MetalDitherer {
    func convertTextureToUIImage(_ texture: MTLTexture) -> UIImage? {
        let width = texture.width
        let height = texture.height

        // Calculate bytes per pixel based on actual texture format
        let bytesPerPixel: Int
        switch texture.pixelFormat {
        case .bgra8Unorm, .bgra8Unorm_srgb, .rgba8Unorm, .rgba8Unorm_srgb:
            bytesPerPixel = 4
        case .rgba16Unorm, .rgba16Float:
            bytesPerPixel = 8
        case .rgba32Float:
            bytesPerPixel = 16
        case .r32Float:
            bytesPerPixel = 4
        default:
            // Handle unknown pixel formats by attempting to calculate based on raw value
            let rawValue = texture.pixelFormat.rawValue
            if rawValue >= 70 && rawValue <= 85 {
                // Likely 8-bit formats (BGRA8, RGBA8 variants)
                bytesPerPixel = 4
                print("[ImageProcessor] Handling unknown 8-bit pixel format \(rawValue) as 4 bytes per pixel")
            } else if rawValue >= 100 && rawValue <= 120 {
                // Likely 16-bit formats (RGBA16 variants)
                bytesPerPixel = 8
                print("[ImageProcessor] Handling unknown 16-bit pixel format \(rawValue) as 8 bytes per pixel")
            } else {
                print("[ImageProcessor] Unsupported pixel format: \(texture.pixelFormat) (raw value: \(rawValue))")
                return nil
            }
        }

        // Calculate bytes per row with proper alignment (Metal requires 64-byte alignment)
        let unalignedBytesPerRow = width * bytesPerPixel
        let alignment = 64
        let bytesPerRow = ((unalignedBytesPerRow + alignment - 1) / alignment) * alignment

        // Allocate buffer for pixel data using safer approach
        let bufferSize = bytesPerRow * height
        let pixelData = UnsafeMutableRawPointer.allocate(byteCount: bufferSize, alignment: alignment)
        defer { pixelData.deallocate() }

        // Copy texture data to buffer
        let region = MTLRegionMake2D(0, 0, width, height)
        do {
            texture.getBytes(pixelData, bytesPerRow: bytesPerRow, from: region, mipmapLevel: 0)
        } catch {
            print("[ImageProcessor] Failed to read texture data: \(error)")
            print("[ImageProcessor] Texture usage flags: \(texture.usage)")
            print("[ImageProcessor] Texture pixel format: \(texture.pixelFormat)")
            print("[ImageProcessor] Texture dimensions: \(width)x\(height)")
            return nil
        }

        // Create data object that manages its own memory
        let data = Data(bytesNoCopy: pixelData, count: bufferSize, deallocator: .none)

        // Configure bitmap info based on pixel format
        let bitmapInfo: CGBitmapInfo
        let colorSpace: CGColorSpace

        switch texture.pixelFormat {
        case .bgra8Unorm, .bgra8Unorm_srgb:
            // BGRA: Alpha first, little endian byte order
            bitmapInfo = CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)
            colorSpace = CGColorSpaceCreateDeviceRGB()
        case .rgba8Unorm, .rgba8Unorm_srgb:
            // RGBA: Alpha last, big endian byte order
            bitmapInfo = CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue)
            colorSpace = CGColorSpaceCreateDeviceRGB()
        case .rgba16Unorm, .rgba16Float:
            // 16-bit RGBA formats
            bitmapInfo = CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder16Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue)
            colorSpace = CGColorSpaceCreateDeviceRGB()
        case .rgba32Float:
            // 32-bit float RGBA
            bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
            colorSpace = CGColorSpaceCreateDeviceRGB()
        case .r32Float:
            // Single channel float
            bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue)
            colorSpace = CGColorSpaceCreateDeviceGray()
        default:
            // Fallback for unknown formats - assume RGB with premultiplied alpha
            let rawValue = texture.pixelFormat.rawValue
            if rawValue >= 70 && rawValue <= 85 {
                // Likely 8-bit RGB formats
                bitmapInfo = CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)
                colorSpace = CGColorSpaceCreateDeviceRGB()
                print("[ImageProcessor] Using fallback RGB bitmap info for pixel format \(rawValue)")
            } else if rawValue >= 100 && rawValue <= 120 {
                // Likely 16-bit formats
                bitmapInfo = CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder16Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue)
                colorSpace = CGColorSpaceCreateDeviceRGB()
                print("[ImageProcessor] Using fallback 16-bit RGB bitmap info for pixel format \(rawValue)")
            } else {
                print("[ImageProcessor] Unsupported pixel format for bitmap info: \(texture.pixelFormat) (raw value: \(rawValue))")
                return nil
            }
        }

        // Create CGImage with format-appropriate parameters
        let bitsPerComponent: Int
        let bitsPerPixel: Int

        switch texture.pixelFormat {
        case .bgra8Unorm, .bgra8Unorm_srgb, .rgba8Unorm, .rgba8Unorm_srgb:
            bitsPerComponent = 8
            bitsPerPixel = 32
        case .rgba16Unorm, .rgba16Float:
            bitsPerComponent = 16
            bitsPerPixel = 64
        case .rgba32Float:
            bitsPerComponent = 32
            bitsPerPixel = 128
        case .r32Float:
            bitsPerComponent = 32
            bitsPerPixel = 32
        default:
            // Fallback for unknown formats based on calculated bytes per pixel
            let rawValue = texture.pixelFormat.rawValue
            if rawValue >= 70 && rawValue <= 85 {
                // Likely 8-bit RGB formats
                bitsPerComponent = 8
                bitsPerPixel = 32
                print("[ImageProcessor] Using fallback 8-bit CGImage parameters for pixel format \(rawValue)")
            } else if rawValue >= 100 && rawValue <= 120 {
                // Likely 16-bit formats
                bitsPerComponent = 16
                bitsPerPixel = 64
                print("[ImageProcessor] Using fallback 16-bit CGImage parameters for pixel format \(rawValue)")
            } else {
                print("[ImageProcessor] Unsupported pixel format for CGImage creation: \(texture.pixelFormat) (raw value: \(rawValue))")
                return nil
            }
        }

        guard let cgImage = CGImage(
            width: width,
            height: height,
            bitsPerComponent: bitsPerComponent,
            bitsPerPixel: bitsPerPixel,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo,
            provider: CGDataProvider(data: data as CFData)!,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        ) else {
            print("[ImageProcessor] Failed to create CGImage")
            return nil
        }

        return UIImage(cgImage: cgImage)
    }
}

// MARK: - UIImage Flip Extension

extension UIImage {
    func flippedVertically() -> UIImage {
        UIGraphicsBeginImageContextWithOptions(size, false, scale)
        defer { UIGraphicsEndImageContext() }

        guard let context = UIGraphicsGetCurrentContext(), let cgImage = cgImage else {
            return self
        }

        // Flip the context vertically
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1.0, y: -1.0)

        // Draw the image
        context.draw(cgImage, in: CGRect(origin: .zero, size: size))

        return UIGraphicsGetImageFromCurrentImageContext() ?? self
    }
}
