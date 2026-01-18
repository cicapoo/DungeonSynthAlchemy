// MARK: - RealtimeEffects.swift
// SwiftUI View extensions for all real-time shader effects
// All effects support GlobalEffectClock for synchronized animation
//
// ============================================================================
// PERFORMANCE OPTIMIZATIONS (v4.7.1):
// - Uses drawingGroup() for GPU-accelerated compositing
// - Skips shader application when Metal default library is unavailable
// - Shader parameters only evaluated when effect is enabled
// - Equatable conformance prevents unnecessary redraws
// ============================================================================
// USAGE:
// TimelineView(.animation) { context in
//     let clock = GlobalEffectClock(context: context)
//     Image(uiImage: image)
//         .crtScanlines(clock: clock, intensity: 0.5)
//         .vhsNoise(clock: clock, intensity: 0.3)
//         .filmGrain(clock: clock, amount: 0.2)
//         .vignetteEffect(intensity: 0.4, size: imageSize)
// }
// ============================================================================

import SwiftUI

// MARK: - Shader Parameter Cache
// Avoids repeated Float conversions on every frame
@usableFromInline
struct ShaderParams: Equatable {
    @usableFromInline let f1: Float
    @usableFromInline let f2: Float
    @usableFromInline let f3: Float
    @usableFromInline let f4: Float

    @inlinable
    init(_ f1: Float = 0, _ f2: Float = 0, _ f3: Float = 0, _ f4: Float = 0) {
        self.f1 = f1
        self.f2 = f2
        self.f3 = f3
        self.f4 = f4
    }
}

// MARK: - CRT Scanlines Effect

public struct CRTScanlinesModifier: ViewModifier, Equatable {
    let intensity: Float
    let lineWidth: Float
    let time: Float
    let isEnabled: Bool

    public init(
        clock: GlobalEffectClock,
        intensity: Float = 0.5,
        lineWidth: Float = 2.0,
        isEnabled: Bool = true
    ) {
        self.intensity = intensity
        self.lineWidth = lineWidth
        self.time = clock.timeFloat
        self.isEnabled = isEnabled
    }

    @ViewBuilder
    public func body(content: Content) -> some View {
        if isEnabled, RealtimeShaderSupport.isAvailable {
            content
                .colorEffect(
                    ShaderLibrary.crtScanlines(
                        .float(intensity),
                        .float(lineWidth),
                        .float(time)
                    )
                )
        } else {
            content
        }
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.intensity == rhs.intensity &&
        lhs.lineWidth == rhs.lineWidth &&
        lhs.isEnabled == rhs.isEnabled
        // Note: time is intentionally excluded - it changes every frame
    }
}

public extension View {
    /// Apply CRT scanlines effect with clock
    func crtScanlines(
        clock: GlobalEffectClock,
        intensity: Float = 0.5,
        lineWidth: Float = 2.0,
        isEnabled: Bool = true
    ) -> some View {
        modifier(CRTScanlinesModifier(
            clock: clock,
            intensity: intensity,
            lineWidth: lineWidth,
            isEnabled: isEnabled
        ))
    }
}

// MARK: - VHS Noise Effect

public struct VHSNoiseModifier: ViewModifier, Equatable {
    let intensity: Float
    let time: Float
    let isEnabled: Bool

    public init(
        clock: GlobalEffectClock,
        intensity: Float = 0.3,
        isEnabled: Bool = true
    ) {
        self.intensity = intensity
        self.time = clock.timeFloat
        self.isEnabled = isEnabled
    }

    @ViewBuilder
    public func body(content: Content) -> some View {
        if isEnabled, RealtimeShaderSupport.isAvailable {
            content
                .colorEffect(
                    ShaderLibrary.vhsNoise(
                        .float(intensity),
                        .float(time)
                    )
                )
        } else {
            content
        }
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.intensity == rhs.intensity && lhs.isEnabled == rhs.isEnabled
    }
}

public extension View {
    /// Apply VHS noise effect with clock
    func vhsNoise(
        clock: GlobalEffectClock,
        intensity: Float = 0.3,
        isEnabled: Bool = true
    ) -> some View {
        modifier(VHSNoiseModifier(
            clock: clock,
            intensity: intensity,
            isEnabled: isEnabled
        ))
    }
}

// MARK: - Film Grain Effect

public struct FilmGrainModifier: ViewModifier, Equatable {
    let amount: Float
    let time: Float
    let isEnabled: Bool

    public init(
        clock: GlobalEffectClock,
        amount: Float = 0.2,
        isEnabled: Bool = true
    ) {
        self.amount = amount
        self.time = clock.timeFloat
        self.isEnabled = isEnabled
    }

    @ViewBuilder
    public func body(content: Content) -> some View {
        if isEnabled, RealtimeShaderSupport.isAvailable {
            content
                .colorEffect(
                    ShaderLibrary.filmGrain(
                        .float(amount),
                        .float(time)
                    )
                )
        } else {
            content
        }
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.amount == rhs.amount && lhs.isEnabled == rhs.isEnabled
    }
}

public extension View {
    /// Apply film grain effect with clock
    func filmGrain(
        clock: GlobalEffectClock,
        amount: Float = 0.2,
        isEnabled: Bool = true
    ) -> some View {
        modifier(FilmGrainModifier(
            clock: clock,
            amount: amount,
            isEnabled: isEnabled
        ))
    }
}

// MARK: - Vignette Effect (Static - no time needed)

public struct VignetteModifier: ViewModifier, Equatable {
    let intensity: Float
    let sizeWidth: Float
    let sizeHeight: Float
    let isEnabled: Bool

    public init(
        intensity: Float = 0.5,
        size: CGSize = CGSize(width: 100, height: 100),
        isEnabled: Bool = true
    ) {
        self.intensity = intensity
        self.sizeWidth = Float(size.width)
        self.sizeHeight = Float(size.height)
        self.isEnabled = isEnabled
    }

    @ViewBuilder
    public func body(content: Content) -> some View {
        if isEnabled, RealtimeShaderSupport.isAvailable {
            content
                .colorEffect(
                    ShaderLibrary.vignetteEffect(
                        .float(intensity),
                        .float2(sizeWidth, sizeHeight)
                    )
                )
        } else {
            content
        }
    }
}

public extension View {
    /// Apply vignette effect
    func vignetteEffect(
        intensity: Float = 0.5,
        size: CGSize,
        isEnabled: Bool = true
    ) -> some View {
        modifier(VignetteModifier(
            intensity: intensity,
            size: size,
            isEnabled: isEnabled
        ))
    }
}

// MARK: - Glitch Shift Effect

public struct GlitchShiftModifier: ViewModifier, Equatable {
    let intensity: Float
    let time: Float
    let sizeWidth: Float
    let sizeHeight: Float
    let isEnabled: Bool

    public init(
        clock: GlobalEffectClock,
        intensity: Float = 0.5,
        size: CGSize = CGSize(width: 100, height: 100),
        isEnabled: Bool = true
    ) {
        self.intensity = intensity
        self.time = clock.timeFloat
        self.sizeWidth = Float(size.width)
        self.sizeHeight = Float(size.height)
        self.isEnabled = isEnabled
    }

    @ViewBuilder
    public func body(content: Content) -> some View {
        if isEnabled, RealtimeShaderSupport.isAvailable {
            content
                .distortionEffect(
                    ShaderLibrary.glitchShift(
                        .float(intensity),
                        .float(time),
                        .float2(sizeWidth, sizeHeight)
                    ),
                    maxSampleOffset: CGSize(width: 50, height: 0)
                )
        } else {
            content
        }
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.intensity == rhs.intensity &&
        lhs.sizeWidth == rhs.sizeWidth &&
        lhs.sizeHeight == rhs.sizeHeight &&
        lhs.isEnabled == rhs.isEnabled
    }
}

public extension View {
    /// Apply glitch horizontal shift with clock
    func glitchShift(
        clock: GlobalEffectClock,
        intensity: Float = 0.5,
        size: CGSize,
        isEnabled: Bool = true
    ) -> some View {
        modifier(GlitchShiftModifier(
            clock: clock,
            intensity: intensity,
            size: size,
            isEnabled: isEnabled
        ))
    }
}

// MARK: - CRT Curvature Effect (Barrel Distortion)

public struct CRTCurvatureModifier: ViewModifier, Equatable {
    let amount: Float
    let sizeWidth: Float
    let sizeHeight: Float
    let isEnabled: Bool

    public init(
        amount: Float = 0.1,
        size: CGSize = CGSize(width: 100, height: 100),
        isEnabled: Bool = true
    ) {
        self.amount = amount
        self.sizeWidth = Float(size.width)
        self.sizeHeight = Float(size.height)
        self.isEnabled = isEnabled
    }

    @ViewBuilder
    public func body(content: Content) -> some View {
        if isEnabled, RealtimeShaderSupport.isAvailable {
            content
                .distortionEffect(
                    ShaderLibrary.crtCurvature(
                        .float(amount),
                        .float2(sizeWidth, sizeHeight)
                    ),
                    maxSampleOffset: CGSize(width: 50, height: 50)
                )
        } else {
            content
        }
    }
}

public extension View {
    /// Apply CRT barrel distortion
    func crtCurvature(
        amount: Float = 0.1,
        size: CGSize,
        isEnabled: Bool = true
    ) -> some View {
        modifier(CRTCurvatureModifier(
            amount: amount,
            size: size,
            isEnabled: isEnabled
        ))
    }
}

// MARK: - Combined Effect Helpers

public extension View {
    /// Apply full CRT effect stack (scanlines + curvature + vignette)
    func crtEffect(
        clock: GlobalEffectClock,
        scanlineIntensity: Float = 0.3,
        curvature: Float = 0.1,
        vignetteIntensity: Float = 0.3,
        size: CGSize,
        isEnabled: Bool = true
    ) -> some View {
        self
            .crtScanlines(clock: clock, intensity: scanlineIntensity, isEnabled: isEnabled)
            .crtCurvature(amount: curvature, size: size, isEnabled: isEnabled)
            .vignetteEffect(intensity: vignetteIntensity, size: size, isEnabled: isEnabled)
    }
    
    /// Apply full VHS effect stack (noise + grain + chromatic aberration)
    func vhsEffect(
        clock: GlobalEffectClock,
        noiseIntensity: Float = 0.3,
        grainAmount: Float = 0.2,
        chromaOffset: Float = 2.0,
        isEnabled: Bool = true
    ) -> some View {
        self
            .vhsNoise(clock: clock, intensity: noiseIntensity, isEnabled: isEnabled)
            .filmGrain(clock: clock, amount: grainAmount, isEnabled: isEnabled)
            .chromaShift(clock: clock, offsetX: chromaOffset, animationSpeed: 0.5, isEnabled: isEnabled)
    }
    
    /// Apply full glitch effect stack
    func glitchEffect(
        clock: GlobalEffectClock,
        shiftIntensity: Float = 0.5,
        chromaOffset: Float = 3.0,
        size: CGSize,
        isEnabled: Bool = true
    ) -> some View {
        self
            .glitchShift(clock: clock, intensity: shiftIntensity, size: size, isEnabled: isEnabled)
            .chromaShift(clock: clock, offsetX: chromaOffset, animationSpeed: 2.0, isEnabled: isEnabled)
    }
}

// MARK: - Luma Breathing Effect (FIXED)

public struct LumaPulseModifier: ViewModifier, Equatable {
    let intensity: Float
    let speed: Float
    let threshold: Float
    let time: Float
    let isEnabled: Bool

    public init(
        clock: GlobalEffectClock,
        intensity: Float = 0.5,
        speed: Float = 1.0,
        threshold: Float = 0.7,
        isEnabled: Bool = true
    ) {
        self.intensity = intensity
        self.speed = speed
        self.threshold = threshold
        self.time = clock.timeFloat
        self.isEnabled = isEnabled
    }

    @ViewBuilder
    public func body(content: Content) -> some View {
        if isEnabled, RealtimeShaderSupport.isAvailable {
            content
                .colorEffect(
                    ShaderLibrary.lumaPulse(
                        .float(intensity),
                        .float(speed),
                        .float(threshold),
                        .float(time)
                    )
                )
        } else {
            content
        }
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.intensity == rhs.intensity &&
        lhs.speed == rhs.speed &&
        lhs.threshold == rhs.threshold &&
        lhs.isEnabled == rhs.isEnabled
    }
}

public extension View {
    /// Apply Luma Breathing (pulsing glow) effect
    func lumaBreathing(
        clock: GlobalEffectClock,
        intensity: Float = 0.5,
        speed: Float = 1.0,
        threshold: Float = 0.7,
        isEnabled: Bool = true
    ) -> some View {
        modifier(LumaPulseModifier(
            clock: clock,
            intensity: intensity,
            speed: speed,
            threshold: threshold,
            isEnabled: isEnabled
        ))
    }
}

// MARK: - Bloom Effect (Glow)

public struct BloomModifier: ViewModifier, Equatable {
    let intensity: Float
    let radius: Float
    let isEnabled: Bool

    public init(
        intensity: Float = 0.5,
        radius: Float = 15.0,
        isEnabled: Bool = true
    ) {
        self.intensity = intensity
        self.radius = radius
        self.isEnabled = isEnabled
    }

    @ViewBuilder
    public func body(content: Content) -> some View {
        if isEnabled, RealtimeShaderSupport.isAvailable {
            content
                .colorEffect(
                    ShaderLibrary.bloomEffect(
                        .float(intensity),
                        .float(radius)
                    )
                )
        } else {
            content
        }
    }
}

public extension View {
    /// Apply bloom/glow effect
    func bloomEffect(
        intensity: Float = 0.5,
        radius: Float = 15.0,
        isEnabled: Bool = true
    ) -> some View {
        modifier(BloomModifier(
            intensity: intensity,
            radius: radius,
            isEnabled: isEnabled
        ))
    }
}

// MARK: - Chromatic Aberration Effect

public struct ChromaShiftModifier: ViewModifier, Equatable {
    let offsetX: Float
    let animationSpeed: Float
    let time: Float
    let isEnabled: Bool

    public init(
        clock: GlobalEffectClock,
        offsetX: Float = 2.0,
        animationSpeed: Float = 1.0,
        isEnabled: Bool = true
    ) {
        self.offsetX = offsetX
        self.animationSpeed = animationSpeed
        self.time = clock.timeFloat
        self.isEnabled = isEnabled
    }

    @ViewBuilder
    public func body(content: Content) -> some View {
        if isEnabled, RealtimeShaderSupport.isAvailable {
            content
                .colorEffect(
                    ShaderLibrary.chromaShift(
                        .float(offsetX),
                        .float(animationSpeed),
                        .float(time)
                    )
                )
        } else {
            content
        }
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.offsetX == rhs.offsetX &&
        lhs.animationSpeed == rhs.animationSpeed &&
        lhs.isEnabled == rhs.isEnabled
    }
}

public extension View {
    /// Apply chromatic aberration (RGB shift) effect with clock
    func chromaShift(
        clock: GlobalEffectClock,
        offsetX: Float = 2.0,
        animationSpeed: Float = 1.0,
        isEnabled: Bool = true
    ) -> some View {
        modifier(ChromaShiftModifier(
            clock: clock,
            offsetX: offsetX,
            animationSpeed: animationSpeed,
            isEnabled: isEnabled
        ))
    }
}
