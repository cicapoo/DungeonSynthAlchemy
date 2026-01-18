import Observation
import Photos
import SwiftUI
import UIKit

@MainActor
@Observable
public final class PhotoLibraryModel {
  public var assets: [PHAsset] = []
  public var authorizationStatus: PHAuthorizationStatus = .notDetermined
  public var isLoading = false
  public var isLoadingMore = false

  private let imageManager = PHCachingImageManager()
  private var allAssets: PHFetchResult<PHAsset>?
  private let batchSize = 20  // Load 20 images at a time for better performance
  private var loadedCount = 0

  public var isAuthorized: Bool {
    authorizationStatus == .authorized || authorizationStatus == .limited
  }

  public init() {}

  public func requestAccess() {
    print("[PhotoLibrary] requestAccess called")
    let status: PHAuthorizationStatus
    if #available(iOS 14, *) {
      status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    } else {
      status = PHPhotoLibrary.authorizationStatus()
    }
    print("[PhotoLibrary] Current authorization status: \(status.rawValue)")
    authorizationStatus = status
    
    switch status {
    case .authorized, .limited:
      print("[PhotoLibrary] Access authorized/limited - fetching assets")
      fetchAssets()
    case .notDetermined:
      print("[PhotoLibrary] Access not determined - requesting authorization")
      if #available(iOS 14, *) {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] newStatus in
          print("[PhotoLibrary] Authorization response: \(newStatus.rawValue)")
          Task { @MainActor in
            guard let self else { return }
            self.authorizationStatus = newStatus
            if newStatus == .authorized || newStatus == .limited {
              print("[PhotoLibrary] Authorization granted - fetching assets")
              self.fetchAssets()
            } else {
              print("[PhotoLibrary] Authorization denied")
            }
          }
        }
      } else {
        PHPhotoLibrary.requestAuthorization { [weak self] newStatus in
          print("[PhotoLibrary] Authorization response (iOS <14): \(newStatus.rawValue)")
          Task { @MainActor in
            guard let self else { return }
            self.authorizationStatus = newStatus
            if newStatus == .authorized {
              print("[PhotoLibrary] Authorization granted - fetching assets")
              self.fetchAssets()
            } else {
              print("[PhotoLibrary] Authorization denied")
            }
          }
        }
      }
    case .denied:
      print("[PhotoLibrary] Access denied by user")
    case .restricted:
      print("[PhotoLibrary] Access restricted")
    @unknown default:
      print("[PhotoLibrary] Unknown authorization status")
    }
  }

  // NOTE: IIOLogTypeMismatch and CGImageSourceCreateImageAtIndex errors in console
  // are known iOS 17+/18 ImageIO framework bugs when using PHImageManager.
  // These are system-level errors that don't affect app functionality.

  public func requestThumbnail(
    for asset: PHAsset,
    targetSize: CGSize,
    completion: @escaping @MainActor (UIImage?) -> Void
  ) {
    let options = PHImageRequestOptions()
    // Use opportunistic: delivers fast low-quality first, then upgrades to high-quality
    options.deliveryMode = .opportunistic
    options.resizeMode = .exact  // Exact size for sharp thumbnails
    options.isNetworkAccessAllowed = true
    options.isSynchronous = false

    // targetSize already includes scale from caller (AssetThumbnailView)
    // Minimum size of 300x300 for crisp thumbnails on 3-column grid
    let minSize: CGFloat = 300
    let finalSize = CGSize(
      width: max(targetSize.width, minSize),
      height: max(targetSize.height, minSize)
    )

    imageManager.requestImage(
      for: asset,
      targetSize: finalSize,
      contentMode: .aspectFill,
      options: options
    ) { image, info in
      // With opportunistic mode, this callback may be called multiple times:
      // 1. First with degraded (low-quality) image
      // 2. Then with full-quality image
      // We update the UI for each call so user sees progressive loading
      Task { await completion(image) }
    }
  }

  public func requestFullImage(for asset: PHAsset, completion: @escaping @MainActor (UIImage?, Data?, Data?) -> Void) {
    let options = PHImageRequestOptions()
    options.deliveryMode = .highQualityFormat
    options.isNetworkAccessAllowed = true
    options.version = .current  // Use .current instead of .original for better compatibility
    options.isSynchronous = false

    // Request image data directly for better error handling and control
    imageManager.requestImageDataAndOrientation(
      for: asset,
      options: options
    ) { imageData, dataUTI, orientation, info in
      // Reduced logging to minimize console noise
      #if DEBUG
      print("[PhotoLibrary] Image data request for asset \(asset.localIdentifier):")
      print(" - Data size: \(imageData?.count ?? 0) bytes")
      #endif

      let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
      let error = info?[PHImageErrorKey] as? Error
      let cancelled = info?[PHImageCancelledKey] as? Bool ?? false

      if let error = error {
        print("[PhotoLibrary] Error loading image: \(error.localizedDescription)")
      }
      if cancelled {
        // Silently return on cancellation
        return
      }

      // Skip degraded version — wait for full-quality
      guard let imageData = imageData, !isDegraded else {
        // Degraded images are expected, no need to log
        return
      }

      // Construct UIImage from data
      var image: UIImage?
      if let uiImage = UIImage(data: imageData) {
        // Apply orientation if needed
        if orientation != .up {
          // Convert CGImagePropertyOrientation to UIImage.Orientation
          let uiOrientation = UIImage.Orientation(rawValue: Int(orientation.rawValue))!
          image = UIImage(cgImage: uiImage.cgImage!, scale: uiImage.scale, orientation: uiOrientation)
        } else {
          image = uiImage
        }
      } else {
        print("[PhotoLibrary] Failed to create UIImage from data")
        Task { @MainActor in
          completion(nil, nil, nil)
        }
        return
      }

      // Full-quality arrived
      let depthData = PhotoLibraryModel.extractDepthData(from: imageData)

      Task { @MainActor in
        completion(image, imageData, depthData)
      }
    }
  }

  private static func extractDepthData(from imageData: Data) -> Data? {
    // iOS 18+ has framework issues with CGImageSourceCopyAuxiliaryDataInfoAtIndex
    // causing repeated CFDictionary/CFNull errors in ImageIO.
    // Since depth data is not critical for gallery functionality,
    // we disable extraction entirely to eliminate framework noise and improve performance.
    // Return nil to indicate no depth data available.
    return nil
  }

  private func fetchAssets() {
    print("[PhotoLibrary] Fetching assets with status: \(authorizationStatus.rawValue)")
    isLoading = true
    do {
      let options = PHFetchOptions()
      options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
      let result = PHAsset.fetchAssets(with: .image, options: options)
      print("[PhotoLibrary] Found \(result.count) total assets")
      allAssets = result
      loadedCount = 0
      loadMoreAssets()
    } catch {
      print("[PhotoLibrary] Error fetching assets: \(error)")
      isLoading = false
    }
  }

  public func loadMoreAssets() {
    guard let allAssets = allAssets, loadedCount < allAssets.count else { return }
    isLoadingMore = true
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      guard let self = self else { return }
      let endIndex = min(self.loadedCount + self.batchSize, allAssets.count)
      var newAssets: [PHAsset] = []
      newAssets.reserveCapacity(endIndex - self.loadedCount)
      for i in self.loadedCount..<endIndex {
        newAssets.append(allAssets[i])
      }
      Task { @MainActor in
        self.assets.append(contentsOf: newAssets)
        self.loadedCount = endIndex
        self.isLoadingMore = false
        if self.isLoading && self.loadedCount >= self.batchSize {
          self.isLoading = false
        }
      }
    }
  }
  
  /// Refresh the photo library (pull-to-refresh support)
  public func refreshAssets() {
    assets = []
    loadedCount = 0
    allAssets = nil
    fetchAssets()
  }
}
