import Foundation
import Photos

public enum LibreezyLibraryChange: Sendable {
    case unknown
    case assetsChanged
    case collectionChanged
}

public final class PhotoLibraryObserver: NSObject, PHPhotoLibraryChangeObserver, @unchecked Sendable {
    private let changeStream: AsyncStream<LibreezyLibraryChange>
    private let continuation: AsyncStream<LibreezyLibraryChange>.Continuation
    
    public var changes: AsyncStream<LibreezyLibraryChange> { changeStream }
    
    public override init() {
        var continuation: AsyncStream<LibreezyLibraryChange>.Continuation!
        self.changeStream = AsyncStream { cont in
            continuation = cont
        }
        self.continuation = continuation
        super.init()
        
        PHPhotoLibrary.shared().register(self)
    }
    
    deinit {
        PHPhotoLibrary.shared().unregisterChangeObserver(self)
        continuation.finish()
    }
    
    public func photoLibraryDidChange(_ changeInstance: PHChange) {
        // For V1, we just broadcast a generic change.
        // In the future, we can check `changeInstance.changeDetails(for: fetchResult)` to be more specific.
        // Since we don't hold the fetchResult here (Client/View does), we act as a simple signal.
        
        // Coalescing or debouncing could be useful here if rapid changes occur,
        // but for now direct forwarding is fine.
        continuation.yield(.unknown)
    }
}
