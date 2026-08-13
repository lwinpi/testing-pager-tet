import SwiftUI

struct RootTabView: View {
    @EnvironmentObject private var callManager: CallManager

    var body: some View {
        TabView {
            PhoneTabView()
                .tabItem { Label("Phone", systemImage: "phone.fill") }
            MessagesTabView()
                .tabItem { Label("Messages", systemImage: "message.fill") }
        }
        .fullScreenCover(isPresented: Binding(
            get: { callManager.activeCallState != .idle },
            set: { _ in }
        )) {
            CallScreenView()
                .environmentObject(callManager)
        }
    }
}
