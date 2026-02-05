// EditorStore.swift
// Dungeon Synth Alchemy - Editor ViewModel
//
// Professional photo editor with retro/dungeon-synth aesthetic
// Swift 6 / iOS 17+ / SwiftUI / Observation Framework
//
// Performance Optimizations (v4.7.1):
// - Direct accessor methods to avoid struct allocations
// - Increased debounce time (200ms) for slider dragging
// - Cached effect mode to avoid recursive getter calls
//
// Created: January 15, 2026

import AVFoundation
import Observation
import SwiftUI
import UIKit
import Combine
import QuartzCore
import ImageProcessing
import Metal
import Photos
#if canImport(os.signpost)
import os.signpost
#endif

#if DEBUG
private let processingLog = OSLog(subsystem: "com.dungeonsynthalchemy", category: "processing")
#endif

// MARK: - EditorStore (ViewModel)

@MainActor
@Observable
public final class EditorStore {

    // MARK: - Image Processor

    private var processor: ImageProcessor?

    // MARK: - Cached Values (Performance)
    // Avoids creating new structs on every computed property access
    private var _cachedEffectMode: EffectMode?

    // MARK: - Core Settings

    /// Main processing settings containing all effect parameters
    public var settings: ProcessingSettings = ProcessingSettings.default(palettes: defaultPalettes)

    /// Currently selected tab
    public var selectedTab: EditorTab = .effects

    /// Canvas UI state
    public var canvasScale: CGFloat = 1.0
    public var canvasOffset: CGSize = .zero

    /// v4.8.0: Unified dither settings (renamed from bayerDitherSettings)
    /// v4.8.1: Stored property with sync to settings.ditherSettings
    public var ditherSettings: DitherSettings = DitherSettings() {
        didSet {
            settings.ditherSettings = ditherSettings
            scheduleProcessing()
        }
    }

    /// v4.8.0: Backward compatibility alias
    public var bayerDitherSettings: DitherSettings {
        get { ditherSettings }
        set { ditherSettings = newValue }
    }

    /// v4.8.1: Sync ditherSettings from settings (call after loading)
    public func syncDitherSettings() {
        ditherSettings = settings.ditherSettings
    }

    /// Advanced bloom settings for multi-pass pipeline
    public var bloomSettings: BloomSettings {
        get { settings.postEffects.bloom }
        set {
            if settings.postEffects.bloom != newValue {
                settings.postEffects.bloom = newValue
                scheduleProcessing()
            }
        }
    }

    /// Realtime shader effects (DungeonKernel)
    public var shaderEffects: ShaderEffectsSettings {
        get { settings.shaderEffects }
        set {
            if settings.shaderEffects != newValue {
                settings.shaderEffects = newValue
                scheduleProcessing()
            }
        }
    }

    // MARK: - Computed Properties for UI Binding

    /// Current effect mode (only ONE active at a time)
    public var effectMode: EffectMode {
        get {
            if let cached = _cachedEffectMode,
               mapEffectMode(cached) == settings.mainEffect {
                return cached
            }
            let mode = mapMainEffect(settings.mainEffect)
            _cachedEffectMode = mode
            return mode
        }
        set {
            let mapped = mapEffectMode(newValue)
            guard settings.mainEffect != mapped else { return }
            settings.mainEffect = mapped
            _cachedEffectMode = newValue
            scheduleProcessing()
        }
    }

    // v4.8.0: Unified dithering path
    // v5.0.3: Removed VHS mapping
    private func mapMainEffect(_ mainEffect: MainEffectMode) -> EffectMode {
        switch mainEffect {
        case .dither:
            return .dither
        case .ascii:
            return .ascii
        case .glitch:
            return .glitch
        case .original:
            return .none
        }
    }

    // v4.8.0: Unified dithering path
    // v5.0.3: Removed VHS mapping
    private func mapEffectMode(_ effectMode: EffectMode) -> MainEffectMode {
        switch effectMode {
        case .dither:
            return .dither
        case .ascii:
            return .ascii
        case .glitch:
            return .glitch
        case .none:
            return .original
        }
    }

    // v4.8.0: Unified dithering - style selection simplified
    // v4.8.1: ditherMethod deprecated - all dithering uses Bayer ordered dithering
    public func setDitherStyle(_ style: DitherStyle) {
        // All dithering now uses Bayer ordered dithering via DitherSettings
        // This method is kept for backward compatibility but does nothing
        scheduleProcessing()
    }

    public func setASCIIStyle(_ style: ASCIIStyle) {
        let asciiMode: ASCIIMode
        switch style {
        case .standard: asciiMode = .standard
        }
        settings.asciiSettings.style = asciiMode
        scheduleProcessing()
    }

    public func setDitherPointSize(_ size: Float) {
        let clampedSize = max(1, min(20, Int(size)))
        settings.pixelSize = clampedSize
        scheduleProcessing()
    }

    public func setASCIICellSize(_ size: Int) {
        let clampedSize = max(4, min(20, size))
        settings.asciiSettings.cellSize = clampedSize
        scheduleProcessing()
    }

    public func setASCIIReadabilityBoost(_ value: Float) {
        settings.asciiSettings.readabilityBoost = min(1.0, max(0.0, value))
        scheduleProcessing()
    }

    public func setASCIIDetailPreservation(_ value: Float) {
        settings.asciiSettings.detailPreservation = min(1.0, max(0.0, value))
        scheduleProcessing()
    }

    public func setASCIIEdgeEnhancement(_ value: Float) {
        settings.asciiSettings.edgeEnhancement = min(1.0, max(0.0, value))
        scheduleProcessing()
    }

    public func setASCIIColorIntensity(_ value: Float) {
        settings.asciiSettings.colorIntensity = min(1.0, max(0.0, value))
        scheduleProcessing()
    }

    public func setASCIIContentAnalysis(_ value: ContentAnalysis) {
        settings.asciiSettings.contentAnalysis = value
        scheduleProcessing()
    }

    public func setASCIICellSizeStrategy(_ value: CellSizeStrategy) {
        settings.asciiSettings.cellSizeStrategy = value
        scheduleProcessing()
    }

    // MARK: - Computed Properties for Current Styles

    // v4.8.0: Unified dithering always uses Bayer
    public var currentDitherStyle: DitherStyle {
        return .bayer
    }

    public var currentASCIIStyle: ASCIIStyle {
        switch settings.asciiSettings.style {
        case .standard: return .standard
        case .none: return .standard
        case .dense: return .standard
        case .minimal: return .standard
        }
    }

    // MARK: - Animation Flags

    /// True when any time-based effect should be animated in preview.
    public var requiresAnimation: Bool {
        let shaderTimeEffects =
        settings.shaderEffects.jitter.isEnabled ||
        settings.shaderEffects.wave.isEnabled ||
        settings.shaderEffects.scanlineGlitch.isEnabled ||
        settings.shaderEffects.beams.isEnabled ||
        settings.shaderEffects.noise.isEnabled

        return settings.postEffects.lumaBreathingEnabled ||
        settings.postEffects.grain.isEnabled ||
        (settings.mainEffect == .glitch && settings.glitchSettings.hasActiveEffects) ||
        settings.generativeSettings.source != .none ||
        shaderTimeEffects
    }

    private var shouldAnimatePreview: Bool {
        requiresAnimation && sourceImagePreview != nil && sourceVideoAsset == nil
    }

    private var currentAnimationFPS: Double {
        let baseFPS = animationNominalFPS * animationThermalMultiplier
        if ProcessInfo.processInfo.isLowPowerModeEnabled {
            return max(animationMinimumFPS, baseFPS * 0.5)
        }
        return max(animationMinimumFPS, baseFPS)
    }

    /// True when Bayer dithering requires animation (currently none)
    public var requiresBayerAnimation: Bool {
        // For ordinary Bayer Dithering, animation is not needed
        return false
    }

    // MARK: - Animated Preview (Time-Based Shader Effects)

    private func updateAnimationPreviewState() {
        if shouldAnimatePreview {
            startAnimationPreviewIfNeeded()
        } else {
            stopAnimationPreview()
        }
    }

    private func startAnimationPreviewIfNeeded() {
        guard animationDisplayLink == nil else { return }
        animationStartTime = CACurrentMediaTime()
        animationLastTick = 0
        animationLastThermalCheck = 0
        animationThermalMultiplier = 1.0
        animationTimeOverride = 0

        let link = CADisplayLink(target: self, selector: #selector(handleAnimationTick))
        link.add(to: .main, forMode: .common)
        animationDisplayLink = link
    }

    private func stopAnimationPreview() {
        animationDisplayLink?.invalidate()
        animationDisplayLink = nil
        animationTimeOverride = nil
    }

    @objc private func handleAnimationTick() {
        guard shouldAnimatePreview else {
            stopAnimationPreview()
            return
        }
        let now = CACurrentMediaTime()

        if now - animationLastThermalCheck > animationThermalCheckInterval {
            updateAnimationThermalMultiplier()
            animationLastThermalCheck = now
        }

        let minFrameInterval = 1.0 / currentAnimationFPS
        if now - animationLastTick < minFrameInterval {
            return
        }
        animationLastTick = now
        animationTimeOverride = Float(now - animationStartTime)
        scheduleProcessing(force: true, debounceNs: 0)
    }

    private func updateAnimationThermalMultiplier() {
        let thermal = ProcessInfo.processInfo.thermalState
        switch thermal {
        case .nominal:
            animationThermalMultiplier = 1.0
        case .fair:
            animationThermalMultiplier = 0.67
        case .serious:
            animationThermalMultiplier = 0.5
        case .critical:
            animationThermalMultiplier = 0.33
        @unknown default:
            animationThermalMultiplier = 0.5
        }
    }





    // MARK: - Palette Tab

    /// Selected color palette
    public var selectedPalette: PalettePreset {
        get {
            // Find matching palette preset by name
            if let preset = PalettePreset.allCases.first(where: { $0.palette.name == settings.palette.name }) {
                return preset
            }
            return .terminalGreen // fallback
        }
        set {
            settings.palette = newValue.palette
            scheduleProcessing()
        }
    }

    /// All available palettes
    public let availablePalettes: [PalettePreset] = PalettePreset.allCases

    // MARK: - Palette Availability (UX Enhancement)

    // v4.8.0: Unified dithering
    // v5.0.0: Added VHS handling
    public var isPaletteSupported: Bool {
        switch effectMode {
        case .dither: return true  // v4.8.0: Unified Bayer dithering
        case .ascii: return true
        case .glitch, .none: return false
        }
    }

    public var paletteUnavailableReason: String? {
        guard !isPaletteSupported else { return nil }
        switch effectMode {
        case .none: return "Select Dither or ASCII to use palette"
        case .glitch: return "Glitch needs full RGB for channel separation"
        default: return nil
        }
    }

    public static let defaultPalette: PalettePreset = .terminalGreen

    public func resetPalette() {
        selectedPalette = Self.defaultPalette
    }

    public var isDefaultPalette: Bool {
        selectedPalette == Self.defaultPalette
    }

    // MARK: - Adjustments Tab

    public var adjustments: AdjustmentSettings {
        get {
            AdjustmentSettings(
                contrast: Float(settings.contrast) / 100.0 + 1.0,
                brightness: Float(settings.brightness) / 100.0 + 1.0,
                saturation: Float(settings.saturation),
                detail: Float(settings.maskIntensity),
                bloom: BloomSettings(
                    isEnabled: settings.postEffects.bloom.isEnabled,
                    threshold: settings.postEffects.bloom.threshold,
                    intensity: settings.postEffects.bloom.intensity * 50.0,
                    blurRadius: settings.postEffects.bloom.blurRadius,
                    blendAmount: settings.postEffects.bloom.blendAmount
                )
            )
        }
        set {
            settings.contrast = Int((newValue.contrast - 1.0) * 100)
            settings.brightness = Int((newValue.brightness - 1.0) * 100)
            settings.saturation = newValue.saturation
            settings.maskIntensity = Double(newValue.detail)
            settings.postEffects.bloom.isEnabled = newValue.bloom.isEnabled
            settings.postEffects.bloom.threshold = newValue.bloom.threshold
            settings.postEffects.bloom.intensity = newValue.bloom.intensity / 50.0
            settings.postEffects.bloom.blurRadius = newValue.bloom.blurRadius
            settings.postEffects.bloom.blendAmount = newValue.bloom.blendAmount
            scheduleProcessing()
        }
    }

    // MARK: - Luma Breathing Tab

    public var lumaSettings: LumaBreathingSettings {
        get {
            LumaBreathingSettings(
                isEnabled: settings.postEffects.lumaBreathingEnabled,
                intensity: settings.postEffects.lumaBreathingIntensity,
                speed: settings.postEffects.lumaBreathingSpeed,
                threshold: settings.postEffects.lumaBreathingThreshold
            )
        }
        set {
            settings.postEffects.lumaBreathingEnabled = newValue.isEnabled
            settings.postEffects.lumaBreathingIntensity = newValue.intensity
            settings.postEffects.lumaBreathingSpeed = newValue.speed
            settings.postEffects.lumaBreathingThreshold = newValue.threshold
            scheduleProcessing()
        }
    }

    // MARK: - Direct Luma Accessors (Performance)
    // Avoids struct allocation when only reading individual values

    @inlinable
    public var lumaEnabled: Bool { settings.postEffects.lumaBreathingEnabled }

    @inlinable
    public var lumaIntensity: Float { settings.postEffects.lumaBreathingIntensity }

    @inlinable
    public var lumaSpeed: Float { settings.postEffects.lumaBreathingSpeed }

    @inlinable
    public var lumaThreshold: Float { settings.postEffects.lumaBreathingThreshold }

    // MARK: - Generative Source Settings

    public var generativeSource: GenerativeSource {
        get { settings.generativeSettings.source }
        set {
            if generativeSource != newValue {
                settings.generativeSettings.source = newValue
                scheduleProcessing()
            }
        }
    }

    public var plasmaSettings: PlasmaSettings {
        get { settings.generativeSettings.plasmaSettings }
        set {
            settings.generativeSettings.plasmaSettings = newValue
            scheduleProcessing()
        }
    }

    public var cellularAutomataSettings: CellularAutomataSettings {
        get { settings.generativeSettings.cellularAutomataSettings }
        set {
            settings.generativeSettings.cellularAutomataSettings = newValue
            scheduleProcessing()
        }
    }

    public var synthGridSettings: SynthGridSettings {
        get { settings.generativeSettings.synthGridSettings }
        set {
            settings.generativeSettings.synthGridSettings = newValue
            scheduleProcessing()
        }
    }

    public var meshGradientSettings: MeshGradientSettings {
        get { settings.generativeSettings.meshGradientSettings }
        set {
            settings.generativeSettings.meshGradientSettings = newValue
            scheduleProcessing()
        }
    }

    // MARK: - Media State

    public var sourceImageData: Data?
    public var sourceImagePreview: UIImage?
    public var processedImage: UIImage?
    public var sourceVideoAsset: AVAsset?
    public var sourceVideoPreviewImage: UIImage?
    public var videoPlayer: AVPlayer?
    public var isProcessing: Bool = false
    public var processingProgress: Double?
    public var processingMessage: String = "Processing..."
    public var alertMessage: String?
    public var shareURL: URL?
    private var shareCleanupURL: URL?

    public var hasActiveMedia: Bool {
        sourceImagePreview != nil || sourceVideoAsset != nil
    }

    public var isVideo: Bool {
        sourceVideoAsset != nil
    }

    private enum ImageLoadError: Error {
        case emptyData
        case invalidImage
        case oversizedImage
    }

    // MARK: - Private State

    private var processingTask: Task<Void, Never>?
    private var pendingProcessing: Bool = false
    private var currentImageGeneration: UInt64 = 0
    private var currentProcessingRequestID: UInt64 = 0
    private var lastProcessedSettings: ProcessingSettings?
    private var processingInFlight: Bool = false
    private var videoPreviewRenderer: VideoPreviewRenderer?
    private var animationDisplayLink: CADisplayLink?
    private var animationStartTime: CFTimeInterval = 0
    private var animationLastTick: CFTimeInterval = 0
    private var animationLastThermalCheck: CFTimeInterval = 0
    private var animationThermalMultiplier: Double = 1.0
    private var animationTimeOverride: Float?

    private let animationNominalFPS: Double = 24
    private let animationMinimumFPS: Double = 10
    private let animationThermalCheckInterval: CFTimeInterval = 2.0

    // MARK: - Initialization

    public init() {
        // v4.8.1: Sync local ditherSettings with settings.ditherSettings
        ditherSettings = settings.ditherSettings
    }

    // MARK: - Image Loading

    public func loadImage(data: Data) {
        currentImageGeneration += 1
        let generation = currentImageGeneration

        clearVideoState()
        sourceImageData = data
        processingTask?.cancel()
        processingTask = nil
        pendingProcessing = false

        Task(priority: .userInitiated) {
            let result = await Task(priority: .userInitiated) {
                Self.decodeImage(data: data)
            }.value

            await MainActor.run {
                guard generation == self.currentImageGeneration else { return }

                switch result {
                case .success(let image):
                    let normalized = image.normalized()
                    let scaled = Self.scaleImageIfNeeded(normalized)
                    self.sourceImagePreview = scaled
                    self.processedImage = nil
                    self.scheduleProcessing()
                case .failure:
                    self.alertMessage = "Failed to load image"
                }
            }
        }
    }

    public func loadImage(_ image: UIImage) {
        let normalizedImage = image.normalized()
        let scaled = Self.scaleImageIfNeeded(normalizedImage)
        if let data = scaled.jpegData(compressionQuality: 1.0) {
            loadImage(data: data)
        } else {
            clearVideoState()
            sourceImagePreview = scaled
            scheduleProcessing()
        }
    }

    public func loadVideo(asset: AVAsset, previewImage: UIImage? = nil) {
        currentImageGeneration += 1
        clearImageState()
        sourceVideoAsset = asset
        sourceVideoPreviewImage = previewImage
        videoPlayer = AVPlayer(playerItem: AVPlayerItem(asset: asset))
        processingTask?.cancel()
        processingTask = nil
        pendingProcessing = false
        isProcessing = false
        startVideoPreviewRenderer()
    }

    public func clearMedia() {
        clearImageState()
        clearVideoState()
        processingTask?.cancel()
        processingTask = nil
        pendingProcessing = false
    }

    private func clearImageState() {
        sourceImageData = nil
        sourceImagePreview = nil
        processedImage = nil
        lastProcessedSettings = nil
        stopAnimationPreview()
    }

    private func clearVideoState() {
        sourceVideoAsset = nil
        sourceVideoPreviewImage = nil
        videoPlayer?.pause()
        videoPlayer = nil
        videoPreviewRenderer?.stop()
        videoPreviewRenderer = nil
        stopAnimationPreview()
    }

    private func startVideoPreviewRenderer() {
        guard let player = videoPlayer else { return }
        guard let device = MTLCreateSystemDefaultDevice() else { return }

        videoPreviewRenderer?.stop()
        stopAnimationPreview()
        videoPreviewRenderer = VideoPreviewRenderer(
            player: player,
            device: device,
            settingsProvider: { [weak self] time in
                guard let self else {
                    return ProcessingSettings.default(palettes: defaultPalettes)
                }
                return self.buildProcessingSettings(exportTime: Float(time))
            },
            onFrame: { [weak self] image in
                self?.processedImage = image
            }
        )
        videoPreviewRenderer?.start()
        player.play()
    }

    public func restoreState(
        settings: ProcessingSettings,
        imageData: Data?,
        selectedTab: EditorTab? = nil,
        canvasScale: CGFloat? = nil,
        canvasOffset: CGSize? = nil
    ) {
        self.settings = settings
        ditherSettings = settings.ditherSettings
        clearVideoState()
        if let selectedTab {
            self.selectedTab = selectedTab
        }
        if let canvasScale {
            self.canvasScale = canvasScale
        }
        if let canvasOffset {
            self.canvasOffset = canvasOffset
        }
        if let data = imageData {
            loadImage(data: data)
        } else {
            scheduleProcessing()
        }
    }

    // MARK: - App Lifecycle Handling

    public func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .background:
            suspendProcessing()
        case .active:
            resumeProcessing()
        case .inactive:
            break
        @unknown default:
            break
        }
    }

    private func suspendProcessing() {
        processingTask?.cancel()
        processingTask = nil
        pendingProcessing = false
        processor = nil
        TextureResourceManager.shared.clearCache()
        videoPreviewRenderer?.stop()
        videoPlayer?.pause()
        stopAnimationPreview()
    }

    private func resumeProcessing() {
        Task { @MainActor in
            await ensureProcessorInitialized()
            if sourceImagePreview != nil {
                scheduleProcessing()
            } else if sourceVideoAsset != nil {
                startVideoPreviewRenderer()
            }
            updateAnimationPreviewState()
        }
    }

    private static func decodeImage(data: Data) -> Result<UIImage, ImageLoadError> {
        guard !data.isEmpty else {
            return .failure(.emptyData)
        }
        guard let image = UIImage(data: data) else {
            return .failure(.invalidImage)
        }
        return .success(image)
    }

    private static func scaleImageIfNeeded(_ image: UIImage) -> UIImage {
        let memory = ProcessInfo.processInfo.physicalMemory
        let baseMax: CGFloat = memory >= 6_000_000_000 ? 4096 : 2048
        let deviceMax: CGFloat
        if let device = MTLCreateSystemDefaultDevice(), #available(iOS 16.0, macOS 10.12, *) {
            let workingSet = Double(device.recommendedMaxWorkingSetSize)
            if workingSet > 0 {
                let workingSetDimension = CGFloat(sqrt(workingSet / 4.0))
                deviceMax = min(baseMax, workingSetDimension)
            } else {
                deviceMax = baseMax
            }
        } else {
            deviceMax = baseMax
        }
        let thermal = ProcessInfo.processInfo.thermalState
        let thermalScale: CGFloat
        switch thermal {
        case .serious, .critical:
            thermalScale = 0.5
        case .fair:
            thermalScale = 0.75
        default:
            thermalScale = 1.0
        }
        let maxDimension = deviceMax * thermalScale
        guard maxDimension > 0 else {
            return image
        }
        guard max(image.size.width, image.size.height) > maxDimension else {
            return image
        }
        return image.scaled(to: maxDimension)
    }

    // MARK: - Processing

    /// Processing debounce interval in nanoseconds (250ms)
    /// Increased from 200ms to reduce rate limiting messages during rapid slider drags
    private static let processingDebounceNs: UInt64 = 250_000_000

    public func scheduleProcessing() {
        scheduleProcessing(force: false, debounceNs: nil)
    }

    public func scheduleProcessing(force: Bool, debounceNs: UInt64?) {
        updateAnimationPreviewState()
        if sourceVideoAsset != nil { return }
        let currentSettings = previewSettings
        if !force, processedImage != nil, !shouldProcessImage(newSettings: currentSettings) {
            return
        }

        pendingProcessing = true

        #if DEBUG
        let scheduleSignpostID = OSSignpostID(log: processingLog)
        os_signpost(.begin, log: processingLog, name: "ScheduleProcessing", signpostID: scheduleSignpostID)
        #endif

        let delay = debounceNs ?? Self.processingDebounceNs
        if delay == 0 {
            if processingInFlight {
                return
            }
            processingTask?.cancel()
            processingTask = Task { @MainActor in
                #if DEBUG
                defer {
                    os_signpost(.end, log: processingLog, name: "ScheduleProcessing", signpostID: scheduleSignpostID)
                }
                #endif
                guard !Task.isCancelled && pendingProcessing else { return }
                pendingProcessing = false
                await processImage()
            }
            return
        }

        processingTask?.cancel()
        processingTask = Task { @MainActor in
            #if DEBUG
            defer {
                os_signpost(.end, log: processingLog, name: "ScheduleProcessing", signpostID: scheduleSignpostID)
            }
            #endif

            try? await Task.sleep(nanoseconds: delay)

            guard !Task.isCancelled && pendingProcessing else { return }
            pendingProcessing = false

            let debouncedSettings = previewSettings
            let shouldProcess = force || processedImage == nil || shouldProcessImage(newSettings: debouncedSettings)
            #if DEBUG
            let guardSignpostID = OSSignpostID(log: processingLog)
            os_signpost(.begin, log: processingLog, name: "ProcessingGuardCheck", signpostID: guardSignpostID)
            os_signpost(
                .end,
                log: processingLog,
                name: "ProcessingGuardCheck",
                signpostID: guardSignpostID,
                "shouldProcess=%{public}d",
                shouldProcess ? 1 : 0
            )
            #endif

            if !shouldProcess {
                return
            }

            #if DEBUG
            let processingSignpostID = OSSignpostID(log: processingLog)
            os_signpost(.begin, log: processingLog, name: "GPUProcessing", signpostID: processingSignpostID)
            defer {
                os_signpost(.end, log: processingLog, name: "GPUProcessing", signpostID: processingSignpostID)
            }
            #endif

            await processImage()
        }
    }

    private func ensureProcessorInitialized() async {
        if processor == nil {
            processor = ImageProcessor()
            if processor == nil {
                alertMessage = "Metal is not available on this device"
            }
        }
    }

    private func buildProcessingSettings(exportTime: Float? = nil) -> ProcessingSettings {
        // Create a copy of current settings and set exportTime if provided
        // v4.8.0: Use unified ditherSettings
        var processingSettings = settings
        processingSettings.ditherSettings = ditherSettings
        if let exportTime = exportTime {
            processingSettings.exportTime = exportTime
        }
        return processingSettings
    }

    public var previewSettings: ProcessingSettings {
        let timeOverride = animationTimeOverride
        let preview = buildProcessingSettings(
            exportTime: timeOverride ?? (requiresAnimation ? GlobalEffectClock.current().timeFloat : nil)
        )
        // v5.0.1: Luma breathing is now processed via Metal pipeline
        // No longer disabled for preview - effects should work in all modes
        return preview
    }

    public var exportSettings: ProcessingSettings {
        buildProcessingSettings(exportTime: GlobalEffectClock.current().timeFloat)
    }

    private func shouldProcessImage(newSettings: ProcessingSettings) -> Bool {
        guard let lastSettings = lastProcessedSettings else { return true }
        let normalizedNew = normalizedSettingsForProcessing(newSettings)
        let normalizedLast = normalizedSettingsForProcessing(lastSettings)
        return normalizedNew != normalizedLast
    }

    private func normalizedSettingsForProcessing(_ settings: ProcessingSettings) -> ProcessingSettings {
        var normalized = settings
        // v5.0.1: Only normalize exportTime for comparison purposes
        // All other settings should trigger reprocessing when changed
        normalized.exportTime = nil
        return normalized
    }

    private func processImage() async {
        guard sourceVideoAsset == nil else { return }
        guard let preview = sourceImagePreview else { return }
        if processingInFlight {
            pendingProcessing = true
            return
        }

        if Task.isCancelled { return }

        currentProcessingRequestID &+= 1
        let requestID = currentProcessingRequestID
        isProcessing = true
        processingProgress = nil
        processingMessage = "Processing..."
        processingInFlight = true
        defer {
            if requestID == currentProcessingRequestID {
                isProcessing = false
                processingProgress = nil
            }
            processingInFlight = false
            if pendingProcessing {
                pendingProcessing = false
                if shouldAnimatePreview {
                    scheduleProcessing(force: true, debounceNs: 0)
                } else {
                    scheduleProcessing()
                }
            }
        }

        await ensureProcessorInitialized()
        guard let processor = processor else {
            return
        }

        let settings = previewSettings

        // Reduced logging to prevent rate limiting messages
        #if DEBUG
        if settings.exportTime == nil { // Only log for preview processing, not animation frames
            // v4.8.0: Unified dithering
            print("[EditorStore] Processing: \(effectMode), Palette: \(selectedPalette.rawValue)")
        }
        #endif

        do {
            if Task.isCancelled { return }
            let result = try await processor.process(image: preview, settings: settings, depthData: nil)
            if Task.isCancelled { return }
            if requestID == currentProcessingRequestID {
                processedImage = result
                lastProcessedSettings = settings
            }
        } catch is CancellationError {
            return
        } catch {
            #if DEBUG
            print("[EditorStore] Error: \(error)")
            #endif
            if requestID == currentProcessingRequestID {
                processedImage = preview
            }
        }
    }

    // MARK: - Effect Setters

    public func setEffectMode(_ mode: EffectMode) {
        effectMode = mode
    }

    public func setGlitchRgbShift(_ value: Float) {
        settings.glitchSettings.rgbSplit = Double(min(4, max(0, value)))
        scheduleProcessing()
    }

    public func setGlitchScanlines(_ value: Float) {
        settings.glitchSettings.lineTearing = Double(min(4, max(0, value)))
        scheduleProcessing()
    }

    public func setGlitchDistortion(_ value: Float) {
        settings.glitchSettings.blockDisplacement = Double(min(4, max(0, value)))
        scheduleProcessing()
    }

    public func setGlitchNoise(_ value: Float) {
        settings.glitchSettings.vhsEffect = Double(min(2, max(0, value)))
        scheduleProcessing()
    }

    public func setGlitchGlitches(_ value: Float) {
        // This maps to blockDisplacement as well, or maybe another property
        settings.glitchSettings.blockDisplacement = Double(min(4, max(0, value)))
        scheduleProcessing()
    }

    public func setGlitchGrain(_ value: Float) {
        // This might be another VHS effect or similar
        settings.glitchSettings.vhsEffect = Double(min(2, max(0, value)))
        scheduleProcessing()
    }

    public func setGlitchAnimation(_ value: Float) {
        settings.glitchSettings.animationSpeed = Double(min(2, max(0, value)))
        scheduleProcessing()
    }

    public func selectPalette(_ palette: PalettePreset) {
        selectedPalette = palette
        scheduleProcessing()
    }

    public func setBrightness(_ value: Float) {
        adjustments.brightness = min(2.0, max(0.5, value))
        scheduleProcessing()
    }

    public func setContrast(_ value: Float) {
        adjustments.contrast = min(2.0, max(0.5, value))
        scheduleProcessing()
    }

    public func setDetail(_ value: Float) {
        adjustments.detail = min(1.0, max(0.0, value))
        scheduleProcessing()
    }

    public func setBloomEnabled(_ enabled: Bool) {
        adjustments.bloom.isEnabled = enabled
        scheduleProcessing()
    }

    public func setBloomIntensity(_ value: Float) {
        adjustments.bloom.intensity = min(300, max(0, value))
        if adjustments.bloom.isEnabled { scheduleProcessing() }
    }

    public func setBloomRadius(_ value: Float) {
        adjustments.bloom.blurRadius = min(100, max(0, value))
        if adjustments.bloom.isEnabled { scheduleProcessing() }
    }

    public func setScanlinesEnabled(_ enabled: Bool) {
        settings.postEffects.scanlines.isEnabled = enabled
        if enabled, settings.postEffects.scanlines.darkness < 0.01 {
            settings.postEffects.scanlines.darkness = 0.2
        }
        scheduleProcessing()
    }

    // v4.9.3: Scanline size/thickness control
    public func setScanlineLineSize(_ value: Float) {
        let clampedValue = min(3.0, max(0.3, value))
        settings.postEffects.scanlines.lineSize = clampedValue
        scheduleProcessing()
    }

    public func setScanlineDarkness(_ value: Float) {
        let clampedValue = min(1.0, max(0.0, value))
        settings.postEffects.scanlines.darkness = clampedValue
        scheduleProcessing()
    }

    public func setLumaEnabled(_ enabled: Bool) {
        lumaSettings.isEnabled = enabled
        scheduleProcessing()
    }

    public func setLumaIntensity(_ value: Float) {
        lumaSettings.intensity = min(2.0, max(0.0, value))
        if lumaSettings.isEnabled { scheduleProcessing() }
    }

    public func setLumaSpeed(_ value: Float) {
        lumaSettings.speed = min(3.0, max(0.1, value))
        if lumaSettings.isEnabled { scheduleProcessing() }
    }

    public func setLumaThreshold(_ value: Float) {
        lumaSettings.threshold = min(1.0, max(0.0, value))
        if lumaSettings.isEnabled { scheduleProcessing() }
    }

    // MARK: - Vignette Setters (v5.0.0)

    public func setVignetteEnabled(_ enabled: Bool) {
        settings.postEffects.vignette.isEnabled = enabled
        scheduleProcessing()
    }

    public func setVignetteIntensity(_ value: Float) {
        settings.postEffects.vignette.intensity = min(1.0, max(0.0, value))
        if settings.postEffects.vignette.isEnabled { scheduleProcessing() }
    }

    // MARK: - Grain Setters (v5.0.0)

    public func setGrainEnabled(_ enabled: Bool) {
        settings.postEffects.grain.isEnabled = enabled
        scheduleProcessing()
    }

    public func setGrainAmount(_ value: Float) {
        settings.postEffects.grain.amount = min(1.0, max(0.0, value))
        if settings.postEffects.grain.isEnabled { scheduleProcessing() }
    }

    public func resetAllSettings() {
        settings = ProcessingSettings.default(palettes: defaultPalettes)
        scheduleProcessing()
    }

    // MARK: - Load from EditSession
    // NOTE: loadFromEditSession removed - EditSession is defined in main app, not available to package

    // MARK: - Export/Save

    public func saveImage() {
        Task { @MainActor in
            isProcessing = true
            processingProgress = nil
            processingMessage = "Saving..."
            defer {
                isProcessing = false
                processingProgress = nil
                processingMessage = "Processing..."
            }

            if let videoAsset = sourceVideoAsset {
                await exportVideoForShare(videoAsset)
                return
            }

            guard let preview = sourceImagePreview else { return }

            await ensureProcessorInitialized()

            let imageToSave: UIImage
            if let processor = processor {
                do {
                    imageToSave = try await processor.process(
                        image: preview,
                        settings: exportSettings,
                        depthData: nil
                    )
                } catch {
                    #if DEBUG
                    print("[EditorStore] Export error: \(error)")
                    #endif
                    imageToSave = processedImage ?? preview
                }
            } else {
                imageToSave = processedImage ?? preview
            }

            do {
                let fileURL = try Self.exportImageToTemporaryFile(imageToSave)
                defer { try? FileManager.default.removeItem(at: fileURL) }
                try await saveImageFileToLibrary(fileURL)
                alertMessage = "Image saved to gallery!"
            } catch {
                alertMessage = "Failed to save image: \(error.localizedDescription)"
            }
        }
    }

    private func exportVideoForShare(_ asset: AVAsset) async {
        do {
            processingMessage = "Exporting video..."
            processingProgress = 0
            let startTime = Date()

            let fileURL = Self.makeTemporaryURL(fileExtension: "mp4")
            if let device = MTLCreateSystemDefaultDevice(),
               let exporter = VideoProcessor(device: device) {
                try await exporter.export(
                    asset: asset,
                    settings: exportSettings,
                    outputURL: fileURL
                ) { [weak self] progress in
                    Task { @MainActor in
                        self?.processingProgress = progress
                        let percent = Int(progress * 100)
                        let elapsed = Date().timeIntervalSince(startTime)
                        if progress > 0.02 {
                            let remaining = max(0, elapsed / progress - elapsed)
                            let eta = self?.formatETA(remaining) ?? "--:--"
                            self?.processingMessage = "Exporting video \(percent)% • \(eta) left"
                        } else {
                            self?.processingMessage = "Exporting video \(percent)%"
                        }
                    }
                }
            } else {
                let fallbackURL = try await exportVideoToMP4(asset)
                shareCleanupURL = fallbackURL
                shareURL = fallbackURL
                processingProgress = nil
                processingMessage = "Processing..."
                return
            }

            shareCleanupURL = fileURL
            shareURL = fileURL
        } catch {
            alertMessage = "Failed to save video: \(error.localizedDescription)"
        }

        processingProgress = nil
        processingMessage = "Processing..."
    }

    public func clearShare() {
        if let url = shareCleanupURL {
            try? FileManager.default.removeItem(at: url)
        }
        shareCleanupURL = nil
        shareURL = nil
    }

    private enum MediaSaveError: LocalizedError {
        case imageEncodingFailed
        case noCompatibleVideoPreset
        case unsupportedVideoOutput
        case exportFailed(String)

        var errorDescription: String? {
            switch self {
            case .imageEncodingFailed:
                return "Unable to encode image data"
            case .noCompatibleVideoPreset:
                return "No compatible video export preset found"
            case .unsupportedVideoOutput:
                return "Video export does not support MP4"
            case .exportFailed(let reason):
                return reason
            }
        }
    }

    private static func exportImageToTemporaryFile(_ image: UIImage) throws -> URL {
        let hasAlpha = Self.imageHasAlpha(image)
        let ext = hasAlpha ? "png" : "jpg"
        let fileURL = makeTemporaryURL(fileExtension: ext)
        let data: Data?
        if hasAlpha {
            data = image.pngData()
        } else {
            data = image.jpegData(compressionQuality: 0.92)
        }
        guard let data else {
            throw MediaSaveError.imageEncodingFailed
        }
        try data.write(to: fileURL, options: [.atomic])
        return fileURL
    }

    private func formatETA(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        let minutes = total / 60
        let secs = total % 60
        return String(format: "%02d:%02d", minutes, secs)
    }

    private func exportVideoToMP4(_ asset: AVAsset) async throws -> URL {
        let presets = AVAssetExportSession.exportPresets(compatibleWith: asset)
        let preferredPresets = [
            AVAssetExportPresetHighestQuality,
            AVAssetExportPresetMediumQuality,
            AVAssetExportPresetLowQuality
        ]
        let candidatePresets = preferredPresets + presets

        var exportSession: AVAssetExportSession?
        for preset in candidatePresets where presets.contains(preset) {
            if let session = AVAssetExportSession(asset: asset, presetName: preset),
               session.supportedFileTypes.contains(.mp4) {
                exportSession = session
                break
            }
        }

        guard let exportSession else {
            throw MediaSaveError.unsupportedVideoOutput
        }

        let fileURL = Self.makeTemporaryURL(fileExtension: "mp4")
        exportSession.outputURL = fileURL
        exportSession.outputFileType = .mp4
        exportSession.shouldOptimizeForNetworkUse = true

        try await withCheckedThrowingContinuation { continuation in
            exportSession.exportAsynchronously {
                switch exportSession.status {
                case .completed:
                    continuation.resume(returning: ())
                case .failed:
                    let message = exportSession.error?.localizedDescription ?? "Video export failed"
                    continuation.resume(throwing: MediaSaveError.exportFailed(message))
                case .cancelled:
                    continuation.resume(throwing: MediaSaveError.exportFailed("Video export cancelled"))
                default:
                    let message = exportSession.error?.localizedDescription ?? "Video export failed"
                    continuation.resume(throwing: MediaSaveError.exportFailed(message))
                }
            }
        }
        return fileURL
    }

    private func saveImageFileToLibrary(_ url: URL) async throws {
        try await performPhotoLibraryChanges {
            let options = PHAssetResourceCreationOptions()
            options.originalFilename = url.lastPathComponent
            PHAssetCreationRequest.forAsset().addResource(with: .photo, fileURL: url, options: options)
        }
    }

    private func saveVideoFileToLibrary(_ url: URL) async throws {
        try await performPhotoLibraryChanges {
            let options = PHAssetResourceCreationOptions()
            options.originalFilename = url.lastPathComponent
            PHAssetCreationRequest.forAsset().addResource(with: .video, fileURL: url, options: options)
        }
    }

    private func performPhotoLibraryChanges(_ changes: @escaping () -> Void) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges(changes) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if !success {
                    continuation.resume(throwing: MediaSaveError.exportFailed("Photo library save failed"))
                } else {
                    continuation.resume(returning: ())
                }
            }
        }
    }

    private static func makeTemporaryURL(fileExtension: String) -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let timestamp = formatter.string(from: Date())
        let filename = "DungeonSynthAlchemy-\(timestamp).\(fileExtension)"
        return FileManager.default.temporaryDirectory.appendingPathComponent(filename)
    }

    private static func imageHasAlpha(_ image: UIImage) -> Bool {
        guard let alphaInfo = image.cgImage?.alphaInfo else { return false }
        switch alphaInfo {
        case .first, .last, .premultipliedFirst, .premultipliedLast:
            return true
        default:
            return false
        }
    }
}
