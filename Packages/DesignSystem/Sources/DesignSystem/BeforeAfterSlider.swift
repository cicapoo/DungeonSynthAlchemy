// BeforeAfterSlider.swift
// iOS 26 Before/After Comparison Slider
//
// Professional comparison slider for photo/video editors:
// - Vertical divider with drag handle
// - Split-screen preview (before/after)
// - Smooth gesture handling
// - Haptic feedback at 50% position
// - Magnetic snap to center
// - Label overlays
//
// Created: February 5, 2026

import SwiftUI

#if os(iOS)
import UIKit
#endif

// MARK: - Before/After Slider

@available(iOS 17.0, *)
public struct BeforeAfterSlider: View {
    let beforeImage: UIImage
    let afterImage: UIImage
    let showLabels: Bool
    let magneticSnap: Bool
    
    @State private var sliderPosition: CGFloat = 0.5
    @GestureState private var isDragging = false
    @State private var hasPlayedCenterHaptic = false
    
    public init(
        before: UIImage,
        after: UIImage,
        showLabels: Bool = true,
        magneticSnap: Bool = true
    ) {
        self.beforeImage = before
        self.afterImage = after
        self.showLabels = showLabels
        self.magneticSnap = magneticSnap
    }
    
    public var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            let dividerX = width * sliderPosition
            
            ZStack {
                // After Image (full width)
                Image(uiImage: afterImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: width, height: height)
                
                // Before Image (clipped by slider position)
                Image(uiImage: beforeImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: width, height: height)
                    .mask(
                        Rectangle()
                            .frame(width: dividerX)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    )
                
                // Labels
                if showLabels {
                    labelOverlays(width: width)
                }
                
                // Divider line
                dividerLine(x: dividerX, height: height)
                
                // Drag handle
                dragHandle(x: dividerX, height: height)
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($isDragging) { _, state, _ in
                        state = true
                    }
                    .onChanged { value in
                        updateSliderPosition(
                            translation: value.location.x,
                            width: width
                        )
                    }
                    .onEnded { _ in
                        if magneticSnap {
                            snapToCenterIfNeeded()
                        }
                    }
            )
        }
        .accessibilityLabel("Before and After comparison")
        .accessibilityValue("Slider at \(Int(sliderPosition * 100))%")
        .accessibilityHint("Drag to reveal before and after images")
    }
    
    // MARK: - Subviews
    
    @ViewBuilder
    private func labelOverlays(width: CGFloat) -> some View {
        HStack {
            Text("BEFORE")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.6))
                )
                .padding(.leading, 16)
                .opacity(sliderPosition > 0.15 ? 1 : 0)
            
            Spacer()
            
            Text("AFTER")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.6))
                )
                .padding(.trailing, 16)
                .opacity(sliderPosition < 0.85 ? 1 : 0)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, 16)
    }
    
    @ViewBuilder
    private func dividerLine(x: CGFloat, height: CGFloat) -> some View {
        Rectangle()
            .fill(Color.white)
            .frame(width: 2, height: height)
            .position(x: x, y: height / 2)
            .shadow(color: .black.opacity(0.5), radius: 2, x: 0, y: 0)
    }
    
    @ViewBuilder
    private func dragHandle(x: CGFloat, height: CGFloat) -> some View {
        ZStack {
            // Handle background
            Circle()
                .fill(Color.white)
                .frame(width: 60, height: 60)
                .shadow(color: .black.opacity(0.3), radius: 8, x: 0, y: 2)
            
            // Arrows
            HStack(spacing: 4) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .bold))
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
            }
            .foregroundColor(.black.opacity(0.8))
        }
        .scaleEffect(isDragging ? 1.2 : 1.0)
        .position(x: x, y: height / 2)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isDragging)
    }
    
    // MARK: - Gesture Handling
    
    private func updateSliderPosition(translation: CGFloat, width: CGFloat) {
        let newPosition = translation / width
        sliderPosition = min(max(newPosition, 0), 1)
        
        // Haptic feedback at center
        if abs(sliderPosition - 0.5) < 0.02 && !hasPlayedCenterHaptic {
            #if os(iOS)
            let generator = UIImpactFeedbackGenerator(style: .medium)
            generator.impactOccurred()
            #endif
            hasPlayedCenterHaptic = true
        } else if abs(sliderPosition - 0.5) > 0.05 {
            hasPlayedCenterHaptic = false
        }
    }
    
    private func snapToCenterIfNeeded() {
        if abs(sliderPosition - 0.5) < 0.1 {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                sliderPosition = 0.5
            }
        }
    }
}

// MARK: - Preview

#Preview {
    BeforeAfterSlider(
        before: UIImage(systemName: "photo")!,
        after: UIImage(systemName: "photo.fill")!
    )
    .frame(height: 400)
    .background(Color.black)
}
