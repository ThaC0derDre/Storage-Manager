import Foundation

@Observable
final class PlanStore {
    private(set) var plans: [StoragePlan] = []
    private(set) var savedObjects: [SavedStorageObject] = []

    private let fileURL: URL
    private let objectsFileURL: URL

    init(fileManager: FileManager = .default) {
        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        let directoryURL = baseURL.appendingPathComponent("StorageManager", isDirectory: true)
        try? fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        self.fileURL = directoryURL.appendingPathComponent("plans.json")
        self.objectsFileURL = directoryURL.appendingPathComponent("objects.json")
        load()
        loadSavedObjects()
    }

    var sortedPlans: [StoragePlan] {
        plans.sorted { lhs, rhs in
            if lhs.updatedAt == rhs.updatedAt {
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
            return lhs.updatedAt > rhs.updatedAt
        }
    }

    var sortedSavedObjects: [SavedStorageObject] {
        savedObjects.sorted { lhs, rhs in
            if lhs.updatedAt == rhs.updatedAt {
                return displayName(for: lhs).localizedCaseInsensitiveCompare(displayName(for: rhs)) == .orderedAscending
            }
            return lhs.updatedAt > rhs.updatedAt
        }
    }

    func model(for plan: StoragePlan) -> FloorPlanModel {
        FloorPlanModel(plan: plan) { [weak self] updatedPlan in
            self?.save(updatedPlan)
        }
    }

    func createPlan(name: String, width: Double, height: Double) -> FloorPlanModel {
        let model = FloorPlanModel(name: name, unitWidth: width, unitHeight: height) { [weak self] plan in
            self?.save(plan)
        }
        save(model.plan)
        return model
    }

    func save(_ plan: StoragePlan) {
        if let index = plans.firstIndex(where: { $0.id == plan.id }) {
            plans[index] = plan
        } else {
            plans.append(plan)
        }
        persist()
    }

    func delete(_ plan: StoragePlan) {
        plans.removeAll { $0.id == plan.id }
        persist()
    }

    func rememberObject(label: String, widthFt: Double, heightFt: Double, colorData: ItemColor) {
        let cleanLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let now = Date()

        if let index = savedObjects.firstIndex(where: {
            normalized($0.label) == normalized(cleanLabel)
                && abs($0.widthFt - widthFt) < 0.001
                && abs($0.heightFt - heightFt) < 0.001
        }) {
            savedObjects[index].label = cleanLabel
            savedObjects[index].colorData = colorData
            savedObjects[index].updatedAt = now
        } else {
            savedObjects.append(
                SavedStorageObject(
                    label: cleanLabel,
                    widthFt: widthFt,
                    heightFt: heightFt,
                    colorData: colorData,
                    createdAt: now,
                    updatedAt: now
                )
            )
        }

        persistSavedObjects()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        do {
            plans = try JSONDecoder.storageManager.decode([StoragePlan].self, from: data)
        } catch {
            plans = []
        }
    }

    private func loadSavedObjects() {
        guard let data = try? Data(contentsOf: objectsFileURL) else { return }
        do {
            savedObjects = try JSONDecoder.storageManager.decode([SavedStorageObject].self, from: data)
        } catch {
            savedObjects = []
        }
    }

    private func persist() {
        do {
            let data = try JSONEncoder.storageManager.encode(plans)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            assertionFailure("Failed to persist storage plans: \(error)")
        }
    }

    private func persistSavedObjects() {
        do {
            let data = try JSONEncoder.storageManager.encode(savedObjects)
            try data.write(to: objectsFileURL, options: [.atomic])
        } catch {
            assertionFailure("Failed to persist saved objects: \(error)")
        }
    }

    private func normalized(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private func displayName(for object: SavedStorageObject) -> String {
        object.label.isEmpty ? "Unnamed Object" : object.label
    }
}

private extension JSONEncoder {
    static var storageManager: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

private extension JSONDecoder {
    static var storageManager: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
