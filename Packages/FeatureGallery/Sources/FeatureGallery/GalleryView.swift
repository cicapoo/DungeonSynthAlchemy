import Observation
import Photos
import SwiftUI
import UIKit

private enum GalleryTheme {
  static let background = Color(red: 11/255, green: 11/255, blue: 12/255)
  static let topBar = Color(red: 18/255, green: 18/255, blue: 20/255)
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
  public var onImageSelected: (UIImage, Data?, Data?) -> Void
  
  // Prefetching for better scroll performance
  @State private var prefetchingManager: PHCachingImageManager?
  @State private var visibleAssetIdentifiers = Set<String>()

  public init(
    library: PhotoLibraryModel,
    matchedAssetID: Binding<String?>,
    namespace: Namespace.ID,
    onImageSelected: @escaping (UIImage, Data?, Data?) -> Void
  ) {
    self.library = library
    self.matchedAssetID = matchedAssetID
    self.namespace = namespace
    self.onImageSelected = onImageSelected
  }

  public var body: some View {
    VStack(spacing: 0) {
      galleryTopBar
      galleryGrid
    }
    .onAppear {
      library.requestAccess()
      // Prefetching disabled to reduce ImageIO framework errors on iOS 17+/18
      // setupPrefetching()
    }
  }
  
  private func setupPrefetching() {
    // Disabled: PHCachingImageManager causes excessive IIOLogTypeMismatch errors
    // on iOS 17+/18 due to ImageIO framework bugs
    // if prefetchingManager == nil {
    //   prefetchingManager = PHCachingImageManager()
    // }
  }
  
  private func prefetchAssets(around index: Int, in assets: [PHAsset]) {
    // Disabled: Prefetching causes IIOLogTypeMismatch errors
    return
    
    guard let manager = prefetchingManager else { return }
    
    let prefetchRadius = 10
    let startIndex = max(0, index - prefetchRadius)
    let endIndex = min(assets.count - 1, index + prefetchRadius)
    
    guard startIndex <= endIndex else { return }
    
    let assetsToPrefetch = Array(assets[startIndex...endIndex])
    let targetSize = CGSize(width: 200, height: 200)
    
    let options = PHImageRequestOptions()
    options.deliveryMode = .opportunistic
    options.resizeMode = .fast
    options.isNetworkAccessAllowed = true
    options.isSynchronous = false
    
    manager.startCachingImages(
      for: assetsToPrefetch,
      targetSize: targetSize,
      contentMode: .aspectFill,
      options: options
    )
  }
  
  private func stopPrefetchingAssets(for assets: [PHAsset]) {
    guard let manager = prefetchingManager else { return }
    
    let targetSize = CGSize(width: 200, height: 200)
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

      Text("Recents")
        .font(.system(size: 12, weight: .medium))
        .foregroundColor(GalleryTheme.secondaryText)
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
          Text("No photos found.")
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(GalleryTheme.secondaryText)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
          ScrollView {
            let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 3)
            LazyVGrid(columns: columns, spacing: 2) {
              ForEach(Array(library.assets.enumerated()), id: \.element.localIdentifier) { index, asset in
                Button {
                  let selectedID = asset.localIdentifier
                  withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                    matchedAssetID.wrappedValue = selectedID
                  }
                  library.requestFullImage(for: asset) { image, data, depthData in
                    guard let image = image else {
                      print("Failed to load full image for asset \(asset.localIdentifier)")
                      withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                        matchedAssetID.wrappedValue = nil
                      }
                      return
                    }
                    onImageSelected(image, data, depthData)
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
            library.refreshAssets()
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
}
