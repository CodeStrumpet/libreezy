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
    
    nonisolated public func stageVideo(
        asset: LibreezyAsset
    ) async throws -> URL {
        // Try to get the raw AVAsset first to check if it's a file URL (faster, no transcode)
        let phOptions = PHVideoRequestOptions()
        phOptions.isNetworkAccessAllowed = true
        phOptions.deliveryMode = .highQualityFormat 
        
        do {
            return try await withCheckedThrowingContinuation { continuation in
                PHImageManager.default().requestAVAsset(forVideo: asset.phAsset, options: phOptions) { avAsset, audioMix, info in
                    if let urlAsset = avAsset as? AVURLAsset {
                        // Optimisation: Just copy the file!
                        do {
                            let tempDir = FileManager.default.temporaryDirectory
                            let filename = "\(UUID().uuidString).\(urlAsset.url.pathExtension)"
                            let outputURL = tempDir.appendingPathComponent(filename)
                            
                            // Remove if exists
                            try? FileManager.default.removeItem(at: outputURL)
                            try FileManager.default.copyItem(at: urlAsset.url, to: outputURL)
                            continuation.resume(returning: outputURL)
                        } catch {
                            // If copy fails, fall through logic (but here we are inside callback, so must fail/resume)
                            continuation.resume(throwing: error)
                        }
                    } else {
                        // Not a URL asset, probably a composition. We must export.
                         continuation.resume(throwing: NSError(domain: "Libreezy", code: -9, userInfo: [NSLocalizedDescriptionKey: "Requires export capture"]))
                    }
                }
            }
        } catch {
            // Fallback to Export Session (Transcoding)
             return try await exportUsingSession(asset: asset)
        }
    }

    nonisolated private func exportUsingSession(asset: LibreezyAsset) async throws -> URL {
        let phOptions = PHVideoRequestOptions()
        phOptions.isNetworkAccessAllowed = true
        phOptions.deliveryMode = .highQualityFormat
        
        return try await withCheckedThrowingContinuation { continuation in
            PHImageManager.default().requestExportSession(forVideo: asset.phAsset, options: phOptions, exportPreset: AVAssetExportPresetHighestQuality) { exportSession, info in
                guard let exportSession = exportSession else {
                     if let info = info, let error = info[PHImageErrorKey] as? Error {
                        continuation.resume(throwing: error)
                     } else {
                        continuation.resume(throwing: NSError(domain: "Libreezy", code: -4, userInfo: [NSLocalizedDescriptionKey: "Failed to create export session"]))
                     }
                     return
                }
                
                // Setup export
                let tempDir = FileManager.default.temporaryDirectory
                let filename = "\(UUID().uuidString).mov"
                let outputURL = tempDir.appendingPathComponent(filename)
                
                // Remove if exists
                try? FileManager.default.removeItem(at: outputURL)
                
                exportSession.outputURL = outputURL
                exportSession.outputFileType = .mov
                
                exportSession.exportAsynchronously {
                    switch exportSession.status {
                    case .completed:
                        continuation.resume(returning: outputURL)
                    case .failed:
                        continuation.resume(throwing: exportSession.error ?? NSError(domain: "Libreezy", code: -5, userInfo: [NSLocalizedDescriptionKey: "Export failed"]))
                    case .cancelled:
                        continuation.resume(throwing: NSError(domain: "Libreezy", code: -6, userInfo: [NSLocalizedDescriptionKey: "Export cancelled"]))
                    default:
                         continuation.resume(throwing: NSError(domain: "Libreezy", code: -7, userInfo: [NSLocalizedDescriptionKey: "Unknown export status"]))
                    }
                }
            }
        }
    }
}
