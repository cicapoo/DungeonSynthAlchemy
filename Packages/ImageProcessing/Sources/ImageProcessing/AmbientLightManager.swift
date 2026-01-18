import Combine
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

// MARK: - Contrast Level (Localized)

/// Типы контрастности для адаптивной системы (duplicated from DesignSystem for independence)
public enum ContrastLevel: Double, CaseIterable, Identifiable {
    case low = 0.8
    case medium = 1.0
    case high = 1.2
    case highest = 1.4
    
    public var id: Double { rawValue }
}

/// Менеджер для отслеживания уровня освещенности и автоматической адаптации контрастности
@MainActor 
public final class AmbientLightManager: ObservableObject {
    // MARK: - Публичные свойства
    
    /// Текущий уровень освещенности (0.0 - темно, 1.0 - ярко)
    @Published public private(set) var ambientLightLevel: CGFloat = 0.5
    
    /// Текущий уровень контрастности на основе освещенности
    @Published public private(set) var currentContrastLevel: ContrastLevel = .medium
    
    /// Режим автоматической адаптации контрастности
    @Published public var autoContrastEnabled = true
    
    // MARK: - Приватные свойства
    
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Инициализация
    
    public init() {
        setupLightMonitoring()
        setupContrastAdaptation()
    }
    
    deinit {
        cancellables.removeAll()
    }
    
    // MARK: - Публичные методы
    
    /// Вручную установить уровень контрастности
    public func setContrastLevel(_ level: ContrastLevel) {
        autoContrastEnabled = false
        currentContrastLevel = level
    }
    
    /// Включить автоматическую адаптацию контрастности
    public func enableAutoContrast() {
        autoContrastEnabled = true
    }
    
    // MARK: - Приватные методы
    
    private func setupLightMonitoring() {
        #if canImport(UIKit)
        // Инициализация начальной яркости
        ambientLightLevel = UIScreen.main.brightness
        
        // 1. Используем яркость экрана как приблизительный индикатор
        let brightnessPublisher = NotificationCenter.default
            .publisher(for: UIScreen.brightnessDidChangeNotification)
            .map { _ in UIScreen.main.brightness }
            .eraseToAnyPublisher()
        
        // 2. Добавляем эмуляцию датчика освещенности через таймер
        let simulatedLightPublisher = Timer.publish(every: 5, on: .main, in: .common)
            .autoconnect()
            .map { _ -> CGFloat in
                // Эмулируем изменение уровня освещенности
                let randomOffset = CGFloat.random(in: -0.1...0.1)
                return max(0.0, min(1.0, UIScreen.main.brightness + randomOffset))
            }
            .eraseToAnyPublisher()
        
        // Объединяем источники
        Publishers.Merge(brightnessPublisher, simulatedLightPublisher)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] level in
                guard let self = self else { return }
                Task { @MainActor in
                    self.ambientLightLevel = level
                }
            }
            .store(in: &cancellables)
        #endif
    }
    
    private func setupContrastAdaptation() {
        // Автоматическая адаптация контрастности на основе уровня освещенности
        $ambientLightLevel
            .combineLatest($autoContrastEnabled)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] level, autoEnabled in
                guard let self = self, autoEnabled else { return }
                self.updateContrastLevel(for: level)
            }
            .store(in: &cancellables)
    }
    
    private func updateContrastLevel(for ambientLevel: CGFloat) {
        // Алгоритм определения уровня контрастности:
        // - Очень низкая освещенность: высокий контраст
        // - Средняя освещенность: средний контраст
        // - Высокая освещенность: низкий контраст
        
        if ambientLevel < 0.2 {
            currentContrastLevel = .highest
        } else if ambientLevel < 0.4 {
            currentContrastLevel = .high
        } else if ambientLevel < 0.7 {
            currentContrastLevel = .medium
        } else {
            currentContrastLevel = .low
        }
    }
}
