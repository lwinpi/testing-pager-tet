import SwiftUI

struct KeypadView: View {
    @EnvironmentObject private var callManager: CallManager
    @State private var enteredNumber = ""

    private let rows: [[KeypadDigit]] = [
        [KeypadDigit("1", ""), KeypadDigit("2", "ABC"), KeypadDigit("3", "DEF")],
        [KeypadDigit("4", "GHI"), KeypadDigit("5", "JKL"), KeypadDigit("6", "MNO")],
        [KeypadDigit("7", "PQRS"), KeypadDigit("8", "TUV"), KeypadDigit("9", "WXYZ")],
        [KeypadDigit("*", ""), KeypadDigit("0", "+"), KeypadDigit("#", "")]
    ]

    var body: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 8)

            Text(enteredNumber.isEmpty ? " " : enteredNumber)
                .font(.system(size: 36, weight: .light, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(height: 44)
                .overlay(alignment: .trailing) {
                    if !enteredNumber.isEmpty {
                        Button {
                            enteredNumber.removeLast()
                        } label: {
                            Image(systemName: "delete.left")
                                .foregroundStyle(.secondary)
                        }
                        .padding(.trailing, 24)
                    }
                }

            VStack(spacing: 16) {
                ForEach(rows.indices, id: \.self) { rowIndex in
                    HStack(spacing: 16) {
                        ForEach(rows[rowIndex]) { digit in
                            KeypadButton(digit: digit) {
                                enteredNumber.append(digit.value)
                            }
                        }
                    }
                }
            }

            Button {
                guard !enteredNumber.isEmpty else { return }
                callManager.startCall(to: enteredNumber)
            } label: {
                Image(systemName: "phone.fill")
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 72, height: 72)
                    .background(Circle().fill(enteredNumber.isEmpty ? Color.gray : Color.green))
            }
            .disabled(enteredNumber.isEmpty)

            Spacer()
        }
        .padding()
    }
}

private struct KeypadDigit: Identifiable {
    let value: String
    let letters: String
    var id: String { value }

    init(_ value: String, _ letters: String) {
        self.value = value
        self.letters = letters
    }
}

private struct KeypadButton: View {
    let digit: KeypadDigit
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(digit.value)
                    .font(.system(size: 28))
                if !digit.letters.isEmpty {
                    Text(digit.letters)
                        .font(.system(size: 10, weight: .medium))
                        .tracking(1)
                }
            }
            .foregroundStyle(.primary)
            .frame(width: 72, height: 72)
            .background(Circle().fill(Color(.secondarySystemBackground)))
        }
    }
}
