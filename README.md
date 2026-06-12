# BioLens

A care guide for any living thing. Point your camera at any plant, animal, or fungus and BioLens identifies it, then assembles a structured guide — habitat, diet, size, lifespan, raisability, and warnings about endangered or protected species.

## Inspiration

A pocket field guide for any living thing — so anyone with a phone can identify an organism and learn how (or whether) to care for it.

## What it does

Point your camera at any plant, animal, or fungus and BioLens identifies it, then assembles a care guide with habitat, diet, size, lifespan, raisability, and warnings about endangered or protected species.

## How we built it

SwiftUI iOS app that runs identification through the BioCLIP vision foundation model on a Hugging Face Gradio Space, then layers Wikipedia, Wikidata SPARQL, and an LLM extraction step (HF Inference + Qwen2.5) to build a structured care profile.

## Challenges we ran into

BioCLIP has no hosted REST API — we reverse-engineered the Gradio queue protocol, handled `/gradio_api/` path changes, parsed mixed-type SSE responses, and tuned accuracy.

## Accomplishments that we're proud of

We built a system that automatically converts Wikipedia's vast biological knowledge into structured species care profiles, enabling BioLens to scale to thousands of organisms without manual data entry.

## What we learned

We learned that species identification is much harder than it seems — even strong vision models can struggle with similar-looking organisms, image quality, and uncommon species. Building a useful app required designing around uncertainty rather than assuming the AI was always right.

## What's next for BioLens

Bundling a Core ML BioCLIP build for fully on-device identification, adding iNaturalist citizen-science contributions so scans help real biodiversity data, and surfacing IUCN conservation status as a hero badge to push the social-good angle further.

## Tech Stack

- **Languages / Platform:** Swift 6, SwiftUI, iOS 26, Xcode 26
- **Frameworks:** SwiftUI, Observation, Vision, Foundation, UIKit
- **Identification:** [BioCLIP 2](https://imageomics.github.io/bioclip/) via Hugging Face Gradio Space (with Apple Vision as on-device fallback)
- **Care guide pipeline:** Wikipedia REST + MediaWiki extracts + search, Wikidata SPARQL, Hugging Face Inference Router (Qwen 2.5 7B Instruct) for structured fact extraction
- **Persistence:** `UserDefaults` via `@AppStorage`

## Running locally

1. Open `BioLensAR.xcodeproj` in Xcode 26 or later.
2. Build & run on an iOS 26+ simulator or device.
3. Open **Settings** in the app and paste your Hugging Face token to enable BioCLIP identification and LLM-based fact extraction. Without a token, the app falls back to Apple Vision for identification and Wikipedia + Wikidata + regex for the care guide.

## License

MIT
