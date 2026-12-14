enum Festivals {

    static func gregorian(month: Int, day: Int, weekdayIndex: Int) -> String? {
        if let name = fixed[month * 32 + day] { return name }
        return switch (month, day, weekdayIndex) {
        case (5, 8...14, 6): "母亲节"
        case (6, 15...21, 6): "父亲节"
        case (11, 22...28, 3): "感恩节"
        default: nil
        }
    }

    private static let fixed: [Int: String] = [
        1 * 32 + 1: "元旦", 2 * 32 + 14: "情人节", 3 * 32 + 8: "妇女节", 3 * 32 + 12: "植树节",
        4 * 32 + 1: "愚人节", 5 * 32 + 1: "劳动节", 5 * 32 + 4: "青年节", 6 * 32 + 1: "儿童节",
        7 * 32 + 1: "建党节", 8 * 32 + 1: "建军节", 9 * 32 + 10: "教师节", 10 * 32 + 1: "国庆节",
        10 * 32 + 31: "万圣夜", 12 * 32 + 24: "平安夜", 12 * 32 + 25: "圣诞节",
    ]
}
