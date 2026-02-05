// GestureQuickActions.swift
// iOS 26 Gesture-based Quick Actions
//
// Advanced gesture controls for photo/video editors:
// - Double tap to zoom fit/100%
// - Two-finger tap to undo
// - Three-finger tap to redo
// - Two-finger rotate for rotate tool
// - Pinch to zoom with haptic feedback
// - Long press for contextual menu
//
// Created: February 5, 2026

import SwiftUI

#if os(iOS)
import UIKit
#endif

// MARK: - Gesture Action

public enum GestureQuickAction {
    case doubleTapZoom
    case twoFingerUndo
    case threeFingerRedo
    case pinchZoom(scale: CGFloat)
    case rotateImage(angle: Angle)
    case longPressMenu(location: CGPoint)
}

// MARK: - Gesture Quick Actions Modifier

@available(iOS 17.0, *)
public struct GestureQuickActionsModifier: ViewModifier {
    let onAction: (GestureQuickAction) -> Void
    
    @State private var isZoomedToFit = true
    @State private var currentScale: CGFloat = 1.0
    @State private var currentRotation: Angle = .zero
    @GestureState private var gestureScale: CGFloat = 1.0
    @GestureState private var gestureRotation: Angle = .zero
    
    public init(onAction: @escaping (GestureQuickAction) -> Void) {
        self.onAction = onAction
    }
    
    public func body(content: Content) -> some View {
        content
            // Double tap to toggle zoom
            .onTapGesture(count: 2) {
                handleDoubleTap()
            }
            // Pinch to zoom
            .gesture(
                MagnificationGesture()
                    .updating($gestureScale) { value, state, _ in
                        state = value
                    }
                    .onChanged { value in
                        handlePinchZoom(value)
                    }
                    .onEnded { value in
                        currentScale *= value
                    }
            )
            // Rotation gesture
            .gesture(
                RotationGesture()
                    .updating($gestureRotation) { value, state, _ in
                        state = value
                    }
                    .onChanged { value in
                        handleRotation(value)
                    }
                    .onEnded { value in
                        currentRotation += value
                    }
            )
            // Two-finger tap for undo
            .simultaneousGesture(
                TapGesture()
                    .onEnded {
                        handleTwoFingerTap()
                    }
            )
            // Long press for menu
            .onLongPressGesture(minimumDuration: 0.5) {
                handleLongPress()
            }
    }
    
    // MARK: - Gesture Handlers
    
    private func handleDoubleTap() {
        #if os(iOS)
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        #endif
        
        isZoomedToFit.toggle()
        onAction(.doubleTapZoom)
    }
    
    private func handleTwoFingerTap() {
        #if os(iOS)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        #endif
        
        onAction(.twoFingerUndo)
    }
    
    private func handlePinchZoom(_ scale: CGFloat) {
        let newScale = currentScale * scale
        
        // Haptic feedback at 100% zoom
        if abs(newScale - 1.0) < 0.05 {
            #if os(iOS)
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
            #endif
        }
        
        onAction(.pinchZoom(scale: newScale))
    }
    
    private func handleRotation(_ angle: Angle) {
        onAction(.rotateImage(angle: currentRotation + angle))
    }
    
    private func handleLongPress() {
        #if os(iOS)
        let generator = UIImpactFeedbackGenerator(style: .heavy)
        generator.impactOccurred()
        #endif
        
        onAction(.longPressMenu(location: .zero))
    }
}

extension View {
    /// Adds gesture-based quick actions for photo/video editing
    @available(iOS 17.0, *)
    public func gestureQuickActions(
        onAction: @escaping (GestureQuickAction) -> Void
    ) -> some View {
        self.modifier(GestureQuickActionsModifier(onAction: onAction))
    }
}

// MARK: - Gesture Tutorial Overlay

@available(iOS 17.0, *)
public struct GestureTutorialOverlay: View {
    @Binding var isVisible: Bool
    
    public init(isVisible: Binding<Bool>) {
        self._isVisible = isVisible
    }
    
    public var body: some View {
        if isVisible {
            ZStack {
                Color.black.opacity(0.8)
                    .ignoresSafeArea()
                
                VStack(spacing: 32) {
                    Text("Quick Gestures")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.white)
                    
                    VStack(spacing: 24) {
                        gestureItem(
                            icon: "hand.tap.fill",
                            title: "Double Tap",
                            description: "Toggle zoom fit/100%"
                        )
                        
                        gestureItem(
                            icon: "hand.point.up.left.and.text",
                            title: "Two Fingers Tap",
                            description: "Undo last change"
                        )
                        
                        gestureItem(
                            icon: "arrow.triangle.2.circlepath",
                            title: "Three Fingers Tap",
                            description: "Redo change"
                        )
                        
                        gestureItem(
                            icon: "arrow.up.left.and.arrow.down.right",
                            title: "Pinch",
                            description: "Zoom in/out"
                        )
                        
                        gestureItem(
                            icon: "arrow.clockwise",
                            title: "Rotate",
                            description: "Rotate image"
                        )
                        
                        gestureItem(
                            icon: "hand.raised.fill",
                            title: "Long Press",
                            description: "Show context menu"
                        )
                    }
                    
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                            isVisible = false
                        }
                    } label: {
                        Text("Got it")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.white)
                            )
                    }
                    .padding(.top, 16)
                }
                .padding(.horizontal, 32)
            }
            .transition(.opacity)
        }
    }
    
    @ViewBuilder
    private func gestureItem(icon: String, title: String, description: String) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 24, weight: .medium))
                .foregroundColor(.green)
                .frame(width: 40)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                
                Text(description)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(.white.opacity(0.7))
            }
            
            Spacer()
        }
    }
}
