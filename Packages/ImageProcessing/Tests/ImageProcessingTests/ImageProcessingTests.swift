// ImageProcessingTests.swift
// Unit tests for ImageProcessing package

import XCTest
@testable import ImageProcessing

final class ImageProcessingTests: XCTestCase {

    // MARK: - Model Tests

    func testDitherMethodAllCases() {
        // Verify all dither methods are accessible
        let methods = DitherMethod.allCases
        XCTAssertGreaterThan(methods.count, 0, "DitherMethod should have cases")
        XCTAssertTrue(methods.contains(.floydSteinberg), "Should contain Floyd-Steinberg")
        XCTAssertTrue(methods.contains(.bayer), "Should contain Bayer")
        XCTAssertTrue(methods.contains(.atkinson), "Should contain Atkinson")
    }

    func testASCIIModeCharacterRamps() {
        // Test character ramp generation
        XCTAssertFalse(ASCIIMode.standard.characterRamp.isEmpty)
        XCTAssertFalse(ASCIIMode.dense.characterRamp.isEmpty)
        XCTAssertFalse(ASCIIMode.minimal.characterRamp.isEmpty)

        // Test posterize levels
        XCTAssertEqual(ASCIIMode.standard.posterizeLevels, 10)
        XCTAssertEqual(ASCIIMode.dense.posterizeLevels, 8)
        XCTAssertEqual(ASCIIMode.minimal.posterizeLevels, 6)
    }

    func testMainEffectModeLabels() {
        XCTAssertEqual(MainEffectMode.original.label, "ORIGINAL")
        XCTAssertEqual(MainEffectMode.dither.label, "DITHER")
        XCTAssertEqual(MainEffectMode.ascii.label, "ASCII")
        XCTAssertEqual(MainEffectMode.glitch.label, "GLITCH")
    }

    func testGenerativeSourceProperties() {
        for source in GenerativeSource.allCases {
            XCTAssertFalse(source.label.isEmpty, "\(source) should have a label")
            XCTAssertFalse(source.description.isEmpty, "\(source) should have a description")
        }
    }

    // MARK: - Settings Tests

    func testDitherSettingsDefaults() {
        let settings = DitherSettings()
        XCTAssertEqual(settings.method, .twoRowSierra)
        XCTAssertEqual(settings.threshold, 0.5)
        XCTAssertEqual(settings.intensity, 1.0)
        XCTAssertEqual(settings.colorSpace, .linearRGB)
        XCTAssertEqual(settings.paletteMode, .nearestColor)
        XCTAssertFalse(settings.voidInversion)
    }

    func testASCIISettingsDefaults() {
        let settings = ASCIISettings()
        XCTAssertEqual(settings.style, .minimal)
        XCTAssertEqual(settings.cellSize, 8)
        XCTAssertFalse(settings.inverted)
        XCTAssertTrue(settings.colorMode)
    }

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

    func testVHSSettingsHasActiveEffects() {
        var settings = VHSSettings()
        XCTAssertFalse(settings.hasActiveEffects, "Default VHS should have no active effects")

        settings.scanlines = 2
        XCTAssertTrue(settings.hasActiveEffects, "Scanlines should activate effects")
    }

    // MARK: - Palette Tests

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

        // Check for specific palettes
        let names = defaultPalettes.map { $0.name }
        XCTAssertTrue(names.contains("Game Boy"), "Should contain Game Boy palette")
        XCTAssertTrue(names.contains("Noir"), "Should contain Noir palette")
    }

    // MARK: - ProcessingSettings Tests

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

    // MARK: - PostEffects Tests

    func testPostEffectsOrder() {
        let order = PostEffects.effectOrder
        XCTAssertEqual(order.count, 8, "Should have 8 post effects in order")
        XCTAssertEqual(order.first, .bloom, "Bloom should be first")
        XCTAssertEqual(order.last, .textOverlay, "Text overlay should be last")
    }

    func testPostEffectsEnabledEffects() {
        var effects = PostEffects()
        XCTAssertTrue(effects.enabledEffects().isEmpty, "No effects should be enabled by default")

        effects.bloom.isEnabled = true
        effects.crt.isEnabled = true

        let enabled = effects.enabledEffects()
        XCTAssertEqual(enabled.count, 2)
        XCTAssertTrue(enabled.contains(.bloom))
        XCTAssertTrue(enabled.contains(.crt))
    }

    func testPostEffectsToggle() {
        var effects = PostEffects()

        effects.toggleEffect(.bloom, isEnabled: true)
        XCTAssertTrue(effects.bloom.isEnabled)

        effects.toggleEffect(.bloom, isEnabled: false)
        XCTAssertFalse(effects.bloom.isEnabled)
    }

    // MARK: - Color Space Tests

    func testColorSpaceProperties() {
        XCTAssertEqual(ColorSpace.linearRGB.displayName, "Linear RGB")
        XCTAssertEqual(ColorSpace.okLab.displayName, "OKLab (Perceptual)")
    }

    // MARK: - Hex Color Conversion Tests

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

    // MARK: - Performance Tests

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

// MARK: - TextureResourceManager Tests

final class TextureResourceManagerTests: XCTestCase {

    func testSharedInstanceExists() {
        let manager = TextureResourceManager.shared
        XCTAssertNotNil(manager)
    }

    func testClearCache() {
        let manager = TextureResourceManager.shared
        // Should not crash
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

    // MARK: - Metal Device Tests

    func testMetalDeviceAvailable() {
        XCTAssertNotNil(device, "Metal device should be available")
    }

    func testMetalDeviceName() {
        guard let device = device else {
            XCTFail("No Metal device")
            return
        }
        XCTAssertFalse(device.name.isEmpty, "Device should have a name")
        print("[Metal] Device: \(device.name)")
    }

    func testMetalCommandQueueCreation() {
        guard let device = device else {
            XCTFail("No Metal device")
            return
        }
        let queue = device.makeCommandQueue()
        XCTAssertNotNil(queue, "Command queue should be created")
    }

    // MARK: - MetalDitherer Tests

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

        // Test empty texture creation
        let texture = ditherer.createEmptyTexture(width: 256, height: 256)
        XCTAssertNotNil(texture, "Should create empty texture")
        XCTAssertEqual(texture?.width, 256)
        XCTAssertEqual(texture?.height, 256)
    }

    func testMetalDithererTextureFromCGImage() {
        guard let device = device else {
            XCTFail("No Metal device")
            return
        }

        guard let ditherer = MetalDitherer(device: device) else {
            XCTFail("Failed to create MetalDitherer")
            return
        }

        // Create a simple test image
        let size = CGSize(width: 64, height: 64)
        UIGraphicsBeginImageContextWithOptions(size, true, 1.0)
        UIColor.red.setFill()
        UIRectFill(CGRect(origin: .zero, size: size))
        let image = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()

        guard let cgImage = image?.cgImage else {
            XCTFail("Failed to create test CGImage")
            return
        }

        do {
            let texture = try ditherer.texture(from: cgImage)
            XCTAssertEqual(texture.width, 64)
            XCTAssertEqual(texture.height, 64)
        } catch {
            XCTFail("Failed to create texture from CGImage: \(error)")
        }
    }

    // MARK: - ASCII Atlas Tests

    func testASCIIAtlasGeneration() {
        guard let device = device else {
            XCTFail("No Metal device")
            return
        }

        let manager = TextureResourceManager.shared
        let atlas = manager.getASCIIAtlas(device: device)

        XCTAssertNotNil(atlas, "ASCII atlas should be generated")
        XCTAssertEqual(atlas?.width, 2048, "Atlas width should be 2048")
        XCTAssertEqual(atlas?.height, 2048, "Atlas height should be 2048")
        XCTAssertEqual(atlas?.pixelFormat, .r8Unorm, "Atlas should be grayscale")
    }

    func testASCIIAtlasCaching() {
        guard let device = device else {
            XCTFail("No Metal device")
            return
        }

        let manager = TextureResourceManager.shared

        // First call generates
        let atlas1 = manager.getASCIIAtlas(device: device)

        // Second call should return cached
        let atlas2 = manager.getASCIIAtlas(device: device)

        XCTAssertNotNil(atlas1)
        XCTAssertNotNil(atlas2)

        // Same texture instance (caching works)
        XCTAssertTrue(atlas1 === atlas2, "Atlas should be cached")
    }

    // MARK: - ImageProcessor Tests

    @MainActor
    func testImageProcessorInitialization() {
        let processor = ImageProcessor()
        XCTAssertNotNil(processor, "ImageProcessor should initialize")
    }

    // MARK: - Processing Pipeline Tests

    func testBasicProcessingPipeline() {
        guard let device = device else {
            XCTFail("No Metal device")
            return
        }

        guard let ditherer = MetalDitherer(device: device) else {
            XCTFail("Failed to create MetalDitherer")
            return
        }

        // Create test image
        let size = CGSize(width: 128, height: 128)
        UIGraphicsBeginImageContextWithOptions(size, true, 1.0)

        // Draw gradient for more interesting test
        let context = UIGraphicsGetCurrentContext()!
        let colors = [UIColor.black.cgColor, UIColor.white.cgColor] as CFArray
        let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
        context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])

        let image = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()

        guard let cgImage = image?.cgImage else {
            XCTFail("Failed to create test image")
            return
        }

        do {
            let inputTexture = try ditherer.texture(from: cgImage)

            let settings = ProcessingSettings.default(palettes: defaultPalettes)

            let outputTexture = ditherer.process(
                inputTexture: inputTexture,
                depthTexture: nil,
                settings: settings,
                targetWidth: 128,
                targetHeight: 128,
                isGrim: false,
                isSlice: false
            )

            XCTAssertNotNil(outputTexture, "Processing should produce output texture")
            XCTAssertEqual(outputTexture?.width, 128)
            XCTAssertEqual(outputTexture?.height, 128)
        } catch {
            XCTFail("Processing failed: \(error)")
        }
    }

    // MARK: - Performance Tests

    func testMetalTextureCreationPerformance() {
        guard let device = device else {
            XCTFail("No Metal device")
            return
        }

        guard let ditherer = MetalDitherer(device: device) else {
            XCTFail("Failed to create MetalDitherer")
            return
        }

        measure {
            for _ in 0..<100 {
                let _ = ditherer.createEmptyTexture(width: 512, height: 512)
            }
        }
    }

    func testASCIIAtlasGenerationPerformance() {
        guard let device = device else {
            XCTFail("No Metal device")
            return
        }

        let manager = TextureResourceManager.shared

        measure {
            manager.clearCache()
            let _ = manager.getASCIIAtlas(device: device)
        }
    }
}
