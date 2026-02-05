// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "ImageProcessing",
  platforms: [.iOS(.v17)],
  products: [
    .library(name: "ImageProcessing", targets: ["ImageProcessing"])
  ],
  targets: [
    .target(
      name: "ImageProcessing",
      resources: [
        .process("Shaders.metal"),
        .process("DepthProcessor.metal"),
        .process("ProceduralGenerator.metal"),
        .process("DungeonKernel.metal"),
        .process("ShadersV5.metal")
      ]
    ),
    .testTarget(
      name: "ImageProcessingTests",
      dependencies: ["ImageProcessing"]
    )
  ]
)
