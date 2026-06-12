import Foundation
@preconcurrency import Vision
import UIKit
import CoreImage

protocol OrganismIdentifier: Sendable {
    func identify(image: UIImage) async throws -> OrganismIdentification
}

enum IdentifierError: Error, LocalizedError {
    case invalidImage
    case noConfidentMatch
    case visionFailed(Error)
    /// The BioCLIP Space accepted the request but its own code crashed processing it.
    /// Distinct from a network/transport failure — there's nothing the app can do.
    case upstreamSpaceError(String)

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "The image could not be read."
        case .noConfidentMatch:
            return "Couldn't recognize any organism in that image. Try a clearer, closer shot."
        case .visionFailed(let error):
            return "Identification failed: \(error.localizedDescription)"
        case .upstreamSpaceError(let detail):
            return """
                The BioCLIP Space crashed processing this image and didn't expose a detailed reason. \
                This isn't a problem in BioLens — the Space's `show_error=True` flag is off.
                Try a different photo, retry in a moment, or duplicate the Space to your own HF account so you can fix it.
                (\(detail))
                """
        }
    }
}

/// Default on-device identifier built on Apple's `ClassifyImageRequest`.
/// Filters the broad ImageNet-like taxonomy down to plausible animal/plant labels and
/// maps them into our `OrganismIdentification` shape.
///
/// To swap in BioCLIP later (Core ML conversion or remote API), implement
/// `OrganismIdentifier` with a different concrete type and inject it where needed.
struct VisionOrganismIdentifier: OrganismIdentifier {
    func identify(image: UIImage) async throws -> OrganismIdentification {
        guard let cgImage = image.cgImage else { throw IdentifierError.invalidImage }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)

        let request = ClassifyImageRequest()
        let observations: [ClassificationObservation]
        do {
            observations = try await request.perform(on: cgImage, orientation: orientation)
        } catch {
            throw IdentifierError.visionFailed(error)
        }

        let filtered = observations
            .filter { $0.confidence >= 0.05 }
            .filter { Self.isLikelyOrganism($0.identifier) }
            .sorted { $0.confidence > $1.confidence }

        guard let top = filtered.first else {
            throw IdentifierError.noConfidentMatch
        }

        let alternatives = filtered.dropFirst().prefix(4).map {
            OrganismIdentification.Candidate(
                label: Self.prettify($0.identifier),
                confidence: Float($0.confidence)
            )
        }

        return OrganismIdentification(
            label: Self.prettify(top.identifier),
            confidence: Float(top.confidence),
            kingdom: Self.kingdom(for: top.identifier),
            alternatives: Array(alternatives)
        )
    }

    // MARK: - Heuristics

    private static let animalHints: Set<String> = [
        "animal", "mammal", "bird", "fish", "reptile", "amphibian", "insect", "arachnid",
        "spider", "snake", "lizard", "turtle", "frog", "toad", "salamander", "crustacean",
        "mollusk", "cat", "dog", "puppy", "kitten", "fox", "wolf", "bear", "deer", "elk",
        "moose", "horse", "cow", "sheep", "goat", "pig", "rabbit", "rodent", "mouse",
        "rat", "squirrel", "hamster", "guinea", "ferret", "hedgehog", "monkey", "ape",
        "primate", "elephant", "rhino", "hippo", "giraffe", "zebra", "lion", "tiger",
        "leopard", "cheetah", "jaguar", "lynx", "bobcat", "panda", "koala", "kangaroo",
        "whale", "dolphin", "shark", "ray", "octopus", "squid", "crab", "lobster", "shrimp",
        "ant", "bee", "wasp", "beetle", "butterfly", "moth", "dragonfly", "caterpillar",
        "scorpion", "tortoise", "iguana", "gecko", "chameleon", "axolotl", "newt",
        "parrot", "macaw", "cockatoo", "canary", "finch", "owl", "eagle", "hawk", "falcon",
        "chicken", "duck", "goose", "swan", "penguin", "flamingo", "peacock", "pigeon"
    ]

    private static let plantHints: Set<String> = [
        "plant", "tree", "flower", "shrub", "herb", "grass", "fern", "moss", "cactus",
        "succulent", "vine", "leaf", "blossom", "bloom", "rose", "tulip", "lily",
        "orchid", "daisy", "sunflower", "lavender", "fuchsia", "iris", "carnation",
        "marigold", "poppy", "hibiscus", "magnolia", "petal", "fruit", "vegetable",
        "berry", "mushroom", "fungus", "bamboo", "oak", "maple", "pine", "fir",
        "palm", "willow", "birch", "redwood", "spruce", "cedar", "eucalyptus",
        "monstera", "philodendron", "pothos", "aloe", "bonsai"
    ]

    private static func isLikelyOrganism(_ identifier: String) -> Bool {
        let lower = identifier.lowercased()
        for token in lower.split(whereSeparator: { !$0.isLetter }) {
            if animalHints.contains(String(token)) { return true }
            if plantHints.contains(String(token)) { return true }
        }
        if lower.contains("animal") || lower.contains("plant") { return true }
        return false
    }

    private static func kingdom(for identifier: String) -> OrganismIdentification.Kingdom {
        let lower = identifier.lowercased()
        let tokens = Set(lower.split(whereSeparator: { !$0.isLetter }).map { String($0) })
        if !tokens.intersection(animalHints).isEmpty || lower.contains("animal") { return .animal }
        if !tokens.intersection(plantHints).isEmpty || lower.contains("plant") { return .plant }
        if lower.contains("mushroom") || lower.contains("fungus") { return .fungus }
        return .unknown
    }

    private static func prettify(_ identifier: String) -> String {
        identifier
            .replacingOccurrences(of: "_", with: " ")
            .split(separator: " ")
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
            .joined(separator: " ")
    }
}

extension CGImagePropertyOrientation {
    init(_ uiOrientation: UIImage.Orientation) {
        switch uiOrientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
