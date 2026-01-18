import SwiftUI
import DesignSystem
import ImageProcessing

public struct ToolbarView: View {
    @Bindable var editorData: EditorDataModel
    @Bindable var uiState: EditorUIState

    private var currentEffectMode: MainEffectMode {
        editorData.settings.mainEffectMode
    }

    public init(editorData: EditorDataModel, uiState: EditorUIState) {
        self.editorData = editorData
        self.uiState = uiState
    }

    public var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                ForEach(ToolPanel.allCases) { panel in
                    if panel.isVisible(for: currentEffectMode) {
                        toolButton(for: panel)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .ios26Material(.ultraThin)
            .cornerRadius(iOS26Theme.cornerRadiusL)
            .overlay(
                RoundedRectangle(cornerRadius: iOS26Theme.cornerRadiusL)
                    .stroke(iOS26Theme.secondaryAccent.opacity(0.3), lineWidth: 0.5)
            )

            // FX Panel
            fxPanel
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
        }
        .padding(.bottom, 8)
    }

    private func toolButton(for panel: ToolPanel) -> some View {
        Button(action: {
            withAnimation(iOS26Theme.animationSpring) {
                uiState.activeToolPanel = panel
                uiState.isToolbarExpanded = true
            }
        }) {
            Text(panel.displayName)
                .font(.system(.subheadline, design: .rounded))
                .fontWeight(.semibold)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    uiState.activeToolPanel == panel
                        ? Color.white.opacity(0.15)
                        : Color.clear
                )
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private var fxPanel: some View {
        VStack(spacing: 16) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 3), spacing: 16) {
                ForEach(PostEffectType.allCases) { effect in
                    CompactToggle(
                        title: effect.displayName,
                        isOn: Binding(
                            get: { editorData.settings.postEffects.isActive(effect) },
                            set: { isActive in
                                editorData.settings.postEffects.setActive(effect, isActive: isActive)
                                editorData.scheduleProcessing()
                            }
                        ),
                        labelFont: .system(size: 10, weight: .bold),
                        labelColor: iOS26Theme.acidAccent,
                        tint: iOS26Theme.acidAccent,
                        width: 80
                    )
                }
            }

            // Sliders for active effects
            if editorData.settings.postEffects.isActive(.bloom) {
                CompactSlider(
                    title: "Bloom",
                    value: Binding(
                        get: { Int(editorData.settings.postEffects.bloom.intensity * 100) },
                        set: { editorData.settings.postEffects.bloom.intensity = Float($0) / 100.0
                               editorData.scheduleProcessing() }
                    ),
                    range: 0...100,
                    labelFont: .system(size: 10),
                    labelColor: iOS26Theme.acidAccent,
                    tint: iOS26Theme.acidAccent
                )
            }

            if editorData.settings.postEffects.isActive(.vignette) {
                CompactSlider(
                    title: "Vignette",
                    value: Binding(
                        get: { Int(editorData.settings.postEffects.vignette.intensity * 100) },
                        set: { editorData.settings.postEffects.vignette.intensity = Float($0) / 100.0
                               editorData.scheduleProcessing() }
                    ),
                    range: 0...100,
                    labelFont: .system(size: 10),
                    labelColor: iOS26Theme.acidAccent,
                    tint: iOS26Theme.acidAccent
                )
            }

            if editorData.settings.postEffects.isActive(.grain) {
                CompactSlider(
                    title: "Grain",
                    value: Binding(
                        get: { Int(editorData.settings.postEffects.grain.amount * 100) },
                        set: { editorData.settings.postEffects.grain.amount = Float($0) / 100.0
                               editorData.scheduleProcessing() }
                    ),
                    range: 0...100,
                    labelFont: .system(size: 10),
                    labelColor: iOS26Theme.acidAccent,
                    tint: iOS26Theme.acidAccent
                )
            }

            if editorData.settings.postEffects.isActive(.scanlines) {
                CompactSlider(
                    title: "Scanlines",
                    value: Binding(
                        get: { Int(editorData.settings.postEffects.scanlines.intensity * 100) },
                        set: { editorData.settings.postEffects.scanlines.intensity = Float($0) / 100.0
                               editorData.scheduleProcessing() }
                    ),
                    range: 0...100,
                    labelFont: .system(size: 10),
                    labelColor: iOS26Theme.acidAccent,
                    tint: iOS26Theme.acidAccent
                )
            }

            if editorData.settings.postEffects.isActive(.crt) {
                CompactSlider(
                    title: "CRT",
                    value: Binding(
                        get: { Int(editorData.settings.postEffects.crt.intensity * 100) },
                        set: { editorData.settings.postEffects.crt.intensity = Float($0) / 100.0
                               editorData.scheduleProcessing() }
                    ),
                    range: 0...100,
                    labelFont: .system(size: 10),
                    labelColor: iOS26Theme.acidAccent,
                    tint: iOS26Theme.acidAccent
                )
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}

struct ToolbarView_Previews: PreviewProvider {
    static var previews: some View {
        let editorData = EditorDataModel()
        let uiState = EditorUIState()
        return ToolbarView(editorData: editorData, uiState: uiState)
            .background(iOS26Theme.pureBlack)
            .previewDevice("iPhone 15 Pro")
    }
}