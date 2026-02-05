import SwiftUI

public struct CompactToggle: View {
  public var title: String
  @Binding public var isOn: Bool
  public var labelFont: Font
  public var labelColor: Color
  public var tint: Color
  public var width: CGFloat

  public init(
    title: String,
    isOn: Binding<Bool>,
    labelFont: Font = .system(size: 8),
    labelColor: Color = .green.opacity(0.9),
    tint: Color = .green,
    width: CGFloat = 90
  ) {
    self.title = title
    _isOn = isOn
    self.labelFont = labelFont
    self.labelColor = labelColor
    self.tint = tint
    self.width = width
  }

  public var body: some View {
    VStack(spacing: 6) {
      Text(title.uppercased())
        .font(labelFont)
        .foregroundColor(labelColor)
      Toggle("", isOn: $isOn)
        .labelsHidden()
        .toggleStyle(SwitchToggleStyle(tint: tint))
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityHint("Double tap to toggle \(title)")
    }
    .frame(width: width)
    .padding(.vertical, 4)
  }
}
