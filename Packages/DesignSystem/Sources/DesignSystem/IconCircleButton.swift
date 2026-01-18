import SwiftUI

public struct IconCircleButton: View {
  public var systemName: String
  public var action: () -> Void
  public var tint: Color
  public var background: Color
  public var border: Color
  public var size: CGFloat

  public init(
    systemName: String,
    action: @escaping () -> Void,
    tint: Color = .green,
    background: Color = Color.green.opacity(0.2),
    border: Color = Color.green.opacity(0.4),
    size: CGFloat = 44
  ) {
    self.systemName = systemName
    self.action = action
    self.tint = tint
    self.background = background
    self.border = border
    self.size = size
  }

  public var body: some View {
    Button(action: action) {
      Image(systemName: systemName)
        .font(.system(size: 16, weight: .bold))
        .frame(width: size, height: size)
        .background(background)
        .clipShape(Circle())
        .overlay(Circle().stroke(border, lineWidth: 1))
    }
    .buttonStyle(.plain)
    .foregroundColor(tint)
  }
}
