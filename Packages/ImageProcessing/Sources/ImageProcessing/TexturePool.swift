//
//  TexturePool.swift
//  ImageProcessing
//
//  Created for iOS 26+ Memory Optimization
//  Phase 4.1: Texture recycling for 10-15% frame time reduction
//

import Metal
import Foundation

/// Thread-safe texture pool for reusing MTLTexture objects
/// Reduces allocation overhead by recycling textures with matching specifications
/// Expected performance improvement: 10-15% frame time reduction
public final class TexturePool: @unchecked Sendable {
    
    // MARK: - Types
    
    /// Key for identifying compatible textures
    private struct TextureKey: Hashable {
        let width: Int
        let height: Int
        let pixelFormat: MTLPixelFormat
        let usageRawValue: UInt  // Use rawValue for Hashable conformance
        
        init(descriptor: MTLTextureDescriptor) {
            self.width = descriptor.width
            self.height = descriptor.height
            self.pixelFormat = descriptor.pixelFormat
            self.usageRawValue = descriptor.usage.rawValue
        }
    }
    
    /// Pooled texture wrapper with metadata
    private class PooledTexture {
        let texture: MTLTexture
        let key: TextureKey
        var lastUsed: Date
        var useCount: Int
        
        init(texture: MTLTexture, key: TextureKey) {
            self.texture = texture
            self.key = key
            self.lastUsed = Date()
            self.useCount = 0
        }
        
        func markUsed() {
            lastUsed = Date()
            useCount += 1
        }
    }
    
    // MARK: - Properties
    
    private let device: MTLDevice
    private var pool: [TextureKey: [PooledTexture]] = [:]
    private let lock = NSLock()
    
    /// Maximum number of textures to cache per configuration
    private let maxTexturesPerKey: Int
    
    /// Maximum total number of cached textures
    private let maxTotalTextures: Int
    
    /// Time threshold for removing unused textures (in seconds)
    private let unusedTextureTimeout: TimeInterval
    
    /// Statistics for performance monitoring
    private var stats: PoolStatistics = PoolStatistics()
    
    // MARK: - Initialization
    
    /// Initialize texture pool
    /// - Parameters:
    ///   - device: Metal device
    ///   - maxTexturesPerKey: Maximum textures per configuration (default: 3)
    ///   - maxTotalTextures: Maximum total cached textures (default: 20)
    ///   - unusedTimeout: Timeout for removing unused textures in seconds (default: 30)
    public init(
        device: MTLDevice,
        maxTexturesPerKey: Int = 3,
        maxTotalTextures: Int = 20,
        unusedTimeout: TimeInterval = 30.0
    ) {
        self.device = device
        self.maxTexturesPerKey = maxTexturesPerKey
        self.maxTotalTextures = maxTotalTextures
        self.unusedTextureTimeout = unusedTimeout
    }
    
    // MARK: - Public API
    
    /// Acquire a texture from the pool or create a new one
    /// - Parameter descriptor: Texture descriptor
    /// - Returns: Reusable texture
    public func acquireTexture(descriptor: MTLTextureDescriptor) -> MTLTexture? {
        let key = TextureKey(descriptor: descriptor)
        
        lock.lock()
        defer { lock.unlock() }
        
        // Try to reuse existing texture
        if let pooledTextures = pool[key], !pooledTextures.isEmpty {
            if let pooled = pooledTextures.last {
                pool[key]?.removeLast()
                pooled.markUsed()
                stats.recordHit()
                return pooled.texture
            }
        }
        
        // Create new texture if pool is empty
        stats.recordMiss()
        guard let texture = device.makeTexture(descriptor: descriptor) else {
            return nil
        }
        
        return texture
    }
    
    /// Return a texture to the pool for reuse
    /// - Parameter texture: Texture to return
    public func returnTexture(_ texture: MTLTexture) {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: texture.pixelFormat,
            width: texture.width,
            height: texture.height,
            mipmapped: false
        )
        descriptor.usage = texture.usage
        
        let key = TextureKey(descriptor: descriptor)
        
        lock.lock()
        defer { lock.unlock() }
        
        // Check if we should pool this texture
        guard shouldPoolTexture(key: key) else {
            stats.recordEviction()
            return
        }
        
        let pooled = PooledTexture(texture: texture, key: key)
        
        if pool[key] == nil {
            pool[key] = []
        }
        
        // Limit pool size per key
        if let existingPool = pool[key], existingPool.count >= maxTexturesPerKey {
            // Remove oldest texture
            pool[key]?.removeFirst()
            stats.recordEviction()
        }
        
        pool[key]?.append(pooled)
        stats.recordReturn()
    }
    
    /// Clear all cached textures
    public func clear() {
        lock.lock()
        defer { lock.unlock() }
        
        let totalCleared = pool.values.reduce(0) { $0 + $1.count }
        pool.removeAll()
        stats.recordClear(count: totalCleared)
    }
    
    /// Remove unused textures that haven't been used recently
    public func cleanupUnusedTextures() {
        lock.lock()
        defer { lock.unlock() }
        
        let now = Date()
        var removedCount = 0
        
        for (key, textures) in pool {
            let filtered = textures.filter { pooled in
                let timeSinceLastUse = now.timeIntervalSince(pooled.lastUsed)
                return timeSinceLastUse < unusedTextureTimeout
            }
            
            removedCount += textures.count - filtered.count
            
            if filtered.isEmpty {
                pool.removeValue(forKey: key)
            } else {
                pool[key] = filtered
            }
        }
        
        if removedCount > 0 {
            stats.recordCleanup(count: removedCount)
        }
    }
    
    /// Get current pool statistics
    public func getStatistics() -> PoolStatistics {
        lock.lock()
        defer { lock.unlock() }
        
        var updatedStats = stats
        updatedStats.currentPoolSize = pool.values.reduce(0) { $0 + $1.count }
        updatedStats.uniqueConfigurations = pool.keys.count
        
        return updatedStats
    }
    
    // MARK: - Private Methods
    
    private func shouldPoolTexture(key: TextureKey) -> Bool {
        // Check total texture count
        let totalCount = pool.values.reduce(0) { $0 + $1.count }
        
        if totalCount >= maxTotalTextures {
            // Pool is full, try to remove oldest unused texture from a different key
            removeOldestUnusedTexture(excludingKey: key)
        }
        
        return true
    }
    
    private func removeOldestUnusedTexture(excludingKey: TextureKey) {
        var oldestKey: TextureKey?
        var oldestDate = Date()
        
        for (key, textures) in pool where key != excludingKey {
            if let oldest = textures.min(by: { $0.lastUsed < $1.lastUsed }) {
                if oldest.lastUsed < oldestDate {
                    oldestDate = oldest.lastUsed
                    oldestKey = key
                }
            }
        }
        
        if let keyToRemove = oldestKey, var textures = pool[keyToRemove] {
            textures.removeFirst()
            if textures.isEmpty {
                pool.removeValue(forKey: keyToRemove)
            } else {
                pool[keyToRemove] = textures
            }
            stats.recordEviction()
        }
    }
    
    // MARK: - Statistics
    
    /// Performance statistics for the texture pool
    public struct PoolStatistics: Sendable {
        public var hits: Int = 0
        public var misses: Int = 0
        public var returns: Int = 0
        public var evictions: Int = 0
        public var cleanups: Int = 0
        public var currentPoolSize: Int = 0
        public var uniqueConfigurations: Int = 0
        
        /// Hit rate (0.0 - 1.0)
        public var hitRate: Double {
            let total = hits + misses
            return total > 0 ? Double(hits) / Double(total) : 0.0
        }
        
        mutating func recordHit() {
            hits += 1
        }
        
        mutating func recordMiss() {
            misses += 1
        }
        
        mutating func recordReturn() {
            returns += 1
        }
        
        mutating func recordEviction() {
            evictions += 1
        }
        
        mutating func recordCleanup(count: Int) {
            cleanups += count
        }
        
        mutating func recordClear(count: Int) {
            cleanups += count
        }
        
        /// Reset all statistics
        public mutating func reset() {
            self = PoolStatistics()
        }
        
        /// Description for debugging
        public var description: String {
            """
            TexturePool Statistics:
            - Hit Rate: \(String(format: "%.1f%%", hitRate * 100))
            - Hits: \(hits), Misses: \(misses)
            - Returns: \(returns), Evictions: \(evictions)
            - Cleanups: \(cleanups)
            - Current Pool Size: \(currentPoolSize)
            - Unique Configurations: \(uniqueConfigurations)
            """
        }
    }
}

// MARK: - Convenience Extension

extension TexturePool {
    /// Create a texture descriptor for common 2D texture
    public static func makeDescriptor(
        width: Int,
        height: Int,
        pixelFormat: MTLPixelFormat = .rgba8Unorm,
        usage: MTLTextureUsage = [.shaderRead, .shaderWrite]
    ) -> MTLTextureDescriptor {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: pixelFormat,
            width: width,
            height: height,
            mipmapped: false
        )
        descriptor.usage = usage
        
        // iOS 26+: Use private storage mode for better performance
        if #available(iOS 26.0, *) {
            descriptor.storageMode = .private
        }
        
        return descriptor
    }
}
