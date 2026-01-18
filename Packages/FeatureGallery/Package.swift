// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "FeatureGallery",
  platforms: [.iOS(.v17)],
  products: [
    .library(name: "FeatureGallery", targets: ["FeatureGallery"])
  ],
  dependencies: [
    .package(path: "../ImageProcessing")
  ],
  targets: [
    .target(
      name: "FeatureGallery",
      dependencies: ["ImageProcessing"]
    ),
    .testTarget(
      name: "FeatureGalleryTests",
      dependencies: ["FeatureGallery"]
    )
  ]
)
