import Foundation
import Photos

public enum LibreezyAuthorizationStatus: Sendable {
    case notDetermined
    case restricted
    case denied
    case authorized
    case limited
    
    public var canRead: Bool {
        switch self {
        case .authorized, .limited:
            return true
        default:
            return false
        }
    }
    
    public var isLimited: Bool {
        if case .limited = self { return true }
        return false
    }
    
    public var needsUserAction: Bool {
        switch self {
        case .notDetermined, .denied, .restricted:
            return true
        default:
            return false
        }
    }
}

@MainActor
public final class LibreezyAuthorizationManager {
    public init() {}
    
    public var status: LibreezyAuthorizationStatus {
        let phStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        return  map(phStatus)
    }
    
    public func requestAuthorization(preferLimited: Bool) async -> LibreezyAuthorizationStatus {
        let accessLevel: PHAccessLevel = .readWrite
        // In a real app we might request .readWrite if we need to delete or edit, 
        // but for a read-focused lib, .readWrite is still standard if we want full capabilities 
        // including limited library selection modification? 
        // Actually, .readWrite is required to trigger the "Limited" picker to update selection.
        
        let phStatus = await PHPhotoLibrary.requestAuthorization(for: accessLevel)
        return map(phStatus)
    }
    
    private func map(_ status: PHAuthorizationStatus) -> LibreezyAuthorizationStatus {
        switch status {
        case .notDetermined: return .notDetermined
        case .restricted: return .restricted
        case .denied: return .denied
        case .authorized: return .authorized
        case .limited: return .limited
        @unknown default: return .notDetermined
        }
    }
}
