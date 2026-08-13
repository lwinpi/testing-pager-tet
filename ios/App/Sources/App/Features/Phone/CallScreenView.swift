import SwiftUI

struct CallScreenView: View {
    @EnvironmentObject private var callManager: CallManager
    @State private var isMuted = false
    @State private var isSpeakerOn = false

    var body: some View {
        VStack(spacing: 40) {
            Spacer()

            VStack(spacing: 8) {
                Text(callManager.currentCallDisplayName)
                    .font(.largeTitle)
                    .fontWeight(.medium)
                Text(callManager.callStatusText)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if case .incomingRinging = callManager.activeCallState {
                HStack(spacing: 60) {
                    CallControlButton(systemImage: "phone.down.fill", tint: .red) {
                        callManager.endActiveCall()
                    }
                    CallControlButton(systemImage: "phone.fill", tint: .green) {
                        callManager.answerActiveCall()
                    }
                }
            } else {
                VStack(spacing: 32) {
                    HStack(spacing: 40) {
                        ToggleControlButton(systemImage: "mic.slash.fill", isOn: $isMuted) { on in
                            callManager.setMuted(on)
                        }
                        ToggleControlButton(systemImage: "speaker.wave.2.fill", isOn: $isSpeakerOn) { on in
                            callManager.setSpeaker(on)
                        }
                    }
                    CallControlButton(systemImage: "phone.down.fill", tint: .red) {
                        callManager.endActiveCall()
                    }
                }
            }

            Spacer(minLength: 20)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}

private struct CallControlButton: View {
    let systemImage: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title)
                .foregroundStyle(.white)
                .frame(width: 72, height: 72)
                .background(Circle().fill(tint))
        }
    }
}

private struct ToggleControlButton: View {
    let systemImage: String
    @Binding var isOn: Bool
    let onChange: (Bool) -> Void

    var body: some View {
        Button {
            isOn.toggle()
            onChange(isOn)
        } label: {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(isOn ? Color.white : Color.primary)
                .frame(width: 60, height: 60)
                .background(Circle().fill(isOn ? Color.primary : Color(.secondarySystemBackground)))
        }
    }
}
