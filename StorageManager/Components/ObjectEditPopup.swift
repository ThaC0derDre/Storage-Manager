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
        VStack(spacing: 20) {
            VStack(spacing: 16) {
                Text("Edit Object")
                    .font(.headline)

                ObjectPreview(
                    widthFt: previewWidthFt,
                    heightFt: previewHeightFt,
                    colorData: colorData
                )
                .frame(width: 132, height: 112)
            }
            .frame(maxWidth: .infinity)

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
                    ItemColorPicker(selectedColor: $colorData, fillsAvailableWidth: true)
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
                    .frame(height: 54)
                    .background(Color(.secondarySystemBackground))
                    .foregroundStyle(Color.accentColor)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                Button("Save", action: onSave)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(Color.accentColor)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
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

    private var previewWidthFt: Double {
        guard let width = Double(widthText), width > 0 else { return item.widthFt }
        return width
    }

    private var previewHeightFt: Double {
        guard let height = Double(heightText), height > 0 else { return item.heightFt }
        return height
    }
}

struct ObjectPreview: View {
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
