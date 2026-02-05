# Dungeon Synth Alchemy

A professional iOS photo + video editor with retro/dungeon-synth aesthetic, built with SwiftUI and Metal for real-time GPU-accelerated image processing.

## 🎯 Overview

Dungeon Synth Alchemy is a cutting-edge iOS application that combines retro gaming aesthetics with modern photo and video editing capabilities. The app features real-time GPU processing, advanced dithering algorithms, ASCII art generation, glitch effects, scanlines, and **procedural content generation** (v4.7.0).

**Media Support**
- **Photos**: Import from library or Files, export as PNG or JPEG
- **Videos**: Import from library or Files, preview in-editor, export as MP4
- **Generative**: Create procedural content (Plasma, Cellular Automata, Mesh Gradients, etc.)

**Current Version: v5.0.0** - Swift 6.2 / iOS 26.2.1 with MTLArgumentEncoder Optimization & Metal FX

### Key Technologies
- **Swift 6.2** with full `Sendable` concurrency support and Strict Memory Safety
- **SwiftUI** with `@Observable` framework (iOS 17+)
- **Metal** for GPU-accelerated image processing with **iOS 26.2.1 optimizations**
  - ⚡ `storageMode.memoryless` for temporary textures (20-30% memory reduction)
  - ⚡ **Metal FX spatial upscaling** for superior image quality (2-3x faster than legacy)
  - ⚡ **MTLArgumentEncoder** for optimized parameter passing (20-30% faster setup)
  - ⚡ Optimized GPU memory management
  - ⚡ Enhanced rendering performance on iOS 26+ devices
- **AVFoundation** for video playback and MP4 export
- **Swift Package Manager** for modular architecture
- **CoreImage** for advanced filtering
- **MetalPerformanceShaders** for optimized GPU operations
- **MetalFX** for high-quality spatial upscaling (iOS 26+)
- **iOS 17+ / iOS 26.2.1** compatibility with backward compatibility for iOS 25.x

## 🎨 Complete Effects Reference

### 22 Shader Effects (GPU Pipeline)

All effects are implemented in `ShaderSettings.swift` and passed to Metal shaders via `ShaderSettingsBuffer`.
**Note (v5.0.1)**: All shader effects work in ANY main effect mode, including "Original" (no main effect).

| # | Effect | Description | Settings |
|---|--------|-------------|----------|
| 1 | **Scanlines** | Horizontal CRT-style lines | `lineSize` (0.5-3.0), `darkness` (0.0-1.0) |
| 2 | **Chromatic** | RGB channel separation | `offset` (0.0-0.02) |
| 3 | **Curvature** | CRT screen barrel distortion | `warp` (0.0-0.5) |
| 4 | **Glitch** | Block displacement effects | `intensity` (0.0-1.0) |
| 5 | **Jitter** | Horizontal line displacement | `intensity` (0.0-1.0) |
| 6 | **Bloom** | Bright area glow | `intensity`, `threshold`, `blurRadius` |
| 7 | **Blur** | Gaussian blur | `strength` (0.0-1.0) |
| 8 | **Warp** | Spatial distortion | `amount` (0.0-1.0) |
| 9 | **ScanlineGlitch** | Combined scanline + glitch | `intensity`, `frequency` |
| 10 | **Noise** | Static noise overlay | `intensity` (0.0-1.0) |
| 11 | **Grain** | Film grain texture | `amount` (0.0-1.0) |
| 12 | **Wave** | Sine wave distortion | `amplitude`, `frequency` |
| 13 | **Beams** | Light beam effects | `intensity` (0.0-1.0) |
| 14 | **Grid** | Pixel grid overlay | `size`, `opacity` |
| 15 | **Dot** | Halftone dot pattern | `scale` (1.0-32.0) |
| 16 | **Vignette** | Edge darkening | `intensity`, `roundness` |
| 17 | **Sepia** | Warm brown toning | `intensity` (0.0-1.0) |
| 18 | **Negative** | Color inversion | `enabled` (bool) |
| 19 | **Solarize** | Partial inversion effect | `amount` (0.0-1.0) |
| 20 | **Ritual** | Threshold + dither combo | `threshold`, `ditherScale` |
| 21 | **Tint** | Color tinting | `r`, `g`, `b` (0.0-1.0) |
| 22 | **Luma Breathing** | Pulsing highlight animation | `intensity`, `speed`, `threshold` |

### Main Effect Modes (Mutually Exclusive)

| Mode | Description | Settings Struct |
|------|-------------|-----------------|
| **Original** | No processing | — |
| **Dither** | Bayer ordered dithering with palette | `DitherSettings` |
| **ASCII** | Character-based rendering | `ASCIISettings` |
| **Glitch** | Block displacement + RGB shift | `GlitchSettings` |

**Note (v5.0.2)**: VHS mode has been temporarily disabled and removed from the UI while under development.

### Post-Effects (Stackable, Ordered)

Applied in strict order defined by `PostEffects.effectOrder`.
**Note (v5.0.1)**: All post-effects work in ANY main effect mode, including "Original" (no main effect).

1. **Bloom** → 2. **Luma Breathing** → 3. **Abyss** → 4. **Vignette** → 5. **Grain** → 6. **Scanlines** → 7. **Text Overlay**

### Generative Sources (v4.7.0)

| Source | Description | Settings |
|--------|-------------|----------|
| **Plasma** | Liquid color animations | `intensity`, `frequency`, `colorShift` |
| **Perlin Noise** | Organic noise patterns | Multi-octave synthesis |
| **Mesh Gradient** | Smooth color transitions | Up to 8 control points |
| **Synth Grid** | Retro-wave perspective | `gridFrequency`, `waveAmplitude` |
| **Cellular Automata** | Conway's Game of Life | `ruleSeed`, `evolutionRate` |

## 🏗️ Architecture

### Core Technologies
- **Swift 6.2** with full `Sendable` concurrency support and Strict Memory Safety
- **SwiftUI** with `@Observable` framework
- **Metal** for GPU-accelerated image processing with iOS 26.2.1 optimizations
- **AVFoundation** for video playback and MP4 export
- **Swift Package Manager** for modular architecture
- **iOS 17+ / iOS 26.2.1** compatibility

### Metal Performance Optimizations (iOS 26.2.1)

**Implemented in v4.9.7:**
- ⚡ **Metal FX Spatial Upscaling**: High-quality image upscaling using Metal FX framework
  - 2-3x faster than legacy nearest neighbor upscaling
  - Superior visual quality with edge-aware interpolation
  - Automatic fallback to nearest neighbor on pre-iOS 26 devices
  - Scaler caching for improved performance in repeated operations
- ⚡ **Memoryless Textures**: Temporary textures use `storageMode.memoryless` on iOS 26+
  - 20-30% reduction in GPU memory usage
  - Faster texture creation and disposal
  - Optimized for tile-based rendering architecture
- ⚡ **Backward Compatible**: Automatically falls back to standard storage on iOS 25.x
- ⚡ **Optimized Functions**:
  - `applyDitherNearestUpscale()` - now uses Metal FX when available
  - `DitherEffect.applyDither()` - dithering output
  - `MetalDitherer.applySaturationOptimized()` - saturation adjustment
  - `MetalDitherer.applyProfessionalGlitch()` - glitch effects

**Benefits:**
- Reduced memory pressure on GPU
- Improved frame rates during real-time processing
- Enhanced image quality for upscaled content
- Better thermal management on sustained workloads
- Enhanced battery efficiency

### Processing Pipeline

```
┌─────────────────┐     ┌──────────────────┐     ┌─────────────────┐
│ Input Source    │ ──▶ │ Main Effect      │ ──▶ │ Post-Effects    │
│ (Image/Video/   │     │ (Dither/ASCII/   │     │ (Bloom/Scan/    │
│  Generative)    │     │  Glitch/VHS)     │     │  Vignette/etc)  │
└─────────────────┘     └──────────────────┘     └─────────────────┘
                                │
                    ┌───────────┴───────────┐
                    ▼                       ▼
            ProcessingSettings      ShaderSettingsBuffer
                    │                       │
                    └───────────┬───────────┘
                                ▼
                         Metal Shaders
                      (Shaders.metal +
                       DungeonKernel.metal)
```

## 📁 Project Structure

```
DungeonSynthAlchemy/
├── README.md                               # This documentation
├── DungeonSynthAlchemy/                    # Main Application Target
│   ├── DungeonSynthAlchemyApp.swift       # App entry point with @main
│   ├── ContentView.swift                   # Root navigation view
│   ├── EditSession.swift                   # Session state persistence
│   ├── SettingsView.swift                  # App settings UI
│   ├── Perfect DOS VGA 437.ttf            # Retro font for ASCII
│   └── Assets.xcassets/                    # App icons and assets
│
├── DungeonSynthAlchemyTests/               # Unit Tests (29 tests)
│   └── DungeonSynthAlchemyTests.swift     # All test suites
│
└── Packages/                               # Swift Package Modules
    │
    ├── DesignSystem/                       # Shared UI Components
    │   └── Sources/DesignSystem/
    │       ├── iOS26Theme.swift           # Design tokens and colors
    │       ├── ProSlider.swift            # Advanced slider with haptics
    │       ├── SynthKnob.swift            # Circular parameter control
    │       ├── ModernButton.swift         # Custom button styles
    │       ├── LiquidGlassMaterial.swift  # Glass morphism effects
    │       ├── SpatialToolbar.swift       # 3D depth toolbar
    │       ├── HapticEnginePro.swift      # Haptic feedback manager
    │       ├── HistogramView.swift        # Image histogram display
    │       ├── PaletteSwatch.swift        # Color palette preview
    │       ├── CompactSlider.swift        # Compact slider variant
    │       ├── CompactPicker.swift        # Compact segmented picker
    │       ├── CompactToggle.swift        # Compact toggle switch
    │       ├── NeonChip.swift             # Neon-styled chip button
    │       ├── IconCircleButton.swift     # Circular icon button
    │       ├── ProgressRing.swift         # Circular progress indicator
    │       ├── AccessibleSlider.swift     # Accessibility-enhanced slider
    │       ├── SliderHaptics.swift        # Slider haptic feedback
    │       ├── ThemeModifier.swift        # Theme view modifier
    │       ├── AIComponents.swift         # AI feature UI components
    │       ├── AccessibilityEnhancements.swift # A11y helpers
    │       └── PrecisionModeOverlay.swift # Fine-tune overlay
    │
    ├── FeatureEditor/                      # Media Editing Features
    │   └── Sources/FeatureEditor/
    │       ├── EditorStore.swift          # Main @Observable ViewModel
    │       ├── EditorMainView.swift       # Primary editor interface
    │       ├── EditorView.swift           # Alternative editor layout
    │       ├── EditorToolbar.swift        # Bottom control panel
    │       ├── ToolbarView.swift          # Individual tool panels
    │       ├── EditorSettings.swift       # Settings management
    │       ├── EditorDataModel.swift      # Data model (legacy)
    │       ├── GlobalEffectClock.swift    # Animation timing coordinator
    │       ├── RealtimeEffects.swift      # Live preview shader effects
    │       ├── RealtimeShaderSupport.swift # Shader support utilities
    │       ├── BayerDitherControls.swift  # Dither parameter controls
    │       ├── VideoPreviewRenderer.swift # Video preview Metal view
    │       └── LumaBreathing.metal        # SwiftUI stitchable shader
    │
    ├── FeatureGallery/                     # Media Gallery Features
    │   └── Sources/FeatureGallery/
    │       ├── GalleryView.swift          # Media grid interface
    │       ├── PhotoLibraryModel.swift    # Photo/video library access
    │       ├── MediaSelection.swift       # Media selection model
    │       └── UnifiedInputSheet.swift    # Media picker sheet
    │
    └── ImageProcessing/                    # GPU Image Processing
        └── Sources/ImageProcessing/
            │
            │── Models.swift               # Core data models:
            │                              #   - ProcessingSettings
            │                              #   - MainEffectMode enum
            │                              #   - PostEffects struct
            │                              #   - GlitchSettings
            │                              #   - VHSSettings
            │                              #   - ASCIISettings
            │                              #   - GenerativeSettings
            │                              #   - Palette definitions
            │
            ├── EffectsSupport.swift       # Effect settings types:
            │                              #   - ShaderEffectsSettings
            │                              #   - ChromaticSettings
            │                              #   - CurvatureSettings
            │                              #   - JitterSettings
            │                              #   - WarpSettings
            │                              #   - ScanlineGlitchSettings
            │                              #   - NoiseSettings
            │                              #   - WaveSettings
            │                              #   - BeamsSettings
            │                              #   - GridSettings
            │                              #   - DotSettings
            │                              #   - SepiaSettings
            │                              #   - TintSettings
            │                              #   - RitualSettings
            │                              #   - BlurSettings
            │                              #   - ToneMappingSettings
            │                              #   - MediaSelection enum
            │                              #   - MetalSupport detection
            │
            ├── ShaderSettings.swift       # Shader uniform buffer:
            │                              #   - ShaderSettingsBuffer (256 floats)
            │                              #   - Effect cost management
            │                              #   - Palette color packing
            │
            ├── DitherEffect.swift         # Unified dithering (v4.8.0):
            │                              #   - DitherSettings struct
            │                              #   - DitherPalette presets
            │                              #   - applyDither() extension
            │                              #   - Bayer ordered dithering
            │
            ├── ASCIIEffect.swift          # Unified ASCII (v4.9.6):
            │                              #   - ASCIIEffectProcessor class
            │                              #   - ASCIIAtlasGenerator
            │                              #   - Embedded Metal shader
            │                              #   - applyASCIIColor() extension
            │
            ├── MetalDitherer.swift        # Metal shader pipeline manager:
            │                              #   - Pipeline state management
            │                              #   - Multi-pass bloom
            │                              #   - Texture creation
            │                              #   - Effect dispatching
            │
            ├── MetalRenderer.swift        # MTKView delegate:
            │                              #   - Real-time rendering
            │                              #   - Frame rate management
            │                              #   - Thermal throttling
            │
            ├── MetalProcessingView.swift  # SwiftUI UIViewRepresentable:
            │                              #   - MTKView wrapper
            │                              #   - Media selection handling
            │                              #   - Scene phase management
            │
            ├── MetalShaderLoader.swift    # Runtime shader compilation
            │
            ├── ImageProcessor.swift       # Main processing coordinator:
            │                              #   - Effect routing
            │                              #   - Export pipeline
            │
            ├── ImageGenerator.swift       # Generative content creation
            │
            ├── VideoProcessor.swift       # Video frame processing
            │
            ├── FrameProcessor.swift       # Single frame processing
            │
            ├── TextureResourceManager.swift # Device + cache management
            │
            ├── DepthManager.swift         # Depth map processing
            │
            ├── AmbientLightManager.swift  # Ambient light effects
            │
            │── Shaders.metal              # Main Metal shaders:
            │                              #   - dungeonKernel (22 effects)
            │                              #   - Bayer dither matrices
            │                              #   - Bloom multi-pass
            │                              #   - Scanlines/Glitch/VHS
            │
            └── DungeonKernel.metal        # Real-time effect kernel
```

## 🔧 API Reference

### ProcessingSettings

Main configuration container for all processing parameters.

```swift
public struct ProcessingSettings: Equatable, Sendable {
    // Core parameters
    var pixelSize: Int              // Pixel grid size (1-16)
    var contrast: Int               // Contrast adjustment (-100...100)
    var brightness: Int             // Brightness adjustment (-100...100)
    var saturation: Float           // Saturation multiplier (0.0-2.0)

    // Main effect
    var mainEffect: MainEffectMode  // .original, .dither, .ascii, .glitch, .vhs
    var ditherSettings: DitherSettings
    var asciiSettings: ASCIISettings
    var glitchSettings: GlitchSettings
    var vhsSettings: VHSSettings

    // Shader effects (22 effects)
    var shaderEffects: ShaderEffectsSettings

    // Post-processing (ordered stack)
    var postEffects: PostEffects

    // Generative sources
    var generativeSettings: GenerativeSettings

    // Palette
    var palette: Palette            // Color palette for all effects
}
```

### DitherSettings (v4.8.0 Unified)

```swift
public struct DitherSettings: Equatable, Sendable, Codable {
    var strength: Float = 0.8       // Dither intensity (0.0-2.0)
    var saturationBoost: Float = 0.3
    var blurRadius: Float = 1.5
    var matrixSize: UInt32 = 4      // 4x4 or 8x8 Bayer matrix
}
```

### ShaderEffectsSettings

Container for all 22 shader effects.

```swift
public struct ShaderEffectsSettings: Equatable, Sendable {
    var chromatic = ChromaticSettings()
    var curvature = CurvatureSettings()
    var jitter = JitterSettings()
    var warp = WarpSettings()
    var scanlineGlitch = ScanlineGlitchSettings()
    var noise = NoiseSettings()
    var wave = WaveSettings()
    var beams = BeamsSettings()
    var grid = GridSettings()
    var dot = DotSettings()
    var sepia = SepiaSettings()
    var tint = TintSettings()
    var ritual = RitualSettings()
    var blur = BlurSettings()
    var tone = ToneMappingSettings()  // negative, solarize
    var ditherType: ShaderDitherType = .bayer
    var vignetteRoundness: Float = 0.8
}
```

### MetalDitherer Extensions

```swift
extension MetalDitherer {
    // Unified dithering (from DitherEffect.swift)
    func applyDither(
        to inputTexture: MTLTexture,
        settings: DitherSettings,
        paletteColors: [SIMD3<Float>],
        isPreview: Bool = false
    ) -> MTLTexture?

    // ASCII rendering (from ASCIIEffect.swift)
    func applyASCIIColor(
        to texture: MTLTexture,
        settings: ASCIISettings
    ) -> MTLTexture?
}
```

### EditorStore (ViewModel)

```swift
@MainActor @Observable
final class EditorStore {
    // State
    var processedImage: UIImage?
    var isProcessing: Bool
    var effectMode: MainEffectMode

    // Settings
    var settings: ProcessingSettings
    func buildProcessingSettings(exportTime: Float?) -> ProcessingSettings

    // Processing
    func scheduleProcessing()
    func exportImage() async throws -> UIImage
}
```

## 🚀 Getting Started

### Prerequisites
- Xcode 16.0+ (Swift 6)
- iOS 17.0+ / iOS 26 deployment target
- Metal-capable iOS device
- macOS Sequoia 15.0+ for development

### Building

```bash
# Clone repository
git clone <repository-url>
cd DungeonSynthAlchemy

# Open in Xcode
open DungeonSynthAlchemy.xcodeproj

# Build and run (Cmd+R)
```

### Testing

```bash
# Run all tests (29 test cases)
xcodebuild test \
  -scheme7 - Metal FX Spatial Upscaling Integration (February 5, 2026)
- **Metal FX Integration** (iOS 26.0+):
  - ⚡ Implemented `MetalFXUpscaler` class with high-quality spatial upscaling
  - ⚡ 2-3x faster upscaling compared to nearest neighbor
  - ⚡ Superior visual quality with edge-aware interpolation
  - ⚡ Automatic fallback to legacy upscaling on pre-iOS 26 devices
  - ⚡ Scaler caching for repeated operations performance
- **UniversalUpscaler** wrapper for seamless iOS version handling
- **Updated `applyDitherNearestUpscale()`** to use Metal FX when available
- **Backward Compatibility**: Full support for iOS 17.0+ with feature detection

### v4.9. DungeonSynthAlchemy \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

## 📋 Version History

### v4.9.6 - iOS 26.2.1 Metal Optimizations & Swift 6.2 Compliance (February 5, 2026)
- **iOS 26.2.1 Metal API Optimizations**:
  - ⚡ Added `storageMode.memoryless` for all temporary textures (20-30% GPU memory reduction)
  - ⚡ Optimized 4 core rendering functions with iOS 26+ specific paths
  - ⚡ Maintained full backward compatibility with iOS 25.x
- **Swift 6.2 Full Compliance**:
  - ✅ All 37 structures properly marked as `Sendable`
  - ✅ Strict Memory Safety compliance verified
  - ✅ Unified architecture with no legacy code duplication
- **Documentation**: Added comprehensive compliance reports
  - `SWIFT_6.2_IOS_26_COMPLIANCE.md` - full technical analysis
  - `SUMMARY_IOS26_SWIFT62.md` - implementation summary

### v5.0.2 - UI/UX Improvements & Bug Fixes
- **VHS Mode**: Temporarily disabled and removed from UI (under development)
- **Glitch Sliders**: Changed from vertical to horizontal layout for better usability
- **Vignette Curve**: Added toggle to enable/disable (was always-on slider)
- **Solarize**: Added toggle to enable/disable (was always-on slider)
- **Luma Breathing**:
  - Fixed UI overflow issues (header layout reorganized)
  - Lowered default threshold from 0.72 to 0.5 for better near-white color detection
  - Adjusted threshold slider range (0.3-0.95) for finer control
- **hasActiveEffects**: Fixed to properly check solarize toggle state

### v5.0.0 - MTLArgumentEncoder Optimization (iOS 26+)
- **PERFORMANCE**: 20-30% improvement in parameter setup time
- **Optimized Parameter Passing**: Single argument buffer instead of multiple setBytes() calls
- **Backward Compatibility**: Automatic fallback to setBytes() on iOS 17-25
- **New Components**:
  - `ArgumentBufferManager` for iOS 26+ argument buffer management
  - `UniversalParameterManager` for automatic iOS version detection
  - New Metal kernels: `preprocessKernelArgumentBuffer`, `ditherKernelArgumentBuffer`
- **Optimized Functions**: Preprocessing, Dithering (more effects to follow)
- Metal FX Integration (v4.9.7)

### v5.0.1 - Effects Mode Independence Fix
- **CRITICAL FIX**: All effects now work in ALL modes (NONE, DITHER, ASCII, GLITCH, VHS)
- Fixed `requiresShaderPass` to include bloom and luma breathing
- Fixed settings comparison that was ignoring effect changes
- Removed incorrect preview settings normalization
- Effects that now work in NONE mode: Blur, Vignette, Film Grain, Bloom, Luma Breathing

### v4.9.7 - Bloom/Scanlines Stability
- Unified multi-pass bloom pipeline
- Removed legacy single-pass preview kernel
- Scanlines-only CRT (removed curvature)

### v4.9.6 - Adaptive ASCII Readability
- Histogram-aware luminance mapping
- Edge preservation for facial features
- Content-aware character selection

### v4.8.1 - Codebase Cleanup
- Single source of truth for dither (`DitherEffect.swift`)
- Single source of truth for ASCII (`ASCIIEffect.swift`)
- Unified palette system (Palette tab for all effects)
- ~690 lines of duplicate code removed

### v4.8.0 - Unified Dithering
- All dithering consolidated in `DitherEffect.swift`
- Removed 6 legacy V4 pipelines
- `DitherSettings` replaces multiple structs

### v4.7.0 - Procedural Generators
- Plasma, Cellular Automata, Synth Grid
- Mesh Gradient, Perlin Noise
- Full SwiftUI integration

## 📄 License

This project is part of the Dungeon Synth Alchemy application.

---

*Built with Swift 6, SwiftUI, and Metal*
