import SwiftUI
import Combine
import LibLibreezy

@main
struct LibreezyApp: App {
    // We create the client here and pass it down via environment
    @StateObject private var clientWrapper = ClientWrapper()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(clientWrapper)
        }
    }
}

// Simple wrapper to make the actor usable in SwiftUI Environment as an ObservableObject (or just data holder)
// Validating: LibreezyClient is an actor. We can't make it ObservableObject directly.
// We'll trust the ViewModel to interact with it.
// Actually, let's just make a simple ObservableObject that holds the actor.

@MainActor
class ClientWrapper: ObservableObject {
    let client = LibreezyClient()
    
    @Published var errorMessage: String?
    
    func showError(_ message: String) {
        self.errorMessage = message
        // Auto-dismiss after 3 seconds
        Task {
            try? await Task.sleep(nanoseconds: 3 * 1_000_000_000)
            if self.errorMessage == message {
                self.errorMessage = nil
            }
        }
    }
}
