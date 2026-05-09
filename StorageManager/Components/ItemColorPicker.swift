import SwiftUI

struct ItemColorPicker: View {
    @Binding var selectedColor: ItemColor

    var body: some View {
        HStack(spacing: 12) {
            ForEach(ItemColors.palette, id: \.self) { color in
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
            }
        }
    }
}
