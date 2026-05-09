//
//  ContentView.swift
//  StorageManager
//
//  Created by Andres Gutierrez on 5/8/26.
//

import SwiftUI

struct ContentView: View {
    @State private var model: FloorPlanModel?

    var body: some View {
        if let model {
            FloorPlanView(model: model)
        } else {
            SetupView { width, height in
                model = FloorPlanModel(unitWidth: width, unitHeight: height)
            }
        }
    }
}
#Preview {
    ContentView()
}
