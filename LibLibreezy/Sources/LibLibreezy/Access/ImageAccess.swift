import Foundation
import Photos

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

@MainActor
public final class ImageAccess {
    public init() {}
    
    nonisolated public func readImage(
        asset: LibreezyAsset,
        targetSize: CGSize,
        options: LibreezyReadOptions
    ) async throws -> LibreezyImageResult {
        return try await requestImage(for: asset.phAsset, targetSize: targetSize, options: options)
    }
    
    nonisolated public func readOriginalImage(
        asset: LibreezyAsset,
        options: LibreezyReadOptions
    ) async throws -> LibreezyImageResult {
        return try await requestImage(for: asset.phAsset, targetSize: PHImageManagerMaximumSize, options: options)
    }
    
    nonisolated private func requestImage(
        for phAsset: PHAsset,
        targetSize: CGSize,
        options: LibreezyReadOptions
    ) async throws -> LibreezyImageResult {
        let phOptions = PHImageRequestOptions()
        phOptions.isNetworkAccessAllowed = options.networkAccessAllowed
        
        switch options.deliveryMode {
        case .fast:
            phOptions.deliveryMode = .fastFormat
            phOptions.isSynchronous = false
        case .highQuality:
            phOptions.deliveryMode = .highQualityFormat
            phOptions.isSynchronous = false
        }
        
        return try await withCheckedThrowingContinuation { continuation in
            PHImageManager.default().requestImage(
                for: phAsset,
                targetSize: targetSize,
                contentMode: .aspectFill,
                options: phOptions
            ) { image, info in
                // With .fastFormat or .highQualityFormat, we expect a single callback.
                // However, to be absolutely robust against unexpected multiple callbacks, 
                // we should technically guard this. But local state in closure is tricky without a lock.
                // Given the options, we trust PhotoKit contract.
                
                guard let image = image as? PlatformImage else {
                    let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                    // If we failed to get an image...
                    if let info = info, let error = info[PHImageErrorKey] as? Error {
                        continuation.resume(throwing: error)
                    } else {
                        // Sometimes we get nil image without error if it's not available in .fastFormat?
                        // Or cancelled.
                         continuation.resume(throwing: NSError(domain: "Libreezy", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to load image (nil result)"]))
                    }
                    return
                }
                
                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                continuation.resume(returning: LibreezyImageResult(image: image, info: info, isDegraded: isDegraded))
            }
        }
    }
    
    nonisolated public func stageImage(
        asset: LibreezyAsset
    ) async throws -> URL {
        let phOptions = PHImageRequestOptions()
        phOptions.isNetworkAccessAllowed = true
        phOptions.version = .current
        
        return try await withCheckedThrowingContinuation { continuation in
            PHImageManager.default().requestImageDataAndOrientation(for: asset.phAsset, options: phOptions) { data, dataUTI, orientation, info in
                guard let data = data else {
                     if let info = info, let error = info[PHImageErrorKey] as? Error {
                        continuation.resume(throwing: error)
                     } else {
                        continuation.resume(throwing: NSError(domain: "Libreezy", code: -3, userInfo: [NSLocalizedDescriptionKey: "Failed to load image data"]))
                     }
                     return
                }
                
                // Write to temp file
                do {
                    let tempDir = FileManager.default.temporaryDirectory
                    // Use original filename if possible, or UUID
                    var ext = "jpg"
                    if let uti = dataUTI as String? {
                        // Simple mapping
                        if uti.contains("png") { ext = "png" }
                        else if uti.contains("heic") { ext = "heic" }
                    }
                    
                    let filename = "\(UUID().uuidString).\(ext)"
                    let fileURL = tempDir.appendingPathComponent(filename)
                    try data.write(to: fileURL)
                    continuation.resume(returning: fileURL)
                } catch {
                     continuation.resume(throwing: error)
                }
            }
        }
    }
}
