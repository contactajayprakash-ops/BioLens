import SwiftUI
import UIKit
import Observation

@Observable
@MainActor
final class ScanSession {
    enum Stage: Equatable {
        case idle
        case identifying
        case analyzing
        case done
        case failed(String)
    }

    var stage: Stage = .idle
    var lastImage: UIImage?
    var lastIdentification: OrganismIdentification?
    var lastProfile: OrganismProfile?
    var history: [HistoryEntry] = []

    private let analyzer: OrganismAnalyzer
    private let identifierOverride: (any OrganismIdentifier)?

    var activeBackend: IdentifierBackend {
        IdentifierConfig.load().backend
    }

    init(identifier: (any OrganismIdentifier)? = nil,
         analyzer: OrganismAnalyzer? = nil) {
        self.identifierOverride = identifier
        self.analyzer = analyzer ?? OrganismAnalyzer()
    }

    var isWorking: Bool {
        switch stage {
        case .identifying, .analyzing: return true
        default: return false
        }
    }

    struct HistoryEntry: Identifiable, Hashable {
        let id = UUID()
        let identification: OrganismIdentification
        let profile: OrganismProfile
        let date: Date
        let imageData: Data?

        var commonName: String { profile.commonName.isEmpty ? identification.label : profile.commonName }
        var scientificName: String { profile.scientificName }
        var kingdom: OrganismIdentification.Kingdom { identification.kingdom }
        var isRaisable: Bool { profile.isRaisable }
    }

    func process(_ image: UIImage) async {
        stage = .identifying
        lastImage = image
        lastIdentification = nil
        lastProfile = nil

        let identifier = identifierOverride ?? IdentifierConfig.load().makeIdentifier()
        let identification: OrganismIdentification
        do {
            identification = try await identifier.identify(image: image)
        } catch {
            stage = .failed(error.localizedDescription)
            return
        }
        lastIdentification = identification

        stage = .analyzing
        let profile = await analyzer.analyze(identification: identification)
        lastProfile = profile

        // Keep the full-size JPEG (compressed) so re-opening the detail view shows the
        // actual scan, not just a thumbnail.
        let storedImage = image.jpegData(compressionQuality: 0.7)
        history.insert(
            HistoryEntry(
                identification: identification,
                profile: profile,
                date: Date(),
                imageData: storedImage
            ),
            at: 0
        )
        if history.count > 20 { history = Array(history.prefix(20)) }

        stage = .done
    }
}

struct ContentView: View {
    @State private var session = ScanSession()
    @State private var showingPicker = false
    @State private var pickerSource: CameraScannerView.Source = .camera
    @State private var showingDetail = false
    @State private var showingSettings = false
    @State private var historySelection: ScanSession.HistoryEntry?
    @AppStorage(IdentifierConfigKey.backend) private var backendRaw: String = IdentifierBackend.bioCLIP.rawValue

    private var activeBackend: IdentifierBackend {
        IdentifierBackend(rawValue: backendRaw) ?? .vision
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    scanCard
                    backendBadge
                    libraryCard
                    historySection
                }
                .padding(.vertical)
            }
            .background(BioLensTheme.mintWash.ignoresSafeArea())
            .navigationTitle("")
            .toolbarBackground(BioLensTheme.mintWash, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
            .sheet(isPresented: $showingPicker) {
                CameraScannerView(
                    source: pickerSource,
                    onPicked: { image in
                        showingPicker = false
                        Task {
                            await session.process(image)
                            if case .done = session.stage {
                                showingDetail = true
                            }
                        }
                    },
                    onCancel: { showingPicker = false }
                )
                .ignoresSafeArea()
            }
            .sheet(isPresented: $showingDetail) {
                if let image = session.lastImage,
                   let id = session.lastIdentification,
                   let profile = session.lastProfile {
                    OrganismDetailView(image: image, identification: id, profile: profile)
                }
            }
            .sheet(item: $historySelection) { entry in
                let image = entry.imageData.flatMap(UIImage.init(data:))
                    ?? UIImage(systemName: "photo") ?? UIImage()
                OrganismDetailView(
                    image: image,
                    identification: entry.identification,
                    profile: entry.profile
                )
            }
            .overlay {
                if session.isWorking { workingOverlay }
            }
            .alert("Scan failed",
                   isPresented: Binding(
                    get: {
                        if case .failed = session.stage { return true }
                        return false
                    },
                    set: { if !$0 { session.stage = .idle } })) {
                Button("OK", role: .cancel) { session.stage = .idle }
            } message: {
                if case .failed(let msg) = session.stage {
                    Text(msg)
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(BioLensTheme.leaf)
                Text("BioLens")
                    .font(BioLensTheme.display(38))
                    .foregroundColor(BioLensTheme.forest)
            }
            Text("A care guide for any living thing. Snap a plant, animal, or fungus to get habitat, diet, size, lifespan, and care notes.")
                .font(.subheadline)
                .foregroundColor(BioLensTheme.inkSecondary)
        }
        .padding(.horizontal)
        .padding(.top, 4)
    }

    private var scanCard: some View {
        Button {
            pickerSource = .camera
            showingPicker = true
        } label: {
            HStack(spacing: 16) {
                ZStack {
                    Circle().fill(.white.opacity(0.18))
                        .frame(width: 56, height: 56)
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 28, weight: .bold))
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Identify & Care Guide")
                        .font(.system(.headline, design: .rounded).weight(.bold))
                    Text("Point your camera at any organism")
                        .font(.caption)
                        .opacity(0.9)
                }
                Spacer()
                Image(systemName: "arrow.right.circle.fill")
                    .font(.title2)
                    .opacity(0.85)
            }
            .padding(18)
            .frame(maxWidth: .infinity)
            .background(BioLensTheme.leafGradient)
            .foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: BioLensTheme.leaf.opacity(0.35), radius: 16, x: 0, y: 8)
        }
        .padding(.horizontal)
    }

    private var backendBadge: some View {
        Button {
            showingSettings = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: activeBackend == .bioCLIP ? "tree.fill" : "cpu")
                    .font(.title3)
                    .foregroundColor(BioLensTheme.leaf)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Identifying with \(activeBackend.displayName)")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(BioLensTheme.inkPrimary)
                    Text(activeBackend == .bioCLIP ? "Tree-of-Life model · tap to configure" : "Tap to switch to BioCLIP")
                        .font(.caption2)
                        .foregroundColor(BioLensTheme.inkSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundColor(BioLensTheme.inkSecondary)
                    .font(.caption)
            }
            .bioLensCard(padding: 12, corner: 14)
        }
        .buttonStyle(.plain)
        .padding(.horizontal)
    }

    private var libraryCard: some View {
        Button {
            pickerSource = .photoLibrary
            showingPicker = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.title3)
                    .foregroundColor(BioLensTheme.leaf)
                    .frame(width: 28)
                Text("Choose from Photo Library")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundColor(BioLensTheme.inkPrimary)
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundColor(BioLensTheme.inkSecondary)
                    .font(.caption)
            }
            .bioLensCard(padding: 14, corner: 14)
        }
        .buttonStyle(.plain)
        .padding(.horizontal)
    }

    @ViewBuilder
    private var historySection: some View {
        if session.history.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "leaf.circle.fill")
                    .font(.system(size: 38))
                    .foregroundColor(BioLensTheme.leaf)
                Text("No care guides yet")
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundColor(BioLensTheme.inkPrimary)
                Text("Snap any organism — pet, houseplant, wild animal, insect, fungus — to grow your library.")
                    .font(.caption)
                    .foregroundColor(BioLensTheme.inkSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .bioLensCard(padding: 20, corner: 18)
            .padding(.horizontal)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "leaf.fill")
                        .font(.footnote)
                        .foregroundColor(BioLensTheme.leaf)
                    Text("Recent Care Guides")
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundColor(BioLensTheme.inkPrimary)
                }
                .padding(.horizontal)
                VStack(spacing: 0) {
                    ForEach(Array(session.history.enumerated()), id: \.element.id) { idx, entry in
                        Button {
                            historySelection = entry
                        } label: {
                            HStack(spacing: 12) {
                                thumbnail(for: entry)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(entry.commonName)
                                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                                        .foregroundColor(BioLensTheme.inkPrimary)
                                    if !entry.scientificName.isEmpty {
                                        Text(entry.scientificName)
                                            .font(.caption.italic())
                                            .foregroundColor(BioLensTheme.inkSecondary)
                                    }
                                    HStack(spacing: 6) {
                                        Text(entry.kingdom.displayName).bioLensPill(tint: BioLensTheme.forest)
                                        Text(entry.isRaisable ? "raisable" : "wild")
                                            .bioLensPill(tint: entry.isRaisable ? BioLensTheme.leaf : BioLensTheme.inkSecondary)
                                        Text(entry.date, style: .relative)
                                            .font(.caption2)
                                            .foregroundColor(BioLensTheme.inkSecondary)
                                    }
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundColor(BioLensTheme.inkSecondary)
                            }
                            .padding(.vertical, 12)
                            .padding(.horizontal, 14)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if idx < session.history.count - 1 {
                            Divider()
                                .background(BioLensTheme.mint)
                                .padding(.leading, 72)
                        }
                    }
                }
                .background(BioLensTheme.card)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(BioLensTheme.mint, lineWidth: 1)
                )
                .shadow(color: BioLensTheme.leaf.opacity(0.08), radius: 10, x: 0, y: 4)
                .padding(.horizontal)
            }
        }
    }

    private func thumbnail(for entry: ScanSession.HistoryEntry) -> some View {
        Group {
            if let data = entry.imageData, let img = UIImage(data: data) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    BioLensTheme.mint
                    Image(systemName: entry.kingdom == .plant ? "leaf.fill" : "pawprint.fill")
                        .foregroundColor(BioLensTheme.leaf)
                }
            }
        }
        .frame(width: 54, height: 54)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(BioLensTheme.mint, lineWidth: 1)
        )
    }

    private var workingOverlay: some View {
        ZStack {
            Color.black.opacity(0.28).ignoresSafeArea()
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(BioLensTheme.mint)
                        .frame(width: 64, height: 64)
                    ProgressView()
                        .controlSize(.large)
                        .tint(BioLensTheme.forest)
                }
                Text(stageMessage)
                    .foregroundColor(BioLensTheme.inkPrimary)
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
            }
            .padding(26)
            .background(BioLensTheme.card)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: BioLensTheme.leaf.opacity(0.2), radius: 18, x: 0, y: 8)
        }
    }

    private var stageMessage: String {
        switch session.stage {
        case .identifying: return "Identifying organism…"
        case .analyzing: return "Building care guide…"
        default: return ""
        }
    }
}

#Preview {
    ContentView()
}
