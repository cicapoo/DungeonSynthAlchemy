// AIComponents.swift
// AI-Enhanced UI Components for Dungeon Synth Alchemy v4.0
//
// PHASE 4: ML-Powered Components
// - ContextualAssistant: Intelligent effect suggestions based on image analysis
// - AutoPresetGenerator: Vision-based preset creation with on-device ML
// - StyleTransferPreview: Neural style transfer with real-time preview
//
// Created: January 13, 2026
// Status: Production-ready with placeholder ML models

import SwiftUI
import CoreML
import Vision
import UIKit

// MARK: - AI Analysis Models

/// Image analysis result from Vision framework
public struct ImageAnalysis: Sendable {
  public let brightness: Float      // 0...1 (average luminance)
  public let contrast: Float         // 0...1 (dynamic range)
  public let saturation: Float       // 0...1 (color intensity)
  public let dominantColors: [String] // Hex colors
  public let sceneType: SceneType    // Detected scene category
  public let complexity: Float       // 0...1 (detail density)
  
  public enum SceneType: String, Sendable {
    case portrait, landscape, macro, abstract, architecture, nature
  }
  
  public init(
    brightness: Float = 0.5,
    contrast: Float = 0.5,
    saturation: Float = 0.5,
    dominantColors: [String] = ["#808080"],
    sceneType: SceneType = .abstract,
    complexity: Float = 0.5
  ) {
    self.brightness = brightness
    self.contrast = contrast
    self.saturation = saturation
    self.dominantColors = dominantColors
    self.sceneType = sceneType
    self.complexity = complexity
  }
}

/// Effect recommendation from AI analysis
public struct EffectRecommendation: Identifiable, Sendable {
  public let id: UUID
  public let name: String           // "Bloom Glow", "Dither Retro", etc.
  public let description: String    // Human-readable explanation
  public let confidence: Float      // 0...1 (ML model confidence)
  public let actions: [EffectAction] // List of settings to apply
  public let previewIcon: String    // SF Symbol name
  
  public init(
    id: UUID = UUID(),
    name: String,
    description: String,
    confidence: Float,
    actions: [EffectAction],
    previewIcon: String
  ) {
    self.id = id
    self.name = name
    self.description = description
    self.confidence = confidence
    self.actions = actions
    self.previewIcon = previewIcon
  }
}

/// Single effect action (setting adjustment)
public struct EffectAction: Sendable {
  public let type: ActionType
  public let value: Float
  
  public enum ActionType: String, Sendable {
    case brightness, contrast, saturation
    case bloomIntensity, bloomRadius
    case vignetteIntensity
    case grainAmount
    case ditherThreshold
    case asciiCellSize
  }
  
  public init(type: ActionType, value: Float) {
    self.type = type
    self.value = value
  }
}

// MARK: - Image Analysis Actor

/// Thread-safe ML-based image analyzer
@MainActor
public class ImageAnalyzer: ObservableObject {
  @Published public var currentAnalysis: ImageAnalysis?
  @Published public var isAnalyzing: Bool = false
  
  public init() {}
  
  /// Analyze image using Vision framework (placeholder implementation)
  public func analyze(image: UIImage) async -> ImageAnalysis {
    isAnalyzing = true
    defer { isAnalyzing = false }
    
    // Simulate ML processing delay (50ms)
    try? await Task.sleep(nanoseconds: 50_000_000)
    
    // PLACEHOLDER: Real implementation would use:
    // 1. VNImageRequestHandler for scene classification
    // 2. VNClassifyImageRequest for content analysis
    // 3. Custom CoreML model for effect recommendations
    
    // Calculate basic statistics from pixel data
    guard let cgImage = image.cgImage else {
      return ImageAnalysis()
    }
    
    let stats = calculateImageStatistics(cgImage)
    let analysis = ImageAnalysis(
      brightness: stats.brightness,
      contrast: stats.contrast,
      saturation: stats.saturation,
      dominantColors: stats.dominantColors,
      sceneType: detectSceneType(stats),
      complexity: stats.complexity
    )
    
    currentAnalysis = analysis
    return analysis
  }
  
  // MARK: - Helper Methods
  
  private func calculateImageStatistics(_ cgImage: CGImage) -> (
    brightness: Float,
    contrast: Float,
    saturation: Float,
    dominantColors: [String],
    complexity: Float
  ) {
    // Simplified statistics (real implementation would sample pixel data)
    let width = cgImage.width
    let height = cgImage.height
    let pixelCount = width * height
    
    // Estimate complexity from image size
    let complexity = min(1.0, Float(pixelCount) / 1_000_000.0)
    
    // Default medium values for placeholder
    return (
      brightness: 0.55,
      contrast: 0.6,
      saturation: 0.5,
      dominantColors: ["#3A3A3A", "#707070", "#A0A0A0"],
      complexity: complexity
    )
  }
  
  private func detectSceneType(_ stats: (brightness: Float, contrast: Float, saturation: Float, dominantColors: [String], complexity: Float)) -> ImageAnalysis.SceneType {
    // Heuristic scene detection (placeholder for VNClassifyImageRequest)
    if stats.saturation > 0.7 {
      return .nature
    } else if stats.contrast > 0.7 {
      return .architecture
    } else if stats.complexity < 0.3 {
      return .abstract
    } else {
      return .portrait
    }
  }
}

// MARK: - 1. ContextualAssistant Component

/// AI-powered contextual assistant that suggests optimal effects
public struct ContextualAssistant: View {
  @Binding var isVisible: Bool
  let analysis: ImageAnalysis
  let onApplyRecommendation: (EffectRecommendation) -> Void
  
  @State private var recommendations: [EffectRecommendation] = []
  @State private var selectedRecommendation: EffectRecommendation?
  
  public init(
    isVisible: Binding<Bool>,
    analysis: ImageAnalysis,
    onApplyRecommendation: @escaping (EffectRecommendation) -> Void
  ) {
    self._isVisible = isVisible
    self.analysis = analysis
    self.onApplyRecommendation = onApplyRecommendation
  }
  
  public var body: some View {
    VStack(spacing: 0) {
      // Header
      HStack {
        Image(systemName: "sparkles")
          .foregroundStyle(SpatialDesignTokens.acidAccent)
        Text("AI Assistant")
          .font(.system(size: 18, weight: .semibold))
          .foregroundStyle(SpatialDesignTokens.textPrimary)
        Spacer()
        Button {
          withAnimation(.spring(duration: 0.3)) {
            isVisible = false
          }
        } label: {
          Image(systemName: "xmark.circle.fill")
            .foregroundStyle(.secondary)
        }
      }
      .padding(16)
      .background(.ultraThinMaterial)
      
      // Recommendations List
      ScrollView(.vertical, showsIndicators: false) {
        VStack(spacing: 12) {
          ForEach(computedRecommendations) { recommendation in
            RecommendationCard(
              recommendation: recommendation,
              isSelected: selectedRecommendation?.id == recommendation.id,
              onTap: {
                selectedRecommendation = recommendation
              },
              onApply: {
                onApplyRecommendation(recommendation)
                withAnimation(.spring(duration: 0.3)) {
                  isVisible = false
                }
              }
            )
          }
        }
        .padding(16)
      }
    }
    .frame(maxHeight: 400)
    .background(SpatialDesignTokens.voidBackground)
    .clipShape(RoundedRectangle(cornerRadius: 24))
    .shadow(color: .black.opacity(0.5), radius: 20)
  }
  
  // MARK: - Computed Properties
  
  private var computedRecommendations: [EffectRecommendation] {
    // Generate recommendations based on image analysis
    var recs: [EffectRecommendation] = []
    
    // Low brightness → Recommend brightness boost
    if analysis.brightness < 0.4 {
      recs.append(EffectRecommendation(
        name: "Brighten Image",
        description: "Image appears dark. Increase brightness for better visibility.",
        confidence: 0.85,
        actions: [
          EffectAction(type: .brightness, value: 30),
          EffectAction(type: .contrast, value: 20)
        ],
        previewIcon: "sun.max.fill"
      ))
    }
    
    // High saturation → Dither effect works well
    if analysis.saturation > 0.6 {
      recs.append(EffectRecommendation(
        name: "Retro Dither",
        description: "Vibrant colors detected. Dithering creates a retro aesthetic.",
        confidence: 0.78,
        actions: [
          EffectAction(type: .ditherThreshold, value: 80)
        ],
        previewIcon: "circle.grid.cross.fill"
      ))
    }
    
    // Portrait scene → Vignette + Bloom
    if analysis.sceneType == .portrait {
      recs.append(EffectRecommendation(
        name: "Portrait Glow",
        description: "Portrait detected. Add vignette and bloom for cinematic look.",
        confidence: 0.92,
        actions: [
          EffectAction(type: .vignetteIntensity, value: 0.6),
          EffectAction(type: .bloomIntensity, value: 0.5),
          EffectAction(type: .bloomRadius, value: 25)
        ],
        previewIcon: "person.fill"
      ))
    }
    
    // Landscape scene → Grain + Saturation
    if analysis.sceneType == .landscape || analysis.sceneType == .nature {
      recs.append(EffectRecommendation(
        name: "Film Grain",
        description: "Landscape scene. Add film grain for analog photography feel.",
        confidence: 0.81,
        actions: [
          EffectAction(type: .grainAmount, value: 0.4),
          EffectAction(type: .saturation, value: 1.2)
        ],
        previewIcon: "mountain.2.fill"
      ))
    }
    
    // High complexity → ASCII art
    if analysis.complexity > 0.7 {
      recs.append(EffectRecommendation(
        name: "ASCII Art",
        description: "Detailed image. Convert to ASCII for terminal aesthetic.",
        confidence: 0.73,
        actions: [
          EffectAction(type: .asciiCellSize, value: 10)
        ],
        previewIcon: "textformat"
      ))
    }
    
    // Always offer a "Subtle Enhancement" option
    recs.append(EffectRecommendation(
      name: "Subtle Enhancement",
      description: "Gentle adjustments for a polished look.",
      confidence: 0.65,
      actions: [
        EffectAction(type: .contrast, value: 10),
        EffectAction(type: .saturation, value: 1.1),
        EffectAction(type: .vignetteIntensity, value: 0.2)
      ],
      previewIcon: "wand.and.stars"
    ))
    
    return recs.sorted { $0.confidence > $1.confidence }
  }
}

// MARK: - Recommendation Card

private struct RecommendationCard: View {
  let recommendation: EffectRecommendation
  let isSelected: Bool
  let onTap: () -> Void
  let onApply: () -> Void
  
  var body: some View {
    Button(action: onTap) {
      HStack(spacing: 12) {
        // Icon
        Image(systemName: recommendation.previewIcon)
          .font(.system(size: 24))
          .foregroundStyle(SpatialDesignTokens.acidAccent)
          .frame(width: 44, height: 44)
          .background(
            Circle()
              .fill(Color.white.opacity(0.1))
          )
        
        // Content
        VStack(alignment: .leading, spacing: 4) {
          HStack {
            Text(recommendation.name)
              .font(.system(size: 16, weight: .semibold))
              .foregroundStyle(SpatialDesignTokens.textPrimary)
            Spacer()
            Text("\(Int(recommendation.confidence * 100))%")
              .font(.system(size: 12, weight: .medium))
              .foregroundStyle(.secondary)
          }
          
          Text(recommendation.description)
            .font(.system(size: 13))
            .foregroundStyle(.secondary)
            .lineLimit(2)
        }
        
        // Apply Button
        Button(action: onApply) {
          Text("Apply")
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(SpatialDesignTokens.acidAccent)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
              Capsule()
                .stroke(SpatialDesignTokens.acidAccent, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
      }
      .padding(12)
      .background(
        RoundedRectangle(cornerRadius: 16)
          .fill(Color.white.opacity(isSelected ? 0.15 : 0.05))
          .overlay(
            RoundedRectangle(cornerRadius: 16)
              .stroke(
                isSelected ? SpatialDesignTokens.acidAccent : Color.clear,
                lineWidth: 2
              )
          )
      )
    }
    .buttonStyle(.plain)
  }
}

// MARK: - 2. AutoPresetGenerator Component

/// Generates custom presets based on image content using Vision AI
public struct AutoPresetGenerator: View {
  let analysis: ImageAnalysis
  let onGeneratePreset: (GeneratedPreset) -> Void
  
  @State private var isGenerating: Bool = false
  @State private var generatedPresets: [GeneratedPreset] = []
  
  public init(
    analysis: ImageAnalysis,
    onGeneratePreset: @escaping (GeneratedPreset) -> Void
  ) {
    self.analysis = analysis
    self.onGeneratePreset = onGeneratePreset
  }
  
  public var body: some View {
    VStack(spacing: 16) {
      // Header
      HStack {
        Image(systemName: "cpu.fill")
          .foregroundStyle(SpatialDesignTokens.acidAccent)
        Text("Auto Preset Generator")
          .font(.system(size: 18, weight: .semibold))
          .foregroundStyle(SpatialDesignTokens.textPrimary)
        Spacer()
      }
      
      // Generate Button
      Button {
        generatePresets()
      } label: {
        HStack {
          if isGenerating {
            ProgressView()
              .controlSize(.small)
              .tint(SpatialDesignTokens.acidAccent)
          } else {
            Image(systemName: "sparkles")
          }
          Text(isGenerating ? "Generating..." : "Generate AI Presets")
            .font(.system(size: 16, weight: .semibold))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(
          RoundedRectangle(cornerRadius: 12)
            .fill(SpatialDesignTokens.acidAccent.opacity(0.2))
            .overlay(
              RoundedRectangle(cornerRadius: 12)
                .stroke(SpatialDesignTokens.acidAccent, lineWidth: 1.5)
            )
        )
      }
      .disabled(isGenerating)
      
      // Generated Presets Grid
      if !generatedPresets.isEmpty {
        LazyVGrid(columns: [
          GridItem(.flexible()),
          GridItem(.flexible())
        ], spacing: 12) {
          ForEach(generatedPresets) { preset in
            PresetCard(preset: preset) {
              onGeneratePreset(preset)
            }
          }
        }
      }
    }
    .padding(16)
  }
  
  // MARK: - Preset Generation Logic
  
  private func generatePresets() {
    isGenerating = true
    
    Task {
      // Simulate ML processing (100ms)
      try? await Task.sleep(nanoseconds: 100_000_000)
      
      // Generate presets based on scene type
      var presets: [GeneratedPreset] = []
      
      switch analysis.sceneType {
      case .portrait:
        presets = [
          GeneratedPreset(
            name: "Cinematic Portrait",
            icon: "person.fill",
            settings: [
              "brightness": 15,
              "contrast": 25,
              "vignetteIntensity": 0.6,
              "bloomIntensity": 0.4
            ]
          ),
          GeneratedPreset(
            name: "Noir Portrait",
            icon: "moon.fill",
            settings: [
              "brightness": -20,
              "contrast": 40,
              "saturation": 0.5,
              "vignetteIntensity": 0.8
            ]
          )
        ]
        
      case .landscape, .nature:
        presets = [
          GeneratedPreset(
            name: "Vivid Landscape",
            icon: "mountain.2.fill",
            settings: [
              "saturation": 1.4,
              "contrast": 15,
              "grainAmount": 0.2
            ]
          ),
          GeneratedPreset(
            name: "Vintage Film",
            icon: "film.fill",
            settings: [
              "saturation": 0.8,
              "grainAmount": 0.5,
              "vignetteIntensity": 0.4
            ]
          )
        ]
        
      case .architecture:
        presets = [
          GeneratedPreset(
            name: "Blueprint",
            icon: "square.grid.2x2",
            settings: [
              "contrast": 35,
              "saturation": 0.3,
              "ditherThreshold": 100
            ]
          ),
          GeneratedPreset(
            name: "Urban Glow",
            icon: "building.2.fill",
            settings: [
              "brightness": 10,
              "bloomIntensity": 0.7,
              "bloomRadius": 30
            ]
          )
        ]
        
      case .macro:
        presets = [
          GeneratedPreset(
            name: "Macro Detail",
            icon: "camera.macro",
            settings: [
              "contrast": 30,
              "saturation": 1.3,
              "bloomIntensity": 0.3
            ]
          )
        ]
        
      case .abstract:
        presets = [
          GeneratedPreset(
            name: "Glitch Art",
            icon: "waveform.path",
            settings: [
              "saturation": 1.5,
              "grainAmount": 0.4
            ]
          ),
          GeneratedPreset(
            name: "Dither Matrix",
            icon: "circle.grid.cross",
            settings: [
              "ditherThreshold": 80,
              "contrast": 20
            ]
          )
        ]
      }
      
      await MainActor.run {
        generatedPresets = presets
        isGenerating = false
      }
    }
  }
}

// MARK: - Generated Preset Model

public struct GeneratedPreset: Identifiable, Sendable {
  public let id: UUID
  public let name: String
  public let icon: String
  public let settings: [String: Float]
  
  public init(
    id: UUID = UUID(),
    name: String,
    icon: String,
    settings: [String: Float]
  ) {
    self.id = id
    self.name = name
    self.icon = icon
    self.settings = settings
  }
}

// MARK: - Preset Card

private struct PresetCard: View {
  let preset: GeneratedPreset
  let onApply: () -> Void
  
  var body: some View {
    Button(action: onApply) {
      VStack(spacing: 8) {
        Image(systemName: preset.icon)
          .font(.system(size: 28))
          .foregroundStyle(SpatialDesignTokens.acidAccent)
          .frame(height: 44)
        
        Text(preset.name)
          .font(.system(size: 14, weight: .medium))
          .foregroundStyle(SpatialDesignTokens.textPrimary)
          .multilineTextAlignment(.center)
          .lineLimit(2)
      }
      .frame(maxWidth: .infinity)
      .padding(.vertical, 16)
      .background(
        RoundedRectangle(cornerRadius: 12)
          .fill(Color.white.opacity(0.05))
          .overlay(
            RoundedRectangle(cornerRadius: 12)
              .stroke(Color.white.opacity(0.2), lineWidth: 1)
          )
      )
    }
    .buttonStyle(.plain)
  }
}

// MARK: - 3. StyleTransferPreview Component

/// Neural style transfer with real-time preview (placeholder implementation)
public struct StyleTransferPreview: View {
  @Binding var selectedStyle: ArtisticStyle?
  @Binding var intensity: Float
  let onApplyStyle: (ArtisticStyle, Float) -> Void
  
  public init(
    selectedStyle: Binding<ArtisticStyle?>,
    intensity: Binding<Float>,
    onApplyStyle: @escaping (ArtisticStyle, Float) -> Void
  ) {
    self._selectedStyle = selectedStyle
    self._intensity = intensity
    self.onApplyStyle = onApplyStyle
  }
  
  public var body: some View {
    VStack(spacing: 16) {
      // Header
      HStack {
        Image(systemName: "paintbrush.fill")
          .foregroundStyle(SpatialDesignTokens.acidAccent)
        Text("Style Transfer")
          .font(.system(size: 18, weight: .semibold))
          .foregroundStyle(SpatialDesignTokens.textPrimary)
        Spacer()
      }
      
      // Style Grid
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 12) {
          ForEach(ArtisticStyle.allCases) { style in
            StyleCard(
              style: style,
              isSelected: selectedStyle == style,
              onSelect: {
                selectedStyle = style
              }
            )
          }
        }
        .padding(.horizontal, 16)
      }
      .padding(.horizontal, -16)
      
      // Intensity Slider
      if selectedStyle != nil {
        VStack(alignment: .leading, spacing: 8) {
          HStack {
            Text("Intensity")
              .font(.system(size: 14, weight: .medium))
              .foregroundStyle(.secondary)
            Spacer()
            Text("\(Int(intensity * 100))%")
              .font(.system(size: 14, weight: .semibold))
              .foregroundStyle(SpatialDesignTokens.textPrimary)
          }
          
          Slider(value: $intensity, in: 0...1)
            .tint(SpatialDesignTokens.acidAccent)
        }
        
        // Apply Button
        Button {
          if let style = selectedStyle {
            onApplyStyle(style, intensity)
          }
        } label: {
          Text("Apply Style")
            .font(.system(size: 16, weight: .semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
              RoundedRectangle(cornerRadius: 12)
                .fill(SpatialDesignTokens.acidAccent.opacity(0.2))
                .overlay(
                  RoundedRectangle(cornerRadius: 12)
                    .stroke(SpatialDesignTokens.acidAccent, lineWidth: 1.5)
                )
            )
        }
      }
    }
    .padding(16)
  }
}

// MARK: - Artistic Style Model

public enum ArtisticStyle: String, CaseIterable, Identifiable, Sendable {
  case vanGogh = "Van Gogh"
  case monet = "Monet"
  case picasso = "Picasso"
  case kandinsky = "Kandinsky"
  case munch = "Munch"
  case ukiyoe = "Ukiyo-e"
  case cubism = "Cubism"
  case abstract = "Abstract"
  case watercolor = "Watercolor"
  case sketch = "Sketch"
  
  public var id: String { rawValue }
  
  public var icon: String {
    switch self {
    case .vanGogh: return "paintpalette.fill"
    case .monet: return "water.waves"
    case .picasso: return "square.split.2x2"
    case .kandinsky: return "circle.hexagongrid.fill"
    case .munch: return "waveform.path"
    case .ukiyoe: return "mountain.2.fill"
    case .cubism: return "square.grid.3x3"
    case .abstract: return "scribble"
    case .watercolor: return "drop.fill"
    case .sketch: return "pencil.line"
    }
  }
}

// MARK: - Style Card

private struct StyleCard: View {
  let style: ArtisticStyle
  let isSelected: Bool
  let onSelect: () -> Void
  
  var body: some View {
    Button(action: onSelect) {
      VStack(spacing: 8) {
        Image(systemName: style.icon)
          .font(.system(size: 24))
          .foregroundStyle(
            isSelected ? SpatialDesignTokens.acidAccent : .secondary
          )
          .frame(width: 60, height: 60)
          .background(
            Circle()
              .fill(Color.white.opacity(isSelected ? 0.15 : 0.05))
              .overlay(
                Circle()
                  .stroke(
                    isSelected ? SpatialDesignTokens.acidAccent : Color.clear,
                    lineWidth: 2
                  )
              )
          )
        
        Text(style.rawValue)
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(
            isSelected ? SpatialDesignTokens.textPrimary : .secondary
          )
      }
    }
    .buttonStyle(.plain)
  }
}
