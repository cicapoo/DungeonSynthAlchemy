// LiquidGlassMaterial.swift
// Dungeon Synth Alchemy v5.0
// Next-generation material system with animated mesh gradients
//
// Created: January 2026

import SwiftUI

// MARK: - Liquid Glass Modifier

/// Modern material effect with animated mesh gradient, specular highlights, and edge glow
/// Replaces standard .ultraThinMaterial with premium glass aesthetic
public struct LiquidGlassModifier: ViewModifier {
    let intensity: Double
    let tint: Color
    let cornerRadius: CGFloat
    let enableAnimation: Bool
    
    @State private var animationPhase: Double = 0
    @Environment(\.colorScheme) private var colorScheme
    
    public init(
        intensity: Double = 0.5,
        tint: Color = .green,
        cornerRadius: CGFloat = 16,
        enableAnimation: Bool = true
    ) {
        self.intensity = intensity
        self.tint = tint
        self.cornerRadius = cornerRadius
        self.enableAnimation = enableAnimation
    }
    
    public func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    // Layer 1: Base blur material
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(.ultraThinMaterial)
                    
                    // Layer 2: Animated mesh gradient (iOS 18+)
                    if #available(iOS 18.0, *) {
                        animatedMeshGradient
                            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                            .blendMode(.plusLighter)
                    } else {
                        // Fallback for older iOS
                        staticGradientFallback
                            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                            .blendMode(.plusLighter)
                    }
                    
                    // Layer 3: Specular highlight (top-left shine)
                    LinearGradient(
                        colors: [
                            .white.opacity(0.18),
                            .white.opacity(0.05),
                            .clear
                        ],
                        startPoint: .topLeading,
                        endPoint: .center
                    )
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
                    
                    // Layer 4: Inner shadow for depth
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    .black.opacity(0.3),
                                    .clear,
                                    .clear,
                                    .black.opacity(0.15)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                        .blendMode(.overlay)
                    
                    // Layer 5: Edge glow (accent color)
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    tint.opacity(0.5),
                                    tint.opacity(0.15),
                                    .clear,
                                    tint.opacity(0.1),
                                    tint.opacity(0.4)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
            }
            .onAppear {
                guard enableAnimation else { return }
                withAnimation(.linear(duration: 10).repeatForever(autoreverses: false)) {
                    animationPhase = .pi * 2
                }
            }
    }
    
    // MARK: - Animated Mesh Gradient (iOS 18+)
    
    @available(iOS 18.0, *)
    private var animatedMeshGradient: some View {
        MeshGradient(
            width: 3,
            height: 3,
            points: meshPoints,
            colors: meshColors
        )
    }
    
    @available(iOS 18.0, *)
    private var meshPoints: [SIMD2<Float>] {
        let offset = Float(sin(animationPhase) * 0.08)
        return [
            SIMD2(0, 0),           SIMD2(0.5, 0),              SIMD2(1, 0),
            SIMD2(0, 0.5),         SIMD2(0.5 + offset, 0.5),   SIMD2(1, 0.5),
            SIMD2(0, 1),           SIMD2(0.5, 1),              SIMD2(1, 1)
        ]
    }
    
    @available(iOS 18.0, *)
    private var meshColors: [Color] {
        [
            tint.opacity(0.12),    .clear,                     tint.opacity(0.06),
            .clear,                tint.opacity(intensity * 0.25), .clear,
            tint.opacity(0.06),    .clear,                     tint.opacity(0.12)
        ]
    }
    
    // MARK: - Static Gradient Fallback (iOS 17)
    
    private var staticGradientFallback: some View {
        RadialGradient(
            colors: [
                tint.opacity(intensity * 0.2),
                tint.opacity(0.05),
                .clear
            ],
            center: .center,
            startRadius: 0,
            endRadius: 200
        )
    }
}

// MARK: - View Extension

public extension View {
    /// Apply liquid glass material effect
    /// - Parameters:
    ///   - intensity: Glow intensity (0-1)
    ///   - tint: Accent color for glow
    ///   - cornerRadius: Corner radius of the glass shape
    ///   - enableAnimation: Whether to animate the mesh gradient
    func liquidGlass(
        intensity: Double = 0.5,
        tint: Color = iOS26Theme.acidAccent,
        cornerRadius: CGFloat = 16,
        enableAnimation: Bool = true
    ) -> some View {
        modifier(LiquidGlassModifier(
            intensity: intensity,
            tint: tint,
            cornerRadius: cornerRadius,
            enableAnimation: enableAnimation
        ))
    }
    
    /// Apply liquid glass for toolbar panels
    func liquidGlassToolbar() -> some View {
        liquidGlass(
            intensity: 0.6,
            tint: iOS26Theme.acidAccent,
            cornerRadius: 20,
            enableAnimation: true
        )
    }
    
    /// Apply liquid glass for cards/chips
    func liquidGlassChip() -> some View {
        liquidGlass(
            intensity: 0.4,
            tint: iOS26Theme.acidAccent,
            cornerRadius: 12,
            enableAnimation: false
        )
    }
    
    /// Apply liquid glass for buttons
    func liquidGlassButton() -> some View {
        liquidGlass(
            intensity: 0.3,
            tint: iOS26Theme.acidAccent,
            cornerRadius: 8,
            enableAnimation: false
        )
    }
}

// MARK: - Liquid Glass Panel

/// Pre-configured panel with liquid glass styling
public struct LiquidGlassPanel<Content: View>: View {
    let content: Content
    let intensity: Double
    let tint: Color
    
    public init(
        intensity: Double = 0.5,
        tint: Color = iOS26Theme.acidAccent,
        @ViewBuilder content: () -> Content
    ) {
        self.content = content()
        self.intensity = intensity
        self.tint = tint
    }
    
    public var body: some View {
        content
            .padding()
            .liquidGlass(intensity: intensity, tint: tint, cornerRadius: 16)
    }
}

// MARK: - Liquid Glass Card

/// Compact card with liquid glass effect
public struct LiquidGlassCard<Content: View>: View {
    let content: Content
    let isSelected: Bool
    let onTap: () -> Void
    
    @State private var isPressed = false
    
    public init(
        isSelected: Bool = false,
        onTap: @escaping () -> Void = {},
        @ViewBuilder content: () -> Content
    ) {
        self.content = content()
        self.isSelected = isSelected
        self.onTap = onTap
    }
    
    public var body: some View {
        Button(action: onTap) {
            content
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .liquidGlass(
                    intensity: isSelected ? 0.7 : 0.3,
                    tint: isSelected ? iOS26Theme.acidAccent : .white,
                    cornerRadius: 12,
                    enableAnimation: false
                )
        }
        .buttonStyle(LiquidGlassButtonStyle())
        .scaleEffect(isPressed ? 0.96 : 1.0)
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isPressed)
    }
}

// MARK: - Button Style

public struct LiquidGlassButtonStyle: ButtonStyle {
    public init() {}
    
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .opacity(configuration.isPressed ? 0.9 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

// MARK: - Preview

#if DEBUG
struct LiquidGlassMaterial_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            // Background image
            LinearGradient(
                colors: [.purple, .blue, .cyan],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
            VStack(spacing: 20) {
                // Toolbar panel
                VStack(spacing: 12) {
                    Text("ADJUST")
                        .font(.headline)
                    Text("Brightness, Contrast, Saturation")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .liquidGlassToolbar()
                .padding(.horizontal)
                
                // Cards row
                HStack(spacing: 12) {
                    LiquidGlassCard(isSelected: true) {
                        Text("Selected")
                    }
                    
                    LiquidGlassCard(isSelected: false) {
                        Text("Normal")
                    }
                }
                
                // Custom intensity
                Text("High Intensity Glow")
                    .padding()
                    .liquidGlass(intensity: 0.9, tint: .cyan)
            }
        }
        .preferredColorScheme(.dark)
    }
}
#endif
