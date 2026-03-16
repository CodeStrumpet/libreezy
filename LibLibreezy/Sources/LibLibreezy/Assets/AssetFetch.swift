import Foundation
import Photos

@MainActor
public final class AssetFetch {
    public init() {}
    
    public func fetchAssetsResult(
        query: PHFetchOptions? = nil,
        mediaType: PHAssetMediaType? = nil,
        limit: Int = 0
    ) -> PHFetchResult<PHAsset> {
        let options = query ?? PHFetchOptions()
        if let mediaType = mediaType {
            let mediaTypePredicate = NSPredicate(format: "mediaType = %d", mediaType.rawValue)
            if let existingPredicate = options.predicate {
                 options.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [existingPredicate, mediaTypePredicate])
            } else {
                 options.predicate = mediaTypePredicate
            }
        }
        if limit > 0 {
            options.fetchLimit = limit
        }
        // Ensure we sort by creation date descending by default if not specified
        if options.sortDescriptors == nil {
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        }
        
        return PHAsset.fetchAssets(with: options)
    }

    public func fetchAssets(
        query: PHFetchOptions? = nil,
        mediaType: PHAssetMediaType? = nil,
        limit: Int = 0
    ) -> [LibreezyAsset] {
        let result = fetchAssetsResult(query: query, mediaType: mediaType, limit: limit)
        var assets: [LibreezyAsset] = []
        
        // This iteration is fast enough for hundreds of items but for thousands we might want to lazy load.
        // For Libreezy V0 we fetch all into memory references.
        result.enumerateObjects { phAsset, _, _ in
            assets.append(LibreezyAsset(phAsset: phAsset))
        }
        
        return assets
    }
    
    public func fetchAssets(withLocalIdentifiers identifiers: [String]) -> [LibreezyAsset] {
        let options = PHFetchOptions()
        let result = PHAsset.fetchAssets(withLocalIdentifiers: identifiers, options: options)
        
        var assets: [LibreezyAsset] = []
        result.enumerateObjects { phAsset, _, _ in
            assets.append(LibreezyAsset(phAsset: phAsset))
        }
        return assets
    }
    
    public func fetchCollections(type: PHAssetCollectionType, subtype: PHAssetCollectionSubtype) -> [LibreezyCollection] {
        let result = PHAssetCollection.fetchAssetCollections(with: type, subtype: subtype, options: nil)
        var collections: [LibreezyCollection] = []
        
        result.enumerateObjects { collection, _, _ in
            // Filter out empty albums if desired, or just return all
            // For smart albums, some might be irrelevant (e.g. Hidden), but we'll return what's asked.
            // Note: estimatedAssetCount can be NSNotFound, so we might want to check strict count if needed,
            // but that's expensive. 'estimatedAssetCount' is fast.
            collections.append(LibreezyCollection(phCollection: collection))
        }
        return collections
    }
    
    public func fetchAssetsResult(in collection: LibreezyCollection, mediaType: PHAssetMediaType? = nil, limit: Int = 0) -> PHFetchResult<PHAsset> {
        let options = PHFetchOptions()
        if let mediaType = mediaType {
            options.predicate = NSPredicate(format: "mediaType = %d", mediaType.rawValue)
        }
        if limit > 0 {
            options.fetchLimit = limit
        }
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        
        return PHAsset.fetchAssets(in: collection.phCollection, options: options)
    }

    public func fetchAssets(in collection: LibreezyCollection, mediaType: PHAssetMediaType? = nil, limit: Int = 0) -> [LibreezyAsset] {
        let result = fetchAssetsResult(in: collection, mediaType: mediaType, limit: limit)
        var assets: [LibreezyAsset] = []
        
        result.enumerateObjects { phAsset, _, _ in
            assets.append(LibreezyAsset(phAsset: phAsset))
        }
        return assets
    }

    public func fetchAssetsResult(localIdentifiers: [String]) -> PHFetchResult<PHAsset> {
        return PHAsset.fetchAssets(withLocalIdentifiers: localIdentifiers, options: nil)
    }

    public func fetchAssets(localIdentifiers: [String]) -> [LibreezyAsset] {
        let result = fetchAssetsResult(localIdentifiers: localIdentifiers)
        var assets: [LibreezyAsset] = []
        result.enumerateObjects { phAsset, _, _ in
            assets.append(LibreezyAsset(phAsset: phAsset))
        }
        return assets
    }
}
