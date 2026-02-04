import SwiftUI
import AVKit
import LibLibreezy

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

struct AssetDetailView: View {
    let asset: LibreezyAsset
    @EnvironmentObject var clientWrapper: ClientWrapper
    
    @State private var image: PlatformImage?
    @State private var videoPlayer: AVPlayer?
    @State private var isLoading = true
    @State private var error: String?
    
    var body: some View {
        ZStack {
            Color.black.edgesIgnoringSafeArea(.all)
            
            if let error = error {
                Text(error)
                    .foregroundColor(.red)
            } else if isLoading {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
            } else {
                content
            }
        }
        .toolbar {
             ToolbarItem(placement: .primaryAction) {
                 Button {
                     copyPath()
                 } label: {
                     Label("Copy Path", systemImage: "doc.on.doc")
                 }
             }
        }
        .task {
            await loadContent()
        }
        .onDisappear {
            videoPlayer?.pause()
            videoPlayer = nil
        }
    }
    
    @ViewBuilder
    var content: some View {
        if asset.ref.mediaType == .video {
            if let player = videoPlayer {
                VideoPlayer(player: player)
                    .edgesIgnoringSafeArea(.all)
            } else {
                Text("Video unavailable")
                    .foregroundColor(.white)
            }
        } else {
            if let image = image {
                #if os(iOS)
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .edgesIgnoringSafeArea(.all)
                #elseif os(macOS)
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .edgesIgnoringSafeArea(.all)
                #endif
            }
        }
    }
    
    private func loadContent() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            if asset.ref.mediaType == .video {
                let access = try await clientWrapper.client.openVideoAccess(
                    asset: asset,
                    options: .init(networkAccessAllowed: true, preferNoCopy: true)
                )
                
                if let avAsset = access.avAsset {
                    let playerItem = AVPlayerItem(asset: avAsset)
                    let player = AVPlayer(playerItem: playerItem)
                    self.videoPlayer = player
                    player.play()
                } else if let url = access.fileURL {
                    let player = AVPlayer(url: url)
                    self.videoPlayer = player
                    player.play()
                } else {
                    error = "Could not load video"
                }
                
            } else {
                let result = try await clientWrapper.client.readOriginalImage(
                    asset: asset,
                    options: .init(deliveryMode: .highQuality, networkAccessAllowed: true)
                )
                self.image = result.image
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
    
    private func copyPath() {
        Task {
            do {
                let url = try await clientWrapper.client.stageAsset(asset: asset)
                let path = url.path
                print("Staged to: \(path)")
                
                #if os(iOS)
                UIPasteboard.general.string = path
                #elseif os(macOS)
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(path, forType: .string)
                #endif
            } catch {
                print("Failed to copy path: \(error)")
                self.error = "Export failed: \(error.localizedDescription)"
            }
        }
    }
}
