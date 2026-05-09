import SwiftUI

// MARK: - Scale Helper

/// Converts between real-world feet and screen points
struct Scale {
    let pointsPerFoot: CGFloat

    func toPoints(_ feet: Double) -> CGFloat { CGFloat(feet) * pointsPerFoot }
    func toFeet(_ points: CGFloat) -> Double { Double(points) / Double(pointsPerFoot) }
    func toSize(_ w: Double, _ h: Double) -> CGSize {
        CGSize(width: toPoints(w), height: toPoints(h))
    }
    func toRect(_ item: StorageItem) -> CGRect {
        CGRect(
            x: toPoints(item.position.x),
            y: toPoints(item.position.y),
            width: toPoints(item.widthFt),
            height: toPoints(item.heightFt)
        )
    }
}

// MARK: - Floor Plan View

struct FloorPlanView: View {
    var model: FloorPlanModel
    var onClose: (() -> Void)?

    @State private var showAddItem = false
    @State private var showEditPlan = false
    @State private var showDeleteConfirm = false
    @State private var deleteTarget: UUID?
    @State private var magnification: CGFloat = 1.0
    @State private var baseScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var baseOffset: CGSize = .zero

    // Drag state per item
    @State private var dragOffsets: [UUID: CGSize] = [:]

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                let scale = computeScale(in: geo.size)

                ZStack(alignment: .topLeading) {
                    // Background
                    Color(.systemGroupedBackground).ignoresSafeArea()

                    // Pannable / zoomable canvas
                    ScrollView([.horizontal, .vertical], showsIndicators: false) {
                        ZStack(alignment: .topLeading) {
                            CanvasView(model: model, scale: scale, dragOffsets: $dragOffsets)
                                .frame(
                                    width: scale.toPoints(model.unitWidth) + 80,
                                    height: scale.toPoints(model.unitHeight) + 80
                                )
                        }
                        .padding(40)
                    }
                }
            }
            .navigationTitle(model.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack {
                        Button {
                            showEditPlan = true
                        } label: {
                            Label("Edit", systemImage: "slider.horizontal.3")
                        }

                        Button {
                            showAddItem = true
                        } label: {
                            Label("Add Item", systemImage: "plus")
                        }
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    HStack {
                        if let onClose {
                            Button {
                                onClose()
                            } label: {
                                Label("Plans", systemImage: "chevron.left")
                            }
                        }

                        if let id = model.selectedID {
                            Button(role: .destructive) {
                                deleteTarget = id
                                showDeleteConfirm = true
                            } label: {
                                Label("Delete", systemImage: "trash")
                                    .foregroundStyle(.red)
                            }
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                StatsBar(model: model)
            }
            .sheet(isPresented: $showAddItem) {
                AddItemSheet(model: model)
            }
            .sheet(isPresented: $showEditPlan) {
                EditPlanSheet(model: model)
            }
            .confirmationDialog("Delete this item?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let id = deleteTarget { model.removeItem(id: id) }
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    /// Fit the unit in the screen with some padding
    private func computeScale(in size: CGSize) -> Scale {
        let padding: CGFloat = 100
        let ptW = (size.width - padding) / CGFloat(model.unitWidth)
        let ptH = (size.height - padding) / CGFloat(model.unitHeight)
        let base = min(ptW, ptH)
        return Scale(pointsPerFoot: max(base, 20))
    }
}

// MARK: - Edit Plan Sheet

struct EditPlanSheet: View {
    var model: FloorPlanModel
    @Environment(\.dismiss) private var dismiss

    @State private var planNameText = ""
    @State private var roomWidthText = ""
    @State private var roomHeightText = ""
    @State private var itemLabelText = ""
    @State private var itemWidthText = ""
    @State private var itemHeightText = ""
    @State private var errorMessage: String?
    
    @State private var showUnsavedChangesAlert = false

    var selectedItem: StorageItem? {
        model.selectedItem
    }

    /// Computed property to detect unsaved changes in room and selected item fields
    private var hasUnsavedChanges: Bool {
        let planNameChanged = planNameText != model.name

        // Check room size changes
        let roomWidthChanged = (Double(roomWidthText) ?? 0) != model.unitWidth
        let roomHeightChanged = (Double(roomHeightText) ?? 0) != model.unitHeight
        
        // Check selected item changes if any
        var itemChanged = false
        if let selectedItem {
            let labelChanged = itemLabelText != selectedItem.label
            let widthChanged = (Double(itemWidthText) ?? 0) != selectedItem.widthFt
            let heightChanged = (Double(itemHeightText) ?? 0) != selectedItem.heightFt
            itemChanged = labelChanged || widthChanged || heightChanged
        } else {
            // If no selected item but fields have data, consider changed
            itemChanged = !(itemLabelText.isEmpty && itemWidthText.isEmpty && itemHeightText.isEmpty)
        }
        
        return planNameChanged || roomWidthChanged || roomHeightChanged || itemChanged
    }

    var body: some View {
        NavigationStack {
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
                        Picker("Selected Object", selection: selectedObjectBinding) {
                            Text("None").tag(UUID?.none)
                            ForEach(model.items) { item in
                                Text(item.label.isEmpty ? "Unnamed Object" : item.label)
                                    .tag(Optional(item.id))
                            }
                        }

                        if selectedItem != nil {
                            TextField("Object Name", text: $itemLabelText)

                            HStack(spacing: 12) {
                                DimensionField(label: "Width", text: $itemWidthText)
                                Text("×")
                                    .font(.title2)
                                    .foregroundStyle(.secondary)
                                DimensionField(label: "Depth", text: $itemHeightText)
                            }
                        } else {
                            Text("Select an object from the list or tap one on the plan.")
                                .foregroundStyle(.secondary)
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
                }
                // Trailing Apply button: attempts to apply all changes and dismiss if successful
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        applyAllChanges()
                    } label: {
                        Image(systemName: "checkmark")
                    }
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
                syncSelectedItemFields()
            }
            .onChange(of: model.selectedID) { _, _ in
                syncSelectedItemFields()
            }
        }
    }

    private var selectedObjectBinding: Binding<UUID?> {
        Binding(
            get: { model.selectedID },
            set: { newValue in
                model.selectedID = newValue
                syncSelectedItemFields()
            }
        )
    }

    /// Applies room size and selected item changes, validating inputs.
    /// Shows errorMessage on validation failure and does not dismiss.
    /// If all changes succeed, clears errorMessage and dismisses.
    private func applyAllChanges() {
        // Validate and apply room size
        guard let width = Double(roomWidthText), width > 0,
              let height = Double(roomHeightText), height > 0 else {
            errorMessage = "Enter valid room dimensions."
            return
        }

        // Validate selected item dimensions if any
        if let selectedItem {
            guard let itemWidth = Double(itemWidthText), itemWidth > 0,
                  let itemHeight = Double(itemHeightText), itemHeight > 0 else {
                errorMessage = "Enter valid object dimensions."
                return
            }
            // Apply item label and size changes
            model.updateItemLabel(id: selectedItem.id, label: itemLabelText)
            model.resizeItem(id: selectedItem.id, widthFt: itemWidth, heightFt: itemHeight)
        } else {
            // No selected item, clear any item-related fields if needed
        }

        model.renamePlan(planNameText)

        // Apply room dimensions
        model.updateUnitSize(width: width, height: height)

        // Sync fields and clear errors
        syncPlanFields()
        syncRoomFields()
        syncSelectedItemFields()
        errorMessage = nil

        dismiss()
    }

    private func syncPlanFields() {
        planNameText = model.name
    }

    private func syncRoomFields() {
        roomWidthText = formatNumber(model.unitWidth)
        roomHeightText = formatNumber(model.unitHeight)
    }

    private func syncSelectedItemFields() {
        guard let selectedItem else {
            itemLabelText = ""
            itemWidthText = ""
            itemHeightText = ""
            return
        }

        itemLabelText = selectedItem.label
        itemWidthText = formatNumber(selectedItem.widthFt)
        itemHeightText = formatNumber(selectedItem.heightFt)
    }

    private func formatNumber(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(value)) : String(format: "%.2f", value)
    }
}

// MARK: - Canvas

struct CanvasView: View {
    var model: FloorPlanModel
    var scale: Scale
    @Binding var dragOffsets: [UUID: CGSize]

    var unitW: CGFloat { scale.toPoints(model.unitWidth) }
    var unitH: CGFloat { scale.toPoints(model.unitHeight) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Grid
            GridLayer(unitW: unitW, unitH: unitH, scale: scale)

            // Unit border
            Rectangle()
                .stroke(Color.primary, lineWidth: 3)
                .frame(width: unitW, height: unitH)

            // Dimension labels along edges
            UnitDimensionLabels(model: model, scale: scale)

            // Items
            ForEach(model.items) { item in
                ItemView(
                    item: item,
                    model: model,
                    scale: scale,
                    dragOffset: dragOffsets[item.id] ?? .zero,
                    onDragChanged: { offset in
                        dragOffsets[item.id] = offset
                        model.selectedID = item.id
                    },
                    onDragEnded: { offset in
                        let currentPtX = scale.toPoints(item.position.x) + offset.width
                        let currentPtY = scale.toPoints(item.position.y) + offset.height
                        let newFeetX = scale.toFeet(currentPtX)
                        let newFeetY = scale.toFeet(currentPtY)
                        model.moveItem(id: item.id, to: CGPoint(x: newFeetX, y: newFeetY))
                        dragOffsets[item.id] = .zero
                    }
                )
            }
        }
        .frame(width: unitW, height: unitH)
        .contentShape(Rectangle())
        .onTapGesture {
            model.selectedID = nil
        }
    }
}

// MARK: - Grid Layer

struct GridLayer: View {
    let unitW: CGFloat
    let unitH: CGFloat
    let scale: Scale

    var body: some View {
        Canvas { ctx, size in
            let step = scale.toPoints(1.0) // 1 ft grid
            let subStep = scale.toPoints(0.5) // 0.5 ft sub-grid

            // Sub-grid lines
            var subPath = Path()
            var x: CGFloat = 0
            while x <= unitW {
                subPath.move(to: CGPoint(x: x, y: 0))
                subPath.addLine(to: CGPoint(x: x, y: unitH))
                x += subStep
            }
            var y: CGFloat = 0
            while y <= unitH {
                subPath.move(to: CGPoint(x: 0, y: y))
                subPath.addLine(to: CGPoint(x: unitW, y: y))
                y += subStep
            }
            ctx.stroke(subPath, with: .color(.gray.opacity(0.15)), lineWidth: 0.5)

            // Major grid lines
            var majorPath = Path()
            x = 0
            while x <= unitW {
                majorPath.move(to: CGPoint(x: x, y: 0))
                majorPath.addLine(to: CGPoint(x: x, y: unitH))
                x += step
            }
            y = 0
            while y <= unitH {
                majorPath.move(to: CGPoint(x: 0, y: y))
                majorPath.addLine(to: CGPoint(x: unitW, y: y))
                y += step
            }
            ctx.stroke(majorPath, with: .color(.gray.opacity(0.3)), lineWidth: 0.8)
        }
        .frame(width: unitW, height: unitH)
    }
}

// MARK: - Unit Dimension Labels

struct UnitDimensionLabels: View {
    var model: FloorPlanModel
    var scale: Scale

    var body: some View {
        let unitW = scale.toPoints(model.unitWidth)
        let unitH = scale.toPoints(model.unitHeight)

        ZStack {
            // Width label (bottom)
            Text(feetLabel(model.unitWidth))
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .offset(x: unitW / 2, y: unitH + 18)

            // Height label (right)
            Text(feetLabel(model.unitHeight))
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .rotationEffect(.degrees(90))
                .offset(x: unitW + 24, y: unitH / 2)
        }
    }

    private func feetLabel(_ v: Double) -> String {
        let feet = Int(v)
        let inches = Int((v - Double(feet)) * 12)
        return inches == 0 ? "\(feet)'" : "\(feet)'\(inches)\""
    }
}

// MARK: - Item View

struct ItemView: View {
    let item: StorageItem
    var model: FloorPlanModel
    var scale: Scale
    var dragOffset: CGSize
    var onDragChanged: (CGSize) -> Void
    var onDragEnded: (CGSize) -> Void

    var isSelected: Bool { model.selectedID == item.id }

    var itemW: CGFloat { scale.toPoints(item.widthFt) }
    var itemH: CGFloat { scale.toPoints(item.heightFt) }
    var originX: CGFloat { scale.toPoints(item.position.x) }
    var originY: CGFloat { scale.toPoints(item.position.y) }

    // Preview position while dragging (snapped)
    var previewPosition: CGPoint {
        let rawX = scale.toFeet(originX + dragOffset.width)
        let rawY = scale.toFeet(originY + dragOffset.height)
        let snapFt = model.snapIncrement
        let snappedX = (rawX / snapFt).rounded() * snapFt
        let snappedY = (rawY / snapFt).rounded() * snapFt
        return CGPoint(
            x: scale.toPoints(max(0, min(snappedX, model.unitWidth - item.widthFt))),
            y: scale.toPoints(max(0, min(snappedY, model.unitHeight - item.heightFt)))
        )
    }

    var hasConflict: Bool { model.hasConflict(item) }

    var body: some View {
        ZStack {
            // Ghost preview while dragging
            if dragOffset != .zero {
                RoundedRectangle(cornerRadius: 4)
                    .fill(item.color.opacity(0.2))
                    .frame(width: itemW, height: itemH)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(item.color, style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                    )
                    .position(x: previewPosition.x + itemW / 2,
                              y: previewPosition.y + itemH / 2)
            }

            // Actual item
            RoundedRectangle(cornerRadius: 4)
                .fill(item.color.opacity(0.35))
                .frame(width: itemW, height: itemH)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .stroke(
                            hasConflict ? Color.red :
                            isSelected ? item.color : item.color.opacity(0.6),
                            lineWidth: isSelected ? 2.5 : 1.5
                        )
                )
                .overlay(
                    VStack(spacing: 2) {
                        Text(item.label)
                            .font(.system(size: min(itemW, itemH) * 0.18, weight: .semibold))
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                        Text(dimensionLabel)
                            .font(.system(size: min(itemW, itemH) * 0.14))
                            .foregroundStyle(.secondary)
                    }
                    .padding(4)
                )
                .position(
                    x: originX + dragOffset.width + itemW / 2,
                    y: originY + dragOffset.height + itemH / 2
                )
                .shadow(color: isSelected ? item.color.opacity(0.4) : .clear, radius: 6)
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            onDragChanged(value.translation)
                        }
                        .onEnded { value in
                            onDragEnded(value.translation)
                        }
                )
                .onTapGesture {
                    model.selectedID = item.id
                }
                .animation(.interactiveSpring(), value: dragOffset)
        }
    }

    private var dimensionLabel: String {
        "\(fmtFt(item.widthFt))×\(fmtFt(item.heightFt))"
    }

    private func fmtFt(_ v: Double) -> String {
        let feet = Int(v)
        let inches = Int((v - Double(feet)) * 12)
        return inches == 0 ? "\(feet)'" : "\(feet)'\(inches)\""
    }
}

// MARK: - Stats Bar

struct StatsBar: View {
    var model: FloorPlanModel

    var fillPct: Double {
        guard model.unitAreaSqFt > 0 else { return 0 }
        return min(model.usedAreaSqFt / model.unitAreaSqFt, 1.0)
    }

    var body: some View {
        VStack(spacing: 8) {
            // Progress bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(.systemFill))
                        .frame(height: 6)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(fillPct > 0.9 ? Color.red : Color.accentColor)
                        .frame(width: geo.size.width * fillPct, height: 6)
                        .animation(.easeInOut, value: fillPct)
                }
            }
            .frame(height: 6)

            HStack {
                Label("\(format(model.usedAreaSqFt)) ft² used", systemImage: "square.fill")
                    .font(.caption)
                Spacer()
                Label("\(format(model.remainingAreaSqFt)) ft² free", systemImage: "square.dashed")
                    .font(.caption)
                    .foregroundStyle(model.remainingAreaSqFt < 0 ? .red : .secondary)
            }
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }

    private func format(_ v: Double) -> String {
        String(format: "%.1f", v)
    }
}
