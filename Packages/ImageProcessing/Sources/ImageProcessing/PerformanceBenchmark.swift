import Foundation
import Metal

/// Performance benchmarking infrastructure for measuring iOS 26+ optimizations
/// Phase 4.2: Measure actual gains from ArgumentEncoder, Synchronization, and Texture Pooling
@available(iOS 17.0, *)
public final class PerformanceBenchmark: @unchecked Sendable {
    
    // MARK: - Types
    
    /// Performance metrics for a single operation
    public struct OperationMetrics: Sendable {
        public let operationName: String
        public let duration: TimeInterval  // seconds
        public let timestamp: Date
        public let resolutionWidth: Int
        public let resolutionHeight: Int
        
        /// Frame time in milliseconds
        public var frameTimeMs: Double {
            duration * 1000.0
        }
        
        /// Frames per second
        public var fps: Double {
            duration > 0 ? 1.0 / duration : 0
        }
    }
    
    /// Aggregated performance statistics
    public struct PerformanceStatistics: Sendable {
        public let operationName: String
        public let sampleCount: Int
        public let averageDuration: TimeInterval
        public let minDuration: TimeInterval
        public let maxDuration: TimeInterval
        public let standardDeviation: TimeInterval
        
        /// Average frame time in milliseconds
        public var avgFrameTimeMs: Double {
            averageDuration * 1000.0
        }
        
        /// Average FPS
        public var avgFPS: Double {
            averageDuration > 0 ? 1.0 / averageDuration : 0
        }
        
        /// Performance variance (0.0 = stable, >0.1 = unstable)
        public var variance: Double {
            averageDuration > 0 ? standardDeviation / averageDuration : 0
        }
        
        public var description: String {
            """
            \(operationName):
            - Samples: \(sampleCount)
            - Avg Frame Time: \(String(format: "%.2f", avgFrameTimeMs)) ms
            - Min/Max: \(String(format: "%.2f", minDuration * 1000)) / \(String(format: "%.2f", maxDuration * 1000)) ms
            - Avg FPS: \(String(format: "%.1f", avgFPS))
            - Std Dev: \(String(format: "%.2f", standardDeviation * 1000)) ms
            - Variance: \(String(format: "%.1f%%", variance * 100))
            """
        }
    }
    
    /// Comparison between baseline and optimized performance
    public struct PerformanceComparison: Sendable {
        public let baselineStats: PerformanceStatistics
        public let optimizedStats: PerformanceStatistics
        public let improvementPercent: Double
        public let targetImprovement: Double
        
        public var meetsTarget: Bool {
            improvementPercent >= targetImprovement
        }
        
        public var description: String {
            """
            Performance Comparison:
            
            Baseline:
            \(baselineStats.description)
            
            Optimized:
            \(optimizedStats.description)
            
            Improvement: \(String(format: "%.1f%%", improvementPercent))
            Target: \(String(format: "%.1f%%", targetImprovement))
            Status: \(meetsTarget ? "✅ Target Met" : "⚠️ Below Target")
            """
        }
    }
    
    // MARK: - Properties
    
    private var metrics: [String: [OperationMetrics]] = [:]
    private let lock = NSLock()
    
    // MARK: - Timing Measurement
    
    /// Measure execution time of an operation
    public func measure<T>(
        operation: String,
        width: Int = 0,
        height: Int = 0,
        _ block: () throws -> T
    ) rethrows -> T {
        let startTime = CFAbsoluteTimeGetCurrent()
        let result = try block()
        let endTime = CFAbsoluteTimeGetCurrent()
        
        let metric = OperationMetrics(
            operationName: operation,
            duration: endTime - startTime,
            timestamp: Date(),
            resolutionWidth: width,
            resolutionHeight: height
        )
        
        lock.lock()
        if metrics[operation] == nil {
            metrics[operation] = []
        }
        metrics[operation]?.append(metric)
        lock.unlock()
        
        return result
    }
    
    /// Measure GPU command buffer execution time
    public func measureGPU(
        operation: String,
        width: Int = 0,
        height: Int = 0,
        commandBuffer: MTLCommandBuffer
    ) {
        let startTime = CFAbsoluteTimeGetCurrent()
        
        commandBuffer.addCompletedHandler { [weak self] _ in
            let endTime = CFAbsoluteTimeGetCurrent()
            
            let metric = OperationMetrics(
                operationName: operation,
                duration: endTime - startTime,
                timestamp: Date(),
                resolutionWidth: width,
                resolutionHeight: height
            )
            
            self?.lock.lock()
            if self?.metrics[operation] == nil {
                self?.metrics[operation] = []
            }
            self?.metrics[operation]?.append(metric)
            self?.lock.unlock()
        }
    }
    
    // MARK: - Statistics Calculation
    
    /// Calculate statistics for a specific operation
    public func getStatistics(for operation: String) -> PerformanceStatistics? {
        lock.lock()
        defer { lock.unlock() }
        
        guard let operationMetrics = metrics[operation], !operationMetrics.isEmpty else {
            return nil
        }
        
        let durations = operationMetrics.map { $0.duration }
        let count = durations.count
        
        let sum = durations.reduce(0, +)
        let avg = sum / Double(count)
        let min = durations.min() ?? 0
        let max = durations.max() ?? 0
        
        // Calculate standard deviation
        let variance = durations.map { pow($0 - avg, 2) }.reduce(0, +) / Double(count)
        let stdDev = sqrt(variance)
        
        return PerformanceStatistics(
            operationName: operation,
            sampleCount: count,
            averageDuration: avg,
            minDuration: min,
            maxDuration: max,
            standardDeviation: stdDev
        )
    }
    
    /// Get all collected metrics for an operation
    public func getMetrics(for operation: String) -> [OperationMetrics] {
        lock.lock()
        defer { lock.unlock() }
        return metrics[operation] ?? []
    }
    
    /// Compare baseline vs optimized performance
    public func compare(
        baseline: String,
        optimized: String,
        targetImprovement: Double = 45.0  // Default: 45-70% range minimum
    ) -> PerformanceComparison? {
        guard let baselineStats = getStatistics(for: baseline),
              let optimizedStats = getStatistics(for: optimized) else {
            return nil
        }
        
        let improvement = ((baselineStats.averageDuration - optimizedStats.averageDuration) / baselineStats.averageDuration) * 100.0
        
        return PerformanceComparison(
            baselineStats: baselineStats,
            optimizedStats: optimizedStats,
            improvementPercent: improvement,
            targetImprovement: targetImprovement
        )
    }
    
    // MARK: - Reporting
    
    /// Generate comprehensive performance report
    public func generateReport() -> String {
        lock.lock()
        defer { lock.unlock() }
        
        var report = """
        ═══════════════════════════════════════════════════════════
        PERFORMANCE BENCHMARK REPORT
        Generated: \(Date())
        ═══════════════════════════════════════════════════════════
        
        """
        
        for (operation, operationMetrics) in metrics.sorted(by: { $0.key < $1.key }) {
            guard !operationMetrics.isEmpty else { continue }
            
            let durations = operationMetrics.map { $0.duration }
            let count = durations.count
            let sum = durations.reduce(0, +)
            let avg = sum / Double(count)
            let min = durations.min() ?? 0
            let max = durations.max() ?? 0
            let variance = durations.map { pow($0 - avg, 2) }.reduce(0, +) / Double(count)
            let stdDev = sqrt(variance)
            
            report += """
            
            \(operation):
            ───────────────────────────────────────────────────────────
            • Samples: \(count)
            • Average: \(String(format: "%.2f", avg * 1000)) ms (\(String(format: "%.1f", 1.0/avg)) FPS)
            • Range: \(String(format: "%.2f", min * 1000)) - \(String(format: "%.2f", max * 1000)) ms
            • Std Dev: \(String(format: "%.2f", stdDev * 1000)) ms
            • Variance: \(String(format: "%.1f%%", (stdDev/avg) * 100))
            
            """
            
            // Show resolution breakdown if available
            let resolutions = Dictionary(grouping: operationMetrics) { "\($0.resolutionWidth)x\($0.resolutionHeight)" }
            if resolutions.count > 1 {
                report += "Resolution Breakdown:\n"
                for (resolution, resMetrics) in resolutions.sorted(by: { $0.key < $1.key }) {
                    if resolution != "0x0" {
                        let resAvg = resMetrics.map { $0.duration }.reduce(0, +) / Double(resMetrics.count)
                        report += "  • \(resolution): \(String(format: "%.2f", resAvg * 1000)) ms\n"
                    }
                }
                report += "\n"
            }
        }
        
        report += """
        ═══════════════════════════════════════════════════════════
        END REPORT
        ═══════════════════════════════════════════════════════════
        """
        
        return report
    }
    
    /// Export metrics to CSV format
    public func exportCSV() -> String {
        lock.lock()
        defer { lock.unlock() }
        
        var csv = "Operation,Timestamp,Duration(ms),Resolution,FPS\n"
        
        for (operation, operationMetrics) in metrics {
            for metric in operationMetrics {
                let resolution = metric.resolutionWidth > 0 ? "\(metric.resolutionWidth)x\(metric.resolutionHeight)" : "N/A"
                csv += "\(operation),\(metric.timestamp.timeIntervalSince1970),\(metric.frameTimeMs),\(resolution),\(String(format: "%.2f", metric.fps))\n"
            }
        }
        
        return csv
    }
    
    // MARK: - Management
    
    /// Clear all metrics for a specific operation
    public func clear(operation: String) {
        lock.lock()
        metrics.removeValue(forKey: operation)
        lock.unlock()
    }
    
    /// Clear all collected metrics
    public func clearAll() {
        lock.lock()
        metrics.removeAll()
        lock.unlock()
    }
    
    /// Get list of all tracked operations
    public func getAllOperations() -> [String] {
        lock.lock()
        defer { lock.unlock() }
        return Array(metrics.keys).sorted()
    }
}

// MARK: - Convenience Extensions

extension PerformanceBenchmark {
    
    /// Standard operation names for iOS 26+ optimizations
    public enum StandardOperation: String {
        case imageProcessingBaseline = "Image Processing (Baseline)"
        case imageProcessingOptimized = "Image Processing (iOS 26+ Optimized)"
        case videoProcessingBaseline = "Video Processing (Baseline)"
        case videoProcessingOptimized = "Video Processing (iOS 26+ Optimized)"
        case argumentEncoderV5 = "ArgumentEncoder V5"
        case synchronizationManager = "Synchronization Manager"
        case texturePooling = "Texture Pooling"
        
        public var operationName: String { rawValue }
    }
    
    /// Measure with standard operation name
    public func measure<T>(
        _ standardOp: StandardOperation,
        width: Int = 0,
        height: Int = 0,
        _ block: () throws -> T
    ) rethrows -> T {
        try measure(operation: standardOp.operationName, width: width, height: height, block)
    }
    
    /// Measure GPU with standard operation name
    public func measureGPU(
        _ standardOp: StandardOperation,
        width: Int = 0,
        height: Int = 0,
        commandBuffer: MTLCommandBuffer
    ) {
        measureGPU(operation: standardOp.operationName, width: width, height: height, commandBuffer: commandBuffer)
    }
}
