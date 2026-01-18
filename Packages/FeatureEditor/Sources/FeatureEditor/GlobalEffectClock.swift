// MARK: - GlobalEffectClock.swift

import QuartzCore
import SwiftUI

// MARK: - Global Effect Clock

/// Centralized time source for all shader effects
/// Provides synchronized time values for smooth, coordinated animations
public struct GlobalEffectClock {
    /// Application-wide start date (shared across all effects)
    private static let appStartDate = Date()
    /// Monotonic start time for stable shader sync
    private static let appStartTime = CACurrentMediaTime()
    
    /// Current time in seconds since app start
    public let time: TimeInterval
    
    /// Current frame date
    public let date: Date
    
    /// Initialize from TimelineView context date
    public init(date: Date) {
        self.date = date
        self.time = CACurrentMediaTime() - Self.appStartTime
    }
    
    /// Initialize from TimelineViewDefaultContext
    public init(context: TimelineViewDefaultContext) {
        self.date = context.date
        self.time = CACurrentMediaTime() - Self.appStartTime
    }
    
    /// Initialize with explicit time (for export/testing)
    public init(time: TimeInterval) {
        self.time = time
        self.date = Self.appStartDate.addingTimeInterval(time)
    }
    
    /// Initialize with zero time (static snapshot)
    public static var zero: GlobalEffectClock {
        GlobalEffectClock(time: 0)
    }
    
    // MARK: - Derived Time Values
    
    /// Time as Float (for shader parameters)
    public var timeFloat: Float {
        Float(time)
    }
    
    /// Looping time (0-1 range, loops every `period` seconds)
    public func looping(period: TimeInterval = 1.0) -> Float {
        Float(time.truncatingRemainder(dividingBy: period) / period)
    }
    
    /// Sine wave oscillation (-1 to 1)
    public func sine(frequency: Float = 1.0) -> Float {
        sin(timeFloat * frequency)
    }
    
    /// Normalized sine wave (0 to 1)
    public func sineNormalized(frequency: Float = 1.0) -> Float {
        (sin(timeFloat * frequency) + 1.0) / 2.0
    }
    
    /// Breathing pattern (smooth 0 to 1 to 0)
    public func breathing(speed: Float = 1.0) -> Float {
        abs(sin(timeFloat * speed))
    }
    
    /// Pulse pattern (periodic spike)
    public func pulse(frequency: Float = 1.0, duty: Float = 0.1) -> Float {
        let phase = (timeFloat * frequency).truncatingRemainder(dividingBy: 1.0)
        return phase < duty ? 1.0 : 0.0
    }
    
    /// Sawtooth wave (0 to 1, then reset)
    public func sawtooth(frequency: Float = 1.0) -> Float {
        (timeFloat * frequency).truncatingRemainder(dividingBy: 1.0)
    }
}

// MARK: - Effect Settings Protocol

/// Protocol for effects that use time-based animation
public protocol AnimatedEffect {
    /// Whether the effect requires animation (time parameter)
    var isAnimated: Bool { get }
    
    /// Animation speed multiplier
    var animationSpeed: Float { get }
}

// MARK: - Global Shared Clock

/// Global shared clock for synchronized effects across app
public extension GlobalEffectClock {
    private static var _current: GlobalEffectClock?

    /// Get or create current global clock
    static func current() -> GlobalEffectClock {
        if let existing = _current {
            let now = CACurrentMediaTime()
            let existingTime = Self.appStartTime + existing.time
            if abs(now - existingTime) < 1.0 / 60.0 {
                return existing
            }
        }
        let newClock = GlobalEffectClock(date: Date())
        _current = newClock
        return newClock
    }
}

// MARK: - Convenience Extensions

public extension GlobalEffectClock {
    /// Calculate Luma Breathing amount
    func lumaBreathingAmount(speed: Float, intensity: Float) -> Float {
        breathing(speed: speed) * intensity
    }
    
    /// Calculate VHS noise seed
    func vhsNoiseSeed(speed: Float) -> Float {
        timeFloat * speed
    }
    
    /// Calculate CRT scanline phase
    func crtScanlinePhase(speed: Float) -> Float {
        sawtooth(frequency: speed * 60.0) // 60 lines per second at speed 1.0
    }
    
    /// Calculate glitch trigger probability
    func glitchTrigger(frequency: Float, probability: Float) -> Bool {
        let phase = pulse(frequency: frequency, duty: probability)
        return phase > 0.5
    }
}

// MARK: - Preview Helper

#if DEBUG
/// Preview wrapper that provides a clock
public struct ClockPreview<Content: View>: View {
    let content: (GlobalEffectClock) -> Content
    
    public init(@ViewBuilder content: @escaping (GlobalEffectClock) -> Content) {
        self.content = content
    }
    
    public var body: some View {
        TimelineView(.animation) { context in
            content(GlobalEffectClock(context: context))
        }
    }
}
#endif
