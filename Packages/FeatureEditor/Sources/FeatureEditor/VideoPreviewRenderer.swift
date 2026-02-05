import AVFoundation
import ImageProcessing
import Metal
import QuartzCore
import UIKit

@MainActor
final class VideoPreviewRenderer {
    private let player: AVPlayer
    private let output: AVPlayerItemVideoOutput
    private let frameProcessor: FrameProcessor
    private let renderQueue = DispatchQueue(label: "VideoPreviewRenderer.render", qos: .userInitiated)
    private var displayLink: CADisplayLink?
    private var isProcessing = false
    private var lastRenderTime: CFTimeInterval = 0
    private var lastThermalCheck: CFTimeInterval = 0

    // MARK: - Adaptive Frame Rate Configuration

    /// Nominal target FPS under normal conditions
    private let nominalFPS: Double = 30
    /// Minimum FPS under thermal throttling
    private let minimumFPS: Double = 10
    /// How often to check thermal state (seconds)
    private let thermalCheckInterval: CFTimeInterval = 2.0
    /// Cached thermal multiplier (1.0 = full speed, lower = throttled)
    private var thermalMultiplier: Double = 1.0

    /// Current adaptive FPS based on thermal state and power mode
    private var currentTargetFPS: Double {
        let baseFPS = nominalFPS * thermalMultiplier
        // Apply low power mode reduction
        if ProcessInfo.processInfo.isLowPowerModeEnabled {
            return max(minimumFPS, baseFPS * 0.5)
        }
        return max(minimumFPS, baseFPS)
    }

    private let settingsProvider: (Double) -> ProcessingSettings
    private let onFrame: (UIImage) -> Void

    init?(
        player: AVPlayer,
        device: MTLDevice,
        settingsProvider: @escaping (Double) -> ProcessingSettings,
        onFrame: @escaping (UIImage) -> Void
    ) {
        guard let item = player.currentItem,
              let processor = FrameProcessor(device: device) else {
            return nil
        }

        self.player = player
        self.frameProcessor = processor
        self.settingsProvider = settingsProvider
        self.onFrame = onFrame

        let attributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: attributes)
        item.add(output)
        self.output = output
    }

    func start() {
        stop()
        lastRenderTime = 0
        isProcessing = false
        displayLink = CADisplayLink(target: self, selector: #selector(renderFrame))
        displayLink?.add(to: .main, forMode: .common)
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        isProcessing = false
    }

    @objc private func renderFrame() {
        let currentTime = CACurrentMediaTime()

        // Periodically update thermal multiplier
        if currentTime - lastThermalCheck > thermalCheckInterval {
            updateThermalMultiplier()
            lastThermalCheck = currentTime
        }

        let minFrameInterval = 1.0 / currentTargetFPS
        if currentTime - lastRenderTime < minFrameInterval {
            return
        }
        lastRenderTime = currentTime

        let itemTime = output.itemTime(forHostTime: currentTime)
        guard output.hasNewPixelBuffer(forItemTime: itemTime) else { return }

        var presentationTime = CMTime.zero
        guard let pixelBuffer = output.copyPixelBuffer(forItemTime: itemTime, itemTimeForDisplay: &presentationTime) else {
            return
        }

        if isProcessing { return }
        isProcessing = true

        let seconds = max(0, presentationTime.seconds)
        let settings = settingsProvider(seconds)

        renderQueue.async { [weak self] in
            guard let self else { return }
            let processed = autoreleasepool {
                self.frameProcessor.process(pixelBuffer: pixelBuffer, settings: settings)
            }
            DispatchQueue.main.async {
                if let processed {
                    self.onFrame(processed)
                }
                self.isProcessing = false
            }
        }
    }

    // MARK: - Thermal State Management

    /// Updates the thermal multiplier based on current device thermal state
    private func updateThermalMultiplier() {
        let thermal = ProcessInfo.processInfo.thermalState
        switch thermal {
        case .nominal:
            thermalMultiplier = 1.0      // 30 FPS
        case .fair:
            thermalMultiplier = 0.67     // ~20 FPS
        case .serious:
            thermalMultiplier = 0.5      // 15 FPS
        case .critical:
            thermalMultiplier = 0.33     // 10 FPS
        @unknown default:
            thermalMultiplier = 0.5      // Conservative default
        }
    }
}
