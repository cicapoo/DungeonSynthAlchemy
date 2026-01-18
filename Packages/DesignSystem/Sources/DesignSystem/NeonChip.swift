// NeonChip.swift
// Neon-styled toggle chip for iOS 26
//
// A retro-futuristic toggle chip with neon glow effects.
// Supports both standard and spatial UI contexts.

import SwiftUI

/// Neon-styled toggle chip control
public struct NeonChip: View {
    let label: String
    @Binding var isOn: Bool
    let isSpatial: Bool

    public init(
        label: String,
        isOn: Binding<Bool>,
        isSpatial: Bool = false
    ) {
        self.label = label
        self._isOn = isOn
        self.isSpatial = isSpatial
    }

    private var chipHeight: CGFloat {
        isSpatial ? 36 : 28
    }

    private var fontSize: CGFloat {
        isSpatial ? 12 : 10
    }

    public var body: some View {
        Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                isOn.toggle()
            }
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
        } label: {
            HStack(spacing: isSpatial ? 8 : 6) {
                // Indicator
                Circle()
                    .fill(isOn ? iOS26Theme.acidAccent : iOS26Theme.secondaryAccent)
                    .frame(width: isSpatial ? 10 : 8, height: isSpatial ? 10 : 8)
                    .shadow(
                        color: isOn ? iOS26Theme.acidAccent.opacity(0.6) : .clear,
                        radius: isSpatial ? 6 : 4
                    )

                // Label
                Text(label.uppercased())
                    .font(.system(size: fontSize, weight: .semibold, design: .monospaced))
                    .foregroundStyle(isOn ? iOS26Theme.textPrimary : iOS26Theme.textSecondary)
            }
            .padding(.horizontal, isSpatial ? 14 : 10)
            .frame(height: chipHeight)
            .background(
                Capsule()
                    .fill(iOS26Theme.voidBackground)
                    .overlay(
                        Capsule()
                            .stroke(
                                isOn ? iOS26Theme.acidAccent.opacity(0.5) : iOS26Theme.secondaryAccent.opacity(0.3),
                                lineWidth: 1
                            )
                    )
            )
            .shadow(
                color: isOn ? iOS26Theme.acidAccent.opacity(0.3) : .clear,
                radius: isSpatial ? 8 : 5
            )
        }
        .buttonStyle(.plain)
    }
}

#if DEBUG
struct NeonChip_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 16) {
            NeonChip(label: "Color Mode", isOn: .constant(true))
            NeonChip(label: "Invert", isOn: .constant(false))
            NeonChip(label: "Spatial", isOn: .constant(true), isSpatial: true)
        }
        .padding(32)
        .background(iOS26Theme.pureBlack)
        .previewLayout(.sizeThatFits)
    }
}
#endif
