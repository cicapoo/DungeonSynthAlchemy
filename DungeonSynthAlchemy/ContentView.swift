import SwiftUI
import SwiftData
import FeatureEditor
import FeatureGallery
import ImageProcessing

struct ContentView: View {
    // Единственный источник правды
    @State private var store = EditorStore()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \EditSession.updatedAt, order: .reverse) private var sessions: [EditSession]
    @State private var didRestoreSession = false

    // Галерея фото с пагинацией
    @State private var photoLibrary = PhotoLibraryModel()
    @State private var matchedAssetID: String?
    @Namespace private var galleryNamespace

    var body: some View {
        GeometryReader { geometry in
            let safeAreaInsets = geometry.safeAreaInsets
            
            ZStack {
                // Фон
                Color.black.ignoresSafeArea()

                if store.hasActiveMedia {
                // Если есть картинка — показываем редактор
                EditorMainView(store: store) {
                    // Действие при выходе (Cancel/Done)
                    // Сбрасываем состояние, чтобы вернуться к выбору
                    withAnimation {
                        store.resetAllSettings()
                        store.clearMedia()
                        matchedAssetID = nil
                    }
                }
                .transition(.opacity)
            } else {
                // Если картинки нет — показываем галерею с последними 20 фото и пагинацией
                GalleryView(
                    library: photoLibrary,
                    matchedAssetID: $matchedAssetID,
                    namespace: galleryNamespace
                ) { selection in
                    // Обработка выбранного медиа
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        switch selection {
                        case .image(let image, let data, _):
                            if let data = data {
                                store.loadImage(data: data)
                            } else {
                                store.loadImage(image)
                            }
                        case .video(let asset, let previewImage):
                            store.loadVideo(asset: asset, previewImage: previewImage)
                        }
                    }
                }
                .transition(.opacity)
            }
            }
            .animation(.easeInOut(duration: 0.3), value: store.hasActiveMedia)
            .padding(EdgeInsets(
                top: safeAreaInsets.top,
                leading: safeAreaInsets.leading,
                bottom: safeAreaInsets.bottom,
                trailing: safeAreaInsets.trailing
            ))
        }
        .onAppear {
            restoreLastSessionIfNeeded()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                persistSession()
            }
            store.handleScenePhase(phase)
        }
    }

    private func persistSession() {
        guard !store.isVideo else { return }
        guard store.sourceImagePreview != nil || store.sourceImageData != nil else { return }
        let imageData = store.sourceImageData ?? store.sourceImagePreview?.jpegData(compressionQuality: 0.92)
        let selectedTabRaw = store.selectedTab.rawValue
        let canvasOffset = store.canvasOffset
        let canvasScale = Double(store.canvasScale)

        if let existing = sessions.first {
            existing.update(
                from: store.settings,
                favorites: [],
                imageData: imageData,
                selectedTabRaw: selectedTabRaw,
                canvasScale: canvasScale,
                canvasOffsetX: Double(canvasOffset.width),
                canvasOffsetY: Double(canvasOffset.height)
            )
        } else {
            let session = EditSession(
                settings: store.settings,
                favorites: [],
                imageData: imageData,
                selectedTabRaw: selectedTabRaw,
                canvasScale: canvasScale,
                canvasOffsetX: Double(canvasOffset.width),
                canvasOffsetY: Double(canvasOffset.height)
            )
            modelContext.insert(session)
        }
        let result = Result { try modelContext.save() }
        if case .failure(let error) = result {
            print("[ContentView] Failed to save session: \(error)")
        }
    }

    private func restoreLastSessionIfNeeded() {
        guard !didRestoreSession else { return }
        didRestoreSession = true
        guard !store.hasActiveMedia,
              let session = sessions.first else {
            return
        }
        let settings = session.settings(palettes: defaultPalettes)
        let selectedTab = EditorTab(rawValue: session.selectedTabRaw) ?? .effects
        let canvasScale = CGFloat(session.canvasScale)
        let canvasOffset = CGSize(width: session.canvasOffsetX, height: session.canvasOffsetY)
        store.restoreState(
            settings: settings,
            imageData: session.imageData,
            selectedTab: selectedTab,
            canvasScale: canvasScale,
            canvasOffset: canvasOffset
        )
    }
}
