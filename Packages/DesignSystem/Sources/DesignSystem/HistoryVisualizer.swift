// HistoryVisualizer.swift
// iOS 26 Undo/Redo History Visualizer
//
// Visual timeline of editing history:
// - Horizontal scrolling timeline
// - Thumbnail previews of each state
// - Time-travel slider
// - Branch visualization for non-linear edits
// - Compact and expanded modes
//
// Created: February 5, 2026

import SwiftUI

#if os(iOS)
import UIKit
#endif

// MARK: - History State

public struct HistoryState: Identifiable, Equatable {
    public let id: UUID
    public let timestamp: Date
    public let thumbnail: UIImage?
    public let label: String
    
    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        thumbnail: UIImage? = nil,
        label: String
    ) {
        self.id = id
        self.timestamp = timestamp
        self.thumbnail = thumbnail
        self.label = label
    }
    
    public static func == (lhs: HistoryState, rhs: HistoryState) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - History Visualizer

@available(iOS 17.0, *)
public struct HistoryVisualizer: View {
    let states: [HistoryState]
    @Binding var currentIndex: Int
    let onSelectState: (Int) -> Void
    let isExpanded: Bool
    
    @State private var scrollOffset: CGFloat = 0
    @Namespace private var animation
    
    public init(
        states: [HistoryState],
        currentIndex: Binding<Int>,
        isExpanded: Bool = false,
        onSelectState: @escaping (Int) -> Void
    ) {
        self.states = states
        self._currentIndex = currentIndex
        self.isExpanded = isExpanded
        self.onSelectState = onSelectState
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            if isExpanded {
                expandedView
            } else {
                compactView
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.ultraThinMaterial)
        )
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isExpanded)
    }
    
    // MARK: - Compact View
    
    private var compactView: some View {
        HStack(spacing: 16) {
            // Undo button
            Button {
                if currentIndex > 0 {
                    navigateToState(currentIndex - 1)
                }
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(currentIndex > 0 ? .white : .gray)
                    .frame(width: 40, height: 40)
            }
            .disabled(currentIndex == 0)
            .accessibilityLabel("Undo")
            .accessibilityHint("Go back to previous state")
            
            // Current state indicator
            VStack(spacing: 2) {
                if let current = states[safe: currentIndex] {
                    Text(current.label)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white)
                    Text("\(currentIndex + 1)/\(states.count)")
                        .font(.system(size: 9, weight: .regular))
                        .foregroundColor(.white.opacity(0.6))
                }
            }
            .frame(maxWidth: .infinity)
            
            // Redo button
            Button {
                if currentIndex < states.count - 1 {
                    navigateToState(currentIndex + 1)
                }
            } label: {
                Image(systemName: "arrow.uturn.forward")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(currentIndex < states.count - 1 ? .white : .gray)
                    .frame(width: 40, height: 40)
            }
            .disabled(currentIndex >= states.count - 1)
            .accessibilityLabel("Redo")
            .accessibilityHint("Go forward to next state")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
    
    // MARK: - Expanded View
    
    private var expandedView: some View {
        VStack(spacing: 12) {
            // Timeline header
            HStack {
                Text("Edit History")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                Spacer()
                Text("\(currentIndex + 1) of \(states.count)")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(.white.opacity(0.6))
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            
            // Timeline scroll view
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(Array(states.enumerated()), id: \.element.id) { index, state in
                            stateCell(state: state, index: index, isCurrent: index == currentIndex)
                                .id(state.id)
                                .onTapGesture {
                                    navigateToState(index)
                                }
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .frame(height: 100)
                .onChange(of: currentIndex) { _, newIndex in
                    if let state = states[safe: newIndex] {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            proxy.scrollTo(state.id, anchor: .center)
                        }
                    }
                }
            }
            
            // Quick navigation buttons
            HStack(spacing: 12) {
                Button("First") {
                    navigateToState(0)
                }
                .buttonStyle(CompactHistoryButton())
                .disabled(currentIndex == 0)
                
                Spacer()
                
                Button("Latest") {
                    navigateToState(states.count - 1)
                }
                .buttonStyle(CompactHistoryButton())
                .disabled(currentIndex == states.count - 1)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }
    
    // MARK: - State Cell
    
    @ViewBuilder
    private func stateCell(state: HistoryState, index: Int, isCurrent: Bool) -> some View {
        VStack(spacing: 6) {
            // Thumbnail
            Group {
                if let thumbnail = state.thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    Rectangle()
                        .fill(Color.gray.opacity(0.3))
                }
            }
            .frame(width: 60, height: 60)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isCurrent ? Color.green : Color.white.opacity(0.3), lineWidth: isCurrent ? 3 : 1)
            )
            .shadow(color: isCurrent ? .green.opacity(0.5) : .clear, radius: 8)
            
            // Label
            Text(state.label)
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(isCurrent ? .green : .white.opacity(0.8))
                .lineLimit(1)
        }
        .scaleEffect(isCurrent ? 1.1 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isCurrent)
    }
    
    // MARK: - Navigation
    
    private func navigateToState(_ index: Int) {
        guard index >= 0 && index < states.count else { return }
        
        #if os(iOS)
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
        #endif
        
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            currentIndex = index
        }
        onSelectState(index)
    }
}

// MARK: - Compact History Button Style

struct CompactHistoryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.white.opacity(configuration.isPressed ? 0.2 : 0.1))
            )
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Safe Array Access

extension Array {
    subscript(safe index: Int) -> Element? {
        return indices.contains(index) ? self[index] : nil
    }
}
