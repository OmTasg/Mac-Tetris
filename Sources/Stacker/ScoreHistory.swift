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

enum CosmeticBackdrop: String, Codable, CaseIterable {
    case classicBlack = "classicBlack"
    case midnightVignette = "midnightVignette"
    case abyssalSlate = "abyssalSlate"
    case cobaltDepth = "cobaltDepth"
    case deepStarfield = "deepStarfield"
    case emberHorizon = "emberHorizon"
    case auroraNight = "auroraNight"
    case cosmicVoid = "cosmicVoid"

    var displayName: String {
        switch self {
        case .classicBlack: return "Classic Black"
        case .midnightVignette: return "Midnight Vignette"
        case .abyssalSlate: return "Abyssal Slate"
        case .cobaltDepth: return "Cobalt Depth"
        case .deepStarfield: return "Deep Starfield"
        case .emberHorizon: return "Ember Horizon"
        case .auroraNight: return "Aurora Night"
        case .cosmicVoid: return "Cosmic Void"
        }
    }
}

enum CosmeticFrame: String, Codable, CaseIterable {
    case none = "none"
    case glassHairline = "glassHairline"
    case cyanRim = "cyanRim"
    case emeraldGlow = "emeraldGlow"
    case violetPrism = "violetPrism"
    case championshipGold = "championshipGold"
    case dualSpectrum = "dualSpectrum"
    case apexPrismatic = "apexPrismatic"

    var displayName: String {
        switch self {
        case .none: return "Borderless"
        case .glassHairline: return "Glass Hairline"
        case .cyanRim: return "Cyber Cyan"
        case .emeraldGlow: return "Emerald Rim"
        case .violetPrism: return "Violet Prism"
        case .championshipGold: return "Champion Gold"
        case .dualSpectrum: return "Spectrum Edge"
        case .apexPrismatic: return "Apex Prismatic"
        }
    }
}

enum CosmeticHUDTheme: String, Codable, CaseIterable {
    case classicWhite = "classicWhite"
    case frostIce = "frostIce"
    case electricAzure = "electricAzure"
    case solarAmber = "solarAmber"
    case crimsonRuby = "crimsonRuby"
    case apexChromatic = "apexChromatic"

    var displayName: String {
        switch self {
        case .classicWhite: return "Pure Classic"
        case .frostIce: return "Frost Ice"
        case .electricAzure: return "Electric Azure"
        case .solarAmber: return "Solar Gold"
        case .crimsonRuby: return "Crimson Ruby"
        case .apexChromatic: return "Apex Chromatic"
        }
    }
}

enum CosmeticUnlock: Equatable {
    case classicBase
    case backdrop(CosmeticBackdrop)
    case frame(CosmeticFrame)
    case hud(CosmeticHUDTheme)
    case headerRankBadge
    case apexSuite

    var categoryLabel: String {
        switch self {
        case .classicBase: return "BASE"
        case .backdrop: return "BACKDROP"
        case .frame: return "FRAME"
        case .hud: return "HUD"
        case .headerRankBadge: return "CREST"
        case .apexSuite: return "APEX SUITE"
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
    let perkTitle: String
    let perkDescription: String
    let unlock: CosmeticUnlock
}

enum CumulativeTierCatalog {
    static let allTiers: [CumulativeRewardTier] = [
        CumulativeRewardTier(
            id: 1,
            numeral: "I",
            title: "Novice Stacker",
            minScore: 0,
            icon: "cube.fill",
            hexColor: "#8E8E93",
            perkTitle: "Pure Classic Finish",
            perkDescription: "Pitch-black canvas, crisp flat blocks & classic white HUD",
            unlock: .classicBase
        ),
        CumulativeRewardTier(
            id: 2,
            numeral: "II",
            title: "Apprentice",
            minScore: 15_000,
            icon: "hammer.fill",
            hexColor: "#D8D8D8",
            perkTitle: "Glass Hairline Frame",
            perkDescription: "Subtle 1pt frosted white edge framing the window",
            unlock: .frame(.glassHairline)
        ),
        CumulativeRewardTier(
            id: 3,
            numeral: "III",
            title: "Block Initiate",
            minScore: 50_000,
            icon: "sparkles",
            hexColor: "#9BA3AE",
            perkTitle: "Midnight Vignette",
            perkDescription: "Ultra-dark radial charcoal studio glow behind the blocks",
            unlock: .backdrop(.midnightVignette)
        ),
        CumulativeRewardTier(
            id: 4,
            numeral: "IV",
            title: "Pattern Seeker",
            minScore: 125_000,
            icon: "diamond.fill",
            hexColor: "#BAE6FD",
            perkTitle: "Frost Ice HUD",
            perkDescription: "Cool ice-blue top score display & subtle control rims",
            unlock: .hud(.frostIce)
        ),
        CumulativeRewardTier(
            id: 5,
            numeral: "V",
            title: "Tempo Builder",
            minScore: 250_000,
            icon: "bolt.fill",
            hexColor: "#0DC2FF",
            perkTitle: "Cyber Cyan Rim",
            perkDescription: "Crisp electric cyan hairline perimeter around the window",
            unlock: .frame(.cyanRim)
        ),
        CumulativeRewardTier(
            id: 6,
            numeral: "VI",
            title: "Line Architect",
            minScore: 500_000,
            icon: "shield.fill",
            hexColor: "#64748B",
            perkTitle: "Abyssal Slate",
            perkDescription: "Deep slate-navy ambient darkness behind the playing grid",
            unlock: .backdrop(.abyssalSlate)
        ),
        CumulativeRewardTier(
            id: 7,
            numeral: "VII",
            title: "Millionaire",
            minScore: 1_000_000,
            icon: "crown.fill",
            hexColor: "#FFE138",
            perkTitle: "Header Rank Crest",
            perkDescription: "Display your compact Roman Rank badge in the top bar",
            unlock: .headerRankBadge
        ),
        CumulativeRewardTier(
            id: 8,
            numeral: "VIII",
            title: "Emerald Strategist",
            minScore: 1_750_000,
            icon: "bolt.shield.fill",
            hexColor: "#0DFF72",
            perkTitle: "Emerald Rim",
            perkDescription: "Clean electric emerald edge border around Stacker",
            unlock: .frame(.emeraldGlow)
        ),
        CumulativeRewardTier(
            id: 9,
            numeral: "IX",
            title: "Combo Virtuoso",
            minScore: 2_750_000,
            icon: "diamond.fill",
            hexColor: "#38BDF8",
            perkTitle: "Cobalt Depth",
            perkDescription: "Deep sapphire gradient canvas beneath classic flat blocks",
            unlock: .backdrop(.cobaltDepth)
        ),
        CumulativeRewardTier(
            id: 10,
            numeral: "X",
            title: "Cobalt Master",
            minScore: 4_000_000,
            icon: "star.fill",
            hexColor: "#60A5FA",
            perkTitle: "Electric Azure HUD",
            perkDescription: "Vivid azure giant score finish & sleek pill accents",
            unlock: .hud(.electricAzure)
        ),
        CumulativeRewardTier(
            id: 11,
            numeral: "XI",
            title: "Obsidian Elite",
            minScore: 6_000_000,
            icon: "sparkles",
            hexColor: "#CBD5E1",
            perkTitle: "Deep Starfield",
            perkDescription: "Static faint distant stars scattered across pure void black",
            unlock: .backdrop(.deepStarfield)
        ),
        CumulativeRewardTier(
            id: 12,
            numeral: "XII",
            title: "Royal Tactician",
            minScore: 8_500_000,
            icon: "eye.fill",
            hexColor: "#A855F7",
            perkTitle: "Violet Prism Frame",
            perkDescription: "Royal amethyst perimeter accent around the app frame",
            unlock: .frame(.violetPrism)
        ),
        CumulativeRewardTier(
            id: 13,
            numeral: "XIII",
            title: "Solar Vanguard",
            minScore: 12_000_000,
            icon: "sun.max.fill",
            hexColor: "#FCD34D",
            perkTitle: "Solar Gold HUD",
            perkDescription: "Warm molten gold score typography & chrome highlights",
            unlock: .hud(.solarAmber)
        ),
        CumulativeRewardTier(
            id: 14,
            numeral: "XIV",
            title: "Crimson Sentinel",
            minScore: 18_000_000,
            icon: "flame.fill",
            hexColor: "#F43F5E",
            perkTitle: "Ember Horizon",
            perkDescription: "Subtle dark crimson horizon glow at the base of the canvas",
            unlock: .backdrop(.emberHorizon)
        ),
        CumulativeRewardTier(
            id: 15,
            numeral: "XV",
            title: "Grandmaster",
            minScore: 28_000_000,
            icon: "crown.fill",
            hexColor: "#FF8E0D",
            perkTitle: "Championship Gold Frame",
            perkDescription: "Burnished molten gold edge border framing the window",
            unlock: .frame(.championshipGold)
        ),
        CumulativeRewardTier(
            id: 16,
            numeral: "XVI",
            title: "Celestial Savant",
            minScore: 45_000_000,
            icon: "sparkles",
            hexColor: "#2DD4BF",
            perkTitle: "Aurora Night",
            perkDescription: "Ultra-subtle teal and violet midnight aurora overhead",
            unlock: .backdrop(.auroraNight)
        ),
        CumulativeRewardTier(
            id: 17,
            numeral: "XVII",
            title: "Phantom Mythic",
            minScore: 80_000_000,
            icon: "flame.fill",
            hexColor: "#FB7185",
            perkTitle: "Crimson Ruby HUD",
            perkDescription: "Sharp ruby red score typography & pill trim accents",
            unlock: .hud(.crimsonRuby)
        ),
        CumulativeRewardTier(
            id: 18,
            numeral: "XVIII",
            title: "Nova Sovereign",
            minScore: 150_000_000,
            icon: "sun.max.fill",
            hexColor: "#C084FC",
            perkTitle: "Cosmic Void",
            perkDescription: "Deep space violet nebula dusk with pinpoint distant stars",
            unlock: .backdrop(.cosmicVoid)
        ),
        CumulativeRewardTier(
            id: 19,
            numeral: "XIX",
            title: "Omega Immortal",
            minScore: 350_000_000,
            icon: "square.stack.3d.up.fill",
            hexColor: "#F538FF",
            perkTitle: "Spectrum Edge Frame",
            perkDescription: "Dual-tone cyan-to-magenta neon rim around the window",
            unlock: .frame(.dualSpectrum)
        ),
        CumulativeRewardTier(
            id: 20,
            numeral: "XX",
            title: "Billionaire Apex",
            minScore: 1_000_000_000,
            icon: "crown.fill",
            hexColor: "#FFE138",
            perkTitle: "Apex Prismatic Crown",
            perkDescription: "Full chromatic score finish & rainbow prismatic outer rim",
            unlock: .apexSuite
        )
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

    static func requiredScore(for backdrop: CosmeticBackdrop) -> Int {
        allTiers.first(where: { $0.unlock == .backdrop(backdrop) })?.minScore ?? 0
    }

    static func requiredScore(for frame: CosmeticFrame) -> Int {
        if frame == .apexPrismatic {
            return allTiers.first(where: { $0.unlock == .apexSuite })?.minScore ?? 1_000_000_000
        }
        return allTiers.first(where: { $0.unlock == .frame(frame) })?.minScore ?? 0
    }

    static func requiredScore(for hud: CosmeticHUDTheme) -> Int {
        if hud == .apexChromatic {
            return allTiers.first(where: { $0.unlock == .apexSuite })?.minScore ?? 1_000_000_000
        }
        return allTiers.first(where: { $0.unlock == .hud(hud) })?.minScore ?? 0
    }

    static var headerBadgeRequiredScore: Int {
        allTiers.first(where: { $0.unlock == .headerRankBadge })?.minScore ?? 1_000_000
    }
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
    @Published var equippedBackdrop: CosmeticBackdrop = .classicBlack
    @Published var equippedFrame: CosmeticFrame = .none
    @Published var equippedHUDTheme: CosmeticHUDTheme = .classicWhite
    @Published var showHeaderRankBadge: Bool = false
    @Published var showAllRewardTiers: Bool = false

    private let backdropKey = "stacker_cosmetic_backdrop"
    private let frameKey = "stacker_cosmetic_frame"
    private let hudThemeKey = "stacker_cosmetic_hud"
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
        if let rawBackdrop = UserDefaults.standard.string(forKey: backdropKey),
           let parsed = CosmeticBackdrop(rawValue: rawBackdrop) {
            self.equippedBackdrop = parsed
        }
        if let rawFrame = UserDefaults.standard.string(forKey: frameKey),
           let parsed = CosmeticFrame(rawValue: rawFrame) {
            self.equippedFrame = parsed
        }
        if let rawHUD = UserDefaults.standard.string(forKey: hudThemeKey),
           let parsed = CosmeticHUDTheme(rawValue: rawHUD) {
            self.equippedHUDTheme = parsed
        }
        self.showHeaderRankBadge = UserDefaults.standard.bool(forKey: headerRankKey)
        load()
    }

    func activeBackdrop(for cumulativeScore: Int) -> CosmeticBackdrop {
        guard cumulativeScore >= CumulativeTierCatalog.requiredScore(for: equippedBackdrop) else {
            return .classicBlack
        }
        return equippedBackdrop
    }

    func activeFrame(for cumulativeScore: Int) -> CosmeticFrame {
        guard cumulativeScore >= CumulativeTierCatalog.requiredScore(for: equippedFrame) else {
            return .none
        }
        return equippedFrame
    }

    func activeHUDTheme(for cumulativeScore: Int) -> CosmeticHUDTheme {
        guard cumulativeScore >= CumulativeTierCatalog.requiredScore(for: equippedHUDTheme) else {
            return .classicWhite
        }
        return equippedHUDTheme
    }

    func isHeaderRankBadgeActive(for cumulativeScore: Int) -> Bool {
        showHeaderRankBadge && cumulativeScore >= CumulativeTierCatalog.headerBadgeRequiredScore
    }

    var hasCustomCosmeticsActive: Bool {
        equippedBackdrop != .classicBlack
            || equippedFrame != .none
            || equippedHUDTheme != .classicWhite
            || showHeaderRankBadge
    }

    func isTierRewardActive(_ tier: CumulativeRewardTier, currentCumulativeScore: Int) -> Bool {
        guard currentCumulativeScore >= tier.minScore else { return false }
        switch tier.unlock {
        case .classicBase:
            return !hasCustomCosmeticsActive
        case .backdrop(let b):
            return activeBackdrop(for: currentCumulativeScore) == b
        case .frame(let f):
            return activeFrame(for: currentCumulativeScore) == f
        case .hud(let h):
            return activeHUDTheme(for: currentCumulativeScore) == h
        case .headerRankBadge:
            return isHeaderRankBadgeActive(for: currentCumulativeScore)
        case .apexSuite:
            return activeFrame(for: currentCumulativeScore) == .apexPrismatic
                && activeHUDTheme(for: currentCumulativeScore) == .apexChromatic
        }
    }

    func toggleTierReward(_ tier: CumulativeRewardTier, currentCumulativeScore: Int) {
        guard currentCumulativeScore >= tier.minScore else { return }
        switch tier.unlock {
        case .classicBase:
            resetCosmeticsToClassic()
        case .backdrop(let b):
            equippedBackdrop = (equippedBackdrop == b) ? .classicBlack : b
            UserDefaults.standard.set(equippedBackdrop.rawValue, forKey: backdropKey)
        case .frame(let f):
            equippedFrame = (equippedFrame == f) ? .none : f
            UserDefaults.standard.set(equippedFrame.rawValue, forKey: frameKey)
        case .hud(let h):
            equippedHUDTheme = (equippedHUDTheme == h) ? .classicWhite : h
            UserDefaults.standard.set(equippedHUDTheme.rawValue, forKey: hudThemeKey)
        case .headerRankBadge:
            showHeaderRankBadge.toggle()
            UserDefaults.standard.set(showHeaderRankBadge, forKey: headerRankKey)
        case .apexSuite:
            let turningOff = (equippedFrame == .apexPrismatic && equippedHUDTheme == .apexChromatic)
            equippedFrame = turningOff ? .none : .apexPrismatic
            equippedHUDTheme = turningOff ? .classicWhite : .apexChromatic
            UserDefaults.standard.set(equippedFrame.rawValue, forKey: frameKey)
            UserDefaults.standard.set(equippedHUDTheme.rawValue, forKey: hudThemeKey)
        }
    }

    func resetCosmeticsToClassic() {
        equippedBackdrop = .classicBlack
        equippedFrame = .none
        equippedHUDTheme = .classicWhite
        showHeaderRankBadge = false
        UserDefaults.standard.set(CosmeticBackdrop.classicBlack.rawValue, forKey: backdropKey)
        UserDefaults.standard.set(CosmeticFrame.none.rawValue, forKey: frameKey)
        UserDefaults.standard.set(CosmeticHUDTheme.classicWhite.rawValue, forKey: hudThemeKey)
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
