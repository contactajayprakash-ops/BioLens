import SwiftUI

struct OrganismDetailView: View {
    let image: UIImage
    let identification: OrganismIdentification
    let profile: OrganismProfile
    @Environment(\.dismiss) private var dismiss
    @AppStorage(IdentifierConfigKey.showReferenceImage) private var showReferenceImage: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    heroImage
                    if showReferenceImage, let url = URL(string: profile.referenceImageURL), !profile.referenceImageURL.isEmpty {
                        referenceImageCard(url: url)
                    }
                    headerCard
                    if hasAnyQuickFact { quickFactsGrid }
                    if !cleaned(profile.behavior).isEmpty {
                        sectionCard(title: "Behavior", icon: "figure.run", tint: .pink) {
                            Text(cleaned(profile.behavior))
                                .font(.footnote)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    raisableCard
                    if !profile.careTips.isEmpty {
                        sectionCard(title: "Care Tips", icon: "leaf.circle.fill", tint: .green) {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(profile.careTips, id: \.self) { tip in
                                    bullet(tip)
                                }
                            }
                        }
                    }
                    if !profile.funFacts.isEmpty {
                        sectionCard(title: "Fun Facts", icon: "sparkles", tint: .purple) {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(profile.funFacts, id: \.self) { fact in
                                    bullet(fact)
                                }
                            }
                        }
                    }
                    if !profile.warnings.isEmpty {
                        sectionCard(title: "Heads up", icon: "exclamationmark.triangle.fill", tint: .orange) {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(profile.warnings, id: \.self) { w in
                                    bullet(w)
                                }
                            }
                        }
                    }
                    if !identification.alternatives.isEmpty {
                        alternativesCard
                    }
                    if !profile.sourceNote.isEmpty {
                        Text(profile.sourceNote)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 4)
                    }
                }
                .padding()
            }
            .background(BioLensTheme.mintWash.ignoresSafeArea())
            .toolbarBackground(BioLensTheme.mintWash, for: .navigationBar)
            .navigationTitle("Care Guide")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func referenceImageCard(url: URL) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "photo.fill")
                    .foregroundColor(BioLensTheme.leaf)
                Text("Reference photo")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundColor(BioLensTheme.inkPrimary)
                Spacer()
                Text("Wikipedia").bioLensPill(tint: BioLensTheme.forest)
            }
            AsyncImage(url: url) { phase in
                switch phase {
                case .empty:
                    ZStack {
                        BioLensTheme.mint
                        ProgressView().tint(BioLensTheme.leaf)
                    }
                case .success(let img):
                    img.resizable().scaledToFit()
                case .failure:
                    ZStack {
                        BioLensTheme.mint
                        VStack(spacing: 4) {
                            Image(systemName: "photo.badge.exclamationmark")
                            Text("Couldn't load reference").font(.caption2)
                        }
                        .foregroundColor(BioLensTheme.inkSecondary)
                    }
                @unknown default:
                    BioLensTheme.mint
                }
            }
            .frame(maxWidth: .infinity, maxHeight: 240)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .bioLensCard()
    }

    private var heroImage: some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFill()
            .frame(height: 230)
            .frame(maxWidth: .infinity)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(.white.opacity(0.6), lineWidth: 2)
            )
            .shadow(color: BioLensTheme.leaf.opacity(0.18), radius: 14, x: 0, y: 6)
            .overlay(alignment: .bottomLeading) {
                kingdomBadge
                    .padding(12)
            }
    }

    private var kingdomBadge: some View {
        HStack(spacing: 6) {
            Image(systemName: kingdomIcon)
            Text(identification.kingdom.displayName)
        }
        .font(.system(.caption, design: .rounded).weight(.bold))
        .foregroundColor(BioLensTheme.forest)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.white.opacity(0.95), in: Capsule())
        .overlay(Capsule().strokeBorder(BioLensTheme.mint, lineWidth: 1))
    }

    private var kingdomIcon: String {
        switch identification.kingdom {
        case .animal: return "pawprint.fill"
        case .plant: return "leaf.fill"
        case .fungus: return "circle.hexagongrid.fill"
        case .unknown: return "questionmark.circle.fill"
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(profile.commonName.isEmpty ? identification.label : profile.commonName)
                .font(.system(.title, design: .rounded).weight(.heavy))
                .foregroundColor(BioLensTheme.forest)
            if !profile.scientificName.isEmpty {
                Text(profile.scientificName)
                    .font(.subheadline.italic())
                    .foregroundColor(BioLensTheme.inkSecondary)
            }
            summaryBlock
                .foregroundColor(BioLensTheme.inkPrimary)
                .padding(.top, 4)
            if let url = wikipediaURL {
                Link(destination: url) {
                    HStack(spacing: 4) {
                        Image(systemName: "safari")
                        Text("Read on Wikipedia")
                    }
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundColor(BioLensTheme.leaf)
                }
                .padding(.top, 2)
            }
            HStack(spacing: 6) {
                Image(systemName: "wand.and.stars")
                    .font(.caption)
                Text("Identifier confidence: \(Int(identification.confidence * 100))%")
                    .font(.caption)
            }
            .foregroundColor(BioLensTheme.inkSecondary)
            .padding(.top, 4)
        }
        .bioLensCard()
    }

    /// Render summary as separate paragraphs so multi-paragraph Wikipedia extracts
    /// don't collapse into one wall of text.
    private var summaryBlock: some View {
        let paragraphs = profile.summary
            .split(separator: "\n", omittingEmptySubsequences: true)
            .map(String.init)
        return VStack(alignment: .leading, spacing: 10) {
            ForEach(paragraphs.indices, id: \.self) { idx in
                Text(paragraphs[idx])
                    .font(.body)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Best-effort Wikipedia URL from the profile name. The analyzer already prefers
    /// the canonical title when it found one.
    private var wikipediaURL: URL? {
        let name = profile.commonName.isEmpty ? identification.label : profile.commonName
        let cleaned = name.replacingOccurrences(of: " ", with: "_")
        guard let encoded = cleaned.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            return nil
        }
        return URL(string: "https://en.wikipedia.org/wiki/\(encoded)")
    }

    private var hasAnyQuickFact: Bool { !quickFactTiles.isEmpty }

    private var quickFactTiles: [(icon: String, label: String, value: String, tint: Color)] {
        [
            ("globe.americas.fill", "Habitat", cleaned(profile.habitat), BioLensTheme.leaf),
            ("fork.knife", profile.isRaisable ? "Diet / Needs" : "Diet", cleaned(profile.diet), Color(hex: 0xE89B3F)),
            ("ruler", "Size", cleaned(profile.size), Color(hex: 0x3FA7B5)),
            ("hourglass", "Lifespan", cleaned(profile.lifespan), Color(hex: 0x7F6AD8)),
            ("map", "Range", cleaned(profile.range), Color(hex: 0xB05FB0)),
            ("shield.lefthalf.filled", "Status", cleaned(profile.conservationStatus), Color(hex: 0xC75147))
        ].filter { !$0.value.isEmpty }
    }

    private var quickFactsGrid: some View {
        let columns = [GridItem(.flexible()), GridItem(.flexible())]
        return LazyVGrid(columns: columns, spacing: 12) {
            ForEach(quickFactTiles, id: \.label) { tile in
                factTile(icon: tile.icon, label: tile.label, value: tile.value, tint: tile.tint)
            }
        }
    }

    /// Strip historical placeholder strings so legacy/empty values never reach the UI.
    private func cleaned(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let placeholders: Set<String> = [
            "—", "-", "unknown", "n/a", "see description",
            "unknown — see article", "unknown - see article",
            "see article"
        ]
        return placeholders.contains(trimmed.lowercased()) ? "" : trimmed
    }

    private func factTile(icon: String, label: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.bold))
                Text(label)
                    .font(.system(.caption, design: .rounded).weight(.bold))
            }
            .foregroundColor(tint)
            Text(value)
                .font(.subheadline)
                .foregroundColor(BioLensTheme.inkPrimary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BioLensTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(tint.opacity(0.18), lineWidth: 1)
        )
        .shadow(color: BioLensTheme.leaf.opacity(0.05), radius: 6, x: 0, y: 2)
    }

    private var raisableCard: some View {
        let tint: Color = profile.isRaisable ? BioLensTheme.leaf : Color(hex: 0xC75147)
        return HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(tint.opacity(0.15))
                    .frame(width: 44, height: 44)
                Image(systemName: profile.isRaisable ? "house.fill" : "tree.fill")
                    .font(.title3.weight(.bold))
                    .foregroundColor(tint)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(profile.isRaisable ? "Raisable at home" : "Not suitable for home")
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundColor(BioLensTheme.inkPrimary)
                    Spacer()
                    if profile.isRaisable {
                        Text(profile.difficulty.label).bioLensPill(tint: tint)
                    }
                }
                Text(profile.raisableReason)
                    .font(.footnote)
                    .foregroundColor(BioLensTheme.inkSecondary)
            }
        }
        .bioLensCard()
    }

    @ViewBuilder
    private func sectionCard<Content: View>(title: String, icon: String, tint: Color, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                Text(title)
            }
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .foregroundColor(tint)
            content()
        }
        .bioLensCard()
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 8))
                .foregroundColor(BioLensTheme.leaf)
                .padding(.top, 5)
            Text(text)
                .font(.footnote)
                .foregroundColor(BioLensTheme.inkPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var alternativesCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "list.bullet.rectangle")
                Text("Could also be")
            }
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .foregroundColor(BioLensTheme.inkSecondary)
            ForEach(identification.alternatives, id: \.self) { alt in
                HStack {
                    Text(alt.label)
                        .font(.footnote)
                        .foregroundColor(BioLensTheme.inkPrimary)
                    Spacer()
                    Text("\(Int(alt.confidence * 100))%")
                        .bioLensPill(tint: BioLensTheme.forest)
                }
            }
        }
        .bioLensCard()
    }
}
