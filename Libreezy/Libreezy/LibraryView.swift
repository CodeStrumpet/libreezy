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
                    ManageAccessButton()
                }
            }
            .task {
                await loadAssets()
            }
            .refreshable {
                await loadAssets()
            }
        }
    }
    
    private func loadAssets() async {
        do {
            // Fetch all sorted by date desc
            assets = try await clientWrapper.client.fetchAssets(query: nil, pageSize: 0)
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
            // Request a small thumbnail
            let result = try await clientWrapper.client.readImage(
                asset: asset,
                targetSize: CGSize(width: 200, height: 200),
                options: .init(deliveryMode: .fast)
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
