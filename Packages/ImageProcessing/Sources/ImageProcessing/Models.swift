import SwiftUI
import UIKit

public enum PipelineType: String, CaseIterable, Identifiable, Sendable {
  case original = "original"
  case acidPool = "acid-pool"
  case grimdark = "grimdark"
  case sliceOfLife = "slice-of-life"

  public var id: String { rawValue }

  public var label: String {
    switch self {
    case .original: return "ORIGINAL"
    case .acidPool: return "ACID POOL"
    case .grimdark: return "GRIMDARK"
    case .sliceOfLife: return "SLICE OF LIFE"
    }
  }
}

public enum DitherMethod: String, CaseIterable, Codable, Sendable {
    case bayer = "Bayer"
    case none = "None"
}

public enum FrameType: String, CaseIterable, Identifiable, Sendable, CustomStringConvertible {
  case none
  case win95
  case dos
  case atari

  public var id: String { rawValue }

  public var displayName: String {
    switch self {
    case .none: return "None"
    case .win95: return "Windows 95"
    case .dos: return "DOS"
    case .atari: return "Atari"
    }
  }

  public var description: String { displayName }
}

public enum FontStyle: String, CaseIterable, Identifiable, Sendable, CustomStringConvertible {
  case perfectDOS = "Perfect DOS VGA 437"
  case ibmVGA = "IBM VGA 8x16"

  public var id: String { rawValue }

  public var fontName: String {
    switch self {
    case .perfectDOS:
      return "Perfect DOS VGA 437"
    case .ibmVGA:
      return "Menlo"
    }
  }

  public var displayName: String {
    switch self {
    case .perfectDOS:
      return "Perfect DOS VGA 437"
    case .ibmVGA:
      return "IBM VGA 8x16"
    }
  }

  public var description: String { displayName }
}

public enum ShaderType: String, CaseIterable, Identifiable, Sendable, CustomStringConvertible {
  case none
  case crtRoyale = "CRT-Royale"
  case megaBezel = "Mega-Bezel"

  public var id: String { rawValue }

  public var displayName: String {
    switch self {
    case .none: return "None"
    case .crtRoyale: return "CRT Royale"
    case .megaBezel: return "Mega Bezel"
    }
  }

  public var description: String {
    switch self {
    case .none: return "None"
    case .crtRoyale: return "CRT Royale"
    case .megaBezel: return "Mega Bezel"
    }
  }
}

public enum AnimationExportFormat: String, CaseIterable, Identifiable, Sendable {
  case video
  case gif

  public var id: String { rawValue }
}

public enum SegmentationMode: String, CaseIterable, Identifiable, Sendable {
  case none = "Off"
  case background = "Background"
  case subject = "Subject"

  public var id: String { rawValue }
}

public enum SegmentationQuality: String, CaseIterable, Identifiable, Sendable {
  case fast = "Fast"
  case balanced = "Balanced"

  public var id: String { rawValue }
}

public enum ASCIIMode: String, CaseIterable, Identifiable, Sendable, Codable, CustomStringConvertible {
  case none
  case standard  // Balanced 10-70 character ramp: .:-=+*#%@
  case dense     // More characters for higher detail
  case minimal   // Fewer characters for lower detail

  public var id: String { rawValue }

  public var description: String { displayName }

  public var label: String {
    rawValue.uppercased()
  }

  public var displayName: String {
    switch self {
    case .none: return "None"
    case .standard: return "Standard"
    case .dense: return "Dense"
    case .minimal: return "Minimal"
    }
  }
  
  /// Character ramp for luminance mapping (dark to light)
  public var characterRamp: String {
    switch self {
    case .none: return " "
    case .standard: return "@%#*+=-:. "  // 10 chars, balanced
    case .dense: return "$@B%8&WM#*oahkbdpqwmZO0QLCJUYXzcvunxrjft/\\|()1{}[]?-_+~<>i!lI;:,\"^`'. "  // Many chars for dense detail
    case .minimal: return "@%#*+=-:. "  // 8 chars for minimal detail
    }
  }
  
  /// Posterization levels for each style
  public var posterizeLevels: Int {
    switch self {
    case .none: return 256
    case .standard: return 10
    case .dense: return 8
    case .minimal: return 6
    }
  }
}

// MARK: - Main Effect Pipeline Architecture
// Основной режим рендеринга (Взаимоисключающий)
public enum MainEffectMode: String, CaseIterable, Identifiable, Sendable {
  case original = "ORIGINAL"
  case dither = "DITHER"
  case ascii = "ASCII"
  case glitch = "GLITCH"
  case vhs = "VHS"
  case bayerDither = "BAYER_DITHER"

  public var id: String { rawValue }

  public var label: String {
    switch self {
    case .original: return "ORIGINAL"
    case .dither: return "DITHER"
    case .ascii: return "ASCII"
    case .glitch: return "GLITCH"
    case .vhs: return "VHS"
    case .bayerDither: return "BAYER"
    }
  }
}

// MARK: - Generative Input Sources (v4.7)
// SAFETY NOTE: This is an INPUT source, not an effect - feeds into the pipeline BEFORE Pass A
public enum GenerativeSource: String, CaseIterable, Identifiable, Sendable {
  case none = "none"
  case plasma = "plasma"
  case perlinNoise = "perlin_noise"
  case meshGradient = "mesh_gradient"
  case synthGrid = "synth_grid"
  case cellularAutomata = "cellular_automata"

  public var id: String { rawValue }

  public var label: String {
    switch self {
    case .none: return "NONE"
    case .plasma: return "PLASMA"
    case .perlinNoise: return "PERLIN NOISE"
    case .meshGradient: return "MESH GRADIENT"
    case .synthGrid: return "SYNTH GRID"
    case .cellularAutomata: return "CELLULAR AUTOMATA"
    }
  }

  public var description: String {
    switch self {
    case .none: return "No generative source"
    case .plasma: return "Animated liquid colors"
    case .perlinNoise: return "Organic noise patterns"
    case .meshGradient: return "Smooth color transitions"
    case .synthGrid: return "Retro-wave perspective grid"
    case .cellularAutomata: return "Evolving cellular patterns"
    }
  }
}

// MARK: - Generative Settings Container (v4.7)

public struct GenerativeSettings: Equatable, Sendable {
    public var source: GenerativeSource = .none
    public var plasmaSettings: PlasmaSettings = .init()
    public var cellularAutomataSettings: CellularAutomataSettings = .init()
    public var synthGridSettings: SynthGridSettings = .init()
    public var meshGradientSettings: MeshGradientSettings = .init()

    public init() {}
}

// MARK: - v4.4.0: Enhanced Dither Settings

/// Color space for palette matching (v4.4.0)
public enum ColorSpace: String, CaseIterable, Identifiable, Sendable, Codable {
  case linearRGB = "linear-rgb"
  case okLab = "oklab"

  public var id: String { rawValue }

  public var displayName: String {
    switch self {
    case .linearRGB: return "Linear RGB"
    case .okLab: return "OKLab (Perceptual)"
    }
  }

  public var description: String {
    switch self {
    case .linearRGB: return "Fast, good for retro look"
    case .okLab: return "Perceptually uniform, better gradients"
    }
  }
}

/// Palette matching mode (v4.4.0)
public enum PaletteMode: String, CaseIterable, Identifiable, Sendable, Codable {
  case nearestColor = "nearest"
  case gradientMap = "gradient"

  public var id: String { rawValue }

  public var displayName: String {
    switch self {
    case .nearestColor: return "Nearest Color"
    case .gradientMap: return "Gradient Map"
    }
  }

  public var description: String {
    switch self {
    case .nearestColor: return "Match each pixel to closest palette color"
    case .gradientMap: return "Map brightness to palette gradient"
    }
  }
}

public struct DitherSettings: Codable, Equatable, Sendable {
    public var method: DitherMethod
    public var threshold: Double
    public var intensity: Double
    public var paletteName: String // Имя палитры

    // v4.4.0: Enhanced dithering properties
    public var usePreviewMode: Bool = false
    public var ditherStrength: Double = 1.0
    public var colorSpace: ColorSpace = .linearRGB
    public var paletteMode: PaletteMode = .nearestColor
    public var voidInversion: Bool = false

    public init(
        method: DitherMethod = .bayer,
        threshold: Double = 0.5,
        intensity: Double = 1.0,
        paletteName: String = "Game Boy",
        usePreviewMode: Bool = false,
        ditherStrength: Double = 1.0,
        colorSpace: ColorSpace = .linearRGB,
        paletteMode: PaletteMode = .nearestColor,
        voidInversion: Bool = false
    ) {
        self.method = method
        self.threshold = threshold
        self.intensity = intensity
        self.paletteName = paletteName
        self.usePreviewMode = usePreviewMode
        self.ditherStrength = ditherStrength
        self.colorSpace = colorSpace
        self.paletteMode = paletteMode
        self.voidInversion = voidInversion
    }
}

public struct ASCIISettings: Codable, Equatable, Sendable {
    public var style: ASCIIMode
    public var cellSize: Int
    public var inverted: Bool
    public var colorMode: Bool // True = цветной, False = ч/б

    public init(style: ASCIIMode = .standard, cellSize: Int = 8, inverted: Bool = false, colorMode: Bool = true) {
        self.style = style
        self.cellSize = cellSize
        self.inverted = inverted
        self.colorMode = colorMode
    }
}

// Параметры режима Glitch
// v4.6.0: Professional Glitch System with multiple effects
public struct GlitchSettings: Equatable, Sendable {
  public var intensity: Float = 0.5
  public var scanShift: Int = 10
  
  // v4.6.0: Advanced Glitch Parameters
  public var blockDisplacement: Double = 0.5  // Block Displacement intensity
  public var lineTearing: Double = 0.3        // Line Tearing intensity
  public var rgbSplit: Double = 0.8           // RGB Channel Separation
  public var vhsEffect: Double = 0.4          // VHS-style noise
  public var weirdSlices: Double = 0.6        // Random slice displacement
  public var gridSize: Int = 16               // Block grid size for displacement
  public var frequency: Int = 100             // Line tearing frequency
  public var animationSpeed: Double = 1.0     // Animation speed multiplier
  
  // v4.6.0: Luma Breathing (pulsing highlights)
  public var lumaBreathingEnabled: Bool = false
  public var lumaBreathingIntensity: Double = 0.5
  public var lumaBreathingSpeed: Double = 1.2
  public var lumaBreathingThreshold: Double = 0.72

  public init(
    intensity: Float = 0.5,
    scanShift: Int = 10,
    blockDisplacement: Double = 0.5,
    lineTearing: Double = 0.3,
    rgbSplit: Double = 0.8,
    vhsEffect: Double = 0.4,
    weirdSlices: Double = 0.6,
    gridSize: Int = 16,
    frequency: Int = 100,
    animationSpeed: Double = 1.0,
    lumaBreathingEnabled: Bool = false,
    lumaBreathingIntensity: Double = 0.5,
    lumaBreathingSpeed: Double = 1.2,
    lumaBreathingThreshold: Double = 0.72
  ) {
    self.intensity = intensity
    self.scanShift = scanShift
    self.blockDisplacement = blockDisplacement
    self.lineTearing = lineTearing
    self.rgbSplit = rgbSplit
    self.vhsEffect = vhsEffect
    self.weirdSlices = weirdSlices
    self.gridSize = gridSize
    self.frequency = frequency
    self.animationSpeed = animationSpeed
    self.lumaBreathingEnabled = lumaBreathingEnabled
    self.lumaBreathingIntensity = lumaBreathingIntensity
    self.lumaBreathingSpeed = lumaBreathingSpeed
    self.lumaBreathingThreshold = lumaBreathingThreshold
  }
  
  /// Check if any glitch effect is enabled
  public var hasActiveEffects: Bool {
    intensity > 0 || blockDisplacement > 0 || lineTearing > 0 || rgbSplit > 0 || vhsEffect > 0
  }
}

// MARK: - VHS Effect Settings (v4.7.0)
// Dedicated VHS/retro tape effect as separate Main Effect
public struct VHSSettings: Equatable, Sendable {
  /// RGB channel separation (chromatic aberration) - 0-4 intensity
  public var rgbShift: Int = 0
  /// Horizontal scanlines intensity - 0-4
  public var scanlines: Int = 0
  /// Barrel/lens distortion - 0-4
  public var distortion: Int = 0
  /// Static/snow noise - 0-2
  public var noise: Int = 0
  /// Horizontal tearing/glitch lines - 0-4
  public var glitches: Int = 0
  /// Film grain overlay - 0-2
  public var grain: Int = 0
  /// Temporal phase shift animation - 0-2
  public var animation: Int = 0

  public init(
    rgbShift: Int = 0,
    scanlines: Int = 0,
    distortion: Int = 0,
    noise: Int = 0,
    glitches: Int = 0,
    grain: Int = 0,
    animation: Int = 0
  ) {
    self.rgbShift = rgbShift
    self.scanlines = scanlines
    self.distortion = distortion
    self.noise = noise
    self.glitches = glitches
    self.grain = grain
    self.animation = animation
  }

  /// Check if any VHS effect parameter is active
  public var hasActiveEffects: Bool {
    rgbShift > 0 || scanlines > 0 || distortion > 0 || noise > 0 || glitches > 0 || grain > 0
  }
}

// MARK: - v4.7.0: Plasma Generator Settings

public struct PlasmaSettings: Equatable, Sendable {
    public var intensity: Float = 1.0
    public var frequency: Float = 1.0
    public var colorShift: Float = 0.0
    public var perspective: Float = 0.15

    public init(
        intensity: Float = 1.0,
        frequency: Float = 1.0,
        colorShift: Float = 0.0,
        perspective: Float = 0.15
    ) {
        self.intensity = intensity
        self.frequency = frequency
        self.colorShift = colorShift
        self.perspective = perspective
    }
}

// MARK: - v4.7.0: Cellular Automata Settings

public struct CellularAutomataSettings: Equatable, Sendable {
    public var ruleSeed: Float = 0.0
    public var evolutionRate: Float = 1.0
    public var initialDensity: Float = 0.5
    public var cellSize: Float = 10.0

    public init(
        ruleSeed: Float = 0.0,
        evolutionRate: Float = 1.0,
        initialDensity: Float = 0.5,
        cellSize: Float = 10.0
    ) {
        self.ruleSeed = ruleSeed
        self.evolutionRate = evolutionRate
        self.initialDensity = initialDensity
        self.cellSize = cellSize
    }
}

// MARK: - v4.7.0: Synth Grid Settings

public struct SynthGridSettings: Equatable, Sendable {
    public var intensity: Float = 1.0
    public var gridFrequency: Float = 5.0
    public var waveAmplitude: Float = 0.5
    public var waveFrequency: Float = 2.0
    public var perspective: Float = 0.15
    public var horizon: Float = 0.4
    public var glowIntensity: Float = 0.3

    public init(
        intensity: Float = 1.0,
        gridFrequency: Float = 5.0,
        waveAmplitude: Float = 0.5,
        waveFrequency: Float = 2.0,
        perspective: Float = 0.15,
        horizon: Float = 0.4,
        glowIntensity: Float = 0.3
    ) {
        self.intensity = intensity
        self.gridFrequency = gridFrequency
        self.waveAmplitude = waveAmplitude
        self.waveFrequency = waveFrequency
        self.perspective = perspective
        self.horizon = horizon
        self.glowIntensity = glowIntensity
    }
}

// MARK: - v4.7.0: Mesh Gradient Settings

public struct MeshGradientControlPoint: Equatable, Sendable {
    public var position: CGPoint
    public var color: Color

    public init(position: CGPoint, color: Color) {
        self.position = position
        self.color = color
    }

    public static func == (lhs: MeshGradientControlPoint, rhs: MeshGradientControlPoint) -> Bool {
        lhs.position == rhs.position && lhs.color.description == rhs.color.description
    }
}

public struct MeshGradientSettings: Equatable, Sendable {
    public var intensity: Float = 1.0
    public var controlPoints: [MeshGradientControlPoint]

    public init(
        intensity: Float = 1.0,
        controlPoints: [MeshGradientControlPoint] = []
    ) {
        self.intensity = intensity
        self.controlPoints = controlPoints
    }
}

// MARK: - Unified Bloom Settings
// Замена двух дублирующих структур на одну

/// Advanced bloom effect settings
/// Используется и как standalone, и внутри PostEffects
public struct BloomSettings: Equatable, Sendable {
    public var isEnabled: Bool
    public var threshold: Float      // Brightness threshold (0.0-1.0)
    public var intensity: Float      // Bloom intensity multiplier (0.0-3.0)
    public var blurRadius: Float     // Gaussian blur radius in pixels (1-50)
    public var blendAmount: Float    // Blend with original (0.0-1.0)

    public init(
        isEnabled: Bool = false,
        threshold: Float = 0.7,
        intensity: Float = 1.2,
        blurRadius: Float = 15.0,
        blendAmount: Float = 0.3
    ) {
        self.isEnabled = isEnabled
        self.threshold = threshold
        self.intensity = intensity
        self.blurRadius = blurRadius
        self.blendAmount = blendAmount
    }

    /// Check if bloom has visible effect
    public var hasActiveEffects: Bool {
        isEnabled && intensity > 0.01 && blurRadius > 0.5
    }

    // MARK: - Backward Compatibility

    /// Alias for blurRadius (для совместимости со старым API)
    public var radius: Float {
        get { blurRadius }
        set { blurRadius = newValue }
    }
}

// MARK: - Phosphor Mask Settings (CRT Royale)

/// CRT phosphor mask settings for aperture grille simulation
public struct PhosphorMaskSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var intensity: Float = 0.8     // Mask intensity (0.0-1.0)
    public var frequency: Float = 1.0     // Stripe frequency multiplier

    public init(
        isEnabled: Bool = false,
        intensity: Float = 0.8,
        frequency: Float = 1.0
    ) {
        self.isEnabled = isEnabled
        self.intensity = intensity
        self.frequency = frequency
    }

    /// Check if phosphor mask is effectively active
    public var hasActiveEffects: Bool {
        isEnabled && intensity > 0.01
    }
}

// v4.6.0: Professional CRT Effect Settings
public struct CRTEffectSettings: Equatable, Sendable {
  public var algorithm: CRTAlgorithm = .royale
  public var curvature: Double = 0.18
  public var scanlines: Double = 0.22
  public var phosphorMask: Double = 0.12
  public var chromaBleed: Double = 0.35
  public var vignette: Double = 0.38
  public var noise: Double = 0.10
  public var bloomEnabled: Bool = true
  public var bloomIntensity: Double = 0.3
  
  /// CRT Algorithm selection - CRT Royale or Mega Bezel only
  public enum CRTAlgorithm: String, CaseIterable, Identifiable, Sendable {
    case royale = "crt-royale"
    case megaBezel = "mega-bezel"
    
    public var id: String { rawValue }
    
    public var displayName: String {
      switch self {
      case .royale: return "CRT Royale"
      case .megaBezel: return "Mega Bezel"
      }
    }
    
    public var description: String {
      switch self {
      case .royale: return "Accurate phosphor simulation with intelligent scanlines"
      case .megaBezel: return "Full CRT experience with dynamic reflections"
      }
    }
  }
  
  public init(
    algorithm: CRTAlgorithm = .royale,
    curvature: Double = 0.18,
    scanlines: Double = 0.22,
    phosphorMask: Double = 0.12,
    chromaBleed: Double = 0.35,
    vignette: Double = 0.38,
    noise: Double = 0.10,
    bloomEnabled: Bool = true,
    bloomIntensity: Double = 0.3
  ) {
    self.algorithm = algorithm
    self.curvature = curvature
    self.scanlines = scanlines
    self.phosphorMask = phosphorMask
    self.chromaBleed = chromaBleed
    self.vignette = vignette
    self.noise = noise
    self.bloomEnabled = bloomEnabled
    self.bloomIntensity = bloomIntensity
  }
}

// PHASE 2: Post-Effect Types for Ordered Processing
public enum PostEffectType: String, CaseIterable, Identifiable, Sendable {
  case bloom = "bloom"
  case vignette = "vignette"
  case grain = "grain"
  case scanlines = "scanlines"
  case crt = "crt"
  case phosphorMask = "phosphor_mask" // CRT Phosphor Mask effect
  case abyss = "abyss" // PHASE 2: Gravitational lens distortion
  case lumaBreathing = "luma_breathing" // Luma pulse / breathing glow
  case textOverlay = "text_overlay"

  public var id: String { rawValue }

  public var label: String {
    switch self {
    case .bloom: return "BLOOM"
    case .vignette: return "VIGNETTE"
    case .grain: return "GRAIN"
    case .scanlines: return "SCANLINES"
    case .crt: return "CRT"
    case .phosphorMask: return "PHOSPHOR"
    case .abyss: return "ABYSS"
    case .lumaBreathing: return "LUMA"
    case .textOverlay: return "TEXT OVERLAY"
    }
  }

  public var displayName: String {
    switch self {
    case .bloom: return "Bloom"
    case .vignette: return "Vignette"
    case .grain: return "Grain"
    case .scanlines: return "Scanlines"
    case .crt: return "CRT"
    case .phosphorMask: return "Phosphor Mask"
    case .abyss: return "Abyss"
    case .lumaBreathing: return "Luma Breathing"
    case .textOverlay: return "Text Overlay"
    }
  }
}

// Post-процессинг эффекты (стекируемые)
// PHASE 2: Effects are applied in strict order defined by effectOrder array
public struct PostEffects: Equatable, Sendable {
  // Nested effect settings for better organization
  public var bloom = BloomSettings()
  public var vignette = VignetteSettings()
  public var grain = GrainSettings()
  public var scanlines = ScanlinesSettings()
  public var crt = CRTSettings()
  public var phosphorMask = PhosphorMaskSettings()

  // PHASE 2: Abyss (gravitational lens distortion)
  public var abyssEnabled: Bool = false
  public var abyssStrength: Float = 0.5 // 0.0 = no distortion, 1.0 = maximum black hole effect
  public var abyssRadius: Float = 0.4 // 0.0 = center point, 1.0 = full image

  // Luma Breathing (pulsing glow on bright areas)
  public var lumaBreathingEnabled: Bool = false
  public var lumaBreathingIntensity: Float = 0.5
  public var lumaBreathingSpeed: Float = 1.2
  public var lumaBreathingThreshold: Float = 0.72

  public var textOverlayEnabled: Bool = false



  public struct VignetteSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var intensity: Float = 0.5

    public init(isEnabled: Bool = false, intensity: Float = 0.5) {
      self.isEnabled = isEnabled
      self.intensity = intensity
    }
  }

  public struct GrainSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var amount: Float = 0.2

    public init(isEnabled: Bool = false, amount: Float = 0.2) {
      self.isEnabled = isEnabled
      self.amount = amount
    }
  }

  public struct ScanlinesSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var intensity: Float = 0.3

    public init(isEnabled: Bool = false, intensity: Float = 0.3) {
      self.isEnabled = isEnabled
      self.intensity = intensity
    }
  }

  public struct CRTSettings: Equatable, Sendable {
    public var isEnabled: Bool = false
    public var intensity: Float = 0.5

    public init(isEnabled: Bool = false, intensity: Float = 0.5) {
      self.isEnabled = isEnabled
      self.intensity = intensity
    }
  }
  
  // PHASE 2: Processing order (applied left to right)
  // This ensures consistent, predictable results when stacking effects
  public static let effectOrder: [PostEffectType] = [
    .bloom,         // 1. Add glow first (multiplicative)
    .phosphorMask,  // 2. Apply phosphor mask (before other effects)
    .lumaBreathing, // 3. Pulse bright areas (before distortion)
    .abyss,         // 4. Distort space (geometric)
    .vignette,      // 5. Darken edges (before adding noise)
    .grain,         // 6. Add texture (before scan effects)
    .scanlines,     // 7. Horizontal lines (before CRT curvature)
    .crt,           // 8. Screen curvature (spatial distortion)
    .textOverlay    // 9. Text on top (always last)
  ]

  public init() {}
  
  // PHASE 2: Helper to get enabled effects in processing order
  public func enabledEffects() -> [PostEffectType] {
    Self.effectOrder.filter { type in
      switch type {
      case .bloom: return bloomEnabled
      case .phosphorMask: return phosphorMask.isEnabled
      case .vignette: return vignetteEnabled
      case .grain: return grainEnabled
      case .scanlines: return scanlinesEnabled
      case .crt: return crtEnabled
      case .abyss: return abyssEnabled
      case .lumaBreathing: return lumaBreathingEnabled
      case .textOverlay: return textOverlayEnabled
      }
    }
  }

  // Helper methods for UI wire-up
  public func isEnabled(_ effect: PostEffectType) -> Bool {
    switch effect {
    case .bloom: return bloom.isEnabled
    case .phosphorMask: return phosphorMask.isEnabled
    case .vignette: return vignette.isEnabled
    case .grain: return grain.isEnabled
    case .scanlines: return scanlines.isEnabled
    case .crt: return crt.isEnabled
    case .abyss: return abyssEnabled
    case .lumaBreathing: return lumaBreathingEnabled
    case .textOverlay: return textOverlayEnabled
    }
  }

  public func isActive(_ effect: PostEffectType) -> Bool {
    return isEnabled(effect)
  }

  public mutating func toggleEffect(_ effect: PostEffectType, isEnabled: Bool) {
    switch effect {
    case .bloom: bloom.isEnabled = isEnabled
    case .phosphorMask: phosphorMask.isEnabled = isEnabled
    case .vignette: vignette.isEnabled = isEnabled
    case .grain: grain.isEnabled = isEnabled
    case .scanlines: scanlines.isEnabled = isEnabled
    case .crt: crt.isEnabled = isEnabled
    case .abyss: abyssEnabled = isEnabled
    case .lumaBreathing: lumaBreathingEnabled = isEnabled
    case .textOverlay: textOverlayEnabled = isEnabled
    }
  }

  public mutating func setActive(_ effect: PostEffectType, isActive: Bool) {
    toggleEffect(effect, isEnabled: isActive)
  }

  public func activeEffect() -> PostEffectType? {
    let enabled = enabledEffects()
    return enabled.first
  }

  // Legacy properties for backward compatibility
  public var bloomEnabled: Bool {
    get { bloom.isEnabled }
    set { bloom.isEnabled = newValue }
  }

  public var vignetteEnabled: Bool {
    get { vignette.isEnabled }
    set { vignette.isEnabled = newValue }
  }

  public var grainEnabled: Bool {
    get { grain.isEnabled }
    set { grain.isEnabled = newValue }
  }

  public var scanlinesEnabled: Bool {
    get { scanlines.isEnabled }
    set { scanlines.isEnabled = newValue }
  }

  public var crtEnabled: Bool {
    get { crt.isEnabled }
    set { crt.isEnabled = newValue }
  }
}

// MARK: - Screen Settings for UI Wire-Up
public struct ScreenSettings: Equatable, Sendable {
  public var crtCurveIntensity: Float = 0.0
  public var crtShader: ShaderType = .none
  public var frameStyle: FrameType = .none
  public var font: FontStyle = .perfectDOS

  public init(
    crtCurveIntensity: Float = 0.0,
    crtShader: ShaderType = .none,
    frameStyle: FrameType = .none,
    font: FontStyle = .perfectDOS
  ) {
    self.crtCurveIntensity = crtCurveIntensity
    self.crtShader = crtShader
    self.frameStyle = frameStyle
    self.font = font
  }
}

// MARK: - Legacy Settings for UI Wire-Up
public struct LegacySettings: Equatable, Sendable {
  public var pixelSize: Int = 3
  public var loop: Int = 50
  public var speed: Double = 1.0
  public var erosion: Int = 50
  public var invert: Bool = false
  public var mask: SegmentationMode = .none

  public init(
    pixelSize: Int = 3,
    loop: Int = 50,
    speed: Double = 1.0,
    erosion: Int = 50,
    invert: Bool = false,
    mask: SegmentationMode = .none
  ) {
    self.pixelSize = pixelSize
    self.loop = loop
    self.speed = speed
    self.erosion = erosion
    self.invert = invert
    self.mask = mask
  }
}

// MARK: - Preset Categories for UI Wire-Up
public enum PresetCategory: String, CaseIterable, Identifiable, Sendable {
  case acidPool = "acid-pool"
  case grimdark = "grimdark"
  case sliceOfLife = "slice-of-life"
  case vaporwave = "vaporwave"
  case cyberpunk = "cyberpunk"
  case dungeonSynth = "dungeon-synth"

  public var id: String { rawValue }

  public var displayName: String {
    switch self {
    case .acidPool: return "Acid Pool"
    case .grimdark: return "Grimdark"
    case .sliceOfLife: return "Slice of Life"
    case .vaporwave: return "Vaporwave"
    case .cyberpunk: return "Cyberpunk"
    case .dungeonSynth: return "Dungeon Synth"
    }
  }
}

public struct Palette: Identifiable, Hashable, Sendable {
  public let name: String
  public let hexColors: [String]

  public init(name: String, hexColors: [String]) {
    self.name = name
    self.hexColors = hexColors
  }

  public var id: String { name }

  public var colors: [SIMD3<Float>] {
    hexColors.map { $0.toRGBVector() }
  }

  public var uiColors: [Color] {
    hexColors.map { Color(hex: $0) }
  }
}

// MARK: - PHASE 3: Motion Offset for Parallax

/// Represents device motion offset for parallax effects (v3.1 PHASE 3)
public struct MotionOffset: Equatable, Sendable {
  public var x: Float // Horizontal offset (-1...1)
  public var y: Float // Vertical offset (-1...1)
  
  public init(x: Float = 0, y: Float = 0) {
    self.x = x
    self.y = y
  }
  
  public static let zero = MotionOffset(x: 0, y: 0)
}

public struct ProcessingSettings: Equatable, Sendable {
  // --- Core Parameters ---
  public var pixelSize: Int
  public var contrast: Int
  public var brightness: Int
  public var saturation: Float
  public var erosion: Int
  public var invert: Bool

  // --- Dither Params ---
  public var ditherThreshold: Int
  public var ditherMethod: DitherMethod
  public var palette: Palette

  // --- Main Effect Configs ---
  public var mainEffect: MainEffectMode
  public var ditherSettings: DitherSettings
  public var asciiSettings: ASCIISettings
  public var glitchSettings: GlitchSettings
  public var vhsSettings: VHSSettings
  public var bayerDitherSettings: BayerDitherSettings

  // --- Generative Source Configs (v4.7) ---
  public var generativeSettings: GenerativeSettings

  // --- Post-Process Configs ---
  public var postEffects: PostEffects

  // --- Shader/Effect Specifics ---
  public var shader: ShaderType // Используется для выбора CRT алгоритма
  public var scanIntensity: Double // Legacy, но используется в логике
  public var maskIntensity: Double // Legacy, но используется
  public var bloomIntensity: Float // Legacy/Fallback
  public var bloomRadius: Float    // Legacy/Fallback

  // --- Animation/Depth ---
  public var parallaxEnabled: Bool
  public var parallaxIntensity: Float
  public var motionOffset: MotionOffset
  public var exportTime: Float?

  public init(
    pixelSize: Int = 1,
    contrast: Int = 0,
    brightness: Int = 0,
    saturation: Float = 1.0,
    erosion: Int = 0,
    invert: Bool = false,
    ditherThreshold: Int = 128,
    ditherMethod: DitherMethod = .none,
    palette: Palette,
    shader: ShaderType = .none,
    scanIntensity: Double = 0.0,
    maskIntensity: Double = 0.0,
    bloomIntensity: Float = 0.0,
    bloomRadius: Float = 0.0,
    mainEffect: MainEffectMode = .original,
    ditherSettings: DitherSettings = DitherSettings(),
    asciiSettings: ASCIISettings = ASCIISettings(),
    glitchSettings: GlitchSettings = GlitchSettings(),
    vhsSettings: VHSSettings = VHSSettings(),
    bayerDitherSettings: BayerDitherSettings = BayerDitherSettings(),
    generativeSettings: GenerativeSettings = GenerativeSettings(),
    postEffects: PostEffects = PostEffects(),
    parallaxEnabled: Bool = false,
    parallaxIntensity: Float = 0.0,
    motionOffset: MotionOffset = .zero,
    exportTime: Float? = nil
  ) {
    self.pixelSize = pixelSize
    self.contrast = contrast
    self.brightness = brightness
    self.saturation = saturation
    self.erosion = erosion
    self.invert = invert
    self.ditherThreshold = ditherThreshold
    self.ditherMethod = ditherMethod
    self.palette = palette
    self.shader = shader
    self.scanIntensity = scanIntensity
    self.maskIntensity = maskIntensity
    self.bloomIntensity = bloomIntensity
    self.bloomRadius = bloomRadius
    self.mainEffect = mainEffect
    self.ditherSettings = ditherSettings
    self.asciiSettings = asciiSettings
    self.glitchSettings = glitchSettings
    self.vhsSettings = vhsSettings
    self.bayerDitherSettings = bayerDitherSettings
    self.generativeSettings = generativeSettings
    self.postEffects = postEffects
    self.parallaxEnabled = parallaxEnabled
    self.parallaxIntensity = parallaxIntensity
    self.motionOffset = motionOffset
    self.exportTime = exportTime
  }

  // Хелпер для дефолтных настроек
  public static func `default`(palettes: [Palette]) -> ProcessingSettings {
      let fallback = Palette(name: "Noir", hexColors: ["#000000", "#ffffff"])
      let terminalPalette = palettes.first(where: { $0.name == "Terminal" }) ?? palettes.first ?? fallback
      return ProcessingSettings(
          ditherMethod: .bayer,
          palette: terminalPalette,
          ditherSettings: DitherSettings(method: .bayer),
          asciiSettings: ASCIISettings(style: .standard, cellSize: 8, inverted: false, colorMode: true)
      )
  }

  // MARK: - UI Compatibility Properties

  /// Main effect mode for UI binding
  public var mainEffectMode: MainEffectMode {
    get { mainEffect }
    set { mainEffect = newValue }
  }

  /// Post effects wrapper for UI compatibility
  public var postEffectsWrapper: PostEffects {
    get { postEffects }
    set { postEffects = newValue }
  }
}

public struct TextOverlay: Identifiable, Hashable, Sendable {
  public let id: UUID
  public var content: String
  public var x: Double
  public var y: Double
  public var size: Double
  public var rotation: Double

  public init(id: UUID, content: String, x: Double, y: Double, size: Double, rotation: Double) {
    self.id = id
    self.content = content
    self.x = x
    self.y = y
    self.size = size
    self.rotation = rotation
  }
}

extension String {
  func toRGBVector() -> SIMD3<Float> {
    let hex = trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
    var int = UInt64()
    Scanner(string: hex).scanHexInt64(&int)
    let r, g, b: UInt64
    switch hex.count {
    case 6:
      (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
    default:
      (r, g, b) = (0, 0, 0)
    }
    return SIMD3<Float>(Float(r) / 255.0, Float(g) / 255.0, Float(b) / 255.0)
  }
}

public extension Color {
  init(hex: String) {
    let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
    var int = UInt64()
    Scanner(string: hex).scanHexInt64(&int)
    let r, g, b: Double
    switch hex.count {
    case 6:
      r = Double((int >> 16) & 0xFF) / 255.0
      g = Double((int >> 8) & 0xFF) / 255.0
      b = Double(int & 0xFF) / 255.0
    default:
      r = 0; g = 0; b = 0
    }
    self.init(red: r, green: g, blue: b)
  }
}

// MARK: - Swift 6 Concurrency Compliance
// FIX: Removed `public` so the conformance visibility matches UIImage.
// NOTE: Long term, avoid passing UIImage across actor boundaries.
extension UIImage: @unchecked Sendable {}

public let defaultPalettes: [Palette] = [
  // Classic category
  Palette(name: "Acid Fantasy", hexColors: ["#000000", "#1b4d00", "#39ff14", "#ffffff"]),
  Palette(name: "Grimdark Phosphor", hexColors: ["#000000", "#1b0f2a", "#2c3f1e", "#7cff4a"]),
  Palette(name: "Retro Anime Pastel", hexColors: [
    "#0b0b0b", "#3b2d4a", "#6b4e7a", "#9474a6",
    "#c2a6c9", "#f2e9ff", "#1a4f6e", "#4f7ba3",
    "#7faad1", "#b8d4ea", "#3f5d2b", "#6f8f52",
    "#a1b97a", "#e1e3b1", "#e3a86b", "#f5d3a5"
  ]),
  Palette(name: "Dungeon Synth", hexColors: ["#050505", "#1a2415", "#4e5d2d", "#c5d1a1"]),
  Palette(name: "PC-98 Art Style", hexColors: ["#000000", "#441166", "#aa22cc", "#00ffcc"]),
  Palette(name: "Lo-Fi Dark Fantasy", hexColors: ["#000000", "#1a1a1a", "#4b130a", "#76f9e0"]),
  Palette(name: "PC-DOS VGA", hexColors: ["#000000", "#0000aa", "#00aaaa", "#aaaaaa", "#ffffff"]),
  Palette(name: "Psychedelic Doom", hexColors: ["#000000", "#3d0000", "#ff0000", "#ffd700", "#ff00ff"]),
  Palette(name: "OSR (Sepia)", hexColors: ["#000000", "#2a1a0a", "#8b4513", "#deb887"]),
  Palette(name: "Zine Culture", hexColors: ["#0a0a0a", "#f4ecd8"]),
  
  // Noir category
  Palette(name: "Noir", hexColors: ["#000000", "#1a1a1a", "#333333", "#cccccc", "#ffffff"]),
  Palette(name: "Ink and Paper", hexColors: ["#fffef0", "#2a2a2a", "#1a1a1a"]),
  Palette(name: "Terminal", hexColors: ["#000000", "#00ff00"]),
  Palette(name: "Amber Glow", hexColors: ["#000000", "#331100", "#ff6600", "#ffaa00", "#ffdd99"]),
  
  // Retro Gaming
  Palette(name: "Game Boy", hexColors: ["#0f380f", "#306430", "#8bac0f", "#9bbc0f"]),
  Palette(name: "C64", hexColors: ["#000000", "#ffffff", "#813338", "#7159c1", "#593d8b", "#86c647", "#9a67b5", "#c1d3ff"]),
  Palette(name: "NES", hexColors: ["#000000", "#ff0000", "#00ff00", "#0000ff", "#ffff00"]),
  Palette(name: "CGA Magenta", hexColors: ["#000000", "#0000aa", "#aa0000", "#aa00aa"]),
  
  // Warm category
  Palette(name: "Sunset Blvd", hexColors: ["#000000", "#661100", "#bb3300", "#ff6600", "#ffaa00", "#ffdd99"]),
  Palette(name: "Campfire", hexColors: ["#1a0800", "#4d1a00", "#994d00", "#ff8c00", "#ffaa33"]),
  Palette(name: "Autumn Leaves", hexColors: ["#1a0f00", "#663300", "#cc6600", "#ff9933", "#ffcc66"]),
  Palette(name: "Terracotta", hexColors: ["#000000", "#662200", "#aa4400", "#dd7733", "#ffaa99"]),
  Palette(name: "Golden Hour", hexColors: ["#001100", "#333300", "#aa7700", "#ffdd00", "#ffff99"])
]

let bayerMatrix4x4: [[Int]] = [
  [0, 8, 2, 10],
  [12, 4, 14, 6],
  [3, 11, 1, 9],
  [15, 7, 13, 5]
]

public extension UIImage {
    /// Нормализует ориентацию изображения (запекает поворот в пиксели)
    func normalized() -> UIImage {
        if imageOrientation == .up { return self }

        UIGraphicsBeginImageContextWithOptions(size, false, scale)
        draw(in: CGRect(origin: .zero, size: size))
        let normalizedImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return normalizedImage ?? self
    }
}