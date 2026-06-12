import Foundation

/// Builds an `OrganismProfile` for an identified organism using sources that work on
/// every iOS device:
/// 1. A bundled `CareCatalog` of curated entries for common pets and houseplants
///    (always offline-available).
/// 2. Wikipedia for the species description (multi-paragraph intro from MediaWiki) so
///    the user gets actual information about anything BioCLIP can name — beetles,
///    obscure plants, fish, fungi, whatever.
/// 3. Lightweight regex pull of size/lifespan from the Wikipedia text.
/// 4. Kingdom-aware defaults so something is always shown.
///
/// No paid APIs, no API keys, no Apple Intelligence requirement.
struct OrganismAnalyzer: Sendable {
    func analyze(identification: OrganismIdentification) async -> OrganismProfile {
        let queries = wikipediaQueries(for: identification)
        let wiki = await firstWikipediaHit(for: queries)

        // Wikidata + LLM extraction in parallel — both depend on the Wikipedia hit
        // but neither depends on the other.
        let qid = wiki?.wikibaseItem
        let wikiText = wiki?.bestText ?? ""
        let speciesName = wiki?.title ?? identification.label

        async let wikidataTask = loadWikidata(qid: qid)
        async let llmTask = loadLLM(speciesName: speciesName, wikiText: wikiText)
        let facts = await wikidataTask
        let llm = await llmTask

        if let entry = CareCatalog.bestMatch(for: identification) {
            return profile(from: entry, enrichedWith: wiki, facts: facts, llm: llm)
        }
        return wildProfile(for: identification, wiki: wiki, facts: facts, llm: llm)
    }

    private func loadWikidata(qid: String?) async -> WikidataFacts? {
        guard let qid else { return nil }
        return await WikidataService.fetchFacts(qid: qid)
    }

    private func loadLLM(speciesName: String, wikiText: String) async -> ExtractedFacts? {
        guard !wikiText.isEmpty,
              let extractor = IdentifierConfig.load().makeFactExtractor() else { return nil }
        return await extractor.extract(speciesName: speciesName, wikiText: wikiText)
    }

    // MARK: - Wikipedia query strategy

    /// BioCLIP returns labels like `Animalia Arthropoda Insecta Coleoptera Scarabaeidae`
    /// or `Onthophagus taurus` or `Dung beetle (Onthophagus taurus)`. We try several
    /// reasonable extractions in order and keep the first hit.
    private func wikipediaQueries(for identification: OrganismIdentification) -> [String] {
        let raw = identification.label
        var queries: [String] = []

        // 1. Parenthesized common name often follows the binomial: "Common Name (Genus species)"
        if let openParen = raw.firstIndex(of: "("), let closeParen = raw.firstIndex(of: ")"),
           openParen < closeParen {
            let inside = String(raw[raw.index(after: openParen)..<closeParen])
                .trimmingCharacters(in: .whitespaces)
            let outside = String(raw[..<openParen]).trimmingCharacters(in: .whitespaces)
            if !outside.isEmpty { queries.append(outside) }
            if !inside.isEmpty { queries.append(inside) }
        }

        // 2. Use the whole label as-is.
        queries.append(raw)

        // 3. If the label is a space-separated taxonomy chain, try the last (most specific) word.
        let tokens = raw.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        if tokens.count > 1, let last = tokens.last {
            queries.append(last)
            // Also try the last two tokens combined (common-name-like genus species).
            if tokens.count >= 2 {
                queries.append(tokens.suffix(2).joined(separator: " "))
            }
        }

        // 4. Strip leading kingdom-ish tokens.
        let stripped = stripTaxonomicPrefix(raw)
        if !stripped.isEmpty && stripped != raw {
            queries.append(stripped)
        }

        // De-duplicate while preserving order.
        var seen = Set<String>()
        return queries.filter { q in
            let key = q.lowercased()
            if seen.contains(key) { return false }
            seen.insert(key)
            return !key.isEmpty
        }
    }

    private func stripTaxonomicPrefix(_ label: String) -> String {
        // BioCLIP `/lambda` sometimes returns full ranks: "Animalia Arthropoda Insecta..."
        // The most specific rank is usually at the end; drop the kingdom-level words.
        let kingdomTokens: Set<String> = ["animalia", "metazoa", "plantae", "viridiplantae", "fungi"]
        let parts = label.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        var keep: [String] = []
        for part in parts where !kingdomTokens.contains(part.lowercased()) {
            keep.append(part)
        }
        return keep.joined(separator: " ")
    }

    private func firstWikipediaHit(for queries: [String]) async -> WikipediaSummary? {
        // 1. Try direct title lookups (fast — uses REST + extracts in parallel).
        for q in queries {
            if let hit = await WikipediaService.fetchSummary(for: q) {
                return hit
            }
        }
        // 2. Fall back to Wikipedia's search API — handles cases like
        //    "Animalia Arthropoda Insecta Mantodea Mantidae Omomantis zebrata"
        //    where no direct title matches but search finds "Omomantis zebrata".
        let searchQueries = searchFallbackQueries(from: queries)
        for q in searchQueries {
            if let title = await WikipediaService.searchTopArticle(matching: q),
               let hit = await WikipediaService.fetchSummary(for: title) {
                return hit
            }
        }
        return nil
    }

    /// Build progressively shorter, more genus/species-shaped queries from the original
    /// label. Useful for the search API, which scores by relevance rather than exact
    /// title match.
    private func searchFallbackQueries(from queries: [String]) -> [String] {
        guard let original = queries.first else { return [] }
        let tokens = original.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        var picks: [String] = []
        if tokens.count >= 2 {
            picks.append(tokens.suffix(2).joined(separator: " "))
        }
        if tokens.count >= 3 {
            picks.append(tokens.suffix(3).joined(separator: " "))
        }
        if let last = tokens.last {
            picks.append(last)
        }
        // Whole label as a last resort — search will still rank meaningfully.
        picks.append(original)
        var seen = Set<String>()
        return picks.filter { q in
            let key = q.lowercased()
            if seen.contains(key) || key.isEmpty { return false }
            seen.insert(key)
            return true
        }
    }

    // MARK: - Catalog path

    private func profile(from entry: CareEntry, enrichedWith wiki: WikipediaSummary?, facts: WikidataFacts?, llm: ExtractedFacts?) -> OrganismProfile {
        // Catalog entries are authoritative for care tips. For habitat/diet/size we
        // prefer LLM > Wikidata > catalog (more species-specific where available).
        let summary: String
        var sourceParts: [String] = ["BioLens catalog"]
        if let wiki, !wiki.bestText.isEmpty, wiki.bestText.count > entry.summary.count {
            summary = wiki.bestText
            sourceParts.append("Description: Wikipedia")
        } else {
            summary = entry.summary
        }
        if facts != nil { sourceParts.append("Wikidata") }
        if llm != nil { sourceParts.append("LLM extract") }

        let habitat = pickFirst(llm?.habitat,
                                facts.flatMap { $0.habitats.isEmpty ? nil : $0.habitats.joined(separator: ", ") },
                                entry.habitat)
        let diet = pickFirst(llm?.diet,
                             facts.flatMap { $0.foods.isEmpty ? nil : $0.foods.joined(separator: ", ") },
                             entry.diet)
        let size = pickFirst(llm?.size, facts?.size, entry.size)
        let lifespan = pickFirst(llm?.lifespan, facts?.lifespan, entry.lifespan)

        return OrganismProfile(
            commonName: entry.commonName,
            scientificName: pickFirst(facts?.scientificName, entry.scientificName),
            summary: summary,
            isRaisable: entry.isRaisable,
            raisableReason: entry.raisableReason,
            difficulty: entry.difficulty,
            habitat: habitat,
            diet: diet,
            size: size,
            lifespan: lifespan,
            range: llm?.range ?? "",
            behavior: llm?.behavior ?? "",
            conservationStatus: facts?.conservationStatus ?? "",
            referenceImageURL: wiki?.imageURL?.absoluteString ?? "",
            careTips: entry.careTips,
            funFacts: mergedFunFacts(catalog: entry.funFacts, llm: llm),
            warnings: mergedWarnings(catalog: entry.warnings, facts: facts, llm: llm),
            sourceNote: sourceParts.joined(separator: " · ")
        )
    }

    private func pickFirst(_ candidates: String?...) -> String {
        for c in candidates {
            if let value = c?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
                return value
            }
        }
        return ""
    }

    private func mergedFunFacts(catalog: [String], llm: ExtractedFacts?) -> [String] {
        var merged = catalog
        if let llm {
            for fact in llm.funFacts where !merged.contains(where: { $0.caseInsensitiveCompare(fact) == .orderedSame }) {
                merged.append(fact)
            }
        }
        return Array(merged.prefix(5))
    }

    // MARK: - Wild / non-catalog path

    private func wildProfile(for identification: OrganismIdentification, wiki: WikipediaSummary?, facts: WikidataFacts?, llm: ExtractedFacts?) -> OrganismProfile {
        let summary = wiki?.bestText ?? defaultSummary(for: identification.kingdom)
        let scientificName = facts?.scientificName ?? wiki?.description ?? ""

        let isPlant = identification.kingdom == .plant
        let isAnimal = identification.kingdom == .animal
        let isFungus = identification.kingdom == .fungus

        let raisableReason: String
        if wiki != nil {
            if isPlant { raisableReason = "Not in our curated houseplant catalog. Wikipedia has growing or natural-habitat notes below — check whether it's invasive or protected where you live." }
            else if isAnimal { raisableReason = "Not a common companion animal. Wikipedia coverage below; observe in the wild rather than collecting." }
            else if isFungus { raisableReason = "Most wild fungi shouldn't be handled without expert ID. Read Wikipedia for safety info before touching." }
            else { raisableReason = "Unknown organism. See Wikipedia for context before interacting." }
        } else {
            if isPlant { raisableReason = "Not in our curated catalog and Wikipedia didn't return a match." }
            else if isAnimal { raisableReason = "Not a common companion animal. Look it up before approaching." }
            else { raisableReason = "Couldn't find more info. Try a clearer photo to improve identification." }
        }

        // Priority chain: LLM extraction > Wikidata structured value > regex from prose.
        // Empty if none fill in — the UI hides empty tiles.
        let habitat: String = {
            if let v = llm?.habitat, !v.isEmpty { return v }
            if let facts, !facts.habitats.isEmpty { return facts.habitats.joined(separator: ", ") }
            if let wiki, let h = Self.extractHabitat(from: wiki.bestText) { return h }
            return ""
        }()
        let diet: String = {
            if let v = llm?.diet, !v.isEmpty { return v }
            if let facts, !facts.foods.isEmpty { return facts.foods.joined(separator: ", ") }
            if let wiki, let d = Self.extractDiet(from: wiki.bestText) { return d }
            return ""
        }()
        let size: String = {
            if let v = llm?.size, !v.isEmpty { return v }
            if let s = facts?.size { return s }
            if let wiki, let s = Self.extractSize(from: wiki.bestText) { return s }
            return ""
        }()
        let lifespan: String = {
            if let v = llm?.lifespan, !v.isEmpty { return v }
            if let l = facts?.lifespan { return l }
            if let wiki, let l = Self.extractLifespan(from: wiki.bestText) { return l }
            return ""
        }()

        // Care tips: prefer LLM's species-specific guidance, fall back to generic.
        let tips: [String] = {
            if let llm, !llm.careTips.isEmpty { return Array(llm.careTips.prefix(6)) }
            return (wiki != nil) ? generalTips(for: identification.kingdom, wikiPresent: true) : []
        }()

        var funFacts: [String] = llm?.funFacts ?? []
        if funFacts.isEmpty, let wiki { funFacts = Self.extractFunFacts(from: wiki.bestText) }
        funFacts = Array(funFacts.prefix(5))

        var warnings: [String] = llm?.warnings ?? []
        if isFungus { warnings.append("Many wild fungi are toxic; never eat without expert identification.") }
        else if isAnimal && warnings.isEmpty { warnings.append("Wild animals can carry diseases — observe rather than handle.") }
        if let status = facts?.conservationStatus, isConcerningStatus(status) {
            warnings.append("IUCN status: \(status). Likely legally protected — observe only.")
        }

        var sourceParts: [String] = []
        if wiki != nil { sourceParts.append("Description: Wikipedia") }
        if facts != nil { sourceParts.append("Wikidata") }
        if llm != nil { sourceParts.append("LLM extract") }
        let sourceNote = sourceParts.isEmpty
            ? "Heuristic defaults (offline / no Wikipedia match)"
            : sourceParts.joined(separator: " · ")

        return OrganismProfile(
            commonName: facts?.commonName ?? wiki?.title ?? identification.label,
            scientificName: scientificName,
            summary: summary,
            isRaisable: false,
            raisableReason: raisableReason,
            difficulty: .notApplicable,
            habitat: habitat,
            diet: diet,
            size: size,
            lifespan: lifespan,
            range: llm?.range ?? "",
            behavior: llm?.behavior ?? "",
            conservationStatus: facts?.conservationStatus ?? "",
            referenceImageURL: wiki?.imageURL?.absoluteString ?? "",
            careTips: tips,
            funFacts: funFacts,
            warnings: warnings,
            sourceNote: sourceNote
        )
    }

    private func mergedWarnings(catalog: [String], facts: WikidataFacts?, llm: ExtractedFacts?) -> [String] {
        var combined = catalog
        if let llm {
            for w in llm.warnings where !combined.contains(where: { $0.caseInsensitiveCompare(w) == .orderedSame }) {
                combined.append(w)
            }
        }
        if let status = facts?.conservationStatus, isConcerningStatus(status) {
            combined.append("IUCN status: \(status).")
        }
        return combined
    }

    private func isConcerningStatus(_ status: String) -> Bool {
        let lower = status.lowercased()
        return lower.contains("vulnerable")
            || lower.contains("endangered")
            || lower.contains("critical")
            || lower.contains("threatened")
            || lower.contains("extinct")
    }

    private func defaultSummary(for kingdom: OrganismIdentification.Kingdom) -> String {
        switch kingdom {
        case .animal: return "An animal we don't have detailed coverage for. Try a clearer photo, or look up the identified label on Wikipedia."
        case .plant: return "A plant we don't have detailed coverage for. Try a clearer photo, or look up the identified label on Wikipedia."
        case .fungus: return "A fungus — identification details are limited without an internet connection."
        case .unknown: return "An organism we couldn't classify confidently. Try a closer or clearer photo."
        }
    }

    private func defaultHabitat(for kingdom: OrganismIdentification.Kingdom) -> String {
        switch kingdom {
        case .animal: return "See description"
        case .plant: return "See description"
        case .fungus: return "Typically damp, decomposing organic matter"
        case .unknown: return "Unknown"
        }
    }

    private func defaultDiet(for kingdom: OrganismIdentification.Kingdom) -> String {
        switch kingdom {
        case .animal: return "See description"
        case .plant: return "Sunlight, water, soil nutrients"
        case .fungus: return "Decomposes organic matter (saprotroph)"
        case .unknown: return "Unknown"
        }
    }

    private func generalTips(for kingdom: OrganismIdentification.Kingdom, wikiPresent: Bool) -> [String] {
        var tips: [String] = []
        if wikiPresent {
            tips.append("Read the description above for the most reliable info.")
        }
        switch kingdom {
        case .animal:
            tips.append("Observe wild animals from a safe distance.")
            tips.append("Don't feed wildlife — it can make them sick or dependent on humans.")
        case .plant:
            tips.append("Check whether the species is invasive in your region before propagating.")
            tips.append("Avoid touching unknown plants — some have skin irritants.")
        case .fungus:
            tips.append("Never eat a wild fungus without expert identification.")
            tips.append("Wash your hands after handling.")
        case .unknown:
            tips.append("Try a clearer photo or move closer to improve identification.")
        }
        return tips
    }

    // MARK: - Lightweight regex extraction

    private static func extractSize(from text: String) -> String? {
        // "up to 30 cm", "2 m long", "between 5 and 10 cm", "10–20 mm"
        let patterns = [
            #"(?:up to|reach(?:es|ing)?|grows? to)\s+([\d.]+(?:\s*[–-]\s*[\d.]+)?\s*(?:millimetres?|millimeters?|centimetres?|centimeters?|metres?|meters?|mm|cm|m|inches?|feet|ft))"#,
            #"([\d.]+(?:\s*[–-]\s*[\d.]+)?\s*(?:centimetres?|centimeters?|metres?|meters?|cm|m|inches?|in)\s+(?:long|tall|in length))"#
        ]
        for pattern in patterns {
            if let match = firstRegexMatch(in: text, pattern: pattern, group: 1) {
                return match
            }
        }
        return nil
    }

    private static func extractLifespan(from text: String) -> String? {
        let patterns = [
            #"(?:live(?:s)?|lifespan(?: of)?|reach(?:es)? ages? of)\s+(?:up to\s+)?([\d.]+(?:\s*[–-]\s*[\d.]+)?\s*years?)"#,
            #"([\d.]+(?:\s*[–-]\s*[\d.]+)?\s*years?)(?: in the wild)?"#
        ]
        for pattern in patterns {
            if let match = firstRegexMatch(in: text, pattern: pattern, group: 1) {
                return match
            }
        }
        return nil
    }

    private static func extractHabitat(from text: String) -> String? {
        // Look for phrases that name a biome / habitat.
        let habitatWords = [
            "tropical rainforest", "rainforest", "deciduous forest", "boreal forest", "forest",
            "savanna", "savannah", "grassland", "prairie", "desert", "semi-arid",
            "wetland", "marsh", "swamp", "bog", "estuary",
            "freshwater", "river", "lake", "stream", "pond",
            "marine", "ocean", "sea", "coral reef", "tide pool", "coast",
            "tundra", "alpine", "mountain", "rocky",
            "urban", "garden", "farmland", "agricultural"
        ]
        let lower = text.lowercased()
        var found: [String] = []
        for word in habitatWords where lower.contains(word) {
            found.append(word)
            if found.count >= 3 { break }
        }
        if found.isEmpty { return nil }
        return found.joined(separator: ", ").capitalizedFirstLetter
    }

    private static func extractDiet(from text: String) -> String? {
        let lower = text.lowercased()
        let signals: [(String, String)] = [
            ("carnivor", "Carnivore"),
            ("herbivor", "Herbivore"),
            ("omnivor", "Omnivore"),
            ("insectivor", "Insectivore"),
            ("piscivor", "Piscivore (eats fish)"),
            ("frugivor", "Frugivore (eats fruit)"),
            ("nectarivor", "Nectarivore"),
            ("granivor", "Granivore (eats seeds)"),
            ("scavenger", "Scavenger"),
            ("decompos", "Decomposer"),
            ("coprophag", "Coprophage (feeds on dung)"),
            ("filter feed", "Filter feeder")
        ]
        var matches: [String] = []
        for (needle, label) in signals where lower.contains(needle) {
            matches.append(label)
            if matches.count >= 2 { break }
        }
        if matches.isEmpty { return nil }
        return matches.joined(separator: ", ")
    }

    private static func extractFunFacts(from text: String) -> [String] {
        // Split into sentences, pull up to 2 that contain numbers (often the surprising stats).
        let sentences = text
            .components(separatedBy: CharacterSet(charactersIn: ".!?"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.count > 30 && $0.count < 200 }
        var picks: [String] = []
        for sentence in sentences where sentence.range(of: #"\d"#, options: .regularExpression) != nil {
            picks.append(sentence + ".")
            if picks.count >= 2 { break }
        }
        return picks
    }

    private static func firstRegexMatch(in text: String, pattern: String, group: Int) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range), match.numberOfRanges > group,
              let swiftRange = Range(match.range(at: group), in: text) else { return nil }
        return String(text[swiftRange]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private extension String {
    var capitalizedFirstLetter: String {
        guard let first = self.first else { return self }
        return first.uppercased() + self.dropFirst()
    }
}
