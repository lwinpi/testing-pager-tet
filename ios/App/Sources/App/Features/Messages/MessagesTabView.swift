import SwiftUI

struct MessagesTabView: View {
    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Image(systemName: "message")
                    .font(.system(size: 40))
                    .foregroundStyle(.secondary)
                Text("Messages")
                    .font(.headline)
                Text("SMS/MMS on your ported number, wired to the same backend as calling, lands in the next pass.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle("Messages")
        }
    }
}
