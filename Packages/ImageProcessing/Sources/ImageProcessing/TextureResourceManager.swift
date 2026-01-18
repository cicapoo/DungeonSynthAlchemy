//TextureResourceManager.swift//

import Foundation
import Metal
import CoreGraphics
import CoreText

/// Singleton manager for static texture resources (ASCII atlas, procedural patterns)
/// Prevents memory spikes by caching textures for the entire session
public final class TextureResourceManager {
  public static let shared = TextureResourceManager()
  
  private var asciiAtlas: MTLTexture?
  private var device: MTLDevice?
  private let lock = NSLock()
  
  private init() {}
  
  // MARK: - ASCII Atlas Generation
  
  /// Generates a 2048x2048 ASCII character atlas with density-sorted glyphs
  /// Characters are ordered by visual density (darkest to lightest)
  /// Returns a grayscale MTLTexture that can be sampled in shaders
  public func getASCIIAtlas(device: MTLDevice) -> MTLTexture? {
    lock.lock()
    defer { lock.unlock() }
    
    // Return cached atlas if available and device matches
    if let existing = asciiAtlas, self.device === device {
      return existing
    }
    
    // Generate new atlas
    self.device = device
    asciiAtlas = generateASCIIAtlas(device: device)
    return asciiAtlas
  }
  
  private func generateASCIIAtlas(device: MTLDevice) -> MTLTexture? {
    let atlasSize = 2048
    let charsPerRow = 16
    let charsPerColumn = 16
    let cellSize = atlasSize / charsPerRow
    
    // ASCII characters sorted by visual density (darkest → lightest)
    // Used for mapping image brightness to character glyphs
    let densityChars: [String] = [
      "@", "#", "M", "W", "8", "%", "B", "&",
      "$", "Q", "K", "X", "0", "Z", "d", "O",
      "G", "U", "b", "D", "N", "m", "w", "q",
      "9", "6", "p", "h", "k", "a", "o", "5",
      "S", "A", "P", "R", "H", "3", "2", "y",
      "e", "j", "4", "C", "F", "L", "T", "f",
      "x", "V", "J", "Y", "7", "n", "u", "s",
      "z", "r", "l", "c", "t", "1", "i", "v",
      "{", "}", "[", "]", "(", ")", "|", "/",
      "\\", "?", "!", "*", "+", "=", "<", ">",
      ";", ":", ",", ".", "-", "_", "~", "`",
      "^", "\"", "'", " ", " ", " ", " ", " " // Lightest (spaces)
    ]

    let atlasCellCount = charsPerRow * charsPerColumn
    let atlasChars: [String]
    if densityChars.count >= atlasCellCount {
      atlasChars = Array(densityChars.prefix(atlasCellCount))
    } else {
      atlasChars = densityChars + Array(repeating: " ", count: atlasCellCount - densityChars.count)
    }
    
    // Create Core Graphics context for rendering
    let colorSpace = CGColorSpaceCreateDeviceGray()
    guard let context = CGContext(
      data: nil,
      width: atlasSize,
      height: atlasSize,
      bitsPerComponent: 8,
      bytesPerRow: atlasSize,
      space: colorSpace,
      bitmapInfo: CGImageAlphaInfo.none.rawValue
    ) else {
      print("[TextureResourceManager] Failed to create CGContext")
      return nil
    }
    
    // Clear background (white = brightest)
    context.setFillColor(gray: 1.0, alpha: 1.0)
    context.fill(CGRect(x: 0, y: 0, width: atlasSize, height: atlasSize))
    
    // Configure text rendering
    context.setFillColor(gray: 0.0, alpha: 1.0) // Black text
    context.textMatrix = .identity
    context.translateBy(x: 0, y: CGFloat(atlasSize)) // Flip coordinate system
    context.scaleBy(x: 1.0, y: -1.0)
    
    // Use monospace font for consistent spacing
    let fontSize = CGFloat(cellSize) * 0.8 // 80% of cell for padding
    let font = makeAtlasFont(size: fontSize)
    
    // Render each character into its cell
    for (index, char) in atlasChars.enumerated() {
      let row = index / charsPerRow
      let col = index % charsPerRow
      let x = CGFloat(col * cellSize)
      let y = CGFloat(row * cellSize)
      
      // Create attributed string for precise rendering
      let attrString = NSAttributedString(
        string: char,
        attributes: [
          .font: font,
          .foregroundColor: CGColor(gray: 0.0, alpha: 1.0)
        ]
      )
      
      let line = CTLineCreateWithAttributedString(attrString)
      
      // Center character in cell
      let bounds = CTLineGetBoundsWithOptions(line, [])
      let xOffset = (CGFloat(cellSize) - bounds.width) / 2.0
      let yOffset = (CGFloat(cellSize) - bounds.height) / 2.0
      
      context.saveGState()
      context.textPosition = CGPoint(x: x + xOffset, y: y + yOffset)
      CTLineDraw(line, context)
      context.restoreGState()
    }
    
    // Convert CGContext to MTLTexture
    guard let cgImage = context.makeImage() else {
      print("[TextureResourceManager] Failed to create CGImage")
      return nil
    }
    
    // Create Metal texture descriptor
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .r8Unorm, // Single-channel grayscale
      width: atlasSize,
      height: atlasSize,
      mipmapped: false
    )
    descriptor.usage = [.shaderRead]
    
    guard let texture = device.makeTexture(descriptor: descriptor) else {
      print("[TextureResourceManager] Failed to create MTLTexture")
      return nil
    }
    
    // Copy pixel data to Metal texture
    guard let data = cgImage.dataProvider?.data,
          let bytes = CFDataGetBytePtr(data) else {
      print("[TextureResourceManager] Failed to extract pixel data")
      return nil
    }
    
    let bytesPerRow = cgImage.bytesPerRow
    let region = MTLRegionMake2D(0, 0, atlasSize, atlasSize)
    texture.replace(region: region, mipmapLevel: 0, withBytes: bytes, bytesPerRow: bytesPerRow)
    
    print("[TextureResourceManager] ✅ ASCII Atlas generated: \(atlasSize)x\(atlasSize)")
    return texture
  }

  private func makeAtlasFont(size: CGFloat) -> CTFont {
    let preferredNames = [
      "Perfect DOS VGA 437",
      "PerfectDOSVGA437",
      "Menlo-Regular",
      "Menlo"
    ]

    for name in preferredNames {
      let font = CTFontCreateWithName(name as CFString, size, nil)
      let postScriptName = CTFontCopyPostScriptName(font) as String
      if postScriptName.caseInsensitiveCompare(name) == .orderedSame {
        return font
      }
    }

    if let fallback = CTFontCreateUIFontForLanguage(.userFixedPitch, size, nil) {
      return fallback
    }
    return CTFontCreateWithName("Menlo" as CFString, size, nil)
  }
  

  
  // MARK: - Cleanup
  
  public func clearCache() {
    lock.lock()
    defer { lock.unlock() }
    asciiAtlas = nil
    device = nil
    print("[TextureResourceManager] Cache cleared")
  }
}
