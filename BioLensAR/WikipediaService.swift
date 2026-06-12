import Foundation

/// Client for free, no-auth Wikipedia endpoints. Used to enrich organism descriptions
/// for any species — covers far more ground than our bundled care catalog ever could.
struct WikipediaSummary: Sendable {
    /// The article title actually used (after redirect resolution).
    let title: String
    /// Short, one-paragraph description (REST `page/summary` extract).
    let shortExtract: String
    /// Multi-paragraph plain-text intro from the MediaWiki `extracts` API.
    let fullIntro: String
    /// Wikidata-style short description (e.g. "species of mammal"), if present.
    let description: String?
    /// URL to the article on Wikipedia, for "read more" links.
    let pageURL: URL?
    /// URL to the article's lead image (full resolution). Useful as a reference photo.
    let imageURL: URL?
    /// Linked Wikidata item ID (e.g. "Q146" for domestic cat). Used to fetch
    /// structured facts via SPARQL.
    let wikibaseItem: String?

    /// Best content available — full intro if non-empty, otherwise the short summary.
    var bestText: String {
        fullIntro.isEmpty ? shortExtract : fullIntro
    }
}

enum WikipediaService {
    /// Fetch a summary + intro extract for a search query (common name or scientific name).
    /// Returns nil if Wikipedia has no matching article.
    static func fetchSummary(for query: String) async -> WikipediaSummary? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Run both lookups in parallel — they hit different endpoints.
        async let restSummary = fetchRESTSummary(query: trimmed)
        async let fullIntro = fetchIntroExtract(query: trimmed)

        let rest = await restSummary
        let intro = await fullIntro

        // If neither returned anything, treat as miss.
        if rest == nil && intro == nil { return nil }

        let title = rest?.title ?? intro?.title ?? trimmed
        let shortExtract = rest?.extract ?? ""
        let fullText = intro?.extract ?? ""
        guard !shortExtract.isEmpty || !fullText.isEmpty else { return nil }

        let imageURL = rest?.originalimage?.source.flatMap(URL.init(string:))
            ?? rest?.thumbnail?.source.flatMap(URL.init(string:))

        return WikipediaSummary(
            title: title,
            shortExtract: shortExtract,
            fullIntro: fullText,
            description: rest?.description,
            pageURL: rest?.contentUrls?.desktop?.page.flatMap(URL.init(string:))
                ?? URL(string: "https://en.wikipedia.org/wiki/" + (title.replacingOccurrences(of: " ", with: "_").addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? "")),
            imageURL: imageURL,
            wikibaseItem: rest?.wikibaseItem
        )
    }

    /// Fuzzy-search Wikipedia for the closest matching article title. Use this when a
    /// direct title lookup misses — e.g. BioCLIP returns a full taxonomy chain and only
    /// the last couple of tokens are actually article-shaped, or the article uses a
    /// slightly different capitalization than the label.
    static func searchTopArticle(matching query: String) async -> String? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var components = URLComponents(string: "https://en.wikipedia.org/w/api.php")!
        components.queryItems = [
            URLQueryItem(name: "action", value: "query"),
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "list", value: "search"),
            URLQueryItem(name: "srsearch", value: trimmed),
            URLQueryItem(name: "srlimit", value: "3"),
            URLQueryItem(name: "srnamespace", value: "0")
        ]
        guard let url = components.url else { return nil }
        guard let payload = try? await getJSON(url: url, decoding: SearchPayload.self) else { return nil }
        return payload.query?.search.first?.title
    }

    // MARK: - REST summary

    private static func fetchRESTSummary(query: String) async -> RESTPayload? {
        let cleaned = query.replacingOccurrences(of: " ", with: "_")
        guard
            let encoded = cleaned.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
            let url = URL(string: "https://en.wikipedia.org/api/rest_v1/page/summary/\(encoded)")
        else { return nil }
        return try? await getJSON(url: url, decoding: RESTPayload.self)
    }

    // MARK: - MediaWiki action API: full intro extract

    private static func fetchIntroExtract(query: String) async -> IntroExtract? {
        var components = URLComponents(string: "https://en.wikipedia.org/w/api.php")!
        components.queryItems = [
            URLQueryItem(name: "action", value: "query"),
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "prop", value: "extracts"),
            URLQueryItem(name: "exintro", value: "1"),
            URLQueryItem(name: "explaintext", value: "1"),
            URLQueryItem(name: "redirects", value: "1"),
            URLQueryItem(name: "titles", value: query)
        ]
        guard let url = components.url else { return nil }
        guard let payload = try? await getJSON(url: url, decoding: MediaWikiPayload.self) else { return nil }
        guard let pages = payload.query?.pages else { return nil }
        // pages is a dict of pageId -> page; find the first with an extract.
        for (_, page) in pages {
            if let extract = page.extract, !extract.isEmpty {
                return IntroExtract(title: page.title ?? query, extract: extract)
            }
        }
        return nil
    }

    // MARK: - Networking helper

    private static func getJSON<T: Decodable>(url: URL, decoding type: T.Type) async throws -> T? {
        var request = URLRequest(url: url)
        request.setValue("BioLens/1.0 (iOS app; care guide enrichment)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 8
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
        return try JSONDecoder().decode(T.self, from: data)
    }

    // MARK: - Wire shapes

    private struct RESTPayload: Decodable {
        let title: String?
        let description: String?
        let extract: String?
        let contentUrls: ContentURLs?
        let wikibaseItem: String?
        let thumbnail: ImageRef?
        let originalimage: ImageRef?

        struct ContentURLs: Decodable {
            let desktop: PageURLs?
            struct PageURLs: Decodable {
                let page: String?
            }
        }

        struct ImageRef: Decodable {
            let source: String?
        }

        enum CodingKeys: String, CodingKey {
            case title, description, extract, thumbnail, originalimage
            case contentUrls = "content_urls"
            case wikibaseItem = "wikibase_item"
        }
    }

    private struct SearchPayload: Decodable {
        let query: Query?
        struct Query: Decodable {
            let search: [Result]
        }
        struct Result: Decodable {
            let title: String
        }
    }

    private struct MediaWikiPayload: Decodable {
        let query: Query?
        struct Query: Decodable {
            let pages: [String: Page]?
        }
        struct Page: Decodable {
            let title: String?
            let extract: String?
        }
    }

    private struct IntroExtract {
        let title: String
        let extract: String
    }
}
