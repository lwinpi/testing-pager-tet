import SwiftUI

struct PhoneTabView: View {
    private enum Section: String, CaseIterable, Identifiable {
        case recents = "Recents"
        case keypad = "Keypad"
        var id: String { rawValue }
    }

    @State private var section: Section = .keypad

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Section", selection: $section) {
                    ForEach(Section.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding()

                switch section {
                case .recents:
                    RecentsView()
                case .keypad:
                    KeypadView()
                }
            }
            .navigationTitle("Phone")
        }
    }
}
