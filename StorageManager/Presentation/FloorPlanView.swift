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
    var onClose: () -> Void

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
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        onClose()
                    } label: {
                        Label("Plans", systemImage: "line.3.horizontal")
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
            itemChanged = labelChanged || widthChanged || heightChanged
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
    }

    private func clearItemFields() {
        itemLabelText = ""
        itemWidthText = ""
        itemHeightText = ""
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

// MARK: - Object Edit Popup

struct ObjectEditPopup: View {
    let item: StorageItem
    @Binding var nameText: String
    @Binding var widthText: String
    @Binding var heightText: String
    let errorMessage: String?
    var onCancel: () -> Void
    var onSave: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            HStack(alignment: .top, spacing: 14) {
                ObjectPreview(
                    item: item,
                    widthFt: previewWidthFt,
                    heightFt: previewHeightFt
                )
                    .frame(width: 96, height: 96)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Edit Object")
                        .font(.headline)
                    Text(displayName)
                        .font(.title3.weight(.semibold))
                        .lineLimit(2)
                    Text("\(formatNumber(previewWidthFt)) × \(formatNumber(previewHeightFt)) ft")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }

            VStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Name")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("Object Name", text: $nameText)
                        .textInputAutocapitalization(.words)
                        .padding(12)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color(.separator), lineWidth: 1)
                        )
                }

                HStack(spacing: 12) {
                    DimensionField(label: "Width", text: $widthText)
                    Text("×")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    DimensionField(label: "Depth", text: $heightText)
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 12) {
                Button("Cancel", action: onCancel)
                    .frame(maxWidth: .infinity)
                    .buttonStyle(.bordered)

                Button("Save", action: onSave)
                    .frame(maxWidth: .infinity)
                    .buttonStyle(.borderedProminent)
            }
            .controlSize(.large)
        }
        .padding(20)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 24, x: 0, y: 14)
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.35), lineWidth: 1)
        )
    }

    private var displayName: String {
        let trimmedName = nameText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedName.isEmpty ? "Unnamed Object" : trimmedName
    }

    private var previewWidthFt: Double {
        guard let width = Double(widthText), width > 0 else { return item.widthFt }
        return width
    }

    private var previewHeightFt: Double {
        guard let height = Double(heightText), height > 0 else { return item.heightFt }
        return height
    }

    private func formatNumber(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(value)) : String(format: "%.2f", value)
    }
}

struct ObjectPreview: View {
    let item: StorageItem
    let widthFt: Double
    let heightFt: Double

    var body: some View {
        GeometryReader { geometry in
            let maxSide = min(geometry.size.width, geometry.size.height)
            let ratio = max(widthFt, heightFt)
            let previewWidth = maxSide * CGFloat(widthFt / ratio)
            let previewHeight = maxSide * CGFloat(heightFt / ratio)

            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(.secondarySystemBackground))

                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(item.color.opacity(0.35))
                    .frame(width: previewWidth, height: previewHeight)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(item.color, lineWidth: 2)
                    )
                    .shadow(color: item.color.opacity(0.28), radius: 8, x: 0, y: 4)
                    .animation(.spring(response: 0.28, dampingFraction: 0.82), value: widthFt)
                    .animation(.spring(response: 0.28, dampingFraction: 0.82), value: heightFt)
            }
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.82), value: widthFt)
        .animation(.spring(response: 0.28, dampingFraction: 0.82), value: heightFt)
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
