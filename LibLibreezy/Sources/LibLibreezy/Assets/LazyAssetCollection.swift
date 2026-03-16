import Foundation
import Photos

/// A lazy collection that wraps a `PHFetchResult` and converts `PHAsset` to `LibreezyAsset` on demand.
/// This conforms to `RandomAccessCollection` so it can be used with `ForEach` efficiently.
public struct LazyAssetCollection: RandomAccessCollection, Identifiable {
    public let id = UUID()
    private let fetchResult: PHFetchResult<PHAsset>
    
    public init(fetchResult: PHFetchResult<PHAsset>) {
        self.fetchResult = fetchResult
    }
    
    // MARK: - Collection Conformance
    
    public var startIndex: Int { 0 }
    public var endIndex: Int { fetchResult.count }
    
    public subscript(position: Int) -> LibreezyAsset {
        // We verify bounds because PHFetchResult crashes on out-of-bounds
        guard position >= 0 && position < fetchResult.count else {
            fatalError("Index out of bounds")
        }
        let phAsset = fetchResult.object(at: position)
        return LibreezyAsset(phAsset: phAsset)
    }
    
    public func index(after i: Int) -> Int {
        return i + 1
    }
    
    public func index(before i: Int) -> Int {
        return i - 1
    }
    
    // Performance Optimization: PHFetchResult is effectively an array-like structure backed by CoreData/SQLite.
    // Access is O(1) or close to it.
}
