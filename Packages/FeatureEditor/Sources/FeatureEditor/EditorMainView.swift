// EditorMainView.swift
// Dungeon Synth Alchemy - Main Editor Screen
//
// Professional photo editor layout referencing iOS Photos edit mode
// ZStack with black background, centered image, bottom controls
//
// Swift 6 / iOS 17+ / SwiftUI
//
// Created: January 15, 2026

import AVKit
import SwiftUI
import UIKit

// MARK: - Alert Item for Better UI Integration

private struct AlertItem: Identifiable {
    let id = UUID()
    let message: String
}

// MARK: - Static Theme Colors (Performance)
// Pre-computed to avoid hex parsing per frame

private enum EditorTheme {
    static let background = Color(red: 11/255, green: 11/255, blue: 12/255)
    static let topBar = Color(red: 18/255, green: 18/255, blue: 20/255)
    static let panel = Color(red: 24/255, green: 24/255, blue: 27/255)
    static let separator = Color.white.opacity(0.08)
    static let primaryText = Color.white
    static let secondaryText = Color.white.opacity(0.6)
    static let accent = Color(red: 226/255, green: 63/255, blue: 63/255)
    static let processingOverlay = Color.black.opacity(0.7)
}

// MARK: - Main Editor View

public struct EditorMainView: View {
    @Bindable var store: EditorStore
    var onDismiss: (() -> Void)?
    
    // Gesture state
    @State private var lastScale: CGFloat = 1.0
    @State private var lastOffset: CGSize = .zero
    @State private var isDragging: Bool = false
    
    // Constants
    private let minScale: CGFloat = 0.5
    private let maxScale: CGFloat = 4.0
    
    public init(store: EditorStore, onDismiss: (() -> Void)? = nil) {
        self.store = store
        self.onDismiss = onDismiss
    }
    
    public var body: some View {
        GeometryReader { geometry in
            let safeAreaInsets = geometry.safeAreaInsets
            
            ZStack {
                // Dark background for the editor canvas
                EditorTheme.background.ignoresSafeArea()
                
                VStack(spacing: 0) {
                // Top Bar
                topBar

                // Image Preview Area
                imagePreviewArea
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Bottom Controls
                EditorToolbar(store: store)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            
                // Processing Overlay
                if store.isProcessing {
                    processingOverlay
                }
            }
            .padding(EdgeInsets(
                top: safeAreaInsets.top,
                leading: safeAreaInsets.leading,
                bottom: max(safeAreaInsets.bottom, 8),
                trailing: safeAreaInsets.trailing
            ))
        }
        .onAppear {
            lastOffset = store.canvasOffset
        }
        .alert(item: Binding(
            get: { store.alertMessage != nil ? AlertItem(message: store.alertMessage!) : nil },
            set: { if $0 == nil { store.alertMessage = nil } }
        )) { alertItem in
            Alert(
                title: Text("Error"),
                message: Text(alertItem.message),
                dismissButton: .default(Text("OK"))
            )
        }
    }
    
    // MARK: - Top Bar
    
    private var topBar: some View {
        HStack {
            HStack(spacing: 16) {
                Button {
                    onDismiss?()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(EditorTheme.primaryText)
                        .frame(width: 32, height: 32)
                }
                .accessibilityLabel("Back")
                .accessibilityHint("Returns to gallery view")

                Button {
                    store.resetAllSettings()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(EditorTheme.primaryText)
                        .frame(width: 32, height: 32)
                }
                .accessibilityLabel("Reset")
                .accessibilityHint("Resets all editing settings to default")
            }
            
            Spacer()
            
            HStack(spacing: 16) {
                Button {} label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(EditorTheme.primaryText.opacity(0.6))
                        .frame(width: 32, height: 32)
                }
                .disabled(true)
                .accessibilityLabel("More")

                Button {
                    store.saveImage()
                    if !store.isVideo {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            onDismiss?()
                        }
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(EditorTheme.primaryText)
                        .frame(width: 32, height: 32)
                }
                .accessibilityLabel("Save and Share")
                .accessibilityHint("Saves the edited image and opens share menu")
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 48)
        .background(EditorTheme.topBar.opacity(0.98))
        .overlay(
            Rectangle()
                .fill(EditorTheme.separator)
                .frame(height: 0.5),
            alignment: .bottom
        )
    }
    
    // MARK: - Image Preview Area

    private var imagePreviewArea: some View {
        GeometryReader { geometry in
            ZStack {
                // Background
                EditorTheme.background

                // Image or Placeholder
                if store.isVideo {
                    videoPreviewView(geometry: geometry)
                        .frame(width: geometry.size.width, height: geometry.size.height)
                } else if let image = store.processedImage ?? store.sourceImagePreview {
                    previewImageView(
                        image: image,
                        geometry: geometry
                    )
                    .frame(width: geometry.size.width, height: geometry.size.height)
                } else {
                    placeholderView
                }
            }
        }
    }

    @ViewBuilder
    private func videoPreviewView(geometry: GeometryProxy) -> some View {
        if let processed = store.processedImage {
            previewImageView(
                image: processed,
                geometry: geometry
            )
        } else if let player = store.videoPlayer {
            VideoPlayer(player: player)
                .aspectRatio(contentMode: .fit)
                .onAppear {
                    player.play()
                }
                .onDisappear {
                    player.pause()
                }
        } else if let preview = store.sourceVideoPreviewImage {
            Image(uiImage: preview)
                .resizable()
                .aspectRatio(contentMode: .fit)
        } else {
            placeholderView
        }
    }

    @ViewBuilder
    private func previewImageView(image: UIImage, geometry: GeometryProxy) -> some View {
        if store.requiresAnimation {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { context in
                effectImageView(
                    image: image,
                    geometry: geometry,
                    clock: GlobalEffectClock(context: context)
                )
            }
        } else {
            effectImageView(
                image: image,
                geometry: geometry,
                clock: .zero
            )
        }
    }

    private func effectImageView(
        image: UIImage,
        geometry: GeometryProxy,
        clock: GlobalEffectClock
    ) -> some View {
        let useShaderPass = store.settings.requiresShaderPass
        return Image(uiImage: image)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .lumaBreathing(
                clock: clock,
                intensity: store.lumaIntensity,
                speed: store.lumaSpeed,
                threshold: store.lumaThreshold,
                isEnabled: store.lumaEnabled
            )
            // GPU post-effects are handled by ImageProcessor
            .filmGrain(
                clock: clock,
                amount: store.settings.postEffects.grain.amount,
                isEnabled: store.settings.postEffects.grain.isEnabled && !useShaderPass
            )
            .vignetteEffect(
                intensity: store.settings.postEffects.vignette.intensity,
                size: geometry.size,
                isEnabled: store.settings.postEffects.vignette.isEnabled && !useShaderPass
            )
            .scaleEffect(store.canvasScale)
            .offset(store.canvasOffset)
            .gesture(magnificationGesture)
            .gesture(dragGesture)
            .onTapGesture(count: 2) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    store.canvasScale = 1.0
                    store.canvasOffset = .zero
                    lastOffset = .zero
                }
            }
    }
    
    // MARK: - Placeholder
    
    private var placeholderView: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo")
                .font(.system(size: 48, weight: .thin))
                .foregroundColor(EditorTheme.secondaryText)
            
            Text("No Image Selected")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(EditorTheme.secondaryText)
        }
    }
    
    // MARK: - Processing Overlay
    
    private var processingOverlay: some View {
        ZStack {
            Color.black.opacity(0.6)
                .ignoresSafeArea()
            
            VStack(spacing: 16) {
                if let progress = store.processingProgress {
                    ProgressView(value: progress)
                        .progressViewStyle(.linear)
                        .tint(EditorTheme.primaryText)
                        .frame(width: 220)
                } else {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(EditorTheme.primaryText)
                        .scaleEffect(1.2)
                }
                
                Text(store.processingMessage)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(EditorTheme.primaryText)
            }
            .padding(24)
            .background(EditorTheme.panel)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }
    
    // MARK: - Gestures
    
    private var magnificationGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                let delta = value / lastScale
                lastScale = value
                store.canvasScale = min(maxScale, max(minScale, store.canvasScale * delta))
            }
            .onEnded { _ in
                lastScale = 1.0
            }
    }
    
    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                if !isDragging {
                    lastOffset = store.canvasOffset
                    isDragging = true
                }
                store.canvasOffset = CGSize(
                    width: lastOffset.width + value.translation.width,
                    height: lastOffset.height + value.translation.height
                )
            }
            .onEnded { _ in
                lastOffset = store.canvasOffset
                isDragging = false
            }
    }
}

// MARK: - Preview

#Preview("Editor Main View") {
    EditorMainView(store: EditorStore())
        .preferredColorScheme(.dark)
}

#Preview("Editor with Sample Image") {
    let store = EditorStore()
    
    // Create a sample gradient image
    let renderer = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 600))
    let sampleImage = renderer.image { ctx in
        let colors = [UIColor.systemPurple.cgColor, UIColor.systemBlue.cgColor]
        let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: colors as CFArray,
            locations: [0, 1]
        )!
        ctx.cgContext.drawLinearGradient(
            gradient,
            start: .zero,
            end: CGPoint(x: 0, y: 600),
            options: []
        )
    }
    store.sourceImagePreview = sampleImage
    store.processedImage = sampleImage
    
    return EditorMainView(store: store)
        .preferredColorScheme(.dark)
}
