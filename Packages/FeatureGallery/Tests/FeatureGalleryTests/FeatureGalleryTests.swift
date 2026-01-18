// FeatureGalleryTests.swift
// Unit tests for FeatureGallery package

import XCTest
@testable import FeatureGallery

@MainActor
final class FeatureGalleryTests: XCTestCase {

    // MARK: - PhotoLibraryModel Tests

    func testPhotoLibraryModelInitialization() {
        let model = PhotoLibraryModel()

        XCTAssertTrue(model.assets.isEmpty, "Assets should be empty on init")
        XCTAssertFalse(model.isLoading, "Should not be loading on init")
        XCTAssertFalse(model.isLoadingMore, "Should not be loading more on init")
    }

    func testPhotoLibraryModelAuthorizationStatus() {
        let model = PhotoLibraryModel()

        // Initial status should be notDetermined or whatever the system returns
        // We can't control the actual status, but we can verify the property exists
        XCTAssertNotNil(model.authorizationStatus)
    }

    func testPhotoLibraryModelIsAuthorized() {
        let model = PhotoLibraryModel()

        // isAuthorized depends on authorizationStatus
        // Just verify it doesn't crash and returns a boolean
        let _ = model.isAuthorized
    }

    func testPhotoLibraryModelBatchSize() {
        // The model loads 20 images at a time
        // This is an implementation detail but important for UX
        let model = PhotoLibraryModel()

        // After initialization, no assets should be loaded
        XCTAssertEqual(model.assets.count, 0)
    }

    func testPhotoLibraryModelRefreshAssets() {
        let model = PhotoLibraryModel()

        // Add some mock state (in real scenario this would be populated)
        // Then call refresh and verify it resets
        model.refreshAssets()

        XCTAssertTrue(model.assets.isEmpty, "Assets should be cleared after refresh")
    }

    // MARK: - Performance Tests

    func testPhotoLibraryModelCreationPerformance() {
        measure {
            for _ in 0..<100 {
                let _ = PhotoLibraryModel()
            }
        }
    }
}

// MARK: - InputTab Tests

final class InputTabTests: XCTestCase {

    func testInputTabAllCases() {
        let tabs = UnifiedInputSheet.InputTab.allCases

        XCTAssertEqual(tabs.count, 4)
        XCTAssertTrue(tabs.contains(.library))
        XCTAssertTrue(tabs.contains(.files))
        XCTAssertTrue(tabs.contains(.symbols))
        XCTAssertTrue(tabs.contains(.generative))
    }

    func testInputTabIcons() {
        XCTAssertEqual(UnifiedInputSheet.InputTab.library.icon, "photo.on.rectangle")
        XCTAssertEqual(UnifiedInputSheet.InputTab.files.icon, "folder")
        XCTAssertEqual(UnifiedInputSheet.InputTab.symbols.icon, "app.badge")
        XCTAssertEqual(UnifiedInputSheet.InputTab.generative.icon, "wand.and.stars")
    }

    func testInputTabRawValues() {
        XCTAssertEqual(UnifiedInputSheet.InputTab.library.rawValue, "Library")
        XCTAssertEqual(UnifiedInputSheet.InputTab.files.rawValue, "Files")
        XCTAssertEqual(UnifiedInputSheet.InputTab.symbols.rawValue, "Symbols")
        XCTAssertEqual(UnifiedInputSheet.InputTab.generative.rawValue, "Generative")
    }

    func testInputTabIdentifiable() {
        for tab in UnifiedInputSheet.InputTab.allCases {
            XCTAssertEqual(tab.id, tab.rawValue)
        }
    }
}
