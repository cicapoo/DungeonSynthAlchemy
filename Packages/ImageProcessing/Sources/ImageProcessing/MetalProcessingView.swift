import MetalKit
import SwiftUI
import UIKit

struct MetalProcessingView: UIViewRepresentable {
    @Binding var mediaSelection: MediaSelection?
    var settings: ProcessingSettings
    var thermalState: ProcessInfo.ThermalState
    var scenePhase: ScenePhase
    var onPerformanceUpdate: ((Double, Int) -> Void)? = nil
    @Binding var debugCapture: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero)
        guard let renderer = MetalRenderer(mtkView: view) else {
            return view
        }
        context.coordinator.renderer = renderer
        renderer.updateSettings(settings)
        renderer.updateThermalState(thermalState)
        applyMediaSelection(renderer, coordinator: context.coordinator)
        view.delegate = renderer
        renderer.configureFrameRate(for: view)
        renderer.performanceCallback = onPerformanceUpdate
        if debugCapture {
            renderer.startDebugCapture()
        } else {
            renderer.stopDebugCapture()
        }
        switch scenePhase {
        case .active:
            renderer.resumeRendering(in: view)
        case .background, .inactive:
            renderer.pauseRendering(in: view)
            renderer.releaseTransientResources()
        @unknown default:
            renderer.pauseRendering(in: view)
            renderer.releaseTransientResources()
        }
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {
        guard let renderer = context.coordinator.renderer else { return }
        renderer.updateSettings(settings)
        renderer.updateThermalState(thermalState)
        applyMediaSelection(renderer, coordinator: context.coordinator)
        renderer.configureFrameRate(for: view)
        renderer.performanceCallback = onPerformanceUpdate
        if debugCapture {
            renderer.startDebugCapture()
        } else {
            renderer.stopDebugCapture()
        }
        switch scenePhase {
        case .active:
            renderer.resumeRendering(in: view)
        case .background, .inactive:
            renderer.pauseRendering(in: view)
            renderer.releaseTransientResources()
        @unknown default:
            renderer.pauseRendering(in: view)
            renderer.releaseTransientResources()
        }
    }

    private func applyMediaSelection(_ renderer: MetalRenderer, coordinator: Coordinator) {
        guard coordinator.lastSelection != mediaSelection else { return }
        coordinator.lastSelection = mediaSelection
        switch mediaSelection {
        case .image(let imageData):
            let image = UIImage(data: imageData)
            renderer.setImage(image)
            renderer.setVideoURL(nil)
        case .video(let url):
            renderer.setImage(nil)
            renderer.setVideoURL(url)
        case .none:
            renderer.setImage(nil)
            renderer.setVideoURL(nil)
        }
    }

    final class Coordinator {
        var renderer: MetalRenderer?
        var lastSelection: MediaSelection?
    }
}
