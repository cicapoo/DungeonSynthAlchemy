import CoreImage
import CoreVideo
import Metal
import UIKit

public final class FrameProcessor {
    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let metalDitherer: MetalDitherer
    private let ciContext: CIContext
    private var textureCache: CVMetalTextureCache?

    public init?(device: MTLDevice) {
        self.device = device
        guard let queue = device.makeCommandQueue(),
              let ditherer = MetalDitherer(device: device) else {
            return nil
        }
        self.commandQueue = queue
        self.metalDitherer = ditherer
        self.ciContext = CIContext(mtlDevice: device)
        var cache: CVMetalTextureCache?
        CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, device, nil, &cache)
        self.textureCache = cache
    }

    public func process(pixelBuffer: CVPixelBuffer, settings: ProcessingSettings) -> UIImage? {
        guard let inputTexture = makeTexture(from: pixelBuffer),
              let workingTexture = copyTexture(inputTexture),
              let processed = process(texture: workingTexture, settings: settings),
              let image = metalDitherer.convertTextureToUIImage(processed) else {
            return nil
        }
        return image
    }

    public func process(texture: MTLTexture, settings: ProcessingSettings) -> MTLTexture? {
        var processed = texture

        if let preprocessed = metalDitherer.applyPreprocess(to: processed, settings: settings, depthTexture: nil) {
            processed = preprocessed
        }

        let originalSize = CGSize(width: processed.width, height: processed.height)
        var didDownscale = false
        if settings.pixelSize > 1, settings.mainEffect == .dither {
            let scale = max(1, settings.pixelSize)
            let targetWidth = max(1, processed.width / scale)
            let targetHeight = max(1, processed.height / scale)
            if let downscaled = metalDitherer.downscale(
                texture: processed,
                to: CGSize(width: targetWidth, height: targetHeight)
            ) {
                processed = downscaled
                didDownscale = true
            }
        }

        switch settings.mainEffect {
        case .dither:
            if let ditherResult = metalDitherer.applyDither(
                to: processed,
                settings: settings.ditherSettings,
                paletteColors: settings.palette.colors,
                isPreview: false
            ) {
                processed = ditherResult
            }
        case .ascii:
            if let asciiResult = metalDitherer.applyASCIIColor(
                to: processed,
                settings: settings.asciiSettings,
                paletteColors: settings.palette.colors
            ) {
                processed = asciiResult
            }
        case .glitch:
            if let glitchResult = metalDitherer.applyProfessionalGlitch(
                to: processed,
                glitchSettings: settings.glitchSettings,
                time: settings.exportTime ?? 0.0
            ) {
                processed = glitchResult
            }
        case .original:
            break
        }

        for effectType in PostEffects.effectOrder {
            switch effectType {
            case .bloom where settings.postEffects.bloom.isEnabled:
                if let bloomResult = metalDitherer.applyAdvancedBloom(
                    to: processed,
                    settings: settings.postEffects.bloom
                ) {
                    processed = bloomResult
                }
            case .scanlines where settings.postEffects.scanlines.isEnabled:
                if let scanlinesResult = metalDitherer.applyScanlines(
                    to: processed,
                    settings: settings.postEffects.scanlines
                ) {
                    processed = scanlinesResult
                }
            case .lumaBreathing where settings.postEffects.lumaBreathingEnabled:
                if let lumaResult = metalDitherer.applyLumaBreathing(
                    to: processed,
                    speed: settings.postEffects.lumaBreathingSpeed,
                    intensity: settings.postEffects.lumaBreathingIntensity,
                    threshold: settings.postEffects.lumaBreathingThreshold,
                    time: settings.exportTime ?? 0.0
                ) {
                    processed = lumaResult
                }
            default:
                continue
            }
        }

        if didDownscale,
           let upscaled = metalDitherer.applyDitherNearestUpscale(
            to: processed,
            scale: Float(settings.pixelSize),
            targetWidth: Int(originalSize.width),
            targetHeight: Int(originalSize.height)
           ) {
            processed = upscaled
        }

        if settings.requiresShaderPass,
           let shaderResult = metalDitherer.applyDungeonShaderEffects(
            to: processed,
            settings: settings.shaderPassSettings()
           ) {
            processed = shaderResult
        }

        return processed
    }

    private func makeTexture(from pixelBuffer: CVPixelBuffer) -> MTLTexture? {
        guard let cache = textureCache else { return nil }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        var cvTexture: CVMetalTexture?
        let status = CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault,
            cache,
            pixelBuffer,
            nil,
            .bgra8Unorm,
            width,
            height,
            0,
            &cvTexture
        )
        guard status == kCVReturnSuccess,
              let cvTexture,
              let texture = CVMetalTextureGetTexture(cvTexture) else {
            return nil
        }
        return texture
    }

    private func copyTexture(_ texture: MTLTexture) -> MTLTexture? {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: texture.pixelFormat,
            width: texture.width,
            height: texture.height,
            mipmapped: false
        )
        descriptor.usage = [.shaderRead, .shaderWrite]
        guard let output = device.makeTexture(descriptor: descriptor),
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let blit = commandBuffer.makeBlitCommandEncoder() else {
            return nil
        }
        blit.copy(
            from: texture,
            sourceSlice: 0,
            sourceLevel: 0,
            to: output,
            destinationSlice: 0,
            destinationLevel: 0,
            sliceCount: 1,
            levelCount: 1
        )
        blit.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        return output
    }
}
