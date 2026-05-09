import SwiftUI

// MARK: - Data Model

enum FloorPlanDefaults {
    static let snapIncrement = 0.25
}

struct StorageItem: Identifiable, Codable {
    var id = UUID()
    var label: String
    var widthFt: Double   // real-world feet
    var heightFt: Double  // real-world feet
    var position: CGPoint // top-left corner, in feet from unit origin
    var colorData: ItemColor

    var color: Color {
        colorData.color
    }
}

struct SavedStorageObject: Identifiable, Codable, Equatable {
    var id = UUID()
    var label: String
    var widthFt: Double
    var heightFt: Double
    var colorData: ItemColor
    var createdAt = Date()
    var updatedAt = Date()
}

struct StoragePlan: Identifiable, Codable {
    var id = UUID()
    var name: String
    var unitWidth: Double
    var unitHeight: Double
    var items: [StorageItem] = []
    var selectedID: UUID?
    var snapIncrement: Double = FloorPlanDefaults.snapIncrement
    var createdAt = Date()
    var updatedAt = Date()
}

struct ItemColor: Codable, Equatable, Hashable {
    var red: Double
    var green: Double
    var blue: Double
    var opacity: Double = 1.0

    var color: Color {
        Color(red: red, green: green, blue: blue, opacity: opacity)
    }
}

@Observable
class FloorPlanModel {
    var id: UUID
    var name: String

    // Storage unit dimensions in feet
    var unitWidth: Double
    var unitHeight: Double

    // Items placed inside the unit
    var items: [StorageItem] = []

    // Selected item ID
    var selectedID: UUID?

    // Snap grid increment in feet (0.25 = 3")
    var snapIncrement: Double = FloorPlanDefaults.snapIncrement
    var createdAt: Date
    var updatedAt: Date

    @ObservationIgnored
    private var onSave: ((StoragePlan) -> Void)?

    init(name: String, unitWidth: Double, unitHeight: Double, onSave: ((StoragePlan) -> Void)? = nil) {
        let now = Date()
        self.id = UUID()
        self.name = FloorPlanModel.cleanName(name, fallback: "Untitled Plan")
        self.unitWidth = unitWidth
        self.unitHeight = unitHeight
        self.createdAt = now
        self.updatedAt = now
        self.onSave = onSave
    }

    init(plan: StoragePlan, onSave: ((StoragePlan) -> Void)? = nil) {
        self.id = plan.id
        self.name = plan.name
        self.unitWidth = plan.unitWidth
        self.unitHeight = plan.unitHeight
        self.items = plan.items
        self.selectedID = plan.selectedID
        self.snapIncrement = FloorPlanDefaults.snapIncrement
        self.createdAt = plan.createdAt
        self.updatedAt = plan.updatedAt
        self.onSave = onSave
    }

    var plan: StoragePlan {
        StoragePlan(
            id: id,
            name: name,
            unitWidth: unitWidth,
            unitHeight: unitHeight,
            items: items,
            selectedID: selectedID,
            snapIncrement: snapIncrement,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    // MARK: - Computed

    var unitAreaSqFt: Double {
        unitWidth * unitHeight
    }

    var usedAreaSqFt: Double {
        items.reduce(0) { $0 + $1.widthFt * $1.heightFt }
    }

    var remainingAreaSqFt: Double {
        unitAreaSqFt - usedAreaSqFt
    }

    var selectedItem: StorageItem? {
        guard let selectedID else { return nil }
        return items.first { $0.id == selectedID }
    }

    // MARK: - Mutations

    func renamePlan(_ newName: String) {
        name = FloorPlanModel.cleanName(newName, fallback: name)
        save()
    }

    func updateUnitSize(width: Double, height: Double) {
        unitWidth = max(snap(width), snapIncrement)
        unitHeight = max(snap(height), snapIncrement)

        for item in items {
            resizeItem(id: item.id, widthFt: item.widthFt, heightFt: item.heightFt, autosave: false)
            moveItem(id: item.id, to: item.position, autosave: false)
        }
        save()
    }

    func addItem(label: String, widthFt: Double, heightFt: Double, colorData: ItemColor = ItemColors.next()) {
        let item = StorageItem(
            label: label,
            widthFt: min(max(widthFt, .leastNonzeroMagnitude), unitWidth),
            heightFt: min(max(heightFt, .leastNonzeroMagnitude), unitHeight),
            position: CGPoint(x: 0, y: 0),
            colorData: colorData
        )
        items.append(item)
        selectedID = item.id
        save()
    }

    func removeItem(id: UUID) {
        items.removeAll { $0.id == id }
        if selectedID == id { selectedID = nil }
        save()
    }

    func moveItem(id: UUID, to newPosition: CGPoint, autosave: Bool = true) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var item = items[index]

        // Snap to grid
        let snapped = CGPoint(
            x: (newPosition.x / snapIncrement).rounded() * snapIncrement,
            y: (newPosition.y / snapIncrement).rounded() * snapIncrement
        )

        // Clamp to unit bounds
        let clampedX = max(0, min(snapped.x, unitWidth - item.widthFt))
        let clampedY = max(0, min(snapped.y, unitHeight - item.heightFt))

        item.position = CGPoint(x: clampedX, y: clampedY)
        items[index] = item
        if autosave { save() }
    }

    func updateItemLabel(id: UUID, label: String) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].label = label.trimmingCharacters(in: .whitespacesAndNewlines)
        save()
    }

    func updateItemColor(id: UUID, colorData: ItemColor) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].colorData = colorData
        save()
    }

    func resizeItem(id: UUID, widthFt: Double, heightFt: Double, autosave: Bool = true) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var item = items[index]

        let maxWidth = max(.leastNonzeroMagnitude, unitWidth - item.position.x)
        let maxHeight = max(.leastNonzeroMagnitude, unitHeight - item.position.y)
        item.widthFt = min(max(widthFt, .leastNonzeroMagnitude), maxWidth)
        item.heightFt = min(max(heightFt, .leastNonzeroMagnitude), maxHeight)
        items[index] = item
        if autosave { save() }
    }

    // Returns true if item overflows or overlaps another item
    func hasConflict(_ item: StorageItem) -> Bool {
        let r1 = CGRect(x: item.position.x, y: item.position.y,
                        width: item.widthFt, height: item.heightFt)
        for other in items where other.id != item.id {
            let r2 = CGRect(x: other.position.x, y: other.position.y,
                            width: other.widthFt, height: other.heightFt)
            if r1.intersects(r2) { return true }
        }
        // Out of bounds
        if item.position.x < 0 || item.position.y < 0 { return true }
        if item.position.x + item.widthFt > unitWidth { return true }
        if item.position.y + item.heightFt > unitHeight { return true }
        return false
    }

    private func snap(_ value: Double) -> Double {
        (value / snapIncrement).rounded() * snapIncrement
    }

    private func save() {
        updatedAt = Date()
        onSave?(plan)
    }

    private static func cleanName(_ value: String, fallback: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallback : trimmed
    }
}

// MARK: - Dimension Parser

/// Parses strings like "5'2\" x 3'2\"", "5.5x3", "10 x 8", "5'x3'"
struct DimensionParser {
    static func parse(_ input: String) -> (Double, Double)? {
        let cleaned = input
            .lowercased()
            .replacingOccurrences(of: "\"", with: "")
            .replacingOccurrences(of: "\u{2033}", with: "") // double prime
        
        // Split on 'x' or '×'
        let parts = cleaned.components(separatedBy: CharacterSet(charactersIn: "x×"))
        guard parts.count == 2 else { return nil }

        guard let w = parseSingle(parts[0].trimmingCharacters(in: .whitespaces)),
              let h = parseSingle(parts[1].trimmingCharacters(in: .whitespaces))
        else { return nil }

        return (w, h)
    }

    // Parses "5'2", "5'", "5.5", "5 2", "10"
    private static func parseSingle(_ s: String) -> Double? {
        // Has feet marker
        if s.contains("'") {
            let feetParts = s.components(separatedBy: "'")
            let feet = Double(feetParts[0].trimmingCharacters(in: .whitespaces)) ?? 0
            let inchesStr = feetParts.count > 1 ? feetParts[1].trimmingCharacters(in: .whitespaces) : ""
            let inches = Double(inchesStr) ?? 0
            return feet + inches / 12.0
        }
        // Plain decimal or integer
        return Double(s)
    }
}

// MARK: - Item Color Palette

enum ItemColors {
    static let palette: [ItemColor] = [
        ItemColor(red: 0.36, green: 0.61, blue: 0.84),
        ItemColor(red: 0.95, green: 0.61, blue: 0.31),
        ItemColor(red: 0.42, green: 0.75, blue: 0.55),
        ItemColor(red: 0.85, green: 0.45, blue: 0.45),
        ItemColor(red: 0.65, green: 0.50, blue: 0.85),
        ItemColor(red: 0.33, green: 0.73, blue: 0.76),
        ItemColor(red: 0.92, green: 0.78, blue: 0.36),
    ]
    static var _index = 0

    static func next() -> ItemColor {
        let color = palette[_index % palette.count]
        _index += 1
        return color
    }
}
