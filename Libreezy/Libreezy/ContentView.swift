import SwiftUI
import LibLibreezy

struct ContentView: View {
    @EnvironmentObject var clientWrapper: ClientWrapper
    @State private var authStatus: LibreezyAuthorizationStatus = .notDetermined
    
    var body: some View {
        Group {
            if authStatus == .authorized || authStatus == .limited {
                TabView {
                    LibraryView()
                        .tabItem {
                            Label("Library", systemImage: "photo.on.rectangle")
                        }
                    
                    AlbumListView()
                        .tabItem {
                            Label("Albums", systemImage: "rectangle.stack")
                        }
                }
            } else {
                OnboardingView(authStatus: $authStatus)
            }
        }
        .overlay(alignment: .top) {
            if let error = clientWrapper.errorMessage {
                ToastView(message: error, type: .error)
                    .zIndex(1)
            }
        }
        .animation(.easeInOut, value: clientWrapper.errorMessage)
        .task {
            await checkAuth()
        }
    }
    
    private func checkAuth() async {
        authStatus = await clientWrapper.client.authorizationStatus
    }
}
