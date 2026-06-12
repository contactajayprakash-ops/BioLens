import Foundation

struct OrganismIdentification: Hashable, Sendable {
    let label: String
    let confidence: Float
    let kingdom: Kingdom
    let alternatives: [Candidate]

    enum Kingdom: String, Hashable, Sendable {
        case animal
        case plant
        case fungus
        case unknown

        var displayName: String {
            switch self {
            case .animal: return "Animal"
            case .plant: return "Plant"
            case .fungus: return "Fungus"
            case .unknown: return "Organism"
            }
        }
    }

    struct Candidate: Hashable, Sendable {
        let label: String
        let confidence: Float
    }
}

struct OrganismProfile: Equatable, Sendable, Hashable {
    var commonName: String
    var scientificName: String
    var summary: String
    var isRaisable: Bool
    var raisableReason: String
    var difficulty: Difficulty
    var habitat: String
    var diet: String
    var size: String
    var lifespan: String
    var range: String = ""
    var behavior: String = ""
    var conservationStatus: String = ""
    var referenceImageURL: String = ""
    var careTips: [String]
    var funFacts: [String]
    var warnings: [String]
    var sourceNote: String

    enum Difficulty: String, Equatable, Sendable, Hashable {
        case notApplicable
        case beginner
        case intermediate
        case advanced
        case expert

        var label: String {
            switch self {
            case .notApplicable: return "Not raisable"
            case .beginner: return "Beginner"
            case .intermediate: return "Intermediate"
            case .advanced: return "Advanced"
            case .expert: return "Expert only"
            }
        }
    }
}

struct OrganismReport: Hashable, Sendable, Identifiable {
    let id = UUID()
    let identification: OrganismIdentification
    let profile: OrganismProfile
    let capturedAt: Date

    static func == (lhs: OrganismReport, rhs: OrganismReport) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
