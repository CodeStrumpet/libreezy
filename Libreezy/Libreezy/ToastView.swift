import SwiftUI

struct ToastView: View {
    let message: String
    let type: ToastType
    
    enum ToastType {
        case error
        case success
        case info
    }
    
    var backgroundColor: Color {
        switch type {
        case .error: return .red
        case .success: return .green
        case .info: return .blue
        }
    }
    
    var icon: String {
        switch type {
        case .error: return "exclamationmark.triangle.fill"
        case .success: return "checkmark.circle.fill"
        case .info: return "info.circle.fill"
        }
    }
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.white)
            Text(message)
                .foregroundColor(.white)
                .font(.subheadline)
        }
        .padding()
        .background(backgroundColor.opacity(0.9))
        .cornerRadius(20)
        .shadow(radius: 5)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}
