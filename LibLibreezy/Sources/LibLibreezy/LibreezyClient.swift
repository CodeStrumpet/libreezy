import Foundation
import Photos
@preconcurrency import AVFoundation

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// The main client for interacting with the Photo Library via Libreezy.
///
/// `LibreezyClient` orchestrates access to assets, collections, and library changes.
/// usage:
/// ```swift
/// let client = LibreezyClient()
/// let assets = try await client.fetchAssets()
/// ```
@MainActor
public final class LibreezyClient {
    private let authManager = LibreezyAuthorizationManager()
    private let assetFetch = AssetFetch()
    private let imageAccess = ImageAccess()
    private let videoAccess = VideoAccess()
    private let observer = PhotoLibraryObserver()
    
    /// Creates a new client instance.
    public init() {}

    public var changes: AsyncStream<LibreezyLibraryChange> {
        return observer.changes
    }
    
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
        filter: LibreezyMediaType? = nil,
        pageSize: Int = 0
    ) async throws -> [LibreezyAsset] {
        // We check auth first? Or just let fetch fail/return empty?
        // Photos framework returns empty if not authorized.
        let phMediaType = filter.flatMap { mapToPHMediaType($0) }
        return assetFetch.fetchAssets(query: query, mediaType: phMediaType, limit: pageSize)
    }
    
    public func fetchLazyAssets(
        query: PHFetchOptions? = nil,
        filter: LibreezyMediaType? = nil
    ) async throws -> LazyAssetCollection {
        let phMediaType = filter.flatMap { mapToPHMediaType($0) }
        let result = assetFetch.fetchAssetsResult(query: query, mediaType: phMediaType, limit: 0)
        return LazyAssetCollection(fetchResult: result)
    }
    
    private func mapToPHMediaType(_ type: LibreezyMediaType) -> PHAssetMediaType? {
        switch type {
        case .image: return .image
        case .video: return .video
        case .audio: return .audio
        case .unknown: return .unknown
        }
    }
    
    public func fetchAssets(localIdentifiers: [String]) async throws -> [LibreezyAsset] {
        return assetFetch.fetchAssets(localIdentifiers: localIdentifiers)
    }

    public func fetchLazyAssets(localIdentifiers: [String]) async throws -> LazyAssetCollection {
        let result = assetFetch.fetchAssetsResult(localIdentifiers: localIdentifiers)
        return LazyAssetCollection(fetchResult: result)
    }
    
    public func resolve(refs: [LibreezyAssetRef]) async throws -> [LibreezyAsset] {
        let ids = refs.map(\.id)
        return assetFetch.fetchAssets(withLocalIdentifiers: ids)
    }
    
    public func fetchSmartAlbums() async throws -> [LibreezyCollection] {
        return assetFetch.fetchCollections(type: .smartAlbum, subtype: .albumRegular)
    }
    
    public func fetchUserAlbums() async throws -> [LibreezyCollection] {
        return assetFetch.fetchCollections(type: .album, subtype: .albumRegular)
    }
    
    public func fetchAssets(in collection: LibreezyCollection, filter: LibreezyMediaType? = nil) async throws -> [LibreezyAsset] {
        let phMediaType = filter.flatMap { mapToPHMediaType($0) }
        return assetFetch.fetchAssets(in: collection, mediaType: phMediaType)
    }

    public func fetchLazyAssets(in collection: LibreezyCollection, filter: LibreezyMediaType? = nil) async throws -> LazyAssetCollection {
        let phMediaType = filter.flatMap { mapToPHMediaType($0) }
        let result = assetFetch.fetchAssetsResult(in: collection, mediaType: phMediaType)
        return LazyAssetCollection(fetchResult: result)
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
        case .audio, .unknown:
             throw NSError(domain: "Libreezy", code: -8, userInfo: [NSLocalizedDescriptionKey: "Unsupported media type: \(asset.ref.mediaType)"])
        @unknown default:
             throw NSError(domain: "Libreezy", code: -8, userInfo: [NSLocalizedDescriptionKey: "Unsupported media type"])
        }
    }
    
    nonisolated public func fetchExtendedMetadata(for asset: LibreezyAsset) async throws -> LibreezyExtendedMetadata {
        // 1. Filename from resources (fastest)
        let resources = PHAssetResource.assetResources(for: asset.phAsset)
        let originalResource = resources.first { $0.type == .photo || $0.type == .video } ?? resources.first
        let filename = originalResource?.originalFilename ?? "Unknown"
        
        var fileSize: Int64 = 0
        var fps: Double? = nil
        var codec: String? = nil
        
        var iso: Int? = nil
        var shutterSpeed: Double? = nil
        var fNumber: Double? = nil
        var focalLength: Double? = nil
        
        switch asset.ref.mediaType {
        case .image:
             let (dataSize, uti, properties) = try await fetchImageMetadata(asset.phAsset)
             fileSize = dataSize
             codec = uti
            
            if let props = properties {
                if let exif = props["{Exif}"] as? [String: Any] {
                    if let isos = exif["ISOSpeedRatings"] as? [Int], let first = isos.first {
                        iso = first
                    } else if let isoVal = exif["ISOSpeedRatings"] as? Int {
                        // Sometimes it's a single value
                        iso = isoVal
                    }
                    
                    if let f = exif["FNumber"] as? Double {
                        fNumber = f
                    }
                    if let ss = exif["ExposureTime"] as? Double {
                         shutterSpeed = ss
                    }
                     if let fl = exif["FocalLength"] as? Double {
                        focalLength = fl
                    }
                }
            }
            
        case .video:
            let phOptions = PHVideoRequestOptions()
            phOptions.isNetworkAccessAllowed = true
            
            let avAsset = try await withCheckedThrowingContinuation { continuation in
                PHImageManager.default().requestAVAsset(forVideo: asset.phAsset, options: phOptions) { avAsset, _, info in
                    if let avAsset = avAsset {
                        continuation.resume(returning: avAsset)
                    } else {
                        continuation.resume(throwing: NSError(domain: "Libreezy", code: -99, userInfo: nil))
                    }
                }
            }
            
            // FPS
            if let track = avAsset.tracks(withMediaType: .video).first {
                fps = Double(track.nominalFrameRate)
            }
            
            // File Size
            if let urlAsset = avAsset as? AVURLAsset {
                if let attr = try? FileManager.default.attributesOfItem(atPath: urlAsset.url.path),
                   let size = attr[.size] as? Int64 {
                    fileSize = size
                }
            }
            // Codec
            codec = "Video" // Simplified for now
            
        default:
            break
        }
        
        return LibreezyExtendedMetadata(
            filename: filename,
            fileSize: fileSize,
            fps: fps,
            codec: codec,
            iso: iso,
            shutterSpeed: shutterSpeed,
            fNumber: fNumber,
            focalLength: focalLength
        )
    }
    
    // Helper for image metadata
    nonisolated private func fetchImageMetadata(_ phAsset: PHAsset) async throws -> (Int64, String?, [String: Any]?) {
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        return try await withCheckedThrowingContinuation { continuation in
            PHImageManager.default().requestImageDataAndOrientation(for: phAsset, options: options) { data, uti, orientation, info in
                let size = Int64(data?.count ?? 0)
                var properties: [String: Any]? = nil
                
                if let data = data, let source = CGImageSourceCreateWithData(data as CFData, nil) {
                    properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any]
                }
                
                continuation.resume(returning: (size, uti as String?, properties))
            }
        }
    }
}
