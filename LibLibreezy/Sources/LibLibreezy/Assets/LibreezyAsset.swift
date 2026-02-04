import Foundation
import Photos

public final class LibreezyAsset: Sendable, Identifiable {
    public let ref: LibreezyAssetRef
    public let phAsset: PHAsset
    
    public var id: String { ref.id }
    
    public init(phAsset: PHAsset) {
        self.phAsset = phAsset
        
        // Determine media type
        let mediaType: LibreezyMediaType
        switch phAsset.mediaType {
        case .image: mediaType = .image
        case .video: mediaType = .video
        case .audio: mediaType = .audio
        default: mediaType = .unknown
        }
        
        // Create ref
        self.ref = LibreezyAssetRef(
            id: phAsset.localIdentifier,
            mediaType: mediaType,
            creationDate: phAsset.creationDate,
            duration: phAsset.duration,
            pixelSize: CGSize(width: phAsset.pixelWidth, height: phAsset.pixelHeight)
        )
    }
}
