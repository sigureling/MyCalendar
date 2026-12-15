enum VisualStyle: String, Codable, CaseIterable, Equatable, Sendable, Identifiable {
    case film
    case brutal
    case pine
    case night

    static let standard = VisualStyle.film

    var id: String { rawValue }

    var title: String {
        switch self {
        case .film: "胶片"
        case .brutal: "粗犷"
        case .pine: "松雾"
        case .night: "夜航"
        }
    }
}
