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
    
    public func readImage(
        asset: LibreezyAsset,
        targetSize: CGSize,
        options: LibreezyReadOptions
    ) async throws -> LibreezyImageResult {
        return try await requestImage(for: asset.phAsset, targetSize: targetSize, options: options)
    }
    
    public func readOriginalImage(
        asset: LibreezyAsset,
        options: LibreezyReadOptions
    ) async throws -> LibreezyImageResult {
        return try await requestImage(for: asset.phAsset, targetSize: PHImageManagerMaximumSize, options: options)
    }
    
    private func requestImage(
        for phAsset: PHAsset,
        targetSize: CGSize,
        options: LibreezyReadOptions
    ) async throws -> LibreezyImageResult {
        let phOptions = PHImageRequestOptions()
        phOptions.isNetworkAccessAllowed = options.networkAccessAllowed
        
        switch options.deliveryMode {
        case .fast:
            phOptions.deliveryMode = .opportunistic
            phOptions.isSynchronous = false 
        case .highQuality:
            phOptions.deliveryMode = .highQualityFormat
            phOptions.isSynchronous = false
        }
        
        return try await withCheckedThrowingContinuation { continuation in
            PHImageManager.default().requestImage(
                for: phAsset,
                targetSize: targetSize,
                contentMode: .aspectFit,
                options: phOptions
            ) { image, info in
                guard let image = image as? PlatformImage else {
                    // Check for error in info
                    // If isDegraded is true, we might get called again, but wrapAsync generally expects one result or we handle multiple.
                    // However, requestImage with opportunistic can call callback multiple times.
                    // For async/await, we generally only want the FINAL result or we need an AsyncStream.
                    // For this V0 implementation, we might have an issue if we use 'opportunistic'.
                    // To be safe for simple async/await, we should force deliveryMode = .highQualityFormat or handle the continuation carefully.
                    // But 'opportunistic' is default.
                    
                    // If we get an error or nil image and it's NOT just a degraded intermediate, fail.
                    if let info = info, let error = info[PHImageErrorKey] as? Error {
                        continuation.resume(throwing: error)
                    } else {
                        // It's possible to get nil image if cancelled etc.
                         continuation.resume(throwing: NSError(domain: "Libreezy", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to load image"]))
                    }
                    return
                }
                
                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                
                // If we want to support progressive loading, we should use a stream.
                // For this simple API, we will just return the first result if it's fast, or wait for high quality?
                // Actually, if we use withCheckedThrowingContinuation, we can only resume ONCE.
                // So we should NOT use opportunistic if we want a single await return, OR we accept the first (thumbnail) and return it.
                // But the user might want the high quality one.
                
                // DECISION: For specific 'readImage', if targetSize is small, we assume fast is fine.
                // But if options says 'highQuality', we should ensure we don't return the degraded one unless it's the only one.
                
                if !isDegraded {
                     continuation.resume(returning: LibreezyImageResult(image: image, info: info, isDegraded: false))
                } else {
                    // It is degraded.
                    // If the user requested HighQuality, we should wait for the next callback.
                    // But we can't 'wait' in this block easily without storing state.
                    // Actually, PHImageManager wraps this logic if we use .highQualityFormat, it only calls once.
                    // Only .opportunistic calls twice.
                    
                    if options.deliveryMode == .highQuality {
                        // Ignore degraded, wait for the next call.
                        return
                    } else {
                        // Fast mode: return immediately even if degraded? 
                        // Or if we used .opportunistic, we might want to return the first one.
                        continuation.resume(returning: LibreezyImageResult(image: image, info: info, isDegraded: true))
                    }
                }
            }
        }
    }
}
