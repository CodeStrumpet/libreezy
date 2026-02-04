import Foundation
import Photos

@MainActor
public final class AssetFetch {
    public init() {}
    
    public func fetchAssets(
        query: PHFetchOptions? = nil,
        limit: Int = 0
    ) -> [LibreezyAsset] {
        let options = query ?? PHFetchOptions()
        if limit > 0 {
            options.fetchLimit = limit
        }
        // Ensure we sort by creation date descending by default if not specified
        if options.sortDescriptors == nil {
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        }
        
        let result = PHAsset.fetchAssets(with: options)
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
}
