// EditorToolbar.swift
// Dungeon Synth Alchemy - Professional Editor Toolbar
//
// iOS Photos/Lightroom style bottom navigation with 4 tabs:
// - Effects (Mutually Exclusive: Dither, ASCII, Glitch)
// - Palette (Color lookup swatches)
// - Adjustments (Brightness, Contrast, Detail, Bloom)
// - CRT (Overlay shader)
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
        case .palette:
            palettePanel
        case .adjustments:
            adjustmentsPanel
        case .crt:
            crtPanel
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
    
    private var effectModeSelector: some View {
        HStack(spacing: 0) {
            ForEach(EffectMode.allCases.filter { $0 != .bayerDither }) { mode in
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
    
    @ViewBuilder
    private var effectSettingsView: some View {
        switch store.effectMode {
        case .none:
            EmptyView()

        case .dither:
            ditherSettingsView

        case .ascii:
            asciiSettingsView

        case .glitch:
            glitchSettingsView

        case .bayerDither:
            BayerDitherControls(store: store)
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
        }
    }
    
    // MARK: - Glitch Settings
    
    private var glitchSettingsView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 16) {
                GlitchSlider(label: "RGB", value: Binding(
                    get: { store.settings.glitchSettings.rgbSplit },
                    set: { store.setGlitchRgbShift(Float($0)) }
                ), range: 0...4)

                GlitchSlider(label: "Scan", value: Binding(
                    get: { store.settings.glitchSettings.lineTearing },
                    set: { store.setGlitchScanlines(Float($0)) }
                ), range: 0...4)

                GlitchSlider(label: "Dist", value: Binding(
                    get: { store.settings.glitchSettings.blockDisplacement },
                    set: { store.setGlitchDistortion(Float($0)) }
                ), range: 0...4)

                GlitchSlider(label: "Noise", value: Binding(
                    get: { store.settings.glitchSettings.vhsEffect },
                    set: { store.setGlitchNoise(Float($0)) }
                ), range: 0...2)

                GlitchSlider(label: "Glitch", value: Binding(
                    get: { store.settings.glitchSettings.weirdSlices },
                    set: { store.setGlitchGlitches(Float($0)) }
                ), range: 0...4)

                GlitchSlider(label: "Grain", value: Binding(
                    get: { Double(store.settings.glitchSettings.intensity) },
                    set: { store.setGlitchGrain(Float($0)) }
                ), range: 0...2)

                GlitchSlider(label: "Anim", value: Binding(
                    get: { store.settings.glitchSettings.animationSpeed },
                    set: { store.setGlitchAnimation(Float($0)) }
                ), range: 0...2)
            }
            .padding(.horizontal, 4)
        }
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

                // Advanced Bloom Section
                advancedBloomSection

                // Phosphor Mask Section
                phosphorMaskSection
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

                Toggle("", isOn: $store.bloomSettings.isEnabled)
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

    private var phosphorMaskSection: some View {
        VStack(spacing: 12) {
            // Header with toggle
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Phosphor Mask")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(ToolbarTheme.active)

                    Text("CRT Royale aperture grille")
                        .font(.system(size: 11))
                        .foregroundColor(ToolbarTheme.secondaryText)
                }

                Spacer()

                Toggle("", isOn: $store.phosphorMaskSettings.isEnabled)
                    .labelsHidden()
                    .tint(ToolbarTheme.accent)
            }

            // Expandable sliders
            if store.phosphorMaskSettings.isEnabled {
                VStack(spacing: 16) {
                    EditorSlider(
                        label: "Mask Intensity",
                        value: Binding(
                            get: { Double(store.phosphorMaskSettings.intensity) },
                            set: { store.phosphorMaskSettings.intensity = Float($0) }
                        ),
                        range: 0.0...1.0,
                        step: 0.01
                    )

                    EditorSlider(
                        label: "Stripe Frequency",
                        value: Binding(
                            get: { Double(store.phosphorMaskSettings.frequency) },
                            set: { store.phosphorMaskSettings.frequency = Float($0) }
                        ),
                        range: 0.5...3.0,
                        step: 0.1
                    )
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.vertical, 4)
        .animation(.easeInOut(duration: 0.2), value: store.phosphorMaskSettings.isEnabled)
    }
}

// MARK: - CRT Panel

extension EditorToolbar {
    
    private var crtPanel: some View {
        VStack(spacing: 20) {
            // Amount Slider
            EditorSlider(
                label: "Amount",
                value: Binding(
                    get: { Double(store.settings.scanIntensity * 100.0) },
                    set: { store.setCRTAmount(Float($0)) }
                ),
                range: 0...100,
                step: 1
            )

            // Shader Type Picker
            HStack {
                Text("Shader")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(ToolbarTheme.secondaryText)

                Spacer()

                Menu {
                    ForEach(CRTShaderType.allCases, id: \.self) { shader in
                        Button {
                            store.setCRTShaderType(shader)
                        } label: {
                            HStack {
                                Text(shader.label)
                                if ({
                                    let currentShader = store.settings.shader == .megaBezel ? CRTShaderType.megaBezel : CRTShaderType.royale
                                    return currentShader == shader
                                })() {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text({
                            let currentShader = store.settings.shader == .megaBezel ? CRTShaderType.megaBezel : CRTShaderType.royale
                            return currentShader.label
                        }())
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 10))
                    }
                    .foregroundColor(ToolbarTheme.active)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(ToolbarTheme.segmentBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
            
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
    }
}

// MARK: - Luma Breathing Panel

extension EditorToolbar {

    private var lumaPanel: some View {
        VStack(spacing: 16) {
            // Header with Enable Toggle
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Luma Breathing")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(ToolbarTheme.active)

                    Text("Pulsing glow on bright areas")
                        .font(.system(size: 11))
                        .foregroundColor(ToolbarTheme.secondaryText)
                }

                Spacer()

                Toggle("", isOn: Binding(
                    get: { store.lumaSettings.isEnabled },
                    set: { store.setLumaEnabled($0) }
                ))
                .labelsHidden()
                .tint(ToolbarTheme.accent)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)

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

                    // Threshold slider
                    EditorSlider(
                        label: "Threshold",
                        value: Binding(
                            get: { Double(store.lumaSettings.threshold) },
                            set: { store.setLumaThreshold(Float($0)) }
                        ),
                        range: 0...1,
                        step: 0.01
                    )

                    // Info text
                    Text("Higher threshold = only brightest areas glow")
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
        } else {
            return String(format: "%.1f\(unit)", value)
        }
    }
}

// MARK: - Glitch Slider Component (Vertical)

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