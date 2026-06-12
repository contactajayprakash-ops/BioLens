import Foundation

enum IdentifierBackend: String, CaseIterable, Identifiable {
    case vision
    case bioCLIP

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .vision: return "Apple Vision (on-device)"
        case .bioCLIP: return "BioCLIP (Hugging Face Space)"
        }
    }

    var subtitle: String {
        switch self {
        case .vision:
            return "Free, works offline, generic ImageNet-style labels."
        case .bioCLIP:
            return "Tree-of-Life model trained on 214M organism images across 925k+ taxa. Runs on a public HF Space."
        }
    }
}

/// Taxonomic ranks accepted by the BioCLIP demo's `/lambda` endpoint.
enum BioCLIPRank: String, CaseIterable, Identifiable {
    case kingdom = "Kingdom"
    case phylum = "Phylum"
    case `class` = "Class"
    case order = "Order"
    case family = "Family"
    case genus = "Genus"
    case species = "Species"

    var id: String { rawValue }
}

enum IdentifierConfigKey {
    static let backend = "biolens.identifier.backend"
    static let spaceRoot = "biolens.identifier.spaceRoot"
    static let apiName = "biolens.identifier.apiName"
    static let rank = "biolens.identifier.rank"
    static let token = "biolens.identifier.token"
    static let llmEnabled = "biolens.llm.enabled"
    static let llmModel = "biolens.llm.model"
    static let showReferenceImage = "biolens.ui.showReferenceImage"
}

enum IdentifierDefaults {
    /// Official BioCLIP demo Space root.
    static let spaceRoot = "https://imageomics-bioclip-demo.hf.space"
    /// Confirmed via `Client('imageomics/bioclip-demo').view_api()` — the Space's
    /// taxonomic classifier function is named `/lambda`. It takes `(img, rank)`.
    /// Alternate: `/zero_shot_classification` for custom-label CLIP-style scoring.
    static let apiName = "/lambda"
    static let rank: BioCLIPRank = .species
    /// Small, fast, no-license-accept default model on HF Inference Providers.
    static let llmModel = "Qwen/Qwen2.5-7B-Instruct"
}

struct IdentifierConfig: Sendable {
    var backend: IdentifierBackend
    var spaceRoot: String
    var apiName: String
    var rank: BioCLIPRank
    var token: String
    var llmEnabled: Bool
    var llmModel: String

    static func load() -> IdentifierConfig {
        let defaults = UserDefaults.standard
        let backendRaw = defaults.string(forKey: IdentifierConfigKey.backend) ?? IdentifierBackend.bioCLIP.rawValue
        let space = defaults.string(forKey: IdentifierConfigKey.spaceRoot) ?? IdentifierDefaults.spaceRoot
        let api = defaults.string(forKey: IdentifierConfigKey.apiName) ?? IdentifierDefaults.apiName
        let rankRaw = defaults.string(forKey: IdentifierConfigKey.rank) ?? IdentifierDefaults.rank.rawValue
        return IdentifierConfig(
            backend: IdentifierBackend(rawValue: backendRaw) ?? .vision,
            spaceRoot: space,
            apiName: api,
            rank: BioCLIPRank(rawValue: rankRaw) ?? IdentifierDefaults.rank,
            token: defaults.string(forKey: IdentifierConfigKey.token) ?? "",
            llmEnabled: defaults.object(forKey: IdentifierConfigKey.llmEnabled) as? Bool ?? true,
            llmModel: defaults.string(forKey: IdentifierConfigKey.llmModel) ?? IdentifierDefaults.llmModel
        )
    }

    /// Returns an extractor when LLM enrichment is enabled and the user has an HF token.
    /// Otherwise nil, and the analyzer falls back to Wikidata + regex.
    func makeFactExtractor() -> FactExtractor? {
        let trimmedToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard llmEnabled, !trimmedToken.isEmpty else { return nil }
        let modelName = llmModel.trimmingCharacters(in: .whitespacesAndNewlines)
        return FactExtractor(
            hfToken: trimmedToken,
            model: modelName.isEmpty ? IdentifierDefaults.llmModel : modelName
        )
    }

    func makeIdentifier() -> any OrganismIdentifier {
        switch backend {
        case .vision:
            return VisionOrganismIdentifier()
        case .bioCLIP:
            let trimmedRoot = spaceRoot.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedAPI = apiName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let url = URL(string: trimmedRoot), !trimmedRoot.isEmpty else {
                return VisionOrganismIdentifier()
            }
            let api = trimmedAPI.isEmpty ? IdentifierDefaults.apiName : trimmedAPI
            // `/lambda` takes (img, rank). Other endpoints (e.g. `/change_output`)
            // don't need extras here.
            let extras: [GradioInput] = (api == "/lambda" || api == "lambda")
                ? [.string(rank.rawValue)]
                : []
            let tokenTrimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
            return BioCLIPIdentifier(
                spaceRoot: url,
                apiName: api,
                extraInputs: extras,
                bearerToken: tokenTrimmed.isEmpty ? nil : tokenTrimmed
            )
        }
    }
}
