import Foundation
import Metal
import simd

// MARK: - Dither Settings (v4.9.0)
// Simplified - palette comes from ProcessingSettings.palette (Palette tab)

/// Dither effect settings
/// Palette is passed separately from ProcessingSettings.palette
public struct DitherSettings: Equatable, Sendable, Codable {

    /// Dithering strength (0.0 - 2.0, default 0.8)
    public var strength: Float = 0.8

    /// Saturation boost before dithering (0.0 - 1.0, default 0.3)
    public var saturationBoost: Float = 0.3

    /// Bayer matrix size: только 4 (4x4)
    public var matrixSize: UInt32 = 4

    public init(
        strength: Float = 0.8,
        saturationBoost: Float = 0.3,
        matrixSize: UInt32 = 4
    ) {
        self.strength = strength
        self.saturationBoost = saturationBoost
        self.matrixSize = 4 // Всегда 4x4
    }
}

// MARK: - MetalDitherer Extension

extension MetalDitherer {

    /// Apply ordered (Bayer) dithering with palette
    /// v4.9.0: Single-pass dithering - finds closest palette color directly
    /// - Parameters:
    ///   - inputTexture: Source texture
    ///   - settings: Dither settings (strength, saturationBoost, matrixSize)
    ///   - paletteColors: Palette colors from ProcessingSettings.palette
    ///   - isPreview: Use faster preview mode (4x4 matrix)
    /// - Returns: Dithered texture with palette colors
    func applyDither(
        to inputTexture: MTLTexture,
        settings: DitherSettings,
        paletteColors: [SIMD3<Float>],
        isPreview: Bool = false
    ) -> MTLTexture? {
        guard !paletteColors.isEmpty else {
            print("[DitherEffect] Empty palette")
            return nil
        }

        guard let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeComputeCommandEncoder() else {
            return nil
        }

        // Create output texture
        let outputDescriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: inputTexture.pixelFormat,
            width: inputTexture.width,
            height: inputTexture.height,
            mipmapped: false
        )
        outputDescriptor.usage = [.shaderRead, .shaderWrite]
        // iOS 26: Use memoryless storage for temporary textures
        if #available(iOS 26.0, *) {
            outputDescriptor.storageMode = .memoryless
        }
        guard let outputTexture = device.makeTexture(descriptor: outputDescriptor) else {
            return nil
        }

        // Get dither pipeline
        guard let ditherPipeline = getDitherPipeline(isPreview: isPreview) else {
            print("[DitherEffect] Dither pipeline not available")
            return nil
        }

        encoder.setComputePipelineState(ditherPipeline)
        encoder.setTexture(inputTexture, index: 0)
        encoder.setTexture(outputTexture, index: 1)

        // Create palette buffer
        let paletteBuffer = device.makeBuffer(
            bytes: paletteColors,
            length: paletteColors.count * MemoryLayout<SIMD3<Float>>.stride,
            options: .storageModeShared
        )

        // Set parameters based on preview mode
        if isPreview {
            // Preview kernel: palette at 0, count at 1, strength at 2, saturation at 3
            encoder.setBuffer(paletteBuffer, offset: 0, index: 0)

            var paletteCount = UInt32(paletteColors.count)
            encoder.setBytes(&paletteCount, length: MemoryLayout<UInt32>.stride, index: 1)

            var strength = settings.strength
            encoder.setBytes(&strength, length: MemoryLayout<Float>.stride, index: 2)

            var saturation = settings.saturationBoost
            encoder.setBytes(&saturation, length: MemoryLayout<Float>.stride, index: 3)
        } else {
            // Full kernel: palette at 2, count at 3, strength at 4, saturation at 5, matrixSize at 6
            encoder.setBuffer(paletteBuffer, offset: 0, index: 2)

            var paletteCount = UInt32(paletteColors.count)
            encoder.setBytes(&paletteCount, length: MemoryLayout<UInt32>.stride, index: 3)

            var strength = settings.strength
            encoder.setBytes(&strength, length: MemoryLayout<Float>.stride, index: 4)

            var saturation = settings.saturationBoost
            encoder.setBytes(&saturation, length: MemoryLayout<Float>.stride, index: 5)

            var matrixSize = settings.matrixSize
            encoder.setBytes(&matrixSize, length: MemoryLayout<UInt32>.stride, index: 6)
        }

        dispatchThreads(encoder: encoder, texture: outputTexture, pipeline: ditherPipeline)
        encoder.endEncoding()

        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        return outputTexture
    }

    // MARK: - Private Helpers

    private func getDitherPipeline(isPreview: Bool) -> MTLComputePipelineState? {
        if isPreview {
            return getBayerDitherPreviewPipeline()
        } else {
            return getBayerDitherPipeline()
        }
    }

    private func dispatchThreads(
        encoder: MTLComputeCommandEncoder,
        texture: MTLTexture,
        pipeline: MTLComputePipelineState
    ) {
        let w = pipeline.threadExecutionWidth
        let h = pipeline.maxTotalThreadsPerThreadgroup / w
        let threadsPerGroup = MTLSize(width: w, height: h, depth: 1)
        let threadsPerGrid = MTLSize(width: texture.width, height: texture.height, depth: 1)
        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
    }
}
