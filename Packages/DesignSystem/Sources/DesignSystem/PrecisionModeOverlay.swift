// PrecisionModeOverlay.swift
// Dungeon Synth Alchemy v5.0
// Full-screen precision adjustment mode with circular control
//
// Created: January 2026

import SwiftUI

// MARK: - Precision Mode Overlay

/// Full-screen overlay for precise value adjustment with circular control
public struct PrecisionModeOverlay: View {
    @Binding var isActive: Bool
    @Binding var value: Double
    let range: ClosedRange<Double>
    let label: String
    let unit: String
    let step: Double
    let accentColor: Color
    let formatValue: (Double) -> String
    
    @State private var dragStartValue: Double = 0
    @State private var isDragging = false
    @GestureState private var dragOffset: CGFloat = 0
    
    public init(
        isActive: Binding<Bool>,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        label: String,
        unit: String = "",
        step: Double = 1.0,
        accentColor: Color = iOS26Theme.acidAccent,
        formatValue: @escaping (Double) -> String = { String(format: "%.1f", $0) }
    ) {
        self._isActive = isActive
        self._value = value
        self.range = range
        self.label = label
        self.unit = unit
        self.step = step
        self.accentColor = accentColor
        self.formatValue = formatValue
    }
    
    public var body: some View {
        ZStack {
            // Dimmed background
            Color.black.opacity(isActive ? 0.92 : 0)
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.3), value: isActive)
                .onTapGesture {
                    dismissOverlay()
                }
            
            if isActive {
                VStack(spacing: 40) {
                    // Large value display
                    valueDisplay
                    
                    // Label
                    Text(label.uppercased())
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .tracking(3)
                    
                    // Circular precision control
                    circularControl
                    
                    // Fine adjustment buttons
                    fineAdjustmentButtons
                    
                    // Exit hint
                    Text("Tap anywhere to exit")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .padding(.top, 20)
                }
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.85).combined(with: .opacity),
                    removal: .scale(scale: 0.9).combined(with: .opacity)
                ))
            }
        }
        .onChange(of: isActive) { _, newValue in
            if newValue {
                Task { @MainActor in
                    HapticEnginePro.shared.play(.precisionModeEnter)
                }
            }
        }
    }
    
    // MARK: - Value Display
    
    private var valueDisplay: some View {
        HStack(alignment: .lastTextBaseline, spacing: 4) {
            Text(formatValue(value))
                .font(.system(size: 72, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(accentColor)
                .contentTransition(.numericText(value: value))
                .animation(.spring(response: 0.3), value: value)
            
            if !unit.isEmpty {
                Text(unit)
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(accentColor.opacity(0.7))
            }
        }
    }
    
    // MARK: - Circular Control
    
    private var circularControl: some View {
        ZStack {
            // Track background
            Circle()
                .strokeBorder(.white.opacity(0.15), lineWidth: 6)
                .frame(width: 220, height: 220)
            
            // Value arc
            Circle()
                .trim(from: 0, to: normalizedValue)
                .stroke(
                    accentColor,
                    style: StrokeStyle(lineWidth: 8, lineCap: .round)
                )
                .frame(width: 220, height: 220)
                .rotationEffect(.degrees(-90))
                .shadow(color: accentColor.opacity(0.4), radius: 8)
            
            // Tick marks
            ForEach(0..<12, id: \.self) { i in
                Rectangle()
                    .fill(.white.opacity(i % 3 == 0 ? 0.4 : 0.15))
                    .frame(width: 2, height: i % 3 == 0 ? 12 : 6)
                    .offset(y: -100)
                    .rotationEffect(.degrees(Double(i) * 30))
            }
            
            // Thumb indicator
            Circle()
                .fill(accentColor)
                .frame(width: 28, height: 28)
                .shadow(color: accentColor.opacity(0.6), radius: 12)
                .offset(y: -110)
                .rotationEffect(.degrees(normalizedValue * 360 - 90))
                .animation(.spring(response: 0.25, dampingFraction: 0.7), value: normalizedValue)
            
            // Center value (percentage)
            VStack(spacing: 4) {
                Text("\(Int(normalizedValue * 100))%")
                    .font(.system(size: 32, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                
                Text("of range")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .gesture(circularDragGesture)
    }
    
    private var circularDragGesture: some Gesture {
        DragGesture()
            .onChanged { gesture in
                if !isDragging {
                    isDragging = true
                    dragStartValue = value
                    Task { @MainActor in
                        HapticEnginePro.shared.play(.sliderDragStart)
                    }
                }
                
                // Calculate angle from center
                let center = CGPoint(x: 110, y: 110)
                let location = gesture.location
                let vector = CGPoint(x: location.x - center.x, y: location.y - center.y)
                var angle = atan2(vector.y, vector.x) + .pi / 2
                
                // Normalize to 0-2π
                if angle < 0 { angle += 2 * .pi }
                
                // Convert to value
                let normalized = angle / (2 * .pi)
                let newValue = range.lowerBound + normalized * (range.upperBound - range.lowerBound)
                
                // Apply step snapping
                let steppedValue = round(newValue / step) * step
                let clampedValue = min(max(steppedValue, range.lowerBound), range.upperBound)
                
                // Check for zero crossing or edge
                if abs(clampedValue) < step && abs(value) >= step {
                    Task { @MainActor in
                        HapticEnginePro.shared.play(.sliderZeroPoint)
                    }
                } else if clampedValue == range.lowerBound || clampedValue == range.upperBound {
                    if value != clampedValue {
                        Task { @MainActor in
                            HapticEnginePro.shared.play(.sliderEdge)
                        }
                    }
                }
                
                value = clampedValue
            }
            .onEnded { _ in
                isDragging = false
                Task { @MainActor in
                    HapticEnginePro.shared.play(.sliderRelease)
                }
            }
    }
    
    // MARK: - Fine Adjustment Buttons
    
    private var fineAdjustmentButtons: some View {
        HStack(spacing: 32) {
            // Large decrement
            adjustmentButton(delta: -step * 10, icon: "minus.circle.fill", size: .large)
            
            // Small decrement
            adjustmentButton(delta: -step, icon: "minus", size: .small)
            
            // Reset to zero/default
            Button {
                withAnimation(.spring(response: 0.3)) {
                    value = 0
                }
                Task { @MainActor in
                    HapticEnginePro.shared.play(.resetComplete)
                }
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(.white.opacity(0.15), in: Circle())
            }
            
            // Small increment
            adjustmentButton(delta: step, icon: "plus", size: .small)
            
            // Large increment
            adjustmentButton(delta: step * 10, icon: "plus.circle.fill", size: .large)
        }
    }
    
    private enum ButtonSize {
        case small, large
        
        var iconSize: CGFloat {
            switch self {
            case .small: return 18
            case .large: return 24
            }
        }
        
        var frameSize: CGFloat {
            switch self {
            case .small: return 44
            case .large: return 52
            }
        }
    }
    
    @ViewBuilder
    private func adjustmentButton(delta: Double, icon: String, size: ButtonSize) -> some View {
        Button {
            let newValue = min(max(value + delta, range.lowerBound), range.upperBound)
            withAnimation(.spring(response: 0.2)) {
                value = newValue
            }
            
            // Haptic feedback
            if newValue == range.lowerBound || newValue == range.upperBound {
                Task { @MainActor in
                    HapticEnginePro.shared.play(.sliderEdge)
                }
            } else if abs(newValue) < step && abs(value) >= step {
                Task { @MainActor in
                    HapticEnginePro.shared.play(.sliderZeroPoint)
                }
            } else {
                Task { @MainActor in
                    HapticEnginePro.shared.play(.tick)
                }
            }
        } label: {
            Image(systemName: icon)
                .font(.system(size: size.iconSize, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: size.frameSize, height: size.frameSize)
                .background(.white.opacity(0.1), in: Circle())
        }
    }
    
    // MARK: - Helpers
    
    private var normalizedValue: Double {
        (value - range.lowerBound) / (range.upperBound - range.lowerBound)
    }
    
    private func dismissOverlay() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            isActive = false
        }
        Task { @MainActor in
            HapticEnginePro.shared.play(.precisionModeExit)
        }
    }
}

// MARK: - Preview

#if DEBUG
struct PrecisionModeOverlay_Previews: PreviewProvider {
    struct PreviewContainer: View {
        @State private var isActive = true
        @State private var value: Double = 25
        
        var body: some View {
            ZStack {
                Color.gray.ignoresSafeArea()
                
                Button("Open Precision Mode") {
                    isActive = true
                }
                
                PrecisionModeOverlay(
                    isActive: $isActive,
                    value: $value,
                    range: -100...100,
                    label: "Brightness",
                    unit: "%",
                    step: 1.0
                )
            }
        }
    }
    
    static var previews: some View {
        PreviewContainer()
            .preferredColorScheme(.dark)
    }
}
#endif
