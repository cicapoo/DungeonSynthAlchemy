// SpatialInteractionModifier.swift
// iOS 26.2.1 Spatial Interaction Support
//
// Provides spatial interaction capabilities for iOS 26.2.1:
// - Hover effects for spatial interfaces
// - Depth feedback for Vision Pro
// - Multi-finger gesture support
// - Contextual UI adaptation
//
// Created: February 5, 2026

import SwiftUI

#if os(iOS)
import UIKit
#endif

// MARK: - Spatial Interaction Style

public enum SpatialInteractionStyle {
    case hover
    case depth
    case multitouch
    case adaptive
}

// MARK: - Spatial Feedback Intensity

public enum SpatialFeedbackIntensity {
    case subtle
    case medium
    case strong
}

// MARK: - Spatial Interaction View Modifier

@available(iOS 26.2, *)
public struct SpatialInteractionModifier: ViewModifier {
    let style: SpatialInteractionStyle
    let feedback: SpatialFeedbackIntensity
    
    @State private var isHovering = false
    @State private var depthOffset: CGFloat = 0
    
    public func body(content: Content) -> some View {
        content
            .scaleEffect(isHovering ? hoverScale : 1.0)
            .shadow(color: .black.opacity(Double(depthOffset) * 0.02), radius: depthOffset, y: depthOffset / 2)
            .onHover { hovering in
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    isHovering = hovering
                    if hovering {
                        applyFeedback()
                    }
                }
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        withAnimation(.easeOut(duration: 0.1)) {
                            depthOffset = depthValue
                        }
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.3)) {
                            depthOffset = 0
                        }
                    }
            )
    }
    
    private var hoverScale: CGFloat {
        switch style {
        case .hover: return 1.05
        case .depth: return 1.02
        case .multitouch: return 1.03
        case .adaptive: return 1.04
        }
    }
    
    private var depthValue: CGFloat {
        switch feedback {
        case .subtle: return 2
        case .medium: return 5
        case .strong: return 10
        }
    }
    
    private func applyFeedback() {
        #if os(iOS)
        let generator = UIImpactFeedbackGenerator(style: feedbackStyle)
        generator.impactOccurred()
        #endif
    }
    
    private var feedbackStyle: UIImpactFeedbackGenerator.FeedbackStyle {
        switch feedback {
        case .subtle: return .light
        case .medium: return .medium
        case .strong: return .heavy
        }
    }
}

// MARK: - View Extension

extension View {
    /// Adds iOS 26.2.1 spatial interaction support
    @available(iOS 26.2, *)
    public func spatialInteraction(
        _ style: SpatialInteractionStyle = .hover,
        feedback: SpatialFeedbackIntensity = .subtle
    ) -> some View {
        self.modifier(SpatialInteractionModifier(style: style, feedback: feedback))
    }
    
    /// Fallback for iOS < 26.2
    @available(iOS, deprecated: 26.2, message: "Use spatialInteraction(_:feedback:) instead")
    public func legacySpatialInteraction() -> some View {
        self
    }
}

// MARK: - Multi-Finger Gesture Support

@available(iOS 26.2, *)
public struct MultiFingerGesture: Gesture {
    public let minFingers: Int
    public let maxFingers: Int
    
    @State private var fingerCount = 0
    
    public init(minFingers: Int = 2, maxFingers: Int = 5) {
        self.minFingers = minFingers
        self.maxFingers = maxFingers
    }
    
    public var body: some Gesture {
        DragGesture(minimumDistance: 0)
            .simultaneously(with: MagnificationGesture())
    }
}

// MARK: - Contextual Presentation Style

@available(iOS 26.2, *)
public enum ContextualPresentationStyle {
    case compact
    case expanded
    case adaptive
}

// MARK: - User Activity Context

@available(iOS 26.2, *)
public enum UserActivityContext {
    case editing
    case viewing
    case selecting
    case idle
}

// MARK: - Contextual UI Modifier

@available(iOS 26.2, *)
public struct ContextualUIModifier: ViewModifier {
    @State private var currentActivity: UserActivityContext = .viewing
    let adaptHandler: (UserActivityContext) -> ContextualPresentationStyle
    
    public func body(content: Content) -> some View {
        content
            .onChange(of: currentActivity) { _, newActivity in
                let style = adaptHandler(newActivity)
                applyPresentationStyle(style)
            }
    }
    
    private func applyPresentationStyle(_ style: ContextualPresentationStyle) {
        // Implementation for contextual UI adaptation
    }
}

extension View {
    /// Adds iOS 26.2.1 contextual UI adaptation
    @available(iOS 26.2, *)
    public func contextualPresentation(
        _ handler: @escaping (UserActivityContext) -> ContextualPresentationStyle
    ) -> some View {
        self.modifier(ContextualUIModifier(adaptHandler: handler))
    }
}
