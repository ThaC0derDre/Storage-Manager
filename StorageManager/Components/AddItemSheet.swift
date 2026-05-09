import SwiftUI

struct AddItemSheet: View {
    var model: FloorPlanModel
    @Environment(\.dismiss) private var dismiss

    @State private var label = ""
    @State private var dimensionText = ""
    @State private var parseError = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("e.g. Dresser, Couch, Boxes", text: $label)
                } header: {
                    Text("Item Name (optional)")
                }

                Section {
                    TextField("e.g. 5'2\" x 3'2\" or 4x2.5", text: $dimensionText)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)

                    if parseError {
                        Text("Couldn't parse dimensions. Try: 5'2\" x 3'2\" or 4x2.5")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                } header: {
                    Text("Dimensions (W × D)")
                } footer: {
                    Text("Use feet and inches like 5'6\" x 2'0\", or decimal feet like 5.5 x 2.")
                }

                Section {
                    Button("Add Item") {
                        addItem()
                    }
                    .frame(maxWidth: .infinity)
                    .disabled(dimensionText.isEmpty)
                }
            }
            .navigationTitle("Add Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func addItem() {
        guard let (w, h) = DimensionParser.parse(dimensionText) else {
            parseError = true
            return
        }
        let name = label.isEmpty ? dimensionString(w, h) : label
        model.addItem(label: name, widthFt: w, heightFt: h)
        dismiss()
    }

    private func dimensionString(_ w: Double, _ h: Double) -> String {
        "\(formatFt(w)) × \(formatFt(h))"
    }

    private func formatFt(_ v: Double) -> String {
        let feet = Int(v)
        let inches = Int((v - Double(feet)) * 12)
        if inches == 0 { return "\(feet)'" }
        return "\(feet)'\(inches)\""
    }
}
