import Foundation
import Photos

public struct LibreezyCollection: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let estimatedCount: Int
    internal let phCollection: PHAssetCollection
    
    public init(phCollection: PHAssetCollection) {
        self.id = phCollection.localIdentifier
        self.title = phCollection.localizedTitle ?? "Untitled Album"
        self.estimatedCount = phCollection.estimatedAssetCount
        self.phCollection = phCollection
    }
}
