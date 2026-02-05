import Foundation
import Metal
import simd

// MARK: - Argument Buffer Manager
// v5.0.0: Optimized parameter passing using MTLArgumentEncoder
// Single unified buffer instead of multiple setBytes() calls
// Expected performance gain: 20-30% in parameter setup time

/// Manages Metal argument buffers for efficient parameter passing to shaders
@available(iOS 26.0, *)
public final class ArgumentBufferManager {
    
    private let device: MTLDevice
    
    // Cached argument encoders (one per kernel type)
    private var ditherEncoder: MTLArgumentEncoder?
    private var preprocessEncoder: MTLArgumentEncoder?
    private var effectEncoder: MTLArgumentEncoder?
    private var generatorEncoder: MTLArgumentEncoder?
    
    // Cached argument buffers (reusable)
    private var ditherArgumentBuffer: MTLBuffer?
    private var preprocessArgumentBuffer: MTLBuffer?
    private var effectArgumentBuffer: MTLBuffer?
    private var generatorArgumentBuffer: MTLBuffer?
    
    public init(device: MTLDevice) {
        self.device = device
    }
    
    // MARK: - Encoder Creation
    
    /// Create argument encoder for dither kernels
    func createDitherArgumentEncoder(from function: MTLFunction) -> MTLArgumentEncoder? {
        if let cached = ditherEncoder {
            return cached
        }
        
        // Argument indices for ditherKernelArgumentBuffer:
        // 0: palette buffer
        // 1: params struct
        // 2: optional depth texture
        let encoder = function.makeArgumentEncoder(bufferIndex: 10) // Using buffer index 10 for argument buffer
        ditherEncoder = encoder
        return encoder
    }
    
    /// Create argument encoder for preprocess kernels
    func createPreprocessArgumentEncoder(from function: MTLFunction) -> MTLArgumentEncoder? {
        if let cached = preprocessEncoder {
            return cached
        }
        
        let encoder = function.makeArgumentEncoder(bufferIndex: 10)
        preprocessEncoder = encoder
        return encoder
    }
    
    /// Create argument encoder for effect kernels (glitch, luma breath, scanlines, etc.)
    func createEffectArgumentEncoder(from function: MTLFunction) -> MTLArgumentEncoder? {
        if let cached = effectEncoder {
            return cached
        }
        
        let encoder = function.makeArgumentEncoder(bufferIndex: 10)
        effectEncoder = encoder
        return encoder
    }
    
    /// Create argument encoder for generator kernels (plasma, cellular, synth grid, mesh gradient)
    func createGeneratorArgumentEncoder(from function: MTLFunction) -> MTLArgumentEncoder? {
        if let cached = generatorEncoder {
            return cached
        }
        
        let encoder = function.makeArgumentEncoder(bufferIndex: 10)
        generatorEncoder = encoder
        return encoder
    }
    
    // MARK: - Argument Buffer Creation
    
    /// Create or reuse dither argument buffer
    func getDitherArgumentBuffer(encoder: MTLArgumentEncoder) -> MTLBuffer? {
        if let buffer = ditherArgumentBuffer, buffer.length >= encoder.encodedLength {
            return buffer
        }
        
        let buffer = device.makeBuffer(length: encoder.encodedLength, options: .storageModeShared)
        ditherArgumentBuffer = buffer
        return buffer
    }
    
    /// Create or reuse preprocess argument buffer
    func getPreprocessArgumentBuffer(encoder: MTLArgumentEncoder) -> MTLBuffer? {
        if let buffer = preprocessArgumentBuffer, buffer.length >= encoder.encodedLength {
            return buffer
        }
        
        let buffer = device.makeBuffer(length: encoder.encodedLength, options: .storageModeShared)
        preprocessArgumentBuffer = buffer
        return buffer
    }
    
    /// Create or reuse effect argument buffer
    func getEffectArgumentBuffer(encoder: MTLArgumentEncoder) -> MTLBuffer? {
        if let buffer = effectArgumentBuffer, buffer.length >= encoder.encodedLength {
            return buffer
        }
        
        let buffer = device.makeBuffer(length: encoder.encodedLength, options: .storageModeShared)
        effectArgumentBuffer = buffer
        return buffer
    }
    
    /// Create or reuse generator argument buffer
    func getGeneratorArgumentBuffer(encoder: MTLArgumentEncoder) -> MTLBuffer? {
        if let buffer = generatorArgumentBuffer, buffer.length >= encoder.encodedLength {
            return buffer
        }
        
        let buffer = device.makeBuffer(length: encoder.encodedLength, options: .storageModeShared)
        generatorArgumentBuffer = buffer
        return buffer
    }
    
    // MARK: - Dither Parameter Encoding
    
    /// Encode dither parameters into argument buffer
    /// Note: Textures cannot be in argument buffers, pass them separately to kernel
    func encodeDitherArguments(
        encoder: MTLArgumentEncoder,
        argumentBuffer: MTLBuffer,
        paletteBuffer: MTLBuffer,
        params: DitherParams
    ) {
        encoder.setArgumentBuffer(argumentBuffer, offset: 0)
        
        // Encode palette buffer pointer at index 0
        encoder.setBuffer(paletteBuffer, offset: 0, index: 0)
        
        // Encode params struct at index 1
        encoder.constantData(at: 1).storeBytes(of: params, as: DitherParams.self)
    }
    
    // MARK: - Preprocess Parameter Encoding
    
    /// Encode preprocess parameters into argument buffer
    /// Note: Textures cannot be in argument buffers, pass them separately to kernel
    func encodePreprocessArguments(
        encoder: MTLArgumentEncoder,
        argumentBuffer: MTLBuffer,
        params: PreprocessParams
    ) {
        encoder.setArgumentBuffer(argumentBuffer, offset: 0)
        
        // Encode params struct at index 0
        encoder.constantData(at: 0).storeBytes(of: params, as: PreprocessParams.self)
    }
    
    // MARK: - Effect Parameter Encoding
    
    /// Encode glitch effect parameters into argument buffer
    func encodeGlitchArguments(
        encoder: MTLArgumentEncoder,
        argumentBuffer: MTLBuffer,
        params: GlitchParamsV4
    ) {
        encoder.setArgumentBuffer(argumentBuffer, offset: 0)
        encoder.constantData(at: 0).storeBytes(of: params, as: GlitchParamsV4.self)
    }
    
    /// Encode luma breathing parameters into argument buffer
    func encodeLumaBreathArguments(
        encoder: MTLArgumentEncoder,
        argumentBuffer: MTLBuffer,
        params: LumaBreathParamsV4
    ) {
        encoder.setArgumentBuffer(argumentBuffer, offset: 0)
        encoder.constantData(at: 0).storeBytes(of: params, as: LumaBreathParamsV4.self)
    }
    
    /// Encode scanlines parameters into argument buffer
    func encodeScanlinesArguments(
        encoder: MTLArgumentEncoder,
        argumentBuffer: MTLBuffer,
        params: ScanlinesParams
    ) {
        encoder.setArgumentBuffer(argumentBuffer, offset: 0)
        encoder.constantData(at: 0).storeBytes(of: params, as: ScanlinesParams.self)
    }
    
    // MARK: - Generator Parameter Encoding
    
    /// Encode plasma generator parameters into argument buffer
    func encodePlasmaArguments(
        encoder: MTLArgumentEncoder,
        argumentBuffer: MTLBuffer,
        params: PlasmaParamsV4
    ) {
        encoder.setArgumentBuffer(argumentBuffer, offset: 0)
        encoder.constantData(at: 0).storeBytes(of: params, as: PlasmaParamsV4.self)
    }
    
    /// Encode cellular automata parameters into argument buffer
    func encodeCellularAutomataArguments(
        encoder: MTLArgumentEncoder,
        argumentBuffer: MTLBuffer,
        params: CellularAutomataParamsV4
    ) {
        encoder.setArgumentBuffer(argumentBuffer, offset: 0)
        encoder.constantData(at: 0).storeBytes(of: params, as: CellularAutomataParamsV4.self)
    }
    
    /// Encode synth grid parameters into argument buffer
    func encodeSynthGridArguments(
        encoder: MTLArgumentEncoder,
        argumentBuffer: MTLBuffer,
        params: SynthGridParamsV4
    ) {
        encoder.setArgumentBuffer(argumentBuffer, offset: 0)
        encoder.constantData(at: 0).storeBytes(of: params, as: SynthGridParamsV4.self)
    }
    
    /// Encode mesh gradient parameters into argument buffer
    func encodeMeshGradientArguments(
        encoder: MTLArgumentEncoder,
        argumentBuffer: MTLBuffer,
        params: MeshGradientParamsV4
    ) {
        encoder.setArgumentBuffer(argumentBuffer, offset: 0)
        encoder.constantData(at: 0).storeBytes(of: params, as: MeshGradientParamsV4.self)
    }
    
    // MARK: - Resource Usage
    
    /// Mark argument buffer for use in compute encoder
    func useArgumentBuffer(_ buffer: MTLBuffer, in encoder: MTLComputeCommandEncoder) {
        encoder.useResource(buffer, usage: .read)
    }
    
    /// Mark palette buffer for use (referenced in argument buffer)
    func usePaletteBuffer(_ buffer: MTLBuffer, in encoder: MTLComputeCommandEncoder) {
        encoder.useResource(buffer, usage: .read)
    }
    
    /// Mark depth texture for use (referenced in argument buffer)
    func useDepthTexture(_ texture: MTLTexture, in encoder: MTLComputeCommandEncoder) {
        encoder.useResource(texture, usage: .read)
    }
}

// MARK: - Backward Compatibility Wrapper
// For iOS 17.0-25.x, provides fallback to traditional setBytes() approach

/// Universal parameter manager that automatically selects between argument buffers (iOS 26+) or setBytes (iOS 17-25)
public final class UniversalParameterManager {
    
    private let device: MTLDevice
    private var _argumentBufferManager: Any? // Store as Any to avoid @available on stored property
    
    @available(iOS 26.0, *)
    private var argumentBufferManager: ArgumentBufferManager? {
        if _argumentBufferManager == nil {
            _argumentBufferManager = ArgumentBufferManager(device: device)
        }
        return _argumentBufferManager as? ArgumentBufferManager
    }
    
    public init(device: MTLDevice) {
        self.device = device
    }
    /// Check if argument buffers are available
    public var supportsArgumentBuffers: Bool {
        if #available(iOS 26.0, *) {
            return true
        }
        return false
    }
    
    // MARK: - Dither Parameters
    
    /// Set dither parameters using optimal method for current iOS version
    public func setDitherParameters(
        encoder: MTLComputeCommandEncoder,
        function: MTLFunction?,
        paletteBuffer: MTLBuffer,
        params: DitherParams,
        depthTexture: MTLTexture?
    ) {
        if #available(iOS 26.0, *), let argManager = argumentBufferManager, let function = function {
            // iOS 26+: Use argument buffer
            guard let argEncoder = argManager.createDitherArgumentEncoder(from: function),
                  let argBuffer = argManager.getDitherArgumentBuffer(encoder: argEncoder) else {
                fallbackSetDitherParameters(encoder: encoder, paletteBuffer: paletteBuffer, params: params)
                return
            }
            
            argManager.encodeDitherArguments(
                encoder: argEncoder,
                argumentBuffer: argBuffer,
                paletteBuffer: paletteBuffer,
                params: params
            )
            
            encoder.setBuffer(argBuffer, offset: 0, index: 10)
            argManager.useArgumentBuffer(argBuffer, in: encoder)
            argManager.usePaletteBuffer(paletteBuffer, in: encoder)
            
            // Set depth texture separately (not in argument buffer)
            if let depthTexture = depthTexture {
                encoder.setTexture(depthTexture, index: 1)
                argManager.useDepthTexture(depthTexture, in: encoder)
            }
        } else {
            // iOS 17-25: Use traditional setBytes
            fallbackSetDitherParameters(encoder: encoder, paletteBuffer: paletteBuffer, params: params)
        }
    }
    
    private func fallbackSetDitherParameters(
        encoder: MTLComputeCommandEncoder,
        paletteBuffer: MTLBuffer,
        params: DitherParams
    ) {
        encoder.setBuffer(paletteBuffer, offset: 0, index: 1)
        var mutableParams = params
        encoder.setBytes(&mutableParams, length: MemoryLayout<DitherParams>.stride, index: 2)
    }
    
    // MARK: - Preprocess Parameters
    
    /// Set preprocess parameters using optimal method for current iOS version
    public func setPreprocessParameters(
        encoder: MTLComputeCommandEncoder,
        function: MTLFunction?,
        params: PreprocessParams,
        depthTexture: MTLTexture?
    ) {
        if #available(iOS 26.0, *), let argManager = argumentBufferManager, let function = function {
            // iOS 26+: Use argument buffer
            guard let argEncoder = argManager.createPreprocessArgumentEncoder(from: function),
                  let argBuffer = argManager.getPreprocessArgumentBuffer(encoder: argEncoder) else {
                fallbackSetPreprocessParameters(encoder: encoder, params: params)
                return
            }
            
            argManager.encodePreprocessArguments(
                encoder: argEncoder,
                argumentBuffer: argBuffer,
                params: params
            )
            
            encoder.setBuffer(argBuffer, offset: 0, index: 10)
            argManager.useArgumentBuffer(argBuffer, in: encoder)
            
            // Set depth texture separately (not in argument buffer)
            if let depthTexture = depthTexture {
                encoder.setTexture(depthTexture, index: 1)
                argManager.useDepthTexture(depthTexture, in: encoder)
            }
        } else {
            // iOS 17-25: Use traditional setBytes
            fallbackSetPreprocessParameters(encoder: encoder, params: params)
        }
    }
    
    private func fallbackSetPreprocessParameters(
        encoder: MTLComputeCommandEncoder,
        params: PreprocessParams
    ) {
        var mutableParams = params
        encoder.setBytes(&mutableParams, length: MemoryLayout<PreprocessParams>.stride, index: 2)
    }
    
    // Additional parameter setters can be added here following the same pattern
}
