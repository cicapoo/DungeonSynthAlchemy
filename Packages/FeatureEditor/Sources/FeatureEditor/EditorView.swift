import SwiftUI
import DesignSystem
import ImageProcessing

public struct EditorView: View {
    @Bindable var editorData: EditorDataModel
    @Bindable var uiState: EditorUIState

    public init(editorData: EditorDataModel, uiState: EditorUIState) {
        self.editorData = editorData
        self.uiState = uiState
    }

    public var body: some View {
        VStack {
            // Canvas
            GeometryReader { geometry in
                ZStack {
                    if let processedImage = editorData.processedImage {
                        Image(uiImage: processedImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .scaleEffect(uiState.scale)
                            .offset(x: uiState.canvasOffset.width, y: uiState.canvasOffset.height)
                            .gesture(DragGesture().onChanged { value in
                                uiState.handleDragGesture(value: value, geometry: geometry)
                            })
                    }
                }
                .ignoresSafeArea(.all)
            }

            // Toolbar
            ToolbarView(editorData: editorData, uiState: uiState)
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
        }
        .onAppear {
            uiState.setupGestures()
        }
        .onChange(of: uiState.orientation) { _ in
            uiState.resetCanvas()
        }
    }
}

struct EditorView_Previews: PreviewProvider {
    static var previews: some View {
        let editorData = EditorDataModel()
        let uiState = EditorUIState()
        return EditorView(editorData: editorData, uiState: uiState)
            .adaptiveBackground()
            .enhancedTheme()
            .previewDevice("iPhone 15 Pro")
    }
}