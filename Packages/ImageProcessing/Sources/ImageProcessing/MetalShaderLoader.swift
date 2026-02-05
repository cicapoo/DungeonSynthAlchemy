import Foundation
import Metal
import UIKit

/// Loads Metal shader source from asset catalog and compiles to MTLLibrary
public enum MetalShaderLoader {
    /// Loads a Metal shader source from asset catalog and compiles it
    /// - Parameters:
    ///   - device: MTLDevice
    ///   - assetName: Name of the .metal file in Assets.xcassets/ShaderAssets.dataset
    /// - Returns: MTLLibrary if successful, nil otherwise
    public static func loadLibraryFromAsset(device: MTLDevice, assetName: String) -> MTLLibrary? {
        guard let dataAsset = NSDataAsset(name: assetName, bundle: Bundle.main),
              let source = String(data: dataAsset.data, encoding: .utf8) else {
            print("[MetalShaderLoader] Failed to load shader asset: \(assetName)")
            return nil
        }
        let options = MTLCompileOptions()
        options.languageVersion = .version2_4 // Adjust for iOS 26/Metal 4 if needed
        do {
            let library = try device.makeLibrary(source: source, options: options)
            return library
        } catch {
            print("[MetalShaderLoader] Shader compile error: \(error)")
            return nil
        }
    }
}
