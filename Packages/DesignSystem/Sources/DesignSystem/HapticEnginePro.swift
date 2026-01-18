// HapticEnginePro.swift
// Dungeon Synth Alchemy v5.0
// Advanced haptic feedback system with CoreHaptics patterns
//
// Created: January 2026

import SwiftUI
import CoreHaptics
import UIKit

// MARK: - Haptic Style Enum

/// Professional haptic feedback styles
public enum HapticStyle: Hashable {
    // Basic feedback
    case selection
    case impact(weight: UIImpactFeedbackGenerator.FeedbackStyle)
    case notification(type: UINotificationFeedbackGenerator.FeedbackType)
    case tick
    
    // Interaction feedback
    case zoomSnap
    case rotationSnap
    case edgeBounce
    case valueChange
    
    // Mode transitions
    case precisionModeEnter
    case precisionModeExit
    case focusModeEnter
    case focusModeExit
    
    // Slider feedback
    case sliderDragStart
    case sliderDragging
    case sliderZeroPoint
    case sliderEdge
    case sliderRelease
    
    // Export/processing
    case exportProgress
    case exportComplete
    case processingTick
    
    // Reset/confirm
    case resetComplete
    case confirmAction
    case cancelAction
}

// MARK: - Haptic Engine Pro

/// Advanced haptic engine with CoreHaptics support and pre-compiled patterns
@MainActor
public final class HapticEnginePro: ObservableObject {
    
    // MARK: - Singleton
    
    public static let shared = HapticEnginePro()
    
    // MARK: - Properties
    
    private var engine: CHHapticEngine?
    private var players: [HapticStyle: CHHapticPatternPlayer] = [:]
    private var supportsHaptics: Bool = false
    
    // Standard feedback generators (fallback)
    private let selectionGenerator = UISelectionFeedbackGenerator()
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private let softImpact = UIImpactFeedbackGenerator(style: .soft)
    private let notificationGenerator = UINotificationFeedbackGenerator()
    
    // MARK: - Initialization
    
    private init() {
        setupEngine()
        prepareGenerators()
    }
    
    private func setupEngine() {
        supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
        
        guard supportsHaptics else {
            print("[HapticEnginePro] Device does not support haptics")
            return
        }
        
        do {
            engine = try CHHapticEngine()
            engine?.isAutoShutdownEnabled = true
            engine?.playsHapticsOnly = true
            
            // Handle engine reset
            engine?.resetHandler = { [weak self] in
                Task { @MainActor in
                    try? self?.engine?.start()
                    self?.preparePatterns()
                }
            }
            
            // Handle engine stopped
            engine?.stoppedHandler = { reason in
                print("[HapticEnginePro] Engine stopped: \(reason)")
            }
            
            try engine?.start()
            preparePatterns()
            
        } catch {
            print("[HapticEnginePro] Engine setup error: \(error)")
        }
    }
    
    private func prepareGenerators() {
        selectionGenerator.prepare()
        lightImpact.prepare()
        mediumImpact.prepare()
        heavyImpact.prepare()
    }
    
    private func preparePatterns() {
        // Pre-compile complex patterns for instant playback
        players[.zoomSnap] = createPlayer(for: zoomSnapPattern)
        players[.rotationSnap] = createPlayer(for: rotationSnapPattern)
        players[.precisionModeEnter] = createPlayer(for: precisionModeEnterPattern)
        players[.precisionModeExit] = createPlayer(for: precisionModeExitPattern)
        players[.sliderZeroPoint] = createPlayer(for: sliderZeroPointPattern)
        players[.sliderEdge] = createPlayer(for: sliderEdgePattern)
        players[.exportComplete] = createPlayer(for: exportCompletePattern)
        players[.resetComplete] = createPlayer(for: resetCompletePattern)
    }
    
    // MARK: - Public API
    
    /// Play haptic feedback
    public func play(_ style: HapticStyle) {
        switch style {
        // Basic feedback
        case .selection:
            selectionGenerator.selectionChanged()
            
        case .impact(let weight):
            switch weight {
            case .light: lightImpact.impactOccurred()
            case .medium: mediumImpact.impactOccurred()
            case .heavy: heavyImpact.impactOccurred()
            case .rigid: rigidImpact.impactOccurred()
            case .soft: softImpact.impactOccurred()
            @unknown default: mediumImpact.impactOccurred()
            }
            
        case .notification(let type):
            notificationGenerator.notificationOccurred(type)
            
        case .tick:
            lightImpact.impactOccurred(intensity: 0.5)
            
        // Custom patterns
        case .zoomSnap, .rotationSnap, .precisionModeEnter, .precisionModeExit,
             .sliderZeroPoint, .sliderEdge, .exportComplete, .resetComplete:
            playPattern(for: style)
            
        // Compound feedback
        case .edgeBounce:
            playEdgeBounce()
            
        case .valueChange:
            lightImpact.impactOccurred(intensity: 0.6)
            
        case .focusModeEnter:
            playFocusModeEnter()
            
        case .focusModeExit:
            playFocusModeExit()
            
        case .sliderDragStart:
            mediumImpact.impactOccurred(intensity: 0.7)
            
        case .sliderDragging:
            lightImpact.impactOccurred(intensity: 0.3)
            
        case .sliderRelease:
            lightImpact.impactOccurred(intensity: 0.5)
            
        case .exportProgress:
            softImpact.impactOccurred(intensity: 0.3)
            
        case .processingTick:
            lightImpact.impactOccurred(intensity: 0.2)
            
        case .confirmAction:
            notificationGenerator.notificationOccurred(.success)
            
        case .cancelAction:
            notificationGenerator.notificationOccurred(.warning)
        }
    }
    
    /// Play continuous feedback (for dragging)
    public func playContinuous(intensity: Float, sharpness: Float, duration: TimeInterval) {
        guard supportsHaptics, let engine = engine else {
            lightImpact.impactOccurred(intensity: CGFloat(intensity))
            return
        }
        
        let event = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
            ],
            relativeTime: 0,
            duration: duration
        )
        
        do {
            let pattern = try CHHapticPattern(events: [event], parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            print("[HapticEnginePro] Continuous haptic error: \(error)")
        }
    }
    
    // MARK: - Pattern Playback
    
    private func playPattern(for style: HapticStyle) {
        guard let player = players[style] else {
            // Fallback
            mediumImpact.impactOccurred()
            return
        }
        
        do {
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            print("[HapticEnginePro] Pattern playback error: \(error)")
            mediumImpact.impactOccurred()
        }
    }
    
    private func createPlayer(for pattern: CHHapticPattern?) -> CHHapticPatternPlayer? {
        guard let pattern = pattern, let engine = engine else { return nil }
        return try? engine.makePlayer(with: pattern)
    }
    
    // MARK: - Compound Feedback
    
    private func playEdgeBounce() {
        Task {
            rigidImpact.impactOccurred(intensity: 0.6)
            try? await Task.sleep(nanoseconds: 50_000_000)
            softImpact.impactOccurred(intensity: 0.3)
        }
    }
    
    private func playFocusModeEnter() {
        Task {
            softImpact.impactOccurred(intensity: 0.4)
            try? await Task.sleep(nanoseconds: 100_000_000)
            lightImpact.impactOccurred(intensity: 0.6)
        }
    }
    
    private func playFocusModeExit() {
        Task {
            lightImpact.impactOccurred(intensity: 0.5)
            try? await Task.sleep(nanoseconds: 80_000_000)
            softImpact.impactOccurred(intensity: 0.3)
        }
    }
    
    // MARK: - Haptic Patterns
    
    private var zoomSnapPattern: CHHapticPattern? {
        let events = [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.8),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.6)
                ],
                relativeTime: 0
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.4),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.3)
                ],
                relativeTime: 0.05
            )
        ]
        return try? CHHapticPattern(events: events, parameters: [])
    }
    
    private var rotationSnapPattern: CHHapticPattern? {
        let events = [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.9),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.8)
                ],
                relativeTime: 0
            ),
            CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.3),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.2)
                ],
                relativeTime: 0.02,
                duration: 0.1
            )
        ]
        return try? CHHapticPattern(events: events, parameters: [])
    }
    
    private var precisionModeEnterPattern: CHHapticPattern? {
        var events: [CHHapticEvent] = []
        
        // Rising intensity "activation" feel
        for i in 0..<5 {
            let time = Double(i) * 0.03
            let intensity = Float(i + 1) / 5.0
            events.append(CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5)
                ],
                relativeTime: time
            ))
        }
        
        // Final "lock-in"
        events.append(CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.9)
            ],
            relativeTime: 0.18
        ))
        
        return try? CHHapticPattern(events: events, parameters: [])
    }
    
    private var precisionModeExitPattern: CHHapticPattern? {
        let events = [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.7),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5)
                ],
                relativeTime: 0
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.4),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.3)
                ],
                relativeTime: 0.08
            )
        ]
        return try? CHHapticPattern(events: events, parameters: [])
    }
    
    private var sliderZeroPointPattern: CHHapticPattern? {
        let events = [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.9),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.7)
                ],
                relativeTime: 0
            ),
            CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.4),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5)
                ],
                relativeTime: 0.02,
                duration: 0.08
            )
        ]
        return try? CHHapticPattern(events: events, parameters: [])
    }
    
    private var sliderEdgePattern: CHHapticPattern? {
        let events = [
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 1.0)
                ],
                relativeTime: 0
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.5),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.5)
                ],
                relativeTime: 0.06
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.2),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.3)
                ],
                relativeTime: 0.1
            )
        ]
        return try? CHHapticPattern(events: events, parameters: [])
    }
    
    private var exportCompletePattern: CHHapticPattern? {
        let events = [
            // Success "ding"
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.8),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.9)
                ],
                relativeTime: 0
            ),
            // Celebratory follow-up
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.6),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.6)
                ],
                relativeTime: 0.12
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.9),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.7)
                ],
                relativeTime: 0.22
            )
        ]
        return try? CHHapticPattern(events: events, parameters: [])
    }
    
    private var resetCompletePattern: CHHapticPattern? {
        let events = [
            CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.5),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.3)
                ],
                relativeTime: 0,
                duration: 0.15
            ),
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.8),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.6)
                ],
                relativeTime: 0.15
            )
        ]
        return try? CHHapticPattern(events: events, parameters: [])
    }
}

// MARK: - SwiftUI View Modifier

/// Modifier for triggering haptics on value change
public struct HapticFeedbackModifier: ViewModifier {
    let style: HapticStyle
    let trigger: Bool
    
    public func body(content: Content) -> some View {
        content
            .onChange(of: trigger) { _, _ in
                Task { @MainActor in
                    HapticEnginePro.shared.play(style)
                }
            }
    }
}

public extension View {
    /// Play haptic feedback when trigger changes
    func hapticFeedback(_ style: HapticStyle, trigger: Bool) -> some View {
        modifier(HapticFeedbackModifier(style: style, trigger: trigger))
    }
    
    /// Play haptic on tap
    func hapticOnTap(_ style: HapticStyle = .selection) -> some View {
        self.simultaneousGesture(
            TapGesture().onEnded { _ in
                Task { @MainActor in
                    HapticEnginePro.shared.play(style)
                }
            }
        )
    }
}

// MARK: - Preview

#if DEBUG
struct HapticEnginePro_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            Button("Selection") {
                Task { @MainActor in
                    HapticEnginePro.shared.play(.selection)
                }
            }
            
            Button("Zoom Snap") {
                Task { @MainActor in
                    HapticEnginePro.shared.play(.zoomSnap)
                }
            }
            
            Button("Precision Mode Enter") {
                Task { @MainActor in
                    HapticEnginePro.shared.play(.precisionModeEnter)
                }
            }
            
            Button("Export Complete") {
                Task { @MainActor in
                    HapticEnginePro.shared.play(.exportComplete)
                }
            }
        }
        .buttonStyle(.borderedProminent)
    }
}
#endif
