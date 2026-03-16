import SwiftUI
import LibLibreezy

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

struct LibraryView: View {
    @EnvironmentObject var clientWrapper: ClientWrapper
    @State private var assets: LazyAssetCollection?
    
    // Optional collection to filter by (if nil, show all)
    var collection: LibreezyCollection?
    
    let columns = [
        GridItem(.adaptive(minimum: 100), spacing: 2)
    ]
    
    enum ViewMode {
        case grid
        case table
    }
    
    @State private var viewMode: ViewMode = .grid
    @State private var showingSystemPicker = false
    
    // Filtering
    @State private var filter: LibreezyMediaType? = nil
    
    // Selection
    @State private var isSelectionMode = false
    @State private var selectedAssetIds: Set<String> = []
    
    var body: some View {
        NavigationStack {
            Group {
                if let assets = assets {
                    if viewMode == .grid {
                        ScrollView {
                            LazyVGrid(columns: columns, spacing: 2) {
                                ForEach(assets) { asset in
                                    ZStack(alignment: .bottomTrailing) {
                                        if isSelectionMode {
                                            AssetThumbnail(asset: asset)
                                                .onTapGesture { toggleSelection(for: asset) }
                                                .onDrag {
                                                    return NSItemProvider(object: asset.id as NSString)
                                                }
                                        } else {
                                            NavigationLink(destination: AssetDetailView(asset: asset)) {
                                                AssetThumbnail(asset: asset)
                                            }
                                            .buttonStyle(.plain)
                                            .onDrag {
                                                return NSItemProvider(object: asset.id as NSString)
                                            }
                                        }
                                        
                                        if isSelectionMode {
                                            Image(systemName: selectedAssetIds.contains(asset.id) ? "checkmark.circle.fill" : "circle")
                                                .foregroundColor(selectedAssetIds.contains(asset.id) ? .blue : .white)
                                                .background(Circle().fill(Color.black.opacity(0.3)))
                                                .padding(4)
                                        }
                                    }
                                }
                            }
                        }
                    } else {
                        AlbumDetailTable(assets: assets, isSelectionMode: isSelectionMode, selectedAssetIds: $selectedAssetIds)
                    }
                } else {
                     VStack {
                        ProgressView()
                        Text("Loading Library...")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle(navigationTitle)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    HStack {
                         // Selection Toggle
                        Button {
                            isSelectionMode.toggle()
                            if !isSelectionMode {
                                selectedAssetIds.removeAll()
                            }
                        } label: {
                            Text(isSelectionMode ? "Done" : "Select")
                        }
                        
                        if isSelectionMode {
                            // Select All / Deselect All
                            Menu {
                                Button("Select All") {
                                    if let assets = assets {
                                        // This triggers full iteration, which is intentional for Select All
                                        let allIds = assets.map(\.id)
                                        selectedAssetIds = Set(allIds)
                                    }
                                }
                                Button("Deselect All") {
                                    selectedAssetIds.removeAll()
                                }
                            } label: {
                                Image(systemName: "checklist")
                            }
                        }
                        
                         // Filter Menu
                        Menu {
                            Picker("Filter", selection: $filter) {
                                Text("All Media").tag(LibreezyMediaType?.none)
                                Divider()
                                Text("Photos Only").tag(LibreezyMediaType?.some(.image))
                                Text("Videos Only").tag(LibreezyMediaType?.some(.video))
                            }
                        } label: {
                            Image(systemName: filter == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                        }
                        
                        // View Mode Toggle
                        Picker("View Mode", selection: $viewMode) {
                            Image(systemName: "square.grid.2x2").tag(ViewMode.grid)
                            Image(systemName: "list.bullet").tag(ViewMode.table)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 100)
                        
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
            .task {
                for await _ in clientWrapper.client.changes {
                    // Debounce? For now just reload.
                    // Ideally we check if the change affects US, but we don't know that yet.
                    await loadAssets()
                }
            }
            .onChange(of: filter) { _ in
                Task { await loadAssets() }
            }
            .refreshable {
                await loadAssets()
            }
        }
    }
    
    private var navigationTitle: String {
        if isSelectionMode && !selectedAssetIds.isEmpty {
            return "\(selectedAssetIds.count) Selected"
        }
        return collection?.title ?? "Library"
    }
    
    private func toggleSelection(for asset: LibreezyAsset) {
        if selectedAssetIds.contains(asset.id) {
            selectedAssetIds.remove(asset.id)
        } else {
            selectedAssetIds.insert(asset.id)
        }
    }
    
    private func loadAssets(ids: [String]? = nil) async {
        do {
            if let ids = ids {
                // If IDs provided (from picker), fetch those specifically (ignoring filter for simplicity, or should applied?)
                // Usually picker result is explicit.
                let results = try await clientWrapper.client.fetchLazyAssets(localIdentifiers: ids)
                assets = results
            } else if let collection = collection {
                // If viewing a specific album
                assets = try await clientWrapper.client.fetchLazyAssets(in: collection, filter: filter)
            } else {
                // Default fetch (All Photos)
                assets = try await clientWrapper.client.fetchLazyAssets(query: nil, filter: filter)
            }
        } catch {
            print("Failed to fetch assets: \(error)")
            clientWrapper.showError("Failed to load library")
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
