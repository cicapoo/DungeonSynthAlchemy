// --- Memory Budgeting ---
    /// Configurable memory budget in megabytes (default: 512MB)
       @MainActor public var memoryBudgetMB: Int = 512 {
           didSet { memoryBudgetBytes = memoryBudgetMB * 1024 * 1024 }
       }
       @MainActor private var memoryBudgetBytes: Int = 512 * 1024 * 1024
       @MainActor private var currentMemoryUsage: Int = 0 // bytes
       @MainActor public var sourceTextureBudgetMB: Int = 256
       @MainActor public var lutBudgetMB: Int = 32

    /// Call this to update memory usage when allocating/freeing resources
    @MainActor private func addMemoryUsage(_ bytes: Int) { currentMemoryUsage += bytes }
    @MainActor private func subtractMemoryUsage(_ bytes: Int) { currentMemoryUsage = max(0, currentMemoryUsage - bytes) }
    @MainActor public func getCurrentMemoryUsageMB() -> Int { currentMemoryUsage / (1024 * 1024) }
    @MainActor public func isMemoryBudgetExceeded(for additionalBytes: Int = 0) -> Bool {
        return (currentMemoryUsage + additionalBytes) > memoryBudgetBytes
    }

import AVFoundation
import Foundation
import Metal
import MetalKit
import QuartzCore
import UIKit

private enum CounterSetKind {
    case timestamp
    case statistic
}

@MainActor
public final class MetalRenderer: NSObject, MTKViewDelegate {
    private var lastFrameTime: Double = 0.0
    private var lastPerformanceUpdate: Double = 0.0
        private var observers: [NSObjectProtocol & AnyObject] = [] // @Sendable workaround
    private var profilerEnabled: Bool = false
    /// Callback for performance updates (frame time, fps)
    public var performanceCallback: ((_ frameTime: Double, _ fps: Int) -> Void)? = nil
    private var currentPreferredFPS: Int = 60
    private var frameSamples: [Double] = []
    private var lastFPSUpdate: Double = 0
    private var counterSampleBuffer: MTLCounterSampleBuffer?
    private var counterSetKind: CounterSetKind? = nil
    private var counterSampleInFlight: Bool = false
    private var indirectCommandBuffer: MTLIndirectCommandBuffer?
    private var frameCount: Int = 0
    private var lastProfilerLogTime: Double = 0
    private var safeImage: CGImage?
    // Metal device and command queue
    // (device and commandQueue are declared as private let below, do not redeclare)
    // For context recovery
    @MainActor public func recoverContext(for view: MTKView? = nil) -> Bool {
        let newCommandQueue: MTLCommandQueue?
        if #available(iOS 18.0, *) {
            let queueDescriptor = MTLCommandQueueDescriptor()
            queueDescriptor.maxCommandBufferCount = 3
            newCommandQueue = device.makeCommandQueue(descriptor: queueDescriptor)
        } else {
            newCommandQueue = device.makeCommandQueue()
        }
        guard let newCommandQueue else {
            NSLog("[MetalRenderer] Failed to recover Metal command queue.")
            return false
        }
        self.commandQueue = newCommandQueue
        let resourcesOk = self.rebuildResourcesWithValidation()
        if let view = view {
            view.device = device
            view.delegate = self
            self.configureFrameRate(for: view)
        }
        if resourcesOk {
            NSLog("[MetalRenderer] Metal context successfully recovered.")
        } else {
            NSLog("[MetalRenderer] Metal context recovery failed: resource rebuild error.")
        }
        return resourcesOk
    }
                // ...existing code...

                // Подписка на thermal/background события для восстановления контекста
                @MainActor private func setupObservers() {
                    let nc = NotificationCenter.default
                    observers.append(nc.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
                        self?.handleAppDidBecomeActive()
                    })
                    observers.append(nc.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
                        self?.handleThermalStateChange()
                    })
                }

    deinit {}

                @MainActor private func handleAppDidBecomeActive() {
                    // Attempt full context recovery on foreground
                    if let view = self.findMTKView() {
                        _ = self.recoverContext(for: view)
                    } else {
                        needsReload = true
                    }
                }

                @MainActor private func handleThermalStateChange() {
                    let newState = ProcessInfo.processInfo.thermalState
                    if newState != thermalState {
                        thermalState = newState
                        // Attempt context recovery if thermal state changed
                        if let view = self.findMTKView() {
                            _ = self.recoverContext(for: view)
                        } else {
                            needsReload = true
                        }
                    }
                }

                /// Attempts to find the attached MTKView (if any)
                @MainActor private func findMTKView() -> MTKView? {
                    // Try to find a view from the delegate chain (if available)
                    // This is a best-effort; in most cases, the view is passed in externally
                    return nil
                }
            /// Включить или выключить профайлер (MTLCounterSet + debug capture)
            @MainActor public func setProfilerEnabled(_ enabled: Bool) {
                updateProfilerState(enabled: enabled)
            }

            /// Включить debug capture вручную (например, по кнопке в UI)
            @MainActor public func startDebugCapture() {
#if DEBUG
                let captureManager = MTLCaptureManager.shared()
                if let device = self.device as? MTLDevice {
                    let descriptor = MTLCaptureDescriptor()
                    descriptor.captureObject = device
                    do {
                        try captureManager.startCapture(with: descriptor)
                    } catch {
                        NSLog("Failed to start Metal debug capture: %@", error.localizedDescription)
                    }
                }
#endif
            }

            /// Остановить debug capture вручную
            @MainActor public func stopDebugCapture() {
#if DEBUG
                let captureManager = MTLCaptureManager.shared()
                if captureManager.isCapturing {
                    captureManager.stopCapture()
                }
#endif
            }

            /// Проверить, включён ли профайлер
            @MainActor public var isProfilerEnabled: Bool { profilerEnabled }

            /// Проверить, идёт ли debug capture
            @MainActor public var isDebugCaptureActive: Bool {
#if DEBUG
                return MTLCaptureManager.shared().isCapturing
#else
                return false
#endif
            }

            // Для интеграции с UI: можно вызывать setProfilerEnabled(true/false) и start/stopDebugCapture по кнопкам или настройкам.
        /// Экспортирует sharedPaletteHandleData в файл (пример межпроцессного шаринга)
        @MainActor public func exportSharedPaletteHandleDataToFile(url: URL) -> Bool {
            guard let data = sharedPaletteHandleData else { return false }
            do {
                try MetalSharedTexture.saveHandleDataToFile(data, url: url)
                return true
            } catch {
                NSLog("Failed to save shared handle data: %@", error.localizedDescription)
                return false
            }
        }

        /// Импортирует sharedPaletteHandleData из файла и восстанавливает текстуру
        @MainActor public func importSharedPaletteHandleDataFromFile(url: URL) -> Bool {
            do {
                let data = try MetalSharedTexture.loadHandleDataFromFile(url: url)
                if let texture = MetalSharedTexture.makeTexture(device: device, handleData: data) {
                    paletteLUT = texture
                    sharedPaletteHandleData = data
                    return true
                }
            } catch {
                NSLog("Failed to load shared handle data: %@", error.localizedDescription)
            }
            return false
        }
    private let device: MTLDevice
    private var commandQueue: MTLCommandQueue
    private var pipelineState: MTLRenderPipelineState?
    private var pipelineStateArgs: MTLRenderPipelineState?
    private var lutPipelineState: MTLComputePipelineState?
    private var samplerState: MTLSamplerState?
    private let vertexBuffer: MTLBuffer
    private let settingsBuffer: MTLBuffer
    private let textureLoader: MTKTextureLoader
    private let textureCache: CVMetalTextureCache
    private let textureHeap: MetalTextureHeap

    private var settings = ShaderSettingsBuffer()
    private var currentPalette: Palette
    private var paletteLUT: MTLTexture?
    private var sharedPaletteHandleData: Data?
    private var bayerTexture: MTLTexture?
    private var sourceTexture: MTLTexture?
    private var lastVideoTexture: MTLTexture?

    private var player: AVPlayer?
    private var videoOutput: AVPlayerItemVideoOutput?
    private var videoLoadTask: Task<Void, Never>?
    private var resolutionScale: Float = 1.0
    private var timeStart = CACurrentMediaTime()
    private var currentSettings: ProcessingSettings
    private let capabilities: MetalSupport
    private let lutSize: Int
    private var needsReload = false
    private var thermalState: ProcessInfo.ThermalState = .nominal
    private var useArgumentBuffer = false
    private var argumentEncoder: MTLArgumentEncoder?
    private var argumentBuffer: MTLBuffer?
    public init?(mtkView: MTKView) {
        guard let device = MTLCreateSystemDefaultDevice() else {
            NSLog("[MetalRenderer] Metal device unavailable.")
            return nil
        }
        UIDevice.current.isBatteryMonitoringEnabled = true
        let capabilities = MetalSupport.detect(device: device)
        // Simulator-specific fallback logic
        #if targetEnvironment(simulator)
        let simCaps = SimulatorCompatibility.getCapabilities()
        NSLog("[MetalRenderer] Running in simulator: applying fallback Metal feature set.")
        // Disable advanced Metal features on simulator
        var useArgumentBuffers = false
        var useIndirectCommandBuffers = false
        var useRaytracing = false
        var supportsAdvancedFeatures = false
        #else
        let simCaps: SimulatorCompatibility.SimulatorCapabilities? = nil
        var useArgumentBuffers = capabilities.supportsArgumentBuffers
        var useIndirectCommandBuffers = capabilities.supportsIndirectCommandBuffers
        var useRaytracing = true
        var supportsAdvancedFeatures = capabilities.supportsModernFeatures
        #endif
        // Comprehensive Metal feature set validation
        let validationReport = MetalFeatureValidator.validateDeviceCapabilities(device)
        let errors = validationReport.errors
        let warnings = validationReport.warnings
        if !errors.isEmpty {
            NSLog("[MetalRenderer] Metal device validation errors: %@", errors.joined(separator: ", "))
            return nil
        }
        if !warnings.isEmpty {
            NSLog("[MetalRenderer] Metal device validation warnings: %@", warnings.joined(separator: ", "))
        }
        // Explicit feature checks for iOS 26/Metal 4
        #if targetEnvironment(simulator)
        if !capabilities.isSimulator {
            NSLog("[MetalRenderer] Simulator-specific Metal fallback not detected.")
        }
        #endif
        if !device.supportsFeatureSet(.iOS_GPUFamily4_v1) && !capabilities.supportsModernFeatures {
            NSLog("[MetalRenderer] Device does not support required Metal 4 features. Fallback mode enabled.")
        }
        let commandQueue: MTLCommandQueue
        if #available(iOS 18.0, *) {
            let queueDescriptor = MTLCommandQueueDescriptor()
            queueDescriptor.maxCommandBufferCount = 3
            guard let queue = device.makeCommandQueue(descriptor: queueDescriptor) else {
                NSLog("[MetalRenderer] Failed to create Metal command queue.")
                return nil
            }
            commandQueue = queue
        } else {
            guard let queue = device.makeCommandQueue() else {
                NSLog("[MetalRenderer] Failed to create Metal command queue.")
                return nil
            }
            commandQueue = queue
        }
        self.device = device
        self.commandQueue = commandQueue
        self.capabilities = capabilities
        self.lutSize = max(2, min(32, capabilities.maxTexture3D))
        self.textureLoader = MTKTextureLoader(device: device)
        self.textureHeap = MetalTextureHeap(device: device)
        var cache: CVMetalTextureCache?
        CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, device, nil, &cache)
        guard let textureCache = cache else {
            NSLog("[MetalRenderer] Failed to create Metal texture cache.")
            return nil
        }
        self.textureCache = textureCache
        let initialSettings = ProcessingSettings.default(palettes: defaultPalettes)
        self.currentSettings = initialSettings
        self.currentPalette = initialSettings.palette
        mtkView.device = device
        mtkView.colorPixelFormat = .rgba16Float
        mtkView.framebufferOnly = false
        mtkView.isPaused = false
        mtkView.enableSetNeedsDisplay = false

        let vertexData: [Float] = [
            -1, -1, 0, 0,
             1, -1, 1, 0,
            -1,  1, 0, 1,
            -1,  1, 0, 1,
             1, -1, 1, 0,
             1,  1, 1, 1
        ]
        guard let vertexBuffer = device.makeBuffer(
            bytes: vertexData,
            length: vertexData.count * MemoryLayout<Float>.size,
            options: [.storageModeShared]
        ) else {
            return nil
        }
        self.vertexBuffer = vertexBuffer

        guard let settingsBuffer = device.makeBuffer(
            length: MemoryLayout<Float>.size * 256,
            options: [.storageModeShared]
        ) else {
            return nil
        }
        self.settingsBuffer = settingsBuffer

        super.init()
        setupObservers()
        // Повторная валидация при создании ресурсов
        if !self.rebuildResourcesWithValidation() {
            return nil
        }
    }

    /// Повторная валидация Metal перед созданием ресурсов и fallback-логика
    private func rebuildResourcesWithValidation() -> Bool {
        let errors = capabilities.getErrors()
        if !errors.isEmpty {
            NSLog("[MetalRenderer] Metal validation errors before resource rebuild: %@", errors.joined(separator: ", "))
            return false
        }
        let warnings = capabilities.getWarnings()
        if !warnings.isEmpty {
            NSLog("[MetalRenderer] Metal validation warnings before resource rebuild: %@", warnings.joined(separator: ", "))
        }
        return rebuildResources()
    }

    public func updateSettings(_ settings: ProcessingSettings) {
        currentSettings = settings
    }

    public func updateThermalState(_ state: ProcessInfo.ThermalState) {
        thermalState = state
        applyPowerPolicy()
    }

    public func configureFrameRate(for view: MTKView) {
        let maxFPS = maxFPSLimit()
        let candidates = preferredFPSCandidates(maxFPS: maxFPS)
        let target = candidates.first ?? maxFPS
        currentPreferredFPS = target
        view.preferredFramesPerSecond = target
    }

    public func exportSharedPaletteHandleData() -> Data? {
        sharedPaletteHandleData
    }

    public func setImage(_ image: UIImage?) {
        guard let image else {
            NSLog("[MetalRenderer] setImage: clearing source texture")
            sourceTexture = nil
            lastVideoTexture = nil
            return
        }
        guard let cgImage = image.cgImage else {
            NSLog("[MetalRenderer] setImage: UIImage has no cgImage")
            sourceTexture = nil
            return
        }
        NSLog("[MetalRenderer] setImage: processing image %dx%d", cgImage.width, cgImage.height)

        let safeImage = downscaleImageIfNeeded(cgImage, maxDimension: capabilities.maxProcessingDimension) ?? cgImage
        let texBytes = safeImage.width * safeImage.height * 4 // RGBA8 estimate
        if isMemoryBudgetExceeded(for: texBytes) {
            NSLog("[MetalRenderer] Memory budget exceeded: cannot allocate source texture (%d MB used, budget %d MB)", getCurrentMemoryUsageMB(), memoryBudgetMB)
            sourceTexture = nil
            return
        }

        // Use ProgressiveTextureLoader for optimized texture creation
        // Note: Don't use heap for source textures - they need shared storage for CPU upload
        // and heap textures use private storage which requires blit copy
        if let texture = ProgressiveTextureLoader.makeTexture(
            from: safeImage,
            device: device,
            commandQueue: commandQueue,
            usage: [.shaderRead]
        ) {
            NSLog("[MetalRenderer] setImage: texture created %dx%d", texture.width, texture.height)
            sourceTexture = texture
            addMemoryUsage(texBytes)
        } else {
            // Fallback to MTKTextureLoader
            NSLog("[MetalRenderer] setImage: fallback to MTKTextureLoader")
            let options: [MTKTextureLoader.Option: Any] = [
                .SRGB: false,
                .textureUsage: MTLTextureUsage.shaderRead.rawValue
            ]
            do {
                let loadedTexture = try textureLoader.newTexture(cgImage: safeImage, options: options)
                NSLog("[MetalRenderer] setImage: MTKTextureLoader created %dx%d", loadedTexture.width, loadedTexture.height)
                sourceTexture = loadedTexture
                addMemoryUsage(texBytes)
            } catch {
                sourceTexture = nil
                NSLog("[MetalRenderer] Metal texture load failed: %@", error.localizedDescription)
            }
        }
        player = nil
        videoOutput = nil
        lastVideoTexture = nil
    }

    public func setVideoURL(_ url: URL?) {
        // Cancel any existing video load task
        videoLoadTask?.cancel()
        videoLoadTask = nil

        guard let url else {
            player?.pause()
            player = nil
            videoOutput = nil
            lastVideoTexture = nil
            return
        }

        // Verify file exists and is accessible before loading
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: url.path) else {
            NSLog("[MetalRenderer] setVideoURL: file does not exist at path: %@", url.path)
            player = nil
            videoOutput = nil
            lastVideoTexture = nil
            return
        }

        guard fileManager.isReadableFile(atPath: url.path) else {
            NSLog("[MetalRenderer] setVideoURL: file is not readable at path: %@", url.path)
            player = nil
            videoOutput = nil
            lastVideoTexture = nil
            return
        }

        NSLog("[MetalRenderer] setVideoURL: loading video from %@", url.path)

        // Load video asynchronously to avoid blocking and threading issues
        videoLoadTask = Task { @MainActor [weak self] in
            guard let self else { return }

            let asset = AVURLAsset(url: url, options: [
                AVURLAssetPreferPreciseDurationAndTimingKey: false
            ])

            // Check if asset is playable
            do {
                let isPlayable = try await asset.load(.isPlayable)
                guard !Task.isCancelled else { return }

                if !isPlayable {
                    NSLog("[MetalRenderer] setVideoURL: asset is not playable")
                    self.player = nil
                    self.videoOutput = nil
                    return
                }
            } catch {
                NSLog("[MetalRenderer] setVideoURL: failed to check playability - %@", error.localizedDescription)
                self.player = nil
                self.videoOutput = nil
                return
            }

            guard !Task.isCancelled else { return }

            // Create player item and video output
            let item = AVPlayerItem(asset: asset)
            let outputSettings: [String: Any] = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferMetalCompatibilityKey as String: true,
                kCVPixelBufferIOSurfacePropertiesKey as String: [:]
            ]
            let output = AVPlayerItemVideoOutput(pixelBufferAttributes: outputSettings)
            item.add(output)

            let newPlayer = AVPlayer(playerItem: item)
            self.player = newPlayer
            self.videoOutput = output
            self.lastVideoTexture = nil
            self.sourceTexture = nil

            NSLog("[MetalRenderer] setVideoURL: player configured and starting playback")
            newPlayer.play()
        }
    }

    public func pauseRendering(in view: MTKView) {
        view.isPaused = true
        view.enableSetNeedsDisplay = false
        player?.pause()
        releaseTransientResources()
        needsReload = true
    }

    public func resumeRendering(in view: MTKView) {
        if needsReload {
            _ = rebuildResourcesWithValidation()
            needsReload = false
        }
        view.isPaused = false
        view.enableSetNeedsDisplay = false
        player?.play()
    }

    public func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    public func draw(in view: MTKView) {
        guard let drawable = view.currentDrawable,
              let descriptor = view.currentRenderPassDescriptor else {
            return
        }

        // Fallback chain for pipeline/resource validation
        var pipelineReady = pipelineState != nil && samplerState != nil && bayerTexture != nil && paletteLUT != nil
        if !pipelineReady {
            if !rebuildResources() {
                // Try full context recovery as fallback
                if !recoverContext(for: view) {
                    NSLog("[MetalRenderer] FATAL: Unable to recover Metal pipeline/resources.")
                    return
                }
            }
            pipelineReady = pipelineState != nil && samplerState != nil && bayerTexture != nil && paletteLUT != nil
            if !pipelineReady {
                NSLog("[MetalRenderer] FATAL: Metal pipeline/resources still unavailable after recovery.")
                return
            }
        }
        guard let pipelineState,
              let samplerState,
              let bayerTexture,
              let paletteTexture = paletteLUT else {
            NSLog("[MetalRenderer] FATAL: Metal pipeline/resources nil after fallback.")
            return
        }

        let time = Float(CACurrentMediaTime() - timeStart)
        var settingsSnapshot = currentSettings
        settingsSnapshot.shaderEffects.enforceMinimums()
        let profilerEnabled = settingsSnapshot.shaderEffects.showProfiler
        if profilerEnabled != self.profilerEnabled {
            updateProfilerState(enabled: profilerEnabled)
        }

        let palette = settingsSnapshot.palette
        if palette != currentPalette, let lutPipelineState {
            if let result = Self.makePaletteLUT(
                device: device,
                commandQueue: commandQueue,
                pipeline: lutPipelineState,
                palette: palette,
                size: lutSize
            ) {
                paletteLUT = result.texture
                sharedPaletteHandleData = result.sharedHandleData
            } else {
                NSLog("[MetalRenderer] WARNING: Failed to rebuild palette LUT, using previous or fallback.")
            }
            currentPalette = palette
        }

        guard let source = currentSourceTexture() else {
            NSLog("[MetalRenderer] WARNING: Source texture unavailable, skipping draw.")
            return
        }

        // Dynamic resolution scaling based on view size and power policy
        let targetSize = PreviewSizing.drawableSize(
            viewSize: view.bounds.size,
            screenScale: view.contentScaleFactor,
            resolutionScale: resolutionScale,
            maxDimension: capabilities.maxProcessingDimension
        )
        guard targetSize.width > 0, targetSize.height > 0 else {
            return
        }
        if view.drawableSize != targetSize {
            view.drawableSize = targetSize
        }
        let ndcScale = PreviewSizing.aspectFitScale(
            sourceSize: CGSize(width: source.width, height: source.height),
            targetSize: targetSize
        )

        settings.update(
            settings: settingsSnapshot,
            resolution: targetSize,
            time: time,
            supportsAdvancedFeatures: capabilities.supportsModernFeatures,
            effectDepthLimit: effectDepthLimit(for: targetSize)
        )
        settings.values.withUnsafeBytes { rawBuffer in
            if let baseAddress = rawBuffer.baseAddress {
                memcpy(settingsBuffer.contents(), baseAddress, rawBuffer.count)
            }
        }

        let frameStart = CACurrentMediaTime()
        do {
            guard let commandBuffer = commandQueue.makeCommandBuffer(),
                  let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor) else {
                NSLog("[MetalRenderer] ERROR: Failed to create command buffer or encoder.")
                return
            }
            let shouldSampleCounters = profilerEnabled && !counterSampleInFlight
            let sampleBuffer = shouldSampleCounters ? counterSampleBuffer : nil
            if let sampleBuffer {
                encoder.sampleCounters(sampleBuffer: sampleBuffer, sampleIndex: 0, barrier: true)
            }

            let activePipeline = (useArgumentBuffer ? pipelineStateArgs : nil) ?? pipelineState
            encoder.setRenderPipelineState(activePipeline)
            // --- Tiling logic start ---
            let tileSize = 512 // You can adjust this value based on device capability
            let imageWidth = source.width
            let imageHeight = source.height
            let numTilesX = Int(ceil(Double(imageWidth) / Double(tileSize)))
            let numTilesY = Int(ceil(Double(imageHeight) / Double(tileSize)))

            for tileY in 0..<numTilesY {
                for tileX in 0..<numTilesX {
                    let x0 = tileX * tileSize
                    let y0 = tileY * tileSize
                    let x1 = min(x0 + tileSize, imageWidth)
                    let y1 = min(y0 + tileSize, imageHeight)

                    // Normalized device coordinates for the tile (Metal: -1..1)
                    let ndcX0 = (Float(x0) / Float(imageWidth) * 2.0 - 1.0) * ndcScale.x
                    let ndcY0 = (Float(y0) / Float(imageHeight) * 2.0 - 1.0) * ndcScale.y
                    let ndcX1 = (Float(x1) / Float(imageWidth) * 2.0 - 1.0) * ndcScale.x
                    let ndcY1 = (Float(y1) / Float(imageHeight) * 2.0 - 1.0) * ndcScale.y

                    // Texture coordinates for the tile (0..1)
                    let u0 = Float(x0) / Float(imageWidth)
                    let v0 = Float(y0) / Float(imageHeight)
                    let u1 = Float(x1) / Float(imageWidth)
                    let v1 = Float(y1) / Float(imageHeight)

                    let tileVertexData: [Float] = [
                        ndcX0, ndcY0, u0, v0,
                        ndcX1, ndcY0, u1, v0,
                        ndcX0, ndcY1, u0, v1,
                        ndcX0, ndcY1, u0, v1,
                        ndcX1, ndcY0, u1, v0,
                        ndcX1, ndcY1, u1, v1
                    ]
                    let tileVertexBuffer = device.makeBuffer(bytes: tileVertexData, length: tileVertexData.count * MemoryLayout<Float>.size, options: .storageModeShared)
                    encoder.setVertexBuffer(tileVertexBuffer, offset: 0, index: 0)

                    if useArgumentBuffer, let argumentEncoder, let argumentBuffer {
                        argumentEncoder.setArgumentBuffer(argumentBuffer, offset: 0)
                        argumentEncoder.setTexture(source, index: 0)
                        argumentEncoder.setTexture(bayerTexture, index: 1)
                        argumentEncoder.setTexture(paletteTexture, index: 2)
                        argumentEncoder.setBuffer(settingsBuffer, offset: 0, index: 3)
                        argumentEncoder.setSamplerState(samplerState, index: 4)
                        encoder.setFragmentBuffer(argumentBuffer, offset: 0, index: 0)
                    } else {
                        encoder.setFragmentTexture(source, index: 0)
                        encoder.setFragmentTexture(bayerTexture, index: 1)
                        encoder.setFragmentTexture(paletteTexture, index: 2)
                        encoder.setFragmentBuffer(settingsBuffer, offset: 0, index: 0)
                        encoder.setFragmentSamplerState(samplerState, index: 0)
                    }

                    if let indirectCommandBuffer {
                        encoder.executeCommandsInBuffer(indirectCommandBuffer, range: 0..<1)
                    } else {
                        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
                    }
                }
            }
            // --- Tiling logic end ---
            if let sampleBuffer {
                encoder.sampleCounters(sampleBuffer: sampleBuffer, sampleIndex: 1, barrier: true)
                counterSampleInFlight = true
            }
            encoder.endEncoding()

            commandBuffer.addCompletedHandler { [weak self, weak view] buffer in
                let gpuDuration = max(0, buffer.gpuEndTime - buffer.gpuStartTime)
                let cpuDuration = max(0, CACurrentMediaTime() - frameStart)
                let sample = gpuDuration > 0 ? gpuDuration : cpuDuration
                let hasError = buffer.status == .error
                let errorDesc = buffer.error?.localizedDescription

                // All MainActor property access must be on main thread
                Task { @MainActor in
                    guard let self else { return }

                    if hasError {
                        NSLog("Metal command buffer error: %@", errorDesc ?? "unknown")
                        if let view {
                            _ = self.recoverContext(for: view)
                        }
                    }

                    if let view {
                        self.updatePreferredFPS(view: view, sample: sample)
                    }

                    // Performance monitoring
                    self.lastFrameTime = sample
                    self.frameCount += 1
                    let now = CACurrentMediaTime()
                    if now - self.lastPerformanceUpdate > 1.0 {
                        let fps = self.frameCount
                        self.performanceCallback?(self.lastFrameTime, fps)
                        self.lastPerformanceUpdate = now
                        self.frameCount = 0
                    }
                }
            }
            commandBuffer.present(drawable)
            commandBuffer.commit()
        } catch {
            NSLog("[MetalRenderer] EXCEPTION: Unhandled error in draw(in:): %@", error.localizedDescription)
            // Fallback: try to recover context and resources
            _ = recoverContext(for: view)
        }
    }

    public func releaseTransientResources() {
        // Subtract memory usage for released resources (approximate)
        if let tex = sourceTexture { subtractMemoryUsage(tex.width * tex.height * 4) }
        if let tex = lastVideoTexture { subtractMemoryUsage(tex.width * tex.height * 4) }
        if let tex = paletteLUT { subtractMemoryUsage(tex.width * tex.height * 4) }
        if let tex = bayerTexture { subtractMemoryUsage(tex.width * tex.height * 4) }
        sourceTexture = nil
        lastVideoTexture = nil
        paletteLUT = nil
        bayerTexture = nil
        CVMetalTextureCacheFlush(textureCache, 0)
    }

    @MainActor
    public func rebuildResources() -> Bool {
        do {
            let library = try device.makeDefaultLibrary(bundle: .module)
            return buildPipeline(using: library)
        } catch {
            NSLog("Metal library load failed (module): %@", error.localizedDescription)
        }
        if let library = device.makeDefaultLibrary() {
            return buildPipeline(using: library)
        }
        NSLog("Metal default library unavailable.")
        return false
    }

    private func effectDepthLimit(for size: CGSize) -> Int {
        let pixels = max(1, Int(size.width * size.height))
        var limit = capabilities.supportsModernFeatures ? 12 : 8
        if pixels > 7_000_000 {
            limit -= 4
        } else if pixels > 4_000_000 {
            limit -= 3
        } else if pixels > 2_000_000 {
            limit -= 2
        }
        if ProcessInfo.processInfo.isLowPowerModeEnabled {
            limit -= 2
        }
        switch thermalState {
        case .serious, .critical:
            limit -= 3
        case .fair:
            limit -= 1
        default:
            break
        }
        let device = UIDevice.current
        if device.batteryLevel >= 0, device.batteryState == .unplugged {
            if device.batteryLevel <= 0.15 {
                limit -= 3
            } else if device.batteryLevel <= 0.3 {
                limit -= 2
            }
        }
        return max(4, limit)
    }

    private func updatePreferredFPS(view: MTKView, sample: Double) {
        if sample <= 0 { return }
        frameSamples.append(sample)
        if frameSamples.count > 30 {
            frameSamples.removeFirst(frameSamples.count - 30)
        }
        let avg = frameSamples.reduce(0, +) / Double(frameSamples.count)
        let maxFPS = maxFPSLimit()
        let candidates = preferredFPSCandidates(maxFPS: maxFPS)
        guard let target = candidates.first(where: { avg <= (1.0 / Double($0)) * 0.9 })
            ?? candidates.last else {
            return
        }

        let now = CACurrentMediaTime()
        if target != currentPreferredFPS, now - lastFPSUpdate > 0.75 {
            currentPreferredFPS = target
            lastFPSUpdate = now
            view.preferredFramesPerSecond = target
        }
        applyPowerPolicy()
    }

    private func maxFPSLimit() -> Int {
        let cores = max(1, ProcessInfo.processInfo.activeProcessorCount)
        let coreCap: Int
        switch cores {
        case 1...4:
            coreCap = 60
        case 5...6:
            coreCap = 90
        default:
            coreCap = 120
        }

        var limit = coreCap
        if ProcessInfo.processInfo.isLowPowerModeEnabled {
            limit = min(limit, 60)
        }
        if let batteryCap = batteryFPSCap() {
            limit = min(limit, batteryCap)
        }
        switch thermalState {
        case .serious, .critical:
            limit = min(limit, 45)
        case .fair:
            limit = min(limit, 60)
        default:
            break
        }
        return max(24, limit)
    }

    private func preferredFPSCandidates(maxFPS: Int) -> [Int] {
        let candidates = [120, 90, 60, 45, 30, 24]
        return candidates.filter { $0 <= maxFPS }
    }

    private func batteryFPSCap() -> Int? {
        let device = UIDevice.current
        let level = device.batteryLevel
        if level < 0 { return nil }
        if device.batteryState == .charging || device.batteryState == .full {
            return nil
        }
        if level <= 0.15 { return 30 }
        if level <= 0.25 { return 45 }
        if level <= 0.40 { return 60 }
        return nil
    }

    private func applyPowerPolicy() {
        var scale: Float = 1.0
        if ProcessInfo.processInfo.isLowPowerModeEnabled {
            scale = min(scale, 0.75)
        }
        switch thermalState {
        case .serious, .critical:
            scale = min(scale, 0.6)
        case .fair:
            scale = min(scale, 0.8)
        default:
            break
        }
        let device = UIDevice.current
        let level = device.batteryLevel
        if level >= 0, device.batteryState == .unplugged {
            if level <= 0.15 {
                scale = min(scale, 0.6)
            } else if level <= 0.25 {
                scale = min(scale, 0.7)
            } else if level <= 0.4 {
                scale = min(scale, 0.85)
            }
        }
        resolutionScale = scale
    }

    private func updateProfilerState(enabled: Bool) {
        profilerEnabled = enabled
        if enabled {
            configureCounterSampling()
            startDebugCaptureIfNeeded()
        } else {
            stopDebugCaptureIfNeeded()
            counterSampleBuffer = nil
            counterSetKind = nil
            counterSampleInFlight = false
        }
    }

    private func configureCounterSampling() {
        guard device.supportsCounterSampling(.atStageBoundary)
            || device.supportsCounterSampling(.atDrawBoundary) else {
            return
        }
        guard let counterSet = preferredCounterSet() else {
            return
        }
        let descriptor = MTLCounterSampleBufferDescriptor()
        descriptor.counterSet = counterSet
        descriptor.storageMode = .shared
        descriptor.sampleCount = 2
        descriptor.label = "Nostromo.Renderer.Counters"
        do {
            counterSampleBuffer = try device.makeCounterSampleBuffer(descriptor: descriptor)
            counterSetKind = counterSet.name == MTLCommonCounterSet.statistic.rawValue ? .statistic : .timestamp
        } catch {
            counterSampleBuffer = nil
            counterSetKind = nil
            NSLog("Metal counter sample buffer failed: %@", error.localizedDescription)
        }
    }

    private func preferredCounterSet() -> MTLCounterSet? {
        guard let counterSets = device.counterSets else {
            return nil
        }
        if let statistic = counterSets.first(where: { $0.name == MTLCommonCounterSet.statistic.rawValue }) {
            return statistic
        }
        if let timestamp = counterSets.first(where: { $0.name == MTLCommonCounterSet.timestamp.rawValue }) {
            return timestamp
        }
        return counterSets.first
    }

    private func startDebugCaptureIfNeeded() {
        let manager = MTLCaptureManager.shared()
        guard !manager.isCapturing else { return }
        let descriptor = MTLCaptureDescriptor()
        descriptor.captureObject = commandQueue
        do {
            try manager.startCapture(with: descriptor)
        } catch {
            NSLog("Metal capture start failed: %@", error.localizedDescription)
        }
    }

    private func stopDebugCaptureIfNeeded() {
        let manager = MTLCaptureManager.shared()
        if manager.isCapturing {
            manager.stopCapture()
        }
    }

    private func logCountersIfNeeded(data: Data?) {
        guard profilerEnabled else { return }
        guard let data else { return }
        let now = CACurrentMediaTime()
        if now - lastProfilerLogTime < 1.5 {
            return
        }
        lastProfilerLogTime = now
        switch counterSetKind {
        case .statistic:
            logStatisticCounters(data: data)
        case .timestamp:
            logTimestampCounters(data: data)
        case .none:
            return
        }
    }

    private func logStatisticCounters(data: Data) {
        let stride = MemoryLayout<MTLCounterResultStatistic>.stride
        guard data.count >= stride * 2 else { return }
        data.withUnsafeBytes { rawBuffer in
            let base = rawBuffer.bindMemory(to: MTLCounterResultStatistic.self)
            guard base.count >= 2 else { return }
            let start = base[0]
            let end = base[1]
            if start.vertexInvocations == MTLCounterErrorValue || end.vertexInvocations == MTLCounterErrorValue {
                return
            }
            let vertex = end.vertexInvocations &- start.vertexInvocations
            let fragment = end.fragmentInvocations &- start.fragmentInvocations
            let clipper = end.clipperInvocations &- start.clipperInvocations
            NSLog("Metal counters: vertex=%llu fragment=%llu clipper=%llu", vertex, fragment, clipper)
        }
    }

    private func logTimestampCounters(data: Data) {
        let stride = MemoryLayout<MTLCounterResultTimestamp>.stride
        guard data.count >= stride * 2 else { return }
        data.withUnsafeBytes { rawBuffer in
            let base = rawBuffer.bindMemory(to: MTLCounterResultTimestamp.self)
            guard base.count >= 2 else { return }
            let start = base[0].timestamp
            let end = base[1].timestamp
            if start == MTLCounterErrorValue || end == MTLCounterErrorValue {
                return
            }
            let delta = end &- start
            NSLog("Metal counter timestamp delta: %llu", delta)
        }
    }

    private func buildPipeline(using library: MTLLibrary) -> Bool {
        guard let vertexFunction = library.makeFunction(name: "dungeonVertex"),
              let fragmentFunction = library.makeFunction(name: "dungeonFragment"),
              let lutFunction = library.makeFunction(name: "buildPaletteLUT") else {
            return false
        }
        let fragmentArgsFunction = library.makeFunction(name: "dungeonFragmentArgs")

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
        pipelineDescriptor.colorAttachments[0].pixelFormat = .rgba16Float
        // Metal 4 / iOS 26 best practices:
        // - Enable dynamic pipeline state
        // - Use argument buffers and indirect command buffers if supported
        // - Prefer modern resource options
        if #available(iOS 16.0, *), capabilities.supportsIndirectCommandBuffers {
            pipelineDescriptor.supportIndirectCommandBuffers = true
        }
        if #available(iOS 16.0, *), capabilities.supportsModernFeatures {
            pipelineDescriptor.maxTessellationFactor = 16 // Example for tessellation-capable devices
        }

        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: pipelineDescriptor)
            lutPipelineState = try device.makeComputePipelineState(function: lutFunction)
        } catch {
            return false
        }

        if let fragmentArgsFunction, capabilities.supportsArgumentBuffers {
            let argsDescriptor = pipelineDescriptor.copy() as? MTLRenderPipelineDescriptor ?? pipelineDescriptor
            argsDescriptor.fragmentFunction = fragmentArgsFunction
            do {
                pipelineStateArgs = try device.makeRenderPipelineState(descriptor: argsDescriptor)
            } catch {
                pipelineStateArgs = nil
            }
        } else {
            pipelineStateArgs = nil
        }

        let samplerDescriptor = MTLSamplerDescriptor()
        samplerDescriptor.minFilter = .linear
        samplerDescriptor.magFilter = .linear
        samplerDescriptor.sAddressMode = .clampToEdge
        samplerDescriptor.tAddressMode = .clampToEdge
        samplerDescriptor.rAddressMode = .clampToEdge
        samplerState = device.makeSamplerState(descriptor: samplerDescriptor)

        useArgumentBuffer = false
        argumentEncoder = nil
        argumentBuffer = nil
        if let pipelineStateArgs, let fragmentArgsFunction, capabilities.supportsArgumentBuffers {
            useArgumentBuffer = true
            let encoder = fragmentArgsFunction.makeArgumentEncoder(bufferIndex: 0)
            argumentEncoder = encoder
            argumentBuffer = device.makeBuffer(length: encoder.encodedLength, options: [.storageModeShared])
        }

        guard let lutPipelineState,
              let bayerTexture = Self.makeBayerTexture(device: device, commandQueue: commandQueue) else {
            return false
        }
        self.bayerTexture = bayerTexture

        if let result = Self.makePaletteLUT(
            device: device,
            commandQueue: commandQueue,
            pipeline: lutPipelineState,
            palette: currentPalette,
            size: lutSize
        ) {
            paletteLUT = result.texture
            sharedPaletteHandleData = result.sharedHandleData
        } else {
            paletteLUT = nil
            sharedPaletteHandleData = nil
        }

        // Only create indirect command buffer on devices that support it
        if indirectCommandBuffer == nil, capabilities.supportsIndirectCommandBuffers {
            let icbDescriptor = MTLIndirectCommandBufferDescriptor()
            icbDescriptor.commandTypes = .draw
            icbDescriptor.inheritPipelineState = true
            icbDescriptor.inheritBuffers = true
            icbDescriptor.maxVertexBufferBindCount = 1
            icbDescriptor.maxFragmentBufferBindCount = useArgumentBuffer ? 1 : 2
            indirectCommandBuffer = device.makeIndirectCommandBuffer(
                descriptor: icbDescriptor,
                maxCommandCount: 1,
                options: []
            )
            if let indirectCommandBuffer {
                let command = indirectCommandBuffer.indirectRenderCommandAt(0)
                command.drawPrimitives(.triangle, vertexStart: 0, vertexCount: 6, instanceCount: 1, baseInstance: 0)
            }
        }
        return paletteLUT != nil
    }

    private func currentSourceTexture() -> MTLTexture? {
        if let output = videoOutput {
            let itemTime = output.itemTime(forHostTime: CACurrentMediaTime())
            if output.hasNewPixelBuffer(forItemTime: itemTime),
               let pixelBuffer = output.copyPixelBuffer(forItemTime: itemTime, itemTimeForDisplay: nil) {
                if let texture = makeTexture(from: pixelBuffer) {
                    lastVideoTexture = texture
                    return texture
                }
            }
            return lastVideoTexture
        }
        return sourceTexture
    }

    private func makeTexture(from pixelBuffer: CVPixelBuffer) -> MTLTexture? {
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        if width > capabilities.maxTexture2D || height > capabilities.maxTexture2D {
            NSLog("[MetalRenderer] Video frame too large: %dx%d (max: %d)", width, height, capabilities.maxTexture2D)
            return nil
        }
        var cvTextureOut: CVMetalTexture?
        let result = CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault,
            textureCache,
            pixelBuffer,
            nil,
            .bgra8Unorm,
            width,
            height,
            0,
            &cvTextureOut
        )
        if result != kCVReturnSuccess {
            NSLog("[MetalRenderer] CVMetalTextureCacheCreateTextureFromImage failed: %d", result)
            return nil
        }
        guard let cvTexture = cvTextureOut else {
            NSLog("[MetalRenderer] CVMetalTexture is nil")
            return nil
        }
        guard let texture = CVMetalTextureGetTexture(cvTexture) else {
            NSLog("[MetalRenderer] CVMetalTextureGetTexture returned nil")
            return nil
        }
        // Use CVMetalTexture directly - it's already GPU-ready and backed by the pixel buffer
        // Don't create heap texture as it would be empty (no data copy)
        return texture
    }

    private func downscaleImageIfNeeded(_ image: CGImage, maxDimension: Int) -> CGImage? {
        let width = image.width
        let height = image.height
        if width <= maxDimension && height <= maxDimension {
            return image
        }
        let scale = min(Float(maxDimension) / Float(width), Float(maxDimension) / Float(height))
        let newWidth = max(1, Int(Float(width) * scale))
        let newHeight = max(1, Int(Float(height) * scale))
        let colorSpace = image.colorSpace ?? CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: newWidth,
            height: newHeight,
            bitsPerComponent: image.bitsPerComponent,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: image.bitmapInfo.rawValue
        ) else {
            return nil
        }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: newWidth, height: newHeight))
        return context.makeImage()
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
        guard let paletteBuffer, let countBuffer,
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
