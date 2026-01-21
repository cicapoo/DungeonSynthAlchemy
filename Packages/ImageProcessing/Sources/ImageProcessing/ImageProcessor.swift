import MetalKit
import MetalPerformanceShaders
import SwiftUI
import CoreImage

@MainActor
public final class ImageProcessor {
    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let metalDitherer: MetalDitherer?
    private let imageGenerator: ImageGenerator?
    private let ciContext = CIContext()

    public init() {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue() else {
            fatalError("Metal is not supported on this device")
        }
        self.device = device
        self.commandQueue = queue
        self.metalDitherer = MetalDitherer(device: device)
        self.imageGenerator = try? ImageGenerator(device: device)
    }

    // MARK: - Main Processing Method

    public func process(image: UIImage, settings: ProcessingSettings, depthData: Data?) async throws -> UIImage {
        guard let metalDitherer = metalDitherer else {
            throw NSError(domain: "ImageProcessor", code: -1, userInfo: [NSLocalizedDescriptionKey: "Metal not available"])
        }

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

        // Convert UIImage to MTLTexture
        guard let cgImage = sourceImage.cgImage,
              let texture = try? metalDitherer.texture(from: cgImage) else {
            throw NSError(domain: "ImageProcessor", code: -2, userInfo: [NSLocalizedDescriptionKey: "Failed to create texture from image"])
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

        if settings.pixelSize > 1,
           settings.mainEffect == .dither {
            let scale = max(1, settings.pixelSize)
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

        // Apply main effect
        switch settings.mainEffect {
        case .dither:
            let ditherResult = metalDitherer.applyProfessionalDither(
                to: processedTexture,
                paletteColors: settings.palette.colors,
                ditherSettings: settings.ditherSettings
            ) ?? processedTexture
            processedTexture = ditherResult

        case .ascii:
            let asciiResult = metalDitherer.applyASCIIColor(
                to: processedTexture,
                settings: settings.asciiSettings
            ) ?? processedTexture
            processedTexture = asciiResult

        case .glitch:
            let glitchResult = metalDitherer.applyProfessionalGlitch(
                to: processedTexture,
                glitchSettings: settings.glitchSettings,
                time: settings.exportTime ?? 0.0
            ) ?? processedTexture
            processedTexture = glitchResult

        case .bayerDither:
            let bayerResult = metalDitherer.applyBayerDithering(
                to: processedTexture,
                settings: settings.bayerDitherSettings,
                isPreview: settings.exportTime == nil // Use preview mode when not exporting
            ) ?? processedTexture
            processedTexture = bayerResult

        case .original, .vhs:
            // No additional processing for original or VHS (handled in post-effects)
            break
        }

        // Apply post-effects in order
        for effectType in PostEffects.effectOrder {
            switch effectType {
            case .bloom where settings.postEffects.bloom.isEnabled:
                if let bloomResult = metalDitherer.applyAdvancedBloom(
                    to: processedTexture,
                    settings: BloomSettings(
                        isEnabled: settings.postEffects.bloom.isEnabled,
                        threshold: settings.postEffects.bloom.threshold,
                        intensity: settings.postEffects.bloom.intensity,
                        blurRadius: settings.postEffects.bloom.blurRadius,
                        blendAmount: settings.postEffects.bloom.blendAmount
                    ),
                    isPreview: settings.exportTime == nil
                ) {
                    processedTexture = bloomResult
                }

            case .phosphorMask where settings.postEffects.phosphorMask.isEnabled:
                if let phosphorMaskResult = metalDitherer.applyPhosphorMask(
                    to: processedTexture,
                    settings: PhosphorMaskSettings(
                        isEnabled: settings.postEffects.phosphorMask.isEnabled,
                        intensity: Float(settings.postEffects.phosphorMask.intensity),
                        frequency: Float(settings.postEffects.phosphorMask.frequency)
                    )
                ) {
                    processedTexture = phosphorMaskResult
                }

            case .crt where settings.postEffects.crt.isEnabled:
                if let crtResult = metalDitherer.applyProfessionalCRT(
                    to: processedTexture,
                    crtSettings: CRTEffectSettings(
                        algorithm: settings.shader == .megaBezel ? .megaBezel : .royale,
                        curvature: Double(settings.postEffects.crt.intensity),
                        scanlines: Double(settings.postEffects.scanlines.intensity),
                        vignette: 0.38, // Default vignette
                        noise: 0.10,    // Default noise
                        bloomEnabled: true,
                        bloomIntensity: 0.3
                    ),
                    time: settings.exportTime ?? 0.0
                ) {
                    processedTexture = crtResult
                }

            case .lumaBreathing where settings.postEffects.lumaBreathingEnabled:
                if let lumaResult = metalDitherer.applyLumaBreathing(
                    to: processedTexture,
                    speed: settings.postEffects.lumaBreathingSpeed,
                    intensity: settings.postEffects.lumaBreathingIntensity,
                    threshold: settings.postEffects.lumaBreathingThreshold,
                    time: settings.exportTime ?? 0.0
                ) {
                    processedTexture = lumaResult
                }

            default:
                continue
            }
        }



        if didDownscale,
           let upscaled = metalDitherer.applyDitherNearestUpscale(
            to: processedTexture,
            scale: Float(settings.pixelSize),
            targetWidth: Int(originalSize.width),
            targetHeight: Int(originalSize.height)
           ) {
            processedTexture = upscaled
        }

        // Convert back to UIImage
        guard let finalImage = metalDitherer.convertTextureToUIImage(processedTexture) else {
            throw NSError(domain: "ImageProcessor", code: -3, userInfo: [NSLocalizedDescriptionKey: "Failed to convert texture to image"])
        }

        if settings.maskIntensity > 0,
           let ciImage = CIImage(image: finalImage),
           let filter = CIFilter(name: "CISharpenLuminance") {
            filter.setValue(ciImage, forKey: kCIInputImageKey)
            filter.setValue(min(2.0, max(0.0, settings.maskIntensity * 2.0)), forKey: kCIInputSharpnessKey)
            if let outputImage = filter.outputImage,
               let cgImage = ciContext.createCGImage(outputImage, from: outputImage.extent) {
                return UIImage(cgImage: cgImage, scale: finalImage.scale, orientation: finalImage.imageOrientation)
            }
        }

        return finalImage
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