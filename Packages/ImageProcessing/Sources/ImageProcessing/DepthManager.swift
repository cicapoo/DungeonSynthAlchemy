import Foundation
import Metal
import CoreVideo

/// Manager for depth data processing from LiDAR/TrueDepth sensors
@MainActor
public final class DepthManager {
    
    public static let shared = DepthManager()
    
    private var device: MTLDevice?
    private var normalizeDepthPipeline: MTLComputePipelineState?
    private var commandQueue: MTLCommandQueue?
    
    private init() {
        setupMetal()
    }
    
    // MARK: - Setup
    
    private func setupMetal() {
        guard let device = MTLCreateSystemDefaultDevice() else {
            print("[DepthManager] Metal not available")
            return
        }
        
        self.device = device
        self.commandQueue = device.makeCommandQueue()
        
        // Load depth processing kernel
        guard let library = device.makeDefaultLibrary(),
              let normalizeFunc = library.makeFunction(name: "normalize_depth") else {
            print("[DepthManager] Failed to load depth shaders")
            return
        }
        
        do {
            normalizeDepthPipeline = try device.makeComputePipelineState(function: normalizeFunc)
        } catch {
            print("[DepthManager] Failed to create pipeline: \(error)")
        }
    }
    
    // MARK: - Public API
    
    /// Extract depth texture from depth data
    /// - Parameters:
    ///   - depthData: Raw depth data from camera
    ///   - width: Expected width
    ///   - height: Expected height
    /// - Returns: Normalized depth texture or nil
    public func extractDepth(from depthData: Data, width: Int, height: Int) -> MTLTexture? {
        guard let device = device,
              let pipeline = normalizeDepthPipeline,
              let commandQueue = commandQueue else {
            return nil
        }
        guard width > 0, height > 0 else {
            return nil
        }
        
        // Create depth texture from data
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .r16Float,
            width: width,
            height: height,
            mipmapped: false
        )
        descriptor.usage = [.shaderRead, .shaderWrite]
        
        guard let inputTexture = device.makeTexture(descriptor: descriptor),
              let outputTexture = device.makeTexture(descriptor: descriptor) else {
            return nil
        }
        
        // Copy depth data to texture
        let region = MTLRegionMake2D(0, 0, width, height)
        let bytesPerRow = width * MemoryLayout<Float16>.size
        let expectedSize = bytesPerRow * height
        guard depthData.count >= expectedSize else {
            print("[DepthManager] Depth data size mismatch: \(depthData.count) < \(expectedSize)")
            return nil
        }

        var didCopy = false
        depthData.withUnsafeBytes { ptr in
            guard let baseAddress = ptr.baseAddress else { return }
            inputTexture.replace(region: region, mipmapLevel: 0, withBytes: baseAddress, bytesPerRow: bytesPerRow)
            didCopy = true
        }
        guard didCopy else {
            print("[DepthManager] Depth data base address unavailable")
            return nil
        }
        
        // Normalize depth
        guard let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeComputeCommandEncoder() else {
            return nil
        }
        
        encoder.setComputePipelineState(pipeline)
        encoder.setTexture(inputTexture, index: 0)
        encoder.setTexture(outputTexture, index: 1)
        
        // Default normalization params
        var params = DepthNormalizeParams(minDepth: 0.0, maxDepth: 5.0, invert: false)
        encoder.setBytes(&params, length: MemoryLayout<DepthNormalizeParams>.size, index: 0)
        
        let threadsPerGroup = MTLSize(width: 8, height: 8, depth: 1)
        let threadsPerGrid = MTLSize(width: width, height: height, depth: 1)
        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerGroup)
        encoder.endEncoding()
        
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        
        return outputTexture
    }
    
    /// Extract depth from CVPixelBuffer (camera output)
    public func extractDepth(from pixelBuffer: CVPixelBuffer) -> MTLTexture? {
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        
        guard let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) else {
            return nil
        }
        
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let dataSize = bytesPerRow * height
        let data = Data(bytes: baseAddress, count: dataSize)
        
        return extractDepth(from: data, width: width, height: height)
    }
}

// MARK: - Parameter Struct

private struct DepthNormalizeParams {
    var minDepth: Float
    var maxDepth: Float
    var invert: Bool
    var padding1: UInt32 = 0
    var padding2: UInt32 = 0
    var padding3: UInt32 = 0
}
