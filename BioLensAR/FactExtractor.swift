import Foundation

/// Structured species facts extracted by an LLM from the Wikipedia prose. Every field
/// is optional / collection-typed because the model is told to leave gaps when the
/// article doesn't say.
struct ExtractedFacts: Sendable, Equatable {
    var habitat: String
    var diet: String
    var size: String
    var lifespan: String
    var range: String
    var behavior: String
    var careTips: [String]
    var funFacts: [String]
    var warnings: [String]

    var isEmpty: Bool {
        habitat.isEmpty && diet.isEmpty && size.isEmpty && lifespan.isEmpty
            && range.isEmpty && behavior.isEmpty
            && careTips.isEmpty && funFacts.isEmpty && warnings.isEmpty
    }
}

/// Calls Hugging Face's OpenAI-compatible chat completions router to extract structured
/// facts from a Wikipedia article. Reads the user's HF token and chosen model from
/// `IdentifierConfig`. Returns nil if no token is set or the call fails — the analyzer
/// then falls back to Wikidata + regex.
struct FactExtractor: Sendable {
    let hfToken: String
    let model: String
    let endpoint: URL

    init(hfToken: String, model: String, endpoint: URL? = nil) {
        self.hfToken = hfToken
        self.model = model
        self.endpoint = endpoint ?? URL(string: "https://router.huggingface.co/v1/chat/completions")!
    }

    func extract(speciesName: String, wikiText: String) async -> ExtractedFacts? {
        let trimmedToken = hfToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedToken.isEmpty, !wikiText.isEmpty else { return nil }

        let truncated = String(wikiText.prefix(2800))

        let system = """
            You are a precise information extractor for a biology field-guide app. You read a Wikipedia article and return STRICT JSON with the requested fields. Rules:
            - Reply with raw JSON only — no markdown fences, no prose, no apology.
            - If a field is not stated in the text, return an empty string (or empty array). Never invent or guess.
            - Keep each scalar field short and skimmable (under 18 words).
            - Care tips: 3-6 short actionable items. For wild animals, focus on safe observation and ID; for plants/pets, focus on husbandry.
            """

        let user = """
            Extract structured facts about "\(speciesName)" from the article text below.

            Return JSON with EXACTLY this schema:
            {
              "habitat": "short phrase (biome / where it lives)",
              "diet": "short phrase (what it eats)",
              "size": "with units, e.g. '20–30 cm long' or '4–6 kg'",
              "lifespan": "with units, e.g. '5–10 years'",
              "range": "geographic range, short phrase",
              "behavior": "one-sentence behavioral or ecological note",
              "careTips": ["...", "..."],
              "funFacts": ["...", "..."],
              "warnings": ["safety / legal / toxicity note", "..."]
            }

            Article text:
            \"\"\"
            \(truncated)
            \"\"\"
            """

        let body: [String: Any] = [
            "model": model,
            "messages": [
                ["role": "system", "content": system],
                ["role": "user", "content": user]
            ],
            "max_tokens": 700,
            "temperature": 0.2,
            "stream": false
        ]

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 45
        request.setValue("Bearer \(trimmedToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            return nil
        }
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            return nil
        }

        guard
            let envelope = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let choices = envelope["choices"] as? [[String: Any]],
            let first = choices.first,
            let message = first["message"] as? [String: Any],
            let content = message["content"] as? String
        else {
            return nil
        }

        return Self.parseJSON(content)
    }

    /// Parse the model's content. Tolerant of code fences and stray text around the JSON.
    static func parseJSON(_ raw: String) -> ExtractedFacts? {
        let jsonString = isolateJSON(in: raw)
        guard let data = jsonString.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        let facts = ExtractedFacts(
            habitat: stringValue(obj["habitat"]),
            diet: stringValue(obj["diet"]),
            size: stringValue(obj["size"]),
            lifespan: stringValue(obj["lifespan"]),
            range: stringValue(obj["range"]),
            behavior: stringValue(obj["behavior"]),
            careTips: arrayValue(obj["careTips"]),
            funFacts: arrayValue(obj["funFacts"]),
            warnings: arrayValue(obj["warnings"])
        )
        return facts.isEmpty ? nil : facts
    }

    private static func isolateJSON(in raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        // Strip markdown fences like ```json ... ```
        if text.hasPrefix("```") {
            if let firstNewline = text.firstIndex(of: "\n") {
                text = String(text[text.index(after: firstNewline)...])
            }
            if let fenceEnd = text.range(of: "```", options: .backwards) {
                text = String(text[..<fenceEnd.lowerBound])
            }
        }
        // Fall back to the substring between the first `{` and last `}` to handle
        // models that prepend explanatory text.
        if let open = text.firstIndex(of: "{"), let close = text.lastIndex(of: "}"), open < close {
            return String(text[open...close])
        }
        return text
    }

    private static func stringValue(_ any: Any?) -> String {
        (any as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private static func arrayValue(_ any: Any?) -> [String] {
        guard let arr = any as? [Any] else { return [] }
        return arr.compactMap {
            ($0 as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        }.filter { !$0.isEmpty }
    }
}
