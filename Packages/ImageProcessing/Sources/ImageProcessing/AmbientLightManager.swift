import Combine
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

// MARK: - Contrast Level

/// Уровни контрастности для адаптивной системы
public enum ContrastLevel: Double, CaseIterable, Identifiable, Sendable {
    case low = 0.8
    case medium = 1.0
    case high = 1.2
    case highest = 1.4

    public var id: Double { rawValue }
}

/// Менеджер освещенности и контрастности
/// Упрощенная версия без избыточной "эмуляции" датчика
@MainActor
public final class AmbientLightManager: ObservableObject {

    // MARK: - Published Properties

    @Published public private(set) var ambientLightLevel: CGFloat = 0.5
    @Published public private(set) var currentContrastLevel: ContrastLevel = .medium
    @Published public var autoContrastEnabled = true

    // MARK: - Private

    private var cancellables = Set<AnyCancellable>()

    // MARK: - Init

    public init() {
        setupBrightnessObserver()
    }

    // MARK: - Public Methods

    public func setContrastLevel(_ level: ContrastLevel) {
        autoContrastEnabled = false
        currentContrastLevel = level
    }

    public func enableAutoContrast() {
        autoContrastEnabled = true
        updateContrastLevel(for: ambientLightLevel)
    }

    // MARK: - Private Methods

    private func setupBrightnessObserver() {
        #if canImport(UIKit)
        // Начальное значение
        ambientLightLevel = UIScreen.main.brightness
        updateContrastLevel(for: ambientLightLevel)

        // Подписка на изменения яркости экрана
        NotificationCenter.default
            .publisher(for: UIScreen.brightnessDidChangeNotification)
            .compactMap { _ in UIScreen.main.brightness }
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] brightness in
                self?.ambientLightLevel = brightness
                if self?.autoContrastEnabled == true {
                    self?.updateContrastLevel(for: brightness)
                }
            }
            .store(in: &cancellables)
        #endif
    }

    private func updateContrastLevel(for level: CGFloat) {
        // Адаптация контрастности:
        // Темнее → выше контраст (легче читать)
        // Ярче → ниже контраст (комфортнее для глаз)
        currentContrastLevel = switch level {
        case ..<0.2: .highest
        case 0.2..<0.4: .high
        case 0.4..<0.7: .medium
        default: .low
        }
    }
}