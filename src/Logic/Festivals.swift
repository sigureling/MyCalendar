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

    private static let fixed: [String?] = {
        var table = [String?](repeating: nil, count: 13 * 32)
        func set(_ month: Int, _ day: Int, _ name: String) { table[month * 32 + day] = name }
        set(1, 1, "元旦"); set(2, 14, "情人节"); set(3, 8, "妇女节"); set(3, 12, "植树节")
        set(4, 1, "愚人节"); set(5, 1, "劳动节"); set(5, 4, "青年节"); set(6, 1, "儿童节")
        set(7, 1, "建党节"); set(8, 1, "建军节"); set(9, 10, "教师节"); set(10, 1, "国庆节")
        set(10, 31, "万圣夜"); set(12, 24, "平安夜"); set(12, 25, "圣诞节")
        return table
    }()
}
