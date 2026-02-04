import SwiftUI
import LibLibreezy

struct ContentView: View {
    @EnvironmentObject var clientWrapper: ClientWrapper
    @State private var authStatus: LibreezyAuthorizationStatus = .notDetermined
    
    var body: some View {
        Group {
            if authStatus == .authorized || authStatus == .limited {
                LibraryView()
            } else {
                OnboardingView(authStatus: $authStatus)
            }
        }
        .task {
            await checkAuth()
        }
    }
    
    private func checkAuth() async {
        authStatus = await clientWrapper.client.authorizationStatus
    }
}
