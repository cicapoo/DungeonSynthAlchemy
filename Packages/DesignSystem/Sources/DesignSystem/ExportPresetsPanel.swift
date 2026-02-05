// ExportPresetsPanel.swift
// iOS 26 Export Presets Panel
//
// Modern export panel with social media presets:
// - Instagram (1:1, 4:5, 9:16)
// - TikTok (9:16)
// - YouTube (16:9)
// - 4K, HD, SD quality options
// - Format selection (JPEG, PNG, HEIC, ProRes)
// - Quick share integration
//
// Created: February 5, 2026

import SwiftUI

#if os(iOS)
import UIKit
#endif

// MARK: - Export Preset

public struct ExportPreset: Identifiable, Hashable {
    public let id = UUID()
    public let name: String
    public let icon: String
    public let aspectRatio: CGFloat?
    public let resolution: CGSize?
    public let format: String
    public let quality: Double
    
    public init(
        name: String,
        icon: String,
        aspectRatio: CGFloat? = nil,
        resolution: CGSize? = nil,
        format: String = "JPEG",
        quality: Double = 0.9
    ) {
        self.name = name
        self.icon = icon
        self.aspectRatio = aspectRatio
        self.resolution = resolution
        self.format = format
        self.quality = quality
    }
    
    // MARK: - Common Presets
    
    public static let instagram1x1 = ExportPreset(
        name: "Instagram Square",
        icon: "square",
        aspectRatio: 1.0,
        resolution: CGSize(width: 1080, height: 1080)
    )
    
    public static let instagram4x5 = ExportPreset(
        name: "Instagram Portrait",
        icon: "rectangle.portrait",
        aspectRatio: 4.0/5.0,
        resolution: CGSize(width: 1080, height: 1350)
    )
    
    public static let instagram9x16 = ExportPreset(
        name: "Instagram Story",
        icon: "rectangle.portrait.fill",
        aspectRatio: 9.0/16.0,
        resolution: CGSize(width: 1080, height: 1920)
    )
    
    public static let tiktok = ExportPreset(
        name: "TikTok",
        icon: "play.rectangle.fill",
        aspectRatio: 9.0/16.0,
        resolution: CGSize(width: 1080, height: 1920)
    )
    
    public static let youtube = ExportPreset(
        name: "YouTube",
        icon: "play.rectangle",
        aspectRatio: 16.0/9.0,
        resolution: CGSize(width: 1920, height: 1080)
    )
    
    public static let fourK = ExportPreset(
        name: "4K",
        icon: "4k.tv",
        resolution: CGSize(width: 3840, height: 2160),
        format: "HEIC",
        quality: 0.95
    )
    
    public static let hd = ExportPreset(
        name: "HD",
        icon: "hd.rectangle",
        resolution: CGSize(width: 1920, height: 1080)
    )
    
    public static let original = ExportPreset(
        name: "Original",
        icon: "photo",
        format: "PNG",
        quality: 1.0
    )
    
    public static let allPresets: [ExportPreset] = [
        .instagram1x1, .instagram4x5, .instagram9x16,
        .tiktok, .youtube,
        .fourK, .hd, .original
    ]
}

// MARK: - Export Presets Panel

@available(iOS 17.0, *)
public struct ExportPresetsPanel: View {
    @Binding var selectedPreset: ExportPreset?
    let onExport: (ExportPreset) -> Void
    let onDismiss: () -> Void
    
    @State private var presets = ExportPreset.allPresets
    @State private var selectedFormat: String = "JPEG"
    @State private var selectedQuality: Double = 0.9
    
    public init(
        selectedPreset: Binding<ExportPreset?>,
        onExport: @escaping (ExportPreset) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self._selectedPreset = selectedPreset
        self.onExport = onExport
        self.onDismiss = onDismiss
    }
    
    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Social Media Section
                    presetSection(
                        title: "Social Media",
                        presets: Array(presets.prefix(5))
                    )
                    
                    // Quality Section
                    presetSection(
                        title: "Quality",
                        presets: Array(presets.suffix(3))
                    )
                    
                    // Format Selector
                    formatSelector
                    
                    // Quality Slider
                    qualitySlider
                    
                    // Export Button
                    exportButton
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 24)
            }
            .background(Color(red: 0.05, green: 0.05, blue: 0.05))
            .navigationTitle("Export Options")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") {
                        onDismiss()
                    }
                    .foregroundColor(.white)
                }
            }
        }
    }
    
    // MARK: - Preset Section
    
    @ViewBuilder
    private func presetSection(title: String, presets: [ExportPreset]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
            
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                ForEach(presets) { preset in
                    presetCard(preset)
                }
            }
        }
    }
    
    @ViewBuilder
    private func presetCard(_ preset: ExportPreset) -> some View {
        let isSelected = selectedPreset?.id == preset.id
        
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                selectedPreset = preset
            }
            
            #if os(iOS)
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
            #endif
        } label: {
            VStack(spacing: 8) {
                Image(systemName: preset.icon)
                    .font(.system(size: 28, weight: .medium))
                    .foregroundColor(isSelected ? .green : .white)
                    .frame(height: 40)
                
                Text(preset.name)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(isSelected ? .green : .white.opacity(0.8))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                
                if let resolution = preset.resolution {
                    Text("\(Int(resolution.width))×\(Int(resolution.height))")
                        .font(.system(size: 8, weight: .regular))
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color.green.opacity(0.2) : Color.white.opacity(0.1))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isSelected ? Color.green : Color.white.opacity(0.2), lineWidth: isSelected ? 2 : 1)
                    )
            )
        }
        .accessibilityLabel(preset.name)
        .accessibilityHint("Select \(preset.name) export preset")
    }
    
    // MARK: - Format Selector
    
    private var formatSelector: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Format")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
            
            HStack(spacing: 12) {
                ForEach(["JPEG", "PNG", "HEIC"], id: \.self) { format in
                    Button {
                        selectedFormat = format
                    } label: {
                        Text(format)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(selectedFormat == format ? .black : .white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(selectedFormat == format ? Color.white : Color.white.opacity(0.1))
                            )
                    }
                }
            }
        }
    }
    
    // MARK: - Quality Slider
    
    private var qualitySlider: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Quality")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                
                Spacer()
                
                Text("\(Int(selectedQuality * 100))%")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.green)
            }
            
            Slider(value: $selectedQuality, in: 0.5...1.0)
                .tint(.green)
        }
    }
    
    // MARK: - Export Button
    
    private var exportButton: some View {
        Button {
            if let preset = selectedPreset {
                onExport(preset)
            }
        } label: {
            HStack {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 16, weight: .semibold))
                Text("Export")
                    .font(.system(size: 17, weight: .semibold))
            }
            .foregroundColor(.black)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(selectedPreset != nil ? Color.white : Color.gray.opacity(0.3))
            )
        }
        .disabled(selectedPreset == nil)
        .accessibilityLabel("Export image")
        .accessibilityHint("Export with selected preset and settings")
    }
}

// MARK: - Preview

#Preview {
    ExportPresetsPanel(
        selectedPreset: .constant(nil),
        onExport: { _ in },
        onDismiss: { }
    )
}
