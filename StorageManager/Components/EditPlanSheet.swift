//
//  EditPlanSheet.swift
//  StorageManager
//
//  Created by Andres Gutierrez on 5/9/26.
//

import SwiftUI

struct EditPlanSheet: View {
    var model: FloorPlanModel
    @Environment(\.dismiss) private var dismiss

    @State private var planNameText = ""
    @State private var roomWidthText = ""
    @State private var roomHeightText = ""
    @State private var itemLabelText = ""
    @State private var itemWidthText = ""
    @State private var itemHeightText = ""
    @State private var itemColorData = ItemColors.palette[0]
    @State private var errorMessage: String?
    @State private var itemEditErrorMessage: String?
    @State private var editingItemID: UUID?
    
    @State private var showUnsavedChangesAlert = false

    private var editingItem: StorageItem? {
        guard let editingItemID else { return nil }
        return model.items.first { $0.id == editingItemID }
    }

    private var sortedItems: [StorageItem] {
        model.items.sorted {
            displayName(for: $0).localizedCaseInsensitiveCompare(displayName(for: $1)) == .orderedAscending
        }
    }

    /// Computed property to detect unsaved changes in room and object popup fields
    private var hasUnsavedChanges: Bool {
        let planNameChanged = planNameText != model.name

        // Check room size changes
        let roomWidthChanged = (Double(roomWidthText) ?? 0) != model.unitWidth
        let roomHeightChanged = (Double(roomHeightText) ?? 0) != model.unitHeight
        
        // Check object popup changes if any
        var itemChanged = false
        if let editingItem {
            let labelChanged = itemLabelText != editingItem.label
            let widthChanged = (Double(itemWidthText) ?? 0) != editingItem.widthFt
            let heightChanged = (Double(itemHeightText) ?? 0) != editingItem.heightFt
            let colorChanged = itemColorData != editingItem.colorData
            itemChanged = labelChanged || widthChanged || heightChanged || colorChanged
        }
        
        return planNameChanged || roomWidthChanged || roomHeightChanged || itemChanged
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Form {
                    Section {
                        TextField("Plan Name", text: $planNameText)
                            .textInputAutocapitalization(.words)
                    } header: {
                        Text("Plan")
                    }

                    Section {
                        HStack(spacing: 12) {
                            DimensionField(label: "Width", text: $roomWidthText)
                            Text("×")
                                .font(.title2)
                                .foregroundStyle(.secondary)
                            DimensionField(label: "Depth", text: $roomHeightText)
                        }
                    } header: {
                        Text("Room Size")
                    } footer: {
                        Text("Room resizing keeps objects inside the room when possible.")
                    }

                    if !model.items.isEmpty {
                        Section {
                            ForEach(sortedItems) { item in
                                Button {
                                    openObjectEditor(for: item)
                                } label: {
                                    HStack(spacing: 12) {
                                        Circle()
                                            .fill(item.color)
                                            .frame(width: 14, height: 14)

                                        Text(displayName(for: item))
                                            .foregroundStyle(.primary)
                                            .multilineTextAlignment(.leading)

                                        Spacer()

                                        Text(dimensionText(for: item))
                                            .foregroundStyle(.secondary)

                                        Image(systemName: "square.and.pencil")
                                            .font(.body)
                                            .foregroundStyle(.secondary)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        } header: {
                            Text("Objects")
                        }
                    }

                    if let errorMessage {
                        Section {
                            Text(errorMessage)
                                .foregroundStyle(.red)
                        }
                    }
                }

                if let editingItem {
                    Color.black.opacity(0.28)
                        .ignoresSafeArea()

                    ObjectEditPopup(
                        item: editingItem,
                        nameText: $itemLabelText,
                        widthText: $itemWidthText,
                        heightText: $itemHeightText,
                        colorData: $itemColorData,
                        errorMessage: itemEditErrorMessage,
                        onCancel: cancelObjectEdit,
                        onSave: saveObjectEdit
                    )
                    .padding(.horizontal, 24)
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
                }
            }
            .navigationTitle("Edit Plan")
            .navigationBarTitleDisplayMode(.inline)
            // Toolbar with explicit Close(X) and Apply(Checkmark) buttons
            .toolbar {
                // Leading Close button: prompts alert if unsaved changes, else dismisses immediately
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        if hasUnsavedChanges {
                            showUnsavedChangesAlert = true
                        } else {
                            dismiss()
                        }
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .disabled(editingItemID != nil)
                }
                // Trailing Apply button: attempts to apply all changes and dismiss if successful
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        applyAllChanges()
                    } label: {
                        Image(systemName: "checkmark")
                    }
                    .disabled(editingItemID != nil)
                }
            }
            // Alert to confirm discarding unsaved changes
            .alert("Discard unsaved changes?", isPresented: $showUnsavedChangesAlert) {
                Button("Discard", role: .destructive) {
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            }
            .onAppear {
                syncPlanFields()
                syncRoomFields()
                if let editingItem {
                    syncItemFields(for: editingItem)
                }
            }
            .onChange(of: model.selectedID) { _, _ in
                if editingItemID == nil {
                    clearItemFields()
                }
            }
            .animation(.spring(response: 0.28, dampingFraction: 0.86), value: editingItemID)
        }
    }

    private func openObjectEditor(for item: StorageItem) {
        model.selectedID = item.id
        editingItemID = item.id
        itemEditErrorMessage = nil
        syncItemFields(for: item)
    }

    private func cancelObjectEdit() {
        editingItemID = nil
        itemEditErrorMessage = nil
        clearItemFields()
    }

    /// Applies room size changes, validating inputs.
    /// Shows errorMessage on validation failure and does not dismiss.
    /// If all changes succeed, clears errorMessage and dismisses.
    private func applyAllChanges() {
        // Validate and apply room size
        guard let width = Double(roomWidthText), width > 0,
              let height = Double(roomHeightText), height > 0 else {
            errorMessage = "Enter valid room dimensions."
            return
        }

        model.renamePlan(planNameText)

        // Apply room dimensions
        model.updateUnitSize(width: width, height: height)

        // Sync fields and clear errors
        syncPlanFields()
        syncRoomFields()
        clearItemFields()
        editingItemID = nil
        errorMessage = nil

        dismiss()
    }

    private func saveObjectEdit() {
        guard let editingItem else { return }
        guard let itemWidth = Double(itemWidthText), itemWidth > 0,
              let itemHeight = Double(itemHeightText), itemHeight > 0 else {
            itemEditErrorMessage = "Enter valid object dimensions."
            return
        }

        model.updateItemLabel(id: editingItem.id, label: itemLabelText)
        model.updateItemColor(id: editingItem.id, colorData: itemColorData)
        model.resizeItem(id: editingItem.id, widthFt: itemWidth, heightFt: itemHeight)
        itemEditErrorMessage = nil
        editingItemID = nil
        clearItemFields()
    }

    private func syncPlanFields() {
        planNameText = model.name
    }

    private func syncRoomFields() {
        roomWidthText = formatNumber(model.unitWidth)
        roomHeightText = formatNumber(model.unitHeight)
    }

    private func syncItemFields(for item: StorageItem) {
        itemLabelText = item.label
        itemWidthText = formatNumber(item.widthFt)
        itemHeightText = formatNumber(item.heightFt)
        itemColorData = item.colorData
    }

    private func clearItemFields() {
        itemLabelText = ""
        itemWidthText = ""
        itemHeightText = ""
        itemColorData = ItemColors.palette[0]
    }

    private func formatNumber(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(value)) : String(format: "%.2f", value)
    }

    private func displayName(for item: StorageItem) -> String {
        item.label.isEmpty ? "Unnamed Object" : item.label
    }

    private func dimensionText(for item: StorageItem) -> String {
        "\(formatNumber(item.widthFt)) × \(formatNumber(item.heightFt))"
    }
}
