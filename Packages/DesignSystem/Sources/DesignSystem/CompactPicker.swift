import SwiftUI

/// Компактный пикер для выбора режимов
public struct CompactPicker<T: Hashable & CustomStringConvertible>: View {
    public let title: String
    @Binding public var selection: T
    public let options: [T]

    public init(title: String, selection: Binding<T>, options: [T]) {
        self.title = title
        self._selection = selection
        self.options = options
    }

    public var body: some View {
        HStack {
            Text(title)
                .ios26Typography(.body) // Используем новую тему
                .foregroundColor(iOS26Theme.textSecondary)

            Spacer()

            Picker(title, selection: $selection) {
                ForEach(options, id: \.self) { option in
                    Text(option.description).tag(option)
                }
            }
            .pickerStyle(.menu)
            .tint(iOS26Theme.acidAccent)
        }
        .padding(.vertical, 4)
    }
}