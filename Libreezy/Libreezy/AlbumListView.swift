import SwiftUI
import LibLibreezy

struct AlbumListView: View {
    @EnvironmentObject var clientWrapper: ClientWrapper
    @State private var smartAlbums: [LibreezyCollection] = []
    @State private var userAlbums: [LibreezyCollection] = []
    @State private var isLoading = true
    
    var body: some View {
        NavigationStack {
            List {
                if !smartAlbums.isEmpty {
                    Section("Smart Albums") {
                        ForEach(smartAlbums) { collection in
                            NavigationLink(destination: LibraryView(collection: collection)) {
                                AlbumRow(collection: collection)
                            }
                        }
                    }
                }
                
                if !userAlbums.isEmpty {
                    Section("My Albums") {
                        ForEach(userAlbums) { collection in
                            NavigationLink(destination: LibraryView(collection: collection)) {
                                AlbumRow(collection: collection)
                            }
                        }
                    }
                }
                
                if isLoading {
                    ProgressView()
                } else if smartAlbums.isEmpty && userAlbums.isEmpty {
                    Text("No albums found")
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Albums")
            .task {
                await loadAlbums()
            }
            .refreshable {
                await loadAlbums()
            }
        }
    }
    
    private func loadAlbums() async {
        isLoading = true
        defer { isLoading = false }
        do {
            async let smart = clientWrapper.client.fetchSmartAlbums()
            async let user = clientWrapper.client.fetchUserAlbums()
            
            let (fetchedSmart, fetchedUser) = try await (smart, user)
            
            // Filter out empty smart albums if desired?
            // User requested to see albums, so let's show them.
            // Smart albums like "Everything" or "Videos" are useful.
            self.smartAlbums = fetchedSmart
            self.userAlbums = fetchedUser
        } catch {
            print("Failed to fetch albums: \(error)")
        }
    }
}

struct AlbumRow: View {
    let collection: LibreezyCollection
    
    var body: some View {
        HStack {
            // Icon based on title or type?
            // Simple generic icon for now
            Image(systemName: "rectangle.stack")
                .foregroundColor(.accentColor)
            
            Text(collection.title)
            Spacer()
            // Estimated count might be 0/unknown, but let's show if > 0
            if collection.estimatedCount != NSNotFound {
                 Text("\(collection.estimatedCount)")
                    .foregroundColor(.secondary)
                    .font(.caption)
            }
        }
    }
}
