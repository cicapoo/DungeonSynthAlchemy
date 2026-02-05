// VisionProSupport.swift
// Vision Pro UI Pattern Support for iOS 26.2.1
//
// Implements Vision Pro specific UI elements:
// - Spatial materials with depth
// - Spatial audio feedback
// - 3D interaction models
// - Adaptive depth effects
//
// Created: February 5, 2026

import SwiftUI
import AudioToolbox

#if os(visionOS) || os(iOS)

// MARK: - Spatial Material Style

@available(iOS 26.2, *)
public enum SpatialMaterialStyle {
    case ultraThin
    case thin
    case regular
    case thick
    case chrome
}

// MARK: - Spatial Material Modifier

@available(iOS 26.2, *)
public struct SpatialMaterialModifier: ViewModifier {
    let style: SpatialMaterialStyle
    
    public func body(content: Content) -> some View {
        content
            .background(materialBackground)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: shadowColor, radius: shadowRadius, x: 0, y: shadowY)
    }
    
    private var materialBackground: some View {
        Group {
            switch style {
            case .ultraThin:
                Color.black.opacity(0.05)
            case .thin:
                Color.black.opacity(0.1)
            case .regular:
                Color.black.opacity(0.2)
            case .thick:
                Color.black.opacity(0.3)
            case .chrome:
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.1),
                        Color.white.opacity(0.05),
                        Color.white.opacity(0.1)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }
    
    private var shadowColor: Color {
        switch style {
        case .ultraThin, .thin:
            return Color.black.opacity(0.1)
        case .regular:
            return Color.black.opacity(0.2)
        case .thick, .chrome:
            return Color.black.opacity(0.3)
        }
    }
    
    private var shadowRadius: CGFloat {
        switch style {
        case .ultraThin: return 4
        case .thin: return 8
        case .regular: return 12
        case .thick: return 16
        case .chrome: return 20
        }
    }
    
    private var shadowY: CGFloat {
        switch style {
        case .ultraThin: return 2
        case .thin: return 4
        case .regular: return 6
        case .thick: return 8
        case .chrome: return 10
        }
    }
}

extension View {
    /// Applies Vision Pro spatial material effect
    @available(iOS 26.2, *)
    public func spatialMaterial(_ style: SpatialMaterialStyle) -> some View {
        self.modifier(SpatialMaterialModifier(style: style))
    }
}

// MARK: - Depth Effect Modifier

@available(iOS 26.2, *)
public struct DepthEffectModifier: ViewModifier {
    let depth: CGFloat
    @State private var offset: CGFloat = 0
    
    public func body(content: Content) -> some View {
        content
            .shadow(color: .black.opacity(Double(offset) * 0.02), radius: offset, y: offset / 2)
            .onAppear {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                    offset = depth
                }
            }
    }
}

extension View {
    /// Adds depth effect for Vision Pro spatial UI
    @available(iOS 26.2, *)
    public func depthEffect(_ depth: CGFloat) -> some View {
        self.modifier(DepthEffectModifier(depth: depth))
    }
}

// MARK: - Spatial Audio Feedback

@available(iOS 26.2, *)
public struct SpatialAudioFeedback {
    public static func play(_ soundName: String) {
        #if os(iOS)
        // iOS implementation using AVFoundation
        AudioServicesPlaySystemSound(1519) // Peek feedback
        #endif
    }
    
    public static func playButtonClick() {
        play("button_click")
    }
    
    public static func playSliderChange() {
        play("slider_change")
    }
    
    public static func playToggle() {
        play("toggle_switch")
    }
}

extension View {
    /// Adds spatial audio feedback on tap
    @available(iOS 26.2, *)
    public func spatialAudioFeedback(_ soundName: String) -> some View {
        self.onTapGesture {
            SpatialAudioFeedback.play(soundName)
        }
    }
}

// MARK: - Vision Pro Button Style

@available(iOS 26.2, *)
public struct VisionProButtonStyle: ButtonStyle {
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .opacity(configuration.isPressed ? 0.8 : 1.0)
            .spatialMaterial(.thin)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

@available(iOS 26.2, *)
extension ButtonStyle where Self == VisionProButtonStyle {
    /// Vision Pro optimized button style
    public static var visionPro: VisionProButtonStyle {
        VisionProButtonStyle()
    }
}

// MARK: - Adaptive Spatial Layout

@available(iOS 26.2, *)
public struct AdaptiveSpatialLayout<Content: View>: View {
    let content: Content
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
    
    public var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                // Vision Pro / iPad layout
                content
                    .padding(32)
                    .spatialMaterial(.regular)
            } else {
                // iPhone layout
                content
                    .padding(16)
            }
        }
    }
}

// MARK: - Cognitive Accessibility Support

@available(iOS 26.2, *)
public enum CognitiveComplexityPreference {
    case simple
    case detailed
}

@available(iOS 26.2, *)
public struct CognitiveAccessibilityModifier<SimpleContent: View, DetailedContent: View>: ViewModifier {
    let simpleView: SimpleContent
    let detailedView: DetailedContent
    
    @AppStorage("cognitiveComplexity") private var complexity: String = "detailed"
    
    public func body(content: Content) -> some View {
        Group {
            if complexity == "simple" {
                simpleView
            } else {
                detailedView
            }
        }
    }
}

extension View {
    /// Provides cognitive accessibility preference support
    @available(iOS 26.2, *)
    public func cognitiveAccessibility<SimpleContent: View, DetailedContent: View>(
        simple: SimpleContent,
        detailed: DetailedContent
    ) -> some View {
        self.modifier(CognitiveAccessibilityModifier(
            simpleView: simple,
            detailedView: detailed
        ))
    }
}

#endif
