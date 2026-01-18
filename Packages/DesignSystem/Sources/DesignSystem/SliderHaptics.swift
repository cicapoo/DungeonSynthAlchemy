import CoreHaptics
import Foundation

#if canImport(UIKit)
import UIKit
#endif

public enum SliderHapticStyle {
  case grain
  case erosion
  case tonal
  case detail
  case selection
  #if canImport(UIKit)
  case impact(UIImpactFeedbackGenerator.FeedbackStyle, intensity: Double)
  #else
  case impact(String, intensity: Double)
  #endif
  case continuous(position: Double, total: Double)
  case tick(interval: Double, position: Double)
}

public final class SliderHaptics {
  public static let shared = SliderHaptics()

  private let supportsHaptics: Bool
  private var engine: CHHapticEngine?
  private var continuousPlayer: CHHapticPatternPlayer?
  private var lastFireTime: CFTimeInterval = 0
  private let minInterval: CFTimeInterval = 0.02

  private init() {
    supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    guard supportsHaptics else { return }
    engine = try? CHHapticEngine()
    try? engine?.start()
  }
  
  deinit {
    stopContinuousFeedback()
  }

  public func play(style: SliderHapticStyle, value: Int, range: ClosedRange<Int>) {
    guard supportsHaptics else { return }
    
    switch style {
    case .selection:
      playSelection()
    case .impact(let impactStyle, let intensity):
      playImpact(impactStyle, intensity: intensity)
    case .continuous(let position, let total):
      playContinuous(position, total: total)
    case .tick(let interval, let position):
      playTick(interval, position: position, value: value, range: range)
    default:
      playLegacyHaptic(style: style, value: value, range: range)
    }
  }
  
  // MARK: - New Haptic Methods
  
  /// Непрерывная тактильная обратная связь (для слайдеров)
  public func playContinuous(_ position: Double, total: Double) {
    guard supportsHaptics else { return }
    
    let intensity = Float(position / total)
    let sharpness = Float(1.0 - abs(intensity - 0.5) * 2.0)
    
    let parameters = [
      CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
      CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
    ]
    
    do {
      let event = CHHapticEvent(
        eventType: .hapticContinuous,
        parameters: parameters,
        relativeTime: 0,
        duration: 0.3
      )
      
      let pattern = try CHHapticPattern(events: [event], parameters: [])
      continuousPlayer = try engine?.makePlayer(with: pattern)
      try continuousPlayer?.start(atTime: 0)
    } catch {
      print("Failed to play continuous haptics: \(error)")
    }
  }
  
  /// Тактильная обратная связь для отметок
  public func playTick(_ interval: Double, position: Double, value: Int, range: ClosedRange<Int>) {
    let tickPosition = position.truncatingRemainder(dividingBy: interval)
    if tickPosition < interval * 0.1 || tickPosition > interval * 0.9 {
      playImpact(.medium, intensity: 0.7)
    }
  }
  
  /// Остановка непрерывной тактильной обратной связи
  public func stopContinuousFeedback() {
    try? continuousPlayer?.stop(atTime: 0)
    continuousPlayer = nil
  }
  
  // MARK: - Private Methods
  
  private func playSelection() {
    #if canImport(UIKit)
    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    #endif
  }
  
  #if canImport(UIKit)
  private func playImpact(_ style: UIImpactFeedbackGenerator.FeedbackStyle, intensity: Double) {
    let generator = UIImpactFeedbackGenerator(style: style)
    generator.impactOccurred(intensity: intensity)
  }
  #endif
  
  private func playLegacyHaptic(style: SliderHapticStyle, value: Int, range: ClosedRange<Int>) {
    let now = CFAbsoluteTimeGetCurrent()
    if now - lastFireTime < minInterval { return }
    lastFireTime = now

    let span = Double(range.upperBound - range.lowerBound)
    let normalized = span > 0 ? Double(value - range.lowerBound) / span : 0
    let (intensity, sharpness) = parameters(for: style, normalized: normalized)

    let intensityParam = CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity)
    let sharpnessParam = CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
    let event = CHHapticEvent(eventType: .hapticTransient, parameters: [intensityParam, sharpnessParam], relativeTime: 0)

    guard let pattern = try? CHHapticPattern(events: [event], parameters: []) else { return }
    guard let player = try? engine?.makePlayer(with: pattern) else { return }
    try? player.start(atTime: 0)
  }

  private func parameters(for style: SliderHapticStyle, normalized: Double) -> (Float, Float) {
    let norm = Float(max(0, min(1, normalized)))
    let jitter = Float.random(in: -0.08...0.08)

    switch style {
    case .grain:
      let intensity = min(1, 0.35 + norm * 0.65 + jitter)
      let sharpness = min(1, 0.85 + jitter * 0.5)
      return (max(0.1, intensity), max(0.2, sharpness))
    case .erosion:
      let intensity = min(1, 0.25 + norm * 0.55 + jitter)
      let sharpness = min(1, 0.6 + jitter * 0.4)
      return (max(0.1, intensity), max(0.2, sharpness))
    case .detail:
      let intensity = min(1, 0.2 + norm * 0.4 + jitter)
      let sharpness = min(1, 0.55 + jitter * 0.3)
      return (max(0.08, intensity), max(0.2, sharpness))
    case .tonal:
      let intensity = min(1, 0.15 + norm * 0.25 + jitter * 0.5)
      let sharpness = min(1, 0.3 + jitter * 0.3)
      return (max(0.05, intensity), max(0.1, sharpness))
    default:
      // Новые case-ы используют другие методы
      return (0.5, 0.5)
    }
  }
}
