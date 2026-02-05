import SwiftUI

/// Modern button component for 2025 with accessibility support
public struct ModernButton: View {
  let action: () -> Void
  let label: String
  let systemImage: String?
  let size: ButtonSize
  let style: ButtonStyle
  let isLoading: Bool
  
  @Environment(\.isEnabled) private var isEnabled
  
  public enum ButtonSize {
    case small
    case medium
    case large
    
    var padding: EdgeInsets {
      switch self {
      case .small: return EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
      case .medium: return EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16)
      case .large: return EdgeInsets(top: 16, leading: 24, bottom: 16, trailing: 24)
      }
    }
    
    var fontSize: Font {
      switch self {
      case .small: return .caption
      case .medium: return .body
      case .large: return .headline
      }
    }
  }
  
  public enum ButtonStyle {
    case filled
    case outlined
    case ghost
    
    func backgroundColor(_ isEnabled: Bool) -> Color {
      switch self {
      case .filled: return isEnabled ? .accentColor : .gray.opacity(0.3)
      case .outlined, .ghost: return .clear
      }
    }
    
    func foregroundColor(_ isEnabled: Bool) -> Color {
      switch self {
      case .filled: return .white
      case .outlined, .ghost: return isEnabled ? .accentColor : .gray
      }
    }
  }
  
  public init(
    _ label: String,
    systemImage: String? = nil,
    size: ButtonSize = .medium,
    style: ButtonStyle = .filled,
    isLoading: Bool = false,
    action: @escaping () -> Void
  ) {
    self.label = label
    self.systemImage = systemImage
    self.size = size
    self.style = style
    self.isLoading = isLoading
    self.action = action
  }
  
  public var body: some View {
    Button(action: action) {
      HStack(spacing: 8) {
        if isLoading {
          ProgressView()
            .tint(style.foregroundColor(isEnabled))
        } else if let systemImage = systemImage {
          Image(systemName: systemImage)
        }
        Text(label)
      }
      .font(size.fontSize)
      .padding(size.padding)
      .frame(maxWidth: .infinity, alignment: .center)
      .background(style.backgroundColor(isEnabled))
      .foregroundStyle(style.foregroundColor(isEnabled))
      .clipShape(RoundedRectangle(cornerRadius: 12))
      .overlay(
        RoundedRectangle(cornerRadius: 12)
          .stroke(
            style == .outlined ? Color.accentColor.opacity(isEnabled ? 0.5 : 0.2) : Color.clear,
            lineWidth: 1.5
          )
      )
    }
    .disabled(!isEnabled || isLoading)
    .contentTransition(.symbolEffect(.replace))
    .accessibilityLabel(label)
    .accessibilityHint(isLoading ? "Loading" : "Double tap to activate")
    .accessibilityAddTraits(isEnabled ? .isButton : [])
  }
}

#Preview {
  VStack(spacing: 16) {
    ModernButton("Filled Button", systemImage: "checkmark", action: {})
    ModernButton("Outlined Button", style: .outlined, action: {})
    ModernButton("Ghost Button", style: .ghost, action: {})
    ModernButton("Loading", isLoading: true, action: {})
  }
  .padding()
}
