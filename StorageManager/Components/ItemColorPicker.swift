import SwiftUI

struct ItemColorPicker: View {
    @Binding var selectedColor: ItemColor
    var fillsAvailableWidth = false

    var body: some View {
        HStack(spacing: fillsAvailableWidth ? 0 : 12) {
            ForEach(Array(ItemColors.palette.enumerated()), id: \.element) { index, color in
                Button {
                    selectedColor = color
                } label: {
                    ZStack {
                        Circle()
                            .fill(color.color)
                            .frame(width: 30, height: 30)

                        if selectedColor == color {
                            Image(systemName: "checkmark")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .shadow(radius: 2)
                        }
                    }
                    .padding(3)
                    .overlay(
                        Circle()
                            .stroke(selectedColor == color ? Color.primary : Color.clear, lineWidth: 2)
                    )
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Object color")
                .accessibilityAddTraits(selectedColor == color ? .isSelected : [])

                if fillsAvailableWidth && index < ItemColors.palette.count - 1 {
                    Spacer(minLength: 12)
                }
            }
        }
        .frame(maxWidth: fillsAvailableWidth ? .infinity : nil)
    }
}
