import SwiftUI

public struct PaletteSwatch: View {
  public var colors: [Color]
  public var isSelected: Bool

  public init(colors: [Color], isSelected: Bool) {
    self.colors = colors
    self.isSelected = isSelected
  }

  public var body: some View {
    HStack(spacing: 0) {
      ForEach(colors.indices, id: \.self) { index in
        Rectangle()
          .fill(colors[index])
      }
    }
    .frame(width: 64, height: 34)
    .clipShape(RoundedRectangle(cornerRadius: 8))
    .overlay(RoundedRectangle(cornerRadius: 8).stroke(isSelected ? Color.green : Color.clear, lineWidth: 2))
  }
}
