import Foundation

enum PlaceScope: Hashable, Sendable {
    case country(String?)
    case ukRegion(String)

    func contains(_ place: Place) -> Bool {
        switch self {
        case .country(let code): place.countryCode == code
        case .ukRegion(let region): place.countryCode == PlaceGrouping.uk && place.region == region
        }
    }

    var title: String {
        switch self {
        case .country(let code): PlaceGrouping.countryName(code)
        case .ukRegion(let region): PlaceGrouping.ukRegionNames[region] ?? region
        }
    }
}

struct PlaceGroup: Identifiable, Equatable, Sendable {
    var scope: PlaceScope
    var places: [Place]
    var subgroups: [PlaceGroup] = []
    var loosePlaces: [Place]

    var id: PlaceScope { scope }
    var title: String { scope.title }
}

enum PlaceGrouping {
    static let uk = "GB"
    static let ukRegions = ["England", "Scotland", "Wales", "Northern Ireland"]
    static let ukRegionNames = ["England": "英格兰", "Scotland": "苏格兰", "Wales": "威尔士", "Northern Ireland": "北爱尔兰"]

    private static let locale = Locale(identifier: "zh-Hans")

    static func countryName(_ code: String?) -> String {
        guard let code else { return "未识别国家" }
        return locale.localizedString(forRegionCode: code) ?? code
    }

    static func normalizedCountry(_ code: String?) -> String? {
        guard let code = code?.trimmingCharacters(in: .whitespaces).uppercased(),
              code.count == 2, code.allSatisfy({ $0.isASCII && $0.isLetter }) else { return nil }
        return code
    }

    static func normalizedUKRegion(_ text: String?, countryCode: String?) -> String? {
        guard countryCode == uk, let text = text?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
        return ukRegions.first {
            text.caseInsensitiveCompare($0) == .orderedSame || text == ukRegionNames[$0]
        }
    }

    static func needsLookup(_ place: Place) -> Bool {
        place.countryCode == nil || (place.countryCode == uk && place.region == nil)
    }

    static func groups(_ places: [Place]) -> [PlaceGroup] {
        let byCountry = Dictionary(grouping: places, by: \.countryCode)
        let codes = byCountry.keys.sorted { a, b in
            switch (a, b) {
            case (nil, _): false
            case (_, nil): true
            case let (a?, b?): countryName(a).compare(countryName(b), locale: locale) == .orderedAscending
            }
        }
        return codes.map { code in
            let members = byCountry[code] ?? []
            guard code == uk else {
                return PlaceGroup(scope: .country(code), places: members, loosePlaces: members)
            }
            let subgroups = ukRegions.compactMap { region -> PlaceGroup? in
                let inRegion = members.filter { $0.region == region }
                return inRegion.isEmpty ? nil : PlaceGroup(scope: .ukRegion(region), places: inRegion, loosePlaces: inRegion)
            }
            return PlaceGroup(scope: .country(code), places: members, subgroups: subgroups,
                              loosePlaces: members.filter { !ukRegions.contains($0.region ?? "") })
        }
    }
}

extension Place {
    var countryTitle: String? {
        guard let countryCode else { return nil }
        let country = PlaceGrouping.countryName(countryCode)
        guard let region, let name = PlaceGrouping.ukRegionNames[region] else { return country }
        return "\(country) · \(name)"
    }
}
