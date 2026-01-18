import Metal

enum RealtimeShaderSupport {
    static let isAvailable: Bool = {
        guard let device = MTLCreateSystemDefaultDevice() else { return false }
        if (try? device.makeDefaultLibrary(bundle: Bundle.module)) != nil {
            return true
        }
        return device.makeDefaultLibrary() != nil
    }()
}
