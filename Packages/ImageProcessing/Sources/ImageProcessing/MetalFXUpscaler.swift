import Foundation
import Metal
import MetalKit

#if canImport(MetalFX)
import MetalFX
#endif

/// Metal FX Spatial Upscaler for high-quality image upscaling
/// Requires iOS 26.0+ and MetalFX framework
/// Falls back to nearest neighbor upscaling on older devices
@available(iOS 26.0, *)
public final class MetalFXUpscaler {
    
    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    
    // Metal FX spatial scaler (created per upscale operation due to varying dimensions)
    #if canImport(MetalFX)
    private var cachedScalers: [ScalerKey: MTLFXSpatialScaler] = [:]
    #endif
    
    // Fallback to nearest neighbor for unsupported configurations
    private let nearestNeighborPipeline: MTLComputePipelineState?
    
    // Cache key for reusing scalers with same dimensions
    private struct ScalerKey: Hashable {
        let inputWidth: Int
        let inputHeight: Int
        let outputWidth: Int
        let outputHeight: Int
        let pixelFormat: MTLPixelFormat
    }
    
    public init?(device: MTLDevice, commandQueue: MTLCommandQueue) {
        self.device = device
        self.commandQueue = commandQueue
        
        // Setup fallback nearest neighbor pipeline
        guard let library = device.makeDefaultLibrary(),
              let function = library.makeFunction(name: "ditherNearestKernel"),
              let pipeline = try? device.makeComputePipelineState(function: function) else {
            print("[MetalFXUpscaler] Failed to create fallback pipeline")
            return nil
        }
        
        self.nearestNeighborPipeline = pipeline
    }
    
    /// Apply high-quality spatial upscaling using Metal FX
    /// - Parameters:
    ///   - inputTexture: Source texture to upscale
    ///   - scale: Scale factor (e.g., 2.0 for 2x, 4.0 for 4x)
    ///   - targetWidth: Output width (must match scale)
    ///   - targetHeight: Output height (must match scale)
    /// - Returns: Upscaled texture with enhanced quality, or nil on error
    public func upscale(
        texture inputTexture: MTLTexture,
        scale: Float,
        targetWidth: Int,
        targetHeight: Int
    ) -> MTLTexture? {
        
        #if canImport(MetalFX)
        // Try Metal FX first (iOS 26+)
        if let fxTexture = upscaleWithMetalFX(
            texture: inputTexture,
            scale: scale,
            targetWidth: targetWidth,
            targetHeight: targetHeight
        ) {
            return fxTexture
        }
        #endif
        
        // Fallback to nearest neighbor
        print("[MetalFXUpscaler] Falling back to nearest neighbor upscaling")
        return upscaleWithNearestNeighbor(
            texture: inputTexture,
            scale: scale,
            targetWidth: targetWidth,
            targetHeight: targetHeight
        )
    }
    
    #if canImport(MetalFX)
    /// Metal FX spatial upscaling implementation
    private func upscaleWithMetalFX(
        texture inputTexture: MTLTexture,
        scale: Float,
        targetWidth: Int,
        targetHeight: Int
    ) -> MTLTexture? {
        
        // Create scaler key for caching
        let key = ScalerKey(
            inputWidth: inputTexture.width,
            inputHeight: inputTexture.height,
            outputWidth: targetWidth,
            outputHeight: targetHeight,
            pixelFormat: inputTexture.pixelFormat
        )
        
        // Get or create spatial scaler
        #if canImport(MetalFX)
        let scaler: MTLFXSpatialScaler
        if let cached = cachedScalers[key] {
            scaler = cached
        } else {
            // Create new spatial scaler descriptor
            let descriptor = MTLFXSpatialScalerDescriptor()
            descriptor.inputWidth = inputTexture.width
            descriptor.inputHeight = inputTexture.height
            descriptor.outputWidth = targetWidth
            descriptor.outputHeight = targetHeight
            descriptor.colorTextureFormat = inputTexture.pixelFormat
            
            // Create scaler
            guard let newScaler = descriptor.makeSpatialScaler(device: device) else {
                print("[MetalFXUpscaler] Failed to create Metal FX spatial scaler")
                return nil
            }
            
            scaler = newScaler
            
            // Cache for reuse (limit cache size)
            if cachedScalers.count < 5 {
                cachedScalers[key] = scaler
            }
        }
        #else
        print("[MetalFXUpscaler] MetalFX not available, fallback required")
        return nil
        #endif
        
        // Create output texture
        let outputDescriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: inputTexture.pixelFormat,
            width: targetWidth,
            height: targetHeight,
            mipmapped: false
        )
        outputDescriptor.usage = [.shaderRead, .shaderWrite]
        
        // iOS 26: Use memoryless storage for temporary textures
        if #available(iOS 26.0, *) {
            outputDescriptor.storageMode = .memoryless
        }
        
        guard let outputTexture = device.makeTexture(descriptor: outputDescriptor) else {
            print("[MetalFXUpscaler] Failed to create output texture")
            return nil
        }
        
        // Create command buffer and encoder
        guard let commandBuffer = commandQueue.makeCommandBuffer() else {
            print("[MetalFXUpscaler] Failed to create command buffer")
            return nil
        }
        
        #if canImport(MetalFX)
        // Set scaler inputs
        scaler.colorTexture = inputTexture
        scaler.outputTexture = outputTexture
        
        // Encode upscaling operation
        scaler.encode(commandBuffer: commandBuffer)
        #endif
        
        // Commit and wait
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        
        return outputTexture
    }
    #endif
    
    /// Fallback nearest neighbor upscaling
    private func upscaleWithNearestNeighbor(
        texture inputTexture: MTLTexture,
        scale: Float,
        targetWidth: Int,
        targetHeight: Int
    ) -> MTLTexture? {
        
        guard let pipeline = nearestNeighborPipeline,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeComputeCommandEncoder() else {
            return nil
        }
        
        // Create output texture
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
        
        // Setup compute pipeline
        encoder.setComputePipelineState(pipeline)
        encoder.setTexture(inputTexture, index: 0)
        encoder.setTexture(outputTexture, index: 1)
        
        var scaleParam = scale
        encoder.setBytes(&scaleParam, length: MemoryLayout<Float>.size, index: 0)
        
        // Dispatch threads
        let w = pipeline.threadExecutionWidth
        let h = pipeline.maxTotalThreadsPerThreadgroup / w
        let threadsPerGroup = MTLSize(width: w, height: h, depth: 1)
        let threadsPerGrid = MTLSize(width: targetWidth, height: targetHeight, depth: 1)
        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
        
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        
        return outputTexture
    }
    
    /// Clear scaler cache (call when memory pressure is detected)
    public func clearCache() {
        #if canImport(MetalFX)
        cachedScalers.removeAll()
        #endif
    }
}

// MARK: - Backward Compatibility Wrapper

/// Legacy wrapper for non-iOS 26 devices
public final class UniversalUpscaler {
    
    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private var _metalFXUpscaler: Any? // Store as Any to avoid @available on stored property
    
    @available(iOS 26.0, *)
    private var metalFXUpscaler: MetalFXUpscaler? {
        if _metalFXUpscaler == nil {
            _metalFXUpscaler = MetalFXUpscaler(device: device, commandQueue: commandQueue)
        }
        return _metalFXUpscaler as? MetalFXUpscaler
    }
    
    private let nearestNeighborPipeline: MTLComputePipelineState?
    
    public init?(device: MTLDevice, commandQueue: MTLCommandQueue) {
        self.device = device
        self.commandQueue = commandQueue
        
        // Setup fallback pipeline for pre-iOS 26
        guard let library = device.makeDefaultLibrary(),
              let function = library.makeFunction(name: "ditherNearestKernel"),
              let pipeline = try? device.makeComputePipelineState(function: function) else {
            print("[UniversalUpscaler] Failed to create pipeline")
            return nil
        }
        
        self.nearestNeighborPipeline = pipeline
    }
    
    /// Universal upscaling method - automatically selects best available method
    /// - Parameters:
    ///   - inputTexture: Source texture to upscale
    ///   - scale: Scale factor (e.g., 2.0 for 2x, 4.0 for 4x)
    ///   - targetWidth: Output width
    ///   - targetHeight: Output height
    /// - Returns: Upscaled texture
    public func upscale(
        texture inputTexture: MTLTexture,
        scale: Float,
        targetWidth: Int,
        targetHeight: Int
    ) -> MTLTexture? {
        
        // Use Metal FX on iOS 26+
        if #available(iOS 26.0, *),
           let fxUpscaler = metalFXUpscaler {
            return fxUpscaler.upscale(
                texture: inputTexture,
                scale: scale,
                targetWidth: targetWidth,
                targetHeight: targetHeight
            )
        }
        
        // Fallback to nearest neighbor on older iOS
        return upscaleWithNearestNeighbor(
            texture: inputTexture,
            scale: scale,
            targetWidth: targetWidth,
            targetHeight: targetHeight
        )
    }
    
    private func upscaleWithNearestNeighbor(
        texture inputTexture: MTLTexture,
        scale: Float,
        targetWidth: Int,
        targetHeight: Int
    ) -> MTLTexture? {
        
        guard let pipeline = nearestNeighborPipeline,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeComputeCommandEncoder() else {
            return nil
        }
        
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
        
        encoder.setComputePipelineState(pipeline)
        encoder.setTexture(inputTexture, index: 0)
        encoder.setTexture(outputTexture, index: 1)
        
        var scaleParam = scale
        encoder.setBytes(&scaleParam, length: MemoryLayout<Float>.size, index: 0)
        
        let w = pipeline.threadExecutionWidth
        let h = pipeline.maxTotalThreadsPerThreadgroup / w
        let threadsPerGroup = MTLSize(width: w, height: h, depth: 1)
        let threadsPerGrid = MTLSize(width: targetWidth, height: targetHeight, depth: 1)
        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
        
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        
        return outputTexture
    }
}
