import SwiftUI

// MARK: - Legacy CompactSlider (сохранен для совместимости)

public struct CompactSlider: View {
  public var title: String
  @Binding public var value: Int
  public var range: ClosedRange<Int>
  public var labelFont: Font
  public var labelColor: Color
  public var tint: Color
  public var width: CGFloat

  public init(
    title: String,
    value: Binding<Int>,
    range: ClosedRange<Int>,
    labelFont: Font = .system(size: 8),
    labelColor: Color = .green.opacity(0.9),
    tint: Color = .green,
    width: CGFloat = 120
  ) {
    self.title = title
    _value = value
    self.range = range
    self.labelFont = labelFont
    self.labelColor = labelColor
    self.tint = tint
    self.width = width
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text("\(title) \(value)")
        .font(labelFont)
        .foregroundColor(labelColor)
      Slider(
        value: Binding(
          get: { Double(value) },
          set: { value = Int($0) }
        ),
        in: Double(range.lowerBound)...Double(range.upperBound)
      )
      .tint(tint)
      .frame(width: width)
    }
    .padding(.vertical, 4)
  }
}

// MARK: - Enhanced CompactSlider with Dynamic Typography

/// Расширенный компактный слайдер с поддержкой адаптивной типографики и тактильной обратной связи
public struct EnhancedCompactSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let label: String
    let onEditingChanged: (Bool) -> Void
    
    @State private var isEditing = false
    @Environment(\.contrastLevel) private var contrastLevel
    @Environment(\.sizeCategory) private var sizeCategory
    @Environment(\.colorScheme) private var colorScheme
    
    private let hapticFeedback = SliderHaptics.shared
    
    public init(value: Binding<Double>,
                in range: ClosedRange<Double>,
                step: Double = 1.0,
                label: String,
                onEditingChanged: @escaping (Bool) -> Void = { _ in }) {
        self._value = value
        self.range = range
        self.step = step
        self.label = label
        self.onEditingChanged = onEditingChanged
    }
    
    public var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(label)
                    .font(.system(.subheadline, design: .rounded))
                    .fontWeight(.semibold)
                    .foregroundColor(iOS26Theme.secondaryAccent)
                    .adaptiveTypography()
                
                Spacer()
                
                Text("\(Int(value))")
                    .font(.system(.subheadline, design: .monospaced))
                    .fontWeight(.medium)
                    .foregroundColor(iOS26Theme.acidAccent)
                    .adaptiveTypography()
            }
            .frame(height: 20)
            
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    // Track
                    RoundedRectangle(cornerRadius: 2)
                        .fill(iOS26Theme.secondaryAccent.opacity(0.3))
                        .frame(height: 4)
                    
                    // Progress
                    RoundedRectangle(cornerRadius: 2)
                        .fill(iOS26Theme.acidAccent)
                        .frame(width: progressWidth(for: geometry), height: 4)
                        .shadow(color: iOS26Theme.acidAccent.opacity(0.5), 
                                radius: isEditing ? 4 : 0)
                    
                    // Thumb
                    Circle()
                        .fill(Color.white)
                        .frame(width: thumbSize, height: thumbSize)
                        .shadow(color: iOS26Theme.acidAccent.opacity(0.7), 
                                radius: isEditing ? 6 : 2)
                        .offset(x: thumbOffset(for: geometry))
                        .scaleEffect(isEditing ? 1.2 : 1.0)
                        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isEditing)
                }
                .gesture(
                    DragGesture()
                        .onChanged { gesture in
                            handleDrag(gesture: gesture, geometry: geometry)
                        }
                        .onEnded { _ in
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                self.isEditing = false
                            }
                            onEditingChanged(false)
                        }
                )
            }
            .frame(height: 24)
        }
        .padding(.horizontal, 4)
        .onChange(of: value) { _, newValue in
            if isEditing {
                hapticFeedback.play(style: .detail, value: Int(newValue), range: Int(range.lowerBound)...Int(range.upperBound))
            }
        }
    }
    
    private var thumbSize: CGFloat { 24 * contrastScale }
    private var contrastScale: CGFloat { CGFloat(contrastLevel.rawValue) }
    
    private func progressWidth(for geometry: GeometryProxy) -> CGFloat {
        let progress = CGFloat((value - range.lowerBound) / (range.upperBound - range.lowerBound))
        return max(0, min(geometry.size.width, progress * geometry.size.width))
    }
    
    private func thumbOffset(for geometry: GeometryProxy) -> CGFloat {
        let progress = CGFloat((value - range.lowerBound) / (range.upperBound - range.lowerBound))
        let offset = progress * (geometry.size.width - thumbSize)
        return offset
    }
    
    private func handleDrag(gesture: DragGesture.Value, geometry: GeometryProxy) {
        let position = max(0, min(geometry.size.width, gesture.location.x))
        let progress = position / geometry.size.width
        let newValue = range.lowerBound + (range.upperBound - range.lowerBound) * progress
        
        // Привязка к шагу
        let steppedValue = round(newValue / step) * step
        let clampedValue = max(range.lowerBound, min(range.upperBound, steppedValue))
        
        if abs(clampedValue - value) >= step * 0.5 {
            value = clampedValue
            if !isEditing {
                isEditing = true
                onEditingChanged(true)
            }
        }
    }
}

// MARK: - Adaptive Typography

private extension View {
    func adaptiveTypography() -> some View {
        modifier(AdaptiveTypographyModifier())
    }
}

private struct AdaptiveTypographyModifier: ViewModifier {
    @Environment(\.sizeCategory) private var sizeCategory
    
    func body(content: Content) -> some View {
        content
            .fontDesign(.monospaced)
            .font(sizeCategory.isAccessibilityCategory ? .body : .subheadline)
    }
}

