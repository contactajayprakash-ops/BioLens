import Foundation

/// Structured facts about a single taxon, fetched from Wikidata via SPARQL.
/// All fields are optional / collected because not every species has every property.
struct WikidataFacts: Sendable, Equatable {
    var commonName: String?
    var scientificName: String?
    /// Pre-formatted size string, e.g. "30 cm" or "4.5 kg". Falls back through
    /// length → height → mass depending on which the taxon has populated.
    var size: String?
    /// Pre-formatted lifespan string, e.g. "12 years".
    var lifespan: String?
    /// IUCN Red List status label (e.g. "Least Concern", "Vulnerable").
    var conservationStatus: String?
    /// Distinct habitat labels (Wikidata P2974).
    var habitats: [String]
    /// Distinct main-food-source labels (Wikidata P1034).
    var foods: [String]

    var isEmpty: Bool {
        commonName == nil && scientificName == nil && size == nil && lifespan == nil
            && conservationStatus == nil && habitats.isEmpty && foods.isEmpty
    }
}

enum WikidataService {
    /// Fetch structured facts for a taxon by its Wikidata QID (e.g. "Q146").
    /// Returns nil on network error, decode error, or empty result.
    static func fetchFacts(qid: String) async -> WikidataFacts? {
        let trimmed = qid.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("Q"), trimmed.count > 1 else { return nil }

        let query = """
        SELECT DISTINCT
          ?commonName
          ?taxonName
          ?massValue ?massUnitLabel
          ?lengthValue ?lengthUnitLabel
          ?heightValue ?heightUnitLabel
          ?lifespanValue ?lifespanUnitLabel
          ?statusLabel
          ?habitatLabel
          ?foodLabel
        WHERE {
          BIND(wd:\(trimmed) AS ?taxon)
          OPTIONAL { ?taxon wdt:P1843 ?commonName . FILTER(LANG(?commonName) = "en") }
          OPTIONAL { ?taxon wdt:P225 ?taxonName }
          OPTIONAL {
            ?taxon p:P2067/psv:P2067 [wikibase:quantityAmount ?massValue ; wikibase:quantityUnit ?massUnit] .
            ?massUnit rdfs:label ?massUnitLabel . FILTER(LANG(?massUnitLabel) = "en")
          }
          OPTIONAL {
            ?taxon p:P10751/psv:P10751 [wikibase:quantityAmount ?lengthValue ; wikibase:quantityUnit ?lengthUnit] .
            ?lengthUnit rdfs:label ?lengthUnitLabel . FILTER(LANG(?lengthUnitLabel) = "en")
          }
          OPTIONAL {
            ?taxon p:P2048/psv:P2048 [wikibase:quantityAmount ?heightValue ; wikibase:quantityUnit ?heightUnit] .
            ?heightUnit rdfs:label ?heightUnitLabel . FILTER(LANG(?heightUnitLabel) = "en")
          }
          OPTIONAL {
            ?taxon p:P4214/psv:P4214 [wikibase:quantityAmount ?lifespanValue ; wikibase:quantityUnit ?lifespanUnit] .
            ?lifespanUnit rdfs:label ?lifespanUnitLabel . FILTER(LANG(?lifespanUnitLabel) = "en")
          }
          OPTIONAL {
            ?taxon wdt:P141 ?status .
            ?status rdfs:label ?statusLabel . FILTER(LANG(?statusLabel) = "en")
          }
          OPTIONAL {
            ?taxon wdt:P2974 ?habitat .
            ?habitat rdfs:label ?habitatLabel . FILTER(LANG(?habitatLabel) = "en")
          }
          OPTIONAL {
            ?taxon wdt:P1034 ?food .
            ?food rdfs:label ?foodLabel . FILTER(LANG(?foodLabel) = "en")
          }
        }
        LIMIT 30
        """

        var components = URLComponents(string: "https://query.wikidata.org/sparql")!
        components.queryItems = [
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "query", value: query)
        ]
        guard let url = components.url else { return nil }

        var request = URLRequest(url: url)
        request.setValue("BioLens/1.0 (iOS app; species fact extraction)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/sparql-results+json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 12

        let payload: SparqlResponse
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            payload = try JSONDecoder().decode(SparqlResponse.self, from: data)
        } catch {
            return nil
        }

        return merge(rows: payload.results.bindings)
    }

    // MARK: - Merge SPARQL rows

    /// SPARQL `OPTIONAL` clauses produce a cartesian product of rows. Each row may have
    /// a few fields filled and others null. We fold them down: pick the first non-empty
    /// value for scalar fields, collect distinct values for multi-valued fields.
    private static func merge(rows: [SparqlBinding]) -> WikidataFacts? {
        var facts = WikidataFacts(habitats: [], foods: [])
        var habitatSet = Set<String>()
        var foodSet = Set<String>()

        for row in rows {
            if facts.commonName == nil, let v = row.commonName?.value, !v.isEmpty {
                facts.commonName = v
            }
            if facts.scientificName == nil, let v = row.taxonName?.value, !v.isEmpty {
                facts.scientificName = v
            }
            if facts.size == nil {
                if let s = quantity(value: row.lengthValue?.value, unit: row.lengthUnitLabel?.value) {
                    facts.size = s
                } else if let s = quantity(value: row.heightValue?.value, unit: row.heightUnitLabel?.value) {
                    facts.size = s
                } else if let s = quantity(value: row.massValue?.value, unit: row.massUnitLabel?.value) {
                    facts.size = s
                }
            }
            if facts.lifespan == nil,
               let s = quantity(value: row.lifespanValue?.value, unit: row.lifespanUnitLabel?.value) {
                facts.lifespan = s
            }
            if facts.conservationStatus == nil, let v = row.statusLabel?.value, !v.isEmpty {
                facts.conservationStatus = v
            }
            if let h = row.habitatLabel?.value, !h.isEmpty, !habitatSet.contains(h.lowercased()) {
                habitatSet.insert(h.lowercased())
                facts.habitats.append(h)
            }
            if let f = row.foodLabel?.value, !f.isEmpty, !foodSet.contains(f.lowercased()) {
                foodSet.insert(f.lowercased())
                facts.foods.append(f)
            }
        }

        return facts.isEmpty ? nil : facts
    }

    /// Format a SPARQL quantity ("+30" + "centimetre") into "30 cm".
    private static func quantity(value: String?, unit: String?) -> String? {
        guard var v = value, !v.isEmpty else { return nil }
        if v.hasPrefix("+") { v.removeFirst() }
        // Trim trailing zeros for cleaner display: "30.0" -> "30", "4.50" -> "4.5".
        if let dot = v.firstIndex(of: ".") {
            var trimmed = v
            while trimmed.last == "0" { trimmed.removeLast() }
            if trimmed.last == "." { trimmed.removeLast() }
            v = trimmed.isEmpty ? "0" : trimmed
            _ = dot
        }
        guard let rawUnit = unit?.trimmingCharacters(in: .whitespaces), !rawUnit.isEmpty else {
            return v
        }
        let symbol = unitSymbol(for: rawUnit) ?? rawUnit
        return "\(v) \(symbol)"
    }

    /// Map verbose Wikidata unit labels to short symbols.
    private static func unitSymbol(for label: String) -> String? {
        switch label.lowercased() {
        case "kilogram", "kilogramme": return "kg"
        case "gram", "gramme": return "g"
        case "milligram", "milligramme": return "mg"
        case "metre", "meter": return "m"
        case "centimetre", "centimeter": return "cm"
        case "millimetre", "millimeter": return "mm"
        case "year": return "years"
        case "day": return "days"
        case "month": return "months"
        case "hour": return "h"
        default: return nil
        }
    }

    // MARK: - SPARQL wire shapes

    private struct SparqlResponse: Decodable {
        let results: Results
    }

    private struct Results: Decodable {
        let bindings: [SparqlBinding]
    }

    private struct SparqlBinding: Decodable {
        let commonName: SparqlValue?
        let taxonName: SparqlValue?
        let massValue: SparqlValue?
        let massUnitLabel: SparqlValue?
        let lengthValue: SparqlValue?
        let lengthUnitLabel: SparqlValue?
        let heightValue: SparqlValue?
        let heightUnitLabel: SparqlValue?
        let lifespanValue: SparqlValue?
        let lifespanUnitLabel: SparqlValue?
        let statusLabel: SparqlValue?
        let habitatLabel: SparqlValue?
        let foodLabel: SparqlValue?
    }

    private struct SparqlValue: Decodable {
        let value: String
    }
}
