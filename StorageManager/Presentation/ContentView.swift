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
    @State private var didResolveInitialRoute = false

    var body: some View {
        if let model {
            FloorPlanView(
                model: model,
                savedObjects: store.sortedSavedObjects,
                onRememberObject: store.rememberObject,
                onClose: {
                    self.model = nil
                    isCreatingPlan = false
                    didResolveInitialRoute = true
                }
            )
        } else if isCreatingPlan || store.plans.isEmpty {
            SetupView(
                onConfirm: { name, width, height in
                    model = store.createPlan(name: name, width: width, height: height)
                    isCreatingPlan = false
                    didResolveInitialRoute = true
                },
                onCancel: store.plans.isEmpty ? nil : {
                    isCreatingPlan = false
                    didResolveInitialRoute = true
                }
            )
        } else if !didResolveInitialRoute, store.plans.count == 1, let plan = store.sortedPlans.first {
            PlanListView(store: store) { selectedModel in
                model = selectedModel
                didResolveInitialRoute = true
            } onCreateNew: {
                isCreatingPlan = true
                didResolveInitialRoute = true
            }
            .onAppear {
                model = store.model(for: plan)
                didResolveInitialRoute = true
            }
        } else {
            PlanListView(store: store) { selectedModel in
                model = selectedModel
                didResolveInitialRoute = true
            } onCreateNew: {
                isCreatingPlan = true
                didResolveInitialRoute = true
            }
        }
    }
}
#Preview {
    ContentView()
}
