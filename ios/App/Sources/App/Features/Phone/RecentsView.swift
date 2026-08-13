import SwiftUI

struct RecentsView: View {
    @EnvironmentObject private var callManager: CallManager

    var body: some View {
        Group {
            if callManager.recents.isEmpty {
                emptyState
            } else {
                List(callManager.recents) { record in
                    Button {
                        callManager.startCall(to: record.number)
                    } label: {
                        RecentRow(record: record)
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.plain)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "phone.arrow.up.right")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text("No Recent Calls")
                .font(.headline)
            Text("Calls you make or receive will show up here.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct RecentRow: View {
    let record: CallRecord

    var body: some View {
        HStack {
            Image(systemName: iconName)
                .foregroundStyle(iconColor)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(record.number)
                    .font(.body)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(record.date, style: .time)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    private var iconName: String {
        record.direction == .outgoing ? "phone.arrow.up.right" : "phone.arrow.down.left"
    }

    private var iconColor: Color {
        record.outcome == .missed ? .red : .accentColor
    }

    private var subtitle: String {
        switch (record.direction, record.outcome) {
        case (.outgoing, .failed): return "Call Failed"
        case (.outgoing, _): return "Outgoing"
        case (.incoming, .missed): return "Missed"
        case (.incoming, .failed): return "Call Failed"
        case (.incoming, .completed): return "Incoming"
        }
    }
}
