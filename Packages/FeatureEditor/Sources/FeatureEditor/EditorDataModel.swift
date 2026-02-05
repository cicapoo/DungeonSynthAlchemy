import Foundation
import SwiftUI
import ImageProcessing
import Combine

@MainActor
@Observable
public final class EditorDataModel {
    // MARK: - Image State
    public var sourceImage: UIImage?
    public var processedImage: UIImage?
    public var isProcessing: Bool = false

    // MARK: - Settings
    public var settings: ProcessingSettings

    // MARK: - Computed Properties for UI Compatibility
    public var settingsComputed: ProcessingSettings {
        get { settings }
        set { settings = newValue }
    }

    public var bloomSettings: BloomSettings {
        get { settings.postEffects.bloom }
        set {
            settings.postEffects.bloom = newValue
            scheduleProcessing()
        }
    }

    // MARK: - Private State
    private var processor: ImageProcessor?
    private var processingTask: Task<Void, Never>?

    // MARK: - Initialization
    public init() {
        self.settings = ProcessingSettings.default(palettes: defaultPalettes)
        self.processor = ImageProcessor()
    }

    // MARK: - Public Settings API
    public func setMainEffect(_ mode: MainEffectMode) {
        settings = settings.with(\.mainEffect, mode)
        scheduleProcessing()
    }

    // v4.8.0: Unified dithering - all uses Bayer ordered dithering
    public func setDitherStyle(_ style: DitherMethod) {
        // Style selection is no longer needed - all dithering uses Bayer
        scheduleProcessing()
    }

    // v4.8.0: Updated to use strength instead of threshold
    public func setDitherPointSize(_ size: Float) {
        settings = settings.with(\.ditherSettings, settings.ditherSettings.with(\.strength, size))
        scheduleProcessing()
    }

    public func setColorPalette(_ name: String) {
        if let palette = defaultPalettes.first(where: { $0.name == name }) {
            settings = settings.with(\.palette, palette)
            scheduleProcessing()
        }
    }

    // MARK: - Image Loading
    public func loadImage(_ image: UIImage) {
        let maxSize: CGFloat = 2048
        let scaledImage = image.scaled(to: maxSize)
        self.sourceImage = scaledImage
        self.processedImage = nil
        scheduleProcessing()
    }

    // MARK: - Processing
    public func scheduleProcessing() {
        processingTask?.cancel()
        processingTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 150_000_000) // 150ms debounce

            guard !Task.isCancelled else { return }
            await processImage()
        }
    }

    private func processImage() async {
        guard let sourceImage = sourceImage, let processor = processor else { return }

        isProcessing = true

        do {
            let result = try await processor.process(
                image: sourceImage,
                settings: settings,
                depthData: nil
            )
            processedImage = result
        } catch {
            print("[EditorDataModel] Processing error: \(error)")
            processedImage = sourceImage // Fallback
        }

        isProcessing = false
    }

    // MARK: - Load from EditSession
    // NOTE: loadFromEditSession removed - EditSession is defined in main app, not available to package
}

@MainActor
@Observable
public final class EditorUIState {
    public var scale: CGFloat = 1.0
    public var canvasOffset: CGSize = .zero
    public var lastScale: CGFloat = 1.0
    public var lastDragTranslation: CGSize = .zero
    public var orientation: UIDeviceOrientation = .portrait
    public var activeToolPanel: ToolPanel?
    public var isToolbarVisible: Bool = true
    public var isToolbarExpanded: Bool = true
    public var uiComplexity: UIComplexity = .adaptive

    private nonisolated(unsafe) var orientationMonitor: AnyCancellable?

    public init() {
        setupOrientationMonitor()
    }

    deinit {
        orientationMonitor?.cancel()
    }

    private func setupOrientationMonitor() {
        orientationMonitor = NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)
            .sink { [weak self] _ in
                self?.orientation = UIDevice.current.orientation
            }
    }

    public func setupGestures() {
        // Setup gestures here
    }

    public func handleDragGesture(value: DragGesture.Value, geometry: GeometryProxy) {
        let translation = value.translation
        let maxX = (geometry.size.width * (scale - 1)) / 2
        let maxY = (geometry.size.height * (scale - 1)) / 2
        let newOffset = CGSize(
            width: canvasOffset.width + translation.width - lastDragTranslation.width,
            height: canvasOffset.height + translation.height - lastDragTranslation.height
        )

        canvasOffset = CGSize(
            width: max(-maxX, min(maxX, newOffset.width)),
            height: max(-maxY, min(maxY, newOffset.height))
        )

        lastDragTranslation = translation
    }

    public func resetCanvas() {
        scale = 1.0
        lastScale = 1.0
        canvasOffset = .zero
        lastDragTranslation = .zero
    }
}

public enum ToolPanel: String, CaseIterable, Identifiable {
    case none = "None"
    case effects = "Effects"
    case adjust = "Adjust"
    case scanlines = "Scanlines"
    case luma = "Luma"

    public var id: Self { self }
    public var displayName: String {
        switch self {
        case .none: return "None"
        case .effects: return "Effects"
        case .adjust: return "Adjust"
        case .scanlines: return "Scanlines"
        case .luma: return "Luma"
        }
    }

    public func isVisible(for mode: MainEffectMode) -> Bool {
        switch self {
        case .none: return false
        case .effects: return true
        case .adjust: return true
        case .scanlines: return mode == .dither || mode == .ascii
        case .luma: return mode == .dither
        }
    }
}

public enum UIComplexity: String, CaseIterable, Identifiable {
    case beginner = "Beginner"
    case advanced = "Advanced"
    case expert = "Expert"
    case adaptive = "Adaptive"

    public var id: Self { self }
    public var displayName: String {
        switch self {
        case .beginner: return "Beginner"
        case .advanced: return "Advanced"
        case .expert: return "Expert"
        case .adaptive: return "Adaptive"
        }
    }
}

// MARK: - ProcessingSettings Extensions
extension ProcessingSettings {
    func with<T>(_ keyPath: WritableKeyPath<ProcessingSettings, T>, _ value: T) -> ProcessingSettings {
        var copy = self
        copy[keyPath: keyPath] = value
        return copy
    }
}

extension DitherSettings {
    func with<T>(_ keyPath: WritableKeyPath<DitherSettings, T>, _ value: T) -> DitherSettings {
        var copy = self
        copy[keyPath: keyPath] = value
        return copy
    }
}

// MARK: - UIImage Extensions
extension UIImage {
    func scaled(to maxDimension: CGFloat) -> UIImage {
        let scale = maxDimension / max(size.width, size.height)
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)

        UIGraphicsBeginImageContextWithOptions(newSize, false, scale)
        draw(in: CGRect(origin: .zero, size: newSize))
        defer { UIGraphicsEndImageContext() }
        return UIGraphicsGetImageFromCurrentImageContext() ?? self
    }
}
