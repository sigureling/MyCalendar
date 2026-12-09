enum PageSpread {
    static func pages(at index: Int, count: Int, twoUp: Bool) -> [Int] {
        guard count > 0 else { return [] }
        let page = min(max(index, 0), count - 1)
        guard twoUp, page > 0 else { return [page] }
        let left = page % 2 == 1 ? page : page - 1
        return left + 1 < count ? [left, left + 1] : [left]
    }

    static func next(from index: Int, count: Int, twoUp: Bool) -> Int? {
        guard let last = pages(at: index, count: count, twoUp: twoUp).last, last + 1 < count else { return nil }
        return last + 1
    }

    static func previous(from index: Int, count: Int, twoUp: Bool) -> Int? {
        guard let first = pages(at: index, count: count, twoUp: twoUp).first, first > 0 else { return nil }
        return pages(at: first - 1, count: count, twoUp: twoUp).first
    }

    static func isLeft(_ page: Int, twoUp: Bool) -> Bool { twoUp && page % 2 == 1 }
}
