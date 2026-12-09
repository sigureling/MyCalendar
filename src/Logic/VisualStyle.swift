enum VisualStyle: String, Codable, CaseIterable, Equatable, Sendable, Identifiable {
    case film
    case brutal

    static let standard = VisualStyle.film

    var id: String { rawValue }

    var title: String {
        switch self {
        case .film: "胶片"
        case .brutal: "粗犷"
        }
    }

    var subtitle: String {
        switch self {
        case .film: "柯达暖金 · 富士青绿"
        case .brutal: "苏维埃乌托邦 · 构成主义红"
        }
    }
}
