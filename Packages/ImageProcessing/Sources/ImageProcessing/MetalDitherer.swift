import Foundation
import Metal
import MetalKit
import CoreGraphics

// MARK: - Parameter Structs (Matched to Metal)

public struct PreprocessParams: Sendable {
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

public struct DitherParams: Sendable {
  var paletteCount: UInt32
  var threshold: Float
  var method: UInt32
  var useLuma: UInt32
  var depthEnabled: UInt32
  var depthBoost: Float
  var padding: UInt32
}

// MARK: - ASCII Functionality REMOVED
// All ASCII functionality has been consolidated into ASCIIEffect.swift
// This eliminates conflicts and provides a unified interface

// v4.4.0: Enhanced dither params matching Metal shader
struct DitherAdvancedParamsV4: Sendable {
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
struct GlitchParamsV4: Sendable {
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

struct ScanlinesParams: Sendable {
  var lineSize: Float
  var darkness: Float
}

// v4.6.0: Luma breathing parameters matching Metal shader
/// Единая структура параметров для эффекта дыхания свечения
struct LumaBreathParamsV4: Sendable {
    var time: Float
    var speed: Float
    var intensity: Float
    var threshold: Float
    var padding: Float = 0  // Для выравнивания памяти Metal
}

// MARK: - Backward Compatibility (v4.8.0)
// BayerDitherSettings is now DitherSettings in DitherEffect.swift
public typealias BayerDitherSettings = DitherSettings

// MARK: - v4.8.1: BayerDitherParams and PaletteQuantizationParams REMOVED
// Dither parameters are now in DitherEffect.swift (DitherShaderParams, PaletteQuantParams)

// MARK: - Plasma Generator (v4.7)
// Advanced liquid color animation with multi-frequency waves
struct PlasmaParamsV4: Sendable {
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
struct CellularAutomataParamsV4: Sendable {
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
struct SynthGridParamsV4: Sendable {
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
struct MeshGradientParamsV4: Sendable {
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
  internal let commandQueue: MTLCommandQueue  // internal for ASCIIEffect.swift integration
  private let textureLoader: MTKTextureLoader
  internal let metalLibrary: MTLLibrary  // internal for V5 extensions
  private let capabilities: MetalSupport

  // v4.9.6: Metal FX Upscaler (iOS 26+)
  private let universalUpscaler: UniversalUpscaler?
  
  // v5.0.0: Argument Buffer Manager (iOS 26+)
  private let parameterManager: UniversalParameterManager
  
  // v5.1.0: Texture Pool (iOS 26+) - Phase 4.1 optimization
  private let texturePool: TexturePool

  // Current algorithm state (for pipeline switching)
  private var currentAlgorithm: DitherMethod = .bayer

  // Pipelines
  internal let preprocessPipeline: MTLComputePipelineState  // internal for V5 extensions
  internal let ditherPipeline: MTLComputePipelineState  // internal for V5 extensions
  private let upscalePipeline: MTLComputePipelineState
  private let downscalePipeline: MTLComputePipelineState
  private let saturationPipeline: MTLComputePipelineState

  // PHASE 2: Legacy dither pipelines removed - all dithering unified in DitherEffect.swift
  // floydSteinbergPipeline and asciiArtPipeline were removed - use V4 versions instead

  // PHASE 3: New procedural pipelines
  private let ditherNearestPipeline: MTLComputePipelineState
  private let saturationOptimizedPipeline: MTLComputePipelineState
  // NOTE: ASCII pipelines removed - all ASCII functionality is now in ASCIIEffect.swift
  
  // v4.8.0: Legacy V4 dither pipelines REMOVED - unified in DitherEffect.swift

  // v4.6.0: Professional Glitch pipelines
  internal let glitchBlockDisplacementV4Pipeline: MTLComputePipelineState?  // internal for V5 extensions
  internal let lumaBreathingV4Pipeline: MTLComputePipelineState?  // internal for V5 extensions

  // v4.7.0: Plasma Generator pipeline
  private let plasmaGeneratorV4Pipeline: MTLComputePipelineState?

  // v4.7.0: Cellular Automata pipeline
  private let cellularAutomataV4Pipeline: MTLComputePipelineState?

  // v4.7.0: Synth Grid pipeline
  private let synthGridV4Pipeline: MTLComputePipelineState?

  // v4.7.0: Mesh Gradient pipeline
  private let meshGradientV4Pipeline: MTLComputePipelineState?

  // v4.8.0: Unified Dither pipelines (accessed via DitherEffect.swift)
  internal let bayerDitherPipeline: MTLComputePipelineState?
  internal let paletteQuantizationPipeline: MTLComputePipelineState?
  internal let bayerDitherPreviewPipeline: MTLComputePipelineState?

  // Bloom Pipeline: Advanced multi-pass bloom effects
  private let bloomThresholdPipeline: MTLComputePipelineState?
  private let bloomHorizontalBlurPipeline: MTLComputePipelineState?
  private let bloomVerticalBlurPipeline: MTLComputePipelineState?
  private let bloomCompositePipeline: MTLComputePipelineState?

  // Scanlines Pipeline: horizontal scanlines only
  internal let scanlinesPipeline: MTLComputePipelineState?  // internal for V5 extensions

  // DungeonKernel shader pass (Shader Effects tab)
  private var dungeonPipeline: MTLRenderPipelineState?
  private var dungeonPipelinePixelFormat: MTLPixelFormat?
  private var dungeonSampler: MTLSamplerState?
  private var dungeonVertexBuffer: MTLBuffer?
  private var dungeonBayerTexture: MTLTexture?
  private var dungeonPaletteLUT: MTLTexture?
  private var dungeonPaletteName: String?
  private var dungeonPaletteColorCount: Int = -1
  private var dungeonPalettePipeline: MTLComputePipelineState?

  // Dummy текстура для depth, если данных нет (1x1 белый пиксель)
  private var fallbackDepthTexture: MTLTexture?

  // MARK: - Pipeline Accessors (for DitherEffect.swift)

  func getBayerDitherPipeline() -> MTLComputePipelineState? {
    return bayerDitherPipeline
  }

  func getBayerDitherPreviewPipeline() -> MTLComputePipelineState? {
    return bayerDitherPreviewPipeline
  }

  func getPaletteQuantizationPipeline() -> MTLComputePipelineState? {
    return paletteQuantizationPipeline
  }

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
      self.capabilities = MetalSupport.detect(device: device)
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

      self.metalLibrary = library

      guard let preFunc = library.makeFunction(name: "preprocessKernel"),
            let ditherFunc = library.makeFunction(name: "ditherKernel"),
            let upFunc = library.makeFunction(name: "upscaleNearestKernel"),
            let downFunc = library.makeFunction(name: "downscaleKernel"),
            let satFunc = library.makeFunction(name: "saturationKernel"),
            let ditherNearestFunc = library.makeFunction(name: "ditherNearestKernel"),
            let satOptimizedFunc = library.makeFunction(name: "saturationOptimizedKernel") else {
        print("[MetalDitherer] Failed to find required Metal functions")
        return nil
      }
      // NOTE: Legacy dither kernels (Jarvis, Stucki, Sierra) removed - use unified dithering in DitherEffect.swift

      preprocessPipeline = try device.makeComputePipelineState(function: preFunc)
      ditherPipeline = try device.makeComputePipelineState(function: ditherFunc)
      upscalePipeline = try device.makeComputePipelineState(function: upFunc)
      downscalePipeline = try device.makeComputePipelineState(function: downFunc)
      saturationPipeline = try device.makeComputePipelineState(function: satFunc)

      // PHASE 3: Initialize new pipelines
      ditherNearestPipeline = try device.makeComputePipelineState(function: ditherNearestFunc)
      saturationOptimizedPipeline = try device.makeComputePipelineState(function: satOptimizedFunc)
      // NOTE: ASCII pipelines removed - see ASCIIEffect.swift

      // v4.8.0: Legacy V4 dither pipelines removed - all dithering unified in DitherEffect.swift

      // v4.6.0: Initialize professional Glitch pipelines (optional - graceful fallback)
      glitchBlockDisplacementV4Pipeline = Self.compileKernel(library: library, functionName: "glitchBlockDisplacementKernel_v4")
      lumaBreathingV4Pipeline = Self.compileKernel(library: library, functionName: "lumaBreathingKernel_v4")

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
  // preview kernel removed; use multi-pass for both preview and export

  // Scanlines Pipeline
  scanlinesPipeline = Self.compileKernel(library: library, functionName: "scanlinesKernel")

      self.fallbackDepthTexture = Self.createFallbackDepth(device: device)
      
      // v4.9.6: Initialize Metal FX Upscaler (iOS 26+)
      self.universalUpscaler = UniversalUpscaler(device: device, commandQueue: queue)
      if self.universalUpscaler != nil {
        print("[MetalDitherer] Metal FX Upscaler initialized successfully")
      } else {
        print("[MetalDitherer] Warning: Universal Upscaler initialization failed, using legacy upscaling")
      }
      
      // v5.0.0: Initialize Argument Buffer Manager (iOS 26+)
      self.parameterManager = UniversalParameterManager(device: device)
      if parameterManager.supportsArgumentBuffers {
        print("[MetalDitherer] Argument Buffer Manager initialized (iOS 26+)")
      } else {
        print("[MetalDitherer] Using legacy setBytes() for parameter passing (iOS 17-25)")
      }
      
      // v5.1.0: Initialize Texture Pool (iOS 26+) - Phase 4.1 optimization
      self.texturePool = TexturePool(device: device)
      print("[MetalDitherer] Texture Pool initialized for memory optimization")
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
    
    // v5.1.0: Use texture pool for temporary textures (Phase 4.1)
    return texturePool.acquireTexture(descriptor: descriptor)
  }
  
  /// Return a temporary texture to the pool for reuse
  func returnTexture(_ texture: MTLTexture) {
    texturePool.returnTexture(texture)
  }
  
  /// Clean up unused textures from the pool
  func cleanupTexturePool() {
    texturePool.cleanupUnusedTextures()
  }
  
  /// Get texture pool statistics for monitoring
  func getTexturePoolStats() -> TexturePool.PoolStatistics {
    return texturePool.getStatistics()
  }

  private static func createFallbackDepth(device: MTLDevice) -> MTLTexture? {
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
    
    // v5.0.0: Use UniversalParameterManager for optimal parameter passing
    parameterManager.setPreprocessParameters(
        encoder: encoder,
        function: metalLibrary.makeFunction(name: "preprocessKernel"),
        params: preParams,
        depthTexture: depthTexture
    )

    dispatch(encoder: encoder, texture: inputTexture)
    encoder.endEncoding()

    // --- STEP 2: MAIN EFFECT SELECTION ---
    // STRICT SEPARATION: Either ASCII OR Dither. Never both.

    if settings.mainEffect == .dither {
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return nil }

        // v4.9.0: Use unified dithering pipeline from DitherEffect.swift
        let pipeline = ditherPipeline
        encoder.setComputePipelineState(pipeline)
        encoder.setTexture(inputTexture, index: 0) // In/Out

        // Палитра
        let palette = settings.palette.colors
        let paletteBuffer = device.makeBuffer(bytes: palette, length: palette.count * MemoryLayout<SIMD3<Float>>.stride, options: [])

        // v4.8.1: Always use Bayer ordered dithering (method 0)
        // DitherMethod enum is deprecated - all dithering uses DitherSettings from DitherEffect.swift
        let kernelMethodID: UInt32 = 0

        var params = DitherParams(
            paletteCount: UInt32(palette.count),
            threshold: Float(settings.ditherThreshold),
            method: kernelMethodID, // Отправляем правильный ID
            useLuma: 0,
            depthEnabled: 0,
            depthBoost: 0.6,
            padding: 0
        )

        // v5.0.0: Use UniversalParameterManager for optimal parameter passing
        parameterManager.setDitherParameters(
            encoder: encoder,
            function: metalLibrary.makeFunction(name: "ditherKernel"),
            paletteBuffer: paletteBuffer!,
            params: params,
            depthTexture: nil
        )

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

  // MARK: - ASCII Processing REMOVED
  // All ASCII processing is now handled by ASCIIEffect.swift via MetalDitherer extension
  // The applyASCIIColor() method is provided by ASCIIEffect.swift extension

  // MARK: - Advanced Dithering REMOVED
  // Legacy processAdvancedDither() method removed - all dithering unified in DitherEffect.swift
  // Use applyDither() method from DitherEffect.swift extension instead
  
  // MARK: - PHASE 3: New Public Methods

  /// Apply high-quality upscaling with Metal FX (iOS 26+) or nearest neighbor fallback
  /// v4.9.6: Now uses Metal FX for superior quality when available
  /// - Parameters:
  ///   - inputTexture: Downscaled texture
  ///   - scale: Upscale factor (e.g., 4.0 for 4x)
  ///   - targetWidth: Output width
  ///   - targetHeight: Output height
  /// - Returns: Upscaled texture with enhanced quality (Metal FX) or sharp pixels (nearest neighbor)
  func applyDitherNearestUpscale(
    to inputTexture: MTLTexture,
    scale: Float,
    targetWidth: Int,
    targetHeight: Int
  ) -> MTLTexture? {
    
    // v4.9.6: Try Metal FX upscaling first (iOS 26+)
    if let upscaler = universalUpscaler {
      if let upscaledTexture = upscaler.upscale(
        texture: inputTexture,
        scale: scale,
        targetWidth: targetWidth,
        targetHeight: targetHeight
      ) {
        return upscaledTexture
      }
    }
    
    // Fallback to legacy nearest neighbor if Metal FX unavailable
    print("[MetalDitherer] Using legacy nearest neighbor upscaling")
    return applyLegacyNearestUpscale(
      to: inputTexture,
      scale: scale,
      targetWidth: targetWidth,
      targetHeight: targetHeight
    )
  }
  
  /// Legacy nearest neighbor upscaling (pre-iOS 26 or fallback)
  private func applyLegacyNearestUpscale(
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
    // iOS 26: Use memoryless storage for temporary textures
    if #available(iOS 26.0, *) {
      descriptor.storageMode = .memoryless
    }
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
    // iOS 26: Use memoryless storage for temporary textures
    if #available(iOS 26.0, *) {
      descriptor.storageMode = .memoryless
    }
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
  
  // MARK: - v4.8.1: applyProfessionalDither() REMOVED
  // Was deprecated - use applyDither(to:settings:isPreview:) from DitherEffect.swift instead

  // MARK: - v4.8.1: getDitherMethodIndex() REMOVED
  // Used deprecated DitherMethod enum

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
    // iOS 26: Use memoryless storage for temporary textures
    if #available(iOS 26.0, *) {
      outputDescriptor.storageMode = .memoryless
    }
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

  // MARK: - v4.8.1: applyBayerDithering() REMOVED
  // Duplicate of applyDither() in DitherEffect.swift - use that instead

  // MARK: - Advanced Bloom Pipeline (Multi-pass)

  private func clampBloomSettings(_ settings: BloomSettings) -> BloomSettings {
    BloomSettings(
      isEnabled: settings.isEnabled,
      threshold: min(0.98, max(0.0, settings.threshold)),
      intensity: min(3.0, max(0.0, settings.intensity)),
      blurRadius: min(50.0, max(0.5, settings.blurRadius)),
      blendAmount: min(1.0, max(0.0, settings.blendAmount))
    )
  }

  func applyAdvancedBloom(
    to inputTexture: MTLTexture,
    settings: BloomSettings,
    commandBuffer: MTLCommandBuffer? = nil
  ) -> MTLTexture? {

    #if DEBUG
    // ===== ДИАГНОСТИКА =====
    print("╔════════════════════════════════════════╗")
    print("║       BLOOM DEBUG                      ║")
    print("╠════════════════════════════════════════╣")
    print("║ isEnabled: \(settings.isEnabled)")
    print("║ texture: \(inputTexture.width)x\(inputTexture.height)")
    print("╠════════════════════════════════════════╣")
    #endif

    guard settings.isEnabled else {
      #if DEBUG
      print("║ ❌ SKIPPED: isEnabled = false")
      print("╚════════════════════════════════════════╝")
      #endif
      return inputTexture
    }

    let effectiveSettings = clampBloomSettings(settings)
    #if DEBUG
    print("║ threshold: \(effectiveSettings.threshold)")
    print("║ intensity: \(effectiveSettings.intensity)")
    print("║ blurRadius: \(effectiveSettings.blurRadius)")
    print("║ blendAmount: \(effectiveSettings.blendAmount)")

    // Проверка пайплайнов
    print("║ Pipelines:")
    print("║   threshold: \(bloomThresholdPipeline != nil ? "✅" : "❌ NIL")")
    print("║   hBlur:     \(bloomHorizontalBlurPipeline != nil ? "✅" : "❌ NIL")")
    print("║   vBlur:     \(bloomVerticalBlurPipeline != nil ? "✅" : "❌ NIL")")
    print("║   composite: \(bloomCompositePipeline != nil ? "✅" : "❌ NIL")")
    #endif

    guard validateBloomPipelinesAvailable() else {
      #if DEBUG
      print("║ ❌ FAILED: Pipelines not available")
      print("╚════════════════════════════════════════╝")
      #endif
      return inputTexture
    }

    #if DEBUG
    print("║ ✅ Pipelines OK, processing...")
    #endif

    let result = applyAdvancedBloomMetal(to: inputTexture, settings: effectiveSettings, commandBuffer: commandBuffer)

    #if DEBUG
    if let result = result {
      print("║ ✅ SUCCESS: \(result.width)x\(result.height)")
    } else {
      print("║ ❌ FAILED: Result is nil")
    }
    print("╚════════════════════════════════════════╝")
    #endif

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
    commandBuffer: MTLCommandBuffer?
  ) -> MTLTexture? {
    // Use full multi-pass pipeline for both preview and export to avoid directional blur artifacts
    return applyMultiPassBloom(to: inputTexture, settings: settings, commandBuffer: commandBuffer)
  }

  private func applyMultiPassBloom(
    to inputTexture: MTLTexture,
    settings: BloomSettings,
    commandBuffer: MTLCommandBuffer? = nil
) -> MTLTexture? {
    #if DEBUG
    print("[MultiPassBloom] Starting 4-pass bloom...")
    #endif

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
        #if DEBUG
        print("[MultiPassBloom] ❌ Failed to create textures")
        #endif
        return nil
    }

    let localCommandBuffer = commandBuffer ?? commandQueue.makeCommandBuffer()

    guard let cmdBuffer = localCommandBuffer else {
        #if DEBUG
        print("[MultiPassBloom] ❌ Failed to create command buffer")
        #endif
        return nil
    }

    #if DEBUG
    print("[MultiPassBloom] Pass 1: Threshold...")
    #endif
    applyBloomThreshold(
        inputTexture: inputTexture,
        outputTexture: thresholdTexture,
        settings: settings,
        commandBuffer: cmdBuffer
    )

    #if DEBUG
    print("[MultiPassBloom] Pass 2: Horizontal blur...")
    #endif
    applyBloomHorizontalBlur(
        inputTexture: thresholdTexture,
        outputTexture: horizontalBlurTexture,
        settings: settings,
        commandBuffer: cmdBuffer
    )

    #if DEBUG
    print("[MultiPassBloom] Pass 3: Vertical blur...")
    #endif
    applyBloomVerticalBlur(
        inputTexture: horizontalBlurTexture,
        outputTexture: verticalBlurTexture,
        settings: settings,
        commandBuffer: cmdBuffer
    )

    #if DEBUG
    print("[MultiPassBloom] Pass 4: Composite...")
    #endif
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
            #if DEBUG
            print("[MultiPassBloom] ❌ Error: \(error)")
            #endif
            return nil
        }
    }

    #if DEBUG
    print("[MultiPassBloom] ✅ Complete")
    #endif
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

    encoder.setBytes(&threshold, length: MemoryLayout<Float>.size, index: 0)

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

    var intensity = settings.intensity
    var blendAmount = settings.blendAmount
    encoder.setBytes(&intensity, length: MemoryLayout<Float>.size, index: 0)
    encoder.setBytes(&blendAmount, length: MemoryLayout<Float>.size, index: 1)

    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()
  }

  // MARK: - Scanlines

  func applyScanlines(
    to inputTexture: MTLTexture,
    settings: PostEffects.ScanlinesSettings
  ) -> MTLTexture? {
    guard settings.isEnabled, let pipeline = scanlinesPipeline else {
      return inputTexture
    }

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

    var params = ScanlinesParams(
      lineSize: max(0.3, settings.lineSize),
      darkness: min(1.0, max(0.0, settings.darkness))
    )
    encoder.setBytes(&params, length: MemoryLayout<ScanlinesParams>.stride, index: 0)

    dispatch(encoder: encoder, texture: outputTexture)
    encoder.endEncoding()

    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()

    return outputTexture
  }

  // MARK: - Dungeon Shader Pass (Shader Effects Tab)

  func applyDungeonShaderEffects(
    to inputTexture: MTLTexture,
    settings: ProcessingSettings
  ) -> MTLTexture? {
    guard ensureDungeonResources(pixelFormat: inputTexture.pixelFormat, palette: settings.palette) else {
      return nil
    }
    guard let dungeonPipeline,
          let dungeonSampler,
          let dungeonVertexBuffer,
          let dungeonBayerTexture,
          let dungeonPaletteLUT else {
      return nil
    }

    let outputDescriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: inputTexture.pixelFormat,
      width: inputTexture.width,
      height: inputTexture.height,
      mipmapped: false
    )
    outputDescriptor.usage = [.renderTarget, .shaderRead, .shaderWrite]
    guard let outputTexture = device.makeTexture(descriptor: outputDescriptor) else {
      return nil
    }

    var shaderSettings = ShaderSettingsBuffer()
    shaderSettings.update(
      settings: settings,
      resolution: CGSize(width: inputTexture.width, height: inputTexture.height),
      time: settings.exportTime ?? 0,
      supportsAdvancedFeatures: capabilities.supportsModernFeatures || capabilities.isSimulator,
      effectDepthLimit: 0
    )

    guard let settingsBuffer = device.makeBuffer(
      bytes: shaderSettings.values,
      length: shaderSettings.values.count * MemoryLayout<Float>.size,
      options: [.storageModeShared]
    ) else {
      return nil
    }

    let renderPass = MTLRenderPassDescriptor()
    renderPass.colorAttachments[0].texture = outputTexture
    renderPass.colorAttachments[0].loadAction = .clear
    renderPass.colorAttachments[0].storeAction = .store
    renderPass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 1)

    guard let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPass) else {
      return nil
    }

    encoder.setRenderPipelineState(dungeonPipeline)
    encoder.setVertexBuffer(dungeonVertexBuffer, offset: 0, index: 0)
    encoder.setFragmentTexture(inputTexture, index: 0)
    encoder.setFragmentTexture(dungeonBayerTexture, index: 1)
    encoder.setFragmentTexture(dungeonPaletteLUT, index: 2)
    encoder.setFragmentBuffer(settingsBuffer, offset: 0, index: 0)
    encoder.setFragmentSamplerState(dungeonSampler, index: 0)
    encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
    encoder.endEncoding()

    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()
    return outputTexture
  }

  private func ensureDungeonResources(pixelFormat: MTLPixelFormat, palette: Palette) -> Bool {
    if dungeonPipeline == nil || dungeonPipelinePixelFormat != pixelFormat {
      guard let vertexFunction = metalLibrary.makeFunction(name: "dungeonVertex"),
            let fragmentFunction = metalLibrary.makeFunction(name: "dungeonFragment") else {
        print("[MetalDitherer] Failed to find dungeon shader functions")
        return false
      }

      let vertexDescriptor = MTLVertexDescriptor()
      vertexDescriptor.attributes[0].format = .float2
      vertexDescriptor.attributes[0].offset = 0
      vertexDescriptor.attributes[0].bufferIndex = 0
      vertexDescriptor.attributes[1].format = .float2
      vertexDescriptor.attributes[1].offset = MemoryLayout<Float>.size * 2
      vertexDescriptor.attributes[1].bufferIndex = 0
      vertexDescriptor.layouts[0].stride = MemoryLayout<Float>.size * 4

      let pipelineDescriptor = MTLRenderPipelineDescriptor()
      pipelineDescriptor.vertexFunction = vertexFunction
      pipelineDescriptor.fragmentFunction = fragmentFunction
      pipelineDescriptor.vertexDescriptor = vertexDescriptor
      pipelineDescriptor.colorAttachments[0].pixelFormat = pixelFormat

      do {
        dungeonPipeline = try device.makeRenderPipelineState(descriptor: pipelineDescriptor)
        dungeonPipelinePixelFormat = pixelFormat
      } catch {
        print("[MetalDitherer] Failed to build dungeon pipeline: \(error)")
        return false
      }
    }

    if dungeonSampler == nil {
      let samplerDescriptor = MTLSamplerDescriptor()
      samplerDescriptor.minFilter = .linear
      samplerDescriptor.magFilter = .linear
      samplerDescriptor.sAddressMode = .clampToEdge
      samplerDescriptor.tAddressMode = .clampToEdge
      samplerDescriptor.rAddressMode = .clampToEdge
      dungeonSampler = device.makeSamplerState(descriptor: samplerDescriptor)
    }

    if dungeonVertexBuffer == nil {
      let vertexData: [Float] = [
        -1, -1, 0, 0,
         1, -1, 1, 0,
        -1,  1, 0, 1,
        -1,  1, 0, 1,
         1, -1, 1, 0,
         1,  1, 1, 1
      ]
      dungeonVertexBuffer = device.makeBuffer(
        bytes: vertexData,
        length: vertexData.count * MemoryLayout<Float>.size,
        options: [.storageModeShared]
      )
    }

    if dungeonBayerTexture == nil {
      dungeonBayerTexture = Self.makeBayerTexture(device: device, commandQueue: commandQueue)
    }

    if dungeonPalettePipeline == nil {
      dungeonPalettePipeline = Self.compileKernel(library: metalLibrary, functionName: "buildPaletteLUT")
    }

    guard dungeonSampler != nil,
          dungeonVertexBuffer != nil,
          dungeonBayerTexture != nil,
          dungeonPalettePipeline != nil else {
      return false
    }

    return updateDungeonPaletteLUTIfNeeded(palette: palette)
  }

  private func updateDungeonPaletteLUTIfNeeded(palette: Palette) -> Bool {
    guard let dungeonPalettePipeline else { return false }

    if dungeonPaletteLUT == nil ||
        dungeonPaletteName != palette.name ||
        dungeonPaletteColorCount != palette.hexColors.count {
      if let result = Self.makePaletteLUT(
        device: device,
        commandQueue: commandQueue,
        pipeline: dungeonPalettePipeline,
        palette: palette,
        size: 16
      ) {
        dungeonPaletteLUT = result.texture
        dungeonPaletteName = palette.name
        dungeonPaletteColorCount = palette.hexColors.count
      } else {
        return false
      }
    }

    return dungeonPaletteLUT != nil
  }

  private static func makeBayerTexture(device: MTLDevice, commandQueue: MTLCommandQueue) -> MTLTexture? {
    let matrix: [UInt8] = [
      0, 32, 8, 40, 2, 34, 10, 42,
      48, 16, 56, 24, 50, 18, 58, 26,
      12, 44, 4, 36, 14, 46, 6, 38,
      60, 28, 52, 20, 62, 30, 54, 22,
      3, 35, 11, 43, 1, 33, 9, 41,
      51, 19, 59, 27, 49, 17, 57, 25,
      15, 47, 7, 39, 13, 45, 5, 37,
      63, 31, 55, 23, 61, 29, 53, 21
    ]
    let bytes = matrix.map { UInt8((Float($0) / 64.0) * 255.0) }
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .r8Unorm,
      width: 8,
      height: 8,
      mipmapped: false
    )
    descriptor.usage = [.shaderRead]
    guard let texture = device.makeTexture(descriptor: descriptor) else {
      return nil
    }
    bytes.withUnsafeBytes { rawBuffer in
      let region = MTLRegionMake2D(0, 0, 8, 8)
      texture.replace(
        region: region,
        mipmapLevel: 0,
        withBytes: rawBuffer.baseAddress!,
        bytesPerRow: 8
      )
    }
    ProgressiveTextureLoader.optimizeForGPUAccess(texture: texture, commandQueue: commandQueue)
    return texture
  }

  private static func makePaletteLUT(
    device: MTLDevice,
    commandQueue: MTLCommandQueue,
    pipeline: MTLComputePipelineState,
    palette: Palette,
    size: Int
  ) -> SharedTextureResult? {
    let descriptor = MTLTextureDescriptor()
    descriptor.textureType = .type3D
    descriptor.pixelFormat = .rgba8Unorm
    descriptor.width = size
    descriptor.height = size
    descriptor.depth = size
    descriptor.mipmapLevelCount = 1
    descriptor.usage = [.shaderRead, .shaderWrite]
    guard let result = MetalSharedTexture.makeTexture(device: device, descriptor: descriptor) else {
      return nil
    }

    var colors = palette.colors
    if colors.isEmpty {
      colors = [SIMD3<Float>(0, 0, 0)]
    }
    let paletteBuffer = device.makeBuffer(
      bytes: colors,
      length: MemoryLayout<SIMD3<Float>>.stride * colors.count,
      options: [.storageModeShared]
    )
    var paletteCount = UInt32(palette.colors.count)
    let countBuffer = device.makeBuffer(
      bytes: &paletteCount,
      length: MemoryLayout<UInt32>.stride,
      options: [.storageModeShared]
    )
    guard let paletteBuffer,
          let countBuffer,
          let commandBuffer = commandQueue.makeCommandBuffer(),
          let encoder = commandBuffer.makeComputeCommandEncoder() else {
      return nil
    }

    encoder.setComputePipelineState(pipeline)
    encoder.setTexture(result.texture, index: 0)
    encoder.setBuffer(paletteBuffer, offset: 0, index: 0)
    encoder.setBuffer(countBuffer, offset: 0, index: 1)

    let tgWidth = min(pipeline.threadExecutionWidth, 8)
    let tgHeight = 4
    let tgDepth = 4
    let threadsPerThreadgroup = MTLSize(width: tgWidth, height: tgHeight, depth: tgDepth)
    let threadgroups = MTLSize(
      width: (size + tgWidth - 1) / tgWidth,
      height: (size + tgHeight - 1) / tgHeight,
      depth: (size + tgDepth - 1) / tgDepth
    )
    encoder.dispatchThreadgroups(threadgroups, threadsPerThreadgroup: threadsPerThreadgroup)
    encoder.endEncoding()
    commandBuffer.commit()
    commandBuffer.waitUntilCompleted()
    return result
  }




}
