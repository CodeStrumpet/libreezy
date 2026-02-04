import Foundation
import CoreGraphics

public struct LibreezyAssetRef: Codable, Sendable, Hashable {
    public let id: String
    public let mediaType: LibreezyMediaType
    public let creationDate: Date?
    public let duration: TimeInterval?
    public let pixelSize: CGSize?
    
    public init(
        id: String,
        mediaType: LibreezyMediaType,
        creationDate: Date? = nil,
        duration: TimeInterval? = nil,
        pixelSize: CGSize? = nil
    ) {
        self.id = id
        self.mediaType = mediaType
        self.creationDate = creationDate
        self.duration = duration
        self.pixelSize = pixelSize
    }
}

public enum LibreezyMediaType: String, Codable, Sendable {
    case image
    case video
    case audio
    case unknown
}
