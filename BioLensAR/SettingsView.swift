import SwiftUI
import UIKit

struct SettingsView: View {
    @AppStorage(IdentifierConfigKey.backend) private var backendRaw: String = IdentifierBackend.bioCLIP.rawValue
    @AppStorage(IdentifierConfigKey.spaceRoot) private var spaceRoot: String = IdentifierDefaults.spaceRoot
    @AppStorage(IdentifierConfigKey.apiName) private var apiName: String = IdentifierDefaults.apiName
    @AppStorage(IdentifierConfigKey.rank) private var rankRaw: String = IdentifierDefaults.rank.rawValue
    @AppStorage(IdentifierConfigKey.token) private var token: String = ""
    @AppStorage(IdentifierConfigKey.llmEnabled) private var llmEnabled: Bool = true
    @AppStorage(IdentifierConfigKey.llmModel) private var llmModel: String = IdentifierDefaults.llmModel
    @AppStorage(IdentifierConfigKey.showReferenceImage) private var showReferenceImage: Bool = false

    @State private var testStatus: TestStatus = .idle
    @Environment(\.dismiss) private var dismiss

    enum TestStatus: Equatable {
        case idle
        case testing
        case success(String)
        case failure(String)
    }

    private var backend: IdentifierBackend {
        IdentifierBackend(rawValue: backendRaw) ?? .vision
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Identification model") {
                    Picker("Backend", selection: $backendRaw) {
                        ForEach(IdentifierBackend.allCases) { b in
                            Text(b.displayName).tag(b.rawValue)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()

                    Text(backend.subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if backend == .bioCLIP {
                    Section("Hugging Face Space") {
                        TextField("Space root URL", text: $spaceRoot)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        TextField("API name (e.g. /lambda)", text: $apiName)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if apiName.trimmingCharacters(in: .whitespaces) == "/lambda"
                            || apiName.trimmingCharacters(in: .whitespaces) == "lambda" {
                            Picker("Rank", selection: $rankRaw) {
                                ForEach(BioCLIPRank.allCases) { rank in
                                    Text(rank.rawValue).tag(rank.rawValue)
                                }
                            }
                        }


                        Button {
                            Task { await runTest() }
                        } label: {
                            HStack {
                                if case .testing = testStatus {
                                    ProgressView().controlSize(.small)
                                }
                                Text(testStatus == .testing ? "Pinging…" : "Test connection")
                            }
                        }
                        .disabled(spaceRoot.trimmingCharacters(in: .whitespaces).isEmpty || testStatus == .testing)

                        switch testStatus {
                        case .idle, .testing:
                            EmptyView()
                        case .success(let msg):
                            Label(msg, systemImage: "checkmark.circle.fill")
                                .foregroundColor(.green)
                                .font(.footnote)
                        case .failure(let msg):
                            Label(msg, systemImage: "xmark.octagon.fill")
                                .foregroundColor(.red)
                                .font(.footnote)
                        }

                        Button("Reset to BioCLIP demo defaults") {
                            spaceRoot = IdentifierDefaults.spaceRoot
                            apiName = IdentifierDefaults.apiName
                            rankRaw = IdentifierDefaults.rank.rawValue
                        }
                        .font(.footnote)
                    }

                    Section("Endpoints exposed by the demo Space") {
                        VStack(alignment: .leading, spacing: 6) {
                            endpointLine("/lambda", desc: "Taxonomic classifier. Inputs: (image, rank). This is the main one.")
                            endpointLine("/zero_shot_classification", desc: "CLIP-style scoring against custom labels you provide.")
                            endpointLine("/change_output", desc: "Helper — switches the UI display mode. Not used by BioLens.")
                            Text("Confirmed via `gradio_client.Client('imageomics/bioclip-demo').view_api()`. If you fork or rebuild the Space, re-run that to verify the names.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .padding(.top, 4)
                        }
                    }
                }

                Section("Display") {
                    Toggle("Show reference photo from Wikipedia", isOn: $showReferenceImage)
                    Text("When on, the care guide shows a Wikipedia reference photo of the identified organism alongside your scan — useful for visually confirming the match.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Section("Hugging Face access") {
                    SecureField("HF token", text: $token)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Text("One token covers both: optional private BioCLIP Space access AND the LLM that extracts structured habitat/diet/size/lifespan from Wikipedia. Create one at huggingface.co/settings/tokens (Read scope is enough).")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Section("Fact extraction") {
                    Toggle("Enrich with LLM (Wikipedia → fields)", isOn: $llmEnabled)
                    if llmEnabled {
                        TextField("LLM model", text: $llmModel)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button("Reset to default model") {
                            llmModel = IdentifierDefaults.llmModel
                        }
                        .font(.footnote)
                    }
                    Text(llmEnabled
                         ? "After identification, BioLens sends the Wikipedia article text + species name to this LLM via the HF Inference router and parses structured JSON back. Adds ~3–6 s per scan. Requires the HF token above."
                         : "Disabled. Quick-fact tiles will only fill from Wikidata (often sparse) or regex extraction.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Section("About") {
                    Text("BioLens is a care-guide app for any organism. It identifies what you photograph and pulls together a structured guide — habitat, diet, size, lifespan, and care or observation tips — using BioCLIP for identification and Wikipedia + Wikidata + an optional LLM for the guide content.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Section("About BioCLIP") {
                    Text("BioCLIP 2 is a vision foundation model trained on TreeOfLife-200M — 214M organism images across 925,000+ taxonomic classes. Zero-shot, few-shot, and far better at species than generic image classifiers. If the Space is unreachable or you haven't configured it, BioLens falls back to Apple's on-device Vision classifier.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Section("If scans fail with \"Space crashed\"") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("The public demo Space sometimes throws errors with `show_error=False`, which hides the real reason. Your fastest fixes:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text("• Duplicate the Space to your own HF account, edit `app.py` to set `show_error=True` in `launch()`, and point this app at your fork.")
                            .font(.caption2)
                        Text("• Or run pybioclip locally and wrap it in a small Gradio app (5 lines). Same `/lambda` contract works.")
                            .font(.caption2)
                        Text("• Or switch the backend above to Apple Vision until the upstream Space recovers.")
                            .font(.caption2)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(BioLensTheme.mintWash.ignoresSafeArea())
            .toolbarBackground(BioLensTheme.mintWash, for: .navigationBar)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func endpointLine(_ name: String, desc: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name)
                .font(.system(.footnote, design: .monospaced).weight(.semibold))
            Text(desc)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    /// Lightweight reachability check — just GETs the Space root.
    /// A full end-to-end test would burn a queue slot, so we keep this cheap.
    private func runTest() async {
        let trimmed = spaceRoot.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed) else {
            testStatus = .failure("Space root URL is invalid.")
            return
        }
        testStatus = .testing

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 12
        let trimmedToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedToken.isEmpty {
            request.setValue("Bearer \(trimmedToken)", forHTTPHeaderField: "Authorization")
        }

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                testStatus = .failure("No HTTP response.")
                return
            }
            if (200..<400).contains(http.statusCode) {
                testStatus = .success("Space is reachable (HTTP \(http.statusCode)).")
            } else {
                testStatus = .failure("Got HTTP \(http.statusCode). Space may be sleeping or private.")
            }
        } catch {
            testStatus = .failure(error.localizedDescription)
        }
    }
}
