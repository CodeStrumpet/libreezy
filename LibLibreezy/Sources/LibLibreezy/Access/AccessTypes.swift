import Foundation
@preconcurrency import AVFoundation
import UniformTypeIdentifiers

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

public struct LibreezyImageResult: @unchecked Sendable {
    public let image: PlatformImage
    public let info: [AnyHashable: Any]?
    public let isDegraded: Bool
    
    public init(image: PlatformImage, info: [AnyHashable: Any]?, isDegraded: Bool) {
        self.image = image
        self.info = info
        self.isDegraded = isDegraded
    }
}

public struct LibreezyVideoAccess: Sendable {
    public let avAsset: AVAsset?
    public let fileURL: URL?
    public let contentType: UTType?
    
    // Future: stream support
    // public let resourceStream: AsyncThrowingStream<ByteBuffer, Error>?
    
    public init(avAsset: AVAsset? = nil, fileURL: URL? = nil, contentType: UTType? = nil) {
        self.avAsset = avAsset
        self.fileURL = fileURL
        self.contentType = contentType
    }
}
