import SwiftUI
import LibLibreezy

struct OnboardingView: View {
    @Binding var authStatus: LibreezyAuthorizationStatus
    @EnvironmentObject var clientWrapper: ClientWrapper
    
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "photo.on.rectangle.angled")
                .resizable()
                .scaledToFit()
                .frame(width: 80, height: 80)
                .foregroundStyle(.blue)
            
            Text("Welcome to Libreezy")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text("Libreezy respects your privacy. Select only the photos and videos you want this app to see, without giving access to your entire library.")
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            if authStatus == .denied || authStatus == .restricted {
                VStack {
                    Text("Access has been denied or restricted.")
                        .foregroundColor(.red)
                    Button("Open Settings") {
                        Task {
                            await clientWrapper.client.openPhotosPrivacySettings()
                        }
                    }
                    .buttonStyle(.bordered)
                }
            } else {
                Button {
                    Task {
                        // Request "Limited" by default preference
                        authStatus = await clientWrapper.client.requestAuthorization(preferLimited: true)
                    }
                } label: {
                    Text("Select Photos…")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }
                .padding(.horizontal, 40)
            }
        }
        .padding()
    }
}
