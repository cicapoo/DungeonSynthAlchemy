// AccessibilityEnhancements.swift
// Dungeon Synth Alchemy v5.0
// Professional accessibility support (WCAG 3.0 compliance)
//
// Created: January 2026

import SwiftUI
import UIKit

// MARK: - Accessibility Value Formatting

/// Standard formats for accessibility value announcements
public struct AccessibilityValueFormat {
    /// Format value as percentage
    public static func percentage(_ value: Double, range: ClosedRange<Double>) -> String {
        let normalized = (value - range.lowerBound) / (range.upperBound - range.lowerBound)
        return "\(Int(normalized * 100)) percent"
    }
    
    /// Format value with unit
    public static func withUnit(_ value: Double, unit: String, decimals: Int = 0) -> String {
        if decimals > 0 {
            return String(format: "%.\(decimals)f %@", value, unit)
        }
        return "\(Int(value)) \(unit)"
    }
    
    /// Format slider value with context
    public static func sliderValue(
        _ value: Double,
        range: ClosedRange<Double>,
        label: String
    ) -> String {
        let percentage = percentage(value, range: range)
        return "\(label): \(Int(value)), \(percentage)"
    }
}

// MARK: - Reduced Motion Support

/// Modifier that respects accessibility reduced motion preference
public struct ReducedMotionModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    public func body(content: Content) -> some View {
        content
            .transaction { transaction in
                if reduceMotion {
                    transaction.animation = nil
                }
            }
    }
}

/// Modifier that provides alternative animations for reduced motion
public struct AdaptiveAnimationModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    let standardAnimation: Animation
    let reducedAnimation: Animation?
    
    public init(
        standard: Animation = .spring(response: 0.3, dampingFraction: 0.7),
        reduced: Animation? = .easeInOut(duration: 0.1)
    ) {
        self.standardAnimation = standard
        self.reducedAnimation = reduced
    }
    
    public func body(content: Content) -> some View {
        content
            .animation(reduceMotion ? reducedAnimation : standardAnimation, value: UUID())
    }
}

// MARK: - Dynamic Type Pro

/// Layout metrics that adapt to Dynamic Type size
public struct AdaptiveLayoutMetrics {
    public let sliderHeight: CGFloat
    public let iconSize: CGFloat
    public let toolbarHeight: CGFloat
    public let panelHeight: CGFloat
    public let spacing: CGFloat
    public let touchTargetSize: CGFloat
    public let fontSize: CGFloat
    
    public init(typeSize: DynamicTypeSize) {
        switch typeSize {
        case .xSmall, .small:
            sliderHeight = 44
            iconSize = 20
            toolbarHeight = 56
            panelHeight = 90
            spacing = 10
            touchTargetSize = 44
            fontSize = 12
            
        case .medium:
            sliderHeight = 48
            iconSize = 24
            toolbarHeight = 60
            panelHeight = 100
            spacing = 12
            touchTargetSize = 48
            fontSize = 14
            
        case .large, .xLarge:
            sliderHeight = 52
            iconSize = 26
            toolbarHeight = 64
            panelHeight = 110
            spacing = 14
            touchTargetSize = 52
            fontSize = 16
            
        case .xxLarge, .xxxLarge:
            sliderHeight = 60
            iconSize = 30
            toolbarHeight = 72
            panelHeight = 120
            spacing = 16
            touchTargetSize = 56
            fontSize = 18
            
        default: // Accessibility sizes
            sliderHeight = 72
            iconSize = 36
            toolbarHeight = 84
            panelHeight = 140
            spacing = 20
            touchTargetSize = 64
            fontSize = 22
        }
    }
}

/// Environment key for adaptive layout metrics
private struct LayoutMetricsKey: EnvironmentKey {
    static let defaultValue = AdaptiveLayoutMetrics(typeSize: .large)
}

public extension EnvironmentValues {
    var adaptiveLayout: AdaptiveLayoutMetrics {
        get { self[LayoutMetricsKey.self] }
        set { self[LayoutMetricsKey.self] = newValue }
    }
}

/// Modifier that injects adaptive layout metrics based on Dynamic Type
public struct DynamicTypeProModifier: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize
    
    public func body(content: Content) -> some View {
        content
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
            .environment(\.adaptiveLayout, AdaptiveLayoutMetrics(typeSize: typeSize))
    }
}

// MARK: - VoiceOver Enhancements

/// Enhanced slider accessibility
public struct AccessibleSliderModifier: ViewModifier {
    let label: String
    let value: Binding<Double>
    let range: ClosedRange<Double>
    let step: Double
    let defaultValue: Double
    let formatValue: (Double) -> String
    
    public init(
        label: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double = 1.0,
        defaultValue: Double = 0,
        formatValue: @escaping (Double) -> String = { String(format: "%.0f", $0) }
    ) {
        self.label = label
        self.value = value
        self.range = range
        self.step = step
        self.defaultValue = defaultValue
        self.formatValue = formatValue
    }
    
    public func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityValue(accessibilityValueText)
            .accessibilityHint("Swipe up or down to adjust. Double-tap and hold for precision mode.")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment:
                    let newValue = min(value.wrappedValue + step, range.upperBound)
                    value.wrappedValue = newValue
                    announceValue(newValue)
                case .decrement:
                    let newValue = max(value.wrappedValue - step, range.lowerBound)
                    value.wrappedValue = newValue
                    announceValue(newValue)
                @unknown default:
                    break
                }
            }
            .accessibilityAction(named: "Reset to default") {
                value.wrappedValue = defaultValue
                UIAccessibility.post(
                    notification: .announcement,
                    argument: "Reset to \(formatValue(defaultValue))"
                )
            }
    }
    
    private var accessibilityValueText: String {
        let formatted = formatValue(value.wrappedValue)
        let percentage = AccessibilityValueFormat.percentage(value.wrappedValue, range: range)
        return "\(formatted), \(percentage)"
    }
    
    private func announceValue(_ newValue: Double) {
        let formatted = formatValue(newValue)
        var announcement = formatted
        
        // Add context for special values
        if newValue == range.lowerBound {
            announcement += ", minimum"
        } else if newValue == range.upperBound {
            announcement += ", maximum"
        } else if abs(newValue - defaultValue) < step {
            announcement += ", default"
        }
        
        UIAccessibility.post(notification: .announcement, argument: announcement)
    }
}

// MARK: - Focus Management

/// Tracks and manages accessibility focus
@Observable
@MainActor
public final class AccessibilityFocusManager {
    public static let shared = AccessibilityFocusManager()
    
    public var currentFocusedElement: String?
    public var isVoiceOverRunning: Bool = false
    
    private init() {
        // Monitor VoiceOver status
        NotificationCenter.default.addObserver(
            forName: UIAccessibility.voiceOverStatusDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.isVoiceOverRunning = UIAccessibility.isVoiceOverRunning
            }
        }
        
        isVoiceOverRunning = UIAccessibility.isVoiceOverRunning
    }
    
    /// Announce message to VoiceOver users
    public func announce(_ message: String, delay: TimeInterval = 0) {
        if delay > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                UIAccessibility.post(notification: .announcement, argument: message)
            }
        } else {
            UIAccessibility.post(notification: .announcement, argument: message)
        }
    }
    
    /// Move focus to specific element
    public func focusOn(_ element: Any) {
        UIAccessibility.post(notification: .layoutChanged, argument: element)
    }
    
    /// Notify screen change
    public func notifyScreenChange(_ message: String? = nil) {
        UIAccessibility.post(notification: .screenChanged, argument: message)
    }
}

// MARK: - View Extensions

public extension View {
    /// Apply reduced motion support
    func respectsReducedMotion() -> some View {
        modifier(ReducedMotionModifier())
    }
    
    /// Apply adaptive animation based on reduced motion preference
    func adaptiveAnimation(
        standard: Animation = .spring(response: 0.3, dampingFraction: 0.7),
        reduced: Animation? = .easeInOut(duration: 0.1)
    ) -> some View {
        modifier(AdaptiveAnimationModifier(standard: standard, reduced: reduced))
    }
    
    /// Apply Dynamic Type adaptive layout
    func dynamicTypePro() -> some View {
        modifier(DynamicTypeProModifier())
    }
    
    /// Enhanced slider accessibility
    func accessibleSlider(
        label: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double = 1.0,
        defaultValue: Double = 0,
        formatValue: @escaping (Double) -> String = { String(format: "%.0f", $0) }
    ) -> some View {
        modifier(AccessibleSliderModifier(
            label: label,
            value: value,
            range: range,
            step: step,
            defaultValue: defaultValue,
            formatValue: formatValue
        ))
    }
    
    /// Add accessibility label with icon description
    func accessibilityLabelWithIcon(_ label: String, icon: String) -> some View {
        self.accessibilityLabel("\(label), \(iconDescription(for: icon))")
    }
}

// MARK: - Icon Description Helper

/// Provides VoiceOver-friendly descriptions for SF Symbols
private func iconDescription(for symbolName: String) -> String {
    let descriptions: [String: String] = [
        "slider.horizontal.3": "adjustments",
        "wand.and.stars": "style effects",
        "sparkles": "special effects",
        "square.stack.3d.up": "layers",
        "tv": "screen effects",
        "sun.max": "brightness",
        "circle.lefthalf.filled": "contrast",
        "paintpalette": "saturation",
        "arrow.counterclockwise": "reset",
        "checkmark": "confirm",
        "xmark": "cancel",
        "plus": "add",
        "minus": "remove",
        "photo": "image",
        "square.and.arrow.up": "export"
    ]
    
    return descriptions[symbolName] ?? "button"
}

// MARK: - High Contrast Support

/// Modifier for high contrast mode support
public struct HighContrastModifier: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast
    
    public func body(content: Content) -> some View {
        content
            .environment(\.isHighContrast, contrast == .increased)
    }
}

private struct IsHighContrastKey: EnvironmentKey {
    static let defaultValue = false
}

public extension EnvironmentValues {
    var isHighContrast: Bool {
        get { self[IsHighContrastKey.self] }
        set { self[IsHighContrastKey.self] = newValue }
    }
}

// MARK: - Preview

#if DEBUG
struct AccessibilityEnhancements_Previews: PreviewProvider {
    struct PreviewContainer: View {
        @State private var brightness: Double = 0
        @Environment(\.dynamicTypeSize) private var typeSize
        
        var body: some View {
            VStack(spacing: 20) {
                Text("Dynamic Type: \(String(describing: typeSize))")
                
                Slider(value: $brightness, in: -100...100)
                    .accessibleSlider(
                        label: "Brightness",
                        value: $brightness,
                        range: -100...100,
                        step: 5,
                        defaultValue: 0
                    )
                    .padding()
                
                Button("Announce Test") {
                    Task { @MainActor in
                        AccessibilityFocusManager.shared.announce("Test announcement")
                    }
                }
            }
            .dynamicTypePro()
            .padding()
        }
    }
    
    static var previews: some View {
        PreviewContainer()
            .environment(\.dynamicTypeSize, .xxxLarge)
    }
}
#endif
