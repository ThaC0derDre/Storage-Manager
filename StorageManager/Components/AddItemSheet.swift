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
    @State private var objectSearchText = ""
    @State private var selectedObjectGroup: SavedObjectGroup?

    private var savedObjectGroups: [SavedObjectGroup] {
        let groups = Dictionary(grouping: savedObjects) { object in
            normalizedName(for: object)
        }

        return groups.values
            .map { objects in
                SavedObjectGroup(
                    name: displayName(for: objects[0]),
                    objects: objects.sorted { $0.updatedAt > $1.updatedAt }
                )
            }
            .filter { group in
                guard !objectSearchText.isEmpty else { return true }
                let searchText = objectSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
                return group.name.localizedCaseInsensitiveContains(searchText)
                    || group.objects.contains {
                        dimensionString($0.widthFt, $0.heightFt).localizedCaseInsensitiveContains(searchText)
                    }
            }
            .sorted { lhs, rhs in
                if lhs.mostRecentDate == rhs.mostRecentDate {
                    return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
                }
                return lhs.mostRecentDate > rhs.mostRecentDate
            }
    }

    var body: some View {
        NavigationStack {
            Form {
                if !savedObjects.isEmpty {
                    Section {
                        ForEach(savedObjectGroups) { group in
                            Button {
                                if let object = group.onlyObject {
                                    applySavedObject(object)
                                } else {
                                    selectedObjectGroup = group
                                }
                            } label: {
                                SavedObjectGroupRow(group: group)
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        Text("Saved Objects")
                    } footer: {
                        Text("Repeated names open a variant picker with previews and dimensions.")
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
            .searchable(text: $objectSearchText, prompt: "Search saved objects")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .sheet(item: $selectedObjectGroup) { group in
                SavedObjectVariantPicker(group: group) { object in
                    applySavedObject(object)
                    selectedObjectGroup = nil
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

    private func normalizedName(for object: SavedStorageObject) -> String {
        displayName(for: object)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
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

private struct SavedObjectGroup: Identifiable {
    let name: String
    let objects: [SavedStorageObject]

    var id: String { name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
    var onlyObject: SavedStorageObject? { objects.count == 1 ? objects[0] : nil }
    var mostRecentObject: SavedStorageObject { objects[0] }
    var mostRecentDate: Date { mostRecentObject.updatedAt }
}

private struct SavedObjectGroupRow: View {
    let group: SavedObjectGroup

    var body: some View {
        HStack(spacing: 12) {
            ObjectPreview(
                widthFt: group.mostRecentObject.widthFt,
                heightFt: group.mostRecentObject.heightFt,
                colorData: group.mostRecentObject.colorData
            )
            .frame(width: 42, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text(group.name)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: group.objects.count == 1 ? "plus.circle" : "rectangle.stack")
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }

    private var subtitle: String {
        if group.objects.count == 1 {
            return dimensionString(group.mostRecentObject.widthFt, group.mostRecentObject.heightFt)
        }

        return "\(group.objects.count) variants"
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

private struct SavedObjectVariantPicker: View {
    let group: SavedObjectGroup
    let onSelect: (SavedStorageObject) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(group.objects) { object in
                    Button {
                        onSelect(object)
                    } label: {
                        HStack(spacing: 14) {
                            ObjectPreview(
                                widthFt: object.widthFt,
                                heightFt: object.heightFt,
                                colorData: object.colorData
                            )
                            .frame(width: 74, height: 58)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(displayName(for: object))
                                    .font(.headline)
                                    .foregroundStyle(.primary)

                                Text(dimensionString(object.widthFt, object.heightFt))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)

                                Text("Updated \(object.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }

                            Spacer()

                            Image(systemName: "plus.circle")
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle(group.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func displayName(for object: SavedStorageObject) -> String {
        object.label.isEmpty ? "Unnamed Object" : object.label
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
