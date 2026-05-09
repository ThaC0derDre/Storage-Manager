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
    var savedObjects: [SavedStorageObject]
    var onRememberObject: (String, Double, Double, ItemColor) -> Void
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
                AddItemSheet(
                    model: model,
                    savedObjects: savedObjects,
                    onRememberObject: onRememberObject
                )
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
