import SwiftUI

struct SetupView: View {
    var onConfirm: (String, Double, Double) -> Void
    var onCancel: (() -> Void)?

    @State private var nameText = ""
    @State private var widthText = "10"
    @State private var heightText = "10"
    @State private var showError = false

    private let commonSizes: [(String, Double, Double)] = [
        ("5×5", 5, 5),
        ("5×10", 5, 10),
        ("10×10", 10, 10),
        ("10×15", 10, 15),
        ("10×20", 10, 20),
        ("10×30", 10, 30),
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()

                // Icon + Title
                VStack(spacing: 12) {
                    Image(systemName: "square.dashed")
                        .font(.system(size: 64))
                        .foregroundStyle(.secondary)

                    Text("Storage Planner")
                        .font(.largeTitle.bold())

                    Text("Set your storage unit size to get started.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Plan Name")
                        .textCase(.uppercase)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)

                    TextField("e.g. Garage Unit", text: $nameText)
                        .textInputAutocapitalization(.words)
                        .padding(12)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color(.separator), lineWidth: 1)
                        )
                }
                .padding(.horizontal)

                // Common size chips
                VStack(alignment: .leading, spacing: 10) {
                    Text("Common Sizes")
                        .textCase(.uppercase)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)

                    LazyVGrid(columns: Array(repeating: .init(.flexible()), count: 3), spacing: 10) {
                        ForEach(commonSizes, id: \.0) { label, w, h in
                            Button {
                                widthText = formatFt(w)
                                heightText = formatFt(h)
                            } label: {
                                Text(label + " ft")
                                    .font(.subheadline.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(isSelected(w, h) ? Color.accentColor : Color(.secondarySystemBackground))
                                    )
                                    .foregroundStyle(isSelected(w, h) ? .white : .primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal)

                // Manual entry
                VStack(alignment: .leading, spacing: 10) {
                    Text("Custom Size (feet)")
                        .textCase(.uppercase)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)

                    HStack(spacing: 12) {
                        DimensionField(label: "Width", text: $widthText)
                        Text("×")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        DimensionField(label: "Depth", text: $heightText)
                    }
                }
                .padding(.horizontal)

                if showError {
                    Text("Please enter valid dimensions (e.g. 10 or 10.5)")
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                Button {
                    confirm()
                } label: {
                    Text("Start Planning")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.accentColor)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .padding(.horizontal)

                Spacer()
            }
            .navigationBarHidden(onCancel == nil)
            .toolbar {
                if let onCancel {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel", action: onCancel)
                    }
                }
            }
        }
    }

    private func isSelected(_ w: Double, _ h: Double) -> Bool {
        widthText == formatFt(w) && heightText == formatFt(h)
    }

    private func formatFt(_ v: Double) -> String {
        v.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(v)) : String(v)
    }

    private func confirm() {
        guard let w = Double(widthText), let h = Double(heightText), w > 0, h > 0 else {
            showError = true
            return
        }
        showError = false
        let planName = nameText.trimmingCharacters(in: .whitespacesAndNewlines)
        onConfirm(planName.isEmpty ? "Untitled Plan" : planName, w, h)
    }
}

struct DimensionField: View {
    let label: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField(label, text: $text)
                .keyboardType(.decimalPad)
                .padding(12)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color(.separator), lineWidth: 1)
                )
        }
    }
}
