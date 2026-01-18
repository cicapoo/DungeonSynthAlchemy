import SwiftUI
import Combine



// MARK: - Enhanced Theme

/// Расширенная тема с поддержкой адаптивных цветов и контрастности
public struct EnhancedTheme {
    // Базовые цвета
    public static let backgroundVoid = Color(hex: 0x050505)
    public static let primaryAccent = Color(hex: 0x00FF41)
    public static let secondaryAccent = Color(hex: 0x333333)
    public static let textPrimary = Color(hex: 0xF0F0F0)

    // Адаптивные цвета
    public static func adaptiveBackground(for contrast: ContrastLevel) -> Color {
        let base = backgroundVoid
        return base.adjust(brightness: 0.05 * (contrast.rawValue - 1.0))
    }

    public static func adaptiveAccent(for contrast: ContrastLevel) -> Color {
        let base = primaryAccent
        return base.adjust(saturation: 0.1 * (contrast.rawValue - 1.0))
    }

    public static func adaptiveText(for contrast: ContrastLevel) -> Color {
        let base = textPrimary
        return base.adjust(brightness: -0.05 * (contrast.rawValue - 1.0))
    }
}

// MARK: - Color Extensions

/// Расширение для цветов с возможностью адаптации
public extension Color {
    init(hex: UInt, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
    
    func adjust(brightness: Double = 0, saturation: Double = 0, hue: Double = 0) -> Color {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        
        #if canImport(UIKit)
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        #else
        NSColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        #endif
        
        // Конвертируем в HSV
        let (h, s, v) = Self.rgbToHsv(r: r, g: g, b: b)
        
        // Применяем изменения
        let newH = (h + CGFloat(hue)).truncatingRemainder(dividingBy: 1.0)
        let newS = max(0, min(1, s + CGFloat(saturation)))
        let newV = max(0, min(1, v + CGFloat(brightness)))
        
        // Конвертируем обратно в RGB
        let (newR, newG, newB) = Self.hsvToRgb(h: newH, s: newS, v: newV)
        
        return Color(red: Double(newR), green: Double(newG), blue: Double(newB), opacity: Double(a))
    }
    
    private static func rgbToHsv(r: CGFloat, g: CGFloat, b: CGFloat) -> (h: CGFloat, s: CGFloat, v: CGFloat) {
        let minRGB = min(r, g, b)
        let maxRGB = max(r, g, b)
        let delta = maxRGB - minRGB
        
        var hue: CGFloat = 0
        if delta > 0 {
            if maxRGB == r {
                hue = (g - b) / delta
            } else if maxRGB == g {
                hue = 2 + (b - r) / delta
            } else {
                hue = 4 + (r - g) / delta
            }
            hue *= 60
            if hue < 0 { hue += 360 }
        }
        
        let saturation = maxRGB > 0 ? delta / maxRGB : 0
        let value = maxRGB
        
        return (hue / 360, saturation, value)
    }
    
    private static func hsvToRgb(h: CGFloat, s: CGFloat, v: CGFloat) -> (r: CGFloat, g: CGFloat, b: CGFloat) {
        let i = Int(h * 6)
        let f = h * 6 - CGFloat(i)
        let p = v * (1 - s)
        let q = v * (1 - s * f)
        let t = v * (1 - s * (1 - f))
        
        switch i % 6 {
        case 0: return (v, t, p)
        case 1: return (q, v, p)
        case 2: return (p, v, t)
        case 3: return (p, q, v)
        case 4: return (t, p, v)
        case 5: return (v, p, q)
        default: return (v, v, v)
        }
    }
}

// MARK: - Theme Modifier

/// Модификатор темы с поддержкой адаптивной контрастности
public struct ThemeModifier: ViewModifier {
    @AppStorage("contrastLevel") private var contrastLevelRaw = ContrastLevel.medium.rawValue
    @Environment(\.colorScheme) private var colorScheme
    
    public init() {}
    
    public func body(content: Content) -> some View {
        let contrastLevel = ContrastLevel.allCases.first { $0.rawValue == contrastLevelRaw } ?? .medium
        let adaptiveBackground = iOS26Theme.voidBackground // or provide a similar method if needed
        
        content
            .background(adaptiveBackground)
            .foregroundColor(iOS26Theme.textPrimary) // or provide a similar method if needed
            .fontDesign(.monospaced)
    }
}

public extension View {
    func enhancedTheme() -> some View {
        modifier(ThemeModifier())
    }
    
    func neonAccent() -> some View {
        self.foregroundColor(iOS26Theme.acidAccent)
    }
    
    func secondaryAccent() -> some View {
        self.foregroundColor(iOS26Theme.secondaryAccent)
    }
    
    func adaptiveBackground() -> some View {
        self.background(iOS26Theme.voidBackground)
    }
}

// MARK: - Ambient Light Integration

/// Класс для отслеживания уровня освещенности
/// TODO: Migrate to @Observable when dropping iOS 16 support
@MainActor
public final class AmbientLightMonitor: ObservableObject, @unchecked Sendable {
    @Published public private(set) var brightness: CGFloat = 0.5
    @Published public private(set) var ambientLightLevel: CGFloat = 0.5
    @Published public private(set) var currentContrastLevel: ContrastLevel = .medium
    
    private var cancellables = Set<AnyCancellable>()
    
    public init() {
        setupBrightnessMonitor()
    }
    
    deinit {
        cancellables.removeAll()
    }
    
    private func setupBrightnessMonitor() {
        #if canImport(UIKit)
        // Инициализация начальной яркости
        brightness = UIScreen.main.brightness
        ambientLightLevel = brightness
        
        // Мониторинг яркости экрана для адаптации
        NotificationCenter.default
            .publisher(for: UIScreen.brightnessDidChangeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self = self else { return }
                Task { @MainActor in
                    self.brightness = UIScreen.main.brightness
                    self.ambientLightLevel = self.brightness
                }
            }
            .store(in: &cancellables)
        #endif
    }
}



// MARK: - Legacy Theme Support

public enum AppTheme {
  case light
  case dark
  case system
  
  var colorScheme: ColorScheme? {
    switch self {
    case .light: return .light
    case .dark: return .dark
    case .system: return nil
    }
  }
  
  var accentColor: Color {
    iOS26Theme.acidAccent
  }
  
  var backgroundColor: Color {
    iOS26Theme.voidBackground
  }
  
  var secondaryBackgroundColor: Color {
    iOS26Theme.secondaryAccent
  }
}

public extension View {
  func applyTheme(_ theme: AppTheme) -> some View {
    self // Return self unchanged for now, or implement theme switching logic
  }
}

// MARK: - Modern Gradient Extensions
public extension LinearGradient {
  /// Modern 2025 gradient for UI backgrounds
  static var modernBackground: LinearGradient {
    LinearGradient(
      gradient: Gradient(colors: [
        iOS26Theme.voidBackground,
        iOS26Theme.voidBackground.opacity(0.95)
      ]),
      startPoint: .topLeading,
      endPoint: .bottomTrailing
    )
  }
  
  /// Accent gradient for highlighted elements
  static var accentGradient: LinearGradient {
    LinearGradient(
      gradient: Gradient(colors: [
        iOS26Theme.acidAccent,
        iOS26Theme.acidAccent.opacity(0.8)
      ]),
      startPoint: .topLeading,
      endPoint: .bottomTrailing
    )
  }
}