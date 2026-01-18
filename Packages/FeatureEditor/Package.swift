// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "FeatureEditor",
  platforms: [.iOS(.v17)],
  products: [
    .library(name: "FeatureEditor", targets: ["FeatureEditor"])
  ],
  dependencies: [
    .package(path: "../DesignSystem"),
    .package(path: "../ImageProcessing")
  ],
  targets: [
    .target(
      name: "FeatureEditor",
      dependencies: ["DesignSystem", "ImageProcessing"]
    )
  ]
)
