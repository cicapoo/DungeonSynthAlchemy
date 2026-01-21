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
  var shaderRaw: String
  var invert: Bool
  var saturation: Float
  var favoritesData: Data
  
  // MARK: - New Pipeline Architecture
  var mainEffectRaw: String
  var ditherSettingsData: Data
  var asciiSettingsData: Data
  var glitchSettingsData: Data
  var postEffectsData: Data
  
  // MARK: - PHASE 3: Parallax Persistence
  var parallaxEnabled: Bool
  var parallaxIntensity: Float
  var motionOffsetData: Data

  init(settings: ProcessingSettings, favorites: [String], now: Date = .now) {
    createdAt = now
    updatedAt = now
    pixelSize = settings.pixelSize
    contrast = settings.contrast
    brightness = settings.brightness
    ditherThreshold = settings.ditherThreshold
    ditherMethodRaw = settings.ditherMethod.rawValue
    erosion = settings.erosion
    paletteName = settings.palette.name
    shaderRaw = settings.shader.rawValue
    invert = settings.invert
    saturation = settings.saturation
    favoritesData = Self.encodeFavorites(favorites)

    // New pipeline
    mainEffectRaw = settings.mainEffect.rawValue
    ditherSettingsData = Self.encodeDitherSettings(settings.ditherSettings)
    asciiSettingsData = Self.encodeASCIISettings(settings.asciiSettings)
    glitchSettingsData = Self.encodeGlitchSettings(settings.glitchSettings)
    postEffectsData = Self.encodePostEffects(settings.postEffects)

    // PHASE 3: Parallax
    parallaxEnabled = settings.parallaxEnabled
    parallaxIntensity = settings.parallaxIntensity
    motionOffsetData = Self.encodeMotionOffset(settings.motionOffset)
  }

  func update(from settings: ProcessingSettings, favorites: [String]) {
    updatedAt = .now
    pixelSize = settings.pixelSize
    contrast = settings.contrast
    brightness = settings.brightness
    ditherThreshold = settings.ditherThreshold
    ditherMethodRaw = settings.ditherMethod.rawValue
    erosion = settings.erosion
    paletteName = settings.palette.name
    shaderRaw = settings.shader.rawValue
    invert = settings.invert
    saturation = settings.saturation
    favoritesData = Self.encodeFavorites(favorites)

    // New pipeline
    mainEffectRaw = settings.mainEffect.rawValue
    ditherSettingsData = Self.encodeDitherSettings(settings.ditherSettings)
    asciiSettingsData = Self.encodeASCIISettings(settings.asciiSettings)
    glitchSettingsData = Self.encodeGlitchSettings(settings.glitchSettings)
    postEffectsData = Self.encodePostEffects(settings.postEffects)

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

    // PHASE 3: Parallax
    let motionOffset = Self.decodeMotionOffset(motionOffsetData)

    return ProcessingSettings(
      pixelSize: pixelSize,
      contrast: contrast,
      brightness: brightness,
      saturation: saturation,
      erosion: erosion,
      invert: invert,
      ditherThreshold: ditherThreshold,
      ditherMethod: DitherMethod(rawValue: ditherMethodRaw) ?? fallback.ditherMethod,
      palette: palette,
      shader: ShaderType(rawValue: shaderRaw) ?? fallback.shader,
      scanIntensity: 0.0,
      maskIntensity: 0.0,
      bloomIntensity: 0.0,
      bloomRadius: 0.0,
      mainEffect: mainEffect,
      ditherSettings: ditherSettings,
      asciiSettings: asciiSettings,
      glitchSettings: glitchSettings,
      postEffects: postEffects,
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

  private static func encodeDitherSettings(_ settings: DitherSettings) -> Data {
    let dict: [String: Any] = [
      "method": settings.method.rawValue,
      "threshold": settings.threshold
    ]
    return (try? JSONSerialization.data(withJSONObject: dict)) ?? Data()
  }

  private static func decodeDitherSettings(_ data: Data) -> DitherSettings {
    guard let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let methodStr = dict["method"] as? String,
          let method = DitherMethod(rawValue: methodStr),
          let threshold = dict["threshold"] as? Int else {
      return DitherSettings()
    }
    return DitherSettings(method: method, threshold: Double(threshold))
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
      "scanlinesIntensity": effects.scanlines.intensity,
      "crtEnabled": effects.crt.isEnabled,
      "crtIntensity": effects.crt.intensity,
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
    effects.scanlines.intensity = (dict["scanlinesIntensity"] as? NSNumber)?.floatValue ?? 0.3
    effects.crt.isEnabled = dict["crtEnabled"] as? Bool ?? false
    effects.crt.intensity = (dict["crtIntensity"] as? NSNumber)?.floatValue ?? 0.5
    effects.textOverlayEnabled = dict["textOverlayEnabled"] as? Bool ?? false
    // PHASE 2: Abyss effect (backward compatible - defaults if missing)
    effects.abyssEnabled = dict["abyssEnabled"] as? Bool ?? false
    effects.abyssStrength = (dict["abyssStrength"] as? NSNumber)?.floatValue ?? 0.5
    effects.abyssRadius = (dict["abyssRadius"] as? NSNumber)?.floatValue ?? 0.4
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