enum MapLook: String, CaseIterable, Identifiable {
    case standard, hybrid

    var id: String { rawValue }

    var title: String { self == .standard ? "标准" : "卫星" }
}
