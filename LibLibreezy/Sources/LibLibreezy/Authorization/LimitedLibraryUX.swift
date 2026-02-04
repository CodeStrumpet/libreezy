import Foundation
import Photos

#if canImport(UIKit)
import UIKit
import PhotosUI
#elseif canImport(AppKit)
import AppKit
#endif

@MainActor
public struct LimitedLibraryUX {
    public static func presentLimitedLibraryPicker(from viewController: PlatformViewController) {
        #if os(iOS) && !targetEnvironment(macCatalyst)
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: viewController)
        #else
        // On macOS, the concept of "Limited Library" picker invoked by the app is different or not available in the same way.
        // Usually macOS apps have read/write access or use NSOpenPanel.
        // For now, this is a no-op on macOS or we could log it.
        print("Limited Library Picker is not available or not implemented for this platform.")
        #endif
    }
}
