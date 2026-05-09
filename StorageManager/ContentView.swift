//
//  ContentView.swift
//  StorageManager
//
//  Created by Andres Gutierrez on 5/8/26.
//

import SwiftUI

struct ContentView: View {
    @State private var store = PlanStore()
    @State private var model: FloorPlanModel?
    @State private var isCreatingPlan = false

    var body: some View {
        if let model {
            FloorPlanView(
                model: model,
                onClose: store.plans.count > 1 ? {
                    self.model = nil
                    isCreatingPlan = false
                } : nil
            )
        } else if isCreatingPlan || store.plans.isEmpty {
            SetupView { name, width, height in
                model = store.createPlan(name: name, width: width, height: height)
                isCreatingPlan = false
            } onCancel: {
                isCreatingPlan = false
            }
        } else if store.plans.count == 1, let plan = store.sortedPlans.first {
            PlanListView(store: store) { selectedModel in
                model = selectedModel
            } onCreateNew: {
                isCreatingPlan = true
            }
            .onAppear {
                model = store.model(for: plan)
            }
        } else {
            PlanListView(store: store) { selectedModel in
                model = selectedModel
            } onCreateNew: {
                isCreatingPlan = true
            }
        }
    }
}
#Preview {
    ContentView()
}
