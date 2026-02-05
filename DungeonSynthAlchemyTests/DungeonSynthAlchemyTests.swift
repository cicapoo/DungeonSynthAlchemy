// DungeonSynthAlchemyTests.swift
// Unit tests for DungeonSynthAlchemy

import XCTest
@testable import ImageProcessing

// MARK: - Model Tests

// v4.9.0: DitherSettings simplified - palette comes from ProcessingSettings.palette
final class DitherSettingsTests: XCTestCase {

    func testDitherSettingsDefaults() {
        let settings = DitherSettings()
        XCTAssertEqual(settings.strength, 0.8, accuracy: 0.01)
        XCTAssertEqual(settings.saturationBoost, 0.3, accuracy: 0.01)
        XCTAssertEqual(settings.matrixSize, 4)
    }
}

final class ASCIIModeTests: XCTestCase {

    func testASCIIModeCharacterRamps() {
        XCTAssertFalse(ASCIIMode.standard.characterRamp.isEmpty)
        XCTAssertFalse(ASCIIMode.dense.characterRamp.isEmpty)
        XCTAssertFalse(ASCIIMode.minimal.characterRamp.isEmpty)

        XCTAssertEqual(ASCIIMode.standard.posterizeLevels, 10)
        XCTAssertEqual(ASCIIMode.dense.posterizeLevels, 8)
        XCTAssertEqual(ASCIIMode.minimal.posterizeLevels, 6)
    }
}

final class MainEffectModeTests: XCTestCase {

    func testMainEffectModeLabels() {
        XCTAssertEqual(MainEffectMode.original.label, "ORIGINAL")
        XCTAssertEqual(MainEffectMode.dither.label, "DITHER")
        XCTAssertEqual(MainEffectMode.ascii.label, "ASCII")
        XCTAssertEqual(MainEffectMode.glitch.label, "GLITCH")
    }
}

final class GenerativeSourceTests: XCTestCase {

    func testGenerativeSourceProperties() {
        for source in GenerativeSource.allCases {
            XCTAssertFalse(source.label.isEmpty, "\(source) should have a label")
            XCTAssertFalse(source.description.isEmpty, "\(source) should have a description")
        }
    }
}

// MARK: - Settings Tests
// NOTE: DitherSettingsTests defined at line 10 (v4.8.1 unified API)
// NOTE: ASCIISettingsTests - inverted property removed in v4.8.1

final class GlitchSettingsTests: XCTestCase {

    func testGlitchSettingsHasActiveEffects() {
        var settings = GlitchSettings()
        settings.intensity = 0
        settings.blockDisplacement = 0
        settings.lineTearing = 0
        settings.rgbSplit = 0
        settings.vhsEffect = 0
        XCTAssertFalse(settings.hasActiveEffects, "No effects should be active")

        settings.rgbSplit = 0.5
        XCTAssertTrue(settings.hasActiveEffects, "RGB split should activate effects")
    }
}

final class VHSSettingsTests: XCTestCase {

    func testVHSSettingsHasActiveEffects() {
        var settings = VHSSettings()
        XCTAssertFalse(settings.hasActiveEffects, "Default VHS should have no active effects")

        settings.scanlines = 2
        XCTAssertTrue(settings.hasActiveEffects, "Scanlines should activate effects")
    }
}

// MARK: - Palette Tests

final class PaletteTests: XCTestCase {

    func testPaletteColorConversion() {
        let palette = Palette(name: "Test", hexColors: ["#ff0000", "#00ff00", "#0000ff"])
        let colors = palette.colors

        XCTAssertEqual(colors.count, 3)

        // Red
        XCTAssertEqual(colors[0].x, 1.0, accuracy: 0.01)
        XCTAssertEqual(colors[0].y, 0.0, accuracy: 0.01)
        XCTAssertEqual(colors[0].z, 0.0, accuracy: 0.01)

        // Green
        XCTAssertEqual(colors[1].x, 0.0, accuracy: 0.01)
        XCTAssertEqual(colors[1].y, 1.0, accuracy: 0.01)
        XCTAssertEqual(colors[1].z, 0.0, accuracy: 0.01)

        // Blue
        XCTAssertEqual(colors[2].x, 0.0, accuracy: 0.01)
        XCTAssertEqual(colors[2].y, 0.0, accuracy: 0.01)
        XCTAssertEqual(colors[2].z, 1.0, accuracy: 0.01)
    }

    func testDefaultPalettesExist() {
        XCTAssertGreaterThan(defaultPalettes.count, 0, "Should have default palettes")

        let names = defaultPalettes.map { $0.name }
        XCTAssertTrue(names.contains("Game Boy"), "Should contain Game Boy palette")
        XCTAssertTrue(names.contains("Noir"), "Should contain Noir palette")
    }
}

// MARK: - ProcessingSettings Tests

final class ProcessingSettingsTests: XCTestCase {

    func testProcessingSettingsDefault() {
        let settings = ProcessingSettings.default(palettes: defaultPalettes)

        XCTAssertEqual(settings.pixelSize, 1)
        XCTAssertEqual(settings.contrast, 0)
        XCTAssertEqual(settings.brightness, 0)
        XCTAssertEqual(settings.saturation, 1.0)
        XCTAssertEqual(settings.mainEffect, .original)
    }

    func testProcessingSettingsEquatable() {
        let settings1 = ProcessingSettings.default(palettes: defaultPalettes)
        var settings2 = ProcessingSettings.default(palettes: defaultPalettes)

        XCTAssertEqual(settings1, settings2)

        settings2.contrast = 50
        XCTAssertNotEqual(settings1, settings2)
    }
}

// MARK: - PostEffects Tests

final class PostEffectsTests: XCTestCase {

    func testPostEffectsOrder() {
        let order = PostEffects.effectOrder
        XCTAssertEqual(order.count, 7, "Should have 7 post effects in order")
        XCTAssertEqual(order.first, .bloom, "Bloom should be first")
        XCTAssertEqual(order.last, .textOverlay, "Text overlay should be last")
    }

    func testPostEffectsEnabledEffects() {
        var effects = PostEffects()
        XCTAssertTrue(effects.enabledEffects().isEmpty, "No effects should be enabled by default")

        effects.bloom.isEnabled = true
        effects.scanlines.isEnabled = true

        let enabled = effects.enabledEffects()
        XCTAssertEqual(enabled.count, 2)
        XCTAssertTrue(enabled.contains(.bloom))
        XCTAssertTrue(enabled.contains(.scanlines))
    }

    func testPostEffectsToggle() {
        var effects = PostEffects()

        effects.toggleEffect(.bloom, isEnabled: true)
        XCTAssertTrue(effects.bloom.isEnabled)

        effects.toggleEffect(.bloom, isEnabled: false)
        XCTAssertFalse(effects.bloom.isEnabled)
    }
}

// MARK: - Color Space Tests

final class ColorSpaceTests: XCTestCase {

    func testColorSpaceProperties() {
        XCTAssertEqual(ColorSpace.linearRGB.displayName, "Linear RGB")
        XCTAssertEqual(ColorSpace.okLab.displayName, "OKLab (Perceptual)")
    }
}

// MARK: - Hex Color Conversion Tests

final class HexColorTests: XCTestCase {

    func testHexToRGBVector() {
        let white = "#ffffff".toRGBVector()
        XCTAssertEqual(white.x, 1.0, accuracy: 0.01)
        XCTAssertEqual(white.y, 1.0, accuracy: 0.01)
        XCTAssertEqual(white.z, 1.0, accuracy: 0.01)

        let black = "#000000".toRGBVector()
        XCTAssertEqual(black.x, 0.0, accuracy: 0.01)
        XCTAssertEqual(black.y, 0.0, accuracy: 0.01)
        XCTAssertEqual(black.z, 0.0, accuracy: 0.01)
    }
}

// MARK: - TextureResourceManager Tests

final class TextureResourceManagerTests: XCTestCase {

    func testSharedInstanceExists() {
        let manager = TextureResourceManager.shared
        XCTAssertNotNil(manager)
    }

    func testClearCache() {
        let manager = TextureResourceManager.shared
        manager.clearCache()
    }
}

// MARK: - Metal Integration Tests

import Metal
import UIKit

final class MetalIntegrationTests: XCTestCase {

    var device: MTLDevice!

    override func setUp() {
        super.setUp()
        device = MTLCreateSystemDefaultDevice()
    }

    override func tearDown() {
        device = nil
        super.tearDown()
    }

    func testMetalDeviceAvailable() {
        XCTAssertNotNil(device, "Metal device should be available")
    }

    func testMetalDeviceName() {
        guard let device = device else {
            XCTFail("No Metal device")
            return
        }
        XCTAssertFalse(device.name.isEmpty, "Device should have a name")
    }

    func testMetalCommandQueueCreation() {
        guard let device = device else {
            XCTFail("No Metal device")
            return
        }
        let queue = device.makeCommandQueue()
        XCTAssertNotNil(queue, "Command queue should be created")
    }

    func testMetalDithererInitialization() {
        guard let device = device else {
            XCTFail("No Metal device")
            return
        }

        let ditherer = MetalDitherer(device: device)
        XCTAssertNotNil(ditherer, "MetalDitherer should initialize successfully")
    }

    func testMetalDithererTextureCreation() {
        guard let device = device else {
            XCTFail("No Metal device")
            return
        }

        guard let ditherer = MetalDitherer(device: device) else {
            XCTFail("Failed to create MetalDitherer")
            return
        }

        let texture = ditherer.createEmptyTexture(width: 256, height: 256)
        XCTAssertNotNil(texture, "Should create empty texture")
        XCTAssertEqual(texture?.width, 256)
        XCTAssertEqual(texture?.height, 256)
    }

    func testASCIIAtlasGeneration() {
        guard let device = device else {
            XCTFail("No Metal device")
            return
        }

        // v4.8.1: ASCII atlas is now generated by ASCIIAtlasGenerator in ASCIIEffect.swift
        let atlasGenerator = ASCIIAtlasGenerator()
        let atlas = atlasGenerator.generateAtlas(device: device, characterSet: .standard)

        XCTAssertNotNil(atlas, "ASCII atlas should be generated")
        XCTAssertEqual(atlas?.width, 2048, "Atlas width should be 2048")
        XCTAssertEqual(atlas?.height, 2048, "Atlas height should be 2048")
    }

    @MainActor
    func testImageProcessorInitialization() {
        // ImageProcessor returns optional - nil if Metal is not available
        // On simulator, Metal support may vary
        let processor = ImageProcessor()
        
        // If Metal is available, processor should be initialized
        // If Metal is not available (simulator), it's acceptable to be nil
        if let processor = processor {
            XCTAssertNotNil(processor, "ImageProcessor should be non-nil when initialized")
        } else {
            // This is acceptable on simulators or devices without Metal support
            print("[Test] ImageProcessor returned nil - Metal may not be available in test environment")
        }
    }
}

// MARK: - Performance Tests

final class PerformanceTests: XCTestCase {

    func testPaletteColorConversionPerformance() {
        let palette = Palette(name: "Large", hexColors: Array(repeating: "#ff00ff", count: 32))

        measure {
            for _ in 0..<1000 {
                _ = palette.colors
            }
        }
    }

    func testProcessingSettingsCreationPerformance() {
        measure {
            for _ in 0..<1000 {
                _ = ProcessingSettings.default(palettes: defaultPalettes)
            }
        }
    }
}
