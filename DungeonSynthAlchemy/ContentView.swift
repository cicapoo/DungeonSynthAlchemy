import SwiftUI
import FeatureEditor
import FeatureGallery

struct ContentView: View {
    // Единственный источник правды
    @State private var store = EditorStore()

    // Галерея фото с пагинацией
    @State private var photoLibrary = PhotoLibraryModel()
    @State private var matchedAssetID: String?
    @Namespace private var galleryNamespace

    var body: some View {
        ZStack {
            // Фон
            Color.black.ignoresSafeArea()

            if let _ = store.sourceImagePreview {
                // Если есть картинка — показываем редактор
                EditorMainView(store: store) {
                    // Действие при выходе (Cancel/Done)
                    // Сбрасываем состояние, чтобы вернуться к выбору
                    withAnimation {
                        store.resetAllSettings()
                        store.sourceImagePreview = nil
                        store.processedImage = nil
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
                ) { image, data, depthData in
                    // Обработка выбранного изображения
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        if let data = data {
                            store.loadImage(data: data)
                        } else {
                            store.loadImage(image)
                        }
                    }
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: store.sourceImagePreview != nil)
    }
}