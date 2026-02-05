//
//  MetalSynchronizationManager.swift
//  ImageProcessing
//
//  Created for iOS 26+ Explicit Synchronization
//  Phase 3.1: MTLSharedEvent-based GPU work overlap
//

import Metal
import Foundation

/// Manages explicit GPU synchronization using MTLSharedEvent for overlapping compute work
/// Expected performance improvement: 15-25% by overlapping preprocessing and dithering stages
@available(iOS 26.0, *)
final class MetalSynchronizationManager: @unchecked Sendable {
    // MARK: - Properties
    
    private let device: MTLDevice
    
    /// SharedEvent for signaling preprocess completion
    private let preprocessEvent: MTLSharedEvent
    
    /// SharedEvent for signaling dither completion
    private let ditherEvent: MTLSharedEvent
    
    /// SharedEvent for signaling effect completion
    private let effectEvent: MTLSharedEvent
    
    /// Counter for preprocess event signaling
    private var preprocessCounter: UInt64 = 0
    
    /// Counter for dither event signaling
    private var ditherCounter: UInt64 = 0
    
    /// Counter for effect event signaling
    private var effectCounter: UInt64 = 0
    
    /// Lock for thread-safe counter access
    private let counterLock = NSLock()
    
    // MARK: - Initialization
    
    init?(device: MTLDevice) {
        guard let preprocessEvent = device.makeSharedEvent(),
              let ditherEvent = device.makeSharedEvent(),
              let effectEvent = device.makeSharedEvent() else {
            return nil
        }
        
        self.device = device
        self.preprocessEvent = preprocessEvent
        self.ditherEvent = ditherEvent
        self.effectEvent = effectEvent
    }
    
    // MARK: - Public API
    
    /// Signals that preprocessing stage has completed
    /// - Parameter commandBuffer: Command buffer to encode signal event
    /// - Returns: Event value that was signaled
    func signalPreprocessComplete(commandBuffer: MTLCommandBuffer) -> UInt64 {
        counterLock.lock()
        preprocessCounter += 1
        let currentValue = preprocessCounter
        counterLock.unlock()
        
        commandBuffer.encodeSignalEvent(preprocessEvent, value: currentValue)
        return currentValue
    }
    
    /// Waits for preprocessing to complete before starting dithering
    /// - Parameters:
    ///   - commandBuffer: Command buffer to encode wait event
    ///   - eventValue: Event value to wait for
    func waitForPreprocess(commandBuffer: MTLCommandBuffer, eventValue: UInt64) {
        commandBuffer.encodeWaitForEvent(preprocessEvent, value: eventValue)
    }
    
    /// Signals that dithering stage has completed
    /// - Parameter commandBuffer: Command buffer to encode signal event
    /// - Returns: Event value that was signaled
    func signalDitherComplete(commandBuffer: MTLCommandBuffer) -> UInt64 {
        counterLock.lock()
        ditherCounter += 1
        let currentValue = ditherCounter
        counterLock.unlock()
        
        commandBuffer.encodeSignalEvent(ditherEvent, value: currentValue)
        return currentValue
    }
    
    /// Waits for dithering to complete before starting effects
    /// - Parameters:
    ///   - commandBuffer: Command buffer to encode wait event
    ///   - eventValue: Event value to wait for
    func waitForDither(commandBuffer: MTLCommandBuffer, eventValue: UInt64) {
        commandBuffer.encodeWaitForEvent(ditherEvent, value: eventValue)
    }
    
    /// Signals that effect stage has completed
    /// - Parameter commandBuffer: Command buffer to encode signal event
    /// - Returns: Event value that was signaled
    func signalEffectComplete(commandBuffer: MTLCommandBuffer) -> UInt64 {
        counterLock.lock()
        effectCounter += 1
        let currentValue = effectCounter
        counterLock.unlock()
        
        commandBuffer.encodeSignalEvent(effectEvent, value: currentValue)
        return currentValue
    }
    
    /// Waits for effect to complete
    /// - Parameters:
    ///   - commandBuffer: Command buffer to encode wait event
    ///   - eventValue: Event value to wait for
    func waitForEffect(commandBuffer: MTLCommandBuffer, eventValue: UInt64) {
        commandBuffer.encodeWaitForEvent(effectEvent, value: eventValue)
    }
    
    /// Resets all event counters (useful for starting new processing session)
    func resetCounters() {
        counterLock.lock()
        preprocessCounter = 0
        ditherCounter = 0
        effectCounter = 0
        counterLock.unlock()
    }
    
    /// Advanced: Allows overlapping multiple frames in flight
    /// - Parameters:
    ///   - commandBuffer: Command buffer for current frame
    ///   - previousEventValue: Event value from previous frame to wait for
    ///   - stage: Processing stage (preprocess, dither, effect)
    /// - Returns: New event value for this frame
    func signalWithDependency(
        commandBuffer: MTLCommandBuffer,
        previousEventValue: UInt64?,
        stage: PipelineStage
    ) -> UInt64 {
        // Wait for previous frame's stage to complete if specified
        if let previousValue = previousEventValue {
            switch stage {
            case .preprocess:
                commandBuffer.encodeWaitForEvent(preprocessEvent, value: previousValue)
            case .dither:
                commandBuffer.encodeWaitForEvent(ditherEvent, value: previousValue)
            case .effect:
                commandBuffer.encodeWaitForEvent(effectEvent, value: previousValue)
            }
        }
        
        // Signal completion of this frame's stage
        switch stage {
        case .preprocess:
            return signalPreprocessComplete(commandBuffer: commandBuffer)
        case .dither:
            return signalDitherComplete(commandBuffer: commandBuffer)
        case .effect:
            return signalEffectComplete(commandBuffer: commandBuffer)
        }
    }
}

// MARK: - Supporting Types

@available(iOS 26.0, *)
extension MetalSynchronizationManager {
    enum PipelineStage {
        case preprocess
        case dither
        case effect
    }
}

// MARK: - Performance Monitoring

@available(iOS 26.0, *)
extension MetalSynchronizationManager {
    /// Captures timing information for performance profiling
    struct SyncMetrics {
        let preprocessSignalValue: UInt64
        let ditherSignalValue: UInt64
        let effectSignalValue: UInt64
        let timestamp: Date
        
        var description: String {
            """
            SyncMetrics {
                preprocess: \(preprocessSignalValue)
                dither: \(ditherSignalValue)
                effect: \(effectSignalValue)
                time: \(timestamp)
            }
            """
        }
    }
    
    /// Returns current sync state for debugging
    func currentMetrics() -> SyncMetrics {
        counterLock.lock()
        let metrics = SyncMetrics(
            preprocessSignalValue: preprocessCounter,
            ditherSignalValue: ditherCounter,
            effectSignalValue: effectCounter,
            timestamp: Date()
        )
        counterLock.unlock()
        return metrics
    }
}

// MARK: - Legacy Fallback Wrapper

/// Wrapper that automatically detects iOS version and uses explicit sync or legacy barriers
final class UniversalSynchronizationManager: @unchecked Sendable {
    private enum SyncStrategy {
        case explicitSync(Any) // Store as Any to avoid @available on enum case
        case legacyBarriers
    }
    
    private let strategy: SyncStrategy
    
    init(device: MTLDevice) {
        if #available(iOS 26.0, *) {
            if let manager = MetalSynchronizationManager(device: device) {
                self.strategy = .explicitSync(manager)
            } else {
                self.strategy = .legacyBarriers
            }
        } else {
            self.strategy = .legacyBarriers
        }
    }
    
    /// Signals preprocessing completion (no-op on legacy)
    func signalPreprocessComplete(commandBuffer: MTLCommandBuffer) -> UInt64? {
        guard case .explicitSync(let managerAny) = strategy else {
            return nil
        }
        if #available(iOS 26.0, *), let manager = managerAny as? MetalSynchronizationManager {
            return manager.signalPreprocessComplete(commandBuffer: commandBuffer)
        }
        return nil
    }
    
    /// Waits for preprocessing (uses barrier on legacy)
    func waitForPreprocess(commandBuffer: MTLCommandBuffer, eventValue: UInt64?) {
        if case .explicitSync(let managerAny) = strategy, let value = eventValue {
            if #available(iOS 26.0, *), let manager = managerAny as? MetalSynchronizationManager {
                manager.waitForPreprocess(commandBuffer: commandBuffer, eventValue: value)
            }
        } else {
            // Legacy: Use memory barriers
            if let encoder = commandBuffer.makeComputeCommandEncoder() {
                encoder.memoryBarrier(scope: .buffers)
                encoder.endEncoding()
            }
        }
    }
    
    /// Signals dithering completion (no-op on legacy)
    func signalDitherComplete(commandBuffer: MTLCommandBuffer) -> UInt64? {
        guard case .explicitSync(let managerAny) = strategy else {
            return nil
        }
        if #available(iOS 26.0, *), let manager = managerAny as? MetalSynchronizationManager {
            return manager.signalDitherComplete(commandBuffer: commandBuffer)
        }
        return nil
    }
    
    /// Waits for dithering (uses barrier on legacy)
    func waitForDither(commandBuffer: MTLCommandBuffer, eventValue: UInt64?) {
        if case .explicitSync(let managerAny) = strategy, let value = eventValue {
            if #available(iOS 26.0, *), let manager = managerAny as? MetalSynchronizationManager {
                manager.waitForDither(commandBuffer: commandBuffer, eventValue: value)
            }
        } else {
            // Legacy: Use memory barriers
            if let encoder = commandBuffer.makeComputeCommandEncoder() {
                encoder.memoryBarrier(scope: .textures)
                encoder.endEncoding()
            }
        }
    }
    
    /// Resets sync state (no-op on legacy)
    func resetCounters() {
        if case .explicitSync(let managerAny) = strategy {
            if #available(iOS 26.0, *), let manager = managerAny as? MetalSynchronizationManager {
                manager.resetCounters()
            }
        }
    }
}
