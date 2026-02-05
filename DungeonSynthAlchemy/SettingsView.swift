import SwiftUI

public struct SettingsView: View {
  @Environment(\.dismiss) private var dismiss
  @Binding var appTheme: String
  @AppStorage("enableHaptics") private var enableHaptics = true
  @AppStorage("enableAnimations") private var enableAnimations = true
  
  public init(appTheme: Binding<String>) {
    self._appTheme = appTheme
  }
  
  public var body: some View {
    GeometryReader { geometry in
      let safeAreaInsets = geometry.safeAreaInsets
      
      NavigationStack {
        Form {
        Section("Appearance") {
          Picker("Theme", selection: $appTheme) {
            Text("System").tag("system")
            Text("Light").tag("light")
            Text("Dark").tag("dark")
          }
          .pickerStyle(.segmented)
        }
        
        Section("Accessibility") {
          Toggle("Haptics Feedback", isOn: $enableHaptics)
            .help("Enable vibration feedback for interactions")
          
          Toggle("Animations", isOn: $enableAnimations)
            .help("Enable smooth transitions and effects")
        }
        
        Section("About") {
          HStack {
            Text("App Version")
            Spacer()
            Text("2.0.0")
              .foregroundStyle(.secondary)
          }
          
          Link("GitHub Repository", destination: URL(string: "https://github.com")!)
            .foregroundStyle(Color.accentColor)
        }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .topBarTrailing) {
            Button("Done") {
              dismiss()
            }
            .accessibilityHint("Closes settings and returns to previous screen")
          }
        }
        .padding(EdgeInsets(
          top: safeAreaInsets.top,
          leading: safeAreaInsets.leading,
          bottom: safeAreaInsets.bottom,
          trailing: safeAreaInsets.trailing
        ))
      }
    }
  }
}

#Preview {
  SettingsView(appTheme: .constant("system"))
}
