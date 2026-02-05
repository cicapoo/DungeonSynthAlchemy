import AVFoundation
import Observation
import Photos
import SwiftUI
import UIKit
import UniformTypeIdentifiers

private enum GalleryTheme {
  static let background = Color(red: 11/255, green: 11/255, blue: 12/255)
  static let topBar = Color(red: 18/255, green: 18/255, blue: 20/255)
  static let panel = Color(red: 18/255, green: 18/255, blue: 20/255)
  static let separator = Color.white.opacity(0.08)
  static let primaryText = Color.white
  static let secondaryText = Color.white.opacity(0.6)
  static let accent = Color(red: 248/255, green: 194/255, blue: 84/255)
  static let accentFill = Color(red: 54/255, green: 43/255, blue: 22/255)
}

public struct GalleryView: View {
  @Bindable public var library: PhotoLibraryModel
  public var matchedAssetID: Binding<String?>
  public var namespace: Namespace.ID
  public var onMediaSelected: (MediaSelection) -> Void
  
  // Prefetching for better scroll performance
  @State private var prefetchingManager: PHCachingImageManager?
  @State private var visibleAssetIdentifiers = Set<String>()
  @State private var prefetchErrorCount = 0
  @State private var isPrefetchingEnabled = true
  @State private var showingDocumentPicker = false

  public init(
    library: PhotoLibraryModel,
    matchedAssetID: Binding<String?>,
    namespace: Namespace.ID,
    onMediaSelected: @escaping (MediaSelection) -> Void
  ) {
    self.library = library
    self.matchedAssetID = matchedAssetID
    self.namespace = namespace
    self.onMediaSelected = onMediaSelected
  }

  public var body: some View {
    VStack(spacing: 0) {
      galleryTopBar
      galleryGrid
    }
    .onAppear {
      library.requestAccess()
      setupPrefetching()
    }
    .sheet(isPresented: $showingDocumentPicker) {
      DocumentPicker { url in
        loadMediaFromFile(url: url)
      }
    }
  }

  private func setupPrefetching() {
    // Re-enable prefetching with improved error handling
    if prefetchingManager == nil && isPrefetchingEnabled {
      prefetchingManager = PHCachingImageManager()
      print("[GalleryView] Prefetching enabled")
    }
  }
  
  private func prefetchAssets(around index: Int, in assets: [PHAsset]) {
    // Re-enabled prefetching with error handling and adaptive behavior
    guard isPrefetchingEnabled, let manager = prefetchingManager else { return }

    // If we've had too many prefetch errors, disable prefetching
    if prefetchErrorCount > 10 {
      isPrefetchingEnabled = false
      print("[GalleryView] Prefetching disabled due to excessive errors (\(prefetchErrorCount))")
      return
    }

    let prefetchRadius = 8  // Reduced radius to minimize ImageIO issues
    let startIndex = max(0, index - prefetchRadius)
    let endIndex = min(assets.count - 1, index + prefetchRadius)

    guard startIndex <= endIndex else { return }

    let assetsToPrefetch = Array(assets[startIndex...endIndex])

    // Only prefetch if we haven't already prefetched these assets
    let newIdentifiers = Set(assetsToPrefetch.map { $0.localIdentifier })
    let alreadyVisible = newIdentifiers.isSubset(of: visibleAssetIdentifiers)

    if alreadyVisible {
      return  // Already prefetched these assets
    }

    visibleAssetIdentifiers.formUnion(newIdentifiers)

    let targetSize = CGSize(width: 300, height: 300)  // Larger size for better quality

    let options = PHImageRequestOptions()
    options.deliveryMode = .opportunistic
    options.resizeMode = .fast
    options.isNetworkAccessAllowed = true
    options.isSynchronous = false

    // Add error handling for prefetching
    do {
      manager.startCachingImages(
        for: assetsToPrefetch,
        targetSize: targetSize,
        contentMode: .aspectFill,
        options: options
      )
      print("[GalleryView] Prefetching \(assetsToPrefetch.count) assets around index \(index)")
    } catch {
      prefetchErrorCount += 1
      print("[GalleryView] Prefetching error: \(error.localizedDescription), count: \(prefetchErrorCount)")
    }
  }
  
  private func stopPrefetchingAssets(for assets: [PHAsset]) {
    guard let manager = prefetchingManager else { return }

    let targetSize = CGSize(width: 300, height: 300)  // Match the prefetch size
    let options = PHImageRequestOptions()
    options.deliveryMode = .opportunistic
    options.resizeMode = .fast

    manager.stopCachingImages(
      for: assets,
      targetSize: targetSize,
      contentMode: .aspectFill,
      options: options
    )
  }

  private func resetPrefetchingState() {
    // Clear prefetch cache and reset error counters
    if let manager = prefetchingManager {
      manager.stopCachingImagesForAllAssets()
    }
    visibleAssetIdentifiers.removeAll()
    prefetchErrorCount = 0
    isPrefetchingEnabled = true
    print("[GalleryView] Prefetching state reset")
  }

  private var galleryTopBar: some View {
    HStack {
      HStack(spacing: 6) {
        Text("Library")
          .font(.system(size: 16, weight: .semibold))
          .foregroundColor(GalleryTheme.primaryText)
        Image(systemName: "chevron.down")
          .font(.system(size: 11, weight: .semibold))
          .foregroundColor(GalleryTheme.secondaryText)
      }

      Spacer()

      HStack(spacing: 12) {
        Button {
          showingDocumentPicker = true
        } label: {
          Image(systemName: "folder")
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(GalleryTheme.secondaryText)
            .frame(width: 32, height: 32)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Import from Files")

        Text("Recents")
          .font(.system(size: 12, weight: .medium))
          .foregroundColor(GalleryTheme.secondaryText)
      }
    }
    .padding(.horizontal, 20)
    .padding(.top, 12)
    .padding(.bottom, 10)
    .background(GalleryTheme.topBar)
    .overlay(
      Rectangle()
        .fill(GalleryTheme.separator)
        .frame(height: 0.5),
      alignment: .bottom
    )
  }

  private var galleryGrid: some View {
    ZStack {
      GalleryTheme.background.edgesIgnoringSafeArea(.all)
    }
    .overlay {
      if library.isAuthorized {
        if library.isLoading {
          VStack(spacing: 12) {
            ProgressView()
              .progressViewStyle(CircularProgressViewStyle(tint: GalleryTheme.accent))
            Text("Loading Library...")
              .font(.system(size: 12, weight: .medium))
              .foregroundColor(GalleryTheme.secondaryText)
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if library.assets.isEmpty {
          VStack(spacing: 12) {
            if let errorMessage = library.errorMessage {
              Text("Unable to load library")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(GalleryTheme.primaryText)
              Text(errorMessage)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(GalleryTheme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
              Button("Try Again") {
                library.refreshAssets()
              }
              .font(.system(size: 14, weight: .medium))
              .foregroundColor(GalleryTheme.accent)
              .padding(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
              .background(GalleryTheme.accentFill.opacity(0.3))
              .clipShape(Capsule())
            } else {
              Text("No media found.")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(GalleryTheme.secondaryText)
            }
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
          ZStack {
            ScrollView {
              let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 3)
              LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Array(library.assets.enumerated()), id: \.offset) { index, asset in
                  Button {
                    let selectedID = asset.localIdentifier
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                      matchedAssetID.wrappedValue = selectedID
                    }
                    switch asset.mediaType {
                    case .image:
                      library.requestFullImage(for: asset) { image, data, depthData in
                        guard let image = image else {
                          print("Failed to load full image for asset \(asset.localIdentifier)")
                          withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                            matchedAssetID.wrappedValue = nil
                          }
                          return
                        }
                        onMediaSelected(.image(image, data, depthData))
                      }
                    case .video:
                      library.requestVideoAsset(for: asset) { avAsset, previewImage in
                        guard let avAsset else {
                          print("Failed to load video for asset \(asset.localIdentifier)")
                          withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                            matchedAssetID.wrappedValue = nil
                          }
                          return
                        }
                        onMediaSelected(.video(avAsset, previewImage))
                      }
                    default:
                      withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                        matchedAssetID.wrappedValue = nil
                      }
                    }
                  } label: {
                    AssetThumbnailView(
                      asset: asset,
                      library: library,
                      namespace: namespace,
                      matchedID: matchedAssetID.wrappedValue
                    )
                  }
                  .buttonStyle(.plain)
                  .onAppear {
                    // Prefetch nearby images for smoother scrolling
                    prefetchAssets(around: index, in: library.assets)
                    
                    // Load more assets when approaching the end (5 items before)
                    if index >= library.assets.count - 5 && !library.isLoadingMore {
                      library.loadMoreAssets()
                    }
                  }
                }
              }
              .padding(.horizontal, 2)
              .padding(.bottom, 12)
            }
            .refreshable {
              // Pull to refresh support
              resetPrefetchingState()
              library.refreshAssets()
            }

            if library.isMediaLoading {
              VStack(spacing: 12) {
                if library.mediaLoadingProgress > 0 {
                  ProgressView(value: library.mediaLoadingProgress)
                    .progressViewStyle(.linear)
                    .tint(GalleryTheme.accent)
                    .frame(width: 200)
                } else {
                  ProgressView()
                    .progressViewStyle(.circular)
                    .tint(GalleryTheme.secondaryText)
                }

                Text(library.mediaLoadingMessage ?? "Loading media...")
                  .font(.system(size: 12, weight: .medium))
                  .foregroundColor(GalleryTheme.secondaryText)
              }
              .padding(16)
              .background(GalleryTheme.panel)
              .clipShape(RoundedRectangle(cornerRadius: 12))
            }
          }
        }
      } else if library.authorizationStatus == .denied || library.authorizationStatus == .restricted {
        VStack(spacing: 12) {
          Text("Photo access needed to show your library.")
            .font(.system(size: 16, weight: .bold))
            .foregroundColor(GalleryTheme.primaryText)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
          Button("Open Settings") {
            if let url = URL(string: UIApplication.openSettingsURLString) {
              UIApplication.shared.open(url)
            }
          }
          .font(.system(size: 16, weight: .bold))
          .foregroundColor(GalleryTheme.accent)
          .padding(EdgeInsets(top: 10, leading: 20, bottom: 10, trailing: 20))
          .background(GalleryTheme.accentFill)
          .clipShape(Capsule())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        VStack(spacing: 12) {
          ProgressView()
            .progressViewStyle(CircularProgressViewStyle(tint: GalleryTheme.accent))
          Text("Loading Library...")
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(GalleryTheme.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
  }

  private func loadMediaFromFile(url: URL) {
    guard url.startAccessingSecurityScopedResource() else { return }
    defer { url.stopAccessingSecurityScopedResource() }

    let type = UTType(filenameExtension: url.pathExtension)
    if type?.conforms(to: .image) == true,
       let data = try? Data(contentsOf: url),
       let image = UIImage(data: data) {
      onMediaSelected(.image(image, data, nil))
      return
    }

    if type?.conforms(to: .movie) == true {
      let tempURL = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString)
        .appendingPathExtension(url.pathExtension.isEmpty ? "mov" : url.pathExtension)
      if (try? FileManager.default.copyItem(at: url, to: tempURL)) != nil {
        let asset = AVAsset(url: tempURL)
        let preview = generateVideoPreview(for: asset)
        onMediaSelected(.video(asset, preview))
      }
    }
  }

  private func generateVideoPreview(for asset: AVAsset) -> UIImage? {
    let generator = AVAssetImageGenerator(asset: asset)
    generator.appliesPreferredTrackTransform = true
    let time = CMTime(seconds: 0, preferredTimescale: 600)
    if let cgImage = try? generator.copyCGImage(at: time, actualTime: nil) {
      return UIImage(cgImage: cgImage)
    }
    return nil
  }
}

private struct DocumentPicker: UIViewControllerRepresentable {
  let onPick: (URL) -> Void

  func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.image, .movie])
    picker.delegate = context.coordinator
    picker.allowsMultipleSelection = false
    return picker
  }

  func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

  func makeCoordinator() -> Coordinator {
    Coordinator(onPick: onPick)
  }

  final class Coordinator: NSObject, UIDocumentPickerDelegate {
    let onPick: (URL) -> Void

    init(onPick: @escaping (URL) -> Void) {
      self.onPick = onPick
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
      guard let url = urls.first else { return }
      onPick(url)
    }
  }
}

private struct AssetThumbnailView: View {
  let asset: PHAsset
  let library: PhotoLibraryModel
  let namespace: Namespace.ID
  let matchedID: String?
  @State private var image: UIImage?

  var body: some View {
    GeometryReader { proxy in
      ZStack {
        if let image {
          let baseImage = Image(uiImage: image)
            .resizable()
            .scaledToFill()
          if matchedID == asset.localIdentifier {
            baseImage.matchedGeometryEffect(id: matchedID ?? "", in: namespace)
          } else {
            baseImage
          }
        } else {
          GalleryTheme.background.opacity(0.6)
        }

        if asset.mediaType == .video {
          VStack {
            Spacer()
            HStack {
              Image(systemName: "play.fill")
                .font(.system(size: 10, weight: .semibold))
              Text(Self.formatDuration(asset.duration))
                .font(.system(size: 10, weight: .semibold))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(Color.black.opacity(0.6))
            .clipShape(Capsule())
            .padding(6)
          }
        }
      }
      .onAppear {
        requestThumbnail(size: proxy.size)
      }
    }
    .aspectRatio(1, contentMode: .fit)
    .clipped()
  }

  private func requestThumbnail(size: CGSize) {
    let scale = UIScreen.main.scale
    let targetSize = CGSize(width: size.width * scale, height: size.height * scale)
    library.requestThumbnail(for: asset, targetSize: targetSize) { image in
      self.image = image
    }
  }

  private static func formatDuration(_ duration: TimeInterval) -> String {
    let totalSeconds = max(0, Int(duration.rounded()))
    let minutes = totalSeconds / 60
    let seconds = totalSeconds % 60
    return String(format: "%d:%02d", minutes, seconds)
  }
}
