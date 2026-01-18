import SwiftUI
import ImageProcessing

// MARK: - Enums UI

public enum EditorTab: String, CaseIterable, Identifiable, Equatable {
    case effects = "Effects"
    case palette = "Palette"
    case adjustments = "Adjustments"
    case crt = "CRT"
    case luma = "Luma"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .effects: return "Effects"
        case .palette: return "Palette"
        case .adjustments: return "Adjust"
        case .crt: return "CRT"
        case .luma: return "Luma"
        }
    }

    public var icon: String {
        switch self {
        case .effects: return "wand.and.stars"
        case .palette: return "paintpalette"
        case .adjustments: return "slider.horizontal.3"
        case .crt: return "tv"
        case .luma: return "lightbulb"
        }
    }
}

public enum EffectMode: String, CaseIterable, Identifiable, Sendable, Equatable, CustomStringConvertible {
    case none
    case dither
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

// MARK: - Feature Enums

public enum DitherStyle: String, CaseIterable, Identifiable, Equatable, CustomStringConvertible {
    // 06=>: rawValue 4>;6=K A>2?040BL A B5<, GB> 2K E>B8B5 2845BL 2 UI,
    // => <0??8=3 2 EditorStore 4>;65= 1KBL :>@@5:B=K<.
    case floydSteinberg = "Floyd-Steinberg"
    case atkinson = "Atkinson"
    case bayer = "Bayer 4x4"
    case ordered = "Ordered"
    case sierra = "Sierra"
    case twoRowSierra = "Two-Row Sierra"
    case sierraLite = "Sierra Lite"
    case jarvis = "Jarvis"
    case stucki = "Stucki"
    case burkes = "Burkes"

    public var id: String { rawValue }
    public var description: String { rawValue }

    public var label: String { rawValue }
}

public enum ASCIIStyle: String, CaseIterable, Identifiable, Equatable, CustomStringConvertible {
    case standard = "Standard"
    case dense = "Dense"
    case minimal = "Minimal"
    case blocks = "Blocks"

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

    public var id: String { rawValue }
    public var description: String { rawValue }

    public var palette: Palette {
        // I5< @50;L=CN ?0;8B@C ?> 8<5=8
        if let found = defaultPalettes.first(where: { $0.name == self.rawValue }) {
            return found
        }
        // Fallback, 5A;8 >?5G0B:0
        return Palette(name: "Noir", hexColors: ["#000000", "#FFFFFF"])
    }
}

public enum CRTShaderType: String, CaseIterable, Identifiable, Equatable, CustomStringConvertible {
    case royale = "CRT Royale"
    case megaBezel = "Mega Bezel"

    public var id: String { rawValue }
    public var description: String { rawValue }

    public var label: String { rawValue }
}

// MARK: - Sub-Settings

public struct AdjustmentSettings: Equatable {
    public var brightness: Float = 1.0 // 1.0 = Neutral
    public var contrast: Float = 1.0   // 1.0 = Neutral
    public var saturation: Float = 1.0 // 1.0 = Neutral
    public var detail: Float = 0.0

    public struct BloomSettings: Equatable {
        public var isEnabled: Bool = false
        public var intensity: Float = 0.0
        public var radius: Float = 0.0

        public init(isEnabled: Bool = false, intensity: Float = 0.0, radius: Float = 0.0) {
            self.isEnabled = isEnabled
            self.intensity = intensity
            self.radius = radius
        }
    }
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
    public var threshold: Float = 0.7

    public init() {}

    public init(isEnabled: Bool = false, intensity: Float = 0.5, speed: Float = 1.0, threshold: Float = 0.7) {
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
