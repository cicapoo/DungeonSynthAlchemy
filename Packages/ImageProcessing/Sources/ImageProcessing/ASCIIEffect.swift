//
//  ASCIIEffect.swift
//  Dungeon Synth Alchemy
//
//  UNIFIED ASCII ART EFFECT SYSTEM - COMPLETE CONSOLIDATION
//  Single comprehensive file containing all ASCII functionality
//  Eliminates conflicts between multiple implementations
//
//  Features:
//  - Complete ASCII processor with embedded Metal shaders
//  - Unified ASCII atlas generation
//  - Multiple character sets and rendering modes
//  - Color preservation and enhancement
//  - Professional performance optimizations
//  - MetalDitherer integration via extension
//
//  Consolidated from: MetalDitherer, TextureResourceManager, Shaders.metal
//  Created: January 23, 2026
//

import Foundation
import Metal
import MetalKit
import MetalPerformanceShaders
import CoreGraphics
import CoreText

// MARK: - Parameter Structures

/// Unified ASCII parameters structure (replaces all legacy params)
public struct ASCIIEffectParams: Sendable {
    var cellSize: UInt32
    var glyphW: UInt32
    var glyphH: UInt32
    var atlasCols: UInt32
    var glyphCount: UInt32
    var colorMode: UInt32      // 0=B&W, 1=color
    var threshold: Float
    var glyphStyle: UInt32     // 0=standard, 1=dense, 2=minimal, 3=blocks
    var invertLuma: UInt32
    var width: Float
    var height: Float
    var minLuma: Float
    var maxLuma: Float
    var lumaStep: Float
    var readabilityBoost: Float
    var detailPreservation: Float
    var edgeEnhancement: Float
    var colorIntensity: Float
}

// MARK: - ASCII Character Sets

/// ASCII character ramps sorted by visual density (darkest to lightest)
public enum ASCIICharacterSet {
    case standard   // Standard ASCII characters
    case dense      // Extended dense characters
    case minimal    // Minimal block characters
    case blocks     // Block characters only

    var characters: [String] {
        switch self {
        case .standard:
            return [
                "@", "#", "M", "W", "8", "%", "B", "&",
                "$", "Q", "K", "X", "0", "Z", "d", "O",
                "G", "U", "b", "D", "N", "m", "w", "q",
                "9", "6", "p", "h", "k", "a", "o", "5",
                "S", "A", "P", "R", "H", "3", "2", "y",
                "e", "j", "4", "C", "F", "L", "T", "f",
                "x", "V", "J", "Y", "7", "n", "u", "s",
                "z", "r", "l", "c", "t", "1", "i", "v",
                "{", "}", "[", "]", "(", ")", "|", "/",
                "\\", "?", "!", "*", "+", "=", "<", ">",
                ";", ":", ",", ".", "-", "_", "~", "`",
                "^", "\"", "'", " ", " ", " ", " ", " "
            ]
        case .dense:
            return [
                "@", "#", "M", "W", "8", "%", "B", "&",
                "$", "Q", "K", "X", "0", "Z", "d", "O",
                "G", "U", "b", "D", "N", "m", "w", "q",
                "9", "6", "p", "h", "k", "a", "o", "5",
                "S", "A", "P", "R", "H", "3", "2", "y",
                "e", "j", "4", "C", "F", "L", "T", "f",
                "x", "V", "J", "Y", "7", "n", "u", "s",
                "z", "r", "l", "c", "t", "1", "i", "v"
            ]
        case .minimal:
            return ["█", "▓", "▒", "░", " "]
        case .blocks:
            return ["█", "▓", "▒", "░", " "]
        }
    }
}

// MARK: - Texture Atlas Generation

/// ASCII Character Atlas Generator
/// Creates a 2048x2048 texture with density-sorted glyphs
public final class ASCIIAtlasGenerator {
    private let atlasSize = 2048
    private let charsPerRow = 16
    private let charsPerColumn = 16
    private let cellSize: Int

    public init() {
        self.cellSize = atlasSize / charsPerRow
    }

    /// Generate ASCII atlas texture for specific character set
    public func generateAtlas(device: MTLDevice, characterSet: ASCIICharacterSet = .standard) -> MTLTexture? {
        let atlasChars = characterSet.characters
        let atlasCellCount = charsPerRow * charsPerColumn

        // Pad with spaces if needed
        let paddedChars = atlasChars + Array(repeating: " ", count: max(0, atlasCellCount - atlasChars.count))

        // Create Core Graphics context for rendering
        let colorSpace = CGColorSpaceCreateDeviceGray()
        guard let context = CGContext(
            data: nil,
            width: atlasSize,
            height: atlasSize,
            bitsPerComponent: 8,
            bytesPerRow: atlasSize,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else {
            print("[ASCIIAtlasGenerator] Failed to create CGContext")
            return nil
        }

        // Clear background (white = brightest)
        context.setFillColor(gray: 1.0, alpha: 1.0)
        context.fill(CGRect(x: 0, y: 0, width: atlasSize, height: atlasSize))

        // Configure text rendering
        context.setFillColor(gray: 0.0, alpha: 1.0) // Black text
        context.textMatrix = .identity
        context.translateBy(x: 0, y: CGFloat(atlasSize)) // Flip coordinate system
        context.scaleBy(x: 1.0, y: -1.0)

        // Use monospace font for consistent spacing
        let fontSize = CGFloat(cellSize) * 0.8 // 80% of cell for padding
        let font = makeAtlasFont(size: fontSize)

        // Render each character into its cell
        for (index, char) in paddedChars.enumerated() {
            let row = index / charsPerRow
            let col = index % charsPerRow
            let x = CGFloat(col * cellSize)
            let y = CGFloat(row * cellSize)

            // Create attributed string for precise rendering
            let attrString = NSAttributedString(
                string: char,
                attributes: [
                    .font: font,
                    .foregroundColor: CGColor(gray: 0.0, alpha: 1.0)
                ]
            )

            let line = CTLineCreateWithAttributedString(attrString)

            // Center character in cell
            let bounds = CTLineGetBoundsWithOptions(line, [])
            let xOffset = (CGFloat(cellSize) - bounds.width) / 2.0
            let yOffset = (CGFloat(cellSize) - bounds.height) / 2.0

            context.saveGState()
            context.textPosition = CGPoint(x: x + xOffset, y: y + yOffset)
            CTLineDraw(line, context)
            context.restoreGState()
        }

        // Convert CGContext to MTLTexture
        guard let cgImage = context.makeImage() else {
            print("[ASCIIAtlasGenerator] Failed to create CGImage")
            return nil
        }

        // Create Metal texture descriptor
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .r8Unorm, // Single-channel grayscale
            width: atlasSize,
            height: atlasSize,
            mipmapped: false
        )
        descriptor.usage = [.shaderRead]

        guard let texture = device.makeTexture(descriptor: descriptor) else {
            print("[ASCIIAtlasGenerator] Failed to create MTLTexture")
            return nil
        }

        // Copy pixel data to Metal texture
        guard let data = cgImage.dataProvider?.data,
              let bytes = CFDataGetBytePtr(data) else {
            print("[ASCIIAtlasGenerator] Failed to extract pixel data")
            return nil
        }

        let bytesPerRow = cgImage.bytesPerRow
        let region = MTLRegionMake2D(0, 0, atlasSize, atlasSize)
        texture.replace(region: region, mipmapLevel: 0, withBytes: bytes, bytesPerRow: bytesPerRow)

        print("[ASCIIAtlasGenerator] ASCII Atlas generated: \(atlasSize)x\(atlasSize) for \(characterSet.characters.count) characters")
        return texture
    }

    private func makeAtlasFont(size: CGFloat) -> CTFont {
        let preferredNames = [
            "Perfect DOS VGA 437",
            "PerfectDOSVGA437",
            "Menlo-Regular",
            "Menlo"
        ]

        for name in preferredNames {
            let font = CTFontCreateWithName(name as CFString, size, nil)
            let postScriptName = CTFontCopyPostScriptName(font) as String
            if postScriptName.caseInsensitiveCompare(name) == .orderedSame {
                return font
            }
        }

        if let fallback = CTFontCreateUIFontForLanguage(.userFixedPitch, size, nil) {
            return fallback
        }
        return CTFontCreateWithName("Menlo" as CFString, size, nil)
    }
}

// MARK: - ASCII Effect Processor

/// Main ASCII effect processor with embedded Metal shaders
public final class ASCIIEffectProcessor {
    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let textureLoader: MTKTextureLoader

    // Cached pipelines and atlas
    private var asciiPipeline: MTLComputePipelineState?
    private var asciiAtlas: MTLTexture?
    private let atlasGenerator = ASCIIAtlasGenerator()

    // Character set management
    private var currentCharacterSet: ASCIICharacterSet = .standard

    public init?(device: MTLDevice) {
        self.device = device
        guard let queue = device.makeCommandQueue() else {
            print("[ASCIIEffectProcessor] Failed to create command queue")
            return nil
        }
        self.commandQueue = queue
        self.textureLoader = MTKTextureLoader(device: device)

        // Initialize Metal pipeline with embedded shader
        guard let library = try? device.makeLibrary(source: asciiShaderSource, options: nil),
              let asciiFunction = library.makeFunction(name: "ascii_art_kernel") else {
            print("[ASCIIEffectProcessor] Failed to create Metal library or function")
            return nil
        }

        do {
            asciiPipeline = try device.makeComputePipelineState(function: asciiFunction)
        } catch {
            print("[ASCIIEffectProcessor] Failed to create pipeline: \(error)")
            return nil
        }
    }

    /// Internal initializer using existing command queue (for MetalDitherer integration)
    internal init?(device: MTLDevice, commandQueue: MTLCommandQueue) {
        self.device = device
        self.commandQueue = commandQueue
        self.textureLoader = MTKTextureLoader(device: device)

        // Initialize Metal pipeline with embedded shader
        guard let library = try? device.makeLibrary(source: asciiShaderSource, options: nil),
              let asciiFunction = library.makeFunction(name: "ascii_art_kernel") else {
            print("[ASCIIEffectProcessor] Failed to create Metal library or function")
            return nil
        }

        do {
            asciiPipeline = try device.makeComputePipelineState(function: asciiFunction)
        } catch {
            print("[ASCIIEffectProcessor] Failed to create pipeline: \(error)")
            return nil
        }
    }

    /// Apply ASCII effect with color preservation
    public func applyASCIIColor(
        to inputTexture: MTLTexture,
        settings: ASCIISettings,
        paletteColors: [SIMD3<Float>] = [],
        time: Float? = nil
    ) -> MTLTexture? {
        guard settings.style != .none else {
            return inputTexture
        }

        let analysis = analyzeTexture(inputTexture, settings: settings)
        let effectiveStyle = selectEffectiveStyle(analysis: analysis, settings: settings)
        let characterSet = selectOptimalCharacterSet(analysis: analysis, settings: settings, effectiveStyle: effectiveStyle)

        // Ensure we have the correct atlas for the character set
        if characterSet != currentCharacterSet || asciiAtlas == nil {
            asciiAtlas = atlasGenerator.generateAtlas(device: device, characterSet: characterSet)
            currentCharacterSet = characterSet
            if asciiAtlas == nil {
                print("[ASCIIEffectProcessor] Failed to generate ASCII atlas")
                return nil
            }
        }

        guard let asciiAtlas = asciiAtlas,
              let asciiPipeline = asciiPipeline else {
            return nil
        }

        guard let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeComputeCommandEncoder() else {
            return nil
        }

        // Create output texture
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: inputTexture.pixelFormat,
            width: inputTexture.width,
            height: inputTexture.height,
            mipmapped: false
        )
        descriptor.usage = [.shaderRead, .shaderWrite]
        guard let outputTexture = device.makeTexture(descriptor: descriptor) else {
            return nil
        }

        // Set up compute pipeline
        encoder.setComputePipelineState(asciiPipeline)
        encoder.setTexture(inputTexture, index: 0)
        encoder.setTexture(outputTexture, index: 1)
        encoder.setTexture(asciiAtlas, index: 2)

        // Configure parameters
        let computedCellSize = calculateOptimalCellSize(inputTexture, settings: settings, analysis: analysis)
        let safeCellSize = UInt32(max(4, min(20, computedCellSize)))
        let atlasCols: UInt32 = 16
        let glyphSize: UInt32 = 2048 / atlasCols
        let glyphCount: UInt32 = UInt32(max(1, characterSet.characters.count))

        let glyphStyle: UInt32
        switch effectiveStyle {
        case .standard: glyphStyle = 0
        case .none: glyphStyle = 0
        case .dense: glyphStyle = 1
        case .minimal: glyphStyle = 2
        }
        let finalGlyphStyle: UInt32 = characterSet == .blocks ? 3 : glyphStyle

        let thresholds = analysis?.thresholds ?? defaultThresholds
        let readabilityBoost = clamp01(settings.readabilityBoost)
        let minLuma = lerp(defaultThresholds.min, thresholds.min, readabilityBoost)
        let maxLuma = lerp(defaultThresholds.max, thresholds.max, readabilityBoost)
        let lumaStep = lerp(defaultThresholds.step, thresholds.step, readabilityBoost)
        let glyphThreshold = lerp(0.2, 0.35, readabilityBoost)

        var params = ASCIIEffectParams(
            cellSize: safeCellSize,
            glyphW: glyphSize,
            glyphH: glyphSize,
            atlasCols: atlasCols,
            glyphCount: glyphCount,
            colorMode: settings.colorMode ? 1 : 0,
            threshold: glyphThreshold,
            glyphStyle: finalGlyphStyle,
            invertLuma: settings.inverted ? 1 : 0,
            width: Float(inputTexture.width),
            height: Float(inputTexture.height),
            minLuma: minLuma,
            maxLuma: maxLuma,
            lumaStep: max(0.02, lumaStep),
            readabilityBoost: readabilityBoost,
            detailPreservation: clamp01(settings.detailPreservation),
            edgeEnhancement: clamp01(settings.edgeEnhancement),
            colorIntensity: clamp01(settings.colorIntensity)
        )
        encoder.setBytes(&params, length: MemoryLayout<ASCIIEffectParams>.stride, index: 0)

        let palette = paletteColors.isEmpty ? [SIMD3<Float>](repeating: .zero, count: 1) : paletteColors
        let paletteBuffer = device.makeBuffer(
            bytes: palette,
            length: palette.count * MemoryLayout<SIMD3<Float>>.stride,
            options: .storageModeShared
        )
        encoder.setBuffer(paletteBuffer, offset: 0, index: 1)

        var paletteCount = UInt32(paletteColors.count)
        encoder.setBytes(&paletteCount, length: MemoryLayout<UInt32>.stride, index: 2)

        // Dispatch threads
        let w = asciiPipeline.threadExecutionWidth
        let h = asciiPipeline.maxTotalThreadsPerThreadgroup / w
        let threadsPerGroup = MTLSize(width: w, height: h, depth: 1)
        let threadsPerGrid = MTLSize(width: outputTexture.width, height: outputTexture.height, depth: 1)
        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)

        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        return outputTexture
    }

    private typealias Thresholds = (min: Float, max: Float, step: Float)

    private struct ASCIIAnalysis {
        let thresholds: Thresholds
        let contentComplexity: Float
        let edgeDensity: Float
        let lumaVariance: Float
        let contentType: ContentAnalysis
    }

    private let defaultThresholds: Thresholds = (min: 0.05, max: 0.95, step: 0.08)
    private let analysisSampleSize = 64

    private func analyzeTexture(_ texture: MTLTexture, settings: ASCIISettings) -> ASCIIAnalysis? {
        let needsAnalysis = settings.readabilityBoost > 0.01 ||
        settings.cellSizeStrategy != .fixed ||
        settings.contentAnalysis == .automatic ||
        settings.detailPreservation > 0.01 ||
        settings.edgeEnhancement > 0.01

        guard needsAnalysis else { return nil }
        guard let downscaled = downscaleTexture(texture, to: analysisSampleSize),
              let pixelData = readPixelBytes(from: downscaled) else {
            return nil
        }

        let width = downscaled.width
        let height = downscaled.height
        let pixelCount = max(1, width * height)
        let bytesPerPixel = pixelData.bytesPerPixel

        var lumas = [Float](repeating: 0, count: pixelCount)
        var histogram = [Int](repeating: 0, count: 256)
        var sum: Float = 0

        for y in 0..<height {
            let rowStart = y * width * bytesPerPixel
            for x in 0..<width {
                let index = rowStart + x * bytesPerPixel
                let (r, g, b) = pixelData.colorAt(index: index)
                let luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
                let clampedLuma = min(max(luma, 0.0), 1.0)
                lumas[y * width + x] = clampedLuma
                sum += clampedLuma
                let bin = min(255, max(0, Int(clampedLuma * 255.0 + 0.5)))
                histogram[bin] += 1
            }
        }

        let mean = sum / Float(pixelCount)
        var varianceSum: Float = 0
        for luma in lumas {
            let diff = luma - mean
            varianceSum += diff * diff
        }
        let variance = varianceSum / Float(pixelCount)

        var edgeSum: Float = 0
        if width > 1 && height > 1 {
            for y in 0..<(height - 1) {
                for x in 0..<(width - 1) {
                    let idx = y * width + x
                    let luma = lumas[idx]
                    edgeSum += abs(luma - lumas[idx + 1])
                    edgeSum += abs(luma - lumas[idx + width])
                }
            }
        }
        let edgeDivisor = max(1.0, Float((width - 1) * (height - 1) * 2))
        let edgeDensity = min(1.0, edgeSum / edgeDivisor)

        let complexity = min(1.0, max(0.0, edgeDensity * 0.7 + variance * 1.3))
        let thresholds = calculateAdaptiveThresholds(from: histogram)
        let aspectRatio = Float(texture.width) / max(1.0, Float(texture.height))
        let contentType = analyzeContentType(
            aspectRatio: aspectRatio,
            edgeDensity: edgeDensity,
            variance: variance,
            settings: settings
        )

        return ASCIIAnalysis(
            thresholds: thresholds,
            contentComplexity: complexity,
            edgeDensity: edgeDensity,
            lumaVariance: variance,
            contentType: contentType
        )
    }

    private func downscaleTexture(_ texture: MTLTexture, to size: Int) -> MTLTexture? {
        let maxDimension = max(1, size)
        let width = Double(texture.width)
        let height = Double(texture.height)
        let scale = min(1.0, min(Double(maxDimension) / width, Double(maxDimension) / height))
        let targetWidth = max(1, Int(round(width * scale)))
        let targetHeight = max(1, Int(round(height * scale)))
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: texture.pixelFormat,
            width: targetWidth,
            height: targetHeight,
            mipmapped: false
        )
        descriptor.usage = [.shaderRead, .shaderWrite]
        guard let output = device.makeTexture(descriptor: descriptor),
              let commandBuffer = commandQueue.makeCommandBuffer() else {
            return nil
        }

        let scaler = MPSImageBilinearScale(device: device)
        var transform = MPSScaleTransform(
            scaleX: Double(targetWidth) / Double(texture.width),
            scaleY: Double(targetHeight) / Double(texture.height),
            translateX: 0,
            translateY: 0
        )
        withUnsafePointer(to: &transform) { pointer in
            scaler.scaleTransform = pointer
            scaler.encode(commandBuffer: commandBuffer, sourceTexture: texture, destinationTexture: output)
        }
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        return output
    }

    private struct PixelData {
        let bytes: [UInt8]
        let bytesPerPixel: Int
        let layout: PixelLayout

        func colorAt(index: Int) -> (Float, Float, Float) {
            switch layout {
            case .bgra:
                let b = Float(bytes[index]) / 255.0
                let g = Float(bytes[index + 1]) / 255.0
                let r = Float(bytes[index + 2]) / 255.0
                return (r, g, b)
            case .rgba:
                let r = Float(bytes[index]) / 255.0
                let g = Float(bytes[index + 1]) / 255.0
                let b = Float(bytes[index + 2]) / 255.0
                return (r, g, b)
            }
        }
    }

    private enum PixelLayout {
        case bgra
        case rgba
    }

    private func readPixelBytes(from texture: MTLTexture) -> PixelData? {
        let pixelFormat = texture.pixelFormat
        let layout: PixelLayout
        switch pixelFormat {
        case .bgra8Unorm, .bgra8Unorm_srgb:
            layout = .bgra
        case .rgba8Unorm, .rgba8Unorm_srgb:
            layout = .rgba
        default:
            return nil
        }

        let bytesPerPixel = 4
        let width = texture.width
        let height = texture.height
        let bytesPerRow = width * bytesPerPixel
        var bytes = [UInt8](repeating: 0, count: bytesPerRow * height)
        let region = MTLRegionMake2D(0, 0, width, height)
        texture.getBytes(&bytes, bytesPerRow: bytesPerRow, from: region, mipmapLevel: 0)
        return PixelData(bytes: bytes, bytesPerPixel: bytesPerPixel, layout: layout)
    }

    private func calculateAdaptiveThresholds(from histogram: [Int]) -> Thresholds {
        let peaks = findHistogramPeaks(histogram)
        if peaks.count >= 4 {
            let minLuma = Float(peaks.first ?? 0) / 255.0
            let maxLuma = Float(peaks.last ?? 255) / 255.0
            let step = Float(peaks[1] - peaks[0]) / 255.0
            if maxLuma > minLuma {
                return (
                    min: max(0.0, minLuma),
                    max: min(1.0, maxLuma),
                    step: max(0.02, step)
                )
            }
        }
        return defaultThresholds
    }

    private func findHistogramPeaks(_ histogram: [Int]) -> [Int] {
        guard let maxValue = histogram.max(), maxValue > 0 else { return [] }
        let minPeakHeight = max(1, Int(Float(maxValue) * 0.05))
        var peaks: [Int] = []
        if histogram.count < 3 { return peaks }
        for i in 1..<(histogram.count - 1) {
            let value = histogram[i]
            if value >= minPeakHeight && value > histogram[i - 1] && value > histogram[i + 1] {
                peaks.append(i)
            }
        }
        return peaks
    }

    private func calculateOptimalCellSize(_ texture: MTLTexture, settings: ASCIISettings, analysis: ASCIIAnalysis?) -> Int {
        switch settings.cellSizeStrategy {
        case .fixed:
            return settings.cellSize
        case .adaptive:
            let complexity = analysis?.contentComplexity ?? 0.5
            let baseSize = settings.cellSize == 0 ? 10 : settings.cellSize
            let scale = 0.7 + complexity * 0.3
            return Int(round(Float(baseSize) * scale))
        case .aspectRatio:
            let aspectRatio = CGFloat(texture.width) / max(1.0, CGFloat(texture.height))
            return Int(min(10.0, 15.0 / max(0.5, aspectRatio)))
        }
    }

    private func selectOptimalCharacterSet(
        analysis: ASCIIAnalysis?,
        settings: ASCIISettings,
        effectiveStyle: ASCIIMode
    ) -> ASCIICharacterSet {
        let contentType = analysis?.contentType ?? settings.contentAnalysis
        switch contentType {
        case .portrait:
            return .dense
        case .landscape:
            return .standard
        case .text:
            return .minimal
        case .abstract:
            return .blocks
        case .automatic:
            return characterSetForStyle(effectiveStyle)
        }
    }

    private func selectEffectiveStyle(analysis: ASCIIAnalysis?, settings: ASCIISettings) -> ASCIIMode {
        guard settings.style == .standard else { return settings.style }
        let contentType = analysis?.contentType ?? settings.contentAnalysis
        switch contentType {
        case .portrait:
            return .dense
        case .landscape:
            return .standard
        case .text:
            return .minimal
        case .abstract:
            return .minimal
        case .automatic:
            return settings.style
        }
    }

    private func analyzeContentType(
        aspectRatio: Float,
        edgeDensity: Float,
        variance: Float,
        settings: ASCIISettings
    ) -> ContentAnalysis {
        if settings.contentAnalysis != .automatic {
            return settings.contentAnalysis
        }
        if edgeDensity > 0.35 && variance < 0.05 {
            return .text
        }
        if aspectRatio > 1.35 {
            return .landscape
        }
        if aspectRatio < 0.75 {
            return .portrait
        }
        if variance < 0.02 {
            return .abstract
        }
        return .landscape
    }

    private func clamp01(_ value: Float) -> Float {
        return min(1.0, max(0.0, value))
    }

    private func lerp(_ start: Float, _ end: Float, _ t: Float) -> Float {
        let clamped = clamp01(t)
        return start + (end - start) * clamped
    }

    /// Clear cached atlas (useful for memory management)
    public func clearCache() {
        asciiAtlas = nil
    }

    public func generatePreview(
        _ image: CGImage,
        settings: ASCIISettings,
        paletteColors: [SIMD3<Float>] = []
    ) -> (original: CGImage, ascii: CGImage)? {
        let options: [MTKTextureLoader.Option: Any] = [
            .textureUsage: MTLTextureUsage.shaderRead.rawValue | MTLTextureUsage.shaderWrite.rawValue,
            .SRGB: false
        ]
        guard let texture = try? textureLoader.newTexture(cgImage: image, options: options),
              let asciiTexture = applyASCIIColor(to: texture, settings: settings, paletteColors: paletteColors),
              let asciiImage = makeCGImage(from: asciiTexture) else {
            return nil
        }

        let comparison = createComparisonImage(original: image, ascii: asciiImage) ?? image
        return (original: comparison, ascii: asciiImage)
    }

    private func makeCGImage(from texture: MTLTexture) -> CGImage? {
        let width = texture.width
        let height = texture.height
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel

        let bitmapInfo: CGBitmapInfo
        switch texture.pixelFormat {
        case .bgra8Unorm, .bgra8Unorm_srgb:
            bitmapInfo = CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)
        case .rgba8Unorm, .rgba8Unorm_srgb:
            bitmapInfo = CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue)
        default:
            return nil
        }

        var bytes = [UInt8](repeating: 0, count: bytesPerRow * height)
        let region = MTLRegionMake2D(0, 0, width, height)
        texture.getBytes(&bytes, bytesPerRow: bytesPerRow, from: region, mipmapLevel: 0)

        let data = Data(bytes)
        guard let provider = CGDataProvider(data: data as CFData) else {
            return nil
        }

        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: bitmapInfo,
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    private func createComparisonImage(original: CGImage, ascii: CGImage) -> CGImage? {
        let width = original.width + ascii.width
        let height = max(original.height, ascii.height)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        context.interpolationQuality = .none
        context.draw(original, in: CGRect(x: 0, y: 0, width: original.width, height: original.height))
        context.draw(ascii, in: CGRect(x: original.width, y: 0, width: ascii.width, height: ascii.height))
        return context.makeImage()
    }

    private func characterSetForStyle(_ style: ASCIIMode) -> ASCIICharacterSet {
        switch style {
        case .standard: return .standard
        case .dense: return .dense
        case .minimal: return .minimal
        case .none: return .standard
        }
    }
}

// MARK: - Embedded Metal Shader Source

/// Metal shader source embedded in Swift for Swift Package compatibility
private let asciiShaderSource = """
#include <metal_stdlib>
using namespace metal;

// MARK: - ASCII Effect Shader

struct ASCIIEffectParams {
    uint cellSize;
    uint glyphW;
    uint glyphH;
    uint atlasCols;
    uint glyphCount;
    uint colorMode;
    float threshold;
    uint glyphStyle;
    uint invertLuma;
    float width;
    float height;
    float minLuma;
    float maxLuma;
    float lumaStep;
    float readabilityBoost;
    float detailPreservation;
    float edgeEnhancement;
    float colorIntensity;
};

inline float calculateLuminance(float3 color) {
    return dot(color, float3(0.2126, 0.7152, 0.0722));
}

inline float detectEdges(
    texture2d<float, access::read> inTexture,
    float3 color,
    uint2 coord,
    uint width,
    uint height
) {
    uint2 rightCoord = uint2(min(coord.x + 1, width - 1), coord.y);
    uint2 downCoord = uint2(coord.x, min(coord.y + 1, height - 1));
    float3 right = inTexture.read(rightCoord).rgb;
    float3 down = inTexture.read(downCoord).rgb;

    float3 gx = right - color;
    float3 gy = down - color;
    return (length(gx) + length(gy)) * 2.0;
}

inline float3 rgbToHsv(float3 c) {
    float4 K = float4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
    float4 p = mix(float4(c.bg, K.wz), float4(c.gb, K.xy), step(c.b, c.g));
    float4 q = mix(float4(p.xyw, c.r), float4(c.r, p.yzx), step(p.x, c.r));
    float d = q.x - min(q.w, q.y);
    float e = 1.0e-10;
    return float3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

inline float3 hsvToRgb(float3 c) {
    float3 p = abs(fract(c.xxx + float3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
    return c.z * mix(float3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

inline float3 processColor(float3 color, float luminance, float colorIntensity) {
    float3 colorPreservation = float3(luminance);

    if (luminance > 0.2 && luminance < 0.8) {
        float3 hsv = rgbToHsv(color);
        hsv.y = min(hsv.y * 1.3, 1.0);
        colorPreservation = hsvToRgb(hsv);
    } else if (luminance > 0.8) {
        float maxChannel = max(max(color.r, color.g), color.b);
        float3 dominant = float3(
            color.r >= maxChannel ? 1.0 : 0.0,
            color.g >= maxChannel ? 1.0 : 0.0,
            color.b >= maxChannel ? 1.0 : 0.0
        );
        colorPreservation = dominant * 0.8;
    }

    return mix(float3(luminance), colorPreservation, clamp(colorIntensity, 0.0, 1.0));
}

inline float3 quantizeToPalette(float3 color, constant float3 *palette, uint paletteCount) {
    if (paletteCount == 0) {
        return color;
    }

    uint closestIndex = 0;
    float minDistance = 1e9;
    for (uint i = 0; i < paletteCount; i++) {
        float3 diff = color - palette[i];
        float distance = dot(diff, diff);
        if (distance < minDistance) {
            minDistance = distance;
            closestIndex = i;
        }
    }
    return palette[closestIndex];
}

kernel void ascii_art_kernel(
    texture2d<float, access::read> inTexture [[texture(0)]],
    texture2d<float, access::write> outTexture [[texture(1)]],
    texture2d<float, access::read> asciiAtlas [[texture(2)]],
    constant ASCIIEffectParams& params [[buffer(0)]],
    constant float3 *palette [[buffer(1)]],
    constant uint &paletteCount [[buffer(2)]],
    uint2 gid [[thread_position_in_grid]]
) {
    uint width = uint(params.width);
    uint height = uint(params.height);
    if (gid.x >= width || gid.y >= height) return;

    uint cellSize = max(params.cellSize, 1u);
    uint2 cellCoord = gid / cellSize;
    uint2 pixelInCell = gid % cellSize;

    uint2 cellCenter = cellCoord * cellSize + cellSize / 2;
    cellCenter.x = min(cellCenter.x, width - 1);
    cellCenter.y = min(cellCenter.y, height - 1);
    float4 cellColor = inTexture.read(cellCenter);

    float luma = calculateLuminance(cellColor.rgb);
    float edgeStrength = detectEdges(inTexture, cellColor.rgb, cellCenter, width, height);
    float edgeBoost = clamp(edgeStrength * params.edgeEnhancement, 0.0, 1.0);
    luma = clamp(luma * (1.0 + edgeBoost * params.detailPreservation), 0.0, 1.0);
    if (params.invertLuma != 0) {
        luma = 1.0 - luma;
    }

    float baseLevels = 10.0;
    switch (params.glyphStyle) {
        case 1: baseLevels = 8.0; break;
        case 2: baseLevels = 6.0; break;
        case 3: baseLevels = 8.0; break;
        default: baseLevels = 10.0; break;
    }

    float minLuma = clamp(params.minLuma, 0.0, 1.0);
    float maxLuma = clamp(params.maxLuma, minLuma + 0.001, 1.0);
    float lumaRange = max(0.001, maxLuma - minLuma);
    float normalized = clamp((luma - minLuma) / lumaRange, 0.0, 1.0);

    float readability = clamp(params.readabilityBoost, 0.0, 1.0);
    float adaptiveLevels = mix(
        baseLevels,
        clamp(round(1.0 / max(params.lumaStep, 0.02)), 4.0, 16.0),
        readability
    );

    float quant = round(normalized * (adaptiveLevels - 1.0)) / (adaptiveLevels - 1.0);
    uint glyphCount = max(params.glyphCount, 1u);
    uint maxIndex = glyphCount - 1u;
    uint atlasIndex = uint(clamp(quant, 0.0, 1.0) * float(maxIndex) + 0.5);
    uint atlasRow = atlasIndex / params.atlasCols;
    uint atlasCol = atlasIndex % params.atlasCols;

    float2 atlasScale = float2(params.glyphW, params.glyphH) / float2(cellSize);
    uint2 atlasPixel = uint2(float2(pixelInCell) * atlasScale);
    uint2 atlasPos = uint2(atlasCol * params.glyphW, atlasRow * params.glyphH) + atlasPixel;

    float glyphValue = asciiAtlas.read(atlasPos).r;

    // Invert mask (atlas has white background, black text)
    float glyphMask = 1.0 - glyphValue;

    // Apply threshold for crisp edges
    float glyphThreshold = clamp(params.threshold, 0.05, 0.9);
    glyphMask = glyphMask > glyphThreshold ? 1.0 : 0.0;

    float3 symbolColor;
    if (params.colorMode != 0) {
        symbolColor = processColor(cellColor.rgb, luma, params.colorIntensity);
    } else {
        // Monochrome mode
        symbolColor = float3(1.0);
    }

    // Final composition: symbol color where glyph exists, black background
    float3 outColor = symbolColor * glyphMask;
    outColor = quantizeToPalette(outColor, palette, paletteCount);
    outTexture.write(float4(outColor, 1.0), gid);
}
"""

// MARK: - ASCIISettings Extension for Compatibility

public extension ASCIISettings {
    /// Convert ASCIIMode to ASCIICharacterSet
    var characterSet: ASCIICharacterSet {
        switch style {
        case .standard: return .standard
        case .dense: return .dense
        case .minimal: return .minimal
        case .none: return .standard
        }
    }
}

// MARK: - ASCIICharacterSet Equatable

extension ASCIICharacterSet: Equatable {}

// MARK: - MetalDitherer ASCII Extension

/// Extension to integrate ASCIIEffectProcessor with MetalDitherer
/// This provides the applyASCIIColor method that ImageProcessor expects
extension MetalDitherer {

    /// Shared ASCII processor instance (lazy initialization)
    private static var sharedASCIIProcessor: ASCIIEffectProcessor?

    /// Apply ASCII art effect to texture
    /// - Parameters:
    ///   - inputTexture: Source texture to process
    ///   - settings: ASCII effect settings (style, cellSize, colorMode, inverted)
    ///   - paletteColors: Palette colors to quantize output (empty disables palette mapping)
    /// - Returns: Processed texture with ASCII art effect, or nil if processing failed
    func applyASCIIColor(
        to inputTexture: MTLTexture,
        settings: ASCIISettings,
        paletteColors: [SIMD3<Float>] = []
    ) -> MTLTexture? {
        // Skip if ASCII is disabled
        guard settings.style != .none else {
            return inputTexture
        }

        // Lazily create ASCII processor if needed
        if MetalDitherer.sharedASCIIProcessor == nil {
            MetalDitherer.sharedASCIIProcessor = ASCIIEffectProcessor(
                device: self.device,
                commandQueue: self.commandQueue
            )
        }

        guard let processor = MetalDitherer.sharedASCIIProcessor else {
            print("[MetalDitherer.applyASCIIColor] Failed to create ASCII processor")
            return nil
        }

        return processor.applyASCIIColor(to: inputTexture, settings: settings, paletteColors: paletteColors)
    }
}
