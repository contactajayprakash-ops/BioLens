import Foundation
import UIKit

/// Identifies an organism by calling a public Gradio Space hosting BioCLIP — by default
/// the official `imageomics/bioclip-demo` Space — using Gradio's queue API.
///
/// Flow (per prefix candidate):
/// 1. POST {space}{prefix}/upload   (multipart, field `files`) -> ["<server-side path>"]
/// 2. POST {space}{prefix}/call{apiName}  (JSON `{ "data": [...] }`) -> { "event_id": ... }
/// 3. GET  {space}{prefix}/call{apiName}/{id}   (SSE) -> "complete" event with the result
///
/// Gradio 5.x serves these endpoints under `/gradio_api/`; older Spaces use root paths.
/// We try `/gradio_api` first and silently fall back to `/` on 404 so the same code
/// works against both layouts.
struct BioCLIPIdentifier: OrganismIdentifier {
    let spaceRoot: URL
    let apiName: String      // e.g. "/lambda"
    let extraInputs: [GradioInput]
    let bearerToken: String?

    init(spaceRoot: URL,
         apiName: String,
         extraInputs: [GradioInput] = [],
         bearerToken: String? = nil) {
        self.spaceRoot = spaceRoot
        self.apiName = apiName.hasPrefix("/") ? apiName : "/" + apiName
        self.extraInputs = extraInputs
        self.bearerToken = bearerToken
    }

    func identify(image: UIImage) async throws -> OrganismIdentification {
        guard let jpeg = image.jpegData(compressionQuality: 0.85) else {
            throw IdentifierError.invalidImage
        }

        let prefixCandidates = ["/gradio_api", ""]
        var lastError: Error?
        for prefix in prefixCandidates {
            do {
                let uploadedPath = try await uploadImage(jpeg, prefix: prefix)
                let eventID = try await postCall(uploadedPath: uploadedPath, prefix: prefix)
                let raw = try await readCallResult(eventID: eventID, prefix: prefix)
                return try Self.assemble(from: raw)
            } catch let probe as PathProbingError {
                lastError = probe.underlying
                continue
            } catch let identifierError as IdentifierError {
                throw identifierError
            } catch {
                throw IdentifierError.visionFailed(error)
            }
        }
        throw IdentifierError.visionFailed(
            lastError ?? NSError(domain: "BioCLIP", code: -1,
                                 userInfo: [NSLocalizedDescriptionKey: "Couldn't reach the Gradio API at any known path."])
        )
    }

    private static func assemble(from raw: Any) throws -> OrganismIdentification {
        // Gradio queue API may deliver a `complete` event whose payload is null
        // (or an error-shaped dict) when the Space's own code raised an exception
        // without `show_error=True`. Treat those as upstream errors rather than
        // "no confident match" so the user sees the real reason.
        if raw is NSNull {
            throw IdentifierError.upstreamSpaceError("server returned null payload")
        }
        if let dict = raw as? [String: Any] {
            if let err = dict["error"] {
                throw IdentifierError.upstreamSpaceError(err is NSNull ? "no detail provided" : "\(err)")
            }
            if let detail = dict["detail"] as? String {
                throw IdentifierError.upstreamSpaceError(detail)
            }
        }

        guard let parsed = parsePredictions(from: raw) else {
            let preview = previewString(of: raw)
            throw IdentifierError.upstreamSpaceError("unexpected response shape: \(preview)")
        }

        let top = parsed[0]
        let alternatives = parsed.dropFirst().prefix(4).map {
            OrganismIdentification.Candidate(label: $0.label, confidence: Float($0.confidence))
        }
        return OrganismIdentification(
            label: top.label,
            confidence: Float(top.confidence),
            kingdom: top.kingdom,
            alternatives: Array(alternatives)
        )
    }

    private static func previewString(of raw: Any) -> String {
        if let data = try? JSONSerialization.data(withJSONObject: raw, options: [.fragmentsAllowed]),
           let s = String(data: data, encoding: .utf8) {
            return s.count > 240 ? String(s.prefix(240)) + "…" : s
        }
        return String(describing: raw).prefix(240).description
    }

    /// Sentinel error wrapping a 404 from a prefix candidate, so the outer loop knows
    /// to retry with the next prefix instead of propagating to the user.
    private struct PathProbingError: Error {
        let underlying: Error
    }

    // MARK: - URL helpers

    private func url(prefix: String, suffix: String) -> URL {
        var s = spaceRoot.absoluteString
        if s.hasSuffix("/") { s.removeLast() }
        let trimmedPrefix = prefix.hasPrefix("/") || prefix.isEmpty ? prefix : "/" + prefix
        let trimmedSuffix = suffix.hasPrefix("/") ? suffix : "/" + suffix
        return URL(string: s + trimmedPrefix + trimmedSuffix)!
    }

    // MARK: - Step 1: upload

    private func uploadImage(_ jpeg: Data, prefix: String) async throws -> String {
        let target = url(prefix: prefix, suffix: "/upload")
        let boundary = "biolens-\(UUID().uuidString)"
        var request = URLRequest(url: target)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        if let bearerToken, !bearerToken.isEmpty {
            request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        }

        var body = Data()
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"files\"; filename=\"scan.jpg\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
        body.append(jpeg)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        request.httpBody = body

        let (data, response) = try await URLSession.shared.data(for: request)
        try Self.assertOK(response, data: data, label: "upload")

        if let arr = try? JSONDecoder().decode([String].self, from: data), let first = arr.first {
            return first
        }
        throw NSError(domain: "BioCLIP", code: -1,
                      userInfo: [NSLocalizedDescriptionKey: "Unexpected upload response: \(String(data: data.prefix(200), encoding: .utf8) ?? "")"])
    }

    // MARK: - Step 2: call

    private func postCall(uploadedPath: String, prefix: String) async throws -> String {
        let target = url(prefix: prefix, suffix: "/call" + apiName)
        var request = URLRequest(url: target)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let bearerToken, !bearerToken.isEmpty {
            request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        }

        let fileDescriptor: [String: Any] = [
            "path": uploadedPath,
            "meta": ["_type": "gradio.FileData"]
        ]
        var data: [Any] = [fileDescriptor]
        for extra in extraInputs {
            data.append(extra.jsonValue)
        }
        let body: [String: Any] = ["data": data]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (respData, response) = try await URLSession.shared.data(for: request)
        try Self.assertOK(response, data: respData, label: "call")

        if let dict = try? JSONSerialization.jsonObject(with: respData) as? [String: Any],
           let id = dict["event_id"] as? String {
            return id
        }
        throw NSError(domain: "BioCLIP", code: -1,
                      userInfo: [NSLocalizedDescriptionKey: "Couldn't get event_id from call response: \(String(data: respData.prefix(200), encoding: .utf8) ?? "")"])
    }

    // MARK: - Step 3: SSE poll

    private func readCallResult(eventID: String, prefix: String) async throws -> Any {
        let target = url(prefix: prefix, suffix: "/call" + apiName + "/" + eventID)
        var request = URLRequest(url: target)
        request.timeoutInterval = 120
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        if let bearerToken, !bearerToken.isEmpty {
            request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        }

        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode == 404 {
            throw PathProbingError(underlying: NSError(
                domain: "BioCLIP", code: 404,
                userInfo: [NSLocalizedDescriptionKey: "Result stream 404 at \(target.path)"]
            ))
        }
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw NSError(domain: "BioCLIP", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "Result stream returned non-2xx."])
        }

        var currentEvent: String?
        for try await line in bytes.lines {
            if line.hasPrefix("event:") {
                currentEvent = line.dropFirst("event:".count).trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("data:") {
                let payload = String(line.dropFirst("data:".count)).trimmingCharacters(in: .whitespaces)
                if currentEvent == "complete" || currentEvent == nil {
                    if let data = payload.data(using: .utf8),
                       let obj = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) {
                        // Don't unwrap eagerly — multi-output functions return an array
                        // of mixed elements (label, image, text). `parsePredictions`
                        // knows how to find the gr.Label inside.
                        return obj
                    }
                } else if currentEvent == "error" {
                    throw IdentifierError.upstreamSpaceError(payload.isEmpty ? "no detail provided" : payload)
                }
            } else if line.isEmpty {
                currentEvent = nil
            }
        }
        throw NSError(domain: "BioCLIP", code: -1,
                      userInfo: [NSLocalizedDescriptionKey: "Result stream ended without a complete event."])
    }

    // MARK: - Parse response

    struct ParsedPrediction {
        let label: String
        let confidence: Double
        let kingdom: OrganismIdentification.Kingdom
    }

    static func parsePredictions(from raw: Any) -> [ParsedPrediction]? {
        // The BioCLIP demo's `/lambda` returns three outputs: (prediction, sample_image,
        // more_information). The Gradio queue delivers them as a mixed-type array, e.g.
        // [ {label, confidences}, <FileData dict>, "info string" ].
        // Scan an array for the first element that looks like a `gr.Label`.
        if let arr = raw as? [Any] {
            for element in arr {
                if let dict = element as? [String: Any],
                   let parsed = parseGRLabel(dict) {
                    return parsed
                }
            }
            // Otherwise: maybe it's a plain ranked list of prediction dicts.
            if let dicts = arr as? [[String: Any]],
               let parsed = parseRankedList(dicts) {
                return parsed
            }
        }

        // Single gr.Label dict.
        if let dict = raw as? [String: Any], let parsed = parseGRLabel(dict) {
            return parsed
        }

        // Plain string fallback.
        if let str = raw as? String, !str.isEmpty {
            return [ParsedPrediction(label: prettify(str), confidence: 1.0, kingdom: .unknown)]
        }

        // Last-resort: single dict with only a top label and no confidences.
        if let dict = raw as? [String: Any], let topLabel = dict["label"] as? String {
            return [ParsedPrediction(label: prettify(topLabel), confidence: 1.0, kingdom: kingdom(forLabel: topLabel, item: dict))]
        }

        return nil
    }

    /// `{ "label": "X", "confidences": [{ "label", "confidence" }] }`.
    /// `confidences` may also arrive as a JSON-encoded string in some Gradio versions.
    private static func parseGRLabel(_ dict: [String: Any]) -> [ParsedPrediction]? {
        guard let confidencesValue = dict["confidences"] else { return nil }
        guard let confidences = extractDictArray(from: confidencesValue) else { return nil }
        let parsed: [ParsedPrediction] = confidences.compactMap { item in
            guard let label = item["label"] as? String else { return nil }
            let conf = doubleValue(item["confidence"]) ?? 0
            return ParsedPrediction(
                label: prettify(label),
                confidence: conf,
                kingdom: kingdom(forLabel: label, item: item)
            )
        }
        return parsed.isEmpty ? nil : parsed.sorted { $0.confidence > $1.confidence }
    }

    /// `[{ "label"|"classification"|"species", "score"|"confidence" }, ...]`.
    private static func parseRankedList(_ arr: [[String: Any]]) -> [ParsedPrediction]? {
        let parsed: [ParsedPrediction] = arr.compactMap { item in
            let label = (item["classification"] as? String)
                ?? (item["label"] as? String)
                ?? (item["species"] as? String)
                ?? (item["common_name"] as? String)
            guard let label else { return nil }
            let conf = doubleValue(item["score"])
                ?? doubleValue(item["confidence"])
                ?? doubleValue(item["probability"])
                ?? 0
            return ParsedPrediction(label: prettify(label), confidence: conf, kingdom: kingdom(forLabel: label, item: item))
        }
        return parsed.isEmpty ? nil : parsed.sorted { $0.confidence > $1.confidence }
    }

    private static func extractDictArray(from value: Any) -> [[String: Any]]? {
        if let arr = value as? [[String: Any]] { return arr }
        if let str = value as? String,
           let data = str.data(using: .utf8),
           let obj = try? JSONSerialization.jsonObject(with: data),
           let arr = obj as? [[String: Any]] {
            return arr
        }
        return nil
    }

    private static func doubleValue(_ any: Any?) -> Double? {
        if let d = any as? Double { return d }
        if let i = any as? Int { return Double(i) }
        if let s = any as? String, let d = Double(s) { return d }
        return nil
    }

    private static let kingdomTokens: [String: OrganismIdentification.Kingdom] = [
        "animalia": .animal,
        "metazoa": .animal,
        "plantae": .plant,
        "viridiplantae": .plant,
        "fungi": .fungus
    ]

    private static func kingdom(forLabel label: String, item: [String: Any]) -> OrganismIdentification.Kingdom {
        if let raw = item["kingdom"] as? String, let k = kingdomTokens[raw.lowercased()] { return k }
        let lower = label.lowercased()
        for (key, value) in kingdomTokens where lower.contains(key) { return value }
        return .unknown
    }

    private static func prettify(_ s: String) -> String {
        let cleaned = s.replacingOccurrences(of: "_", with: " ")
        return cleaned
            .split(separator: " ", omittingEmptySubsequences: true)
            .enumerated()
            .map { idx, part in
                idx == 0 ? part.prefix(1).uppercased() + part.dropFirst() : String(part)
            }
            .joined(separator: " ")
    }

    /// Treats a 404 as a path-probing miss (so the outer loop can fall back to a different
    /// prefix), and bubbles other non-2xx responses as real errors.
    private static func assertOK(_ response: URLResponse, data: Data, label: String) throws {
        guard let http = response as? HTTPURLResponse else {
            throw NSError(domain: "BioCLIP", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "\(label): no HTTP response"])
        }
        if http.statusCode == 404 {
            let snippet = String(data: data.prefix(120), encoding: .utf8) ?? ""
            throw PathProbingError(underlying: NSError(
                domain: "BioCLIP", code: 404,
                userInfo: [NSLocalizedDescriptionKey: "\(label) 404 at \(http.url?.path ?? ""). \(snippet)"]
            ))
        }
        guard (200..<300).contains(http.statusCode) else {
            let snippet = String(data: data.prefix(240), encoding: .utf8) ?? ""
            throw NSError(domain: "BioCLIP", code: http.statusCode,
                          userInfo: [NSLocalizedDescriptionKey: "\(label) returned \(http.statusCode). \(snippet)"])
        }
    }
}

/// Lightweight tagged JSON value for inputs that follow the image in the Gradio `data` array.
enum GradioInput: Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)

    var jsonValue: Any {
        switch self {
        case .string(let s): return s
        case .number(let n): return n
        case .bool(let b): return b
        }
    }
}
