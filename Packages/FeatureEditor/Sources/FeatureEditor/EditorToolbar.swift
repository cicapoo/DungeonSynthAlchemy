// EditorToolbar.swift
// Dungeon Synth Alchemy - Professional Editor Toolbar
//
// iOS Photos/Lightroom style bottom navigation with 4 tabs:
// - Effects (Mutually Exclusive: Dither, ASCII, Glitch)
// - Palette (Color lookup swatches)
// - Adjustments (Brightness, Contrast, Detail, Bloom)
// - Scanlines (Overlay)
//
// Visual Style: Dark Mode, SF Mono values, SF Pro labels
// Swift 6 / iOS 17+ / SwiftUI
//
// Performance Optimizations (v4.7.1):
// - Static color constants instead of hex parsing per frame
// - LazyHStack for horizontal scrolling lists
// - Cached haptic feedback generators
// - View identity with .id() for stable tab buttons
//
// Created: January 15, 2026

import SwiftUI
import UIKit
import ImageProcessing

// MARK: - Static Theme Colors (Performance)
// Pre-computed colors to avoid hex parsing on every frame

private enum ToolbarTheme {
    static let background = Color(red: 11/255, green: 11/255, blue: 12/255)
    static let surface = Color(red: 18/255, green: 18/255, blue: 20/255)
    static let segmentBackground = Color(red: 28/255, green: 28/255, blue: 31/255)
    static let active = Color.white
    static let inactive = Color.white.opacity(0.5)
    static let secondaryText = Color.white.opacity(0.6)
    static let accent = Color(red: 226/255, green: 63/255, blue: 63/255)
    static let accentFill = Color(red: 86/255, green: 30/255, blue: 30/255)
    static let separator = Color.white.opacity(0.08)
}

// MARK: - Cached Haptic Generators

private let lightHaptic = UIImpactFeedbackGenerator(style: .light)
private let mediumHaptic = UIImpactFeedbackGenerator(style: .medium)

// MARK: - Main Toolbar View

public struct EditorToolbar: View {
    @Bindable var store: EditorStore

    // MARK: - Layout Constants

    private let tabBarHeight: CGFloat = 56
    private let controlPanelHeight: CGFloat = 220
    private let touchTargetMin: CGFloat = 48
    
    public init(store: EditorStore) {
        self.store = store
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            // Icon Row
            tabBar
                .frame(height: tabBarHeight)

            // Control Panel (Dynamic content based on selected tab)
            controlPanel
                .frame(height: controlPanelHeight)
        }
        .background(ToolbarTheme.surface)
        .overlay(
            Rectangle()
                .fill(ToolbarTheme.separator)
                .frame(height: 0.5),
            alignment: .top
        )
    }
    
    // MARK: - Control Panel
    
    @ViewBuilder
    private var controlPanel: some View {
        switch store.selectedTab {
        case .effects:
            effectsPanel
        case .shaders:
            shaderEffectsPanel
        case .palette:
            palettePanel
        case .adjustments:
            adjustmentsPanel
        case .scanlines:
            scanlinesPanel
        case .luma:
            lumaPanel
        }
    }
    
    // MARK: - Tab Bar
    
    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(EditorTab.allCases) { tab in
                tabButton(for: tab)
            }
        }
        .overlay(
            Rectangle()
                .fill(ToolbarTheme.separator)
                .frame(height: 0.5),
            alignment: .bottom
        )
    }
    
    private func tabButton(for tab: EditorTab) -> some View {
        let isSelected = store.selectedTab == tab

        return Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                store.selectedTab = tab
            }
            lightHaptic.impactOccurred()
        } label: {
            Image(systemName: tab.icon)
                .font(.system(size: 20, weight: .semibold))
            .foregroundColor(isSelected ? ToolbarTheme.active : ToolbarTheme.inactive)
            .frame(maxWidth: .infinity)
            .frame(height: tabBarHeight)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) {
                if isSelected {
                    Capsule()
                        .fill(ToolbarTheme.accent)
                        .frame(width: 22, height: 2)
                        .offset(y: -6)
                }
            }
        }
        .buttonStyle(.plain)
        .id(tab) // Stable view identity
        .accessibilityLabel(tab.label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Effects Panel (Mutually Exclusive)

extension EditorToolbar {
    
    private var effectsPanel: some View {
        VStack(spacing: 16) {
            // Mode Selector (Segmented Control style)
            effectModeSelector
                .padding(.horizontal, 20)
                .padding(.top, 16)
            
            // Conditional Settings for Active Effect
            effectSettingsView
                .padding(.horizontal, 20)
            
            Spacer()
        }
    }
    
    // v4.8.0: Unified dithering - all modes shown
    // v5.0.3: VHS mode removed from codebase
    private var effectModeSelector: some View {
        HStack(spacing: 0) {
            ForEach(EffectMode.allCases) { mode in
                effectModeButton(for: mode)
            }
        }
        .background(ToolbarTheme.segmentBackground)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    
    private func effectModeButton(for mode: EffectMode) -> some View {
        let isSelected = store.effectMode == mode
        
        return Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                store.setEffectMode(mode)
            }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        } label: {
            Text(mode.label.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(isSelected ? ToolbarTheme.background : ToolbarTheme.secondaryText)
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(isSelected ? ToolbarTheme.accent : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .padding(2)
    }
    
    // v4.8.0: Unified dithering - .dither now shows BayerDitherControls
    // v5.0.0: Added VHS settings
    @ViewBuilder
    private var effectSettingsView: some View {
        switch store.effectMode {
        case .none:
            EmptyView()

        case .dither:
            // v4.8.0: Unified Bayer ordered dithering controls
            BayerDitherControls(store: store)

        case .ascii:
            asciiSettingsView

        case .glitch:
            glitchSettingsView
        }
    }
    
    // MARK: - Dither Settings
    
    private var ditherSettingsView: some View {
        VStack(spacing: 12) {
            // Style Picker
            HStack {
                Text("Style")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(ToolbarTheme.secondaryText)
                
                Spacer()
                
                Menu {
                    ForEach(DitherStyle.allCases, id: \.self) { style in
                        Button {
                            store.setDitherStyle(style)
                            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                        } label: {
                            HStack {
                                Text(style.label)
                                if store.currentDitherStyle == style {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(store.currentDitherStyle.label)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 10))
                    }
                    .foregroundColor(ToolbarTheme.active)
                }
            }
            
            // Point Size Slider
            EditorSlider(
                label: "Point Size",
                value: Binding(
                    get: { Double(store.settings.pixelSize) },
                    set: { store.setDitherPointSize(Float($0)) }
                ),
                range: 1...20,
                step: 1
            )
        }
    }
    
    // MARK: - ASCII Settings
    
    private var asciiSettingsView: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 12) {
                // Style Picker
                HStack {
                    Text("Style")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(ToolbarTheme.secondaryText)

                    Spacer()

                    Menu {
                        ForEach(ASCIIStyle.allCases, id: \.self) { style in
                            Button {
                                store.setASCIIStyle(style)
                                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                            } label: {
                                HStack {
                                    Text(style.label)
                                    if store.currentASCIIStyle == style {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(store.currentASCIIStyle.label)
                                .font(.system(size: 12, weight: .medium, design: .monospaced))
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 10))
                        }
                        .foregroundColor(ToolbarTheme.active)
                    }
                }

                // Content Analysis Picker
                HStack {
                    Text("Content")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(ToolbarTheme.secondaryText)

                    Spacer()

                    Menu {
                        ForEach(ContentAnalysis.allCases, id: \.self) { mode in
                            Button {
                                store.setASCIIContentAnalysis(mode)
                                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                            } label: {
                                HStack {
                                    Text(mode.displayName)
                                    if store.settings.asciiSettings.contentAnalysis == mode {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(store.settings.asciiSettings.contentAnalysis.displayName)
                                .font(.system(size: 12, weight: .medium, design: .monospaced))
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 10))
                        }
                        .foregroundColor(ToolbarTheme.active)
                    }
                }

                // Cell Size Strategy Picker
                HStack {
                    Text("Cell Fit")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(ToolbarTheme.secondaryText)

                    Spacer()

                    Menu {
                        ForEach(CellSizeStrategy.allCases, id: \.self) { mode in
                            Button {
                                store.setASCIICellSizeStrategy(mode)
                                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                            } label: {
                                HStack {
                                    Text(mode.displayName)
                                    if store.settings.asciiSettings.cellSizeStrategy == mode {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(store.settings.asciiSettings.cellSizeStrategy.displayName)
                                .font(.system(size: 12, weight: .medium, design: .monospaced))
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 10))
                        }
                        .foregroundColor(ToolbarTheme.active)
                    }
                }

                // Cell Size Slider
                EditorSlider(
                    label: "Cell Size",
                    value: Binding(
                        get: { Double(store.settings.asciiSettings.cellSize) },
                        set: { store.setASCIICellSize(Int($0)) }
                    ),
                    range: 4...20,
                    step: 1
                )

                EditorSlider(
                    label: "Readability",
                    value: Binding(
                        get: { Double(store.settings.asciiSettings.readabilityBoost) },
                        set: { store.setASCIIReadabilityBoost(Float($0)) }
                    ),
                    range: 0...1,
                    step: 0.05
                )

                EditorSlider(
                    label: "Detail",
                    value: Binding(
                        get: { Double(store.settings.asciiSettings.detailPreservation) },
                        set: { store.setASCIIDetailPreservation(Float($0)) }
                    ),
                    range: 0...1,
                    step: 0.05
                )

                EditorSlider(
                    label: "Edge",
                    value: Binding(
                        get: { Double(store.settings.asciiSettings.edgeEnhancement) },
                        set: { store.setASCIIEdgeEnhancement(Float($0)) }
                    ),
                    range: 0...1,
                    step: 0.05
                )

                EditorSlider(
                    label: "Color",
                    value: Binding(
                        get: { Double(store.settings.asciiSettings.colorIntensity) },
                        set: { store.setASCIIColorIntensity(Float($0)) }
                    ),
                    range: 0...1,
                    step: 0.05
                )
            }
            .padding(.bottom, 8)
        }
    }
    
    // MARK: - Glitch Settings
    // v5.0.2: Changed from vertical to horizontal sliders

    private var glitchSettingsView: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 12) {
                EditorSlider(
                    label: "RGB Split",
                    value: Binding(
                        get: { store.settings.glitchSettings.rgbSplit },
                        set: { store.setGlitchRgbShift(Float($0)) }
                    ),
                    range: 0...4,
                    step: 0.5
                )

                EditorSlider(
                    label: "Scanlines",
                    value: Binding(
                        get: { store.settings.glitchSettings.lineTearing },
                        set: { store.setGlitchScanlines(Float($0)) }
                    ),
                    range: 0...4,
                    step: 0.5
                )

                EditorSlider(
                    label: "Distortion",
                    value: Binding(
                        get: { store.settings.glitchSettings.blockDisplacement },
                        set: { store.setGlitchDistortion(Float($0)) }
                    ),
                    range: 0...4,
                    step: 0.5
                )

                EditorSlider(
                    label: "Noise",
                    value: Binding(
                        get: { store.settings.glitchSettings.vhsEffect },
                        set: { store.setGlitchNoise(Float($0)) }
                    ),
                    range: 0...2,
                    step: 0.25
                )

                EditorSlider(
                    label: "Glitch",
                    value: Binding(
                        get: { store.settings.glitchSettings.weirdSlices },
                        set: { store.setGlitchGlitches(Float($0)) }
                    ),
                    range: 0...4,
                    step: 0.5
                )

                EditorSlider(
                    label: "Grain",
                    value: Binding(
                        get: { Double(store.settings.glitchSettings.intensity) },
                        set: { store.setGlitchGrain(Float($0)) }
                    ),
                    range: 0...2,
                    step: 0.1
                )

                EditorSlider(
                    label: "Animation",
                    value: Binding(
                        get: { store.settings.glitchSettings.animationSpeed },
                        set: { store.setGlitchAnimation(Float($0)) }
                    ),
                    range: 0...2,
                    step: 0.1
                )
            }
            .padding(.bottom, 8)
        }
    }
}

// MARK: - Shader Effects Panel

extension EditorToolbar {

    private var shaderEffectsPanel: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 16) {
                shaderDitherSection

                shaderSection(title: "Chromatic", isOn: shaderBinding(\.chromatic.isEnabled)) {
                    EditorSlider(
                        label: "Offset",
                        value: shaderFloatBinding(\.chromatic.offset),
                        range: 0.0...0.02,
                        step: 0.001
                    )
                }

                shaderSection(title: "Curvature", isOn: shaderBinding(\.curvature.isEnabled)) {
                    EditorSlider(
                        label: "Warp",
                        value: shaderFloatBinding(\.curvature.warp),
                        range: 0.0...0.6,
                        step: 0.01
                    )
                }

                shaderSection(title: "Jitter", isOn: shaderBinding(\.jitter.isEnabled)) {
                    EditorSlider(
                        label: "Intensity",
                        value: shaderFloatBinding(\.jitter.intensity),
                        range: 0.0...1.0,
                        step: 0.05
                    )
                }

                shaderSection(title: "Warp", isOn: shaderBinding(\.warp.isEnabled)) {
                    EditorSlider(
                        label: "Amount",
                        value: shaderFloatBinding(\.warp.amount),
                        range: 0.0...0.6,
                        step: 0.01
                    )
                }

                shaderSection(title: "Scanline Glitch", isOn: shaderBinding(\.scanlineGlitch.isEnabled)) {
                    EditorSlider(
                        label: "Intensity",
                        value: shaderFloatBinding(\.scanlineGlitch.intensity),
                        range: 0.0...1.0,
                        step: 0.05
                    )
                    EditorSlider(
                        label: "Frequency",
                        value: shaderFloatBinding(\.scanlineGlitch.frequency),
                        range: 0.5...12.0,
                        step: 0.5
                    )
                }

                shaderSection(title: "Noise", isOn: shaderBinding(\.noise.isEnabled)) {
                    EditorSlider(
                        label: "Intensity",
                        value: shaderFloatBinding(\.noise.intensity),
                        range: 0.0...1.0,
                        step: 0.05
                    )
                }

                shaderSection(title: "Wave", isOn: shaderBinding(\.wave.isEnabled)) {
                    EditorSlider(
                        label: "Amplitude",
                        value: shaderFloatBinding(\.wave.amplitude),
                        range: 0.0...0.1,
                        step: 0.005
                    )
                    EditorSlider(
                        label: "Frequency",
                        value: shaderFloatBinding(\.wave.frequency),
                        range: 0.5...6.0,
                        step: 0.1
                    )
                }

                shaderSection(title: "Beams", isOn: shaderBinding(\.beams.isEnabled)) {
                    EditorSlider(
                        label: "Intensity",
                        value: shaderFloatBinding(\.beams.intensity),
                        range: 0.0...1.0,
                        step: 0.05
                    )
                }

                shaderSection(title: "Grid", isOn: shaderBinding(\.grid.isEnabled)) {
                    EditorSlider(
                        label: "Size",
                        value: shaderFloatBinding(\.grid.size),
                        range: 4.0...64.0,
                        step: 1.0
                    )
                    EditorSlider(
                        label: "Opacity",
                        value: shaderFloatBinding(\.grid.opacity),
                        range: 0.0...1.0,
                        step: 0.05
                    )
                }

                shaderSection(title: "Dot", isOn: shaderBinding(\.dot.isEnabled)) {
                    EditorSlider(
                        label: "Scale",
                        value: shaderFloatBinding(\.dot.scale),
                        range: 2.0...32.0,
                        step: 1.0
                    )
                }

                shaderSection(title: "Sepia", isOn: shaderBinding(\.sepia.isEnabled)) {
                    EditorSlider(
                        label: "Intensity",
                        value: shaderFloatBinding(\.sepia.intensity),
                        range: 0.0...1.0,
                        step: 0.05
                    )
                }

                shaderSection(title: "Tint", isOn: shaderBinding(\.tint.isEnabled)) {
                    EditorSlider(
                        label: "Red",
                        value: shaderFloatBinding(\.tint.r),
                        range: 0.0...2.0,
                        step: 0.05
                    )
                    EditorSlider(
                        label: "Green",
                        value: shaderFloatBinding(\.tint.g),
                        range: 0.0...2.0,
                        step: 0.05
                    )
                    EditorSlider(
                        label: "Blue",
                        value: shaderFloatBinding(\.tint.b),
                        range: 0.0...2.0,
                        step: 0.05
                    )
                }

                shaderSection(title: "Ritual", isOn: shaderBinding(\.ritual.isEnabled)) {
                    EditorSlider(
                        label: "Threshold",
                        value: shaderFloatBinding(\.ritual.threshold),
                        range: 0.1...1.0,
                        step: 0.05
                    )
                    EditorSlider(
                        label: "Dither Scale",
                        value: shaderFloatBinding(\.ritual.ditherScale),
                        range: 1.0...8.0,
                        step: 0.5
                    )
                }

                shaderSection(title: "Blur", isOn: shaderBinding(\.blur.isEnabled)) {
                    EditorSlider(
                        label: "Strength",
                        value: shaderFloatBinding(\.blur.strength),
                        range: 0.0...1.0,
                        step: 0.05
                    )
                }

                toneMappingSection

                shaderDebugSection
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
    }

    private var shaderDitherSection: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Shader Dither")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(ToolbarTheme.secondaryText)

                Spacer()

                Menu {
                    ForEach(ShaderDitherType.allCases, id: \.self) { mode in
                        Button {
                            var effects = store.shaderEffects
                            effects.ditherType = mode
                            store.shaderEffects = effects
                            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                        } label: {
                            HStack {
                                Text(mode.rawValue.capitalized)
                                if store.shaderEffects.ditherType == mode {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(store.shaderEffects.ditherType.rawValue.capitalized)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 10))
                    }
                    .foregroundColor(ToolbarTheme.active)
                }
            }

            // v5.0.2: Vignette Curve with toggle
            shaderSection(title: "Vignette Curve", isOn: shaderBinding(\.vignetteRoundnessEnabled)) {
                EditorSlider(
                    label: "Roundness",
                    value: shaderFloatBinding(\.vignetteRoundness),
                    range: 0.0...1.0,
                    step: 0.05
                )
            }
        }
    }

    private var toneMappingSection: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Tone Mapping")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(ToolbarTheme.secondaryText)

                Spacer()
            }

            HStack {
                Text("Negative")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(ToolbarTheme.secondaryText)

                Spacer()

                Toggle("", isOn: shaderBinding(\.tone.negativeEnabled))
                    .labelsHidden()
                    .tint(ToolbarTheme.accent)
            }

            // v5.0.2: Solarize with toggle
            shaderSection(title: "Solarize", isOn: shaderBinding(\.tone.solarizeEnabled)) {
                EditorSlider(
                    label: "Amount",
                    value: shaderFloatBinding(\.tone.solarizeAmount),
                    range: 0.0...1.0,
                    step: 0.05
                )
            }
        }
    }

    private var shaderDebugSection: some View {
        HStack {
            Text("Profiler")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(ToolbarTheme.secondaryText)

            Spacer()

            Toggle("", isOn: shaderBinding(\.showProfiler))
                .labelsHidden()
                .tint(ToolbarTheme.accent)
        }
    }

    private func shaderSection<Content: View>(
        title: String,
        isOn: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(spacing: 12) {
            HStack {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(ToolbarTheme.secondaryText)

                Spacer()

                Toggle("", isOn: isOn)
                    .labelsHidden()
                    .tint(ToolbarTheme.accent)
            }

            if isOn.wrappedValue {
                VStack(spacing: 12) {
                    content()
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: isOn.wrappedValue)
    }

    private func shaderBinding<T>(_ keyPath: WritableKeyPath<ShaderEffectsSettings, T>) -> Binding<T> {
        Binding(
            get: { store.shaderEffects[keyPath: keyPath] },
            set: { newValue in
                var effects = store.shaderEffects
                effects[keyPath: keyPath] = newValue
                store.shaderEffects = effects
            }
        )
    }

    private func shaderFloatBinding(_ keyPath: WritableKeyPath<ShaderEffectsSettings, Float>) -> Binding<Double> {
        Binding(
            get: { Double(store.shaderEffects[keyPath: keyPath]) },
            set: { newValue in
                var effects = store.shaderEffects
                effects[keyPath: keyPath] = Float(newValue)
                store.shaderEffects = effects
            }
        )
    }
}

// MARK: - Palette Panel

extension EditorToolbar {
    
    private var palettePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header with availability indicator and reset button
            HStack {
                Text("Palette")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(store.isPaletteSupported ? ToolbarTheme.secondaryText : ToolbarTheme.secondaryText.opacity(0.6))
                
                if !store.isPaletteSupported {
                    Image(systemName: "exclamationmark.circle")
                        .font(.system(size: 10))
                        .foregroundColor(.orange.opacity(0.7))
                }
                
                Spacer()
                
                // Reset to Default button (only when palette is modified and supported)
                if store.isPaletteSupported && !store.isDefaultPalette {
                    Button {
                        store.resetPalette()
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 9, weight: .semibold))
                            Text("Reset")
                                .font(.system(size: 9, weight: .medium))
                        }
                        .foregroundColor(ToolbarTheme.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(ToolbarTheme.accentFill)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            
            if store.isPaletteSupported {
                // Normal palette selection
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 16) {
                        ForEach(store.availablePalettes) { preset in
                            paletteSwatch(for: preset)
                                .id(preset.id) // Stable view identity
                        }
                    }
                    .padding(.horizontal, 20)
                }
            } else {
                // Disabled state with explanation
                VStack(spacing: 8) {
                    Image(systemName: "paintpalette.fill")
                        .font(.system(size: 24))
                        .foregroundColor(ToolbarTheme.secondaryText.opacity(0.4))
                    
                    Text(store.paletteUnavailableReason ?? "Palette not available")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(ToolbarTheme.secondaryText.opacity(0.7))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            }
            
            Spacer()
        }
    }
    
    private func paletteSwatch(for preset: PalettePreset) -> some View {
        let isSelected = store.selectedPalette == preset
        let palette = preset.palette
        let colors = palette.uiColors // Cache to avoid repeated access

        return Button {
            store.selectPalette(preset)
            lightHaptic.impactOccurred()
        } label: {
            VStack(spacing: 8) {
                // Color swatch (divided into stripes)
                HStack(spacing: 0) {
                    ForEach(colors.indices, id: \.self) { index in
                        Rectangle()
                            .fill(colors[index])
                    }
                }
                .frame(width: 70, height: 50)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(isSelected ? ToolbarTheme.active : ToolbarTheme.separator, lineWidth: isSelected ? 2 : 1)
                )
                
                // Label
                Text(palette.name)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(isSelected ? ToolbarTheme.active : ToolbarTheme.secondaryText)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Adjustments Panel

extension EditorToolbar {
    
    private var adjustmentsPanel: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 20) {
                // Brightness
                EditorSlider(
                    label: "Brightness",
                    value: Binding(
                        get: { Double(store.adjustments.brightness) },
                        set: { store.setBrightness(Float($0)) }
                    ),
                    range: 0.5...2.0,
                    step: 0.05
                )

                // Contrast
                EditorSlider(
                    label: "Contrast",
                    value: Binding(
                        get: { Double(store.adjustments.contrast) },
                        set: { store.setContrast(Float($0)) }
                    ),
                    range: 0.5...2.0,
                    step: 0.05
                )

                // Detail
                EditorSlider(
                    label: "Detail",
                    value: Binding(
                        get: { Double(store.adjustments.detail) },
                        set: { store.setDetail(Float($0)) }
                    ),
                    range: 0...1.0,
                    step: 0.05
                )

                // Vignette Section (v5.0.0)
                vignetteSection

                // Grain Section (v5.0.0)
                grainSection

                // Advanced Bloom Section
                advancedBloomSection

            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
    }

    private var advancedBloomSection: some View {
        VStack(spacing: 12) {
            // Header with toggle
            HStack {
                Text("Advanced Bloom")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(ToolbarTheme.active)

                Spacer()

                Toggle("", isOn: Binding(
                    get: { store.bloomSettings.isEnabled },
                    set: { store.bloomSettings.isEnabled = $0 }
                ))
                    .labelsHidden()
                    .tint(ToolbarTheme.accent)
            }

            // Expandable sliders
            if store.bloomSettings.isEnabled {
                VStack(spacing: 16) {
                    EditorSlider(
                        label: "Threshold",
                        value: Binding(
                            get: { Double(store.bloomSettings.threshold) },
                            set: { store.bloomSettings.threshold = Float($0) }
                        ),
                        range: 0.0...1.0,
                        step: 0.01
                    )

                    EditorSlider(
                        label: "Intensity",
                        value: Binding(
                            get: { Double(store.bloomSettings.intensity) },
                            set: { store.bloomSettings.intensity = Float($0) }
                        ),
                        range: 0.0...3.0,
                        step: 0.05
                    )

                    EditorSlider(
                        label: "Blur Radius",
                        value: Binding(
                            get: { Double(store.bloomSettings.blurRadius) },
                            set: { store.bloomSettings.blurRadius = Float($0) }
                        ),
                        range: 1.0...20.0,
                        step: 0.5
                    )

                    EditorSlider(
                        label: "Blend Amount",
                        value: Binding(
                            get: { Double(store.bloomSettings.blendAmount) },
                            set: { store.bloomSettings.blendAmount = Float($0) }
                        ),
                        range: 0.0...1.0,
                        step: 0.01
                    )
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.vertical, 4)
        .animation(.easeInOut(duration: 0.2), value: store.bloomSettings.isEnabled)
    }

    // MARK: - Vignette Section (v5.0.0)

    private var vignetteSection: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Vignette")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(ToolbarTheme.active)

                Spacer()

                Toggle("", isOn: Binding(
                    get: { store.settings.postEffects.vignette.isEnabled },
                    set: { store.setVignetteEnabled($0) }
                ))
                    .labelsHidden()
                    .tint(ToolbarTheme.accent)
            }

            if store.settings.postEffects.vignette.isEnabled {
                EditorSlider(
                    label: "Intensity",
                    value: Binding(
                        get: { Double(store.settings.postEffects.vignette.intensity) },
                        set: { store.setVignetteIntensity(Float($0)) }
                    ),
                    range: 0.0...1.0,
                    step: 0.05
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.vertical, 4)
        .animation(.easeInOut(duration: 0.2), value: store.settings.postEffects.vignette.isEnabled)
    }

    // MARK: - Grain Section (v5.0.0)

    private var grainSection: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Film Grain")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(ToolbarTheme.active)

                Spacer()

                Toggle("", isOn: Binding(
                    get: { store.settings.postEffects.grain.isEnabled },
                    set: { store.setGrainEnabled($0) }
                ))
                    .labelsHidden()
                    .tint(ToolbarTheme.accent)
            }

            if store.settings.postEffects.grain.isEnabled {
                EditorSlider(
                    label: "Amount",
                    value: Binding(
                        get: { Double(store.settings.postEffects.grain.amount) },
                        set: { store.setGrainAmount(Float($0)) }
                    ),
                    range: 0.0...1.0,
                    step: 0.05
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.vertical, 4)
        .animation(.easeInOut(duration: 0.2), value: store.settings.postEffects.grain.isEnabled)
    }

    // Scanlines controls are handled in the Scanlines tab
}

// MARK: - Scanlines Panel

extension EditorToolbar {

    private var scanlinesPanel: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 16) {
                HStack {
                    Text("Scanlines")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(ToolbarTheme.active)

                    Spacer()

                    Toggle("", isOn: Binding(
                        get: { store.settings.postEffects.scanlines.isEnabled },
                        set: { store.setScanlinesEnabled($0) }
                    ))
                    .labelsHidden()
                    .tint(ToolbarTheme.accent)
                }

                // v4.9.3: Scanline Size - line thickness
                EditorSlider(
                    label: "Line Size",
                    value: Binding(
                        get: { Double(store.settings.postEffects.scanlines.lineSize) },
                        set: { store.setScanlineLineSize(Float($0)) }
                    ),
                    range: 0.3...3.0,
                    step: 0.1
                )

                EditorSlider(
                    label: "Line Darkness",
                    value: Binding(
                        get: { Double(store.settings.postEffects.scanlines.darkness) },
                        set: { store.setScanlineDarkness(Float($0)) }
                    ),
                    range: 0.0...1.0,
                    step: 0.01
                )
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
    }

}

// MARK: - Luma Breathing Panel

extension EditorToolbar {

    private var lumaPanel: some View {
        VStack(spacing: 16) {
            // v5.0.2: Fixed header layout to prevent overflow
            // Header with Enable Toggle
            HStack(alignment: .center, spacing: 12) {
                Text("Luma Breathing")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(ToolbarTheme.active)
                    .lineLimit(1)

                Spacer()

                Toggle("", isOn: Binding(
                    get: { store.lumaSettings.isEnabled },
                    set: { store.setLumaEnabled($0) }
                ))
                .labelsHidden()
                .tint(ToolbarTheme.accent)
                .fixedSize()
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)

            // Description text (moved below header)
            Text("Pulsing glow on bright areas")
                .font(.system(size: 11))
                .foregroundColor(ToolbarTheme.secondaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)

            // Settings (only shown when enabled)
            if store.lumaSettings.isEnabled {
                VStack(spacing: 12) {
                    // Intensity slider
                    EditorSlider(
                        label: "Intensity",
                        value: Binding(
                            get: { Double(store.lumaSettings.intensity) },
                            set: { store.setLumaIntensity(Float($0)) }
                        ),
                        range: 0...2,
                        step: 0.05
                    )

                    // Speed slider
                    EditorSlider(
                        label: "Speed",
                        value: Binding(
                            get: { Double(store.lumaSettings.speed) },
                            set: { store.setLumaSpeed(Float($0)) }
                        ),
                        range: 0.1...3,
                        step: 0.1,
                        unit: "x"
                    )

                    // v5.0.2: Lower threshold range to catch near-white colors
                    // Threshold slider
                    EditorSlider(
                        label: "Threshold",
                        value: Binding(
                            get: { Double(store.lumaSettings.threshold) },
                            set: { store.setLumaThreshold(Float($0)) }
                        ),
                        range: 0.3...0.95,
                        step: 0.01
                    )

                    // Info text
                    Text("Lower threshold = more colors glow")
                        .font(.system(size: 10))
                        .foregroundColor(ToolbarTheme.secondaryText.opacity(0.7))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 20)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Spacer()
        }
        .animation(.easeInOut(duration: 0.2), value: store.lumaSettings.isEnabled)
    }
}



// MARK: - Editor Slider Component

struct EditorSlider: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    var unit: String = ""
    
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(label)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(ToolbarTheme.secondaryText)
                Spacer()
                Text(formattedValue)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(ToolbarTheme.active)
            }
            
            Slider(value: $value, in: range, step: step)
                .tint(ToolbarTheme.accent)
        }
    }
    
    private var formattedValue: String {
        if step >= 1 {
            return "\(Int(value))\(unit)"
        }
        if step >= 0.05 {
            return String(format: "%.1f\(unit)", value)
        }
        if step >= 0.01 {
            return String(format: "%.2f\(unit)", value)
        }
        return String(format: "%.3f\(unit)", value)
    }
}

// MARK: - Glitch Slider Component (Vertical) - DEPRECATED
// v5.0.2: GlitchSlider replaced with EditorSlider for horizontal layout
// Keeping for VHS settings compatibility

struct GlitchSlider: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    var body: some View {
        VStack(spacing: 6) {
            // Value
            Text("\(Int(value))")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(ToolbarTheme.active)

            // Vertical Slider (using rotated horizontal)
            Slider(value: $value, in: range, step: 1)
                .tint(ToolbarTheme.accent)
                .rotationEffect(.degrees(-90))
                .frame(width: 80, height: 20)

            // Label
            Text(label.uppercased())
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(ToolbarTheme.secondaryText)
        }
        .frame(width: 50, height: 120)
    }
}

// MARK: - Preview

#Preview("Editor Toolbar") {
    ZStack {
        Color.black.ignoresSafeArea()
        
        VStack {
            Spacer()
            
            EditorToolbar(store: EditorStore())
        }
    }
    .preferredColorScheme(.dark)
}
