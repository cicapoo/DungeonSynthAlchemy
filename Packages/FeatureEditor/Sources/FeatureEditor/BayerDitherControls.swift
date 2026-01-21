import SwiftUI
import DesignSystem
import ImageProcessing

// MARK: - Bayer Dither Controls
public struct BayerDitherControls: View {
    @Bindable var store: EditorStore

    public init(store: EditorStore) {
        self._store = Bindable(store)
    }

    public var body: some View {
        VStack(spacing: 16) {
            // Dither Strength
            ParameterControl(
                title: "Dither Strength",
                value: $store.bayerDitherSettings.strength,
                range: 0.0...2.0,
                format: "%.2f"
            )
            .padding(.horizontal)

            // Saturation Boost
            ParameterControl(
                title: "Saturation Boost",
                value: $store.bayerDitherSettings.saturationBoost,
                range: 0.0...1.0,
                format: "%.2f"
            )
            .padding(.horizontal)

            // Matrix Size
            Picker("Matrix Size", selection: $store.bayerDitherSettings.matrixSize) {
                Text("4×4").tag(UInt32(4))
                Text("8×8").tag(UInt32(8))
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            // Palette Selector
            PaletteSelector(
                selectedPalette: $store.bayerDitherSettings.palette,
                availablePalettes: BayerDitherSettings.PastelPalette.allCases
            )
            .padding(.horizontal)

            // Pattern Preview
            BayerPatternPreview(
                matrixSize: Int(store.bayerDitherSettings.matrixSize),
                strength: store.bayerDitherSettings.strength
            )
            .frame(height: 120)
            .padding(.horizontal)
        }
        .animation(.easeInOut(duration: 0.2), value: store.bayerDitherSettings)
        .onAppear {
            HapticEnginePro.shared.play(.impact(weight: .medium))
        }
    }
}

// MARK: - Parameter Control Component
public struct ParameterControl: View {
    let title: String
    @Binding var value: Float
    let range: ClosedRange<Float>
    let format: String

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Text(String(format: format, value))
                    .font(.caption)
                    .foregroundColor(.accentColor)
            }

            ProSlider(
                value: Binding(
                    get: { Double(value) },
                    set: { newValue in value = Float(newValue) }
                ),
                in: Double(range.lowerBound)...Double(range.upperBound),
                step: 0.01,
                label: title
            )
            .frame(height: 44)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(iOS26Theme.secondaryAccent.opacity(0.5), lineWidth: 1)
            )
        }
    }
}

// MARK: - Bayer Pattern Preview
public struct BayerPatternPreview: View {
    let matrixSize: Int
    let strength: Float

    private var gridSize: Int { matrixSize * 4 }
    private var cellWidthMultiplier: CGFloat { 1.0 / CGFloat(gridSize) }

    public var body: some View {
        ZStack {
            // Background gradient
            LinearGradient(
                colors: [Color(uiColor: .systemBackground), Color(uiColor: .secondarySystemBackground)],
                startPoint: .top,
                endPoint: .bottom
            )
            .cornerRadius(12)

            // Simple placeholder for now
            Text("Bayer Pattern Preview")
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 120)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(iOS26Theme.secondaryAccent.opacity(0.3), lineWidth: 1)
        )
        .padding(1)
    }
}

// MARK: - Palette Selector Component
public struct PaletteSelector: View {
    @Binding var selectedPalette: BayerDitherSettings.PastelPalette
    let availablePalettes: [BayerDitherSettings.PastelPalette]

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Color Palette")
                .font(.caption)
                .foregroundColor(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(availablePalettes, id: \.self) { palette in
                        Button(action: {
                            withAnimation {
                                selectedPalette = palette
                                HapticEnginePro.shared.play(.impact(weight: .light))
                            }
                        }) {
                            PaletteSwatch(
                                colors: palette.colors.map { Color(red: Double($0.x), green: Double($0.y), blue: Double($0.z)) },
                                isSelected: selectedPalette == palette
                            )
                        }
                        .frame(width: 80, height: 60)
                        .contextMenu(menuItems: {
                            Button(action: { copyPaletteColors(palette) }) {
                                Label("Copy Colors", systemImage: "doc.on.doc")
                            }
                        })
                    }

                    // Custom palette button
                    Button(action: { showCustomPaletteEditor() }) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(iOS26Theme.voidBackground)
                                .frame(width: 80, height: 60)

                            VStack {
                                Image(systemName: "plus")
                                    .font(.headline)
                                    .foregroundColor(iOS26Theme.textPrimary)
                                Text("Custom")
                                    .font(.caption2)
                                    .foregroundColor(iOS26Theme.textSecondary)
                            }
                        }
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                .padding(.horizontal, 4)
            }
        }
    }

    private func copyPaletteColors(_ palette: BayerDitherSettings.PastelPalette) {
        let colorsText = palette.colors.map { color in
            String(format: "rgba(%.0f, %.0f, %.0f, 1.0)", color.x * 255, color.y * 255, color.z * 255)
        }.joined(separator: ", ")

        UIPasteboard.general.string = colorsText
        HapticEnginePro.shared.play(.confirmAction)
    }

    private func showCustomPaletteEditor() {
        // TODO: Implement custom palette editor
        print("Custom palette editor not implemented yet")
    }
}

#Preview {
    BayerDitherControls(store: EditorStore())
}