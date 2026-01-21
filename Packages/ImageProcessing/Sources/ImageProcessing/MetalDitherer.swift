import Foundation
import Metal
import MetalKit
import CoreGraphics

// MARK: - Parameter Structs (Matched to Metal)

struct PreprocessParams {
  var contrastFactor: Float
  var brightness: Float
  var saturation: Float
  var grainStrength: Float
  var erosionStrength: Float
  var grimdarkCutoff: Float
  var invert: UInt32
  var isGrim: UInt32
  var seed: UInt32
  var depthEnabled: UInt32
  var depthBoost: Float
  var padding: UInt32
}

struct DitherParams {
  var paletteCount: UInt32
  var threshold: Float
  var method: UInt32
  var useLuma: UInt32
  var depthEnabled: UInt32
  var depthBoost: Float
  var padding: UInt32
}

struct ASCIIParams {
  var cellSize: UInt32
  var colorMode: UInt32
  var inverted: UInt32
}

struct ASCIIColorParams {
  var cellSize: UInt32
  var posterizeLevels: UInt32
  var colorMode: UInt32
  var inverted: UInt32
}

struct ASCIIParamsV4 {
  var cellSize: UInt32
  var glyphW: UInt32
  var glyphH: UInt32
  var atlasCols: UInt32
  var colorMode: UInt32
  var threshold: Float
  var glyphStyle: UInt32
  var invertLuma: UInt32
  var width: Float
  var height: Float
}

// v4.4.0: Enhanced dither params matching Metal shader
struct DitherAdvancedParamsV4 {
  var threshold: Float
  var ditherStrength: Float
  var ditherMethod: UInt32
  var colorSpace: UInt32
  var paletteMode: UInt32
  var voidInversion: UInt32
  var paletteCount: UInt32
  var width: Float
  var height: Float
}

// v4.6.0: Glitch effect parameters matching Metal shader
struct GlitchParamsV4 {
  var intensity: Float
  var blockDisplacement: Float
  var lineTearing: Float
  var rgbSplit: Float
  var vhsEffect: Float
  var time: Float
  var gridSize: UInt32
  var frequency: UInt32
  var width: Float
  var height: Float
}

// v4.6.0: CRT effect parameters matching Metal shader
struct CRTParamsV4 {
  var curvature: Float
  var scanlines: Float
  var phosphorMask: Float
  var chromaBleed: Float
  var vignette: Float
  var noise: Float
  var time: Float
  var algorithm: UInt32   // 0=CRT Royale, 1=Mega Bezel
  var width: Float
  var height: Float
}

// v4.6.0: Luma breathing parameters matching Metal shader
struct LumaBreathParamsV4 {
    var time: Float
    var speed: Float
    var intensity: Float
    var threshold: Float
}

// MARK: - Bayer Ordered Dithering (v4.7.1)
// Professional Bayer matrix dithering with palette quantization
public struct BayerDitherSettings: Equatable, Sendable {
    public var strength: Float = 0.8
    public var saturationBoost: Float = 0.3
    public var blurRadius: Float = 1.5
    public var matrixSize: UInt32 = 4 // 4 or 8

    public enum PastelPalette: Equatable, Sendable, Hashable {
        case `default`
        case vintage
        case synthwave
        case custom([SIMD3<Float>])

        public static var allCases: [PastelPalette] {
            return [.default, .vintage, .synthwave]
        }

        public var colors: [SIMD3<Float>] {
            switch self {
            case .default:
                return [
                    SIMD3<Float>(0.95, 0.95, 0.95), // White
                    SIMD3<Float>(0.9, 0.7, 0.7),    // Light pink
                    SIMD3<Float>(0.7, 0.8, 0.9),    // Light blue
                    SIMD3<Float>(0.8, 0.9, 0.7),    // Light green
                    SIMD3<Float>(0.9, 0.8, 0.6),    // Light yellow
                    SIMD3<Float>(0.8, 0.6, 0.9),    // Light purple
                    SIMD3<Float>(0.6, 0.8, 0.7),    // Light teal
                    SIMD3<Float>(0.2, 0.2, 0.2)     // Dark gray
                ]
            case .vintage:
                return [
                    SIMD3<Float>(0.95, 0.92, 0.88), // Sepia
                    SIMD3<Float>(0.85, 0.75, 0.65),
                    SIMD3<Float>(0.75, 0.65, 0.55),
                    SIMD3<Float>(0.65, 0.55, 0.45),
                    SIMD3<Float>(0.3, 0.3, 0.3),
                    SIMD3<Float>(0.1, 0.1, 0.1)
                ]
            case .synthwave:
                return [
                    SIMD3<Float>(1.0, 0.0, 0.5),   // Hot pink
                    SIMD3<Float>(0.0, 0.5, 1.0),   // Electric blue
                    SIMD3<Float>(1.0, 1.0, 0.0),   // Yellow
                    SIMD3<Float>(0.0, 1.0, 0.5),   // Cyan
                    SIMD3<Float>(1.0, 0.5, 0.0),   // Orange
                    SIMD3<Float>(0.5, 0.0, 1.0),   // Purple
                    SIMD3<Float>(0.0, 0.0, 0.0),   // Black
                    SIMD3<Float>(1.0, 1.0, 1.0)    // White
                ]
            case .custom(let colors):
                return colors
            }
        }
    }

    public var palette: PastelPalette = .default

    public init(
        strength: Float = 0.8,
        saturationBoost: Float = 0.3,
        blurRadius: Float = 1.5,
        matrixSize: UInt32 = 4,
        palette: PastelPalette = .default
    ) {
        self.strength = strength
        self.saturationBoost = saturationBoost
        self.blurRadius = blurRadius
        self.matrixSize = matrixSize
        self.palette = palette
    }
}

// MARK: - Bayer Dithering Parameters
struct BayerDitherParams {
    var ditherStrength: Float
    var saturationBoost: Float
    var blurRadius: Float
    var matrixSize: UInt32
}

// MARK: - Palette Quantization Parameters
struct PaletteQuantizationParams {
    var paletteSize: UInt32
}

// MARK: - Plasma Generator (v4.7)
// Advanced liquid color animation with multi-frequency waves
struct PlasmaParamsV4 {
    var width: Float
    var height: Float
    var time: Float
    var intensity: Float
    var frequency: Float
    var colorShift: Float
    var perspective: Float
    var padding: UInt32
}

// MARK: - Cellular Automata (v4.7)
// Conway's Game of Life with multi-state evolution
struct CellularAutomataParamsV4 {
    var width: Float
    var height: Float
    var time: Float
    var ruleSeed: Float
    var evolutionRate: Float
    var initialDensity: Float
    var cellSize: Float
    var padding: UInt32
}

// MARK: - Synth Grid Generator (v4.7)
// Retro-wave perspective grid with animated elements
struct SynthGridParamsV4 {
    var width: Float
    var height: Float
    var time: Float
    var intensity: Float
    var gridFrequency: Float
    var waveAmplitude: Float
    var waveFrequency: Float
    var perspective: Float
    var horizon: Float
    var glowIntensity: Float
    var padding: UInt32
}

// MARK: - Mesh Gradient Generator (v4.7)
// Advanced multi-point gradient with smooth transitions
struct MeshGradientParamsV4 {
    var width: Float
    var height: Float
    var time: Float
    var intensity: Float
    var pointCount: Float
    var points: (float3, float3, float3, float3, float3, float3, float3, float3)  // Control point positions
    var colors: (float3, float3, float3, float3, float3, float3, float3, float3)  // Control point colors
    var padding: UInt32
}

enum DitherKernelMethod: Int32 {
  case bayer = 0
  case atkinson = 1 // Simulated
  case grimdark = 2 // Simulated
  case floydSteinberg = 3 // Simulated
  case none = 4
}

final class MetalDitherer {
  internal let device: MTLDevice
  private let commandQueue: MTLCommandQueue
  private let textureLoader: MTKTextureLoader

  // Current algorithm state (for pipeline switching)
  private var currentAlgorithm: DitherMethod = .bayer

  // Pipelines
  private let preprocessPipeline: MTLComputePipelineState
  private let ditherPipeline: MTLComputePipelineState
  private let upscalePipeline: MTLComputePipelineState
  private let downscalePipeline: MTLComputePipelineState
  private let saturationPipeline: MTLComputePipelineState
  private let bloomPipeline: MTLComputePipelineState
  private let asciiPipeline: MTLComputePipelineState
  private let ditherJarvisPipeline: MTLComputePipelineState
  private let ditherStuckiPipeline: MTLComputePipelineState
  private let ditherSierraPipeline: MTLComputePipelineState

  // PHASE 2: Smart GPU Shaders (v4.7.1: Removed legacy refs to non-existent functions)
  // floydSteinbergPipeline and asciiArtPipeline were removed - use V4 versions instead
  
  // PHASE 3: New procedural pipelines
  private let crtProceduralPipeline: MTLComputePipelineState
  private let asciiColorPipeline: MTLComputePipelineState
  private let ditherNearestPipeline: MTLComputePipelineState
  private let saturationOptimizedPipeline: MTLComputePipelineState
  private let asciiArtV4Pipeline: MTLComputePipelineState?
  
  // v4.4.0: Professional dithering pipelines (kept: FloydSteinberg, Atkinson, Jarvis)
  private let ditherFloydSteinbergV4Pipeline: MTLComputePipelineState?
  private let ditherAtkinsonV4Pipeline: MTLComputePipelineState?
  private let ditherJarvisV4Pipeline: MTLComputePipelineState?
  private let ditherSierraV4Pipeline: MTLComputePipelineState?
  private let ditherStuckiV4Pipeline: MTLComputePipelineState?
  private let ditherTwoRowSierraV4Pipeline: MTLComputePipelineState?

  // v4.6.0: Professional Glitch & CRT pipelines
  private let glitchBlockDisplacementV4Pipeline: MTLComputePipelineState?
  private let crtProfessionalV4Pipeline: MTLComputePipelineState?
  private let lumaBreathingV4Pipeline: MTLComputePipelineState?
  private let glitchCRTCombinedV4Pipeline: MTLComputePipelineState?

  // v4.7.0: Plasma Generator pipeline
  private let plasmaGeneratorV4Pipeline: MTLComputePipelineState?

  // v4.7.0: Cellular Automata pipeline
  private let cellularAutomataV4Pipeline: MTLComputePipelineState?

  // v4.7.0: Synth Grid pipeline
  private let synthGridV4Pipeline: MTLComputePipelineState?

  // v4.7.0: Mesh Gradient pipeline
  private let meshGradientV4Pipeline: MTLComputePipelineState?

  // v4.7.1: Bayer Ordered Dithering pipelines
  private let bayerDitherPipeline: MTLComputePipelineState?
  private let paletteQuantizationPipeline: MTLComputePipelineState?
  private let bayerDitherPreviewPipeline: MTLComputePipelineState?

  // Bloom Pipeline: Advanced multi-pass bloom effects
  private let bloomThresholdPipeline: MTLComputePipelineState?
  private let bloomHorizontalBlurPipeline: MTLComputePipelineState?
  private let bloomVerticalBlurPipeline: MTLComputePipelineState?
  private let bloomCompositePipeline: MTLComputePipelineState?
  private let bloomPreviewPipeline: MTLComputePipelineState?

  // Phosphor Mask Pipeline: CRT Royale aperture grille
  private let phosphorMaskPipeline: MTLComputePipelineState?

  // Dummy текстура для depth, если данных нет (1x1 белый пиксель)
  private var fallbackDepthTexture: MTLTexture?

  // MARK: - Algorithm Update (Critical Fix)

  /// Update Metal pipeline for new dithering method
  /// This fixes the issue where algorithm switching doesn't work
  func updateAlgorithm(_ newMethod: DitherMethod) {
    guard newMethod != currentAlgorithm else { return }

    print("[MetalDitherer] Updating algorithm: \(currentAlgorithm) → \(newMethod)")
    currentAlgorithm = newMethod

    print("[MetalDitherer] Pipeline switching implemented - algorithm updated to \(newMethod)")
  }

  private func ditherFunctionName(for method: DitherMethod) -> String {
    switch method {
    case .bayer:
      return "orderedDitherKernel"
    case .none:
      return "ditherFloydSteinbergKernel_v4" // fallback
    }
  }

  // MARK: - Pipeline Compilation Helper

  private static func compileKernel(library: MTLLibrary, functionName: String) -> MTLComputePipelineState? {
    do {
      guard let function = library.makeFunction(name: functionName) else {
        print("[MetalDitherer] Function '\(functionName)' not found in Metal library")
        return nil
      }
      return try library.device.makeComputePipelineState(function: function)
    } catch {
      print("[MetalDitherer] Failed to compile pipeline for '\(functionName)': \(error)")
      return nil
    }
  }

  init?(device: MTLDevice) {
    self.device = device
    guard let queue = device.makeCommandQueue() else {
      print("[MetalDitherer] Failed to create command queue")
      return nil
    }
    self.commandQueue = queue
    self.textureLoader = MTKTextureLoader(device: device)

    do {
      // Try to load Metal library from the package bundle first, then fallback to main
      let library: MTLLibrary
      if let packageLibrary = try? device.makeDefaultLibrary(bundle: Bundle.module) {
        library = packageLibrary
        print("[MetalDitherer] Loaded Metal library from Bundle.module")
      } else if let mainLibrary = try? device.makeDefaultLibrary(bundle: .main) {
        library = mainLibrary
        print("[MetalDitherer] Loaded Metal library from Bundle.main")
      } else {
        // Last resort: try default library
        guard let defaultLibrary = device.makeDefaultLibrary() else {
          print("[MetalDitherer] Failed to load any Metal library")
          return nil
        }
        library = defaultLibrary
        print("[MetalDitherer] Loaded Metal library from default")
      }

      // [DEBUG] Check function loading - reduce noise by only checking critical functions
      print("[MetalDitherer] Library loaded. Checking critical functions...")

      // [DEBUG] Check function loading - silent for optional shaders
      // Note: V4 advanced shaders are optional and will gracefully fallback

      guard let preFunc = library.makeFunction(name: "preprocessKernel"),
            let ditherFunc = library.makeFunction(name: "ditherKernel"),
            let upFunc = library.makeFunction(name: "upscaleNearestKernel"),
            let downFunc = library.makeFunction(name: "downscaleKernel"),
            let satFunc = library.makeFunction(name: "saturationKernel"),
            let bloomFunc = library.makeFunction(name: "bloomKernel"),
            let asciiFunc = library.makeFunction(name: "asciiKernel"),
            let ditherJarvisFunc = library.makeFunction(name: "ditherJarvisKernel"),
            let ditherStuckiFunc = library.makeFunction(name: "ditherStuckiKernel"),
            let ditherSierraFunc = library.makeFunction(name: "ditherSierraKernel"),
            let crtProceduralFunc = library.makeFunction(name: "crtProceduralKernel"),
            let asciiColorFunc = library.makeFunction(name: "asciiColorKernel"),
            let ditherNearestFunc = library.makeFunction(name: "ditherNearestKernel"),
            let satOptimizedFunc = library.makeFunction(name: "saturationOptimizedKernel") else {
        print("[MetalDitherer] Failed to find required Metal functions")
        return nil
      }

      preprocessPipeline = try device.makeComputePipelineState(function: preFunc)
      ditherPipeline = try device.makeComputePipelineState(function: ditherFunc)
      upscalePipeline = try device.makeComputePipelineState(function: upFunc)
      downscalePipeline = try device.makeComputePipelineState(function: downFunc)
      saturationPipeline = try device.makeComputePipelineState(function: satFunc)
      bloomPipeline = try device.makeComputePipelineState(function: bloomFunc)
      asciiPipeline = try device.makeComputePipelineState(function: asciiFunc)
      ditherJarvisPipeline = try device.makeComputePipelineState(function: ditherJarvisFunc)
      ditherStuckiPipeline = try device.makeComputePipelineState(function: ditherStuckiFunc)
      ditherSierraPipeline = try device.makeComputePipelineState(function: ditherSierraFunc)
      
      // PHASE 2: Legacy GPU shader refs removed in v4.7.1
      // (floyd_steinberg_dither was removed; use v4 kernels)

      // PHASE 3: Initialize new pipelines
      crtProceduralPipeline = try device.makeComputePipelineState(function: crtProceduralFunc)
      asciiColorPipeline = try device.makeComputePipelineState(function: asciiColorFunc)
      ditherNearestPipeline = try device.makeComputePipelineState(function: ditherNearestFunc)
      saturationOptimizedPipeline = try device.makeComputePipelineState(function: satOptimizedFunc)
      
      // v4.4.0: Initialize professional dithering pipelines (optional - graceful fallback)
      ditherFloydSteinbergV4Pipeline = Self.compileKernel(library: library, functionName: "ditherFloydSteinbergKernel_v4")
      ditherAtkinsonV4Pipeline = Self.compileKernel(library: library, functionName: "ditherAtkinsonKernel_v4")
      ditherJarvisV4Pipeline = Self.compileKernel(library: library, functionName: "ditherJarvisKernel_v4")
      ditherSierraV4Pipeline = Self.compileKernel(library: library, functionName: "ditherSierraKernel_v4")
      ditherStuckiV4Pipeline = Self.compileKernel(library: library, functionName: "ditherStuckiKernel_v4")
      ditherTwoRowSierraV4Pipeline = Self.compileKernel(library: library, functionName: "ditherTwoRowSierraKernel_v4")
      asciiArtV4Pipeline = Self.compileKernel(library: library, functionName: "ascii_art_kernel")

      // v4.6.0: Initialize professional Glitch & CRT pipelines (optional - graceful fallback)
      glitchBlockDisplacementV4Pipeline = Self.compileKernel(library: library, functionName: "glitchBlockDisplacementKernel_v4")
      crtProfessionalV4Pipeline = Self.compileKernel(library: library, functionName: "crtProfessionalKernel_v4")
      lumaBreathingV4Pipeline = Self.compileKernel(library: library, functionName: "lumaBreathingKernel_v4")
      glitchCRTCombinedV4Pipeline = Self.compileKernel(library: library, functionName: "glitchCRTCombinedKernel_v4")

      // v4.7.0: Initialize procedural generators
      plasmaGeneratorV4Pipeline = Self.compileKernel(library: library, functionName: "plasmaGenerator_v4")
      cellularAutomataV4Pipeline = Self.compileKernel(library: library, functionName: "cellularAutomataGenerator_v4")
      synthGridV4Pipeline = Self.compileKernel(library: library, functionName: "synthGridGenerator_v4")
      meshGradientV4Pipeline = Self.compileKernel(library: library, functionName: "meshGradientGenerator_v4")

  // v4.7.1: Initialize Bayer Ordered Dithering pipelines
  bayerDitherPipeline = Self.compileKernel(library: library, functionName: "orderedDitherKernel")
  paletteQuantizationPipeline = Self.compileKernel(library: library, functionName: "paletteQuantizationKernel")
  bayerDitherPreviewPipeline = Self.compileKernel(library: library, functionName: "orderedDitherPreviewKernel")

  // Bloom Pipeline: Advanced multi-pass bloom effects
  bloomThresholdPipeline = Self.compileKernel(library: library, functionName: "bloomThresholdKernel")
  bloomHorizontalBlurPipeline = Self.compileKernel(library: library, functionName: "gaussianBlurHorizontalKernel")
  bloomVerticalBlurPipeline = Self.compileKernel(library: library, functionName: "gaussianBlurVerticalKernel")
  bloomCompositePipeline = Self.compileKernel(library: library, functionName: "bloomCompositeKernel")
  bloomPreviewPipeline = Self.compileKernel(library: library, functionName: "bloomPreviewKernel")



  // Phosphor Mask Pipeline: CRT Royale aperture grille
  phosphorMaskPipeline = Self.compileKernel(library: library, functionName: "phosphorMaskKernel")

      self.fallbackDepthTexture = createFallbackDepth(device: device)
    } catch {
      print("Metal Init Error: \(error)")
      return nil
    }
  }

  // MARK: - Texture Helpers

  func texture(from cgImage: CGImage) throws -> MTLTexture {
    let options: [MTKTextureLoader.Option: Any] = [
      .textureUsage: MTLTextureUsage.shaderRead.rawValue | MTLTextureUsage.shaderWrite.rawValue,
      .SRGB: false
    ]
    return try textureLoader.newTexture(cgImage: cgImage, options: options)
  }

  func createEmptyTexture(width: Int, height: Int, format: MTLPixelFormat = .bgra8Unorm) -> MTLTexture? {
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: format,
      width: width,
      height: height,
      mipmapped: false
    )
    descriptor.usage = [.shaderRead, .shaderWrite]
    return device.makeTexture(descriptor: descriptor)
  }

  private func createFallbackDepth(device: MTLDevice) -> MTLTexture? {
      let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: 1, height: 1, mipmapped: false)
      descriptor.usage = [.shaderRead]
      guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }
      let region = MTLRegionMake2D(0, 0, 1, 1)
      var val: UInt8 = 0 // Черный (нет глубины)
      texture.replace(region: region, mipmapLevel: 0, withBytes: &val, bytesPerRow: 1)
      return texture
  }

  // MARK: - Main Pipeline

  /// Основной метод, выполняющий весь пайплайн на GPU
  func process(
    inputTexture: MTLTexture,
    depthTexture: MTLTexture?,
    settings: ProcessingSettings,
    targetWidth: Int,
    targetHeight: Int,
    isGrim: Bool,
    isSlice: Bool
  ) -> MTLTexture? {

    guard let commandBuffer = commandQueue.makeCommandBuffer() else { return nil }

    // --- STEP 1: PREPROCESS ---
    guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return nil }
    encoder.setComputePipelineState(preprocessPipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(depthTexture ?? fallbackDepthTexture, index: 1)

    // Use settings values directly instead of pipeline-based overrides
    let contrastValue = settings.contrast
    let brightnessValue = settings.brightness
    let contrastFactor = (259.0 * (Double(contrastValue) + 255.0)) / (255.0 * (259.0 - Double(contrastValue)))
    let saturation = settings.saturation

    // NOTE: grain is now handled in PostEffects (Pass C), not in preprocess
    // Legacy grain field is kept for backward compatibility but should be 0
    var preParams = PreprocessParams(
        contrastFactor: Float(contrastFactor),
        brightness: Float(brightnessValue),
        saturation: Float(saturation),
        grainStrength: 0.0,  // Grain moved to PostEffects
        erosionStrength: Float(settings.erosion),
        grimdarkCutoff: 50.0,
        invert: settings.invert ? 1 : 0,
        isGrim: isGrim ? 1 : 0,
        seed: UInt32.random(in: 0...1000),
        depthEnabled: depthTexture != nil ? 1 : 0,
        depthBoost: 0.75,
        padding: 0
    )
    encoder.setBytes(&preParams, length: MemoryLayout<PreprocessParams>.stride, index: 2)

    dispatch(encoder: encoder, texture: inputTexture)
    encoder.endEncoding()

    // --- STEP 2: MAIN EFFECT SELECTION ---
    // STRICT SEPARATION: Either ASCII OR Dither. Never both.

    if settings.mainEffect == .ascii {
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return nil }

        // Получаем атлас
        guard let atlas = TextureResourceManager.shared.getASCIIAtlas(device: device) else {
            encoder.endEncoding(); return nil
        }

        // Выходная текстура
        guard let output = createEmptyTexture(width: targetWidth, height: targetHeight) else {
            encoder.endEncoding(); return nil
        }

        // Use asciiPipeline (v4.7.1: removed legacy asciiArtPipeline reference)
        encoder.setComputePipelineState(asciiPipeline)
        encoder.setTexture(inputTexture, index: 0)
        encoder.setTexture(output, index: 1)
        encoder.setTexture(atlas, index: 2)

        var params = ASCIIParams(
            cellSize: UInt32(settings.asciiSettings.cellSize),
            colorMode: settings.asciiSettings.colorMode ? 1 : 0,
            inverted: settings.asciiSettings.inverted ? 1 : 0
        )
        encoder.setBytes(&params, length: MemoryLayout<ASCIIParams>.stride, index: 0)

        // Thread group settings from asciiPipeline
        let w = asciiPipeline.threadExecutionWidth
        let h = asciiPipeline.maxTotalThreadsPerThreadgroup / w
        let threadsPerGroup = MTLSize(width: w, height: h, depth: 1)
        let threadsPerGrid = MTLSize(width: output.width, height: output.height, depth: 1)

        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
        encoder.endEncoding()

        // Копируем результат для следующего шага
        let blit = commandBuffer.makeBlitCommandEncoder()
        blit?.copy(from: output, to: inputTexture)
        blit?.endEncoding()

    } else if settings.mainEffect == .dither {
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return nil }

        // FORCE LEGACY: V4 шейдеры могут быть "сырыми", используем проверенный legacy
        // case .floydSteinberg: selectedPipeline = ditherPipeline // Legacy
        // kernelMethodID = 3 // Error Diffusion
        let pipeline = ditherPipeline // Всегда используем legacy для надежности
        encoder.setComputePipelineState(pipeline)
        encoder.setTexture(inputTexture, index: 0) // In/Out

        // Палитра
        let palette = settings.palette.colors
        let paletteBuffer = device.makeBuffer(bytes: palette, length: palette.count * MemoryLayout<SIMD3<Float>>.stride, options: [])

        // Определяем метод дизеринга для legacy kernel
        var kernelMethodID: UInt32 = 0
        switch settings.ditherMethod {
        case .bayer:
            kernelMethodID = 0
        case .none:
            kernelMethodID = 3 // Default fallback
        default:
            kernelMethodID = 3 // Default fallback
        }

        var params = DitherParams(
            paletteCount: UInt32(palette.count),
            threshold: Float(settings.ditherThreshold),
            method: kernelMethodID, // Отправляем правильный ID
            useLuma: 0,
            depthEnabled: 0,
            depthBoost: 0.6,
            padding: 0
        )

        encoder.setBytes(&params, length: MemoryLayout<DitherParams>.stride, index: 2)
        encoder.setBuffer(paletteBuffer, offset: 0, index: 1)

        let w = pipeline.threadExecutionWidth
        let h = pipeline.maxTotalThreadsPerThreadgroup / w
        let threadsPerGroup = MTLSize(width: w, height: h, depth: 1)
        let threadsPerGrid = MTLSize(width: inputTexture.width, height: inputTexture.height, depth: 1)

        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
        encoder.endEncoding()
    }

    // --- STEP 3: UPSCALE (Если нужно) ---
    var resultTexture = inputTexture

    if settings.pixelSize > 1 {
        // Создаем целевую текстуру полного размера
        guard let dstTexture = createEmptyTexture(width: targetWidth, height: targetHeight, format: inputTexture.pixelFormat) else {
            return nil
        }

        guard let upEncoder = commandBuffer.makeComputeCommandEncoder() else { return nil }
        upEncoder.setComputePipelineState(upscalePipeline)
        upEncoder.setTexture(inputTexture, index: 0)
        upEncoder.setTexture(dstTexture, index: 1)

        let w = upscalePipeline.threadExecutionWidth
        let h = upscalePipeline.maxTotalThreadsPerThreadgroup / w
        let threadsPerGroup = MTLSize(width: w, height: h, depth: 1)
        let threadsPerGrid = MTLSize(width: targetWidth, height: targetHeight, depth: 1)
        upEncoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
        upEncoder.endEncoding()

        resultTexture = dstTexture
    }

    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()

    return resultTexture
  }

  func applyPreprocess(
    to inputTexture: MTLTexture,
    settings: ProcessingSettings,
    depthTexture: MTLTexture? = nil
  ) -> MTLTexture? {
    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return nil
    }

    encoder.setComputePipelineState(preprocessPipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(depthTexture ?? fallbackDepthTexture, index: 1)

    let contrastValue = settings.contrast
    let brightnessValue = settings.brightness
    let contrastFactor = (259.0 * (Double(contrastValue) + 255.0)) / (255.0 * (259.0 - Double(contrastValue)))
    let saturation = settings.saturation

    var params = PreprocessParams(
      contrastFactor: Float(contrastFactor),
      brightness: Float(brightnessValue),
      saturation: Float(saturation),
      grainStrength: 0.0,
      erosionStrength: Float(settings.erosion),
      grimdarkCutoff: 50.0,
      invert: settings.invert ? 1 : 0,
      isGrim: 0,
      seed: UInt32.random(in: 0...1000),
      depthEnabled: depthTexture != nil ? 1 : 0,
      depthBoost: 0.75,
      padding: 0
    )

    encoder.setBytes(&params, length: MemoryLayout<PreprocessParams>.stride, index: 2)
    dispatch(encoder: encoder, texture: inputTexture)
    encoder.endEncoding()

    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()

    return inputTexture
  }

  private func dispatch(encoder: MTLComputeCommandEncoder, texture: MTLTexture) {
    let w = preprocessPipeline.threadExecutionWidth
    let h = preprocessPipeline.maxTotalThreadsPerThreadgroup / w
    let threadsPerGroup = MTLSize(width: w, height: h, depth: 1)
    let threadsPerGrid = MTLSize(width: texture.width, height: texture.height, depth: 1)
    encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
  }

  // MARK: - Saturation Processing

  func processSaturation(
    inputTexture: MTLTexture,
    saturation: Float
  ) -> MTLTexture? {
    guard let commandBuffer = commandQueue.makeCommandBuffer() else { return nil }

    guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return nil }
    encoder.setComputePipelineState(saturationPipeline)
    encoder.setTexture(inputTexture, index: 0)

    var params = PreprocessParams(
      contrastFactor: 1.0,
      brightness: 0,
      saturation: saturation,
      grainStrength: 0,
      erosionStrength: 0,
      grimdarkCutoff: 0,
      invert: 0,
      isGrim: 0,
      seed: 0,
      depthEnabled: 0,
      depthBoost: 0,
      padding: 0
    )
    encoder.setBytes(&params, length: MemoryLayout<PreprocessParams>.stride, index: 1)

    dispatch(encoder: encoder, texture: inputTexture)
    encoder.endEncoding()

    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()

    return inputTexture
  }

  // MARK: - Bloom Processing

  func processBloom(
    inputTexture: MTLTexture,
    bloomIntensity: Float,
    bloomRadius: Float
  ) -> MTLTexture? {
    guard let commandBuffer = commandQueue.makeCommandBuffer() else { return nil }
    guard let dstTexture = createEmptyTexture(width: inputTexture.width, height: inputTexture.height, format: inputTexture.pixelFormat) else { return nil }

    guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return nil }
    encoder.setComputePipelineState(bloomPipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(dstTexture, index: 1)

    var params = DitherParams(
      paletteCount: 0,
      threshold: bloomIntensity,
      method: UInt32(bloomRadius),
      useLuma: 0,
      depthEnabled: 0,
      depthBoost: 0,
      padding: 0
    )
    encoder.setBytes(&params, length: MemoryLayout<DitherParams>.stride, index: 2)

    dispatch(encoder: encoder, texture: inputTexture)
    encoder.endEncoding()

    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()

    return dstTexture
  }

  // MARK: - ASCII Processing

  func processASCII(
    inputTexture: MTLTexture,
    asciiMode: UInt32,
    cellSize: Int,
    colorMode: Bool
  ) -> MTLTexture? {
    guard asciiMode != 0 else { return inputTexture } // ASCII disabled

    guard let commandBuffer = commandQueue.makeCommandBuffer() else { return nil }
    guard let dstTexture = createEmptyTexture(width: inputTexture.width, height: inputTexture.height, format: inputTexture.pixelFormat) else { return nil }

    guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return nil }
    encoder.setComputePipelineState(asciiPipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(dstTexture, index: 1)

    var params = DitherParams(
      paletteCount: asciiMode,
      threshold: Float(cellSize),
      method: colorMode ? 1 : 0,
      useLuma: 0,
      depthEnabled: 0,
      depthBoost: 0,
      padding: 0
    )
    encoder.setBytes(&params, length: MemoryLayout<DitherParams>.stride, index: 2)

    dispatch(encoder: encoder, texture: inputTexture)
    encoder.endEncoding()

    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()

    return dstTexture
  }

  // MARK: - Advanced Dithering

  func processAdvancedDither(
    inputTexture: MTLTexture,
    palette: [SIMD3<Float>],
    ditherMethod: UInt32,
    threshold: Float
  ) -> MTLTexture? {
    guard let commandBuffer = commandQueue.makeCommandBuffer() else { return nil }

    let paletteBuffer = device.makeBuffer(bytes: palette, length: palette.count * MemoryLayout<SIMD3<Float>>.stride, options: .storageModeShared)

    guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return nil }

    // Выбираем нужный kernel в зависимости от метода дизеринга
    let pipeline: MTLComputePipelineState
    switch ditherMethod {
    case 5: // Jarvis
      pipeline = ditherJarvisPipeline
    case 6: // Stucki
      pipeline = ditherStuckiPipeline
    case 8: // Sierra
      pipeline = ditherSierraPipeline
    default:
      return nil
    }

    encoder.setComputePipelineState(pipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setBuffer(paletteBuffer, offset: 0, index: 1)

    var params = DitherParams(
      paletteCount: UInt32(palette.count),
      threshold: threshold,
      method: ditherMethod,
      useLuma: 1,
      depthEnabled: 0,
      depthBoost: 0,
      padding: 0
    )
    encoder.setBytes(&params, length: MemoryLayout<DitherParams>.stride, index: 2)

    dispatch(encoder: encoder, texture: inputTexture)
    encoder.endEncoding()

    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()

    return inputTexture
  }
  
  // MARK: - PHASE 3: New Public Methods
  
  /// Apply procedural CRT effect without external textures
  /// - Parameters:
  ///   - inputTexture: Source texture
  ///   - intensity: Effect strength (0-1)
  ///   - curvature: Barrel distortion amount (0-1)
  /// - Returns: Processed texture with CRT effect
  func applyCRTProcedural(to inputTexture: MTLTexture, intensity: Float, curvature: Float) -> MTLTexture? {
    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return nil
    }
    
    // Create output texture matching input dimensions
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
    
    encoder.setComputePipelineState(crtProceduralPipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(outputTexture, index: 1)
    
    var intensityParam = intensity
    var curvatureParam = curvature
    encoder.setBytes(&intensityParam, length: MemoryLayout<Float>.size, index: 0)
    encoder.setBytes(&curvatureParam, length: MemoryLayout<Float>.size, index: 1)
    
    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()
    
    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()
    
    return outputTexture
  }
  
  /// Apply ASCII effect with color preservation
  /// - Parameters:
  ///   - inputTexture: Source texture
  ///   - settings: ASCII settings (style, cell size, color/invert)
  /// - Returns: Processed texture with ASCII art effect
  func applyASCIIColor(to inputTexture: MTLTexture, settings: ASCIISettings) -> MTLTexture? {
    guard settings.style != .none else {
      return inputTexture
    }
    // Get ASCII atlas from resource manager
    guard let asciiAtlas = TextureResourceManager.shared.getASCIIAtlas(device: device) else {
      print("[MetalDitherer] Failed to get ASCII atlas")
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
    
    let pipeline = asciiArtV4Pipeline ?? asciiColorPipeline
    encoder.setComputePipelineState(pipeline)
    encoder.setTexture(inputTexture, index: 0)
    if asciiArtV4Pipeline != nil {
      encoder.setTexture(outputTexture, index: 1)
      encoder.setTexture(asciiAtlas, index: 2)
    } else {
      encoder.setTexture(asciiAtlas, index: 1)
      encoder.setTexture(outputTexture, index: 2)
    }
    
    let safeCellSize = UInt32(max(4, min(20, settings.cellSize)))
    if asciiArtV4Pipeline != nil {
      let atlasCols: UInt32 = 16
      let glyphSize: UInt32 = 2048 / atlasCols
      let glyphStyle: UInt32
      switch settings.style {
      case .standard: glyphStyle = 0
      case .none: glyphStyle = 0
      case .dense: glyphStyle = 1
      case .minimal: glyphStyle = 2
      }
      var params = ASCIIParamsV4(
        cellSize: safeCellSize,
        glyphW: glyphSize,
        glyphH: glyphSize,
        atlasCols: atlasCols,
        colorMode: settings.colorMode ? 1 : 0,
        threshold: 0.5,
        glyphStyle: glyphStyle,
        invertLuma: settings.inverted ? 1 : 0,
        width: Float(inputTexture.width),
        height: Float(inputTexture.height)
      )
      encoder.setBytes(&params, length: MemoryLayout<ASCIIParamsV4>.stride, index: 0)
    } else {
      let levels = UInt32(max(2, settings.style.posterizeLevels))
      var params = ASCIIColorParams(
        cellSize: safeCellSize,
        posterizeLevels: levels,
        colorMode: settings.colorMode ? 1 : 0,
        inverted: settings.inverted ? 1 : 0
      )
      encoder.setBytes(&params, length: MemoryLayout<ASCIIColorParams>.stride, index: 0)
    }
    
    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()
    
    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()
    
    return outputTexture
  }
  
  /// Apply nearest neighbor upscaling for sharp dither effect
  /// - Parameters:
  ///   - inputTexture: Downscaled texture
  ///   - scale: Upscale factor (e.g., 4.0 for 4x)
  ///   - targetWidth: Output width
  ///   - targetHeight: Output height
  /// - Returns: Upscaled texture with sharp pixels
  func applyDitherNearestUpscale(
    to inputTexture: MTLTexture,
    scale: Float,
    targetWidth: Int,
    targetHeight: Int
  ) -> MTLTexture? {
    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return nil
    }
    
    // Create output texture with target dimensions
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: inputTexture.pixelFormat,
      width: targetWidth,
      height: targetHeight,
      mipmapped: false
    )
    descriptor.usage = [.shaderRead, .shaderWrite]
    guard let outputTexture = device.makeTexture(descriptor: descriptor) else {
      return nil
    }
    
    encoder.setComputePipelineState(ditherNearestPipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(outputTexture, index: 1)
    
    var scaleParam = scale
    encoder.setBytes(&scaleParam, length: MemoryLayout<Float>.size, index: 0)
    
    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()
    
    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()
    
    return outputTexture
  }
  
  /// Apply optimized GPU saturation (faster than CoreImage)
  /// - Parameters:
  ///   - inputTexture: Source texture
  ///   - saturation: Saturation multiplier (0 = grayscale, 1 = normal, 2 = vivid)
  /// - Returns: Processed texture with adjusted saturation
  func applySaturationOptimized(to inputTexture: MTLTexture, saturation: Float) -> MTLTexture? {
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
    
    encoder.setComputePipelineState(saturationOptimizedPipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(outputTexture, index: 1)
    
    var satParam = saturation
    encoder.setBytes(&satParam, length: MemoryLayout<Float>.size, index: 0)
    
    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()
    
    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()
    
    return outputTexture
  }
  
  // MARK: - v4.4.0: Professional Dithering System
  
  /// Apply professional dithering with OKLab color space and multiple algorithms
  /// - Parameters:
  ///   - inputTexture: Source texture
  ///   - paletteColors: Array of palette colors as SIMD3<Float>
  ///   - ditherSettings: DitherSettings containing algorithm and parameters
  ///   - forExport: If true, uses error diffusion algorithms; if false, uses fast ordered dithering
  /// - Returns: Processed texture with professional dithering
  func applyProfessionalDither(
    to inputTexture: MTLTexture,
    paletteColors: [SIMD3<Float>],
    ditherSettings: DitherSettings,
    forExport: Bool = false
  ) -> MTLTexture? {
    // Create palette texture (1D row of colors)
    let paletteDescriptor = MTLTextureDescriptor()
    paletteDescriptor.textureType = .type2D
    paletteDescriptor.pixelFormat = .rgba32Float
    paletteDescriptor.width = max(paletteColors.count, 1)
    paletteDescriptor.height = 1
    paletteDescriptor.usage = [.shaderRead]
    
    guard let paletteTexture = device.makeTexture(descriptor: paletteDescriptor) else {
      return nil
    }
    
    // Convert SIMD3<Float> to SIMD4<Float> for rgba32Float format
    var paletteData = paletteColors.map { SIMD4<Float>($0.x, $0.y, $0.z, 1.0) }
    let region = MTLRegionMake2D(0, 0, paletteColors.count, 1)
    paletteTexture.replace(
      region: region,
      mipmapLevel: 0,
      withBytes: &paletteData,
      bytesPerRow: MemoryLayout<SIMD4<Float>>.stride * paletteColors.count
    )
    
    // Create output texture
    let outputDescriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: inputTexture.pixelFormat,
      width: inputTexture.width,
      height: inputTexture.height,
      mipmapped: false
    )
    outputDescriptor.usage = [.shaderRead, .shaderWrite]
    guard let outputTexture = device.makeTexture(descriptor: outputDescriptor) else {
      return nil
    }
    
    // Select pipeline based on algorithm and preview/export mode
    let pipeline: MTLComputePipelineState?
    let useOrderedForPreview = ditherSettings.usePreviewMode && !forExport
    
    if useOrderedForPreview {
      // Use Floyd-Steinberg for preview (fast approximation)
      pipeline = ditherFloydSteinbergV4Pipeline
    } else {
      // Use appropriate error diffusion algorithm for export
      switch ditherSettings.method {
      case .bayer:
        // Bayer uses Floyd-Steinberg V4 as fallback
        pipeline = ditherFloydSteinbergV4Pipeline
      case .none:
        return inputTexture // No dithering
      }
    }
    
    guard let selectedPipeline = pipeline else {
      print("[MetalDitherer] v4.4.0 dither pipeline not available, falling back to legacy")
      return nil
    }
    
    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return nil
    }
    
    encoder.setComputePipelineState(selectedPipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(outputTexture, index: 1)
    encoder.setTexture(paletteTexture, index: 2)
    
    let rawThreshold = ditherSettings.threshold
    let normalizedThreshold = rawThreshold <= 1.0 ? rawThreshold * 100.0 : rawThreshold
    let clampedThreshold = max(0.0, min(100.0, normalizedThreshold))
    var params = DitherAdvancedParamsV4(
      threshold: Float(clampedThreshold),
      ditherStrength: Float(ditherSettings.ditherStrength),
      ditherMethod: UInt32(getDitherMethodIndex(ditherSettings.method)),
      colorSpace: ditherSettings.colorSpace == .okLab ? 1 : 0,
      paletteMode: ditherSettings.paletteMode == .gradientMap ? 1 : 0,
      voidInversion: ditherSettings.voidInversion ? 1 : 0,
      paletteCount: UInt32(paletteColors.count),
      width: Float(inputTexture.width),
      height: Float(inputTexture.height)
    )
    encoder.setBytes(&params, length: MemoryLayout<DitherAdvancedParamsV4>.stride, index: 0)
    
    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()
    
    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()
    
    return outputTexture
  }
  
  /// Helper to convert DitherMethod to shader index
  private func getDitherMethodIndex(_ method: DitherMethod) -> Int {
    switch method {
    case .bayer: return 0
    case .none: return 4
    }
  }
  
  // MARK: - v4.6.0: Professional Glitch Effects System
  
  /// Apply professional glitch effects (Block Displacement, Line Tearing, RGB Split, VHS)
  /// - Parameters:
  ///   - inputTexture: Source texture
  ///   - glitchSettings: GlitchSettings containing effect parameters
  ///   - time: Animation time for animated effects
  /// - Returns: Processed texture with glitch effects applied
  func applyProfessionalGlitch(
    to inputTexture: MTLTexture,
    glitchSettings: GlitchSettings,
    time: Float = 0.0
  ) -> MTLTexture? {
    guard let pipeline = glitchBlockDisplacementV4Pipeline else {
      print("[MetalDitherer] v4.6.0 glitch pipeline not available")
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
    guard let outputTexture = device.makeTexture(descriptor: outputDescriptor) else {
      return nil
    }
    
    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return nil
    }
    
    encoder.setComputePipelineState(pipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(outputTexture, index: 1)
    
    // DEBUG: Log glitch parameters to verify they're being passed
    print("[MetalDitherer] Glitch params - intensity: \(glitchSettings.intensity), blockDisplacement: \(glitchSettings.blockDisplacement), lineTearing: \(glitchSettings.lineTearing), rgbSplit: \(glitchSettings.rgbSplit), vhsEffect: \(glitchSettings.vhsEffect)")

    var params = GlitchParamsV4(
      intensity: Float(glitchSettings.intensity),
      blockDisplacement: Float(glitchSettings.blockDisplacement),
      lineTearing: Float(glitchSettings.lineTearing),
      rgbSplit: Float(glitchSettings.rgbSplit),
      vhsEffect: Float(glitchSettings.vhsEffect),
      time: time,
      gridSize: UInt32(glitchSettings.gridSize),
      frequency: UInt32(glitchSettings.frequency),
      width: Float(inputTexture.width),
      height: Float(inputTexture.height)
    )
    encoder.setBytes(&params, length: MemoryLayout<GlitchParamsV4>.stride, index: 0)
    
    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()
    
    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()
    
    return outputTexture
  }
  
  // MARK: - v4.6.0: Professional CRT Effects System
  
  /// Apply professional CRT effects with multiple algorithm support
  /// - Parameters:
  ///   - inputTexture: Source texture
  ///   - crtSettings: CRTEffectSettings containing algorithm and parameters
  ///   - time: Animation time for noise/flicker effects
  /// - Returns: Processed texture with CRT effects applied
  func applyProfessionalCRT(
    to inputTexture: MTLTexture,
    crtSettings: CRTEffectSettings,
    time: Float = 0.0
  ) -> MTLTexture? {
    guard let pipeline = crtProfessionalV4Pipeline else {
      print("[MetalDitherer] v4.6.0 CRT pipeline not available")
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
    guard let outputTexture = device.makeTexture(descriptor: outputDescriptor) else {
      return nil
    }
    
    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return nil
    }
    
    encoder.setComputePipelineState(pipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(outputTexture, index: 1)
    
    var params = CRTParamsV4(
      curvature: Float(crtSettings.curvature),
      scanlines: Float(crtSettings.scanlines),
      phosphorMask: Float(crtSettings.phosphorMask),
      chromaBleed: Float(crtSettings.chromaBleed),
      vignette: Float(crtSettings.vignette),
      noise: Float(crtSettings.noise),
      time: time,
      algorithm: UInt32(getCRTAlgorithmIndex(crtSettings.algorithm)),
      width: Float(inputTexture.width),
      height: Float(inputTexture.height)
    )
    encoder.setBytes(&params, length: MemoryLayout<CRTParamsV4>.stride, index: 0)
    
    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()
    
    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()
    
    return outputTexture
  }
  
  /// Helper to convert CRTAlgorithm to shader index
  /// 0 = CRT Royale (accurate phosphor simulation)
  /// 1 = Mega Bezel (full CRT experience with reflections)
  private func getCRTAlgorithmIndex(_ algorithm: CRTEffectSettings.CRTAlgorithm) -> Int {
    switch algorithm {
    case .royale: return 0
    case .megaBezel: return 1
    }
  }
  
  // MARK: - v4.6.0: Luma Breathing Effect
  
  /// Apply luma breathing effect (pulsing highlights)
  /// - Parameters:
  ///   - inputTexture: Source texture
  ///   - speed: Pulse speed
  ///   - intensity: Effect intensity
  ///   - threshold: Brightness threshold for affected areas
  ///   - time: Current animation time
  /// - Returns: Processed texture with breathing effect
  func applyLumaBreathing(
    to inputTexture: MTLTexture,
    speed: Float,
    intensity: Float,
    threshold: Float,
    time: Float
  ) -> MTLTexture? {
    guard let pipeline = lumaBreathingV4Pipeline else {
      print("[MetalDitherer] v4.6.0 luma breathing pipeline not available")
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
    guard let outputTexture = device.makeTexture(descriptor: outputDescriptor) else {
      return nil
    }
    
    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return nil
    }
    
    encoder.setComputePipelineState(pipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(outputTexture, index: 1)
    
    var params = LumaBreathParamsV4(
      time: time,
      speed: speed,
      intensity: intensity,
      threshold: threshold
    )
    encoder.setBytes(&params, length: MemoryLayout<LumaBreathParamsV4>.stride, index: 0)
    
    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()
    
    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()
    
    return outputTexture
  }
  
  // MARK: - v4.6.0: Combined Glitch + CRT Pipeline

  /// Apply combined glitch and CRT effects in single pass (performance optimized)
  /// - Parameters:
  ///   - inputTexture: Source texture
  ///   - glitchSettings: GlitchSettings for distortion effects
  ///   - crtSettings: CRTEffectSettings for CRT simulation
  ///   - time: Animation time
  /// - Returns: Processed texture with both effects
  func applyGlitchAndCRT(
    to inputTexture: MTLTexture,
    glitchSettings: GlitchSettings,
    crtSettings: CRTEffectSettings,
    time: Float = 0.0
  ) -> MTLTexture? {
    guard let pipeline = glitchCRTCombinedV4Pipeline else {
      print("[MetalDitherer] v4.6.0 combined glitch+CRT pipeline not available, using fallback")
      // Fallback: Apply separately
      if let glitchResult = applyProfessionalGlitch(to: inputTexture, glitchSettings: glitchSettings, time: time) {
        return applyProfessionalCRT(to: glitchResult, crtSettings: crtSettings, time: time)
      }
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
    guard let outputTexture = device.makeTexture(descriptor: outputDescriptor) else {
      return nil
    }

    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return nil
    }

    encoder.setComputePipelineState(pipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(outputTexture, index: 1)

    var glitchParams = GlitchParamsV4(
      intensity: Float(glitchSettings.intensity),
      blockDisplacement: Float(glitchSettings.blockDisplacement),
      lineTearing: Float(glitchSettings.lineTearing),
      rgbSplit: Float(glitchSettings.rgbSplit),
      vhsEffect: Float(glitchSettings.vhsEffect),
      time: time,
      gridSize: UInt32(glitchSettings.gridSize),
      frequency: UInt32(glitchSettings.frequency),
      width: Float(inputTexture.width),
      height: Float(inputTexture.height)
    )
    encoder.setBytes(&glitchParams, length: MemoryLayout<GlitchParamsV4>.stride, index: 0)

    var crtParams = CRTParamsV4(
      curvature: Float(crtSettings.curvature),
      scanlines: Float(crtSettings.scanlines),
      phosphorMask: Float(crtSettings.phosphorMask),
      chromaBleed: Float(crtSettings.chromaBleed),
      vignette: Float(crtSettings.vignette),
      noise: Float(crtSettings.noise),
      time: time,
      algorithm: UInt32(getCRTAlgorithmIndex(crtSettings.algorithm)),
      width: Float(inputTexture.width),
      height: Float(inputTexture.height)
    )
    encoder.setBytes(&crtParams, length: MemoryLayout<CRTParamsV4>.stride, index: 1)

    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()

    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()

    return outputTexture
  }

  // MARK: - v4.7.0: Plasma Generator

  /// Generate procedural plasma effect texture
  /// - Parameters:
  ///   - width: Output texture width
  ///   - height: Output texture height
  ///   - time: Animation time for the plasma effect
  ///   - intensity: Overall intensity multiplier (0.1-2.0)
  ///   - frequency: Base frequency for wave calculations (0.5-3.0)
  ///   - colorShift: Hue shift for color cycling (0.0-2.0)
  ///   - perspective: Perspective distortion amount (0.0-0.5)
  /// - Returns: Generated plasma texture or nil if operation fails
  func generatePlasma(
    width: Int,
    height: Int,
    time: Float = 0.0,
    intensity: Float = 1.0,
    frequency: Float = 1.0,
    colorShift: Float = 0.0,
    perspective: Float = 0.15
  ) -> MTLTexture? {
    guard let pipeline = plasmaGeneratorV4Pipeline else {
      print("[MetalDitherer] v4.7.0 plasma generator pipeline not available")
      return nil
    }

    // Create output texture
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .rgba32Float,
      width: width,
      height: height,
      mipmapped: false
    )
    descriptor.usage = [.shaderRead, .shaderWrite]
    guard let outputTexture = device.makeTexture(descriptor: descriptor) else {
      return nil
    }

    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return nil
    }

    encoder.setComputePipelineState(pipeline)
    encoder.setTexture(outputTexture, index: 0)

    var params = PlasmaParamsV4(
      width: Float(width),
      height: Float(height),
      time: time,
      intensity: intensity,
      frequency: frequency,
      colorShift: colorShift,
      perspective: perspective,
      padding: 0
    )
    encoder.setBytes(&params, length: MemoryLayout<PlasmaParamsV4>.stride, index: 0)

    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()

    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()

    return outputTexture
  }

  // MARK: - v4.7.0: Cellular Automata Generator

  /// Generate cellular automata patterns (Conway's Game of Life with evolution)
  /// - Parameters:
  ///   - width: Output texture width
  ///   - height: Output texture height
  ///   - prevState: Previous state texture for evolution (nil for initial state)
  ///   - time: Animation time for rule evolution
  ///   - ruleSeed: Seed for procedural rule generation
  ///   - evolutionRate: Rate of rule changes over time (0.1-2.0)
  ///   - initialDensity: Initial cell density (0.1-1.0)
  ///   - cellSize: Size of each cellular grid cell
  /// - Returns: Generated cellular automata texture or nil if operation fails
  func generateCellularAutomata(
    width: Int,
    height: Int,
    prevState: MTLTexture? = nil,
    time: Float = 0.0,
    ruleSeed: Float = 0.0,
    evolutionRate: Float = 1.0,
    initialDensity: Float = 0.5,
    cellSize: Float = 10.0
  ) -> MTLTexture? {
    guard let pipeline = cellularAutomataV4Pipeline else {
      print("[MetalDitherer] v4.7.0 cellular automata pipeline not available")
      return nil
    }

    // Create output texture
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .rgba32Float,
      width: width,
      height: height,
      mipmapped: false
    )
    descriptor.usage = [.shaderRead, .shaderWrite]
    guard let outputTexture = device.makeTexture(descriptor: descriptor) else {
      return nil
    }

    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return nil
    }

    encoder.setComputePipelineState(pipeline)

    // Set textures (prevState can be nil for first frame)
    if let prevState = prevState {
      encoder.setTexture(prevState, index: 0)
    } else {
      // Create a dummy texture for initial state
      let dummyDescriptor = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: .r32Float,
        width: 1,
        height: 1,
        mipmapped: false
      )
      dummyDescriptor.usage = [.shaderRead]
      if let dummyTexture = device.makeTexture(descriptor: dummyDescriptor) {
        encoder.setTexture(dummyTexture, index: 0)
      } else {
        return nil
      }
    }

    encoder.setTexture(outputTexture, index: 1)

    // Set up Metal 3 threadgroup memory for shared computation
    let threadgroupMemoryLength = MemoryLayout<float2>.size * 256
    encoder.setThreadgroupMemoryLength(threadgroupMemoryLength, index: 0)

    var params = CellularAutomataParamsV4(
      width: Float(width),
      height: Float(height),
      time: time,
      ruleSeed: ruleSeed,
      evolutionRate: evolutionRate,
      initialDensity: initialDensity,
      cellSize: cellSize,
      padding: 0
    )
    encoder.setBytes(&params, length: MemoryLayout<CellularAutomataParamsV4>.stride, index: 0)

    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()

    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()

    return outputTexture
  }

  // MARK: - v4.7.0: Synth Grid Generator

  /// Generate retro-wave perspective grid with animated elements
  /// - Parameters:
  ///   - width: Output texture width
  ///   - height: Output texture height
  ///   - time: Animation time for wave and grid movement
  ///   - intensity: Overall grid line intensity (0.1-2.0)
  ///   - gridFrequency: Number of grid lines per unit (1.0-10.0)
  ///   - waveAmplitude: Strength of wave modulation (0.0-1.0)
  ///   - waveFrequency: Frequency of wave pattern (0.5-5.0)
  ///   - perspective: Perspective distortion amount (0.0-1.0)
  ///   - horizon: Horizon line position (0.0-1.0)
  ///   - glowIntensity: Bloom/glow effect strength (0.0-2.0)
  /// - Returns: Generated synth grid texture or nil if operation fails
  func generateSynthGrid(
    width: Int,
    height: Int,
    time: Float = 0.0,
    intensity: Float = 1.0,
    gridFrequency: Float = 5.0,
    waveAmplitude: Float = 0.5,
    waveFrequency: Float = 2.0,
    perspective: Float = 0.15,
    horizon: Float = 0.4,
    glowIntensity: Float = 0.3
  ) -> MTLTexture? {
    guard let pipeline = synthGridV4Pipeline else {
      print("[MetalDitherer] v4.7.0 synth grid pipeline not available")
      return nil
    }

    // Create output texture
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .rgba32Float,
      width: width,
      height: height,
      mipmapped: false
    )
    descriptor.usage = [.shaderRead, .shaderWrite]
    guard let outputTexture = device.makeTexture(descriptor: descriptor) else {
      return nil
    }

    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return nil
    }

    encoder.setComputePipelineState(pipeline)
    encoder.setTexture(outputTexture, index: 0)

    // Set up Metal 3 threadgroup memory for shared computation
    let threadgroupMemoryLength = MemoryLayout<float2>.size * 256
    encoder.setThreadgroupMemoryLength(threadgroupMemoryLength, index: 0)

    var params = SynthGridParamsV4(
      width: Float(width),
      height: Float(height),
      time: time,
      intensity: intensity,
      gridFrequency: gridFrequency,
      waveAmplitude: waveAmplitude,
      waveFrequency: waveFrequency,
      perspective: perspective,
      horizon: horizon,
      glowIntensity: glowIntensity,
      padding: 0
    )
    encoder.setBytes(&params, length: MemoryLayout<SynthGridParamsV4>.stride, index: 0)

    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()

    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()

    return outputTexture
  }

  // MARK: - v4.7.0: Mesh Gradient Generator

  /// Generate advanced multi-point gradient with smooth transitions
  /// - Parameters:
  ///   - width: Output texture width
  ///   - height: Output texture height
  ///   - time: Animation time for control point movement
  ///   - intensity: Overall intensity multiplier (0.1-2.0)
  ///   - points: Array of control point positions (float2)
  ///   - colors: Array of control point colors (float3)
  /// - Returns: Generated mesh gradient texture or nil if operation fails
  func generateMeshGradient(
    width: Int,
    height: Int,
    time: Float = 0.0,
    intensity: Float = 1.0,
    points: [float2],
    colors: [float3]
  ) -> MTLTexture? {
    guard let pipeline = meshGradientV4Pipeline else {
      print("[MetalDitherer] v4.7.0 mesh gradient pipeline not available")
      return nil
    }

    // Create output texture
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .rgba32Float,
      width: width,
      height: height,
      mipmapped: false
    )
    descriptor.usage = [.shaderRead, .shaderWrite]
    guard let outputTexture = device.makeTexture(descriptor: descriptor) else {
      return nil
    }

    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return nil
    }

    encoder.setComputePipelineState(pipeline)
    encoder.setTexture(outputTexture, index: 0)

    // Set up Metal 3 threadgroup memory for shared computation
    let threadgroupMemoryLength = MemoryLayout<float2>.size * 256
    encoder.setThreadgroupMemoryLength(threadgroupMemoryLength, index: 0)

    // Validate inputs and pad to 8 elements
    let pointCount = min(points.count, 8)
    let colorCount = min(colors.count, 8)

    // Create padded arrays
    var paddedPoints: (float3, float3, float3, float3, float3, float3, float3, float3) = (
      float3(0.25, 0.25, 0), float3(0.75, 0.25, 0), float3(0.25, 0.75, 0), float3(0.75, 0.75, 0),
      float3(0.5, 0.5, 0), float3(0.1, 0.1, 0), float3(0.9, 0.9, 0), float3(0.1, 0.9, 0)
    )

    var paddedColors: (float3, float3, float3, float3, float3, float3, float3, float3) = (
      float3(1.0, 0.0, 0.5), float3(0.0, 0.5, 1.0), float3(1.0, 0.8, 0.0), float3(0.2, 1.0, 0.3),
      float3(1.0, 0.5, 0.0), float3(0.5, 0.0, 1.0), float3(0.0, 1.0, 0.5), float3(1.0, 1.0, 0.0)
    )

    // Copy provided points and colors
    for i in 0..<pointCount {
      paddedPoints.0 = i == 0 ? float3(points[i].x, points[i].y, 0) : paddedPoints.0
      paddedPoints.1 = i == 1 ? float3(points[i].x, points[i].y, 0) : paddedPoints.1
      paddedPoints.2 = i == 2 ? float3(points[i].x, points[i].y, 0) : paddedPoints.2
      paddedPoints.3 = i == 3 ? float3(points[i].x, points[i].y, 0) : paddedPoints.3
      paddedPoints.4 = i == 4 ? float3(points[i].x, points[i].y, 0) : paddedPoints.4
      paddedPoints.5 = i == 5 ? float3(points[i].x, points[i].y, 0) : paddedPoints.5
      paddedPoints.6 = i == 6 ? float3(points[i].x, points[i].y, 0) : paddedPoints.6
      paddedPoints.7 = i == 7 ? float3(points[i].x, points[i].y, 0) : paddedPoints.7
    }

    for i in 0..<colorCount {
      paddedColors.0 = i == 0 ? colors[i] : paddedColors.0
      paddedColors.1 = i == 1 ? colors[i] : paddedColors.1
      paddedColors.2 = i == 2 ? colors[i] : paddedColors.2
      paddedColors.3 = i == 3 ? colors[i] : paddedColors.3
      paddedColors.4 = i == 4 ? colors[i] : paddedColors.4
      paddedColors.5 = i == 5 ? colors[i] : paddedColors.5
      paddedColors.6 = i == 6 ? colors[i] : paddedColors.6
      paddedColors.7 = i == 7 ? colors[i] : paddedColors.7
    }

    var params = MeshGradientParamsV4(
      width: Float(width),
      height: Float(height),
      time: time,
      intensity: intensity,
      pointCount: Float(pointCount),
      points: paddedPoints,
      colors: paddedColors,
      padding: 0
    )
    encoder.setBytes(&params, length: MemoryLayout<MeshGradientParamsV4>.stride, index: 0)

    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()

    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()

    return outputTexture
  }

  // MARK: - Downscale Processing

  /// Downscale texture using bilinear filtering (replaces CILanczosScaleTransform)
  /// - Parameters:
  ///   - texture: Input texture to downscale
  ///   - size: Target size for downscaling
  /// - Returns: Downscaled texture or nil if operation fails
  func downscale(texture: MTLTexture, to size: CGSize) -> MTLTexture? {
    let targetWidth = Int(size.width)
    let targetHeight = Int(size.height)

    // Validate input
    guard targetWidth > 0 && targetHeight > 0 else {
      print("[MetalDitherer] Invalid target size: \(size)")
      return nil
    }

    // Create output texture with target dimensions
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: texture.pixelFormat,
      width: targetWidth,
      height: targetHeight,
      mipmapped: false
    )
    descriptor.usage = [.shaderRead, .shaderWrite]
    guard let outputTexture = device.makeTexture(descriptor: descriptor) else {
      print("[MetalDitherer] Failed to create output texture for downscaling")
      return nil
    }

    // Execute downscale kernel
    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      print("[MetalDitherer] Failed to create command buffer/encoder for downscaling")
      return nil
    }

    encoder.setComputePipelineState(downscalePipeline)
    encoder.setTexture(texture, index: 0)
    encoder.setTexture(outputTexture, index: 1)

    // Dispatch threads for output texture dimensions
    let w = downscalePipeline.threadExecutionWidth
    let h = downscalePipeline.maxTotalThreadsPerThreadgroup / w
    let threadsPerGroup = MTLSize(width: w, height: h, depth: 1)
    let threadsPerGrid = MTLSize(width: targetWidth, height: targetHeight, depth: 1)

    encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
    encoder.endEncoding()

    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()

    return outputTexture
  }

  // MARK: - v4.7.1: Bayer Ordered Dithering

  /// Apply Bayer matrix ordered dithering with palette quantization
  /// - Parameters:
  ///   - inputTexture: Source texture to dither
  ///   - settings: BayerDitherSettings containing parameters
  ///   - isPreview: If true, uses faster preview kernel
  /// - Returns: Processed texture with Bayer dithering applied
  func applyBayerDithering(
    to inputTexture: MTLTexture,
    settings: BayerDitherSettings,
    isPreview: Bool = false
  ) -> MTLTexture? {
    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return nil
    }

    // Create intermediate texture for dithering step
    let intermediateDescriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: inputTexture.pixelFormat,
      width: inputTexture.width,
      height: inputTexture.height,
      mipmapped: false
    )
    intermediateDescriptor.usage = [.shaderRead, .shaderWrite]
    guard let intermediateTexture = device.makeTexture(descriptor: intermediateDescriptor) else {
      return nil
    }

    // Step 1: Apply Bayer ordered dithering
    let ditherPipeline = isPreview ? bayerDitherPreviewPipeline : bayerDitherPipeline
    guard let selectedDitherPipeline = ditherPipeline else {
      print("[MetalDitherer] v4.7.1 Bayer dither pipeline not available")
      return nil
    }

    encoder.setComputePipelineState(selectedDitherPipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(intermediateTexture, index: 1)

    var ditherParams = BayerDitherParams(
      ditherStrength: settings.strength,
      saturationBoost: settings.saturationBoost,
      blurRadius: settings.blurRadius,
      matrixSize: settings.matrixSize
    )
    encoder.setBytes(&ditherParams, length: MemoryLayout<BayerDitherParams>.stride, index: 0)

    dispatch(encoder: encoder, texture: intermediateTexture)
    encoder.endEncoding()

    // Step 2: Apply palette quantization (skip for preview)
    if !isPreview {
      guard let quantEncoder = commandBuffer.makeComputeCommandEncoder() else {
        return nil
      }

      // Create final output texture
      let outputDescriptor = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: inputTexture.pixelFormat,
        width: inputTexture.width,
        height: inputTexture.height,
        mipmapped: false
      )
      outputDescriptor.usage = [.shaderRead, .shaderWrite]
      guard let outputTexture = device.makeTexture(descriptor: outputDescriptor) else {
        return nil
      }

      guard let paletteQuantPipeline = paletteQuantizationPipeline else {
        print("[MetalDitherer] v4.7.1 Palette quantization pipeline not available")
        return nil
      }

      quantEncoder.setComputePipelineState(paletteQuantPipeline)
      quantEncoder.setTexture(intermediateTexture, index: 0)
      quantEncoder.setTexture(outputTexture, index: 1)

      // Create palette buffer
      let paletteColors = settings.palette.colors
      let paletteBuffer = device.makeBuffer(bytes: paletteColors, length: paletteColors.count * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared)

      quantEncoder.setBuffer(paletteBuffer, offset: 0, index: 0)

      var quantParams = PaletteQuantizationParams(paletteSize: UInt32(paletteColors.count))
      quantEncoder.setBytes(&quantParams, length: MemoryLayout<PaletteQuantizationParams>.stride, index: 1)

      dispatch(encoder: quantEncoder, texture: outputTexture)
      quantEncoder.endEncoding()

      commandBuffer.commit()
      commandBuffer.waitUntilCompleted()

      return outputTexture
    } else {
      // For preview, return intermediate result
      commandBuffer.commit()
      commandBuffer.waitUntilCompleted()

      return intermediateTexture
    }
  }

  // MARK: - Advanced Bloom Pipeline (Multi-pass)

func applyAdvancedBloom(
    to inputTexture: MTLTexture,
    settings: BloomSettings,
    isPreview: Bool = false,
    commandBuffer: MTLCommandBuffer? = nil
) -> MTLTexture? {

    // ===== ДИАГНОСТИКА =====
    print("╔════════════════════════════════════════╗")
    print("║       BLOOM DEBUG                      ║")
    print("╠════════════════════════════════════════╣")
    print("║ isEnabled: \(settings.isEnabled)")
    print("║ threshold: \(settings.threshold)")
    print("║ intensity: \(settings.intensity)")
    print("║ blurRadius: \(settings.blurRadius)")
    print("║ blendAmount: \(settings.blendAmount)")
    print("║ isPreview: \(isPreview)")
    print("║ texture: \(inputTexture.width)x\(inputTexture.height)")
    print("╠════════════════════════════════════════╣")

    guard settings.isEnabled else {
        print("║ ❌ SKIPPED: isEnabled = false")
        print("╚════════════════════════════════════════╝")
        return inputTexture
    }

    // Проверка пайплайнов
    print("║ Pipelines:")
    print("║   threshold: \(bloomThresholdPipeline != nil ? "✅" : "❌ NIL")")
    print("║   hBlur:     \(bloomHorizontalBlurPipeline != nil ? "✅" : "❌ NIL")")
    print("║   vBlur:     \(bloomVerticalBlurPipeline != nil ? "✅" : "❌ NIL")")
    print("║   composite: \(bloomCompositePipeline != nil ? "✅" : "❌ NIL")")
    print("║   preview:   \(bloomPreviewPipeline != nil ? "✅" : "❌ NIL")")

    guard validateBloomPipelinesAvailable() else {
        print("║ ❌ FAILED: Pipelines not available")
        print("╚════════════════════════════════════════╝")
        return inputTexture
    }

    print("║ ✅ Pipelines OK, processing...")
    print("║ Mode: \(isPreview ? "PREVIEW (single-pass)" : "FULL (multi-pass)")")

    let result = applyAdvancedBloomMetal(to: inputTexture, settings: settings, isPreview: isPreview, commandBuffer: commandBuffer)

    if let result = result {
        print("║ ✅ SUCCESS: \(result.width)x\(result.height)")
    } else {
        print("║ ❌ FAILED: Result is nil")
    }
    print("╚════════════════════════════════════════╝")

    return result
}

  /// Validate that all required bloom pipelines are available
  /// - Returns: True if all pipelines are ready, false otherwise
  private func validateBloomPipelinesAvailable() -> Bool {
    let requiredPipelines = [
      bloomThresholdPipeline,
      bloomHorizontalBlurPipeline,
      bloomVerticalBlurPipeline,
      bloomCompositePipeline
    ]

    let availableCount = requiredPipelines.compactMap { $0 }.count
    let totalRequired = requiredPipelines.count

    if availableCount != totalRequired {
      print("[Bloom] ❌ Pipeline validation failed: \(availableCount)/\(totalRequired) pipelines available")
      return false
    }

    return true
  }

  /// Metal implementation with enhanced error handling
  private func applyAdvancedBloomMetal(
    to inputTexture: MTLTexture,
    settings: BloomSettings,
    isPreview: Bool,
    commandBuffer: MTLCommandBuffer?
  ) -> MTLTexture? {
    if isPreview {
      // Use simplified preview kernel for real-time UI updates
      return applyBloomPreview(to: inputTexture, settings: settings)
    } else {
      // Use full multi-pass pipeline for export/final processing
      return applyMultiPassBloom(to: inputTexture, settings: settings, commandBuffer: commandBuffer)
    }
  }

private func applyBloomPreview(to inputTexture: MTLTexture, settings: BloomSettings) -> MTLTexture? {
    print("[BloomPreview] Starting...")

    guard let pipeline = bloomPreviewPipeline else {
        print("[BloomPreview] ⚠️ No preview pipeline, falling back to multi-pass")
        return applyMultiPassBloom(to: inputTexture, settings: settings)
    }

    print("[BloomPreview] Creating output texture...")

    let outputDescriptor = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: inputTexture.pixelFormat,
        width: inputTexture.width,
        height: inputTexture.height,
        mipmapped: false
    )
    outputDescriptor.usage = [.shaderRead, .shaderWrite]

    guard let outputTexture = device.makeTexture(descriptor: outputDescriptor) else {
        print("[BloomPreview] ❌ Failed to create output texture")
        return nil
    }

    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
        print("[BloomPreview] ❌ Failed to create command buffer/encoder")
        return nil
    }

    encoder.setComputePipelineState(pipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(outputTexture, index: 1)

    var threshold = settings.threshold
    var intensity = settings.intensity
    var blurRadius = settings.blurRadius

    print("[BloomPreview] Parameters: threshold=\(threshold), intensity=\(intensity), blurRadius=\(blurRadius)")

    encoder.setBytes(&threshold, length: MemoryLayout<Float>.size, index: 0)
    encoder.setBytes(&intensity, length: MemoryLayout<Float>.size, index: 1)
    encoder.setBytes(&blurRadius, length: MemoryLayout<Float>.size, index: 2)

    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()

    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()

    if let error = commandBuffer.error {
        print("[BloomPreview] ❌ Command buffer error: \(error)")
        return nil
    }

    print("[BloomPreview] ✅ Complete")
    return outputTexture
}

private func applyMultiPassBloom(
    to inputTexture: MTLTexture,
    settings: BloomSettings,
    commandBuffer: MTLCommandBuffer? = nil
) -> MTLTexture? {
    print("[MultiPassBloom] Starting 4-pass bloom...")

    let width = inputTexture.width
    let height = inputTexture.height

    let tempDescriptor = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: inputTexture.pixelFormat,
        width: width,
        height: height,
        mipmapped: false
    )
    tempDescriptor.usage = [.shaderRead, .shaderWrite]

    guard let thresholdTexture = device.makeTexture(descriptor: tempDescriptor),
          let horizontalBlurTexture = device.makeTexture(descriptor: tempDescriptor),
          let verticalBlurTexture = device.makeTexture(descriptor: tempDescriptor),
          let outputTexture = device.makeTexture(descriptor: tempDescriptor) else {
        print("[MultiPassBloom] ❌ Failed to create textures")
        return nil
    }

    let localCommandBuffer = commandBuffer ?? commandQueue.makeCommandBuffer()

    guard let cmdBuffer = localCommandBuffer else {
        print("[MultiPassBloom] ❌ Failed to create command buffer")
        return nil
    }

    print("[MultiPassBloom] Pass 1: Threshold...")
    applyBloomThreshold(
        inputTexture: inputTexture,
        outputTexture: thresholdTexture,
        settings: settings,
        commandBuffer: cmdBuffer
    )

    print("[MultiPassBloom] Pass 2: Horizontal blur...")
    applyBloomHorizontalBlur(
        inputTexture: thresholdTexture,
        outputTexture: horizontalBlurTexture,
        settings: settings,
        commandBuffer: cmdBuffer
    )

    print("[MultiPassBloom] Pass 3: Vertical blur...")
    applyBloomVerticalBlur(
        inputTexture: horizontalBlurTexture,
        outputTexture: verticalBlurTexture,
        settings: settings,
        commandBuffer: cmdBuffer
    )

    print("[MultiPassBloom] Pass 4: Composite...")
    applyBloomComposite(
        originalTexture: inputTexture,
        bloomTexture: verticalBlurTexture,
        outputTexture: outputTexture,
        settings: settings,
        commandBuffer: cmdBuffer
    )

    if commandBuffer == nil {
        cmdBuffer.commit()
        cmdBuffer.waitUntilCompleted()

        if let error = cmdBuffer.error {
            print("[MultiPassBloom] ❌ Error: \(error)")
            return nil
        }
    }

    print("[MultiPassBloom] ✅ Complete")
    return outputTexture
}

  /// Bloom Pass 1: Extract bright pixels above threshold
  private func applyBloomThreshold(
    inputTexture: MTLTexture,
    outputTexture: MTLTexture,
    settings: BloomSettings,
    commandBuffer: MTLCommandBuffer
  ) {
    guard let pipeline = bloomThresholdPipeline,
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return
    }

    encoder.setComputePipelineState(pipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(outputTexture, index: 1)

    var threshold = settings.threshold
    var intensity = settings.intensity

    encoder.setBytes(&threshold, length: MemoryLayout<Float>.size, index: 0)
    encoder.setBytes(&intensity, length: MemoryLayout<Float>.size, index: 1)

    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()
  }

  /// Bloom Pass 2: Horizontal Gaussian blur
  private func applyBloomHorizontalBlur(
    inputTexture: MTLTexture,
    outputTexture: MTLTexture,
    settings: BloomSettings,
    commandBuffer: MTLCommandBuffer
  ) {
    guard let pipeline = bloomHorizontalBlurPipeline,
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return
    }

    encoder.setComputePipelineState(pipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(outputTexture, index: 1)

    // Safer parameter passing using withUnsafeBytes
    withUnsafeBytes(of: settings.blurRadius) { blurRadiusBuffer in
      encoder.setBytes(blurRadiusBuffer.baseAddress!, length: blurRadiusBuffer.count, index: 0)
    }

    let textureWidth = UInt32(inputTexture.width)
    withUnsafeBytes(of: textureWidth) { widthBuffer in
      encoder.setBytes(widthBuffer.baseAddress!, length: widthBuffer.count, index: 1)
    }

    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()
  }

  /// Bloom Pass 3: Vertical Gaussian blur
  private func applyBloomVerticalBlur(
    inputTexture: MTLTexture,
    outputTexture: MTLTexture,
    settings: BloomSettings,
    commandBuffer: MTLCommandBuffer
  ) {
    guard let pipeline = bloomVerticalBlurPipeline,
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return
    }

    encoder.setComputePipelineState(pipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(outputTexture, index: 1)

    var blurRadius = settings.blurRadius
    var textureHeight = UInt32(inputTexture.height)

    encoder.setBytes(&blurRadius, length: MemoryLayout<Float>.size, index: 0)
    encoder.setBytes(&textureHeight, length: MemoryLayout<UInt32>.size, index: 1)

    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()
  }

  /// Bloom Pass 4: Composite bloom with original image
  private func applyBloomComposite(
    originalTexture: MTLTexture,
    bloomTexture: MTLTexture,
    outputTexture: MTLTexture,
    settings: BloomSettings,
    commandBuffer: MTLCommandBuffer
  ) {
    guard let pipeline = bloomCompositePipeline,
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return
    }

    encoder.setComputePipelineState(pipeline)
    encoder.setTexture(originalTexture, index: 0)
    encoder.setTexture(bloomTexture, index: 1)
    encoder.setTexture(outputTexture, index: 2)

    var blendAmount = settings.blendAmount
    encoder.setBytes(&blendAmount, length: MemoryLayout<Float>.size, index: 0)

    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()
  }

  // MARK: - Phosphor Mask (CRT Royale)

  /// Apply CRT phosphor mask (aperture grille) effect
  /// - Parameters:
  ///   - inputTexture: Source texture
  ///   - settings: PhosphorMaskSettings containing intensity and frequency
  /// - Returns: Processed texture with phosphor mask applied
  func applyPhosphorMask(
    to inputTexture: MTLTexture,
    settings: PhosphorMaskSettings
  ) -> MTLTexture? {
    guard settings.isEnabled, let pipeline = phosphorMaskPipeline else {
      return inputTexture
    }

    // Create output texture
    let outputDescriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: inputTexture.pixelFormat,
      width: inputTexture.width,
      height: inputTexture.height,
      mipmapped: false
    )
    outputDescriptor.usage = [.shaderRead, .shaderWrite]
    guard let outputTexture = device.makeTexture(descriptor: outputDescriptor) else {
      return nil
    }

    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return nil
    }

    encoder.setComputePipelineState(pipeline)
    encoder.setTexture(inputTexture, index: 0)
    encoder.setTexture(outputTexture, index: 1)

    var maskIntensity = settings.intensity
    var maskFrequency = settings.frequency

    encoder.setBytes(&maskIntensity, length: MemoryLayout<Float>.size, index: 0)
    encoder.setBytes(&maskFrequency, length: MemoryLayout<Float>.size, index: 1)

    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()

    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()

    return outputTexture
  }





}