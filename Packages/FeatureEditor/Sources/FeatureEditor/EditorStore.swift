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

import Observation
import SwiftUI
import UIKit
import Combine
import QuartzCore
import ImageProcessing
import Metal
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

    /// Bayer dither settings
    public var bayerDitherSettings: BayerDitherSettings = BayerDitherSettings() {
        didSet {
            if bayerDitherSettings != oldValue {
                scheduleProcessing()
            }
        }
    }

    /// Advanced bloom settings for multi-pass pipeline
    public var bloomSettings: BloomSettings = BloomSettings(isEnabled: false) {
        didSet {
            if bloomSettings != oldValue {
                // Sync with post-effects bloom settings
                settings.postEffects.bloom.isEnabled = bloomSettings.isEnabled
                settings.postEffects.bloom.intensity = bloomSettings.intensity
                settings.postEffects.bloom.blurRadius = bloomSettings.blurRadius
                settings.postEffects.bloom.threshold = bloomSettings.threshold
                settings.postEffects.bloom.blendAmount = bloomSettings.blendAmount
                scheduleProcessing()
            }
        }
    }

    /// Phosphor mask settings for CRT Royale simulation
    public var phosphorMaskSettings: PhosphorMaskSettings = PhosphorMaskSettings() {
        didSet {
            if phosphorMaskSettings != oldValue {
                // Sync with post-effects phosphor mask settings
                settings.postEffects.phosphorMask.isEnabled = phosphorMaskSettings.isEnabled
                settings.postEffects.phosphorMask.intensity = phosphorMaskSettings.intensity
                settings.postEffects.phosphorMask.frequency = phosphorMaskSettings.frequency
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

    private func mapMainEffect(_ mainEffect: MainEffectMode) -> EffectMode {
        switch mainEffect {
        case .dither:
            return .dither
        case .ascii:
            return .ascii
        case .glitch:
            return .glitch
        case .bayerDither:
            return .bayerDither
        case .original, .vhs:
            return .none
        }
    }

    private func mapEffectMode(_ effectMode: EffectMode) -> MainEffectMode {
        switch effectMode {
        case .dither:
            return .dither
        case .ascii:
            return .ascii
        case .glitch:
            return .glitch
        case .bayerDither:
            return .bayerDither
        case .none:
            return .original
        }
    }

    public func setDitherStyle(_ style: DitherStyle) {
        let method: DitherMethod
        switch style {
        case .bayer: method = .bayer
        }
        settings.ditherMethod = method
        settings.ditherSettings.method = method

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

    // MARK: - Computed Properties for Current Styles

    public var currentDitherStyle: DitherStyle {
        switch settings.ditherSettings.method {
        case .bayer: return .bayer
        default: return .bayer
        }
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
        settings.postEffects.lumaBreathingEnabled ||
        settings.postEffects.crt.isEnabled ||
        settings.postEffects.scanlines.isEnabled ||
        settings.postEffects.grain.isEnabled ||
        (settings.mainEffect == .glitch && settings.glitchSettings.hasActiveEffects) ||
        settings.generativeSettings.source != .none
    }

    /// True when Bayer dithering requires animation (currently none)
    public var requiresBayerAnimation: Bool {
        // For ordinary Bayer Dithering, animation is not needed
        return false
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

    public var isPaletteSupported: Bool {
        switch effectMode {
        case .dither, .bayerDither: return true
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

    // MARK: - CRT Tab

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

    // MARK: - Image State

    public var sourceImageData: Data?
    public var sourceImagePreview: UIImage?
    public var processedImage: UIImage?
    public var isProcessing: Bool = false
    public var alertMessage: String?

    // MARK: - Private State

    private var processingTask: Task<Void, Never>?
    private var pendingProcessing: Bool = false
    private var currentImageGeneration: UInt64 = 0
    private var currentProcessingRequestID: UInt64 = 0
    private var lastProcessedSettings: ProcessingSettings?

    // MARK: - Initialization

    public init() {}

    // MARK: - Image Loading

    public func loadImage(data: Data) {
        currentImageGeneration += 1
        let generation = currentImageGeneration

        sourceImageData = data
        processingTask?.cancel()
        processingTask = nil
        pendingProcessing = false

        Task(priority: .userInitiated) {
            let image = await Task(priority: .userInitiated) {
                UIImage(data: data)
            }.value

            await MainActor.run {
                guard generation == self.currentImageGeneration else { return }

                if let image = image {
                    self.sourceImagePreview = image.normalized()
                    self.processedImage = nil
                    self.scheduleProcessing()
                } else {
                    self.alertMessage = "Failed to load image"
                }
            }
        }
    }

    public func loadImage(_ image: UIImage) {
        let normalizedImage = image.normalized()
        if let data = normalizedImage.jpegData(compressionQuality: 1.0) {
            loadImage(data: data)
        } else {
            sourceImagePreview = normalizedImage
            scheduleProcessing()
        }
    }

    // MARK: - Processing

    /// Processing debounce interval in nanoseconds (250ms)
    /// Increased from 200ms to reduce rate limiting messages during rapid slider drags
    private static let processingDebounceNs: UInt64 = 250_000_000

    public func scheduleProcessing() {
        let currentSettings = previewSettings
        if processedImage != nil, !shouldProcessImage(newSettings: currentSettings) {
            return
        }

        pendingProcessing = true

        #if DEBUG
        let scheduleSignpostID = OSSignpostID(log: processingLog)
        os_signpost(.begin, log: processingLog, name: "ScheduleProcessing", signpostID: scheduleSignpostID)
        #endif

        processingTask?.cancel()
        processingTask = Task { @MainActor in
            #if DEBUG
            defer {
                os_signpost(.end, log: processingLog, name: "ScheduleProcessing", signpostID: scheduleSignpostID)
            }
            #endif

            try? await Task.sleep(nanoseconds: Self.processingDebounceNs)

            guard !Task.isCancelled && pendingProcessing else { return }
            pendingProcessing = false

            let debouncedSettings = previewSettings
            let shouldProcess = processedImage == nil || shouldProcessImage(newSettings: debouncedSettings)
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
        }
    }

    private func buildProcessingSettings(exportTime: Float? = nil) -> ProcessingSettings {
        // Create a copy of current settings and set exportTime if provided
        var processingSettings = settings
        processingSettings.bayerDitherSettings = bayerDitherSettings
        if let exportTime = exportTime {
            processingSettings.exportTime = exportTime
        }
        return processingSettings
    }

    public var previewSettings: ProcessingSettings {
        var preview = buildProcessingSettings(
            exportTime: requiresAnimation ? GlobalEffectClock.current().timeFloat : nil
        )
        // Avoid double-applying time-based effects when SwiftUI preview handles them.
        if requiresAnimation {
            preview.postEffects.lumaBreathingEnabled = false
            preview.postEffects.crt.isEnabled = false
        }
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
        // Time-based preview effects are handled in SwiftUI, not GPU preview.
        normalized.exportTime = nil
        normalized.postEffects.lumaBreathingEnabled = false
        normalized.postEffects.lumaBreathingIntensity = 0
        normalized.postEffects.lumaBreathingSpeed = 0
        normalized.postEffects.lumaBreathingThreshold = 0
        normalized.postEffects.crt.isEnabled = false
        normalized.postEffects.crt.intensity = 0
        normalized.postEffects.scanlines.isEnabled = false
        normalized.postEffects.scanlines.intensity = 0
        normalized.postEffects.grain.isEnabled = false
        normalized.postEffects.grain.amount = 0
        normalized.postEffects.vignette.isEnabled = false
        normalized.postEffects.vignette.intensity = 0
        return normalized
    }

    private func processImage() async {
        guard let preview = sourceImagePreview else { return }

        currentProcessingRequestID &+= 1
        let requestID = currentProcessingRequestID
        isProcessing = true
        defer {
            if requestID == currentProcessingRequestID {
                isProcessing = false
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
            print("[EditorStore] Processing: \(effectMode), Dither: \(settings.ditherSettings.method), Palette: \(selectedPalette.rawValue)")
        }
        #endif

        do {
            let result = try await processor.process(image: preview, settings: settings, depthData: nil)
            if requestID == currentProcessingRequestID {
                processedImage = result
                lastProcessedSettings = settings
            }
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

    public func setCRTAmount(_ value: Float) {
        let clampedValue = min(100, max(0, value))
        settings.scanIntensity = Double(clampedValue) / 100.0
        if clampedValue > 0 {
            settings.postEffects.crt.isEnabled = true
            settings.postEffects.crt.intensity = Float(clampedValue) / 100.0
            settings.postEffects.scanlines.isEnabled = true
            settings.postEffects.scanlines.intensity = Float(clampedValue) / 100.0
        } else {
            settings.postEffects.crt.isEnabled = false
            settings.postEffects.scanlines.isEnabled = false
        }
        scheduleProcessing()
    }

    public func setCRTShaderType(_ type: CRTShaderType) {
        settings.shader = type == .megaBezel ? .megaBezel : .crtRoyale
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

    public func resetAllSettings() {
        settings = ProcessingSettings.default(palettes: defaultPalettes)
        scheduleProcessing()
    }

    // MARK: - Load from EditSession
    // NOTE: loadFromEditSession removed - EditSession is defined in main app, not available to package

    // MARK: - Export/Save

    public func saveImage() {
        guard let preview = sourceImagePreview else { return }

        Task { @MainActor in
            isProcessing = true
            defer { isProcessing = false }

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

            UIImageWriteToSavedPhotosAlbum(imageToSave, nil, nil, nil)
            alertMessage = "Image saved to gallery!"
        }
    }
}