import SwiftUI
import LibLibreezy
import Photos

struct AlbumDetailTable: View {
    let assets: [LibreezyAsset]
    var isSelectionMode: Bool = false
    @Binding var selectedAssetIds: Set<String>
    
    @EnvironmentObject var clientWrapper: ClientWrapper
    
    var body: some View {
        List(assets) { asset in
            if isSelectionMode {
                Button {
                    toggleSelection(for: asset)
                } label: {
                    AlbumTableRow(asset: asset, isSelected: selectedAssetIds.contains(asset.id), isSelectionMode: true)
                }
                .buttonStyle(.plain)
            } else {
                NavigationLink(destination: AssetDetailView(asset: asset)) {
                    AlbumTableRow(asset: asset, isSelected: false, isSelectionMode: false)
                }
                .listRowSeparator(.visible)
            }
        }
        .listStyle(.plain)
    }
    
    private func toggleSelection(for asset: LibreezyAsset) {
        if selectedAssetIds.contains(asset.id) {
            selectedAssetIds.remove(asset.id)
        } else {
            selectedAssetIds.insert(asset.id)
        }
    }
}

struct AlbumTableRow: View {
    let asset: LibreezyAsset
    var isSelected: Bool = false
    var isSelectionMode: Bool = false
    
    @EnvironmentObject var clientWrapper: ClientWrapper
    @State private var metadata: LibreezyExtendedMetadata?
    @State private var isLoading = true
    
    var body: some View {
        HStack(spacing: 12) {
            if isSelectionMode {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(isSelected ? .blue : .gray)
                    .font(.title3)
            }
            
            // Thumbnail
            AssetThumbnail(asset: asset)
                .frame(width: 50, height: 50)
                .cornerRadius(4)
            
            VStack(alignment: .leading, spacing: 4) {
                // Filename (Title)
                if let meta = metadata {
                    Text(meta.filename)
                        .font(.body)
                        .lineLimit(1)
                } else {
                    Text("Loading...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                // Details row
                HStack(spacing: 8) {
                    if asset.isFavorite {
                        Image(systemName: "heart.fill")
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                    
                    if asset.ref.mediaType == .video {
                        if let duration = asset.ref.duration {
                            Text(formatDuration(duration))
                        }
                        if let meta = metadata, let fps = meta.fps {
                            Text(String(format: "%.0f fps", fps))
                        }
                    }
                    
                    if let meta = metadata {
                         Text(ByteCountFormatter.string(fromByteCount: meta.fileSize, countStyle: .file))
                    }
                    
                    // Source / Subtype
                    if !asset.mediaSubtypes.isEmpty {
                        Text(subtypeString(asset.mediaSubtypes))
                            .padding(.horizontal, 4)
                            .background(Color.secondary.opacity(0.2))
                            .cornerRadius(4)
                    }
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
            
            Spacer()
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .task {
            if metadata == nil {
                do {
                    metadata = try await clientWrapper.client.fetchExtendedMetadata(for: asset)
                    isLoading = false
                } catch {
                    print("Metadata fetch failed: \(error)")
                }
            }
        }
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.minute, .second]
        formatter.zeroFormattingBehavior = .pad
        return formatter.string(from: duration) ?? ""
    }
    
    private func subtypeString(_ subtype: PHAssetMediaSubtype) -> String {
        var types: [String] = []
        if subtype.contains(.photoPanorama) { types.append("Pano") }
        if subtype.contains(.photoHDR) { types.append("HDR") }
        if subtype.contains(.photoScreenshot) { types.append("Screenshot") }
        if subtype.contains(.photoLive) { types.append("Live") }
        if subtype.contains(.photoDepthEffect) { types.append("Portrait") }
        if subtype.contains(.videoStreamed) { types.append("Stream") }
        if subtype.contains(.videoHighFrameRate) { types.append("Slo-mo") }
        if subtype.contains(.videoTimelapse) { types.append("Timelapse") }
        return types.joined(separator: ", ")
    }
}
