// iOS26Theme.swift
// iOS 26 Design System Theme
//
// Implements the UI Standard for Dungeon Synth Alchemy:
// - Pure Black (#000000) for OLED optimization
// - Dynamic Material System
// - Adaptive Grid (8pt base)
// - Dynamic Typography (accessibility2 support)
// - Spatial UI Components (Vision Pro ready)
//
// Created: January 14, 2026

import SwiftUI

// MARK: - iOS 26 Theme Constants

/// Alias for Vision Pro / Spatial UI compatibility
public typealias SpatialDesignTokens = iOS26Theme

public struct iOS26Theme {
    // MARK: - Colors
    
    /// Pure Black for OLED optimization (#000000)
    public static let pureBlack = Color(red: 0, green: 0, blue: 0)
    
    /// Void Background (#050505)
    public static let voidBackground = Color(red: 0.02, green: 0.02, blue: 0.02)
    
    /// Acid Green Accent (#00FF41)
    public static let acidAccent = Color(red: 0, green: 1, blue: 0.255)
    
    /// Cyan Accent for section headers
    public static let cyanAccent = Color(red: 0, green: 1, blue: 1)
    
    /// Secondary Accent (dimmed) (#3A3A3C)
    public static let secondaryAccent = Color(red: 0.227, green: 0.227, blue: 0.235)
    
    /// Primary Text (#F0F0F0)
    public static let textPrimary = Color(red: 0.94, green: 0.94, blue: 0.94)
    
    /// Secondary Text (60% opacity)
    public static let textSecondary = Color(white: 0.6)

    /// Dimmed Secondary Color for inactive elements
    public static let dimmedSecondary = Color(white: 0.4)

    /// Error/Warning Red
    public static let errorRed = Color(red: 1, green: 0.231, blue: 0.188)

    // MARK: - Spatial UI Helpers

    /// Compute adaptive size for spatial/non-spatial contexts
    public static func adaptiveSize(base: CGFloat, isSpatial: Bool) -> CGFloat {
        isSpatial ? base * 1.5 : base
    }
    
    // MARK: - Spacing (8pt Grid)
    
    /// Base spacing unit (8pt)
    public static let spacingUnit: CGFloat = 8
    
    /// Extra small spacing (4pt)
    public static let spacingXS: CGFloat = 4
    
    /// Small spacing (8pt)
    public static let spacingS: CGFloat = 8
    
    /// Medium spacing (16pt)
    public static let spacingM: CGFloat = 16
    
    /// Large spacing (24pt)
    public static let spacingL: CGFloat = 24
    
    /// Extra large spacing (32pt)
    public static let spacingXL: CGFloat = 32
    
    // MARK: - Touch Targets (iOS 26 WCAG 3.0)
    
    /// Minimum touch target (48x48pt)
    public static let touchTargetMin: CGFloat = 48
    
    /// Spatial touch target for Vision Pro (60x60pt)
    public static let touchTargetSpatial: CGFloat = 60
    
    // MARK: - Component Heights
    
    /// Standard slider height (48pt)
    public static let sliderHeight: CGFloat = 48
    
    /// Toolbar menu height (60pt)
    public static let toolbarMenuHeight: CGFloat = 60
    
    /// Tool panel content height (100pt)
    public static let toolPanelHeight: CGFloat = 100
    
    /// Top navigation bar height (44pt + safe area)
    public static let topNavHeight: CGFloat = 44
    
    /// Bottom toolbar total height (140pt = 100pt panels + 40pt nav)
    public static let bottomToolbarHeight: CGFloat = 140
    
    // MARK: - Icons
    
    /// Icon visual size (24x24pt)
    public static let iconSize: CGFloat = 24
    
    /// Icon container width (68pt for 5 icons on iPhone 16 Pro)
    public static let iconContainerWidth: CGFloat = 68
    
    // MARK: - Track/Slider
    
    /// Track height (2pt normal, 3pt when active)
    public static let trackHeightNormal: CGFloat = 2
    public static let trackHeightActive: CGFloat = 3
    
    /// Thumb size (16pt normal, 28pt pressed)
    public static let thumbSizeNormal: CGFloat = 16
    public static let thumbSizePressed: CGFloat = 28
    
    // MARK: - Histogram
    
    /// Histogram size (112x64pt)
    public static let histogramWidth: CGFloat = 112
    public static let histogramHeight: CGFloat = 64
    
    // MARK: - Mask Menu
    
    /// Mask cell height (56pt)
    public static let maskCellHeight: CGFloat = 56
    
    /// Mask icon size (28x28pt)
    public static let maskIconSize: CGFloat = 28
    
    // MARK: - Corner Radius
    
    public static let cornerRadiusS: CGFloat = 4
    public static let cornerRadiusM: CGFloat = 8
    public static let cornerRadiusL: CGFloat = 12
    public static let cornerRadiusXL: CGFloat = 20
    
    // MARK: - Animations
    
    public static let animationSpring = Animation.spring(response: 0.3, dampingFraction: 0.8)
    public static let animationQuick = Animation.easeInOut(duration: 0.15)
    public static let animationMedium = Animation.easeInOut(duration: 0.25)
}

// MARK: - Dynamic Material Modifiers

public extension View {
    /// Apply iOS 26 dynamic material background
    @ViewBuilder
    func ios26Material(_ style: iOS26MaterialStyle = .regular) -> some View {
        switch style {
        case .ultraThin:
            self.background(.ultraThinMaterial)
        case .thin:
            self.background(.thinMaterial)
        case .regular:
            self.background(.regularMaterial)
        case .thick:
            self.background(.thickMaterial)
        case .ultraThick:
            self.background(.ultraThickMaterial)
        case .oled:
            self.background(iOS26Theme.pureBlack.opacity(0.92))
        }
    }
    
    /// Apply iOS 26 dynamic blur
    func ios26Blur(radius: CGFloat = 20) -> some View {
        self.blur(radius: radius, opaque: true)
    }
    
    /// Apply OLED-optimized background
    func oledBackground(opacity: Double = 0.92) -> some View {
        self.background(iOS26Theme.pureBlack.opacity(opacity))
    }
    
    /// Apply acid accent glow
    func acidGlow(radius: CGFloat = 8, intensity: Double = 0.5) -> some View {
        self.shadow(
            color: iOS26Theme.acidAccent.opacity(intensity),
            radius: radius,
            x: 0,
            y: 0
        )
    }
}

public enum iOS26MaterialStyle {
    case ultraThin
    case thin
    case regular
    case thick
    case ultraThick
    case oled // Pure black for OLED
}

// MARK: - Adaptive Typography

public extension View {
    /// Apply iOS 26 adaptive typography
    func ios26Typography(_ style: iOS26TypographyStyle) -> some View {
        self.modifier(iOS26TypographyModifier(style: style))
    }
}

public enum iOS26TypographyStyle {
    case label         // 10pt Medium
    case value         // 12pt Semibold Monospaced
    case sectionHeader // 7pt Bold (for panel headers)
    case button        // 12pt Semibold
    case title         // 17pt Bold
    case body          // 15pt Regular
}

struct iOS26TypographyModifier: ViewModifier {
    let style: iOS26TypographyStyle
    @Environment(\.sizeCategory) var sizeCategory
    
    func body(content: Content) -> some View {
        content.font(adaptiveFont)
    }
    
    private var adaptiveFont: Font {
        let isAccessibility = sizeCategory.isAccessibilityCategory
        
        switch style {
        case .label:
            return isAccessibility
                ? .system(.caption, design: .rounded).weight(.semibold)
                : .system(size: 10, weight: .medium, design: .rounded)
                
        case .value:
            return isAccessibility
                ? .system(.body, design: .monospaced).weight(.semibold)
                : .system(size: 12, weight: .semibold, design: .monospaced)
                
        case .sectionHeader:
            return isAccessibility
                ? .system(.caption2, design: .monospaced).weight(.bold)
                : .system(size: 7, weight: .bold, design: .monospaced)
                
        case .button:
            return isAccessibility
                ? .system(.body, design: .rounded).weight(.semibold)
                : .system(size: 12, weight: .semibold, design: .rounded)
                
        case .title:
            return isAccessibility
                ? .system(.title2, design: .rounded).weight(.bold)
                : .system(size: 17, weight: .bold, design: .rounded)
                
        case .body:
            return isAccessibility
                ? .system(.body, design: .default)
                : .system(size: 15, weight: .regular, design: .default)
        }
    }
}

// MARK: - Adaptive Touch Target

public extension View {
    /// Ensure minimum touch target of 48x48pt (iOS 26 WCAG 3.0)
    func ios26TouchTarget(spatial: Bool = false) -> some View {
        let size = spatial ? iOS26Theme.touchTargetSpatial : iOS26Theme.touchTargetMin
        return self.frame(minWidth: size, minHeight: size)
    }
}

// MARK: - Tool Button Style (iOS 26)

public struct iOS26ToolButtonStyle: ButtonStyle {
    let isSelected: Bool
    
    public init(isSelected: Bool = false) {
        self.isSelected = isSelected
    }
    
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(isSelected ? 1.1 : (configuration.isPressed ? 0.95 : 1.0))
            .foregroundColor(isSelected ? iOS26Theme.acidAccent : iOS26Theme.textSecondary)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: isSelected)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - Separator View

public struct iOS26Separator: View {
    let orientation: Axis
    let color: Color
    let thickness: CGFloat
    
    public init(
        _ orientation: Axis = .horizontal,
        color: Color = iOS26Theme.acidAccent.opacity(0.2),
        thickness: CGFloat = 1
    ) {
        self.orientation = orientation
        self.color = color
        self.thickness = thickness
    }
    
    public var body: some View {
        Rectangle()
            .fill(color)
            .frame(
                width: orientation == .vertical ? thickness : nil,
                height: orientation == .horizontal ? thickness : nil
            )
    }
}

// MARK: - Panel Header

public struct iOS26PanelHeader: View {
    let title: String
    let subtitle: String?
    
    public init(_ title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .ios26Typography(.sectionHeader)
                .foregroundColor(iOS26Theme.cyanAccent)
            
            if let subtitle = subtitle {
                Text(subtitle)
                    .ios26Typography(.sectionHeader)
                    .foregroundColor(iOS26Theme.textSecondary)
            }
        }
        .padding(.horizontal, iOS26Theme.spacingM)
        .padding(.top, iOS26Theme.spacingXS)
    }
}

// MARK: - Effect Toggle Card

public struct iOS26EffectCard: View {
    let title: String
    let icon: String
    @Binding var isEnabled: Bool
    let content: AnyView?
    
    public init(
        title: String,
        icon: String = "sparkles",
        isEnabled: Binding<Bool>,
        @ViewBuilder content: () -> some View = { EmptyView() }
    ) {
        self.title = title
        self.icon = icon
        self._isEnabled = isEnabled
        self.content = AnyView(content())
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: iOS26Theme.spacingXS) {
            // Header Toggle
            Button {
                withAnimation(iOS26Theme.animationSpring) {
                    isEnabled.toggle()
                }
                let generator = UIImpactFeedbackGenerator(style: .light)
                generator.impactOccurred()
            } label: {
                HStack(spacing: iOS26Theme.spacingXS) {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                    
                    Text(title.uppercased())
                        .ios26Typography(.label)
                    
                    Spacer()
                    
                    Image(systemName: isEnabled ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 16, weight: .medium))
                }
                .foregroundColor(isEnabled ? iOS26Theme.acidAccent : iOS26Theme.textSecondary)
                .ios26TouchTarget()
            }
            .buttonStyle(.plain)
            
            // Content (conditional)
            if isEnabled {
                content
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }
        }
        .padding(iOS26Theme.spacingS)
        .background(
            RoundedRectangle(cornerRadius: iOS26Theme.cornerRadiusM)
                .fill(iOS26Theme.voidBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: iOS26Theme.cornerRadiusM)
                        .stroke(
                            isEnabled ? iOS26Theme.acidAccent.opacity(0.3) : iOS26Theme.secondaryAccent.opacity(0.3),
                            lineWidth: 1
                        )
                )
        )
        .acidGlow(radius: isEnabled ? 4 : 0, intensity: isEnabled ? 0.2 : 0)
        .animation(iOS26Theme.animationMedium, value: isEnabled)
    }
}

// MARK: - Toolbar Container

public struct iOS26ToolbarContainer<Content: View>: View {
    let content: Content
    let showSeparator: Bool
    
    public init(showSeparator: Bool = true, @ViewBuilder content: () -> Content) {
        self.showSeparator = showSeparator
        self.content = content()
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            content
            
            if showSeparator {
                iOS26Separator()
            }
        }
        .oledBackground()
    }
}

// MARK: - Focus Mode Overlay

public struct iOS26FocusModeOverlay: View {
    let isActive: Bool
    let zoomLevel: CGFloat
    
    public init(isActive: Bool, zoomLevel: CGFloat) {
        self.isActive = isActive
        self.zoomLevel = zoomLevel
    }
    
    public var body: some View {
        if isActive && zoomLevel > 2.0 {
            Rectangle()
                .fill(
                    RadialGradient(
                        colors: [.clear, iOS26Theme.pureBlack.opacity(0.6)],
                        center: .center,
                        startRadius: 100,
                        endRadius: 400
                    )
                )
                .allowsHitTesting(false)
                .transition(.opacity)
        }
    }
}

// MARK: - Contrast Level (for legacy components)

/// Contrast levels for adaptive system
public enum ContrastLevel: Double, CaseIterable, Identifiable {
    case low = 0.8
    case medium = 1.0
    case high = 1.2
    case highest = 1.4

    public var id: Double { rawValue }
}

private struct ContrastLevelKey: EnvironmentKey {
    static let defaultValue: ContrastLevel = .medium
}

public extension EnvironmentValues {
    var contrastLevel: ContrastLevel {
        get { self[ContrastLevelKey.self] }
        set { self[ContrastLevelKey.self] = newValue }
    }
}

public extension View {
    func contrastLevel(_ level: ContrastLevel) -> some View {
        environment(\.contrastLevel, level)
    }
}

// MARK: - Preview

#if DEBUG
struct iOS26Theme_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: iOS26Theme.spacingL) {
            iOS26PanelHeader("PRE-PROCESS", subtitle: "Color Correction (Always Applied)")
            
            iOS26EffectCard(title: "Bloom", icon: "sun.max.fill", isEnabled: .constant(true)) {
                VStack(spacing: 8) {
                    Text("Intensity: 50%")
                        .ios26Typography(.value)
                        .foregroundColor(iOS26Theme.textPrimary)
                }
            }
            
            iOS26EffectCard(title: "Vignette", icon: "circle.dashed", isEnabled: .constant(false))
            
            iOS26Separator()
        }
        .padding()
        .background(iOS26Theme.pureBlack)
        .previewLayout(.sizeThatFits)
    }
}
#endif
