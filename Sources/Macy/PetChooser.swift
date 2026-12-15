import SwiftUI

struct PetChooser: View {
    @Bindable var model: Model
    var didChoose: () -> Void = {}
    @Environment(\.colorScheme) private var scheme
    @State private var hovering: PetKind?
    private var colors: Palette { Palette(dark: scheme == .dark) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Choose your pet")
                .font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(colors.ink)
            HStack(spacing: 8) {
                ForEach(PetKind.allCases) { kind in
                    choice(kind)
                }
            }
        }
    }

    private func choice(_ kind: PetKind) -> some View {
        let selected = model.pet == kind
        let preview = hovering == kind && model.animations
        return Button {
            model.pet = kind
            didChoose()
        } label: {
            VStack(spacing: 5) {
                PetSprite(kind, mood: preview ? .celebrating : .happy, animated: preview)
                    .frame(width: 64, height: 64)
                Text(kind.title)
                    .font(.system(size: 12, weight: selected ? .bold : .medium, design: .rounded))
                    .foregroundStyle(selected ? colors.green : colors.ink)
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(colors.surface, in: RoundedRectangle(cornerRadius: 13))
            .backgroundStyle(colors.surface)
            .overlay {
                RoundedRectangle(cornerRadius: 13)
                    .fill(colors.green.opacity(selected ? 0.055 : 0))
                    .strokeBorder(selected || preview ? colors.green : colors.line, lineWidth: selected ? 2 : 1)
            }
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13, weight: .bold)).foregroundStyle(colors.green)
                        .background(colors.surface, in: Circle()).padding(6)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { over in
            if over { hovering = kind }
            else if hovering == kind { hovering = nil }
        }
        .accessibilityLabel(kind.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .help("Choose the " + kind.rawValue)
    }
}
