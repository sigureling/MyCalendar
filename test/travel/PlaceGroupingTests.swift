import Testing
@testable import TravelFeature

struct PlaceGroupingTests {
    func p(_ name: String, _ country: String?, _ region: String? = nil) -> Place {
        Place(name: name, latitude: 0, longitude: 0, countryCode: country, region: region)
    }

    @Test func groupsByCountryAndUKRegion() {
        let places = [p("Glencoe", "GB", "Scotland"), p("Paris", "FR"), p("London", "GB", "England"),
                      p("Snowdon", "GB", "Wales"), p("?", nil), p("Sark", "GB"), p("Bath", "GB", "England")]
        let groups = PlaceGrouping.groups(places)
        #expect(groups.last?.scope == .country(nil))
        let uk = try! #require(groups.first { $0.scope == .country("GB") })
        #expect(uk.places.count == 5)
        #expect(uk.subgroups.map(\.scope) == [.ukRegion("England"), .ukRegion("Scotland"), .ukRegion("Wales")])
        #expect(uk.subgroups[0].places.map(\.name) == ["London", "Bath"])
        #expect(uk.loosePlaces.map(\.name) == ["Sark"])
        let fr = try! #require(groups.first { $0.scope == .country("FR") })
        #expect(fr.subgroups.isEmpty && fr.loosePlaces.map(\.name) == ["Paris"])
        #expect(uk.title == "英国" && fr.title == "法国" && uk.subgroups[1].title == "苏格兰")
    }

    @Test func scopeContainsAndNormalization() {
        #expect(PlaceScope.ukRegion("Scotland").contains(p("a", "GB", "Scotland")))
        #expect(!PlaceScope.ukRegion("Scotland").contains(p("a", "IE", "Scotland")))
        #expect(PlaceScope.country("GB").contains(p("a", "GB", "Wales")))
        #expect(PlaceGrouping.normalizedUKRegion("苏格兰", countryCode: "GB") == "Scotland")
        #expect(PlaceGrouping.normalizedUKRegion("northern ireland", countryCode: "GB") == "Northern Ireland")
        #expect(PlaceGrouping.normalizedUKRegion("Bavaria", countryCode: "DE") == nil)
        #expect(PlaceGrouping.normalizedCountry(" gb ") == "GB")
        #expect(PlaceGrouping.normalizedCountry("GBR") == nil)
        #expect(PlaceGrouping.needsLookup(p("a", "GB")) && !PlaceGrouping.needsLookup(p("a", "FR")))
    }
}
