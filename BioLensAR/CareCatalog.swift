import Foundation

/// Curated, offline-first care entries for common pets, houseplants, and frequently
/// encountered wild species. The analyzer fuzzy-matches the identifier's label against
/// each entry's `matches` tokens.
struct CareEntry: Sendable {
    let matches: [String]
    let commonName: String
    let scientificName: String
    let kingdom: OrganismIdentification.Kingdom
    let summary: String
    let isRaisable: Bool
    let raisableReason: String
    let difficulty: OrganismProfile.Difficulty
    let habitat: String
    let diet: String
    let size: String
    let lifespan: String
    let careTips: [String]
    let funFacts: [String]
    let warnings: [String]
}

enum CareCatalog {
    static let entries: [CareEntry] = [
        // MARK: - Pet mammals
        CareEntry(
            matches: ["dog", "puppy", "canine"],
            commonName: "Domestic Dog",
            scientificName: "Canis lupus familiaris",
            kingdom: .animal,
            summary: "A domesticated carnivorous mammal and one of the most common companion animals.",
            isRaisable: true,
            raisableReason: "Long-domesticated companion animal kept worldwide.",
            difficulty: .beginner,
            habitat: "Indoor home with daily outdoor exercise",
            diet: "Balanced commercial dog food, fresh water, occasional treats",
            size: "20–90 cm tall depending on breed",
            lifespan: "10–16 years",
            careTips: [
                "Walk at least once daily; more for high-energy breeds.",
                "Annual vet checkups and core vaccinations.",
                "Brush coat weekly; trim nails monthly.",
                "Socialize early and reward-based train consistently."
            ],
            funFacts: [
                "Dogs can learn over 150 words and gestures.",
                "Their sense of smell is up to 100,000× sharper than ours."
            ],
            warnings: []
        ),
        CareEntry(
            matches: ["cat", "kitten", "feline", "tabby", "persian", "siamese"],
            commonName: "Domestic Cat",
            scientificName: "Felis catus",
            kingdom: .animal,
            summary: "A small, agile carnivorous mammal kept widely as a companion.",
            isRaisable: true,
            raisableReason: "Long-domesticated companion animal.",
            difficulty: .beginner,
            habitat: "Indoor home (safer than free-roaming outdoors)",
            diet: "Obligate carnivore — high-protein wet/dry cat food and fresh water",
            size: "23–25 cm tall, 3.5–5 kg",
            lifespan: "12–18 years",
            careTips: [
                "Provide a clean litter box per cat plus one extra.",
                "Annual vet visits and core vaccinations.",
                "Offer climbing space and daily play with toys.",
                "Brush long-haired cats several times a week."
            ],
            funFacts: [
                "Cats sleep 12–16 hours a day.",
                "A cat's purr vibrates at 25–150 Hz, a range linked to tissue healing."
            ],
            warnings: []
        ),
        CareEntry(
            matches: ["hamster"],
            commonName: "Hamster",
            scientificName: "Cricetinae",
            kingdom: .animal,
            summary: "Small nocturnal rodents commonly kept as starter pets.",
            isRaisable: true,
            raisableReason: "Popular small pet, easy to house in a single cage.",
            difficulty: .beginner,
            habitat: "Solo cage with bedding, hideout, and wheel",
            diet: "Hamster seed mix, fresh vegetables, occasional protein",
            size: "5–18 cm depending on species",
            lifespan: "2–3 years",
            careTips: [
                "House Syrian hamsters alone — they fight if paired.",
                "Provide a solid (not wire) wheel of at least 20 cm.",
                "Spot-clean cage weekly, deep clean monthly.",
                "Handle gently in the evening when they're awake."
            ],
            funFacts: [
                "Their cheek pouches can stretch nearly to their hips.",
                "They run up to 9 km per night on a wheel."
            ],
            warnings: []
        ),
        CareEntry(
            matches: ["rabbit", "bunny"],
            commonName: "Domestic Rabbit",
            scientificName: "Oryctolagus cuniculus",
            kingdom: .animal,
            summary: "Social herbivorous mammals kept as house pets.",
            isRaisable: true,
            raisableReason: "Domesticated companion animal, often litter-trainable.",
            difficulty: .intermediate,
            habitat: "Spacious pen with free-roam time daily",
            diet: "Unlimited hay, fresh leafy greens, limited pellets",
            size: "20–50 cm",
            lifespan: "8–12 years",
            careTips: [
                "Hay should make up ~80% of diet.",
                "Spay/neuter to reduce health and behavior issues.",
                "Pair with a bonded friend — rabbits get lonely.",
                "Bunny-proof cords and baseboards before free-roaming."
            ],
            funFacts: [
                "Rabbits do 'binkies' — happy mid-air twists.",
                "Their teeth grow continuously throughout life."
            ],
            warnings: []
        ),
        CareEntry(
            matches: ["guinea pig", "cavy"],
            commonName: "Guinea Pig",
            scientificName: "Cavia porcellus",
            kingdom: .animal,
            summary: "Vocal, social rodents popular as family pets.",
            isRaisable: true,
            raisableReason: "Domesticated companion rodent.",
            difficulty: .beginner,
            habitat: "Large floor cage (≥0.7 m² per pig)",
            diet: "Unlimited hay, fresh vegetables, vitamin-C supplemented pellets",
            size: "20–25 cm",
            lifespan: "5–7 years",
            careTips: [
                "Always keep at least two — they need company.",
                "Daily fresh vegetables for vitamin C (they can't make it).",
                "Use paper or fleece bedding, never cedar shavings.",
                "Provide hideouts to reduce stress."
            ],
            funFacts: [
                "They 'popcorn' — leap straight up — when excited.",
                "They have over a dozen distinct vocalizations."
            ],
            warnings: []
        ),

        // MARK: - Birds
        CareEntry(
            matches: ["parrot", "macaw", "cockatoo", "cockatiel", "parakeet", "budgerigar", "budgie"],
            commonName: "Pet Parrot",
            scientificName: "Psittaciformes",
            kingdom: .animal,
            summary: "Highly intelligent, social birds known for mimicry and bonding.",
            isRaisable: true,
            raisableReason: "Common pet birds, though require significant commitment.",
            difficulty: .advanced,
            habitat: "Large cage with daily out-of-cage time",
            diet: "Pellet-based diet, fresh fruits/vegetables, limited seeds",
            size: "15–100 cm depending on species",
            lifespan: "15–80 years (species-dependent)",
            careTips: [
                "Provide several hours of social interaction daily.",
                "Rotate toys to prevent boredom and feather plucking.",
                "Avoid Teflon cookware fumes — fatal to birds.",
                "Cover cage at night for 10–12 hours of darkness."
            ],
            funFacts: [
                "African greys can solve puzzles at the level of a 5-year-old child.",
                "Some parrot species outlive their owners."
            ],
            warnings: ["Some larger species are protected under CITES — check local laws."]
        ),
        CareEntry(
            matches: ["chicken", "rooster", "hen"],
            commonName: "Chicken",
            scientificName: "Gallus gallus domesticus",
            kingdom: .animal,
            summary: "Domesticated fowl raised for eggs, meat, and companionship.",
            isRaisable: true,
            raisableReason: "Backyard livestock where zoning allows.",
            difficulty: .intermediate,
            habitat: "Predator-proof coop with outdoor run",
            diet: "Layer feed, kitchen scraps, foraged insects and greens",
            size: "30–45 cm",
            lifespan: "5–10 years",
            careTips: [
                "Keep at least three — they're flock animals.",
                "Provide 1 sq m of coop space per bird minimum.",
                "Collect eggs daily to prevent broodiness.",
                "Check local ordinances — many cities ban roosters."
            ],
            funFacts: [
                "Hens 'sing' a celebration cluck after laying.",
                "Chickens recognize over 100 individual faces."
            ],
            warnings: []
        ),

        // MARK: - Aquatic
        CareEntry(
            matches: ["goldfish"],
            commonName: "Goldfish",
            scientificName: "Carassius auratus",
            kingdom: .animal,
            summary: "Freshwater carp domesticated over a thousand years ago in China.",
            isRaisable: true,
            raisableReason: "Common aquarium fish, but need more space than people expect.",
            difficulty: .intermediate,
            habitat: "Filtered tank (≥75 L for one fancy goldfish, more for commons)",
            diet: "Quality flake/pellet food plus occasional vegetables",
            size: "15–45 cm depending on variety",
            lifespan: "10–25 years",
            careTips: [
                "Skip the bowl — they need a filtered tank with weekly water changes.",
                "Don't overfeed; uneaten food fouls water fast.",
                "They prefer cool water (18–22 °C), no heater needed.",
                "Don't house with tropical fish."
            ],
            funFacts: [
                "Pet goldfish can live 20+ years in proper conditions.",
                "They can recognize their owner's face."
            ],
            warnings: []
        ),
        CareEntry(
            matches: ["betta", "siamese fighting fish"],
            commonName: "Betta Fish",
            scientificName: "Betta splendens",
            kingdom: .animal,
            summary: "Colorful labyrinth fish from Southeast Asia, known for flowing fins.",
            isRaisable: true,
            raisableReason: "Popular freshwater pet with modest space needs.",
            difficulty: .beginner,
            habitat: "Heated, filtered tank of at least 20 L",
            diet: "High-protein betta pellets, occasional frozen bloodworms",
            size: "6–8 cm",
            lifespan: "3–5 years",
            careTips: [
                "Keep males alone — they fight other males to the death.",
                "Maintain water at 24–28 °C.",
                "Add live plants and gentle filtration.",
                "Weekly partial water changes (~25%)."
            ],
            funFacts: [
                "They breathe surface air through a labyrinth organ.",
                "Males build bubble nests at the water surface."
            ],
            warnings: []
        ),

        // MARK: - Reptiles & amphibians
        CareEntry(
            matches: ["snake", "python", "boa", "corn snake"],
            commonName: "Pet Snake",
            scientificName: "Serpentes",
            kingdom: .animal,
            summary: "Limbless reptiles commonly kept as pets, with care varying widely by species.",
            isRaisable: true,
            raisableReason: "Several beginner-friendly species (corn snake, ball python).",
            difficulty: .intermediate,
            habitat: "Secure terrarium with gradient heating and hides",
            diet: "Frozen-thawed rodents on a schedule (every 1–2 weeks)",
            size: "30–500+ cm depending on species",
            lifespan: "10–30 years",
            careTips: [
                "Research the specific species — needs vary dramatically.",
                "Provide a temperature gradient with a basking spot.",
                "Use a securely-locking enclosure — snakes are escape artists.",
                "Always have a fresh water dish big enough to soak in."
            ],
            funFacts: [
                "Snakes 'smell' with their tongue and Jacobson's organ.",
                "Some species can fast for months between meals."
            ],
            warnings: ["Many large constrictors and venomous species are illegal or restricted."]
        ),
        CareEntry(
            matches: ["turtle", "tortoise"],
            commonName: "Turtle or Tortoise",
            scientificName: "Testudines",
            kingdom: .animal,
            summary: "Shelled reptiles; turtles are aquatic, tortoises are terrestrial.",
            isRaisable: true,
            raisableReason: "Long-lived pets requiring specialized setups.",
            difficulty: .advanced,
            habitat: "Large enclosure with UVB lighting and basking area",
            diet: "Species-specific — many tortoises are herbivores, turtles are omnivores",
            size: "10–60+ cm depending on species",
            lifespan: "20–100+ years",
            careTips: [
                "UVB lighting is non-negotiable for shell and bone health.",
                "Aquatic turtles need powerful filtration and dry basking.",
                "Most species need much larger enclosures than pet stores suggest.",
                "Plan for their long lifespan — you may need to will them to someone."
            ],
            funFacts: [
                "Some tortoise species can live over 150 years.",
                "Their shell is part of their skeleton, not separate armor."
            ],
            warnings: ["Many wild-caught turtles are illegal — only buy captive-bred."]
        ),
        CareEntry(
            matches: ["frog", "tree frog", "dart frog"],
            commonName: "Pet Frog",
            scientificName: "Anura",
            kingdom: .animal,
            summary: "Tailless amphibians; some species are kept in captive vivariums.",
            isRaisable: true,
            raisableReason: "Common captive species like White's tree frogs are beginner-friendly.",
            difficulty: .intermediate,
            habitat: "Humid, planted vivarium with clean water area",
            diet: "Live insects — crickets, fruit flies, roaches",
            size: "2–25 cm depending on species",
            lifespan: "5–15 years",
            careTips: [
                "Never handle with bare, lotioned, or sanitizer-coated hands.",
                "Maintain 60–80% humidity for most species.",
                "Dust feeder insects with calcium and vitamin D3.",
                "Use dechlorinated water only."
            ],
            funFacts: [
                "Frogs drink through their skin, not their mouth.",
                "Some dart frogs in captivity lose their toxicity (their diet provided it)."
            ],
            warnings: ["Some species (e.g. wild dart frogs) are highly toxic in the wild."]
        ),
        CareEntry(
            matches: ["gecko", "leopard gecko", "crested gecko"],
            commonName: "Pet Gecko",
            scientificName: "Gekkota",
            kingdom: .animal,
            summary: "Small lizards known for vocalizations and adhesive toe pads.",
            isRaisable: true,
            raisableReason: "Leopard and crested geckos are widely kept beginner reptiles.",
            difficulty: .beginner,
            habitat: "Terrarium with hides, heat gradient, and substrate appropriate to species",
            diet: "Live insects; crested geckos also eat fruit-based diet",
            size: "10–30 cm",
            lifespan: "10–20 years",
            careTips: [
                "Leopard geckos need a heat mat, not UVB (debated, but viable).",
                "Crested geckos thrive at room temperature with humidity.",
                "Dust insects with calcium + D3 a few times per week.",
                "Never grab by the tail — it drops off as a defense."
            ],
            funFacts: [
                "Geckos can climb glass thanks to van der Waals forces on their toes.",
                "They lick their own eyeballs to clean them."
            ],
            warnings: []
        ),

        // MARK: - Wild & dangerous (not raisable)
        CareEntry(
            matches: ["bear", "grizzly", "black bear", "polar bear"],
            commonName: "Bear",
            scientificName: "Ursidae",
            kingdom: .animal,
            summary: "Large omnivorous mammals found across the Northern Hemisphere.",
            isRaisable: false,
            raisableReason: "Wild apex predator — illegal and dangerous to keep as a pet.",
            difficulty: .notApplicable,
            habitat: "Forests, mountains, and tundra depending on species",
            diet: "Omnivorous — berries, fish, mammals, plants",
            size: "120–280 cm",
            lifespan: "20–30 years in the wild",
            careTips: [],
            funFacts: [
                "Bears can run up to 56 km/h despite their size.",
                "Polar bears have black skin under white fur."
            ],
            warnings: ["Dangerous wildlife — never approach or feed in the wild."]
        ),
        CareEntry(
            matches: ["lion", "tiger", "leopard", "cheetah", "jaguar", "cougar", "puma"],
            commonName: "Big Cat",
            scientificName: "Pantherinae / Felinae",
            kingdom: .animal,
            summary: "Large wild felids, several species threatened or endangered.",
            isRaisable: false,
            raisableReason: "Apex predators — illegal as pets in most jurisdictions and unsafe.",
            difficulty: .notApplicable,
            habitat: "Savannah, forest, or jungle depending on species",
            diet: "Obligate carnivore — large ungulates and other mammals",
            size: "70–110 cm at shoulder",
            lifespan: "10–15 years in the wild",
            careTips: [],
            funFacts: [
                "A tiger's roar can be heard 3 km away.",
                "Cheetahs accelerate from 0 to 100 km/h in under 3 seconds."
            ],
            warnings: ["Protected species. Observe only from a safe distance in the wild or accredited sanctuaries."]
        ),
        CareEntry(
            matches: ["wolf", "coyote"],
            commonName: "Wild Canid",
            scientificName: "Canis spp.",
            kingdom: .animal,
            summary: "Wild relatives of the domestic dog, living in packs.",
            isRaisable: false,
            raisableReason: "Wild animal — illegal in most regions and ill-suited to captivity.",
            difficulty: .notApplicable,
            habitat: "Forest, tundra, grassland depending on species",
            diet: "Carnivorous — hunt in packs for large prey",
            size: "60–85 cm at shoulder",
            lifespan: "6–13 years in the wild",
            careTips: [],
            funFacts: [
                "Wolves communicate with at least 21 distinct facial expressions.",
                "A wolf's howl can travel up to 16 km across open terrain."
            ],
            warnings: []
        ),
        CareEntry(
            matches: ["deer", "elk", "moose", "buck", "doe"],
            commonName: "Deer",
            scientificName: "Cervidae",
            kingdom: .animal,
            summary: "Hoofed herbivorous mammals found on most continents.",
            isRaisable: false,
            raisableReason: "Wild ungulate — illegal to keep without specialized licensing.",
            difficulty: .notApplicable,
            habitat: "Forests, meadows, and grasslands",
            diet: "Grasses, leaves, fruits, and bark",
            size: "70–230 cm at shoulder depending on species",
            lifespan: "10–25 years in the wild",
            careTips: [],
            funFacts: [
                "Antlers regrow each year and can grow 2.5 cm a day.",
                "Deer have a near 310° field of vision."
            ],
            warnings: []
        ),
        CareEntry(
            matches: ["squirrel"],
            commonName: "Squirrel",
            scientificName: "Sciuridae",
            kingdom: .animal,
            summary: "Small, agile rodents that live in trees and on the ground.",
            isRaisable: false,
            raisableReason: "Wild rodent — illegal as pet in most regions.",
            difficulty: .notApplicable,
            habitat: "Forests, parks, and urban green spaces",
            diet: "Nuts, seeds, fruits, fungi, occasional insects",
            size: "20–30 cm body length",
            lifespan: "5–10 years in the wild",
            careTips: [],
            funFacts: [
                "Squirrels plant thousands of trees a year by forgetting buried nuts.",
                "They can rotate their hind feet 180° to climb down headfirst."
            ],
            warnings: []
        ),
        CareEntry(
            matches: ["eagle", "hawk", "falcon", "owl"],
            commonName: "Bird of Prey",
            scientificName: "Accipitriformes / Strigiformes",
            kingdom: .animal,
            summary: "Predatory birds with keen eyesight and powerful talons.",
            isRaisable: false,
            raisableReason: "Protected wild birds — keeping requires a falconry license.",
            difficulty: .notApplicable,
            habitat: "Forest, cliff, and open country depending on species",
            diet: "Small mammals, fish, reptiles, other birds",
            size: "20–100 cm",
            lifespan: "10–30 years",
            careTips: [],
            funFacts: [
                "A peregrine falcon can dive at over 320 km/h.",
                "Owls cannot move their eyes — they rotate their entire head instead."
            ],
            warnings: ["Protected under wildlife laws in most countries."]
        ),

        // MARK: - Houseplants
        CareEntry(
            matches: ["monstera", "swiss cheese plant"],
            commonName: "Monstera",
            scientificName: "Monstera deliciosa",
            kingdom: .plant,
            summary: "Tropical evergreen vine with iconic split leaves.",
            isRaisable: true,
            raisableReason: "Hardy and beginner-friendly tropical houseplant.",
            difficulty: .beginner,
            habitat: "Bright indirect light, warm humid air",
            diet: "Well-draining potting mix; water when top 2 cm of soil is dry",
            size: "1–3 m indoors",
            lifespan: "Decades with proper care",
            careTips: [
                "Wipe leaves monthly to keep them photosynthesizing efficiently.",
                "Provide a moss pole for larger leaves and stability.",
                "Repot every 1–2 years.",
                "Avoid direct sun — leaves scorch easily."
            ],
            funFacts: [
                "Mature plants produce edible fruit in the wild.",
                "The leaf holes are called 'fenestrations' and develop with age."
            ],
            warnings: ["Mildly toxic to pets if chewed."]
        ),
        CareEntry(
            matches: ["pothos", "devil's ivy", "epipremnum"],
            commonName: "Pothos",
            scientificName: "Epipremnum aureum",
            kingdom: .plant,
            summary: "Trailing tropical vine, famously resilient.",
            isRaisable: true,
            raisableReason: "One of the easiest houseplants to grow.",
            difficulty: .beginner,
            habitat: "Tolerates low to bright indirect light",
            diet: "Standard potting mix; let soil dry between waterings",
            size: "Trailing vines up to 3 m",
            lifespan: "10+ years",
            careTips: [
                "Skip watering if soil is still damp — they hate wet feet.",
                "Propagate easily by cutting below a node and rooting in water.",
                "Trim back leggy vines to encourage bushier growth.",
                "Tolerates neglect better than most plants."
            ],
            funFacts: [
                "Listed by NASA as a top air-purifying plant.",
                "Can survive in fluorescent-lit offices with no natural light."
            ],
            warnings: ["Toxic to cats and dogs if ingested."]
        ),
        CareEntry(
            matches: ["snake plant", "sansevieria", "mother-in-law's tongue", "dracaena trifasciata"],
            commonName: "Snake Plant",
            scientificName: "Dracaena trifasciata",
            kingdom: .plant,
            summary: "Stiff, upright succulent-like leaves; almost impossible to kill.",
            isRaisable: true,
            raisableReason: "Extremely forgiving of neglect.",
            difficulty: .beginner,
            habitat: "Any light from low to bright indirect",
            diet: "Cactus/succulent mix; water sparingly",
            size: "30–120 cm",
            lifespan: "10+ years",
            careTips: [
                "Water only when soil is fully dry — overwatering is the #1 killer.",
                "Use a pot with drainage.",
                "Dust leaves occasionally.",
                "Tolerates cold rooms down to ~10 °C."
            ],
            funFacts: [
                "One of the few plants that releases oxygen at night.",
                "Used historically to make bowstrings and fiber."
            ],
            warnings: ["Mildly toxic to pets."]
        ),
        CareEntry(
            matches: ["aloe", "aloe vera"],
            commonName: "Aloe Vera",
            scientificName: "Aloe barbadensis miller",
            kingdom: .plant,
            summary: "Succulent with thick, gel-filled leaves used medicinally for burns.",
            isRaisable: true,
            raisableReason: "Easy succulent for sunny windowsills.",
            difficulty: .beginner,
            habitat: "Bright direct sun, dry air",
            diet: "Cactus mix; water only when soil is bone dry",
            size: "30–60 cm",
            lifespan: "5–25 years",
            careTips: [
                "Water deeply but infrequently — every 2–3 weeks.",
                "Use a terracotta pot for better airflow.",
                "Move outdoors in summer if you can.",
                "Cut a leaf for fresh gel on minor burns."
            ],
            funFacts: [
                "Aloe gel has been used medicinally for over 6,000 years.",
                "It produces 'pups' you can divide and repot."
            ],
            warnings: ["Latex layer under skin can irritate; not for internal use without prep."]
        ),
        CareEntry(
            matches: ["cactus", "cacti", "saguaro", "prickly pear"],
            commonName: "Cactus",
            scientificName: "Cactaceae",
            kingdom: .plant,
            summary: "Succulent plants adapted to arid environments.",
            isRaisable: true,
            raisableReason: "Famously low-maintenance with bright light.",
            difficulty: .beginner,
            habitat: "Bright direct sun, dry air",
            diet: "Cactus soil; water sparingly when fully dry",
            size: "5 cm – several meters depending on species",
            lifespan: "10–200+ years",
            careTips: [
                "More cacti die from overwatering than under.",
                "South-facing window or grow light.",
                "Reduce water to nearly zero in winter.",
                "Repot every 2–3 years with gloves."
            ],
            funFacts: [
                "Saguaros can live 150+ years.",
                "Spines are highly modified leaves."
            ],
            warnings: ["Spines can cause painful injuries — handle with tongs or thick gloves."]
        ),
        CareEntry(
            matches: ["orchid", "phalaenopsis"],
            commonName: "Orchid",
            scientificName: "Orchidaceae",
            kingdom: .plant,
            summary: "Diverse flowering plants prized for elegant, long-lasting blooms.",
            isRaisable: true,
            raisableReason: "Phalaenopsis orchids are surprisingly approachable for beginners.",
            difficulty: .intermediate,
            habitat: "Bright indirect light, warm humid air",
            diet: "Bark-based orchid mix; ice cubes or weekly soak",
            size: "30–90 cm",
            lifespan: "10–20 years",
            careTips: [
                "Water by soaking, then let it drain completely.",
                "Use a clear pot to monitor root health.",
                "Cut the spent flower spike above a node to encourage rebloom.",
                "Mist around the plant, not on the leaves."
            ],
            funFacts: [
                "There are over 25,000 known orchid species.",
                "Vanilla flavor comes from an orchid pod."
            ],
            warnings: []
        ),
        CareEntry(
            matches: ["fern", "boston fern", "maidenhair"],
            commonName: "Fern",
            scientificName: "Polypodiopsida",
            kingdom: .plant,
            summary: "Ancient non-flowering plants reproducing by spores.",
            isRaisable: true,
            raisableReason: "Common houseplants when humidity is right.",
            difficulty: .intermediate,
            habitat: "Bright indirect light with high humidity",
            diet: "Peat-rich mix; keep evenly moist",
            size: "30–90 cm",
            lifespan: "5–10+ years indoors",
            careTips: [
                "Mist daily or place near a humidifier.",
                "Keep away from heating vents — dry air kills them.",
                "Trim brown fronds at the base.",
                "Repot annually."
            ],
            funFacts: [
                "Ferns predate dinosaurs by 200 million years.",
                "They reproduce via spores, not seeds."
            ],
            warnings: []
        ),
        CareEntry(
            matches: ["rose"],
            commonName: "Rose",
            scientificName: "Rosa",
            kingdom: .plant,
            summary: "Iconic flowering shrubs grown for fragrant blooms.",
            isRaisable: true,
            raisableReason: "Classic garden plant; many beginner-friendly cultivars.",
            difficulty: .intermediate,
            habitat: "Full sun outdoor garden",
            diet: "Rich soil with compost; deep weekly watering",
            size: "0.5–3 m",
            lifespan: "10–35 years",
            careTips: [
                "Plant in a spot with at least 6 hours of direct sun.",
                "Water at the base, not on leaves, to prevent black spot.",
                "Prune in early spring to shape and remove dead canes.",
                "Mulch around the base to retain moisture."
            ],
            funFacts: [
                "Some rose bushes in Europe are documented as over 1,000 years old.",
                "Rose hips are edible and rich in vitamin C."
            ],
            warnings: ["Thorns can scratch and introduce bacterial infections — wear gloves."]
        ),
        CareEntry(
            matches: ["sunflower"],
            commonName: "Sunflower",
            scientificName: "Helianthus annuus",
            kingdom: .plant,
            summary: "Annual flowering plant grown for seeds, oil, and ornament.",
            isRaisable: true,
            raisableReason: "Easy annual to grow from seed in any sunny spot.",
            difficulty: .beginner,
            habitat: "Full sun outdoor garden",
            diet: "Well-drained soil; regular deep watering",
            size: "0.5–4 m",
            lifespan: "One growing season (annual)",
            careTips: [
                "Sow seeds directly after last frost.",
                "Stake tall varieties to prevent toppling.",
                "Harvest heads when the back turns yellow-brown for seeds.",
                "Leave a head on the stalk for birds in fall."
            ],
            funFacts: [
                "Young flower heads track the sun across the sky (heliotropism).",
                "Some giant varieties exceed 4 m in a single season."
            ],
            warnings: []
        ),
        CareEntry(
            matches: ["bonsai"],
            commonName: "Bonsai",
            scientificName: "Various",
            kingdom: .plant,
            summary: "The art of growing miniaturized trees in shallow containers.",
            isRaisable: true,
            raisableReason: "Long-term horticultural practice with many tree species.",
            difficulty: .advanced,
            habitat: "Outdoor for most species, with a few indoor-tolerant exceptions",
            diet: "Specialized bonsai soil; frequent careful watering",
            size: "Typically 15–60 cm",
            lifespan: "Decades to centuries",
            careTips: [
                "Most bonsai are outdoor trees — research your species before bringing indoors.",
                "Water based on soil dryness, not a schedule.",
                "Repot every 2–5 years to refresh soil and prune roots.",
                "Prune and wire to shape during the growing season."
            ],
            funFacts: [
                "The oldest known bonsai is over 1,000 years old.",
                "'Bonsai' literally means 'tray planting'."
            ],
            warnings: []
        )
    ]

    /// Returns the best-matching entry for an identification label, or nil if none match well.
    ///
    /// Matching rules per keyword phrase in `entry.matches`:
    ///   - exact match of the whole needle           → +100
    ///   - needle contains the full phrase           → +30
    ///   - ALL tokens of the phrase appear as needle tokens (whole-word, kingdom-aware)
    ///                                               → +10
    /// Loose token-intersection (matching on any single shared word) was the source of
    /// false positives like "crested gecko" hitting "crested cockscomb". Requiring every
    /// token of a multi-word phrase to appear eliminates that.
    ///
    /// Kingdom guard: animal-only entries don't match plant labels, and vice versa — so
    /// "snake plant" labels never get pulled into the snake entry, etc.
    ///
    /// Final score must clear `minimumScore` to count as a real hit; otherwise the
    /// caller falls back to the generic wild/Wikipedia path.
    static func bestMatch(for identification: OrganismIdentification) -> CareEntry? {
        let needle = identification.label.lowercased()
        let needleTokens = Set(needle.split(whereSeparator: { !$0.isLetter }).map(String.init))
        let minimumScore = 30

        var best: (entry: CareEntry, score: Int)?
        for entry in entries {
            // Kingdom guard.
            if identification.kingdom == .animal && entry.kingdom == .plant { continue }
            if identification.kingdom == .plant && entry.kingdom == .animal { continue }

            var score = 0
            for token in entry.matches {
                let phrase = token.lowercased()
                let phraseTokens = Set(phrase.split(whereSeparator: { !$0.isLetter }).map(String.init))

                if needle == phrase {
                    score += 100
                } else if needle.contains(phrase) {
                    score += 30
                } else if !phraseTokens.isEmpty, phraseTokens.isSubset(of: needleTokens) {
                    // Every token of the phrase appears as a whole word in the needle.
                    score += 10
                }
            }
            if score >= minimumScore && (best == nil || score > best!.score) {
                best = (entry, score)
            }
        }
        return best?.entry
    }
}
