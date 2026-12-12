import SwiftUI

struct FigureStrip: View {
    @Environment(\.paperTheme) private var theme
    let path: String
    @State private var images: [CGImage] = []

    var body: some View {
        Group {
            if !images.isEmpty {
                let shape = RoundedRectangle(cornerRadius: theme.smallRadius, style: .continuous)
                HStack(spacing: PaperStyle.s2) {
                    ForEach(images.indices, id: \.self) { index in
                        Image(decorative: images[index], scale: 2)
                            .resizable()
                            .scaledToFit()
                            .frame(height: 108)
                            .background(theme.surface)
                            .clipShape(shape)
                            .overlay(shape.strokeBorder(theme.subtleLine, lineWidth: theme.borderWidth))
                            .shadow(color: theme.isBrutal ? .clear : theme.shadow.opacity(0.6), radius: 2, y: 1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .clipped()
                .padding(.top, 6)
            }
        }
        .task(id: path) { images = await FigureStore.shared.figures(path) }
    }
}
