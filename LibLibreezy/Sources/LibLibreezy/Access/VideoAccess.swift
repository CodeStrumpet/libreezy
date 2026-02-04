import Foundation
import Photos
@preconcurrency import AVFoundation

@MainActor
public final class VideoAccess {
    public init() {}
    
    nonisolated public func openVideoAccess(
        asset: LibreezyAsset,
        options: LibreezyReadOptions
    ) async throws -> LibreezyVideoAccess {
        let phOptions = PHVideoRequestOptions()
        phOptions.isNetworkAccessAllowed = options.networkAccessAllowed
        phOptions.deliveryMode = (options.deliveryMode == .highQuality) ? .highQualityFormat : .mediumQualityFormat
        
        return try await withCheckedThrowingContinuation { continuation in
            PHImageManager.default().requestAVAsset(forVideo: asset.phAsset, options: phOptions) { avAsset, audioMix, info in
                if let avAsset = avAsset {
                    let result = LibreezyVideoAccess(avAsset: avAsset)
                    continuation.resume(returning: result)
                } else {
                     if let info = info, let error = info[PHImageErrorKey] as? Error {
                        continuation.resume(throwing: error)
                     } else {
                        continuation.resume(throwing: NSError(domain: "Libreezy", code: -2, userInfo: [NSLocalizedDescriptionKey: "Failed to load video"]))
                     }
                }
            }
        }
    }
}
