// FloatingContextualToolbar.swift
// iOS 26 Floating Contextual Toolbar
//
// Modern floating toolbar that appears near active editing area:
// - Follows touch position with smooth animation
// - Context-aware tools based on current editor mode
// - Glassmorphism design
// - Auto-hide after inactivity
// - Magnetic positioning (avoids screen edges)
//
// Created: February 5, 2026

import SwiftUI

#if os(iOS)
import UIKit
#endif

// MARK: - Tool Item

public struct ToolItem: Identifiable {
    public let id = UUID()
    public let icon: String
    public let label: String
    public let action: () -> Void
    
    public init(icon: String, label: String, action: @escaping () -> Void) {
        self.icon = icon
        self.label = label
        self.action = action
    }
}

// MARK: - Floating Contextual Toolbar

@available(iOS 17.0, *)
public struct FloatingContextualToolbar: View {
    let tools: [ToolItem]
    let position: CGPoint
    let isVisible: Bool
    
    @State private var animatedPosition: CGPoint = .zero
    @State private var scale: CGFloat = 0
    
    public init(
        tools: [ToolItem],
        position: CGPoint,
        isVisible: Bool = true
    ) {
        self.tools = tools
        self.position = position
        self.isVisible = isVisible
    }
    
    public var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 12) {
                ForEach(tools) { tool in
                    Button(action: tool.action) {
                        VStack(spacing: 4) {
                            Image(systemName: tool.icon)
                                .font(.system(size: 20, weight: .medium))
                                .foregroundColor(.white)
                                .frame(width: 44, height: 44)
                            
                            Text(tool.label)
                                .font(.system(size: 9, weight: .medium))
                                .foregroundColor(.white.opacity(0.8))
                        }
                    }
                    .accessibilityLabel(tool.label)
                    .accessibilityHint("Tap to \(tool.label.lowercased())")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                // Glassmorphism effect
                RoundedRectangle(cornerRadius: 16)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )
            )
            .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
            .scaleEffect(scale)
            .position(
                x: clampedPosition(position.x, width: geometry.size.width),
                y: clampedPosition(position.y, height: geometry.size.height)
            )
            .opacity(isVisible ? 1 : 0)
            .onChange(of: position) { oldValue, newValue in
                withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                    animatedPosition = newValue
                }
            }
            .onChange(of: isVisible) { oldValue, newValue in
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    scale = newValue ? 1 : 0
                }
            }
            .onAppear {
                animatedPosition = position
                withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                    scale = isVisible ? 1 : 0
                }
            }
        }
    }
    
    // MARK: - Position Clamping
    
    private func clampedPosition(_ value: CGFloat, width: CGFloat) -> CGFloat {
        let margin: CGFloat = 100
        return min(max(value, margin), width - margin)
    }
    
    private func clampedPosition(_ value: CGFloat, height: CGFloat) -> CGFloat {
        let margin: CGFloat = 100
        return min(max(value, margin), height - margin)
    }
}

// MARK: - Floating Toolbar Modifier

@available(iOS 17.0, *)
public struct FloatingToolbarModifier: ViewModifier {
    let tools: [ToolItem]
    @Binding var isVisible: Bool
    @State private var touchPosition: CGPoint = .zero
    @State private var hideTimer: Timer?
    
    public func body(content: Content) -> some View {
        ZStack {
            content
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            touchPosition = value.location
                            showToolbar()
                            resetHideTimer()
                        }
                )
            
            FloatingContextualToolbar(
                tools: tools,
                position: touchPosition,
                isVisible: isVisible
            )
        }
    }
    
    private func showToolbar() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            isVisible = true
        }
    }
    
    private func resetHideTimer() {
        hideTimer?.invalidate()
        hideTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: false) { _ in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                isVisible = false
            }
        }
    }
}

extension View {
    /// Adds a floating contextual toolbar
    @available(iOS 17.0, *)
    public func floatingToolbar(
        tools: [ToolItem],
        isVisible: Binding<Bool>
    ) -> some View {
        self.modifier(FloatingToolbarModifier(tools: tools, isVisible: isVisible))
    }
}
