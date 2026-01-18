// SpatialToolbar.swift
// Spatial-aware toolbar container for iOS 26
//
// A toolbar container that adapts to spatial UI contexts.
// Provides consistent styling for Vision Pro and standard iOS.

import SwiftUI

/// Spatial-aware toolbar container
public struct SpatialToolbar<Content: View>: View {
    let isSpatial: Bool
    let content: Content

    public init(
        isSpatial: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.isSpatial = isSpatial
        self.content = content()
    }

    public var body: some View {
        HStack(spacing: isSpatial ? 24 : 16) {
            content
        }
        .padding(.horizontal, isSpatial ? 32 : 20)
        .padding(.vertical, isSpatial ? 16 : 12)
        .background(
            RoundedRectangle(cornerRadius: isSpatial ? 24 : 16)
                .fill(iOS26Theme.voidBackground.opacity(0.95))
                .overlay(
                    RoundedRectangle(cornerRadius: isSpatial ? 24 : 16)
                        .stroke(iOS26Theme.acidAccent.opacity(0.15), lineWidth: 1)
                )
        )
        .shadow(color: .black.opacity(0.4), radius: isSpatial ? 20 : 12)
    }
}

#if DEBUG
struct SpatialToolbar_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 32) {
            SpatialToolbar(isSpatial: false) {
                ForEach(0..<5) { i in
                    VStack(spacing: 4) {
                        Image(systemName: "circle.fill")
                            .font(.system(size: 20))
                        Text("Tool \(i)")
                            .font(.system(size: 7, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(i == 0 ? iOS26Theme.acidAccent : iOS26Theme.textSecondary)
                }
            }

            SpatialToolbar(isSpatial: true) {
                ForEach(0..<5) { i in
                    VStack(spacing: 4) {
                        Image(systemName: "circle.fill")
                            .font(.system(size: 24))
                        Text("Tool \(i)")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(i == 0 ? iOS26Theme.acidAccent : iOS26Theme.textSecondary)
                }
            }
        }
        .padding(40)
        .background(iOS26Theme.pureBlack)
        .previewLayout(.sizeThatFits)
    }
}
#endif
