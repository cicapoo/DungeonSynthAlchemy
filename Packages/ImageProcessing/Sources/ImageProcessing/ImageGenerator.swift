import MetalKit
import MetalPerformanceShaders
import SwiftUI

// Simple color struct for Metal compatibility
public struct ColorRGB {
    public let red: Float
    public let green: Float
    public let blue: Float

    public init(red: Float, green: Float, blue: Float) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    public init(_ color: Color) {
        // Extract RGB components from SwiftUI Color
        let uiColor = UIColor(color)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        uiColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        self.red = Float(red)
        self.green = Float(green)
        self.blue = Float(blue)
    }
}

@MainActor
public final class ImageGenerator {
    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue

    // 09?;09=K
    private var linearGradientPipeline: MTLComputePipelineState!
    private var radialGradientPipeline: MTLComputePipelineState!
    private var noisePipeline: MTLComputePipelineState!
    private var checkerboardPipeline: MTLComputePipelineState!
    private var plasmaV4Pipeline: MTLComputePipelineState!
    private var synthGridV4Pipeline: MTLComputePipelineState!
    private var noiseV4Pipeline: MTLComputePipelineState!
    private var cellularAutomataV4Pipeline: MTLComputePipelineState!

    /// Convenience initializer using default Metal device
    public convenience init() throws {
        guard let device = MTLCreateSystemDefaultDevice() else {
            throw NSError(domain: "ImageGenerator", code: -1, userInfo: [NSLocalizedDescriptionKey: "Metal not supported"])
        }
        try self.init(device: device)
    }

    public init(device: MTLDevice) throws {
        self.device = device
        guard let queue = device.makeCommandQueue() else {
            throw NSError(domain: "ImageGenerator", code: -2, userInfo: [NSLocalizedDescriptionKey: "Failed to create Metal command queue"])
        }
        self.commandQueue = queue

        try setupPipelines()
    }

    /// Convert MTLTexture to UIImage
    public func convertTextureToUIImage(_ texture: MTLTexture) -> UIImage? {
        let width = texture.width
        let height = texture.height

        // Calculate bytes per row with 64-byte alignment (Metal standard)
        let bytesPerPixel = 4 // RGBA8 = 4 bytes per pixel
        let unalignedBytesPerRow = width * bytesPerPixel
        let alignment = 64
        let bytesPerRow = ((unalignedBytesPerRow + alignment - 1) / alignment) * alignment

        // Allocate buffer for pixel data
        let bufferSize = bytesPerRow * height
        let pixelBuffer = UnsafeMutableRawPointer.allocate(byteCount: bufferSize, alignment: alignment)
        defer { pixelBuffer.deallocate() }

        // Copy texture data to buffer
        let region = MTLRegionMake2D(0, 0, width, height)
        texture.getBytes(pixelBuffer, bytesPerRow: bytesPerRow, from: region, mipmapLevel: 0)

        // Create CGDataProvider from the pixel buffer
        guard let dataProvider = CGDataProvider(dataInfo: nil, data: pixelBuffer, size: bufferSize, releaseData: { _, _, _ in }) else {
            return nil
        }

        // Configure bitmap info based on pixel format
        let bitmapInfo: CGBitmapInfo
        let colorSpace: CGColorSpace

        switch texture.pixelFormat {
        case .rgba8Unorm:
            // RGBA: Alpha last, big endian byte order
            bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)
            colorSpace = CGColorSpaceCreateDeviceRGB()

        case .bgra8Unorm:
            // BGRA: Alpha first, little endian byte order
            bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
            colorSpace = CGColorSpaceCreateDeviceRGB()

        default:
            print("[ImageGenerator] Unsupported pixel format: \(texture.pixelFormat)")
            return nil
        }

        // Create CGImage
        guard let cgImage = CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,           // 8 bits per color component
            bitsPerPixel: 32,              // 32 bits per pixel (4 channels x 8 bits)
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo,
            provider: dataProvider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        ) else {
            print("[ImageGenerator] Failed to create CGImage")
            return nil
        }

        // Convert to UIImage
        return UIImage(cgImage: cgImage)
    }

    private func setupPipelines() throws {
        // Load Metal library from package bundle
        let library: MTLLibrary
        if let packageLibrary = try? device.makeDefaultLibrary(bundle: Bundle.module) {
            library = packageLibrary
        } else if let mainLibrary = device.makeDefaultLibrary() {
            library = mainLibrary
        } else {
            throw NSError(domain: "ImageGenerator", code: -2, userInfo: [NSLocalizedDescriptionKey: "Failed to load Metal library"])
        }

        guard let linearGradientFunc = library.makeFunction(name: "generate_linear_gradient") else {
            throw NSError(domain: "ImageGenerator", code: -3, userInfo: [NSLocalizedDescriptionKey: "Missing generate_linear_gradient function"])
        }
        self.linearGradientPipeline = try device.makeComputePipelineState(function: linearGradientFunc)

        guard let radialGradientFunc = library.makeFunction(name: "generate_radial_gradient") else {
            throw NSError(domain: "ImageGenerator", code: -3, userInfo: [NSLocalizedDescriptionKey: "Missing generate_radial_gradient function"])
        }
        self.radialGradientPipeline = try device.makeComputePipelineState(function: radialGradientFunc)

        guard let noiseFunc = library.makeFunction(name: "generate_perlin_noise") else {
            throw NSError(domain: "ImageGenerator", code: -3, userInfo: [NSLocalizedDescriptionKey: "Missing generate_perlin_noise function"])
        }
        self.noisePipeline = try device.makeComputePipelineState(function: noiseFunc)

        guard let checkerboardFunc = library.makeFunction(name: "generate_checkerboard") else {
            throw NSError(domain: "ImageGenerator", code: -3, userInfo: [NSLocalizedDescriptionKey: "Missing generate_checkerboard function"])
        }
        self.checkerboardPipeline = try device.makeComputePipelineState(function: checkerboardFunc)

        guard let plasmaFunc = library.makeFunction(name: "plasmaGenerator_v4") else {
            throw NSError(domain: "ImageGenerator", code: -3, userInfo: [NSLocalizedDescriptionKey: "Missing plasmaGenerator_v4 function"])
        }
        self.plasmaV4Pipeline = try device.makeComputePipelineState(function: plasmaFunc)

        guard let synthGridFunc = library.makeFunction(name: "synthGridGenerator_v4") else {
            throw NSError(domain: "ImageGenerator", code: -3, userInfo: [NSLocalizedDescriptionKey: "Missing synthGridGenerator_v4 function"])
        }
        self.synthGridV4Pipeline = try device.makeComputePipelineState(function: synthGridFunc)

        guard let noiseV4Func = library.makeFunction(name: "generate_perlin_noise_v4") else {
            throw NSError(domain: "ImageGenerator", code: -3, userInfo: [NSLocalizedDescriptionKey: "Missing generate_perlin_noise_v4 function"])
        }
        self.noiseV4Pipeline = try device.makeComputePipelineState(function: noiseV4Func)

        guard let cellularFunc = library.makeFunction(name: "cellularAutomataGenerator_v4") else {
            throw NSError(domain: "ImageGenerator", code: -3, userInfo: [NSLocalizedDescriptionKey: "Missing cellularAutomataGenerator_v4 function"])
        }
        self.cellularAutomataV4Pipeline = try device.makeComputePipelineState(function: cellularFunc)
    }

    // MARK: - Public Methods

    public func generateLinearGradient(width: Int, height: Int, start: ColorRGB, end: ColorRGB) -> MTLTexture? {
        guard let texture = makeTexture(width: width, height: height) else { return nil }

        let commandBuffer = commandQueue.makeCommandBuffer()!
        let encoder = commandBuffer.makeComputeCommandEncoder()!

        var params = GradientParams(
            width: UInt32(width),
            height: UInt32(height),
            color0: float3(start.red, start.green, start.blue),
            color1: float3(end.red, end.green, end.blue)
        )

        let paramsBuffer = device.makeBuffer(length: MemoryLayout<GradientParams>.size, options: [])
        paramsBuffer?.contents().copyMemory(from: &params, byteCount: MemoryLayout<GradientParams>.size)

        encoder.setComputePipelineState(linearGradientPipeline)
        encoder.setTexture(texture, index: 0)
        encoder.setBuffer(paramsBuffer, offset: 0, index: 0)

        let threadsPerGroup = MTLSize(width: 8, height: 8, depth: 1)
        let threadsPerGrid = MTLSize(width: width, height: height, depth: 1)

        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        return texture
    }

    public func generateRadialGradient(width: Int, height: Int, inner: ColorRGB, outer: ColorRGB, centerX: Float = 0.5, centerY: Float = 0.5) -> MTLTexture? {
        guard let texture = makeTexture(width: width, height: height) else { return nil }

        let commandBuffer = commandQueue.makeCommandBuffer()!
        let encoder = commandBuffer.makeComputeCommandEncoder()!

        var params = RadialGradientParams(
            width: UInt32(width),
            height: UInt32(height),
            centerX: centerX,
            centerY: centerY,
            innerColor: float3(inner.red, inner.green, inner.blue),
            outerColor: float3(outer.red, outer.green, outer.blue)
        )

        let paramsBuffer = device.makeBuffer(length: MemoryLayout<RadialGradientParams>.size, options: [])
        paramsBuffer?.contents().copyMemory(from: &params, byteCount: MemoryLayout<RadialGradientParams>.size)

        encoder.setComputePipelineState(radialGradientPipeline)
        encoder.setTexture(texture, index: 0)
        encoder.setBuffer(paramsBuffer, offset: 0, index: 0)

        let threadsPerGroup = MTLSize(width: 8, height: 8, depth: 1)
        let threadsPerGrid = MTLSize(width: width, height: height, depth: 1)

        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        return texture
    }

    public func generatePerlinNoise(width: Int, height: Int, scale: Float = 1.0, offset: SIMD2<Float> = .zero) -> MTLTexture? {
        guard let texture = makeTexture(width: width, height: height) else { return nil }

        let commandBuffer = commandQueue.makeCommandBuffer()!
        let encoder = commandBuffer.makeComputeCommandEncoder()!

        var params = NoiseParams(
            width: UInt32(width),
            height: UInt32(height),
            scale: scale,
            offset: float2(offset.x, offset.y)
        )

        let paramsBuffer = device.makeBuffer(length: MemoryLayout<NoiseParams>.size, options: [])
        paramsBuffer?.contents().copyMemory(from: &params, byteCount: MemoryLayout<NoiseParams>.size)

        encoder.setComputePipelineState(noisePipeline)
        encoder.setTexture(texture, index: 0)
        encoder.setBuffer(paramsBuffer, offset: 0, index: 0)

        let threadsPerGroup = MTLSize(width: 8, height: 8, depth: 1)
        let threadsPerGrid = MTLSize(width: width, height: height, depth: 1)

        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        return texture
    }

    public func generateCheckerboard(width: Int, height: Int, cellSize: Int, color0: ColorRGB, color1: ColorRGB) -> MTLTexture? {
        guard let texture = makeTexture(width: width, height: height) else { return nil }

        let commandBuffer = commandQueue.makeCommandBuffer()!
        let encoder = commandBuffer.makeComputeCommandEncoder()!

        var params = CheckerboardParams(
            width: UInt32(width),
            height: UInt32(height),
            cellSize: UInt32(cellSize),
            color0: float3(color0.red, color0.green, color0.blue),
            color1: float3(color1.red, color1.green, color1.blue)
        )

        let paramsBuffer = device.makeBuffer(length: MemoryLayout<CheckerboardParams>.size, options: [])
        paramsBuffer?.contents().copyMemory(from: &params, byteCount: MemoryLayout<CheckerboardParams>.size)

        encoder.setComputePipelineState(checkerboardPipeline)
        encoder.setTexture(texture, index: 0)
        encoder.setBuffer(paramsBuffer, offset: 0, index: 0)

        let threadsPerGroup = MTLSize(width: 8, height: 8, depth: 1)
        let threadsPerGrid = MTLSize(width: width, height: height, depth: 1)

        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        return texture
    }

    // MARK: - Private Helpers

    private func makeTexture(width: Int, height: Int) -> MTLTexture? {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm,
            width: width,
            height: height,
            mipmapped: false
        )
        descriptor.usage = [.shaderRead, .shaderWrite]
        return device.makeTexture(descriptor: descriptor)
    }

    // MARK: - Unified Generation API

    /// Generate a UIImage from a generative source
    /// - Parameters:
    ///   - source: The generative source type
    ///   - size: Target size for the generated image
    ///   - time: Animation time (for animated sources)
    /// - Returns: Generated UIImage
    public func generateUIImage(
        source: GenerativeSource,
        size: CGSize,
        time: Float = 0,
        settings: GenerativeSettings = GenerativeSettings()
    ) async throws -> UIImage {
        let width = Int(size.width)
        let height = Int(size.height)

        let texture: MTLTexture?
        switch source {
        case .none:
            texture = nil
        case .plasma:
            texture = generatePlasmaV4(width: width, height: height, time: time, settings: settings.plasmaSettings)
        case .perlinNoise:
            texture = generatePerlinNoiseV4(width: width, height: height, time: time, scale: 1.0, intensity: 1.0)
        case .meshGradient:
            texture = generateMeshGradient(width: width, height: height, time: time, settings: settings.meshGradientSettings)
        case .synthGrid:
            texture = generateSynthGridV4(width: width, height: height, time: time, settings: settings.synthGridSettings)
        case .cellularAutomata:
            texture = generateCellularAutomataV4(width: width, height: height, time: time, settings: settings.cellularAutomataSettings)
        }

        guard let tex = texture else {
            // Return a placeholder image
            UIGraphicsBeginImageContextWithOptions(size, false, 1.0)
            UIColor.gray.setFill()
            UIRectFill(CGRect(origin: .zero, size: size))
            let image = UIGraphicsGetImageFromCurrentImageContext()!
            UIGraphicsEndImageContext()
            return image
        }

        // Convert texture to UIImage
        return textureToUIImage(tex) ?? UIImage()
    }

    private func textureToUIImage(_ texture: MTLTexture) -> UIImage? {
        let width = texture.width
        let height = texture.height
        let bytesPerRow = width * 4

        var pixelData = [UInt8](repeating: 0, count: width * height * 4)

        texture.getBytes(&pixelData,
                        bytesPerRow: bytesPerRow,
                        from: MTLRegion(origin: MTLOrigin(x: 0, y: 0, z: 0),
                                       size: MTLSize(width: width, height: height, depth: 1)),
                        mipmapLevel: 0)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)

        guard let context = CGContext(data: &pixelData,
                                      width: width,
                                      height: height,
                                      bitsPerComponent: 8,
                                      bytesPerRow: bytesPerRow,
                                      space: colorSpace,
                                      bitmapInfo: bitmapInfo.rawValue),
              let cgImage = context.makeImage() else {
            return nil
        }

        return UIImage(cgImage: cgImage)
    }

    private func generatePlasmaV4(
        width: Int,
        height: Int,
        time: Float,
        settings: PlasmaSettings
    ) -> MTLTexture? {
        guard let texture = makeTexture(width: width, height: height) else { return nil }

        let commandBuffer = commandQueue.makeCommandBuffer()!
        let encoder = commandBuffer.makeComputeCommandEncoder()!

        var params = PlasmaParamsV4(
            width: Float(width),
            height: Float(height),
            time: time,
            intensity: settings.intensity,
            frequency: settings.frequency,
            colorShift: settings.colorShift,
            perspective: settings.perspective,
            padding: 0
        )

        let paramsBuffer = device.makeBuffer(length: MemoryLayout<PlasmaParamsV4>.size, options: [])
        paramsBuffer?.contents().copyMemory(from: &params, byteCount: MemoryLayout<PlasmaParamsV4>.size)

        encoder.setComputePipelineState(plasmaV4Pipeline)
        encoder.setTexture(texture, index: 0)
        encoder.setBuffer(paramsBuffer, offset: 0, index: 0)

        let threadsPerGroup = MTLSize(width: 8, height: 8, depth: 1)
        let threadsPerGrid = MTLSize(width: width, height: height, depth: 1)

        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        return texture
    }

    private func generateSynthGridV4(
        width: Int,
        height: Int,
        time: Float,
        settings: SynthGridSettings
    ) -> MTLTexture? {
        guard let texture = makeTexture(width: width, height: height) else { return nil }

        let commandBuffer = commandQueue.makeCommandBuffer()!
        let encoder = commandBuffer.makeComputeCommandEncoder()!

        let horizon = min(max(settings.horizon, 0.05), 0.95)

        var params = SynthGridParamsV4(
            width: Float(width),
            height: Float(height),
            time: time,
            intensity: settings.intensity,
            gridFrequency: settings.gridFrequency,
            waveAmplitude: settings.waveAmplitude,
            waveFrequency: settings.waveFrequency,
            perspective: settings.perspective,
            horizon: horizon,
            glowIntensity: settings.glowIntensity,
            padding: 0
        )

        let paramsBuffer = device.makeBuffer(length: MemoryLayout<SynthGridParamsV4>.size, options: [])
        paramsBuffer?.contents().copyMemory(from: &params, byteCount: MemoryLayout<SynthGridParamsV4>.size)

        encoder.setComputePipelineState(synthGridV4Pipeline)
        encoder.setTexture(texture, index: 0)
        encoder.setBuffer(paramsBuffer, offset: 0, index: 0)

        let threadsPerGroup = MTLSize(width: 8, height: 8, depth: 1)
        let threadsPerGrid = MTLSize(width: width, height: height, depth: 1)

        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        return texture
    }

    private func generatePerlinNoiseV4(
        width: Int,
        height: Int,
        time: Float,
        scale: Float,
        intensity: Float,
        octaves: Float = 4,
        persistence: Float = 0.5
    ) -> MTLTexture? {
        guard let texture = makeTexture(width: width, height: height) else { return nil }

        let commandBuffer = commandQueue.makeCommandBuffer()!
        let encoder = commandBuffer.makeComputeCommandEncoder()!

        var params = NoiseParamsV4(
            width: Float(width),
            height: Float(height),
            scale: max(0.1, scale),
            time: time,
            intensity: max(0.0, intensity),
            octaves: max(1.0, octaves),
            persistence: min(max(persistence, 0.2), 0.9)
        )

        let paramsBuffer = device.makeBuffer(length: MemoryLayout<NoiseParamsV4>.size, options: [])
        paramsBuffer?.contents().copyMemory(from: &params, byteCount: MemoryLayout<NoiseParamsV4>.size)

        encoder.setComputePipelineState(noiseV4Pipeline)
        encoder.setTexture(texture, index: 0)
        encoder.setBuffer(paramsBuffer, offset: 0, index: 0)

        let threadsPerGroup = MTLSize(width: 8, height: 8, depth: 1)
        let threadsPerGrid = MTLSize(width: width, height: height, depth: 1)

        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        return texture
    }

    private func generateCellularAutomataV4(
        width: Int,
        height: Int,
        time: Float,
        settings: CellularAutomataSettings
    ) -> MTLTexture? {
        guard let outputTexture = makeTexture(width: width, height: height),
              let seedTexture = generatePerlinNoiseV4(
                width: width,
                height: height,
                time: settings.ruleSeed * 10.0,
                scale: max(0.5, 60.0 / max(settings.cellSize, 1.0)),
                intensity: min(max(settings.initialDensity, 0.05), 1.0),
                octaves: 3,
                persistence: 0.6
              ) else {
            return nil
        }

        let commandBuffer = commandQueue.makeCommandBuffer()!
        let encoder = commandBuffer.makeComputeCommandEncoder()!

        let cellSize = max(1.0, 60.0 / max(settings.cellSize, 1.0))
        var params = CellularAutomataParamsV4(
            width: Float(width),
            height: Float(height),
            time: time,
            ruleSeed: settings.ruleSeed,
            evolutionRate: settings.evolutionRate,
            initialDensity: settings.initialDensity,
            cellSize: cellSize,
            padding: 0
        )

        let paramsBuffer = device.makeBuffer(length: MemoryLayout<CellularAutomataParamsV4>.size, options: [])
        paramsBuffer?.contents().copyMemory(from: &params, byteCount: MemoryLayout<CellularAutomataParamsV4>.size)

        encoder.setComputePipelineState(cellularAutomataV4Pipeline)
        encoder.setTexture(seedTexture, index: 0)
        encoder.setTexture(outputTexture, index: 1)
        encoder.setBuffer(paramsBuffer, offset: 0, index: 0)

        let threadsPerGroup = MTLSize(width: 8, height: 8, depth: 1)
        let threadsPerGrid = MTLSize(width: width, height: height, depth: 1)

        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        return outputTexture
    }

    private func generateMeshGradient(
        width: Int,
        height: Int,
        time: Float,
        settings: MeshGradientSettings
    ) -> MTLTexture? {
        let intensity = min(max(settings.intensity, 0.0), 1.5)
        let baseA = ColorRGB(red: 0.2 + 0.3 * intensity, green: 0.1, blue: 0.5 + 0.2 * intensity)
        let baseB = ColorRGB(red: 0.9, green: 0.3 + 0.2 * intensity, blue: 0.4)

        if let first = settings.controlPoints.first {
            let inner = ColorRGB(first.color)
            let outer = settings.controlPoints.dropFirst().first.map { ColorRGB($0.color) } ?? baseB
            let center = first.position
            return generateRadialGradient(
                width: width,
                height: height,
                inner: inner,
                outer: outer,
                centerX: Float(center.x),
                centerY: Float(center.y)
            )
        }

        return generateLinearGradient(width: width, height: height, start: baseA, end: baseB)
    }
}

// MARK: - Parameter Structures

struct GradientParams {
    var width: UInt32
    var height: UInt32
    var color0: float3
    var color1: float3
}

struct NoiseParamsV4 {
    var width: Float
    var height: Float
    var scale: Float
    var time: Float
    var intensity: Float
    var octaves: Float
    var persistence: Float
}

struct RadialGradientParams {
    var width: UInt32
    var height: UInt32
    var centerX: Float
    var centerY: Float
    var innerColor: float3
    var outerColor: float3
}

struct NoiseParams {
    var width: UInt32
    var height: UInt32
    var scale: Float
    var offset: float2
}

struct CheckerboardParams {
    var width: UInt32
    var height: UInt32
    var cellSize: UInt32
    var color0: float3
    var color1: float3
}
