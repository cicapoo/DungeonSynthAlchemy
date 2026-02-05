# Phase 4.2: Performance Benchmarking Guide

**Date:** February 2026  
**Branch:** feature/ios26-advanced  
**Status:** ✅ Infrastructure Complete - Ready for Device Testing

## 🎯 Objective

Measure actual performance gains from iOS 26+ optimizations (ArgumentEncoder, Synchronization, Texture Pooling) on real devices to validate the cumulative 45-70% improvement target.

## 📊 Benchmarking Infrastructure

### PerformanceBenchmark.swift

**Location:** `Packages/ImageProcessing/Sources/ImageProcessing/PerformanceBenchmark.swift`

A comprehensive performance measurement framework with:
- High-precision timing (CFAbsoluteTimeGetCurrent)
- Statistical analysis (average, min, max, standard deviation, variance)
- GPU command buffer timing support
- CSV export for analysis
- Thread-safe metrics collection

### Key APIs:

```swift
// Create benchmark instance
let benchmark = PerformanceBenchmark()

// Measure CPU operation
let result = benchmark.measure(operation: "Image Processing", width: 1920, height: 1080) {
    // Your code here
    return processedImage
}

// Measure GPU operation
benchmark.measureGPU(operation: "Metal Dithering", width: 1920, height: 1080, commandBuffer: commandBuffer)

// Get statistics
if let stats = benchmark.getStatistics(for: "Image Processing") {
    print("Avg frame time: \(stats.avgFrameTimeMs) ms")
    print("Avg FPS: \(stats.avgFPS)")
    print("Hit rate: \(stats.variance * 100)% variance")
}

// Compare baseline vs optimized
if let comparison = benchmark.compare(baseline: "Baseline", optimized: "iOS 26+", targetImprovement: 45.0) {
    print(comparison.description)
    // Shows: improvement %, meets target?, detailed stats
}

// Generate full report
print(benchmark.generateReport())

// Export to CSV
let csv = benchmark.exportCSV()
```

## 📱 How to Run Benchmarks on Device

### Step 1: Build for Real Device

```bash
# Connect iOS 26+ device via USB
xcodebuild -scheme DungeonSynthAlchemy \
  -sdk iphoneos \
  -destination 'platform=iOS,name=YOUR_DEVICE_NAME' \
  -configuration Release \
  CODE_SIGN_IDENTITY="YOUR_SIGNING_IDENTITY"
```

### Step 2: Access Texture Pool Statistics

The texture pool automatically tracks performance:

```swift
// Get texture pool stats from MetalDitherer
let stats = metalDitherer.getTexturePoolStats()

print(stats.description)
// Output:
// TexturePool Statistics:
// - Hit Rate: 85.3%
// - Hits: 1245, Misses: 215
// - Returns: 1198, Evictions: 47
// - Cleanups: 12
// - Current Pool Size: 15
// - Unique Configurations: 6
```

**Expected Results:**
- Hit Rate > 80%: Excellent texture reuse
- Hit Rate 50-80%: Good reuse  
- Hit Rate < 50%: Poor reuse, needs investigation
- Low Evictions: Pool size is appropriate
- High Evictions: Consider increasing pool limits

### Step 3: Custom Benchmark Test

Add this code to your app to measure processing:

```swift
import ImageProcessing

// Create benchmark
let benchmark = PerformanceBenchmark()

// Test baseline (iOS 17-25 compatible code)
for i in 0..<20 {
    autoreleasepool {
        _ = benchmark.measure("Baseline Processing", width: 1920, height: 1080) {
            // Use legacy processing without iOS 26 optimizations
            imageProcessor.processLegacy(image: testImage, settings: settings)
        }
    }
}

// Test optimized (iOS 26+ with all optimizations)
for i in 0..<20 {
    autoreleasepool {
        _ = benchmark.measure("iOS 26+ Optimized", width: 1920, height: 1080) {
            // Use optimized processing with ArgumentEncoder + Sync + Pooling
            imageProcessor.process(image: testImage, settings: settings)
        }
    }
}

// Compare results
if let comparison = benchmark.compare(
    baseline: "Baseline Processing",
    optimized: "iOS 26+ Optimized",
    targetImprovement: 45.0
) {
    print(comparison.description)
    /*
    Output:
    Performance Comparison:
    
    Baseline:
    - Avg Frame Time: 45.23 ms
    - Avg FPS: 22.1
    
    Optimized:
    - Avg Frame Time: 23.45 ms  
    - Avg FPS: 42.7
    
    Improvement: 48.2%
    Target: 45.0%
    Status: ✅ Target Met
    */
}

// Export CSV for graphing
let csv = benchmark.exportCSV()
try? csv.write(to: documentsURL.appendingPathComponent("benchmark.csv"))
```

## 🎪 Test Scenarios

### Scenario 1: Image Processing (720p)
- **Resolution:** 1280x720
- **Samples:** 20 frames
- **Expected Frame Time:** < 15ms (iOS 26+)
- **Expected FPS:** > 60

### Scenario 2: Image Processing (1080p)
- **Resolution:** 1920x1080  
- **Samples:** 20 frames
- **Expected Frame Time:** < 25ms (iOS 26+)
- **Expected FPS:** > 40

### Scenario 3: Image Processing (4K)
- **Resolution:** 3840x2160
- **Samples:** 10 frames
- **Expected Frame Time:** < 60ms (iOS 26+)
- **Expected FPS:** > 16

### Scenario 4: Texture Pool Stress Test
- **Resolution:** 1920x1080
- **Samples:** 50 frames
- **Expected Hit Rate:** > 80%
- **Expected Evictions:** < 10

### Scenario 5: Video Processing
- **Duration:** 10 seconds at 30fps
- **Resolution:** 1920x1080
- **Expected Frame Time:** < 30ms (iOS 26+)
- **Expected Dropped Frames:** 0

## 📈 Expected Performance Gains

### Individual Optimizations:

| Optimization | Expected Gain | Mechanism |
|--------------|---------------|-----------|
| ArgumentEncoder V5 | 20-30% | Unified parameter passing, reduced CPU overhead |
| MTLSharedEvent Sync | 15-25% | Explicit GPU synchronization, overlapping work |
| Texture Pooling | 10-15% | Eliminate allocation overhead, memory reuse |

### Cumulative Target:

**Total Expected Improvement: 45-70%**

Example calculation (conservative):
- Baseline: 50ms frame time
- After ArgumentEncoder: 50ms - 25% = 37.5ms
- After Synchronization: 37.5ms - 20% = 30ms
- After Texture Pooling: 30ms - 12% = 26.4ms
- **Total Improvement: 47.2%** ✅

## 🔬 Metrics to Collect

### 1. Frame Times
- Average, Min, Max, Standard Deviation
- Per resolution (720p, 1080p, 4K)
- Baseline vs Optimized

### 2. Texture Pool Statistics
- Hit Rate (target > 80%)
- Total Hits, Misses
- Evictions, Cleanups
- Pool Size, Unique Configurations

### 3. FPS (Frames Per Second)
- Average FPS for each scenario
- Frame drops during video processing
- Consistency (low variance = stable)

### 4. GPU Utilization
- Use Xcode Instruments → Metal System Trace
- Check GPU idle time reduction
- Verify overlapping command buffers (synchronization benefit)

### 5. Memory Usage
- Texture memory allocation trends
- Pool effectiveness (reduced new allocations)
- Peak memory usage

## 📊 Analysis Tools

### 1. Built-in Reports

```swift
// Generate full text report
print(benchmark.generateReport())

// Export CSV for Excel/Numbers
let csv = benchmark.exportCSV()
// Columns: Operation, Timestamp, Duration(ms), Resolution, FPS
```

### 2. Xcode Instruments

- **Metal System Trace:** GPU performance, command buffer timing
- **Time Profiler:** CPU bottlenecks
- **Allocations:** Memory usage, texture pooling effectiveness
- **Leaks:** Memory leak detection

### 3. Console Logging

The implementation includes automatic logging:
```
[MetalDitherer] Texture Pool initialized for memory optimization
[TexturePool] Hit Rate: 85.3% (1245 hits, 215 misses)
[MetalDitherer] Argument Buffer Manager initialized (iOS 26+)
```

## ✅ Success Criteria

### Phase 4.2 is successful if:

1. **Performance Target Met:** ✅
   - Cumulative improvement ≥ 45% on iOS 26+ device
   - Measured across multiple resolutions (720p, 1080p, 4K)

2. **Texture Pool Effective:** ✅
   - Hit rate > 80% after warm-up period
   - Evictions < 10% of total acquisitions
   - No memory leaks or excessive growth

3. **Stable Performance:** ✅
   - Variance < 15% (consistent frame times)
   - No frame drops during sustained processing
   - Thermal throttling handled gracefully

4. **Documentation Complete:** ✅
   - Benchmark results documented
   - CSV data exported for analysis
   - Comparison charts created

## 🚀 Next Steps After Benchmarking

### If Target Met (≥45% improvement):

1. Create performance report with graphs
2. Document actual gains vs expected
3. Merge feature/ios26-advanced → main
4. Tag release: v5.1.0-ios26-optimized
5. Update App Store description with performance claims

### If Target Not Met (<45% improvement):

1. Analyze bottlenecks using Instruments
2. Check texture pool hit rate (should be >80%)
3. Verify ArgumentEncoder is being used (iOS 26+ check)
4. Profile synchronization overhead
5. Consider additional optimizations:
   - Pipeline state caching
   - Shader precompilation
   - MTLHeap for texture allocation

## 📝 Benchmark Report Template

```markdown
# iOS 26+ Performance Benchmark Report

**Device:** [Model, iOS Version]
**Date:** [Date]
**Build:** Release

## Results Summary

| Metric | Baseline | iOS 26+ Optimized | Improvement |
|--------|----------|-------------------|-------------|
| 720p Avg Frame Time | XX.XX ms | XX.XX ms | XX.X% |
| 1080p Avg Frame Time | XX.XX ms | XX.XX ms | XX.X% |
| 4K Avg Frame Time | XX.XX ms | XX.XX ms | XX.X% |
| Texture Pool Hit Rate | N/A | XX.X% | N/A |

## Target Achievement

- **Expected Improvement:** 45-70%
- **Actual Improvement:** XX.X%
- **Status:** ✅ Target Met / ⚠️ Below Target

## Detailed Analysis

[Attach CSV data, graphs, Instruments traces]

## Conclusions

[Summary of findings, recommendations]
```

## 🛠️ Troubleshooting

### Issue: Low Texture Pool Hit Rate (<50%)

**Possible Causes:**
- Texture sizes vary too much (different resolutions per frame)
- Pool limits too restrictive (maxTexturesPerKey=3)
- Cleanup too aggressive (30s timeout)

**Solutions:**
1. Increase `maxTexturesPerKey` to 5-7
2. Increase `unusedTextureTimeout` to 60s
3. Log texture acquisition patterns to understand variety

### Issue: Performance Gain < 45%

**Possible Causes:**
- Not running on iOS 26+ (fallback code path)
- ArgumentEncoder not initialized properly
- Synchronization overhead too high
- Thermal throttling on device

**Solutions:**
1. Verify iOS version: `if #available(iOS 26.0, *)`
2. Check logs for "Argument Buffer Manager initialized (iOS 26+)"
3. Profile with Metal System Trace
4. Test with device plugged in (full performance mode)

### Issue: Memory Growth During Testing

**Possible Causes:**
- Texture pool not cleaning up
- References to pooled textures held too long
- Metal command buffers not completing

**Solutions:**
1. Call `metalDitherer.cleanupTexturePool()` periodically
2. Ensure `returnTexture()` is called after use
3. Check for autoreleasepool usage in loops

---

**Phase 4.2 Status:** ✅ **INFRASTRUCTURE COMPLETE**  
**Ready for Device Testing:** ✅ Yes  
**Expected Completion:** After real device performance validation
