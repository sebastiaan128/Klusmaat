import Foundation

// Een woonplaats met het midden van die plaats. Net als op web slaan we nooit het exacte adres op.
struct Place: Equatable, Hashable {
    let name: String
    let latitude: Double
    let longitude: Double

    // Hemelsbrede afstand in km, net als distanceInKm() op web.
    func distanceKm(toLatitude latitude: Double?, longitude: Double?) -> Double? {
        guard let latitude, let longitude else { return nil }
        let radians = { (degrees: Double) in degrees * .pi / 180 }
        let dLat = radians(latitude - self.latitude)
        let dLon = radians(longitude - self.longitude)
        let h = sin(dLat / 2) * sin(dLat / 2)
            + cos(radians(self.latitude)) * cos(radians(latitude)) * sin(dLon / 2) * sin(dLon / 2)
        return ((6371 * 2 * asin(sqrt(h))) * 1000).rounded() / 1000
    }
}

// Zoekt plaatsen op via de PDOK Locatieserver, gelijk aan src/utils/lookUpPlace.js op web.
enum PlaceService {
    private static let baseURL = "https://api.pdok.nl/bzk/locatieserver/search/v3_1"

    static func isPostcode(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespaces).wholeMatch(of: /[1-9]\d{3}(\s?[a-zA-Z]{2})?/) != nil
    }

    // "Utrecht", "3511AB", "Oudegracht 1" of "Oudegracht 1, 3511 AB Utrecht" -> het midden van de woonplaats.
    static func lookUp(_ input: String) async throws -> Place? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacing(/[\s,]*\b(?i:nederland|nl)$/, with: "")
        text = text.replacing(/\b([1-9][0-9]{3})\s+([A-Za-z]{2})\b/) { "\($0.output.1)\($0.output.2)" }
        guard !text.isEmpty else { return nil }

        let types = text.wholeMatch(of: /[1-9][0-9]{3}/) != nil ? "postcode" : "adres OR postcode OR woonplaats OR weg"
        guard let match = try await search(text, types: types) else { return nil }
        let town = match.type == "woonplaats" ? match : try await search(match.woonplaatsnaam ?? "", types: "woonplaats")
        guard let town, let name = town.woonplaatsnaam, let point = town.centroide_ll else { return nil }

        let numbers = point.matches(of: /[\d.]+/).compactMap { Double($0.output) }
        guard numbers.count == 2 else { return nil }
        return Place(name: name, latitude: numbers[1], longitude: numbers[0])
    }

    // Plaatsnamen voor de suggestielijst, net als suggestPlaceNames() op web.
    static func suggestions(for text: String) async -> [String] {
        let text = text.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, var components = URLComponents(string: "\(baseURL)/suggest") else { return [] }
        components.queryItems = [
            .init(name: "q", value: text), .init(name: "fq", value: "type:woonplaats"),
            .init(name: "rows", value: "10"), .init(name: "fl", value: "woonplaatsnaam"),
        ]
        guard let url = components.url,
              let (data, _) = try? await URLSession.shared.data(from: url),
              let result = try? JSONDecoder().decode(Response.self, from: data)
        else { return [] }
        var names: [String] = []
        for name in result.response.docs.compactMap(\.woonplaatsnaam) where !names.contains(name) { names.append(name) }
        return names
    }

    private static func search(_ query: String, types: String) async throws -> Document? {
        guard var components = URLComponents(string: "\(baseURL)/free") else { return nil }
        components.queryItems = [
            .init(name: "q", value: query), .init(name: "fq", value: "type:(\(types))"), .init(name: "rows", value: "1"),
        ]
        guard let url = components.url else { return nil }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(Response.self, from: data).response.docs.first
    }

    private struct Response: Decodable {
        struct Docs: Decodable { let docs: [Document] }
        let response: Docs
    }

    private struct Document: Decodable {
        let type: String?
        let woonplaatsnaam: String?
        let centroide_ll: String?
    }
}
