import SwiftData
import SwiftUI
import ActivityKit

@main
struct DungeonSynthAlchemyApp: App {
  @Environment(\.colorScheme) private var colorScheme
  @AppStorage("appTheme") private var appTheme: String = "system"
  
  init() {
    // Handle CoreData migration errors by removing old store
    removeIncompatibleStore()
  }
  
  var body: some Scene {
    WindowGroup {
      ContentView()
        .preferredColorScheme(colorSchemeForTheme())
        .tint(.accentColor)
    }
    .modelContainer(for: EditSession.self)
  }
  
  private func removeIncompatibleStore() {
    let fileManager = FileManager.default
    let applicationSupportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    let storeURL = applicationSupportURL.appendingPathComponent("default.store")
    
    // Try to remove the store if it exists (it will be recreated if needed)
    let result = Result { try fileManager.removeItem(at: storeURL) }
    if case .failure(let error) = result {
      print("[App] Failed to remove incompatible store: \(error)")
    }
  }
  
  /// Применяет выбранную тему (2025: поддержка темной/светлой/авто)
  private func colorSchemeForTheme() -> ColorScheme? {
    switch appTheme {
    case "dark":
      return .dark
    case "light":
      return .light
    default:
      return nil
    }
  }
}

// MARK: - iOS 18+ Live Activity для обработки изображений
#if os(iOS)
struct ProcessingActivityAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    var progress: Double
    var estimatedTimeRemaining: TimeInterval
    var currentStep: String
  }
  
  var imageName: String
  var pipelineType: String
}
#endif
