import SwiftUI

struct AddItemSheet: View {
    var model: FloorPlanModel
    var savedObjects: [SavedStorageObject]
    var onRememberObject: (String, Double, Double, ItemColor) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var label = ""
    @State private var dimensionText = ""
    @State private var selectedColor = ItemColors.palette[0]
    @State private var parseError = false

    var body: some View {
        NavigationStack {
            Form {
                if !savedObjects.isEmpty {
                    Section {
                        ForEach(savedObjects) { object in
                            Button {
                                applySavedObject(object)
                            } label: {
                                HStack(spacing: 12) {
                                    Circle()
                                        .fill(object.colorData.color)
                                        .frame(width: 18, height: 18)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(displayName(for: object))
                                            .foregroundStyle(.primary)
                                        Text(dimensionString(object.widthFt, object.heightFt))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    Image(systemName: "plus.circle")
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        Text("Saved Objects")
                    } footer: {
                        Text("Tap one to reuse its name, dimensions, and color.")
                    }
                }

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
                    ItemColorPicker(selectedColor: $selectedColor)
                } header: {
                    Text("Color")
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
        model.addItem(label: name, widthFt: w, heightFt: h, colorData: selectedColor)
        onRememberObject(name, w, h, selectedColor)
        dismiss()
    }

    private func applySavedObject(_ object: SavedStorageObject) {
        label = object.label
        dimensionText = "\(formatNumber(object.widthFt)) x \(formatNumber(object.heightFt))"
        selectedColor = object.colorData
        parseError = false
    }

    private func dimensionString(_ w: Double, _ h: Double) -> String {
        "\(formatFt(w)) × \(formatFt(h))"
    }

    private func displayName(for object: SavedStorageObject) -> String {
        object.label.isEmpty ? "Unnamed Object" : object.label
    }

    private func formatNumber(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(value)) : String(format: "%.2f", value)
    }

    private func formatFt(_ v: Double) -> String {
        let feet = Int(v)
        let inches = Int((v - Double(feet)) * 12)
        if inches == 0 { return "\(feet)'" }
        return "\(feet)'\(inches)\""
    }
}
