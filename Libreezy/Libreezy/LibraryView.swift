import SwiftUI
import LibLibreezy

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

struct LibraryView: View {
    @EnvironmentObject var clientWrapper: ClientWrapper
    @State private var assets: [LibreezyAsset] = []
    
    let columns = [
        GridItem(.adaptive(minimum: 100), spacing: 2)
    ]
    
    @State private var showingSystemPicker = false
    
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 2) {
                    ForEach(assets) { asset in
                        NavigationLink(destination: AssetDetailView(asset: asset)) {
                            AssetThumbnail(asset: asset)
                        }
                    }
                }
            }
            .navigationTitle("Library")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    HStack {
                        Button {
                            showingSystemPicker = true
                        } label: {
                            Label("Search", systemImage: "magnifyingglass")
                        }
                        ManageAccessButton()
                    }
                }
            }
            .sheet(isPresented: $showingSystemPicker) {
                SystemPicker(isPresented: $showingSystemPicker) { identifiers in
                    Task {
                        await loadAssets(ids: identifiers)
                    }
                }
                #if os(macOS)
                .frame(minWidth: 800, minHeight: 600)
                #endif
            }
            .task {
                await loadAssets()
            }
            .refreshable {
                await loadAssets()
            }
        }
    }
    
    private func loadAssets(ids: [String]? = nil) async {
        do {
            if let ids = ids {
                // If IDs provided (from picker), fetch those specifically
                let results = try await clientWrapper.client.fetchAssets(localIdentifiers: ids)
                // If we are "searching", we might want to just show these?
                // Or prepend them? For now, let's just show these to verify "Search" works.
                // Or maybe we should append?
                // User expectation: "Search" -> Select result -> See result.
                // Replacing the list seems appropriate for a "search mode" or just navigating to them?
                // The task said "display/navigate".
                // Replacing `assets` is simplest to show the selection.
                assets = results
            } else {
                // Default fetch
                assets = try await clientWrapper.client.fetchAssets(query: nil, pageSize: 0)
            }
        } catch {
            print("Failed to fetch assets: \(error)")
        }
    }
}

struct ManageAccessButton: View {
    @EnvironmentObject var clientWrapper: ClientWrapper
    @State private var showingPicker = false

    var body: some View {
        Button {
            presentPicker()
        } label: {
            Label("Manage", systemImage: "plus.square.on.square")
        }
        .disabled(!canManageAccess)
    }
    
    var canManageAccess: Bool {
        #if os(iOS)
        return true
        #else
        return false
        #endif
    }
    
    func presentPicker() {
        #if os(iOS)
        // In SwiftUI, getting the VC is tricky.
        // We can use a trick via current window helper to find the root VC.
        Task { @MainActor in
            guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                  let rootVC = windowScene.windows.first?.rootViewController else {
                return
            }
            // We might need to present from the top-most
            var topController = rootVC
            while let presented = topController.presentedViewController {
                topController = presented
            }
            
            clientWrapper.client.presentLimitedLibraryPicker(from: topController)
        }
        #endif
    }
}

struct AssetThumbnail: View {
    let asset: LibreezyAsset
    @EnvironmentObject var clientWrapper: ClientWrapper
    @State private var image: PlatformImage?
    
    @Environment(\.displayScale) var displayScale
    
    var body: some View {
        ZStack {
            if let image = image {
                #if os(iOS)
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(minWidth: 0, maxWidth: .infinity)
                    .aspectRatio(1, contentMode: .fill)
                    .clipped()
                #elseif os(macOS)
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(minWidth: 0, maxWidth: .infinity)
                    .aspectRatio(1, contentMode: .fill)
                    .clipped()
                #endif
            } else {
                Rectangle()
                    .fill(Color.gray.opacity(0.3))
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                        ProgressView()
                    }
            }
            
            if asset.ref.mediaType == .video {
                VStack {
                    Spacer()
                    HStack {
                        Image(systemName: "video.fill")
                            .font(.caption)
                            .foregroundColor(.white)
                        Spacer()
                        if let duration = asset.ref.duration {
                            Text(formatDuration(duration))
                                .font(.caption2)
                                .foregroundColor(.white)
                        }
                    }
                    .padding(4)
                    .background(Color.black.opacity(0.3))
                }
            }
        }
        .task {
            await loadThumbnail()
        }
    }
    
    private func loadThumbnail() async {
        do {
            // Request a thumbnail with correct pixel density
            let dimension: CGFloat = 200 * displayScale
            let result = try await clientWrapper.client.readImage(
                asset: asset,
                targetSize: CGSize(width: dimension, height: dimension),
                options: .init(deliveryMode: .highQuality)
            )
            self.image = result.image
        } catch {
            print("Thumb error: \(error)")
        }
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.minute, .second]
        formatter.zeroFormattingBehavior = .pad
        return formatter.string(from: duration) ?? ""
    }
}

import PhotosUI

#if os(iOS)
struct SystemPicker: UIViewControllerRepresentable {
    @Binding var isPresented: Bool
    let onAssetsPicked: ([String]) -> Void

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.selectionLimit = 0 // Unlimited selection
        config.filter = .any(of: [.images, .videos])
        // Use the new fluid picker style if available (iOS 17+), otherwise default
        if #available(iOS 17.0, *) {
             config.mode = .default
        }
        
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let parent: SystemPicker
        init(_ parent: SystemPicker) { self.parent = parent }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            parent.isPresented = false
            let identifiers = results.compactMap { $0.assetIdentifier }
            if !identifiers.isEmpty {
                parent.onAssetsPicked(identifiers)
            }
        }
    }
}
#elseif os(macOS)
import AppKit

struct SystemPicker: NSViewControllerRepresentable {
    @Binding var isPresented: Bool
    let onAssetsPicked: ([String]) -> Void

    func makeNSViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.selectionLimit = 0 // Unlimited
        // On macOS, the picker supports search out of the box
        config.filter = .any(of: [.images, .videos])
        
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateNSViewController(_ nsViewController: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let parent: SystemPicker
        init(_ parent: SystemPicker) { self.parent = parent }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            parent.isPresented = false
            let identifiers = results.compactMap { $0.assetIdentifier }
            if !identifiers.isEmpty {
                parent.onAssetsPicked(identifiers)
            }
        }
    }
}
#endif
