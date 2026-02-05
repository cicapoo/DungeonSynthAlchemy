import SwiftUI
import ImageProcessing

// MARK: - Theme Colors (matching EditorToolbar)
private enum DitherTheme {
    static let secondaryText = Color.white.opacity(0.6)
    static let active = Color.white
    static let accent = Color(red: 226/255, green: 63/255, blue: 63/255)
    static let segmentBackground = Color(red: 28/255, green: 28/255, blue: 31/255)
}

// MARK: - Dither Controls (v4.8.1 Unified)
// Uses EditorSlider style matching other panels
public struct BayerDitherControls: View {
    @Bindable var store: EditorStore

    public init(store: EditorStore) {
        self._store = Bindable(store)
    }

    public var body: some View {
        VStack(spacing: 12) {
            // Dither Strength
            DitherSlider(
                label: "Strength",
                value: Binding(
                    get: { Double(store.ditherSettings.strength) },
                    set: { store.ditherSettings.strength = Float($0) }
                ),
                range: 0.0...2.0,
                step: 0.05
            )

            // Saturation Boost
            DitherSlider(
                label: "Saturation",
                value: Binding(
                    get: { Double(store.ditherSettings.saturationBoost) },
                    set: { store.ditherSettings.saturationBoost = Float($0) }
                ),
                range: 0.0...1.0,
                step: 0.05
            )

            // Matrix Size (только 4x4)
            HStack {
                Text("Matrix")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(DitherTheme.secondaryText)

                Spacer()

                Text("4×4")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(DitherTheme.active)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.ditherSettings)
    }
}

// MARK: - Dither Slider Component (matching EditorSlider style)
private struct DitherSlider: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(label)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(DitherTheme.secondaryText)
                Spacer()
                Text(String(format: "%.1f", value))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(DitherTheme.active)
            }

            Slider(value: $value, in: range, step: step)
                .tint(DitherTheme.accent)
        }
    }
}

// MARK: - v4.8.1: DitherPaletteSelector & BayerPatternPreview REMOVED
// Palette selection is now done in the Palette tab using ProcessingSettings.palette
// DitherEffect uses the main palette from the Palette tab

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        BayerDitherControls(store: EditorStore())
            .padding()
    }
    .preferredColorScheme(.dark)
}