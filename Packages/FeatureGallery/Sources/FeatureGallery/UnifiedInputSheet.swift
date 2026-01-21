import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import ImageProcessing

/// Unified input sheet supporting multiple image sources (v3.1)
/// SAFETY: Outputs UIImage that feeds into existing EditorView, preserving v3.0 pipeline
public struct UnifiedInputSheet: View {
  public enum InputTab: String, CaseIterable, Identifiable {
    case library = "Library"
    case files = "Files"
    case symbols = "Symbols"
    case generative = "Generative"
    
    public var id: String { rawValue }
    
    var icon: String {
      switch self {
      case .library: return "photo.on.rectangle"
      case .files: return "folder"
      case .symbols: return "app.badge"
      case .generative: return "wand.and.stars"
      }
    }
  }
  
  @Environment(\.dismiss) private var dismiss
  @State private var selectedTab: InputTab = .library
  @State private var selectedPhotos: [PhotosPickerItem] = []
  @State private var showingDocumentPicker = false
  @State private var generationTime: Float = 0.0
  @State private var selectedSymbol: String?
  
  private let imageGenerator: ImageGenerator?
  private let onImageSelected: (UIImage, Data?) -> Void
  
  public init(onImageSelected: @escaping (UIImage, Data?) -> Void) {
    self.onImageSelected = onImageSelected
    self.imageGenerator = try? ImageGenerator()
  }
  
  public var body: some View {
    NavigationView {
      VStack(spacing: 0) {
        // Tab picker
        Picker("Input Source", selection: $selectedTab) {
          ForEach(InputTab.allCases) { tab in
            Label(tab.rawValue, systemImage: tab.icon)
              .tag(tab)
          }
        }
        .pickerStyle(.segmented)
        .padding()
        
        // Content area
        Group {
          switch selectedTab {
          case .library:
            libraryTabContent
          case .files:
            filesTabContent
          case .symbols:
            symbolsTabContent
          case .generative:
            generativeTabContent
          }
        }
      }
      .navigationTitle("Select Image")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") {
            dismiss()
          }
        }
      }
      .sheet(isPresented: $showingDocumentPicker) {
        DocumentPicker { url in
          loadImageFromFile(url: url)
        }
      }
    }
  }
  
  // MARK: - Library Tab
  
  private var libraryTabContent: some View {
    VStack {
      Button(action: {
        // Use system photo picker via UIApplication
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.delegate = PhotoPickerDelegate { image, data in
          onImageSelected(image, data)
          dismiss()
        }

        // Find the current view controller to present the picker
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootViewController = windowScene.windows.first?.rootViewController {
          rootViewController.present(picker, animated: true)
        }
      }) {
        Label("Select from Photo Library", systemImage: "photo.on.rectangle")
          .frame(maxWidth: .infinity)
          .padding()
          .background(Color.accentColor)
          .foregroundColor(.white)
          .cornerRadius(10)
      }
      .padding()

      Spacer()

      Text("Tap to browse your photo library")
        .font(.caption)
        .foregroundColor(.secondary)
    }
  }
  
  // MARK: - Files Tab
  
  private var filesTabContent: some View {
    VStack {
      Button {
        showingDocumentPicker = true
      } label: {
        Label("Browse Files", systemImage: "folder")
          .frame(maxWidth: .infinity)
          .padding()
          .background(Color.accentColor)
          .foregroundColor(.white)
          .cornerRadius(10)
      }
      .padding()
      
      Spacer()
      
      Text("Import images from Files app")
        .font(.caption)
        .foregroundColor(.secondary)
    }
  }
  
  // MARK: - Symbols Tab
  
  private var symbolsTabContent: some View {
    ScrollView {
      LazyVGrid(columns: [GridItem(.adaptive(minimum: 60), spacing: 16)], spacing: 16) {
        ForEach(sfSymbolsList, id: \.self) { symbolName in
          Button {
            generateSymbolImage(symbolName: symbolName)
          } label: {
            VStack {
              Image(systemName: symbolName)
                .font(.system(size: 32))
                .frame(width: 60, height: 60)
                .background(
                  RoundedRectangle(cornerRadius: 8)
                    .fill(selectedSymbol == symbolName ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.1))
                )
              
              Text(symbolName.split(separator: ".").first ?? "")
                .font(.caption2)
                .lineLimit(1)
            }
          }
          .foregroundColor(.primary)
        }
      }
      .padding()
    }
  }
  
  // MARK: - Generative Tab
  
  private var generativeTabContent: some View {
    ScrollView {
      VStack(spacing: 20) {
        if imageGenerator != nil {
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16)], spacing: 16) {
            ForEach(GenerativeSource.allCases) { source in
              GenerativePreviewCard(
                source: source,
                generator: imageGenerator!,
                time: generationTime
              ) { image in
                onImageSelected(image, nil)
                dismiss()
              }
            }
          }
          .padding()
          
          // Time slider for animation
          VStack(alignment: .leading) {
            Text("Animation Time: \(String(format: "%.1f", generationTime))s")
              .font(.caption)
              .foregroundColor(.secondary)
            
            Slider(value: $generationTime, in: 0...10, step: 0.1)
          }
          .padding()
        } else {
          Text("Metal not available on this device")
            .font(.caption)
            .foregroundColor(.red)
            .padding()
        }
      }
    }
  }
  
  // MARK: - Helper Functions
  
  private func loadPhotosPickerSelection(_ items: [PhotosPickerItem]) {
    guard let item = items.first else { return }
    
    Task {
      if let data = try? await item.loadTransferable(type: Data.self),
         let image = UIImage(data: data) {
        await MainActor.run {
          onImageSelected(image, data)
          dismiss()
        }
      }
    }
  }
  
  private func loadImageFromFile(url: URL) {
    guard url.startAccessingSecurityScopedResource() else { return }
    defer { url.stopAccessingSecurityScopedResource() }
    
    if let data = try? Data(contentsOf: url),
       let image = UIImage(data: data) {
      onImageSelected(image, data)
      dismiss()
    }
  }
  
  private func generateSymbolImage(symbolName: String) {
    selectedSymbol = symbolName
    
    let config = UIImage.SymbolConfiguration(pointSize: 300, weight: .regular)
    if let symbolImage = UIImage(systemName: symbolName, withConfiguration: config) {
      // Render symbol into bitmap context
      let renderer = UIGraphicsImageRenderer(size: CGSize(width: 512, height: 512))
      let image = renderer.image { context in
        UIColor.white.setFill()
        context.fill(CGRect(x: 0, y: 0, width: 512, height: 512))
        
        UIColor.black.setFill()
        let rect = CGRect(x: 106, y: 106, width: 300, height: 300)
        symbolImage.draw(in: rect)
      }
      
      onImageSelected(image, nil)
      dismiss()
    }
  }
  
  // SF Symbols list (curated selection)
  private var sfSymbolsList: [String] {
    [
      "star.fill", "heart.fill", "circle.fill", "square.fill", "triangle.fill",
      "diamond.fill", "hexagon.fill", "pentagon.fill", "seal.fill",
      "moon.stars.fill", "sun.max.fill", "cloud.fill", "snowflake",
      "flame.fill", "drop.fill", "leaf.fill", "sparkles",
      "bolt.fill", "tornado", "hurricane", "wind", "smoke.fill",
      "face.smiling", "face.dashed", "crown.fill", "shield.fill",
      "cross.fill", "xmark.seal.fill", "checkmark.seal.fill",
      "eye.fill", "hand.raised.fill", "brain.head.profile"
    ]
  }
}

// MARK: - Generative Preview Card

private struct GenerativePreviewCard: View {
  let source: GenerativeSource
  let generator: ImageGenerator
  let time: Float
  let onSelect: (UIImage) -> Void
  
  @State private var previewImage: UIImage?
  @State private var isGenerating = false
  
  var body: some View {
    Button {
      generateFullSize()
    } label: {
      VStack {
        ZStack {
          if let previewImage = previewImage {
            Image(uiImage: previewImage)
              .resizable()
              .aspectRatio(contentMode: .fill)
              .frame(width: 150, height: 150)
              .clipped()
              .cornerRadius(12)
          } else {
            RoundedRectangle(cornerRadius: 12)
              .fill(Color.secondary.opacity(0.2))
              .frame(width: 150, height: 150)
              .overlay(
                ProgressView()
              )
          }
        }
        
        Text(source.label)
          .font(.caption)
          .fontWeight(.semibold)
        
        Text(source.description)
          .font(.caption2)
          .foregroundColor(.secondary)
          .multilineTextAlignment(.center)
          .lineLimit(2)
      }
    }
    .foregroundColor(.primary)
    .task(id: time) {
      await generatePreview()
    }
  }
  
  private func generatePreview() async {
    guard !isGenerating else { return }
    isGenerating = true
    
    do {
      let image = try await generator.generateUIImage(
        source: source,
        size: CGSize(width: 300, height: 300),
        time: time
      )
      await MainActor.run {
        previewImage = image
        isGenerating = false
      }
    } catch {
      print("Failed to generate preview for \(source.rawValue): \(error)")
      isGenerating = false
    }
  }
  
  private func generateFullSize() {
    Task {
      do {
        let image = try await generator.generateUIImage(
          source: source,
          size: CGSize(width: 2048, height: 2048),
          time: time
        )
        await MainActor.run {
          onSelect(image)
        }
      } catch {
        print("Failed to generate full-size image: \(error)")
      }
    }
  }
}

// MARK: - Photo Picker Delegate

private class PhotoPickerDelegate: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
  let onImageSelected: (UIImage, Data?) -> Void

  init(onImageSelected: @escaping (UIImage, Data?) -> Void) {
    self.onImageSelected = onImageSelected
  }

  func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
    if let image = info[.originalImage] as? UIImage,
       let data = image.jpegData(compressionQuality: 1.0) {
      onImageSelected(image, data)
    }
    picker.dismiss(animated: true)
  }

  func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
    picker.dismiss(animated: true)
  }
}

// MARK: - Document Picker

private struct DocumentPicker: UIViewControllerRepresentable {
  let onPick: (URL) -> Void
  
  func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.image])
    picker.delegate = context.coordinator
    return picker
  }
  
  func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
  
  func makeCoordinator() -> Coordinator {
    Coordinator(onPick: onPick)
  }
  
  class Coordinator: NSObject, UIDocumentPickerDelegate {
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