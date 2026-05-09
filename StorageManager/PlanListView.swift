import SwiftUI

struct PlanListView: View {
    var store: PlanStore
    var onOpen: (FloorPlanModel) -> Void
    var onCreateNew: () -> Void

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.sortedPlans) { plan in
                    Button {
                        onOpen(store.model(for: plan))
                    } label: {
                        PlanRow(plan: plan)
                    }
                    .buttonStyle(.plain)
                    .swipeActions {
                        Button(role: .destructive) {
                            store.delete(plan)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            }
            .navigationTitle("Storage Plans")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        onCreateNew()
                    } label: {
                        Label("New Plan", systemImage: "plus")
                    }
                }
            }
            .overlay {
                if store.plans.isEmpty {
                    ContentUnavailableView(
                        "No Plans",
                        systemImage: "square.dashed",
                        description: Text("Create a storage plan to start arranging your items.")
                    )
                }
            }
        }
    }
}

private struct PlanRow: View {
    let plan: StoragePlan

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(plan.name)
                .font(.headline)

            HStack(spacing: 12) {
                Label("\(format(plan.unitWidth)) × \(format(plan.unitHeight)) ft", systemImage: "ruler")
                Label("\(plan.items.count) item\(plan.items.count == 1 ? "" : "s")", systemImage: "shippingbox")
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            Text("Edited \(plan.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }

    private func format(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(value)) : String(format: "%.1f", value)
    }
}
