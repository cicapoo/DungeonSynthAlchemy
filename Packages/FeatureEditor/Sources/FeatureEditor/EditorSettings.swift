import SwiftUI
import ImageProcessing

// MARK: - Enums UI

public enum EditorTab: String, CaseIterable, Identifiable, Equatable {
    case effects = "Effects"
    case shaders = "Shader"
    case palette = "Palette"
    case adjustments = "Adjustments"
    case scanlines = "Scanlines"
    case luma = "Luma"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .effects: return "Effects"
        case .shaders: return "Shader"
        case .palette: return "Palette"
        case .adjustments: return "Adjust"
        case .scanlines: return "Scanlines"
        case .luma: return "Luma"
        }
    }

    public var icon: String {
        switch self {
        case .effects: return "wand.and.stars"
        case .shaders: return "sparkles"
        case .palette: return "paintpalette"
        case .adjustments: return "slider.horizontal.3"
        case .scanlines: return "line.horizontal.3"
        case .luma: return "lightbulb"
        }
    }
}

// v4.8.0: Unified dithering - bayerDither merged into dither
// v5.0.0: Removed VHS mode - duplicated GLITCH functionality
public enum EffectMode: String, CaseIterable, Identifiable, Sendable, Equatable, CustomStringConvertible {
    case none
    case dither      // v4.8.0: Now uses unified Bayer ordered dithering
    case ascii
    case glitch

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .none: return "NONE"
        case .dither: return "DITHER"
        case .ascii: return "ASCII"
        case .glitch: return "GLITCH"
        }
    }

    public var description: String { label }
}

// v4.8.0: Backward compatibility
public extension EffectMode {
    @available(*, deprecated, renamed: "dither")
    static var bayerDither: EffectMode { .dither }
}

// MARK: - Feature Enums

public enum DitherStyle: String, CaseIterable, Identifiable, Equatable, CustomStringConvertible {
    case bayer = "Bayer 4x4"

    public var id: String { rawValue }
    public var description: String { rawValue }

    public var label: String { rawValue }
}

public enum ASCIIStyle: String, CaseIterable, Identifiable, Equatable, CustomStringConvertible {
    case standard = "Standard"

    public var id: String { rawValue }
    public var description: String { rawValue }

    public var label: String { rawValue }
}

public enum PalettePreset: String, CaseIterable, Identifiable, Equatable, CustomStringConvertible {
    // : -B8 AB@>:8 4>;6=K 1-2-1 A>2?040BL A names 2 Models.swift
    case acidPool = "Acid Fantasy"
    case grimdark = "Grimdark Phosphor"
    case gameBoy = "Game Boy"
    case c64 = "C64"
    case nes = "NES"
    case noir = "Noir"
    case terminalGreen = "Terminal"
    case amber = "Amber Glow"
    case cga = "CGA Magenta"
    case sunset = "Sunset Blvd"
    case dungeon = "Dungeon Synth"
    // v4.9.1: Red Terminal Style palettes
    case redTerminal = "Red Terminal"
    case crimsonDepth = "Crimson Depth"
    
    case matrixGreen = "Matrix"
    case amberPhosphor = "Amber"
    case cyanTerminal = "Cyan"
    case purpleHaze = "Purple Haze"
    case blackAndWhite = "B&W"

    public var id: String { rawValue }
    public var description: String { rawValue }

    public var palette: Palette {
        // v4.9.1: Handle new red palettes first
        switch self {
        case .redTerminal:
            return Palette(name: "Red Terminal", hexColors: ["#0d0000", "#cc000d", "#ffcccc"])
        case .crimsonDepth:
            return Palette(name: "Crimson Depth", hexColors: ["#1a0000", "#990000", "#ff0000"])
        case .matrixGreen:
            return Palette(name: "Matrix", hexColors: ["#000d00", "#00b200", "#ccffcc"])
        case .amberPhosphor:
            return Palette(name: "Amber", hexColors: ["#0d0500", "#cc8000", "#ffe5b3"])
        case .cyanTerminal:
            return Palette(name: "Cyan", hexColors: ["#00050d", "#0099cc", "#ccffff"])
        case .purpleHaze:
            return Palette(name: "Purple Haze", hexColors: ["#0d0014", "#8000b3", "#e5b3ff"])
        case .blackAndWhite:
            return Palette(name: "B&W", hexColors: ["#000000", "#808080", "#ffffff"])
        default:
            break
        }
        // I5< @50;L=CN ?0;8B@C ?> 8<5=8
        if let found = defaultPalettes.first(where: { $0.name == self.rawValue }) {
            return found
        }
        // Fallback, 5A;8 >?5G0B:0
        return Palette(name: "Noir", hexColors: ["#000000", "#FFFFFF"])
    }
}

 

// MARK: - Sub-Settings

public struct AdjustmentSettings: Equatable {
    public var brightness: Float = 1.0 // 1.0 = Neutral
    public var contrast: Float = 1.0   // 1.0 = Neutral
    public var saturation: Float = 1.0 // 1.0 = Neutral
    public var detail: Float = 0.0

    public var bloom = BloomSettings()

    public init() {}

    public init(
        contrast: Float = 1.0,
        brightness: Float = 1.0,
        saturation: Float = 1.0,
        detail: Float = 0.0,
        bloom: BloomSettings = BloomSettings()
    ) {
        self.contrast = contrast
        self.brightness = brightness
        self.saturation = saturation
        self.detail = detail
        self.bloom = bloom
    }
}

public struct LumaBreathingSettings: Equatable {
    public var isEnabled: Bool = false
    public var intensity: Float = 0.5
    public var speed: Float = 1.0
    // v5.0.2: Lower default threshold to catch near-white colors better
    public var threshold: Float = 0.5

    public init() {}

    public init(isEnabled: Bool = false, intensity: Float = 0.5, speed: Float = 1.0, threshold: Float = 0.5) {
        self.isEnabled = isEnabled
        self.intensity = intensity
        self.speed = speed
        self.threshold = threshold
    }
}

// MARK: - Main Settings

public struct EditorSettings: Equatable {
    public var activeTab: EditorTab = .effects
    public var mainEffect: EffectMode = .none

    public var adjustments: AdjustmentSettings = .init()
    public var luma: LumaBreathingSettings = .init()

    public var intensity: Double = 1.0

    public init() {}
}
