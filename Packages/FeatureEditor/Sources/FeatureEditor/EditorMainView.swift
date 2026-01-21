// EditorMainView.swift
// Dungeon Synth Alchemy - Main Editor Screen
//
// Professional photo editor layout referencing iOS Photos edit mode
// ZStack with black background, centered image, bottom controls
//
// Swift 6 / iOS 17+ / SwiftUI
//
// Created: January 15, 2026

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
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    
    // Constants
    private let minScale: CGFloat = 0.5
    private let maxScale: CGFloat = 4.0
    
    public init(store: EditorStore, onDismiss: (() -> Void)? = nil) {
        self.store = store
        self.onDismiss = onDismiss
    }
    
    public var body: some View {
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

                Button {
                    store.resetAllSettings()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(EditorTheme.primaryText)
                        .frame(width: 32, height: 32)
                }
                .accessibilityLabel("Undo")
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
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        onDismiss?()
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(EditorTheme.primaryText)
                        .frame(width: 32, height: 32)
                }
                .accessibilityLabel("Share")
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
                if let image = store.processedImage ?? store.sourceImagePreview {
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
        Image(uiImage: image)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .lumaBreathing(
                clock: clock,
                intensity: store.lumaIntensity,
                speed: store.lumaSpeed,
                threshold: store.lumaThreshold,
                isEnabled: store.lumaEnabled
            )
            .crtScanlines(
                clock: clock,
                intensity: store.settings.postEffects.scanlines.intensity,
                isEnabled: store.settings.postEffects.scanlines.isEnabled ||
                    store.settings.postEffects.crt.isEnabled
            )
            .crtCurvature(
                amount: store.settings.postEffects.crt.intensity,
                size: geometry.size,
                isEnabled: store.settings.postEffects.crt.isEnabled
            )
            .filmGrain(
                clock: clock,
                amount: store.settings.postEffects.grain.amount,
                isEnabled: store.settings.postEffects.grain.isEnabled
            )
            .vignetteEffect(
                intensity: store.settings.postEffects.vignette.intensity,
                size: geometry.size,
                isEnabled: store.settings.postEffects.vignette.isEnabled
            )
            .scaleEffect(scale)
            .offset(offset)
            .gesture(magnificationGesture)
            .gesture(dragGesture)
            .onTapGesture(count: 2) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    scale = 1.0
                    offset = .zero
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
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(EditorTheme.primaryText)
                    .scaleEffect(1.2)
                
                Text("Processing...")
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
                scale = min(maxScale, max(minScale, scale * delta))
            }
            .onEnded { _ in
                lastScale = 1.0
            }
    }
    
    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                offset = CGSize(
                    width: lastOffset.width + value.translation.width,
                    height: lastOffset.height + value.translation.height
                )
            }
            .onEnded { _ in
                lastOffset = offset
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