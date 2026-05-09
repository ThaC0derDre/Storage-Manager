//
//  ObjectEditPopup.swift
//  StorageManager
//
//  Created by Andres Gutierrez on 5/9/26.
//

import SwiftUI

struct ObjectEditPopup: View {
    let item: StorageItem
    @Binding var nameText: String
    @Binding var widthText: String
    @Binding var heightText: String
    @Binding var colorData: ItemColor
    let errorMessage: String?
    var onCancel: () -> Void
    var onSave: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            HStack(alignment: .top, spacing: 14) {
                ObjectPreview(
                    item: item,
                    widthFt: previewWidthFt,
                    heightFt: previewHeightFt,
                    colorData: colorData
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

                VStack(alignment: .leading, spacing: 8) {
                    Text("Color")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ItemColorPicker(selectedColor: $colorData)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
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
    let colorData: ItemColor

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
                    .fill(colorData.color.opacity(0.35))
                    .frame(width: previewWidth, height: previewHeight)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(colorData.color, lineWidth: 2)
                    )
                    .shadow(color: colorData.color.opacity(0.28), radius: 8, x: 0, y: 4)
                    .animation(.spring(response: 0.28, dampingFraction: 0.82), value: widthFt)
                    .animation(.spring(response: 0.28, dampingFraction: 0.82), value: heightFt)
            }
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.82), value: widthFt)
        .animation(.spring(response: 0.28, dampingFraction: 0.82), value: heightFt)
    }
}
