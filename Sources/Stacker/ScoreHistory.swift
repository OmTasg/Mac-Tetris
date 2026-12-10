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
    var entries: [ScoreEntry]
    var totalPlayTime: Double
    var analytics: GameAnalytics?

    enum CodingKeys: String, CodingKey {
        case entries, totalPlayTime, analytics
    }

    init(entries: [ScoreEntry], totalPlayTime: Double, analytics: GameAnalytics? = nil) {
        self.entries = entries
        self.totalPlayTime = totalPlayTime
        self.analytics = analytics
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        entries = try c.decodeIfPresent([ScoreEntry].self, forKey: .entries) ?? []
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
        let minutes = totalPlayTime / 60.0
        guard minutes >= 0.1 else { return 0 }
        return Double(totalScore) / minutes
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
    case staticCity
    case staticSpace
    case staticOrbit
    case cyberPulse
    case synthwaveGrid
    case starwarp
    case digitalCascade
    case rainyNightCity
    case cosmicNebula
    case cyberAlley
    case eventHorizon
    case auroraWaves
    case risingEmbers
    case orbitalStation
    case apexHologram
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
    case nightSkyline = "nightSkyline"
    case cyberpunk2099 = "cyberpunk2099"
    case deepSpaceVoid = "deepSpaceVoid"
    case arcticFrosted = "arcticFrosted"
    case emeraldTerminal = "emeraldTerminal"
    case crimsonNightrun = "crimsonNightrun"
    case orbitalHorizon = "orbitalHorizon"
    case cyberPulse = "cyberPulse"
    case synthwaveGrid = "synthwaveGrid"
    case deepStarwarp = "deepStarwarp"
    case digitalCascade = "digitalCascade"
    case rainyNightCity = "rainyNightCity"
    case cosmicNebula = "cosmicNebula"
    case cyberAlley = "cyberAlley"
    case eventHorizon = "eventHorizon"
    case auroraBorealis = "auroraBorealis"
    case emberstorm = "emberstorm"
    case orbitalStation = "orbitalStation"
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
        case .nightSkyline:
            return StackerThemeSpec(
                displayName: "Night Skyline",
                bgTopHex: "#0C152B",
                bgBottomHex: "#060913",
                accentHex: "#FBBF24",
                secondaryAccentHex: "#38BDF8",
                cardHex: "#0C1324",
                isAnimated: false,
                animationKind: .staticCity,
                tagline: "Midnight city skyscraper silhouettes with warm lit windows"
            )
        case .cyberpunk2099:
            return StackerThemeSpec(
                displayName: "Cyberpunk 2099",
                bgTopHex: "#140929",
                bgBottomHex: "#070E1C",
                accentHex: "#00F0FF",
                secondaryAccentHex: "#FF2A85",
                cardHex: "#100B22",
                isAnimated: false,
                animationKind: .none,
                tagline: "High-contrast neon cyan & cyber magenta console styling"
            )
        case .deepSpaceVoid:
            return StackerThemeSpec(
                displayName: "Deep Space Void",
                bgTopHex: "#0B0D24",
                bgBottomHex: "#04050F",
                accentHex: "#818CF8",
                secondaryAccentHex: "#38BDF8",
                cardHex: "#0A0C1E",
                isAnimated: false,
                animationKind: .staticSpace,
                tagline: "Quiet cosmos backdrop with crisp static starlight"
            )
        case .arcticFrosted:
            return StackerThemeSpec(
                displayName: "Arctic Frosted",
                bgTopHex: "#0F2438",
                bgBottomHex: "#09131F",
                accentHex: "#7DD3FC",
                secondaryAccentHex: "#E0F2FE",
                cardHex: "#102133",
                isAnimated: false,
                animationKind: .none,
                tagline: "Glacial ice-blue menus, frosted lock screen & crisp trim"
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
        case .crimsonNightrun:
            return StackerThemeSpec(
                displayName: "Crimson Nightrun",
                bgTopHex: "#260812",
                bgBottomHex: "#110408",
                accentHex: "#FB7185",
                secondaryAccentHex: "#F43F5E",
                cardHex: "#1D070E",
                isAnimated: false,
                animationKind: .none,
                tagline: "Midnight velvet asphalt with sharp crimson neon trim"
            )
        case .orbitalHorizon:
            return StackerThemeSpec(
                displayName: "Orbital Horizon",
                bgTopHex: "#040A18",
                bgBottomHex: "#0A1D3A",
                accentHex: "#60A5FA",
                secondaryAccentHex: "#BAE6FD",
                cardHex: "#081428",
                isAnimated: false,
                animationKind: .staticOrbit,
                tagline: "Atmospheric blue Earth limb horizon curve from low orbit"
            )
        case .cyberPulse:
            return StackerThemeSpec(
                displayName: "Cyber Grid Pulse",
                bgTopHex: "#09152E",
                bgBottomHex: "#070B1A",
                accentHex: "#00F5D4",
                secondaryAccentHex: "#3B82F6",
                cardHex: "#0B152A",
                isAnimated: true,
                animationKind: .cyberPulse,
                tagline: "Animated calm neon cyan & cobalt cyberpunk energy sweeps"
            )
        case .synthwaveGrid:
            return StackerThemeSpec(
                displayName: "Synthwave Skyline",
                bgTopHex: "#210730",
                bgBottomHex: "#0C051C",
                accentHex: "#FF3CAC",
                secondaryAccentHex: "#00F5D4",
                cardHex: "#180828",
                isAnimated: true,
                animationKind: .synthwaveGrid,
                tagline: "Animated scrolling retro neon horizon grid & sunset orb"
            )
        case .deepStarwarp:
            return StackerThemeSpec(
                displayName: "Deep Starwarp",
                bgTopHex: "#090A20",
                bgBottomHex: "#04040E",
                accentHex: "#A5B4FC",
                secondaryAccentHex: "#38BDF8",
                cardHex: "#0A0B1E",
                isAnimated: true,
                animationKind: .starwarp,
                tagline: "Animated multi-depth hyperspace starfield drifting through space"
            )
        case .digitalCascade:
            return StackerThemeSpec(
                displayName: "Digital Cascade",
                bgTopHex: "#041C11",
                bgBottomHex: "#020B07",
                accentHex: "#22C55E",
                secondaryAccentHex: "#86EFAC",
                cardHex: "#061810",
                isAnimated: true,
                animationKind: .digitalCascade,
                tagline: "Animated subtle emerald cyber matrix rain streams"
            )
        case .rainyNightCity:
            return StackerThemeSpec(
                displayName: "Neon Night City",
                bgTopHex: "#091024",
                bgBottomHex: "#050712",
                accentHex: "#38BDF8",
                secondaryAccentHex: "#FBBF24",
                cardHex: "#0B1122",
                isAnimated: true,
                animationKind: .rainyNightCity,
                tagline: "Animated rainy city skyline with lit towers & soft beacons"
            )
        case .cosmicNebula:
            return StackerThemeSpec(
                displayName: "Cosmic Nebula",
                bgTopHex: "#160930",
                bgBottomHex: "#060412",
                accentHex: "#C084FC",
                secondaryAccentHex: "#38BDF8",
                cardHex: "#110824",
                isAnimated: true,
                animationKind: .cosmicNebula,
                tagline: "Animated drifting stardust clouds, ringed planet & space glow"
            )
        case .cyberAlley:
            return StackerThemeSpec(
                displayName: "Cyber Alley Rain",
                bgTopHex: "#1B0726",
                bgBottomHex: "#070C1A",
                accentHex: "#FF2A85",
                secondaryAccentHex: "#00F0FF",
                cardHex: "#140820",
                isAnimated: true,
                animationKind: .cyberAlley,
                tagline: "Animated neon rain streaks & cyberpunk skyline reflections"
            )
        case .eventHorizon:
            return StackerThemeSpec(
                displayName: "Event Horizon",
                bgTopHex: "#130920",
                bgBottomHex: "#05030A",
                accentHex: "#F59E0B",
                secondaryAccentHex: "#818CF8",
                cardHex: "#100818",
                isAnimated: true,
                animationKind: .eventHorizon,
                tagline: "Animated black hole accretion halo & orbiting space dust"
            )
        case .auroraBorealis:
            return StackerThemeSpec(
                displayName: "Aurora Borealis",
                bgTopHex: "#061D22",
                bgBottomHex: "#080A1A",
                accentHex: "#2DD4BF",
                secondaryAccentHex: "#A78BFA",
                cardHex: "#0A1820",
                isAnimated: true,
                animationKind: .auroraWaves,
                tagline: "Animated flowing Northern Lights silk ribbons in night sky"
            )
        case .emberstorm:
            return StackerThemeSpec(
                displayName: "Emberstorm",
                bgTopHex: "#200808",
                bgBottomHex: "#0E0303",
                accentHex: "#FF5722",
                secondaryAccentHex: "#FFC107",
                cardHex: "#1A0807",
                isAnimated: true,
                animationKind: .risingEmbers,
                tagline: "Animated slow-rising warm volcanic sparks & ember glow"
            )
        case .orbitalStation:
            return StackerThemeSpec(
                displayName: "Orbital Chrome",
                bgTopHex: "#131C29",
                bgBottomHex: "#080D14",
                accentHex: "#E2E8F0",
                secondaryAccentHex: "#38BDF8",
                cardHex: "#101721",
                isAnimated: true,
                animationKind: .orbitalStation,
                tagline: "Animated chrome telemetry sweep over curved planetary orbit"
            )
        case .apexHologram:
            return StackerThemeSpec(
                displayName: "Apex Hologram",
                bgTopHex: "#190C2B",
                bgBottomHex: "#080512",
                accentHex: "#FFE138",
                secondaryAccentHex: "#F538FF",
                cardHex: "#120A1E",
                isAnimated: true,
                animationKind: .apexHologram,
                tagline: "Chromatic space-aurora ribbons, starlight & prismatic rim"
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
        CumulativeRewardTier(id: 2, numeral: "II", title: "Apprentice", minScore: 15_000, icon: "building.2.fill", hexColor: "#FBBF24", themeID: .nightSkyline),
        CumulativeRewardTier(id: 3, numeral: "III", title: "Block Initiate", minScore: 50_000, icon: "bolt.fill", hexColor: "#00F0FF", themeID: .cyberpunk2099),
        CumulativeRewardTier(id: 4, numeral: "IV", title: "Pattern Seeker", minScore: 125_000, icon: "moon.stars.fill", hexColor: "#818CF8", themeID: .deepSpaceVoid),
        CumulativeRewardTier(id: 5, numeral: "V", title: "Tempo Builder", minScore: 250_000, icon: "hammer.fill", hexColor: "#7DD3FC", themeID: .arcticFrosted),
        CumulativeRewardTier(id: 6, numeral: "VI", title: "Line Architect", minScore: 500_000, icon: "terminal.fill", hexColor: "#22C55E", themeID: .emeraldTerminal),
        CumulativeRewardTier(id: 7, numeral: "VII", title: "Millionaire", minScore: 1_000_000, icon: "flame.fill", hexColor: "#FB7185", themeID: .crimsonNightrun),
        CumulativeRewardTier(id: 8, numeral: "VIII", title: "Emerald Strategist", minScore: 1_750_000, icon: "globe.americas.fill", hexColor: "#60A5FA", themeID: .orbitalHorizon),
        CumulativeRewardTier(id: 9, numeral: "IX", title: "Combo Virtuoso", minScore: 2_750_000, icon: "waveform.path.ecg", hexColor: "#00F5D4", themeID: .cyberPulse),
        CumulativeRewardTier(id: 10, numeral: "X", title: "Cobalt Master", minScore: 4_000_000, icon: "sparkles", hexColor: "#FF3CAC", themeID: .synthwaveGrid),
        CumulativeRewardTier(id: 11, numeral: "XI", title: "Obsidian Elite", minScore: 6_000_000, icon: "star.fill", hexColor: "#A5B4FC", themeID: .deepStarwarp),
        CumulativeRewardTier(id: 12, numeral: "XII", title: "Royal Tactician", minScore: 8_500_000, icon: "chevron.left.forwardslash.chevron.right", hexColor: "#22C55E", themeID: .digitalCascade),
        CumulativeRewardTier(id: 13, numeral: "XIII", title: "Solar Vanguard", minScore: 12_000_000, icon: "building.2.fill", hexColor: "#38BDF8", themeID: .rainyNightCity),
        CumulativeRewardTier(id: 14, numeral: "XIV", title: "Crimson Sentinel", minScore: 18_000_000, icon: "moon.stars.fill", hexColor: "#C084FC", themeID: .cosmicNebula),
        CumulativeRewardTier(id: 15, numeral: "XV", title: "Grandmaster", minScore: 28_000_000, icon: "cloud.rain.fill", hexColor: "#FF2A85", themeID: .cyberAlley),
        CumulativeRewardTier(id: 16, numeral: "XVI", title: "Celestial Savant", minScore: 45_000_000, icon: "circle.circle.fill", hexColor: "#F59E0B", themeID: .eventHorizon),
        CumulativeRewardTier(id: 17, numeral: "XVII", title: "Phantom Mythic", minScore: 80_000_000, icon: "sparkles", hexColor: "#2DD4BF", themeID: .auroraBorealis),
        CumulativeRewardTier(id: 18, numeral: "XVIII", title: "Nova Sovereign", minScore: 150_000_000, icon: "flame.fill", hexColor: "#FF5722", themeID: .emberstorm),
        CumulativeRewardTier(id: 19, numeral: "XIX", title: "Omega Immortal", minScore: 350_000_000, icon: "bolt.shield.fill", hexColor: "#E2E8F0", themeID: .orbitalStation),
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

    @Published private(set) var entries: [ScoreEntry] = []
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

    func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL) else {
            entries = []
            totalPlayTime = 0
            analytics = GameAnalytics()
            return
        }

        // Try decoding new storage format with totalPlayTime and analytics
        if let storage = try? JSONDecoder().decode(HistoryStorage.self, from: data) {
            entries = storage.entries.sorted { $0.score > $1.score }
            totalPlayTime = storage.totalPlayTime
            let topEntriesSum = entries.reduce(0) { $0 + $1.score }
            if var existingAnalytics = storage.analytics {
                existingAnalytics.totalPlayTime = max(existingAnalytics.totalPlayTime, storage.totalPlayTime)
                existingAnalytics.totalScore = max(existingAnalytics.totalScore, topEntriesSum)
                existingAnalytics.highestScore = max(existingAnalytics.highestScore, entries.first?.score ?? 0)
                analytics = existingAnalytics
            } else {
                analytics = seedAnalyticsFromHistory(entries: entries, totalPlayTime: totalPlayTime)
            }
            return
        }

        // Fallback for previous [ScoreEntry] format
        if let oldEntries = try? JSONDecoder().decode([ScoreEntry].self, from: data) {
            entries = oldEntries.sorted { $0.score > $1.score }
            totalPlayTime = 0
            analytics = seedAnalyticsFromHistory(entries: entries, totalPlayTime: 0)
            return
        }

        entries = []
        totalPlayTime = 0
        analytics = GameAnalytics()
    }

    private func seedAnalyticsFromHistory(entries: [ScoreEntry], totalPlayTime: Double) -> GameAnalytics {
        var a = GameAnalytics()
        a.totalGamesPlayed = entries.count
        a.totalPlayTime = totalPlayTime
        a.totalScore = entries.reduce(0) { $0 + $1.score }
        a.totalLinesCleared = entries.reduce(0) { $0 + $1.lines }
        a.highestScore = entries.map(\.score).max() ?? 0
        a.highestLines = entries.map(\.lines).max() ?? 0
        a.longestRunDuration = entries.map(\.duration).max() ?? 0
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
        analytics.totalGamesPlayed += 1
        analytics.totalScore += score
        analytics.longestRunDuration = max(analytics.longestRunDuration, duration)
        analytics.highestScore = max(analytics.highestScore, score)
        analytics.highestLines = max(analytics.highestLines, lines)
        record(score: score, lines: lines, duration: duration)
    }

    func record(score: Int, lines: Int, duration: TimeInterval) {
        guard score > 0 else { return }
        let newEntry = ScoreEntry(id: UUID(), score: score, lines: lines, duration: duration, date: Date())
        entries.append(newEntry)
        entries.sort { $0.score > $1.score }
        if entries.count > 50 {
            entries = Array(entries.prefix(50))
        }
        save()
    }

    var highestScore: Int {
        entries.first?.score ?? analytics.highestScore
    }

    func save() {
        let storage = HistoryStorage(entries: entries, totalPlayTime: totalPlayTime, analytics: analytics)
        let url = self.fileURL
        DispatchQueue.global(qos: .utility).async {
            guard let data = try? JSONEncoder().encode(storage) else { return }
            try? data.write(to: url, options: .atomic)
        }
    }
}
