import Foundation
import Photos

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

@MainActor
public final class LibreezyClient {
    private let authManager = LibreezyAuthorizationManager()
    private let assetFetch = AssetFetch()
    private let imageAccess = ImageAccess()
    private let videoAccess = VideoAccess()
    
    public init() {}
    
    // MARK: - Authorization
    
    public var authorizationStatus: LibreezyAuthorizationStatus {
        return authManager.status
    }
    
    public func requestAuthorization(preferLimited: Bool = true) async -> LibreezyAuthorizationStatus {
        return await authManager.requestAuthorization(preferLimited: preferLimited)
    }
    
    public func presentLimitedLibraryPicker(from viewController: PlatformViewController) {
        LimitedLibraryUX.presentLimitedLibraryPicker(from: viewController)
    }
    
    public func openPhotosPrivacySettings() {
        #if os(iOS)
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        Task { @MainActor in
            UIApplication.shared.open(url)
        }
        #elseif os(macOS)
        // On macOS, open System Settings -> Privacy & Security
        // There isn't a direct URL string const like UIApplication.openSettingsURLString that always maps cleanly,
        // but we can try opening the preference pane.
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Photos") {
            NSWorkspace.shared.open(url)
        }
        #endif
    }
    
    // MARK: - Asset Fetching
    
    public func fetchAssets(
        query: PHFetchOptions? = nil,
        pageSize: Int = 0
    ) async throws -> [LibreezyAsset] {
        // We check auth first? Or just let fetch fail/return empty?
        // Photos framework returns empty if not authorized.
        return assetFetch.fetchAssets(query: query, limit: pageSize)
    }
    
    public func fetchAssets(localIdentifiers: [String]) async throws -> [LibreezyAsset] {
        return assetFetch.fetchAssets(withLocalIdentifiers: localIdentifiers)
    }
    
    public func resolve(refs: [LibreezyAssetRef]) async throws -> [LibreezyAsset] {
        let ids = refs.map(\.id)
        return assetFetch.fetchAssets(withLocalIdentifiers: ids)
    }
    
    // MARK: - Read Access
    
    public func readImage(
        asset: LibreezyAsset,
        targetSize: CGSize,
        options: LibreezyReadOptions = LibreezyReadOptions()
    ) async throws -> LibreezyImageResult {
        return try await imageAccess.readImage(asset: asset, targetSize: targetSize, options: options)
    }
    
    public func readOriginalImage(
        asset: LibreezyAsset,
        options: LibreezyReadOptions = LibreezyReadOptions()
    ) async throws -> LibreezyImageResult {
        return try await imageAccess.readOriginalImage(asset: asset, options: options)
    }
    
    public func openVideoAccess(
        asset: LibreezyAsset,
        options: LibreezyReadOptions = LibreezyReadOptions()
    ) async throws -> LibreezyVideoAccess {
        return try await videoAccess.openVideoAccess(asset: asset, options: options)
    }
    
    public func stageAsset(asset: LibreezyAsset) async throws -> URL {
        switch asset.ref.mediaType {
        case .image:
            return try await imageAccess.stageImage(asset: asset)
        case .video:
            return try await videoAccess.stageVideo(asset: asset)
        @unknown default:
             throw NSError(domain: "Libreezy", code: -8, userInfo: [NSLocalizedDescriptionKey: "Unsupported media type"])
        }
    }
}
