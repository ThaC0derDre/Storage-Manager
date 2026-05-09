import Foundation

@Observable
final class PlanStore {
    private(set) var plans: [StoragePlan] = []

    private let fileURL: URL

    init(fileManager: FileManager = .default) {
        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        let directoryURL = baseURL.appendingPathComponent("StorageManager", isDirectory: true)
        try? fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        self.fileURL = directoryURL.appendingPathComponent("plans.json")
        load()
    }

    var sortedPlans: [StoragePlan] {
        plans.sorted { lhs, rhs in
            if lhs.updatedAt == rhs.updatedAt {
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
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

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        do {
            plans = try JSONDecoder.storageManager.decode([StoragePlan].self, from: data)
        } catch {
            plans = []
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
