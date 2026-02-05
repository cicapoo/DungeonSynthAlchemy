import Foundation
import ImageProcessing
import SwiftData

@Model
final class EditSession {
  var createdAt: Date
  var updatedAt: Date
  var pixelSize: Int
  var contrast: Int
  var brightness: Int
  var ditherThreshold: Int
  var ditherMethodRaw: String
  var erosion: Int
  var paletteName: String
  var invert: Bool
  var saturation: Float
  var favoritesData: Data
  var imageData: Data?

  // MARK: - UI State Persistence
  var selectedTabRaw: String = "Effects"
  var canvasScale: Double = 1.0
  var canvasOffsetX: Double = 0
  var canvasOffsetY: Double = 0
  
  // MARK: - New Pipeline Architecture
  var mainEffectRaw: String
  var ditherSettingsData: Data
  var asciiSettingsData: Data
  var glitchSettingsData: Data
  var postEffectsData: Data
  var shaderEffectsData: Data
  
  // MARK: - PHASE 3: Parallax Persistence
  var parallaxEnabled: Bool
  var parallaxIntensity: Float
  var motionOffsetData: Data

  init(
    settings: ProcessingSettings,
    favorites: [String],
    imageData: Data? = nil,
    selectedTabRaw: String = "Effects",
    canvasScale: Double = 1.0,
    canvasOffsetX: Double = 0,
    canvasOffsetY: Double = 0,
    now: Date = .now
  ) {
    createdAt = now
    updatedAt = now
    pixelSize = settings.pixelSize
    contrast = settings.contrast
    brightness = settings.brightness
    ditherThreshold = settings.ditherThreshold
    // v4.8.1: ditherMethodRaw kept for backward compatibility but no longer used
    ditherMethodRaw = "Bayer"
    erosion = settings.erosion
    paletteName = settings.palette.name
    invert = settings.invert
    saturation = settings.saturation
    favoritesData = Self.encodeFavorites(favorites)
    self.imageData = imageData
    self.selectedTabRaw = selectedTabRaw
    self.canvasScale = canvasScale
    self.canvasOffsetX = canvasOffsetX
    self.canvasOffsetY = canvasOffsetY

    // New pipeline
    mainEffectRaw = settings.mainEffect.rawValue
    ditherSettingsData = Self.encodeDitherSettings(settings.ditherSettings)
    asciiSettingsData = Self.encodeASCIISettings(settings.asciiSettings)
    glitchSettingsData = Self.encodeGlitchSettings(settings.glitchSettings)
    postEffectsData = Self.encodePostEffects(settings.postEffects)
    shaderEffectsData = Self.encodeShaderEffects(settings.shaderEffects)

    // PHASE 3: Parallax
    parallaxEnabled = settings.parallaxEnabled
    parallaxIntensity = settings.parallaxIntensity
    motionOffsetData = Self.encodeMotionOffset(settings.motionOffset)
  }

  func update(
    from settings: ProcessingSettings,
    favorites: [String],
    imageData: Data? = nil,
    selectedTabRaw: String = "Effects",
    canvasScale: Double = 1.0,
    canvasOffsetX: Double = 0,
    canvasOffsetY: Double = 0
  ) {
    updatedAt = .now
    pixelSize = settings.pixelSize
    contrast = settings.contrast
    brightness = settings.brightness
    ditherThreshold = settings.ditherThreshold
    // v4.8.1: ditherMethodRaw kept for backward compatibility but no longer used
    ditherMethodRaw = "Bayer"
    erosion = settings.erosion
    paletteName = settings.palette.name
    invert = settings.invert
    saturation = settings.saturation
    favoritesData = Self.encodeFavorites(favorites)
    self.imageData = imageData
    self.selectedTabRaw = selectedTabRaw
    self.canvasScale = canvasScale
    self.canvasOffsetX = canvasOffsetX
    self.canvasOffsetY = canvasOffsetY

    // New pipeline
    mainEffectRaw = settings.mainEffect.rawValue
    ditherSettingsData = Self.encodeDitherSettings(settings.ditherSettings)
    asciiSettingsData = Self.encodeASCIISettings(settings.asciiSettings)
    glitchSettingsData = Self.encodeGlitchSettings(settings.glitchSettings)
    postEffectsData = Self.encodePostEffects(settings.postEffects)
    shaderEffectsData = Self.encodeShaderEffects(settings.shaderEffects)

    // PHASE 3: Parallax
    parallaxEnabled = settings.parallaxEnabled
    parallaxIntensity = settings.parallaxIntensity
    motionOffsetData = Self.encodeMotionOffset(settings.motionOffset)
  }

  var favorites: [String] {
    Self.decodeFavorites(favoritesData)
  }

  func settings(palettes: [Palette]) -> ProcessingSettings {
    let fallback = ProcessingSettings.default(palettes: palettes)
    let palette = palettes.first(where: { $0.name == paletteName }) ?? fallback.palette

    // New pipeline
    let mainEffect = MainEffectMode(rawValue: mainEffectRaw) ?? fallback.mainEffect
    let ditherSettings = Self.decodeDitherSettings(ditherSettingsData)
    let asciiSettings = Self.decodeASCIISettings(asciiSettingsData)
    let glitchSettings = Self.decodeGlitchSettings(glitchSettingsData)
    let postEffects = Self.decodePostEffects(postEffectsData)
    let shaderEffects = Self.decodeShaderEffects(shaderEffectsData)

    // PHASE 3: Parallax
    let motionOffset = Self.decodeMotionOffset(motionOffsetData)

    // v4.8.1: ditherMethod removed - now uses ditherSettings from DitherEffect.swift
    return ProcessingSettings(
      pixelSize: pixelSize,
      contrast: contrast,
      brightness: brightness,
      saturation: saturation,
      erosion: erosion,
      invert: invert,
      ditherThreshold: ditherThreshold,
      ditherMethod: .bayer,  // v4.8.1: Always Bayer, actual settings in ditherSettings
      palette: palette,
      maskIntensity: 0.0,
      mainEffect: mainEffect,
      ditherSettings: ditherSettings,
      asciiSettings: asciiSettings,
      glitchSettings: glitchSettings,
      postEffects: postEffects,
      shaderEffects: shaderEffects,
      parallaxEnabled: parallaxEnabled,
      parallaxIntensity: parallaxIntensity,
      motionOffset: motionOffset
    )
  }

  private static func encodeFavorites(_ favorites: [String]) -> Data {
    (try? JSONEncoder().encode(favorites)) ?? Data()
  }

  private static func decodeFavorites(_ data: Data) -> [String] {
    (try? JSONDecoder().decode([String].self, from: data)) ?? []
  }



  // MARK: - New Pipeline Serialization
  // v4.8.0: Updated for unified DitherSettings

  private static func encodeDitherSettings(_ settings: DitherSettings) -> Data {
    let dict: [String: Any] = [
      "strength": settings.strength,
      "saturationBoost": settings.saturationBoost,
      "matrixSize": settings.matrixSize
    ]
    return (try? JSONSerialization.data(withJSONObject: dict)) ?? Data()
  }

  private static func decodeDitherSettings(_ data: Data) -> DitherSettings {
    guard let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
      return DitherSettings()
    }

    let strength = (dict["strength"] as? Float) ?? 0.8
    let saturationBoost = (dict["saturationBoost"] as? Float) ?? 0.3
    let matrixSize = (dict["matrixSize"] as? UInt32) ?? 4

    return DitherSettings(
      strength: strength,
      saturationBoost: saturationBoost,
      matrixSize: matrixSize
    )
  }

  private static func encodeASCIISettings(_ settings: ASCIISettings) -> Data {
    let dict: [String: Any] = [
      "style": settings.style.rawValue,
      "cellSize": settings.cellSize,
      "colorMode": settings.colorMode
    ]
    return (try? JSONSerialization.data(withJSONObject: dict)) ?? Data()
  }

  private static func decodeASCIISettings(_ data: Data) -> ASCIISettings {
    guard let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let styleStr = dict["style"] as? String,
          let style = ASCIIMode(rawValue: styleStr),
          let cellSize = dict["cellSize"] as? Int,
          let colorMode = dict["colorMode"] as? Bool else {
      return ASCIISettings()
    }
    return ASCIISettings(style: style, cellSize: cellSize, colorMode: colorMode)
  }

  private static func encodeGlitchSettings(_ settings: GlitchSettings) -> Data {
    let dict: [String: Any] = [
      "intensity": settings.intensity,
      "scanShift": settings.scanShift
    ]
    return (try? JSONSerialization.data(withJSONObject: dict)) ?? Data()
  }

  private static func decodeGlitchSettings(_ data: Data) -> GlitchSettings {
    guard let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let intensity = dict["intensity"] as? Float,
          let scanShift = dict["scanShift"] as? Int else {
      return GlitchSettings()
    }
    return GlitchSettings(intensity: intensity, scanShift: scanShift)
  }

  private static func encodePostEffects(_ effects: PostEffects) -> Data {
    let dict: [String: Any] = [
      "bloomEnabled": effects.bloom.isEnabled,
      "bloomIntensity": effects.bloom.intensity,
      "bloomRadius": effects.bloom.blurRadius,
      "vignetteEnabled": effects.vignette.isEnabled,
      "vignetteIntensity": effects.vignette.intensity,
      "grainEnabled": effects.grain.isEnabled,
      "grainAmount": effects.grain.amount,
      "scanlinesEnabled": effects.scanlines.isEnabled,
      "scanlinesLineSize": effects.scanlines.lineSize,
      "scanlinesDarkness": effects.scanlines.darkness,
      "textOverlayEnabled": effects.textOverlayEnabled,
      // PHASE 2: Abyss effect
      "abyssEnabled": effects.abyssEnabled,
      "abyssStrength": effects.abyssStrength,
      "abyssRadius": effects.abyssRadius
    ]
    return (try? JSONSerialization.data(withJSONObject: dict)) ?? Data()
  }

  private static func decodePostEffects(_ data: Data) -> PostEffects {
    guard let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
      return PostEffects()
    }
    var effects = PostEffects()
    effects.bloom.isEnabled = dict["bloomEnabled"] as? Bool ?? false
    effects.bloom.intensity = (dict["bloomIntensity"] as? NSNumber)?.floatValue ?? 0.5
    effects.bloom.blurRadius = (dict["bloomRadius"] as? NSNumber)?.floatValue ?? 15.0
    effects.vignette.isEnabled = dict["vignetteEnabled"] as? Bool ?? false
    effects.vignette.intensity = (dict["vignetteIntensity"] as? NSNumber)?.floatValue ?? 0.5
    effects.grain.isEnabled = dict["grainEnabled"] as? Bool ?? false
    effects.grain.amount = (dict["grainAmount"] as? NSNumber)?.floatValue ?? 0.2
    effects.scanlines.isEnabled = dict["scanlinesEnabled"] as? Bool ?? false
    effects.scanlines.lineSize = (dict["scanlinesLineSize"] as? NSNumber)?.floatValue ?? 1.0
    let legacyScanlineIntensity = (dict["scanlinesIntensity"] as? NSNumber)?.floatValue
    effects.scanlines.darkness = (dict["scanlinesDarkness"] as? NSNumber)?.floatValue ?? legacyScanlineIntensity ?? 0.3
    effects.textOverlayEnabled = dict["textOverlayEnabled"] as? Bool ?? false
    // PHASE 2: Abyss effect (backward compatible - defaults if missing)
    effects.abyssEnabled = dict["abyssEnabled"] as? Bool ?? false
    effects.abyssStrength = (dict["abyssStrength"] as? NSNumber)?.floatValue ?? 0.5
    effects.abyssRadius = (dict["abyssRadius"] as? NSNumber)?.floatValue ?? 0.4
    return effects
  }

  private static func encodeShaderEffects(_ effects: ShaderEffectsSettings) -> Data {
    let dict: [String: Any] = [
      "chromaticEnabled": effects.chromatic.isEnabled,
      "chromaticOffset": effects.chromatic.offset,
      "curvatureEnabled": effects.curvature.isEnabled,
      "curvatureWarp": effects.curvature.warp,
      "jitterEnabled": effects.jitter.isEnabled,
      "jitterIntensity": effects.jitter.intensity,
      "warpEnabled": effects.warp.isEnabled,
      "warpAmount": effects.warp.amount,
      "scanlineGlitchEnabled": effects.scanlineGlitch.isEnabled,
      "scanlineGlitchIntensity": effects.scanlineGlitch.intensity,
      "scanlineGlitchFrequency": effects.scanlineGlitch.frequency,
      "noiseEnabled": effects.noise.isEnabled,
      "noiseIntensity": effects.noise.intensity,
      "waveEnabled": effects.wave.isEnabled,
      "waveAmplitude": effects.wave.amplitude,
      "waveFrequency": effects.wave.frequency,
      "beamsEnabled": effects.beams.isEnabled,
      "beamsIntensity": effects.beams.intensity,
      "gridEnabled": effects.grid.isEnabled,
      "gridSize": effects.grid.size,
      "gridOpacity": effects.grid.opacity,
      "dotEnabled": effects.dot.isEnabled,
      "dotScale": effects.dot.scale,
      "sepiaEnabled": effects.sepia.isEnabled,
      "sepiaIntensity": effects.sepia.intensity,
      "tintEnabled": effects.tint.isEnabled,
      "tintR": effects.tint.r,
      "tintG": effects.tint.g,
      "tintB": effects.tint.b,
      "ritualEnabled": effects.ritual.isEnabled,
      "ritualThreshold": effects.ritual.threshold,
      "ritualDitherScale": effects.ritual.ditherScale,
      "blurEnabled": effects.blur.isEnabled,
      "blurStrength": effects.blur.strength,
      "toneNegativeEnabled": effects.tone.negativeEnabled,
      "toneSolarize": effects.tone.solarizeAmount,
      "ditherType": effects.ditherType.rawValue,
      "vignetteRoundness": effects.vignetteRoundness,
      "showProfiler": effects.showProfiler
    ]
    return (try? JSONSerialization.data(withJSONObject: dict)) ?? Data()
  }

  private static func decodeShaderEffects(_ data: Data) -> ShaderEffectsSettings {
    guard let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
      return ShaderEffectsSettings()
    }

    var effects = ShaderEffectsSettings()
    effects.chromatic.isEnabled = dict["chromaticEnabled"] as? Bool ?? effects.chromatic.isEnabled
    effects.chromatic.offset = (dict["chromaticOffset"] as? NSNumber)?.floatValue ?? effects.chromatic.offset
    effects.curvature.isEnabled = dict["curvatureEnabled"] as? Bool ?? effects.curvature.isEnabled
    effects.curvature.warp = (dict["curvatureWarp"] as? NSNumber)?.floatValue ?? effects.curvature.warp
    effects.jitter.isEnabled = dict["jitterEnabled"] as? Bool ?? effects.jitter.isEnabled
    effects.jitter.intensity = (dict["jitterIntensity"] as? NSNumber)?.floatValue ?? effects.jitter.intensity
    effects.warp.isEnabled = dict["warpEnabled"] as? Bool ?? effects.warp.isEnabled
    effects.warp.amount = (dict["warpAmount"] as? NSNumber)?.floatValue ?? effects.warp.amount
    effects.scanlineGlitch.isEnabled = dict["scanlineGlitchEnabled"] as? Bool ?? effects.scanlineGlitch.isEnabled
    effects.scanlineGlitch.intensity = (dict["scanlineGlitchIntensity"] as? NSNumber)?.floatValue ?? effects.scanlineGlitch.intensity
    effects.scanlineGlitch.frequency = (dict["scanlineGlitchFrequency"] as? NSNumber)?.floatValue ?? effects.scanlineGlitch.frequency
    effects.noise.isEnabled = dict["noiseEnabled"] as? Bool ?? effects.noise.isEnabled
    effects.noise.intensity = (dict["noiseIntensity"] as? NSNumber)?.floatValue ?? effects.noise.intensity
    effects.wave.isEnabled = dict["waveEnabled"] as? Bool ?? effects.wave.isEnabled
    effects.wave.amplitude = (dict["waveAmplitude"] as? NSNumber)?.floatValue ?? effects.wave.amplitude
    effects.wave.frequency = (dict["waveFrequency"] as? NSNumber)?.floatValue ?? effects.wave.frequency
    effects.beams.isEnabled = dict["beamsEnabled"] as? Bool ?? effects.beams.isEnabled
    effects.beams.intensity = (dict["beamsIntensity"] as? NSNumber)?.floatValue ?? effects.beams.intensity
    effects.grid.isEnabled = dict["gridEnabled"] as? Bool ?? effects.grid.isEnabled
    effects.grid.size = (dict["gridSize"] as? NSNumber)?.floatValue ?? effects.grid.size
    effects.grid.opacity = (dict["gridOpacity"] as? NSNumber)?.floatValue ?? effects.grid.opacity
    effects.dot.isEnabled = dict["dotEnabled"] as? Bool ?? effects.dot.isEnabled
    effects.dot.scale = (dict["dotScale"] as? NSNumber)?.floatValue ?? effects.dot.scale
    effects.sepia.isEnabled = dict["sepiaEnabled"] as? Bool ?? effects.sepia.isEnabled
    effects.sepia.intensity = (dict["sepiaIntensity"] as? NSNumber)?.floatValue ?? effects.sepia.intensity
    effects.tint.isEnabled = dict["tintEnabled"] as? Bool ?? effects.tint.isEnabled
    effects.tint.r = (dict["tintR"] as? NSNumber)?.floatValue ?? effects.tint.r
    effects.tint.g = (dict["tintG"] as? NSNumber)?.floatValue ?? effects.tint.g
    effects.tint.b = (dict["tintB"] as? NSNumber)?.floatValue ?? effects.tint.b
    effects.ritual.isEnabled = dict["ritualEnabled"] as? Bool ?? effects.ritual.isEnabled
    effects.ritual.threshold = (dict["ritualThreshold"] as? NSNumber)?.floatValue ?? effects.ritual.threshold
    effects.ritual.ditherScale = (dict["ritualDitherScale"] as? NSNumber)?.floatValue ?? effects.ritual.ditherScale
    effects.blur.isEnabled = dict["blurEnabled"] as? Bool ?? effects.blur.isEnabled
    effects.blur.strength = (dict["blurStrength"] as? NSNumber)?.floatValue ?? effects.blur.strength
    effects.tone.negativeEnabled = dict["toneNegativeEnabled"] as? Bool ?? effects.tone.negativeEnabled
    effects.tone.solarizeAmount = (dict["toneSolarize"] as? NSNumber)?.floatValue ?? effects.tone.solarizeAmount
    if let raw = dict["ditherType"] as? String, let type = ShaderDitherType(rawValue: raw) {
      effects.ditherType = type
    }
    effects.vignetteRoundness = (dict["vignetteRoundness"] as? NSNumber)?.floatValue ?? effects.vignetteRoundness
    effects.showProfiler = dict["showProfiler"] as? Bool ?? effects.showProfiler
    return effects
  }
  
  // MARK: - PHASE 3: MotionOffset Serialization
  
  private static func encodeMotionOffset(_ offset: MotionOffset) -> Data {
    let dict: [String: Float] = [
      "x": offset.x,
      "y": offset.y
    ]
    return (try? JSONSerialization.data(withJSONObject: dict)) ?? Data()
  }
  
  private static func decodeMotionOffset(_ data: Data) -> MotionOffset {
    guard let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Float] else {
      return .zero
    }
    return MotionOffset(
      x: dict["x"] ?? 0,
      y: dict["y"] ?? 0
    )
  }
}
