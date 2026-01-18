// SynthKnob.swift
// Synthesizer-style circular knob control for iOS 26
//
// A retro-style knob control inspired by analog synthesizers.
// Supports both standard and spatial UI contexts.

import SwiftUI

/// Synthesizer-style circular knob control
public struct SynthKnob: View {
    let title: String
    @Binding var value: Float
    let range: ClosedRange<Float>
    let isSpatial: Bool

    @State private var isDragging = false
    @GestureState private var dragOffset: CGFloat = 0

    public init(
        title: String,
        value: Binding<Float>,
        range: ClosedRange<Float>,
        isSpatial: Bool = false
    ) {
        self.title = title
        self._value = value
        self.range = range
        self.isSpatial = isSpatial
    }

    private var knobSize: CGFloat {
        isSpatial ? 72 : 56
    }

    private var normalizedValue: Double {
        Double((value - range.lowerBound) / (range.upperBound - range.lowerBound))
    }

    private var rotation: Double {
        // Rotate from -135° to +135° (270° total range)
        -135 + normalizedValue * 270
    }

    public var body: some View {
        VStack(spacing: isSpatial ? 8 : 6) {
            // Knob
            ZStack {
                // Background ring
                Circle()
                    .stroke(
                        iOS26Theme.secondaryAccent.opacity(0.3),
                        lineWidth: isSpatial ? 4 : 3
                    )

                // Value arc
                Circle()
                    .trim(from: 0, to: normalizedValue)
                    .stroke(
                        iOS26Theme.acidAccent,
                        style: StrokeStyle(
                            lineWidth: isSpatial ? 4 : 3,
                            lineCap: .round
                        )
                    )
                    .rotationEffect(.degrees(-135))

                // Knob body
                Circle()
                    .fill(iOS26Theme.voidBackground)
                    .overlay(
                        Circle()
                            .stroke(
                                isDragging ? iOS26Theme.acidAccent : iOS26Theme.secondaryAccent,
                                lineWidth: 2
                            )
                    )
                    .padding(isSpatial ? 8 : 6)

                // Indicator line
                Rectangle()
                    .fill(iOS26Theme.acidAccent)
                    .frame(width: 2, height: knobSize * 0.25)
                    .offset(y: -knobSize * 0.15)
                    .rotationEffect(.degrees(rotation))
            }
            .frame(width: knobSize, height: knobSize)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        isDragging = true
                        let sensitivity: Float = isSpatial ? 0.003 : 0.005
                        let delta = Float(-gesture.translation.height) * sensitivity
                        let rangeSpan = range.upperBound - range.lowerBound
                        let newValue = value + delta * rangeSpan
                        value = min(max(newValue, range.lowerBound), range.upperBound)
                    }
                    .onEnded { _ in
                        isDragging = false
                        let generator = UIImpactFeedbackGenerator(style: .light)
                        generator.impactOccurred()
                    }
            )
            .animation(.spring(response: 0.2, dampingFraction: 0.8), value: isDragging)

            // Title
            Text(title.uppercased())
                .font(.system(size: isSpatial ? 10 : 8, weight: .semibold, design: .monospaced))
                .foregroundStyle(iOS26Theme.textSecondary)

            // Value
            Text(String(format: "%.0f", value))
                .font(.system(size: isSpatial ? 14 : 11, weight: .bold, design: .monospaced))
                .foregroundStyle(isDragging ? iOS26Theme.acidAccent : iOS26Theme.textPrimary)
        }
    }
}

#if DEBUG
struct SynthKnob_Previews: PreviewProvider {
    static var previews: some View {
        HStack(spacing: 24) {
            SynthKnob(
                title: "Brightness",
                value: .constant(50),
                range: -100...100
            )

            SynthKnob(
                title: "Contrast",
                value: .constant(128),
                range: 0...255
            )

            SynthKnob(
                title: "Saturation",
                value: .constant(1.0),
                range: 0...2,
                isSpatial: true
            )
        }
        .padding(32)
        .background(iOS26Theme.pureBlack)
        .previewLayout(.sizeThatFits)
    }
}
#endif
