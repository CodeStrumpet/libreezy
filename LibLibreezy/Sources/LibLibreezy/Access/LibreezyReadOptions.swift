import Foundation

public struct LibreezyReadOptions: Sendable {
    public enum DeliveryMode: Sendable {
        case fast
        case highQuality
    }
    
    public var deliveryMode: DeliveryMode
    public var networkAccessAllowed: Bool
    public var preferNoCopy: Bool
    public var allowStagingToFileURL: Bool
    
    public init(
        deliveryMode: DeliveryMode = .highQuality,
        networkAccessAllowed: Bool = true,
        preferNoCopy: Bool = true,
        allowStagingToFileURL: Bool = false
    ) {
        self.deliveryMode = deliveryMode
        self.networkAccessAllowed = networkAccessAllowed
        self.preferNoCopy = preferNoCopy
        self.allowStagingToFileURL = allowStagingToFileURL
    }
}
