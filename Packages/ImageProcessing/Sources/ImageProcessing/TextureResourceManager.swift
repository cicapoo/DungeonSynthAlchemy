//
//  TextureResourceManager.swift
//  ImageProcessing
//
//  v4.8.1: ASCII atlas generation REMOVED - consolidated into ASCIIEffect.swift
//  This file now only provides general texture resource management utilities.
//
//  ASCII functionality is now handled by:
//  - ASCIIEffect.swift -> ASCIIAtlasGenerator class
//  - ASCIIEffect.swift -> ASCIIEffectProcessor class
//

import Foundation
import Metal

/// Singleton manager for static texture resources
/// v4.8.1: ASCII atlas generation moved to ASCIIEffect.swift
public final class TextureResourceManager {
    public static let shared = TextureResourceManager()

    private var device: MTLDevice?
    private let lock = NSLock()

    private init() {}

    // MARK: - Device Management

    /// Set the Metal device for resource creation
    public func setDevice(_ device: MTLDevice) {
        lock.lock()
        defer { lock.unlock() }
        self.device = device
    }

    /// Get the current Metal device
    public func getDevice() -> MTLDevice? {
        lock.lock()
        defer { lock.unlock() }
        return device
    }

    // MARK: - Cleanup

    /// Clear all cached resources
    public func clearCache() {
        lock.lock()
        defer { lock.unlock() }
        device = nil
        print("[TextureResourceManager] Cache cleared")
    }
}
