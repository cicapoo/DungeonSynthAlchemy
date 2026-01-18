import SwiftUI

/// Accessible slider with Dynamic Type support
public struct AccessibleSlider: View {
  let label: String
  @Binding var value: Double
  let range: ClosedRange<Double>
  let step: Double
  let unitLabel: String?
  
  @Environment(\.sizeCategory) private var sizeCategory
  @State private var isDragging = false
  
  public init(
    _ label: String,
    value: Binding<Double>,
    in range: ClosedRange<Double>,
    step: Double = 1,
    unit: String? = nil
  ) {
    self.label = label
    self._value = value
    self.range = range
    self.step = step
    self.unitLabel = unit
  }
  
  var scaleFactor: CGFloat {
    switch sizeCategory {
    case .extraSmall: return 0.8
    case .small: return 0.9
    case .medium: return 1.0
    case .large: return 1.1
    case .extraLarge: return 1.2
    case .extraExtraLarge: return 1.3
    case .extraExtraExtraLarge: return 1.4
    default: return 1.0
    }
  }
  
  public var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Label(label, systemImage: "slider.horizontal.3")
          .font(.body.weight(.semibold))
          .scaleEffect(scaleFactor, anchor: .leading)
        
        Spacer()
        
        HStack(spacing: 4) {
          Text(String(format: "%.0f", value))
            .font(.body.weight(.medium))
            .monospacedDigit()
          
          if let unit = unitLabel {
            Text(unit)
              .font(.caption)
              .foregroundStyle(.secondary)
          }
        }
      }
      
      Slider(
        value: $value,
        in: range,
        step: step,
        onEditingChanged: { isDragging = $0 }
      )
      .tint(.accentColor)
      .accessibilityLabel(label)
      .accessibilityValue("\(String(format: "%.0f", value)) \(unitLabel ?? "")")
      .accessibilityAdjustableAction { direction in
        let increment = (range.upperBound - range.lowerBound) * 0.05
        switch direction {
        case .increment:
          value = min(value + increment, range.upperBound)
        case .decrement:
          value = max(value - increment, range.lowerBound)
        @unknown default:
          break
        }
      }
    }
    .padding()
    .background(Color(.systemGray6))
    .clipShape(RoundedRectangle(cornerRadius: 12))
  }
}

#Preview {
  @State var sliderValue = 50.0
  return AccessibleSlider("Contrast", value: $sliderValue, in: 0...200, unit: "%")
    .padding()
}
