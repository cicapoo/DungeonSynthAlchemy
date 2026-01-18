import SwiftUI

public struct ProgressRing: View {
  @State private var isAnimating = false

  public init() {}

  public var body: some View {
    ZStack {
      Circle()
        .stroke(Color.green.opacity(0.2), lineWidth: 8)
        .frame(width: 120, height: 120)
      Circle()
        .trim(from: 0, to: 0.75)
        .stroke(Color.green, style: StrokeStyle(lineWidth: 8, lineCap: .round))
        .frame(width: 120, height: 120)
        .rotationEffect(.degrees(isAnimating ? 360 : -90))
        .animation(.linear(duration: 1.2).repeatForever(autoreverses: false), value: isAnimating)
    }
    .onAppear { isAnimating = true }
  }
}
