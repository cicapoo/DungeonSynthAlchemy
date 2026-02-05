import AVFoundation
import Observation
import Photos
import SwiftUI
import UIKit

public enum PhotoLibraryError: LocalizedError {
  case accessDenied
  case accessRestricted
  case imageLoadingFailed(String)
  case imageProcessingFailed(String)
  case videoLoadingFailed(String)
  case assetNotFound(String)
  case networkError(String)

  public var errorDescription: String? {
    switch self {
    case .accessDenied:
      return "Photo library access was denied. Please enable access in Settings."
    case .accessRestricted:
      return "Photo library access is restricted on this device."
    case .imageLoadingFailed(let details):
      return "Failed to load image: \(details)"
    case .imageProcessingFailed(let details):
      return "Failed to process image: \(details)"
    case .videoLoadingFailed(let details):
      return "Failed to load video: \(details)"
    case .assetNotFound(let assetId):
      return "Photo not found: \(assetId)"
    case .networkError(let details):
      return "Network error while loading image: \(details)"
    }
  }
}

@MainActor
@Observable
public final class PhotoLibraryModel {
  public var assets: [PHAsset] = []
  public var authorizationStatus: PHAuthorizationStatus = .notDetermined
  public var isLoading = false
  public var isLoadingMore = false
  public var lastError: PhotoLibraryError?
  public var errorMessage: String?
  public var isMediaLoading = false
  public var mediaLoadingProgress: Double = 0
  public var mediaLoadingMessage: String?

  private let imageManager = PHCachingImageManager()
  private var allAssets: PHFetchResult<PHAsset>?
  private let initialBatchSize = 50  // Load 50 images initially for faster startup
  private let incrementalBatchSize = 30  // Load 30 images for subsequent batches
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
    options.progressHandler = { [weak self] progress, _, _, _ in
      Task { @MainActor in
        self?.isMediaLoading = true
        self?.mediaLoadingProgress = progress
        self?.mediaLoadingMessage = "Downloading photo..."
      }
    }

    isMediaLoading = true
    mediaLoadingProgress = 0
    mediaLoadingMessage = "Loading photo..."

    // Request image data directly for better error handling and control
    imageManager.requestImageDataAndOrientation(
      for: asset,
      options: options
    ) { [weak self] imageData, dataUTI, orientation, info in
      guard let self = self else { return }

      // Enhanced logging for debugging
      #if DEBUG
      print("[PhotoLibrary] Image data request for asset \(asset.localIdentifier):")
      print(" - Data size: \(imageData?.count ?? 0) bytes")
      print(" - UTI: \(dataUTI ?? "nil")")
      #endif

      let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
      let error = info?[PHImageErrorKey] as? Error
      let cancelled = info?[PHImageCancelledKey] as? Bool ?? false
      let isInCloud = (info?[PHImageResultIsInCloudKey] as? Bool) ?? false

      // Handle various error conditions
      if cancelled {
        print("[PhotoLibrary] Image request cancelled for asset \(asset.localIdentifier)")
        Task { @MainActor in
          self.isMediaLoading = false
        }
        return
      }

      if let error = error {
        let photoError = PhotoLibraryError.imageLoadingFailed(error.localizedDescription)
        print("[PhotoLibrary] Error loading image: \(error.localizedDescription)")
        Task { @MainActor in
          self.lastError = photoError
          self.errorMessage = photoError.localizedDescription
          self.isMediaLoading = false
          completion(nil, nil, nil)
        }
        return
      }

      // Handle iCloud photos that need download
      if isInCloud && imageData == nil {
        let photoError = PhotoLibraryError.networkError("Photo is stored in iCloud and needs to be downloaded")
        print("[PhotoLibrary] Photo in iCloud, needs download: \(asset.localIdentifier)")
        Task { @MainActor in
          self.lastError = photoError
          self.errorMessage = photoError.localizedDescription
          self.isMediaLoading = false
          completion(nil, nil, nil)
        }
        return
      }

      // Skip degraded version — wait for full-quality
      guard let imageData = imageData, !isDegraded else {
        if !isDegraded {
          print("[PhotoLibrary] No image data received for asset \(asset.localIdentifier)")
          Task { @MainActor in
            let photoError = PhotoLibraryError.imageLoadingFailed("No image data received")
            self.lastError = photoError
            self.errorMessage = photoError.localizedDescription
            self.isMediaLoading = false
            completion(nil, nil, nil)
          }
        }
        // Degraded images are expected during loading, don't treat as error
        return
      }

      // Construct UIImage from data with error handling
      var image: UIImage?
      do {
        guard let uiImage = UIImage(data: imageData) else {
          throw PhotoLibraryError.imageProcessingFailed("Invalid image data")
        }

        // Apply orientation if needed
        if orientation != .up {
          // Safely convert CGImagePropertyOrientation to UIImage.Orientation
          guard let cgImage = uiImage.cgImage,
                let uiOrientation = UIImage.Orientation(rawValue: Int(orientation.rawValue)) else {
            throw PhotoLibraryError.imageProcessingFailed("Invalid image orientation")
          }
          image = UIImage(cgImage: cgImage, scale: uiImage.scale, orientation: uiOrientation)
        } else {
          image = uiImage
        }
      } catch let processingError as PhotoLibraryError {
        print("[PhotoLibrary] Image processing error: \(processingError.localizedDescription)")
        Task { @MainActor in
          self.lastError = processingError
          self.errorMessage = processingError.localizedDescription
          completion(nil, nil, nil)
        }
        return
      } catch {
        let photoError = PhotoLibraryError.imageProcessingFailed(error.localizedDescription)
        print("[PhotoLibrary] Unexpected error processing image: \(error.localizedDescription)")
        Task { @MainActor in
          self.lastError = photoError
          self.errorMessage = photoError.localizedDescription
          completion(nil, nil, nil)
        }
        return
      }

      // Clear any previous errors on success
      Task { @MainActor in
        self.lastError = nil
        self.errorMessage = nil
      }

      // Full-quality image arrived
      let depthData = PhotoLibraryModel.extractDepthData(from: imageData)

      Task { @MainActor in
        self.isMediaLoading = false
        self.mediaLoadingProgress = 1.0
        completion(image, imageData, depthData)
      }
    }
  }

  public func requestVideoAsset(
    for asset: PHAsset,
    completion: @escaping @MainActor (AVAsset?, UIImage?) -> Void
  ) {
    let options = PHVideoRequestOptions()
    options.deliveryMode = .fastFormat
    options.isNetworkAccessAllowed = true
    options.version = .current
    options.progressHandler = { [weak self] progress, _, _, _ in
      Task { @MainActor in
        self?.isMediaLoading = true
        self?.mediaLoadingProgress = progress
        self?.mediaLoadingMessage = "Downloading video..."
      }
    }

    isMediaLoading = true
    mediaLoadingProgress = 0
    mediaLoadingMessage = "Loading video..."

    imageManager.requestAVAsset(forVideo: asset, options: options) { [weak self] avAsset, _, info in
      guard let self else { return }

      let cancelled = info?[PHImageCancelledKey] as? Bool ?? false
      let error = info?[PHImageErrorKey] as? Error
      let isInCloud = info?[PHImageResultIsInCloudKey] as? Bool ?? false

      if cancelled {
        print("[PhotoLibrary] Video request cancelled for asset \(asset.localIdentifier)")
        Task { @MainActor in
          self.isMediaLoading = false
        }
        return
      }

      if let error = error {
        let videoError = PhotoLibraryError.videoLoadingFailed(error.localizedDescription)
        print("[PhotoLibrary] Error loading video: \(error.localizedDescription)")
        Task { @MainActor in
          self.lastError = videoError
          self.errorMessage = videoError.localizedDescription
          self.isMediaLoading = false
          completion(nil, nil)
        }
        return
      }

      if isInCloud && avAsset == nil {
        let videoError = PhotoLibraryError.networkError("Video is stored in iCloud and needs to be downloaded")
        print("[PhotoLibrary] Video in iCloud, needs download: \(asset.localIdentifier)")
        Task { @MainActor in
          self.lastError = videoError
          self.errorMessage = videoError.localizedDescription
          self.isMediaLoading = false
          completion(nil, nil)
        }
        return
      }

      guard let avAsset else {
        let videoError = PhotoLibraryError.videoLoadingFailed("No AVAsset received")
        Task { @MainActor in
          self.lastError = videoError
          self.errorMessage = videoError.localizedDescription
          self.isMediaLoading = false
          completion(nil, nil)
        }
        return
      }

      Task { @MainActor in
        self.lastError = nil
        self.errorMessage = nil
      }

      // Generate a poster image for the editor preview (fast, single callback)
      let posterOptions = PHImageRequestOptions()
      posterOptions.deliveryMode = .fastFormat
      posterOptions.resizeMode = .fast
      posterOptions.isNetworkAccessAllowed = true
      posterOptions.isSynchronous = false

      let longestSide = max(asset.pixelWidth, asset.pixelHeight)
      let targetSide = CGFloat(min(512, max(256, longestSide / 4)))
      let targetSize = CGSize(width: targetSide, height: targetSide)
      var didComplete = false
      self.imageManager.requestImage(
        for: asset,
        targetSize: targetSize,
        contentMode: .aspectFill,
        options: posterOptions
      ) { image, info in
        let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
        if didComplete { return }
        if let image {
          didComplete = true
          Task { @MainActor in
            self.isMediaLoading = false
            self.mediaLoadingProgress = 1.0
            completion(avAsset, image)
          }
          return
        }
        if !isDegraded {
          didComplete = true
          Task { @MainActor in
            self.isMediaLoading = false
            completion(avAsset, nil)
          }
        }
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
      options.predicate = NSPredicate(
        format: "mediaType == %d || mediaType == %d",
        PHAssetMediaType.image.rawValue,
        PHAssetMediaType.video.rawValue
      )
      let result = PHAsset.fetchAssets(with: options)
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
    guard let allAssets = allAssets, loadedCount < allAssets.count else {
      // No more assets to load, ensure loading states are cleared
      Task { @MainActor in
        self.isLoading = false
        self.isLoadingMore = false
      }
      return
    }
    isLoadingMore = true
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      guard let self = self else { return }
      // Use larger batch for initial load, smaller for subsequent loads
      let batchSize = self.loadedCount == 0 ? self.initialBatchSize : self.incrementalBatchSize
      let endIndex = min(self.loadedCount + batchSize, allAssets.count)
      var newAssets: [PHAsset] = []
      newAssets.reserveCapacity(endIndex - self.loadedCount)
      for i in self.loadedCount..<endIndex {
        newAssets.append(allAssets[i])
      }
      Task { @MainActor in
        self.assets.append(contentsOf: newAssets)
        self.loadedCount = endIndex
        self.isLoadingMore = false
        // Set isLoading to false when we've loaded at least one batch or when all assets are loaded
        if self.isLoading && (self.loadedCount >= min(self.initialBatchSize, allAssets.count)) {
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
