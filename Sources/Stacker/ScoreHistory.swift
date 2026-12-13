import Foundation
import Combine

struct ScoreEntry: Codable, Identifiable {
    let id: UUID
    let score: Int
    let lines: Int
    let duration: TimeInterval
    let date: Date

    enum CodingKeys: String, CodingKey {
        case id, score, lines, duration, date
    }

    init(id: UUID = UUID(), score: Int, lines: Int, duration: TimeInterval, date: Date = Date()) {
        self.id = id
        self.score = score
        self.lines = lines
        self.duration = duration
        self.date = date
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.score = try container.decode(Int.self, forKey: .score)
        self.lines = try container.decode(Int.self, forKey: .lines)
        self.duration = try container.decodeIfPresent(TimeInterval.self, forKey: .duration) ?? 0
        self.date = try container.decode(Date.self, forKey: .date)
    }

    var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    var formattedDuration: String {
        formatTime(duration)
    }
}

struct HistoryStorage: Codable {
    var entries: [ScoreEntry]            // Top 50 high scores for the Leaderboard
    var allRuns: [ScoreEntry]?           // Uncapped log of all individually recorded runs
    var archivedBaselineScore: Int?      // Aggregate score from legacy non-top-50 runs already counted in analytics
    var archivedBaselineGames: Int?      // Count of legacy non-top-50 runs already counted in analytics
    var totalPlayTime: Double
    var analytics: GameAnalytics?

    enum CodingKeys: String, CodingKey {
        case entries, allRuns, archivedBaselineScore, archivedBaselineGames, totalPlayTime, analytics
    }

    init(
        entries: [ScoreEntry],
        allRuns: [ScoreEntry]? = nil,
        archivedBaselineScore: Int? = nil,
        archivedBaselineGames: Int? = nil,
        totalPlayTime: Double,
        analytics: GameAnalytics? = nil
    ) {
        self.entries = entries
        self.allRuns = allRuns
        self.archivedBaselineScore = archivedBaselineScore
        self.archivedBaselineGames = archivedBaselineGames
        self.totalPlayTime = totalPlayTime
        self.analytics = analytics
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        entries = try c.decodeIfPresent([ScoreEntry].self, forKey: .entries) ?? []
        allRuns = try c.decodeIfPresent([ScoreEntry].self, forKey: .allRuns)
        archivedBaselineScore = try c.decodeIfPresent(Int.self, forKey: .archivedBaselineScore)
        archivedBaselineGames = try c.decodeIfPresent(Int.self, forKey: .archivedBaselineGames)
        totalPlayTime = try c.decodeIfPresent(Double.self, forKey: .totalPlayTime) ?? 0
        analytics = try c.decodeIfPresent(GameAnalytics.self, forKey: .analytics)
    }
}

struct GameAnalytics: Codable {
    var totalGamesPlayed: Int
    var totalPlayTime: Double
    var totalScore: Int
    var totalLinesCleared: Int
    var totalPiecesPlaced: Int

    var longestRunDuration: Double
    var dangerZoneSurvivalTime: Double // Time spent surviving with stack at row <= 6

    var hardDropCount: Int
    var hardDropTotalRows: Int
    var softDropCount: Int

    var singlesCount: Int
    var doublesCount: Int
    var triplesCount: Int
    var tetrisCount: Int

    var pieceCounts: [Int] // 0: T, 1: I, 2: O, 3: L, 4: J, 5: S, 6: Z

    var highestScore: Int
    var highestLines: Int

    init(
        totalGamesPlayed: Int = 0,
        totalPlayTime: Double = 0,
        totalScore: Int = 0,
        totalLinesCleared: Int = 0,
        totalPiecesPlaced: Int = 0,
        longestRunDuration: Double = 0,
        dangerZoneSurvivalTime: Double = 0,
        hardDropCount: Int = 0,
        hardDropTotalRows: Int = 0,
        softDropCount: Int = 0,
        singlesCount: Int = 0,
        doublesCount: Int = 0,
        triplesCount: Int = 0,
        tetrisCount: Int = 0,
        pieceCounts: [Int] = [0, 0, 0, 0, 0, 0, 0],
        highestScore: Int = 0,
        highestLines: Int = 0
    ) {
        self.totalGamesPlayed = totalGamesPlayed
        self.totalPlayTime = totalPlayTime
        self.totalScore = totalScore
        self.totalLinesCleared = totalLinesCleared
        self.totalPiecesPlaced = totalPiecesPlaced
        self.longestRunDuration = longestRunDuration
        self.dangerZoneSurvivalTime = dangerZoneSurvivalTime
        self.hardDropCount = hardDropCount
        self.hardDropTotalRows = hardDropTotalRows
        self.softDropCount = softDropCount
        self.singlesCount = singlesCount
        self.doublesCount = doublesCount
        self.triplesCount = triplesCount
        self.tetrisCount = tetrisCount
        self.pieceCounts = pieceCounts
        self.highestScore = highestScore
        self.highestLines = highestLines
    }

    enum CodingKeys: String, CodingKey {
        case totalGamesPlayed, totalPlayTime, totalScore, totalLinesCleared, totalPiecesPlaced
        case longestRunDuration, dangerZoneSurvivalTime
        case hardDropCount, hardDropTotalRows, softDropCount
        case singlesCount, doublesCount, triplesCount, tetrisCount
        case pieceCounts, highestScore, highestLines
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        totalGamesPlayed = try c.decodeIfPresent(Int.self, forKey: .totalGamesPlayed) ?? 0
        totalPlayTime = try c.decodeIfPresent(Double.self, forKey: .totalPlayTime) ?? 0
        totalScore = try c.decodeIfPresent(Int.self, forKey: .totalScore) ?? 0
        totalLinesCleared = try c.decodeIfPresent(Int.self, forKey: .totalLinesCleared) ?? 0
        totalPiecesPlaced = try c.decodeIfPresent(Int.self, forKey: .totalPiecesPlaced) ?? 0
        longestRunDuration = try c.decodeIfPresent(Double.self, forKey: .longestRunDuration) ?? 0
        dangerZoneSurvivalTime = try c.decodeIfPresent(Double.self, forKey: .dangerZoneSurvivalTime) ?? 0
        hardDropCount = try c.decodeIfPresent(Int.self, forKey: .hardDropCount) ?? 0
        hardDropTotalRows = try c.decodeIfPresent(Int.self, forKey: .hardDropTotalRows) ?? 0
        softDropCount = try c.decodeIfPresent(Int.self, forKey: .softDropCount) ?? 0
        singlesCount = try c.decodeIfPresent(Int.self, forKey: .singlesCount) ?? 0
        doublesCount = try c.decodeIfPresent(Int.self, forKey: .doublesCount) ?? 0
        triplesCount = try c.decodeIfPresent(Int.self, forKey: .triplesCount) ?? 0
        tetrisCount = try c.decodeIfPresent(Int.self, forKey: .tetrisCount) ?? 0
        pieceCounts = try c.decodeIfPresent([Int].self, forKey: .pieceCounts) ?? [0, 0, 0, 0, 0, 0, 0]
        highestScore = try c.decodeIfPresent(Int.self, forKey: .highestScore) ?? 0
        highestLines = try c.decodeIfPresent(Int.self, forKey: .highestLines) ?? 0
    }

    var tetrisRate: Double {
        let linesFromTetrises = tetrisCount * 4
        guard totalLinesCleared > 0 else { return 0 }
        return min(100.0, (Double(linesFromTetrises) / Double(totalLinesCleared)) * 100.0)
    }

    var averageRunDuration: Double {
        guard totalGamesPlayed > 0 else { return 0 }
        return totalPlayTime / Double(totalGamesPlayed)
    }

    var averageScore: Int {
        guard totalGamesPlayed > 0 else { return 0 }
        return totalScore / totalGamesPlayed
    }

    var piecesPerMinute: Double {
        let minutes = totalPlayTime / 60.0
        guard minutes >= 0.1 else { return 0 }
        return Double(totalPiecesPlaced) / minutes
    }

    var scorePerMinute: Double {
        scorePerMinute(liveScore: 0)
    }

    func scorePerMinute(liveScore: Int) -> Double {
        let minutes = totalPlayTime / 60.0
        guard minutes >= 0.1 else { return 0 }
        return Double(totalScore + max(0, liveScore)) / minutes
    }

    var hardDropPercentage: Double {
        let total = hardDropCount + softDropCount
        guard total > 0 else { return 0 }
        return (Double(hardDropCount) / Double(total)) * 100.0
    }

    var favoritePieceIndex: Int? {
        guard pieceCounts.reduce(0, +) > 0 else { return nil }
        return pieceCounts.indices.max(by: { pieceCounts[$0] < pieceCounts[$1] })
    }

    var archetype: (title: String, subtitle: String, icon: String, color: String) {
        if dangerZoneSurvivalTime >= 30 && dangerZoneSurvivalTime > totalPlayTime * 0.12 {
            return ("Danger Walker", "Thrives inches from the ceiling line", "flame.fill", "#FF0D72")
        } else if tetrisRate >= 35 && tetrisCount >= 2 {
            return ("Tetris Architect", "Master of massive 4-line quad clears", "sparkles", "#F538FF")
        } else if hardDropPercentage >= 60 && hardDropCount >= 20 {
            return ("Speed Demon", "Aggressively slams pieces with spacebar", "bolt.fill", "#0DC2FF")
        } else if longestRunDuration >= 300 {
            return ("Endurance Titan", "Survivor of long endurance runs", "shield.fill", "#0DFF72")
        } else if totalGamesPlayed >= 5 {
            return ("Tactical Stacker", "Balanced and methodical gameplay", "target", "#FFE138")
        } else {
            return ("Rising Stacker", "Sharpening stacking reflexes", "gamecontroller.fill", "#3877FF")
        }
    }
}

enum ThemeAnimationKind: String {
    case none
    case metaballs
    case outrunGrid
    case voronoiCrystal
    case digitalMatrix
    case spaceOdyssey
    case midnightCity
    case cyberpunkCity
    case gargantua
    case strangeAttractor
    case nimitzAuroras
    case hyperTunnel
    case apexSupernova

    var metalModeIndex: Int32 {
        switch self {
        case .none: return 0
        case .metaballs: return 1
        case .outrunGrid: return 2
        case .voronoiCrystal: return 3
        case .digitalMatrix: return 4
        case .spaceOdyssey: return 5
        case .midnightCity: return 6
        case .cyberpunkCity: return 7
        case .gargantua: return 8
        case .strangeAttractor: return 9
        case .nimitzAuroras: return 10
        case .hyperTunnel: return 11
        case .apexSupernova: return 12
        }
    }
}

struct StackerThemeSpec {
    let displayName: String
    let bgTopHex: String
    let bgBottomHex: String
    let accentHex: String
    let secondaryAccentHex: String
    let cardHex: String
    let isAnimated: Bool
    let animationKind: ThemeAnimationKind
    let tagline: String
}

enum StackerThemeID: String, Codable, CaseIterable, Identifiable {
    case pureClassic = "pureClassic"
    case arcticFrosted = "arcticFrosted"
    case cobaltArcade = "cobaltArcade"
    case emeraldTerminal = "emeraldTerminal"
    case amberForge = "amberForge"
    case rubyVelvet = "rubyVelvet"
    case royalAmethyst = "royalAmethyst"
    case nordicTwilight = "nordicTwilight"
    case metaballLava = "metaballLava"
    case synthwaveGrid = "synthwaveGrid"
    case voronoiCrystal = "voronoiCrystal"
    case digitalCascade = "digitalCascade"
    case spaceOdyssey = "spaceOdyssey"
    case midnightCity = "midnightCity"
    case cyberpunk2099 = "cyberpunk2099"
    case gargantua = "gargantua"
    case strangeAttractor = "strangeAttractor"
    case nimitzAuroras = "nimitzAuroras"
    case hyperTunnel = "hyperTunnel"
    case apexHologram = "apexHologram"

    var id: String { rawValue }

    var spec: StackerThemeSpec {
        switch self {
        case .pureClassic:
            return StackerThemeSpec(
                displayName: "Pure Classic",
                bgTopHex: "#151518",
                bgBottomHex: "#0E0E11",
                accentHex: "#FFE138",
                secondaryAccentHex: "#A1A1AA",
                cardHex: "#1E1E22",
                isAnimated: false,
                animationKind: .none,
                tagline: "Original dark slate UI & crisp classic accents"
            )
        case .arcticFrosted:
            return StackerThemeSpec(
                displayName: "Arctic Frost",
                bgTopHex: "#0F2438",
                bgBottomHex: "#09131F",
                accentHex: "#7DD3FC",
                secondaryAccentHex: "#E0F2FE",
                cardHex: "#102133",
                isAnimated: false,
                animationKind: .none,
                tagline: "Clean glacial steel-blue panels & frost trim"
            )
        case .cobaltArcade:
            return StackerThemeSpec(
                displayName: "Cobalt Arcade",
                bgTopHex: "#0B1D4A",
                bgBottomHex: "#050B1F",
                accentHex: "#0DC2FF",
                secondaryAccentHex: "#3877FF",
                cardHex: "#0B193D",
                isAnimated: false,
                animationKind: .none,
                tagline: "Rich deep arcade sapphire chrome & electric cyan"
            )
        case .emeraldTerminal:
            return StackerThemeSpec(
                displayName: "Emerald Terminal",
                bgTopHex: "#072117",
                bgBottomHex: "#03100B",
                accentHex: "#22C55E",
                secondaryAccentHex: "#34D399",
                cardHex: "#071B13",
                isAnimated: false,
                animationKind: .none,
                tagline: "Clean phosphor green hacker terminal console chrome"
            )
        case .amberForge:
            return StackerThemeSpec(
                displayName: "Amber Forge",
                bgTopHex: "#291607",
                bgBottomHex: "#120903",
                accentHex: "#FFB020",
                secondaryAccentHex: "#FF7B00",
                cardHex: "#211307",
                isAnimated: false,
                animationKind: .none,
                tagline: "Warm obsidian bronze & burnished molten amber"
            )
        case .rubyVelvet:
            return StackerThemeSpec(
                displayName: "Ruby Velvet",
                bgTopHex: "#2B0914",
                bgBottomHex: "#120308",
                accentHex: "#FF2E63",
                secondaryAccentHex: "#FB7185",
                cardHex: "#210710",
                isAnimated: false,
                animationKind: .none,
                tagline: "Deep wine crimson velvet chrome & vivid rose highlights"
            )
        case .royalAmethyst:
            return StackerThemeSpec(
                displayName: "Royal Amethyst",
                bgTopHex: "#210E3B",
                bgBottomHex: "#0E051C",
                accentHex: "#C084FC",
                secondaryAccentHex: "#A855F7",
                cardHex: "#190B2D",
                isAnimated: false,
                animationKind: .none,
                tagline: "Deep ultraviolet velvet & orchid purple trim"
            )
        case .nordicTwilight:
            return StackerThemeSpec(
                displayName: "Nordic Twilight",
                bgTopHex: "#0C1E26",
                bgBottomHex: "#121024",
                accentHex: "#2DD4BF",
                secondaryAccentHex: "#FDE68A",
                cardHex: "#0E1922",
                isAnimated: false,
                animationKind: .none,
                tagline: "Calm teal dusk fading into subtle champagne midnight"
            )
        case .metaballLava:
            return StackerThemeSpec(
                displayName: "Metaball Lava",
                bgTopHex: "#041C26",
                bgBottomHex: "#020A10",
                accentHex: "#22D3EE",
                secondaryAccentHex: "#34D399",
                cardHex: "#041520",
                isAnimated: true,
                animationKind: .metaballs,
                tagline: "GPU distance-field liquid metaballs merging smoothly"
            )
        case .synthwaveGrid:
            return StackerThemeSpec(
                displayName: "Outrun Horizon",
                bgTopHex: "#230833",
                bgBottomHex: "#0D051F",
                accentHex: "#FF3CAC",
                secondaryAccentHex: "#00F5D4",
                cardHex: "#180828",
                isAnimated: true,
                animationKind: .outrunGrid,
                tagline: "GPU raycasted 80s grid floor, peaks & segmented sunset"
            )
        case .voronoiCrystal:
            return StackerThemeSpec(
                displayName: "Voronoi Glass",
                bgTopHex: "#0A1026",
                bgBottomHex: "#050712",
                accentHex: "#60A5FA",
                secondaryAccentHex: "#A855F7",
                cardHex: "#090F22",
                isAnimated: true,
                animationKind: .voronoiCrystal,
                tagline: "GPU stained-glass cellular energy veins shifting in real time"
            )
        case .digitalCascade:
            return StackerThemeSpec(
                displayName: "Digital Matrix",
                bgTopHex: "#041C11",
                bgBottomHex: "#020B07",
                accentHex: "#22C55E",
                secondaryAccentHex: "#86EFAC",
                cardHex: "#061810",
                isAnimated: true,
                animationKind: .digitalMatrix,
                tagline: "CRT phosphor bloom & luminous staggered glyph rain"
            )
        case .spaceOdyssey:
            return StackerThemeSpec(
                displayName: "Space Odyssey",
                bgTopHex: "#090820",
                bgBottomHex: "#03030A",
                accentHex: "#A5B4FC",
                secondaryAccentHex: "#38BDF8",
                cardHex: "#08081B",
                isAnimated: true,
                animationKind: .spaceOdyssey,
                tagline: "Volumetric FBM cosmic nebula, ringed Saturn & meteor streaks"
            )
        case .midnightCity:
            return StackerThemeSpec(
                displayName: "Midnight City",
                bgTopHex: "#0A1124",
                bgBottomHex: "#040610",
                accentHex: "#38BDF8",
                secondaryAccentHex: "#FBBF24",
                cardHex: "#0A1020",
                isAnimated: true,
                animationKind: .midnightCity,
                tagline: "Nocturne skyline, wet neon puddle shimmer, beacons & rain"
            )
        case .cyberpunk2099:
            return StackerThemeSpec(
                displayName: "Cyberpunk 2099",
                bgTopHex: "#180624",
                bgBottomHex: "#060C1A",
                accentHex: "#00F0FF",
                secondaryAccentHex: "#FF2A85",
                cardHex: "#110820",
                isAnimated: true,
                animationKind: .cyberpunkCity,
                tagline: "Neon bokeh rain, megatowers & flying vehicle light-trails"
            )
        case .gargantua:
            return StackerThemeSpec(
                displayName: "Gargantua",
                bgTopHex: "#13091F",
                bgBottomHex: "#040208",
                accentHex: "#F59E0B",
                secondaryAccentHex: "#818CF8",
                cardHex: "#0F0717",
                isAnimated: true,
                animationKind: .gargantua,
                tagline: "Gravitational ray-bent black hole & Doppler accretion disk"
            )
        case .strangeAttractor:
            return StackerThemeSpec(
                displayName: "Strange Attractor",
                bgTopHex: "#120A28",
                bgBottomHex: "#060312",
                accentHex: "#E879F9",
                secondaryAccentHex: "#38BDF8",
                cardHex: "#0E081F",
                isAnimated: true,
                animationKind: .strangeAttractor,
                tagline: "Curl-flow chaos equations weaving luminous silk plasma"
            )
        case .nimitzAuroras:
            return StackerThemeSpec(
                displayName: "Nimitz Auroras",
                bgTopHex: "#061D22",
                bgBottomHex: "#060816",
                accentHex: "#2DD4BF",
                secondaryAccentHex: "#A78BFA",
                cardHex: "#09171E",
                isAnimated: true,
                animationKind: .nimitzAuroras,
                tagline: "Raymarched volumetric FBM Northern Lights curtains"
            )
        case .hyperTunnel:
            return StackerThemeSpec(
                displayName: "Hyper Tunnel",
                bgTopHex: "#0C1726",
                bgBottomHex: "#040810",
                accentHex: "#0DC2FF",
                secondaryAccentHex: "#E2E8F0",
                cardHex: "#0B1320",
                isAnimated: true,
                animationKind: .hyperTunnel,
                tagline: "3D raymarched infinite octagonal chrome & cyan light tunnel"
            )
        case .apexHologram:
            return StackerThemeSpec(
                displayName: "Apex Supernova",
                bgTopHex: "#190C2B",
                bgBottomHex: "#070410",
                accentHex: "#FFE138",
                secondaryAccentHex: "#F538FF",
                cardHex: "#120A1E",
                isAnimated: true,
                animationKind: .apexSupernova,
                tagline: "Domain-warped chromatic plasma, constellations & prism crown"
            )
        }
    }
}

struct CumulativeRewardTier: Identifiable, Equatable {
    let id: Int
    let numeral: String
    let title: String
    let minScore: Int
    let icon: String
    let hexColor: String
    let themeID: StackerThemeID
}

enum CumulativeTierCatalog {
    static let allTiers: [CumulativeRewardTier] = [
        CumulativeRewardTier(id: 1, numeral: "I", title: "Novice Stacker", minScore: 0, icon: "cube.fill", hexColor: "#FFE138", themeID: .pureClassic),
        CumulativeRewardTier(id: 2, numeral: "II", title: "Apprentice", minScore: 15_000, icon: "hammer.fill", hexColor: "#7DD3FC", themeID: .arcticFrosted),
        CumulativeRewardTier(id: 3, numeral: "III", title: "Block Initiate", minScore: 50_000, icon: "diamond.fill", hexColor: "#0DC2FF", themeID: .cobaltArcade),
        CumulativeRewardTier(id: 4, numeral: "IV", title: "Pattern Seeker", minScore: 125_000, icon: "terminal.fill", hexColor: "#22C55E", themeID: .emeraldTerminal),
        CumulativeRewardTier(id: 5, numeral: "V", title: "Tempo Builder", minScore: 250_000, icon: "flame.fill", hexColor: "#FFB020", themeID: .amberForge),
        CumulativeRewardTier(id: 6, numeral: "VI", title: "Line Architect", minScore: 500_000, icon: "shield.fill", hexColor: "#FF2E63", themeID: .rubyVelvet),
        CumulativeRewardTier(id: 7, numeral: "VII", title: "Millionaire", minScore: 1_000_000, icon: "star.fill", hexColor: "#C084FC", themeID: .royalAmethyst),
        CumulativeRewardTier(id: 8, numeral: "VIII", title: "Emerald Strategist", minScore: 1_750_000, icon: "sun.max.fill", hexColor: "#2DD4BF", themeID: .nordicTwilight),
        CumulativeRewardTier(id: 9, numeral: "IX", title: "Combo Virtuoso", minScore: 2_750_000, icon: "drop.fill", hexColor: "#22D3EE", themeID: .metaballLava),
        CumulativeRewardTier(id: 10, numeral: "X", title: "Cobalt Master", minScore: 4_000_000, icon: "sparkles", hexColor: "#FF3CAC", themeID: .synthwaveGrid),
        CumulativeRewardTier(id: 11, numeral: "XI", title: "Obsidian Elite", minScore: 6_000_000, icon: "hexagon.fill", hexColor: "#60A5FA", themeID: .voronoiCrystal),
        CumulativeRewardTier(id: 12, numeral: "XII", title: "Royal Tactician", minScore: 8_500_000, icon: "chevron.left.forwardslash.chevron.right", hexColor: "#22C55E", themeID: .digitalCascade),
        CumulativeRewardTier(id: 13, numeral: "XIII", title: "Solar Vanguard", minScore: 12_000_000, icon: "moon.stars.fill", hexColor: "#A5B4FC", themeID: .spaceOdyssey),
        CumulativeRewardTier(id: 14, numeral: "XIV", title: "Crimson Sentinel", minScore: 18_000_000, icon: "building.2.fill", hexColor: "#38BDF8", themeID: .midnightCity),
        CumulativeRewardTier(id: 15, numeral: "XV", title: "Grandmaster", minScore: 28_000_000, icon: "bolt.fill", hexColor: "#00F0FF", themeID: .cyberpunk2099),
        CumulativeRewardTier(id: 16, numeral: "XVI", title: "Celestial Savant", minScore: 45_000_000, icon: "circle.circle.fill", hexColor: "#F59E0B", themeID: .gargantua),
        CumulativeRewardTier(id: 17, numeral: "XVII", title: "Phantom Mythic", minScore: 80_000_000, icon: "waveform.path.ecg", hexColor: "#E879F9", themeID: .strangeAttractor),
        CumulativeRewardTier(id: 18, numeral: "XVIII", title: "Nova Sovereign", minScore: 150_000_000, icon: "sparkles", hexColor: "#2DD4BF", themeID: .nimitzAuroras),
        CumulativeRewardTier(id: 19, numeral: "XIX", title: "Omega Immortal", minScore: 350_000_000, icon: "gearshape.2.fill", hexColor: "#0DC2FF", themeID: .hyperTunnel),
        CumulativeRewardTier(id: 20, numeral: "XX", title: "Billionaire Apex", minScore: 1_000_000_000, icon: "crown.fill", hexColor: "#FFE138", themeID: .apexHologram)
    ]

    static func currentTier(for totalScore: Int) -> CumulativeRewardTier {
        allTiers.last(where: { totalScore >= $0.minScore }) ?? allTiers[0]
    }

    static func nextTier(for totalScore: Int) -> CumulativeRewardTier? {
        allTiers.first(where: { totalScore < $0.minScore })
    }

    static func progressToNext(for totalScore: Int) -> Double {
        let cur = currentTier(for: totalScore)
        guard let nxt = nextTier(for: totalScore) else { return 1.0 }
        let span = max(1, nxt.minScore - cur.minScore)
        let earned = max(0, totalScore - cur.minScore)
        return min(1.0, max(0.0, Double(earned) / Double(span)))
    }

    static func requiredScore(for themeID: StackerThemeID) -> Int {
        allTiers.first(where: { $0.themeID == themeID })?.minScore ?? 0
    }

    static func tier(forTheme themeID: StackerThemeID) -> CumulativeRewardTier {
        allTiers.first(where: { $0.themeID == themeID }) ?? allTiers[0]
    }

    static var headerBadgeRequiredScore: Int { 1_000_000 }
}

private let scoreDecimalFormatter: NumberFormatter = {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.groupingSeparator = ","
    return f
}()

func formatScore(_ value: Int) -> String {
    scoreDecimalFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
}

func formatCompactScore(_ value: Int) -> String {
    if value >= 1_000_000_000 {
        let b = Double(value) / 1_000_000_000.0
        if value % 1_000_000_000 == 0 {
            return "\(value / 1_000_000_000)B"
        }
        let s = String(format: "%.2f", b)
        let trimmed = s.replacingOccurrences(of: #"(\.\d*?[1-9])0+$|\.0+$"#, with: "$1", options: .regularExpression)
        return "\(trimmed)B"
    } else if value >= 1_000_000 {
        let m = Double(value) / 1_000_000.0
        if value % 1_000_000 == 0 {
            return "\(value / 1_000_000)M"
        }
        let s = String(format: "%.2f", m)
        let trimmed = s.replacingOccurrences(of: #"(\.\d*?[1-9])0+$|\.0+$"#, with: "$1", options: .regularExpression)
        return "\(trimmed)M"
    } else if value >= 1_000 {
        let k = Double(value) / 1_000.0
        return value % 1_000 == 0 ? "\(value / 1_000)K" : String(format: "%.1fK", k)
    }
    return "\(value)"
}

func formatTime(_ interval: TimeInterval) -> String {
    let totalSeconds = Int(interval)
    let hours = totalSeconds / 3600
    let minutes = (totalSeconds % 3600) / 60
    let seconds = totalSeconds % 60

    if hours > 0 {
        return "\(hours)h \(minutes)m"
    } else if minutes > 0 {
        return "\(minutes)m \(seconds)s"
    } else {
        return "\(seconds)s"
    }
}

func formatClockTime(_ interval: TimeInterval) -> String {
    let totalSeconds = Int(interval)
    let minutes = (totalSeconds % 3600) / 60
    let seconds = totalSeconds % 60
    let hours = totalSeconds / 3600

    if hours > 0 {
        return String(format: "%d:%02d:%02d", hours, minutes, seconds)
    } else {
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

final class ScoreHistoryManager: ObservableObject {
    static let shared = ScoreHistoryManager()

    private let fileURL: URL
    private let saveQueue = DispatchQueue(label: "com.omtasgaonkar.stacker.historySave", qos: .utility)

    @Published private(set) var entries: [ScoreEntry] = []          // Top 50 Leaderboard
    @Published private(set) var allRuns: [ScoreEntry] = []          // Uncapped run history (all games recorded)
    @Published private(set) var archivedBaselineScore: Int = 0      // Pre-migration runs not stored individually
    @Published private(set) var archivedBaselineGames: Int = 0
    @Published private(set) var totalPlayTime: Double = 0
    @Published private(set) var analytics: GameAnalytics = GameAnalytics()
    @Published var equippedTheme: StackerThemeID = .pureClassic
    @Published var showHeaderRankBadge: Bool = false

    private let themeKey = "stacker_equipped_theme"
    private let headerRankKey = "stacker_cosmetic_header_rank"

    init() {
        let directoryURL: URL
        if let customDir = ProcessInfo.processInfo.environment["STACKER_DATA_DIR"], !customDir.isEmpty {
            directoryURL = URL(fileURLWithPath: customDir, isDirectory: true)
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            directoryURL = appSupport.appendingPathComponent("Stacker", isDirectory: true)
        }

        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        self.fileURL = directoryURL.appendingPathComponent("scores.json")
        if let rawTheme = UserDefaults.standard.string(forKey: themeKey),
           let parsed = StackerThemeID(rawValue: rawTheme) {
            self.equippedTheme = parsed
        }
        self.showHeaderRankBadge = UserDefaults.standard.bool(forKey: headerRankKey)
        load()
    }

    func activeTheme(for cumulativeScore: Int) -> StackerThemeID {
        guard cumulativeScore >= CumulativeTierCatalog.requiredScore(for: equippedTheme) else {
            return .pureClassic
        }
        return equippedTheme
    }

    func isHeaderRankBadgeActive(for cumulativeScore: Int) -> Bool {
        showHeaderRankBadge && cumulativeScore >= CumulativeTierCatalog.headerBadgeRequiredScore
    }

    var hasCustomCosmeticsActive: Bool {
        equippedTheme != .pureClassic || showHeaderRankBadge
    }

    func equipTheme(_ theme: StackerThemeID, currentCumulativeScore: Int) {
        guard currentCumulativeScore >= CumulativeTierCatalog.requiredScore(for: theme) else { return }
        equippedTheme = theme
        UserDefaults.standard.set(theme.rawValue, forKey: themeKey)
    }

    func toggleHeaderRankBadge(currentCumulativeScore: Int) {
        guard currentCumulativeScore >= CumulativeTierCatalog.headerBadgeRequiredScore else { return }
        showHeaderRankBadge.toggle()
        UserDefaults.standard.set(showHeaderRankBadge, forKey: headerRankKey)
    }

    func resetCosmeticsToClassic() {
        equippedTheme = .pureClassic
        showHeaderRankBadge = false
        UserDefaults.standard.set(StackerThemeID.pureClassic.rawValue, forKey: themeKey)
        UserDefaults.standard.set(false, forKey: headerRankKey)
    }

    var top50ScoreSum: Int {
        entries.reduce(0) { $0 + $1.score }
    }

    /// Authoritative cumulative score across every game ever played (completed + archived runs), never limited to top 50.
    var lifetimeCompletedScore: Int {
        let runsTotal = archivedBaselineScore + allRuns.reduce(0) { $0 + $1.score }
        return max(analytics.totalScore, runsTotal)
    }

    var totalRunsRecordedCount: Int {
        max(analytics.totalGamesPlayed, archivedBaselineGames + allRuns.count)
    }

    var nonTop50ScoreSum: Int {
        max(0, lifetimeCompletedScore - top50ScoreSum)
    }

    var nonTop50GamesCount: Int {
        max(0, totalRunsRecordedCount - entries.count)
    }

    func cumulativeScore(liveScore: Int, isDead: Bool, isShowcaseActive: Bool) -> Int {
        lifetimeCompletedScore + ((isDead || isShowcaseActive) ? 0 : max(0, liveScore))
    }

    func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL) else {
            entries = []
            allRuns = []
            archivedBaselineScore = 0
            archivedBaselineGames = 0
            totalPlayTime = 0
            analytics = GameAnalytics()
            return
        }

        // Decode HistoryStorage (including uncapped allRuns when present)
        if let storage = try? JSONDecoder().decode(HistoryStorage.self, from: data) {
            totalPlayTime = storage.totalPlayTime

            if let storedRuns = storage.allRuns {
                allRuns = storedRuns.sorted { $0.date > $1.date }
                archivedBaselineScore = max(0, storage.archivedBaselineScore ?? 0)
                archivedBaselineGames = max(0, storage.archivedBaselineGames ?? 0)
                let combinedBestEntries = Dictionary(
                    (storage.entries + storedRuns.filter { $0.score > 0 }).map { ($0.id, $0) },
                    uniquingKeysWith: { existing, _ in existing }
                ).values.sorted { $0.score > $1.score }
                entries = Array(combinedBestEntries.prefix(50))
            } else {
                // Migrate legacy file that only persisted top-50 entries alongside lifetime analytics
                entries = Array(storage.entries.sorted { $0.score > $1.score }.prefix(50))
                allRuns = entries.sorted { $0.date > $1.date }
                let knownSum = allRuns.reduce(0) { $0 + $1.score }
                if let existingAnalytics = storage.analytics {
                    archivedBaselineScore = max(0, existingAnalytics.totalScore - knownSum)
                    archivedBaselineGames = max(0, existingAnalytics.totalGamesPlayed - allRuns.count)
                } else {
                    archivedBaselineScore = 0
                    archivedBaselineGames = 0
                }
            }

            let allRunsTotalScore = archivedBaselineScore + allRuns.reduce(0) { $0 + $1.score }
            let allRunsTotalGames = archivedBaselineGames + allRuns.count

            if var existingAnalytics = storage.analytics {
                existingAnalytics.totalPlayTime = max(existingAnalytics.totalPlayTime, storage.totalPlayTime)
                existingAnalytics.totalScore = max(existingAnalytics.totalScore, allRunsTotalScore)
                existingAnalytics.totalGamesPlayed = max(existingAnalytics.totalGamesPlayed, allRunsTotalGames)
                existingAnalytics.highestScore = max(existingAnalytics.highestScore, entries.first?.score ?? 0)
                analytics = existingAnalytics
            } else {
                analytics = seedAnalyticsFromHistory(
                    runs: allRuns,
                    baselineScore: archivedBaselineScore,
                    baselineGames: archivedBaselineGames,
                    totalPlayTime: totalPlayTime
                )
            }
            return
        }

        // Fallback for earliest [ScoreEntry] format
        if let oldEntries = try? JSONDecoder().decode([ScoreEntry].self, from: data) {
            allRuns = oldEntries.sorted { $0.date > $1.date }
            entries = Array(oldEntries.filter { $0.score > 0 }.sorted { $0.score > $1.score }.prefix(50))
            archivedBaselineScore = 0
            archivedBaselineGames = 0
            totalPlayTime = 0
            analytics = seedAnalyticsFromHistory(
                runs: allRuns,
                baselineScore: 0,
                baselineGames: 0,
                totalPlayTime: 0
            )
            return
        }

        entries = []
        allRuns = []
        archivedBaselineScore = 0
        archivedBaselineGames = 0
        totalPlayTime = 0
        analytics = GameAnalytics()
    }

    private func seedAnalyticsFromHistory(
        runs: [ScoreEntry],
        baselineScore: Int,
        baselineGames: Int,
        totalPlayTime: Double
    ) -> GameAnalytics {
        var a = GameAnalytics()
        a.totalGamesPlayed = baselineGames + runs.count
        a.totalPlayTime = totalPlayTime
        a.totalScore = baselineScore + runs.reduce(0) { $0 + $1.score }
        a.totalLinesCleared = runs.reduce(0) { $0 + $1.lines }
        a.highestScore = runs.map(\.score).max() ?? 0
        a.highestLines = runs.map(\.lines).max() ?? 0
        a.longestRunDuration = runs.map(\.duration).max() ?? 0
        return a
    }

    func addPlayTime(_ seconds: Double, persistImmediately: Bool = false) {
        guard seconds > 0 else { return }
        totalPlayTime += seconds
        analytics.totalPlayTime += seconds
        if persistImmediately {
            save()
        }
    }

    func addDangerZoneTime(_ seconds: Double) {
        guard seconds > 0 else { return }
        analytics.dangerZoneSurvivalTime += seconds
    }

    func recordPiecePlaced(shapeIndex: Int) {
        analytics.totalPiecesPlaced += 1
        if shapeIndex >= 0 && shapeIndex < analytics.pieceCounts.count {
            analytics.pieceCounts[shapeIndex] += 1
        }
    }

    func recordHardDrop(rows: Int) {
        analytics.hardDropCount += 1
        analytics.hardDropTotalRows += max(0, rows)
    }

    func recordSoftDrop() {
        analytics.softDropCount += 1
    }

    func recordLineClears(count: Int) {
        guard count > 0 else { return }
        analytics.totalLinesCleared += count
        switch count {
        case 1: analytics.singlesCount += 1
        case 2: analytics.doublesCount += 1
        case 3: analytics.triplesCount += 1
        case 4: analytics.tetrisCount += 1
        default: break
        }
    }

    func recordGameFinished(score: Int, lines: Int, duration: TimeInterval) {
        let entry = ScoreEntry(id: UUID(), score: max(0, score), lines: max(0, lines), duration: max(0, duration), date: Date())
        allRuns.insert(entry, at: 0)

        analytics.totalGamesPlayed = max(analytics.totalGamesPlayed + 1, archivedBaselineGames + allRuns.count)
        let runsTotal = archivedBaselineScore + allRuns.reduce(0) { $0 + $1.score }
        analytics.totalScore = max(analytics.totalScore + max(0, score), runsTotal)
        analytics.longestRunDuration = max(analytics.longestRunDuration, duration)
        analytics.highestScore = max(analytics.highestScore, score)
        analytics.highestLines = max(analytics.highestLines, lines)

        if score > 0 {
            updateLeaderboard(with: entry)
        }
        save()
    }

    func record(score: Int, lines: Int, duration: TimeInterval) {
        guard score > 0 else { return }
        let newEntry = ScoreEntry(id: UUID(), score: score, lines: lines, duration: duration, date: Date())
        updateLeaderboard(with: newEntry)
        save()
    }

    private func updateLeaderboard(with entry: ScoreEntry) {
        entries.append(entry)
        entries.sort { $0.score > $1.score }
        if entries.count > 50 {
            entries = Array(entries.prefix(50))
        }
    }

    var highestScore: Int {
        entries.first?.score ?? analytics.highestScore
    }

    private func makeStorageSnapshot() -> HistoryStorage {
        HistoryStorage(
            entries: entries,
            allRuns: allRuns,
            archivedBaselineScore: archivedBaselineScore,
            archivedBaselineGames: archivedBaselineGames,
            totalPlayTime: totalPlayTime,
            analytics: analytics
        )
    }

    func save() {
        let storage = makeStorageSnapshot()
        let url = self.fileURL
        saveQueue.async {
            guard let data = try? JSONEncoder().encode(storage) else { return }
            try? data.write(to: url, options: .atomic)
        }
    }

    /// Synchronous flush for tests and clean shutdown.
    func saveAndWait() {
        let storage = makeStorageSnapshot()
        let url = self.fileURL
        saveQueue.sync {
            guard let data = try? JSONEncoder().encode(storage) else { return }
            try? data.write(to: url, options: .atomic)
        }
    }
}
