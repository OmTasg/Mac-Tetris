import SwiftUI

struct GameView: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject private var windowManager = WindowManager.shared
    @ObservedObject private var lockManager = StudyLockManager.shared
    @ObservedObject private var history = ScoreHistoryManager.shared

    var body: some View {
        let activeCumScore = history.analytics.totalScore + ((engine.isDead || engine.isShowcaseActive) ? 0 : engine.score)
        let activeBackdrop = history.activeBackdrop(for: activeCumScore)
        let activeFrame = history.activeFrame(for: activeCumScore)
        let activeHUD = history.activeHUDTheme(for: activeCumScore)
        let showHeaderRank = !engine.isShowcaseActive && history.isHeaderRankBadgeActive(for: activeCumScore)
        let currentRankTier = CumulativeTierCatalog.currentTier(for: activeCumScore)
        let hudTint = hudAccentColor(for: activeHUD)

        VStack(spacing: 0) {
            // Main Playing Area (Backdrop + Canvas + Header + Ceiling Line)
            ZStack(alignment: .top) {
                // Cosmetic Arena Backdrop (defaults to pure solid black; blocks always remain 100% pure flat squares)
                arenaBackdropView(activeBackdrop)
                    .ignoresSafeArea()

                // Main Arena Canvas (Exactly 300 x 540 pt) — Pure Flat Neon Blocks
                Canvas { context, _ in
                    let cell = GameConfig.cellSize

                    // 1. Settled Arena Blocks
                    for y in 0..<GameConfig.rows {
                        for x in 0..<GameConfig.columns {
                            let val = engine.arena[y][x]
                            if val > 0 {
                                let rect = CGRect(
                                    x: Double(x) * cell,
                                    y: Double(y) * cell,
                                    width: cell,
                                    height: cell
                                )
                                context.fill(Path(rect), with: .color(Color.fromIndex(val)))
                            }
                        }
                    }

                    // 2. Active Falling Tetromino
                    if !engine.isDead && !engine.isSpawning {
                        let shape = engine.currentShape
                        for r in 0..<shape.count {
                            for c in 0..<shape[r].count {
                                if shape[r][c] != 0 {
                                    let rect = CGRect(
                                        x: Double(engine.gridX + c) * cell,
                                        y: Double(engine.gridY + r) * cell,
                                        width: cell,
                                        height: cell
                                    )
                                    context.fill(Path(rect), with: .color(engine.currentColor))
                                }
                            }
                        }
                    }
                }
                .frame(width: GameConfig.gameWidth, height: GameConfig.gameHeight)

                // Red Ceiling Line at Row 3
                Rectangle()
                    .fill(Color.red)
                    .frame(width: GameConfig.gameWidth, height: 1.5)
                    .offset(y: GameConfig.redLineY)
                    .allowsHitTesting(false)

                // High Score Text centered directly below red line
                Button(action: {
                    engine.activeModalTab = .leaderboard
                    engine.showHistory = true
                }) {
                    HStack(spacing: 4) {
                        Text("High score: \(engine.highscore)")
                            .font(.system(size: 15, weight: .regular))
                            .foregroundColor(.white)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.gray.opacity(0.8))
                    }
                }
                .buttonStyle(.plain)
                .offset(y: GameConfig.redLineY + 12)

                // Paused Badge Overlay (Click anywhere inside canvas or press Space to unpause!)
                if engine.isPaused && !engine.isDead {
                    ZStack {
                        // Full-canvas tap target to unpause immediately when clicking anywhere
                        Color.black.opacity(0.18)

                        VStack(spacing: 8) {
                            Spacer().frame(height: 240)
                            HStack(spacing: 8) {
                                Image(systemName: "pause.circle.fill")
                                    .font(.system(size: 22))
                                Text("PAUSED")
                                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(Color.black.opacity(0.85))
                            .cornerRadius(10)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(Color.white.opacity(0.3), lineWidth: 1)
                            )

                            Text("Click anywhere, Move, or Space to Resume")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.white.opacity(0.85))
                                .padding(.top, 6)
                        }
                    }
                    .frame(width: GameConfig.gameWidth, height: GameConfig.gameHeight)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        engine.unpause()
                    }
                }

                // Header UI (Top Controls & Score - No Restart Button)
                VStack(spacing: 2) {
                    HStack(alignment: .center) {
                        // Next Piece Indicator on the top-left (classic 1-piece preview)
                        NextPieceView(shapeIndex: engine.nextShapeIndex, accentColor: hudTint)

                        Spacer()

                        HStack(spacing: 6) {
                            if showHeaderRank {
                                let badgeColor = Color(hex: currentRankTier.hexColor)
                                Button(action: {
                                    engine.activeModalTab = .analytics
                                    engine.showHistory = true
                                }) {
                                    HStack(spacing: 3) {
                                        Image(systemName: currentRankTier.icon)
                                            .font(.system(size: 8.5, weight: .bold))
                                        Text(currentRankTier.numeral)
                                            .font(.system(size: 9.5, weight: .black, design: .monospaced))
                                    }
                                    .foregroundColor(badgeColor)
                                    .padding(.horizontal, 7)
                                    .frame(height: 24)
                                    .background(
                                        Capsule()
                                            .fill(badgeColor.opacity(0.14))
                                            .overlay(Capsule().stroke(badgeColor.opacity(0.42), lineWidth: 0.7))
                                    )
                                }
                                .buttonStyle(.plain)
                                .help("Career Rank \(currentRankTier.numeral): \(currentRankTier.title)")
                            }

                            // Pause Button (❚❚ / ▶) on the top-right
                            Button(action: {
                                engine.togglePause()
                            }) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color.white.opacity(0.18))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8)
                                                .stroke((hudTint ?? .clear).opacity(0.35), lineWidth: 0.8)
                                        )
                                        .frame(width: 32, height: 32)
                                    Image(systemName: engine.isPaused ? "play.fill" : "pause.fill")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(hudTint ?? .white)
                                }
                            }
                            .buttonStyle(.plain)
                            .help("Pause / Resume (P or Space)")

                            // Close Button (✕)
                            Button(action: {
                                AppDelegate.shared?.hidePanel()
                            }) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color.white.opacity(0.18))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8)
                                                .stroke((hudTint ?? .clear).opacity(0.35), lineWidth: 0.8)
                                        )
                                        .frame(width: 32, height: 32)
                                    Image(systemName: "xmark")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor((hudTint ?? .white).opacity(0.9))
                                }
                            }
                            .buttonStyle(.plain)
                            .help("Close Window (Esc or ⌘W)")
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 10)

                    // Giant Score Display
                    giantScoreText(theme: activeHUD)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(.top, 2)
                }
                .frame(width: GameConfig.gameWidth)

                // "You died" Game Over Overlay (Spacebar restarts)
                if engine.isDead {
                    VStack(spacing: 12) {
                        Spacer().frame(height: 200)
                        Text("You died")
                            .font(.system(size: 38, weight: .bold))
                            .foregroundColor(.red)
                        Text("Final Score: \(engine.score)")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white)
                        Text("Lines: \(engine.linesCleared) • Time: \(engine.formattedRunTime)")
                            .font(.system(size: 13))
                            .foregroundColor(.gray)

                        Text("Press Space to Restart")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 8)
                            .background(Color.white.opacity(0.2))
                            .cornerRadius(8)
                            .padding(.top, 6)

                        Button("View Scores & Analytics") {
                            engine.showHistory = true
                        }
                        .font(.system(size: 12))
                        .foregroundColor(.yellow)
                        .buttonStyle(.plain)
                    }
                    .frame(width: GameConfig.gameWidth)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        engine.startNewGame()
                    }
                }

                // High Score History Modal Sheet
                if engine.showHistory {
                    ScoreHistoryView(engine: engine)
                        .transition(.opacity)
                }

                // Active Study Lock Full Overlay
                if lockManager.isLocked || lockManager.sessionJustFinished {
                    StudyLockOverlayView(engine: engine)
                        .transition(.opacity)
                }
            }
            .frame(width: GameConfig.gameWidth, height: GameConfig.gameHeight)

            // Sleek Modern Footer Bar
            VStack(spacing: 0) {
                // Subtle 1px hairline border separating arena from footer (glows amber when Break Guard is active)
                Rectangle()
                    .fill(lockManager.isBreakNudgeEnabled && !lockManager.isLocked ? Color.orange.opacity(0.5) : Color.white.opacity(0.08))
                    .frame(height: 1)

                HStack(alignment: .center, spacing: 5) {
                    // Left: Navigation Capsule (Scores, Stats, Study Lock, Break Guard)
                    if lockManager.isLocked {
                        HStack(spacing: 5) {
                            // Compact 2-item capsule for Scores & Stats
                            HStack(spacing: 0) {
                                footerIconButton(icon: "trophy.fill", helpText: "High Scores") {
                                    engine.activeModalTab = .leaderboard
                                    engine.showHistory = true
                                }
                                capsuleDivider
                                footerIconButton(icon: "chart.bar.xaxis", helpText: "Game Stats") {
                                    engine.activeModalTab = .analytics
                                    engine.showHistory = true
                                }
                            }
                            .background(Color.white.opacity(0.07))
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 0.5))

                            // Glowing Amber Lock Countdown Pill
                            Button(action: {
                                engine.activeModalTab = .focusLock
                                engine.showHistory = true
                            }) {
                                HStack(spacing: 3) {
                                    Image(systemName: "lock.fill")
                                        .font(.system(size: 8))
                                    Text(lockManager.formattedRemainingTime)
                                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                }
                                .foregroundColor(.yellow)
                                .padding(.horizontal, 6)
                                .frame(height: 20)
                                .background(Color.yellow.opacity(0.15))
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(Color.yellow.opacity(0.4), lineWidth: 0.5))
                            }
                            .buttonStyle(.plain)
                            .help("Study Lock Active - Click to view")
                        }
                    } else {
                        HStack(spacing: 5) {
                            // Standard 4-item segmented capsule (with 1-click Break Guard toggle)
                            HStack(spacing: 0) {
                                footerIconButton(icon: "trophy.fill", width: 21, helpText: "High Scores") {
                                    engine.activeModalTab = .leaderboard
                                    engine.showHistory = true
                                }
                                capsuleDivider
                                footerIconButton(icon: "chart.bar.xaxis", width: 21, helpText: "Game Stats") {
                                    engine.activeModalTab = .analytics
                                    engine.showHistory = true
                                }
                                capsuleDivider
                                footerIconButton(icon: "lock.fill", width: 21, helpText: "Study Lock") {
                                    engine.activeModalTab = .focusLock
                                    engine.showHistory = true
                                }
                                capsuleDivider
                                footerIconButton(
                                    icon: "bell.badge.fill",
                                    width: 21,
                                    tint: lockManager.isBreakNudgeEnabled ? .orange : .white.opacity(0.7),
                                    helpText: "Break Guard: Auto-prompts Study Lock on clear board (Click or press N)"
                                ) {
                                    lockManager.toggleBreakNudge(engine: engine)
                                }
                            }
                            .background(Color.white.opacity(0.07))
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 0.5))

                            // Active indicator pill that explicitly shows up at the bottom when Break Guard is armed
                            if lockManager.isBreakNudgeEnabled {
                                Button(action: {
                                    lockManager.toggleBreakNudge(engine: engine)
                                }) {
                                    HStack(spacing: 3.5) {
                                        Circle()
                                            .fill(Color.orange)
                                            .frame(width: 5, height: 5)
                                        Text("Break ON")
                                            .font(.system(size: 9.5, weight: .bold))
                                            .lineLimit(1)
                                    }
                                    .foregroundColor(.orange)
                                    .padding(.horizontal, 6.5)
                                    .frame(height: 20)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .background(Color.orange.opacity(0.16))
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(Color.orange.opacity(0.55), lineWidth: 0.5))
                                }
                                .buttonStyle(.plain)
                                .transition(.opacity.combined(with: .scale(scale: 0.9)))
                                .help("Break Guard Active - Will prompt Study Lock & close on a clean board (Click or press N to turn off)")
                            }
                        }
                    }

                    Spacer(minLength: 2)

                    // Center: Monospaced Run Timer
                    HStack(spacing: 3.5) {
                        Image(systemName: "stopwatch")
                            .font(.system(size: 9))
                            .foregroundColor(.white.opacity(0.4))
                        Text(engine.formattedRunTime)
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.85))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .help("Session Duration")

                    Spacer(minLength: 2)

                    // Right: Opacity Preset Pill
                    Button(action: {
                        windowManager.cyclePreset()
                    }) {
                        HStack(spacing: 3) {
                            Image(systemName: "circle.lefthalf.filled")
                                .font(.system(size: 8.5))
                            Text(windowManager.formattedOpacity)
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .lineLimit(1)
                        }
                        .foregroundColor(windowManager.paneOpacity < 0.99 ? .cyan : .white.opacity(0.7))
                        .padding(.horizontal, 6.5)
                        .frame(height: 20)
                        .fixedSize(horizontal: true, vertical: false)
                        .background(windowManager.paneOpacity < 0.99 ? Color.cyan.opacity(0.15) : Color.white.opacity(0.07))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule().stroke(
                                windowManager.paneOpacity < 0.99 ? Color.cyan.opacity(0.4) : Color.white.opacity(0.12),
                                lineWidth: 0.5
                            )
                        )
                    }
                    .buttonStyle(.plain)
                    .help("Window Opacity (Click to cycle or use [ / ])")
                }
                .padding(.horizontal, 10)
                .frame(width: GameConfig.gameWidth, height: GameConfig.footerHeight - 1)
            }
            .frame(width: GameConfig.gameWidth, height: GameConfig.footerHeight)
            .background(Color(hex: "#0e0e11"))
        }
        .frame(width: GameConfig.gameWidth, height: GameConfig.totalHeight)
        .overlay(windowFrameOverlay(activeFrame))
        .clipped()
        .animation(.easeInOut(duration: 0.15), value: engine.showHistory)
        .animation(.easeInOut(duration: 0.15), value: lockManager.isBreakNudgeEnabled)
    }

    private func hudAccentColor(for theme: CosmeticHUDTheme) -> Color? {
        switch theme {
        case .classicWhite: return nil
        case .frostIce: return Color(hex: "#BAE6FD")
        case .electricAzure: return Color(hex: "#60A5FA")
        case .solarAmber: return Color(hex: "#FCD34D")
        case .crimsonRuby: return Color(hex: "#FB7185")
        case .apexChromatic: return Color(hex: "#FFE138")
        }
    }

    @ViewBuilder
    private func giantScoreText(theme: CosmeticHUDTheme) -> some View {
        let baseText = Text("\(engine.score)")
            .font(.system(size: 44, weight: .bold, design: .default))

        switch theme {
        case .apexChromatic:
            baseText
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color(hex: "#FF0D72"), Color(hex: "#FFE138"), Color(hex: "#0DC2FF"), Color(hex: "#F538FF")],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
        default:
            baseText
                .foregroundColor(hudAccentColor(for: theme) ?? .white)
        }
    }

    @ViewBuilder
    private func arenaBackdropView(_ backdrop: CosmeticBackdrop) -> some View {
        switch backdrop {
        case .classicBlack:
            Color.black
        case .midnightVignette:
            ZStack {
                Color.black
                RadialGradient(
                    colors: [Color(hex: "#121622"), Color.black],
                    center: .center,
                    startRadius: 10,
                    endRadius: 310
                )
            }
        case .abyssalSlate:
            LinearGradient(
                colors: [Color(hex: "#070D19"), Color(hex: "#03060C"), Color.black],
                startPoint: .top,
                endPoint: .bottom
            )
        case .cobaltDepth:
            LinearGradient(
                colors: [Color.black, Color(hex: "#030B1D"), Color(hex: "#071836")],
                startPoint: .top,
                endPoint: .bottom
            )
        case .deepStarfield:
            ZStack {
                Color.black
                starfieldOverlay(tint: .white)
            }
        case .emberHorizon:
            LinearGradient(
                colors: [Color.black, Color(hex: "#090204"), Color(hex: "#1A050A")],
                startPoint: .top,
                endPoint: .bottom
            )
        case .auroraNight:
            LinearGradient(
                colors: [Color(hex: "#04161A"), Color(hex: "#0C051A"), Color.black],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .cosmicVoid:
            ZStack {
                LinearGradient(
                    colors: [Color(hex: "#0A0418"), Color(hex: "#03020A"), Color.black],
                    startPoint: .top,
                    endPoint: .bottom
                )
                starfieldOverlay(tint: Color(hex: "#C084FC"))
            }
        }
    }

    private func starfieldOverlay(tint: Color) -> some View {
        Canvas { context, size in
            let pts: [(Double, Double, Double, Double)] = [
                (0.11, 0.21, 1.3, 0.28), (0.27, 0.14, 1.0, 0.20), (0.43, 0.27, 1.4, 0.24),
                (0.68, 0.18, 1.1, 0.30), (0.86, 0.23, 1.5, 0.22), (0.19, 0.39, 1.0, 0.18),
                (0.54, 0.44, 1.2, 0.25), (0.79, 0.41, 1.4, 0.22), (0.91, 0.56, 1.0, 0.26),
                (0.08, 0.58, 1.2, 0.22), (0.33, 0.64, 1.5, 0.28), (0.61, 0.68, 1.1, 0.20),
                (0.84, 0.72, 1.3, 0.24), (0.24, 0.81, 1.4, 0.26), (0.49, 0.86, 1.0, 0.18),
                (0.73, 0.91, 1.3, 0.25), (0.14, 0.93, 1.1, 0.22), (0.94, 0.88, 1.2, 0.20)
            ]
            for (rx, ry, r, alpha) in pts {
                let rect = CGRect(x: rx * size.width, y: ry * size.height, width: r, height: r)
                context.fill(Path(ellipseIn: rect), with: .color(tint.opacity(alpha)))
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func windowFrameOverlay(_ frame: CosmeticFrame) -> some View {
        switch frame {
        case .none:
            EmptyView()
        case .glassHairline:
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.white.opacity(0.24), lineWidth: 1.0)
                .allowsHitTesting(false)
        case .cyanRim:
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(hex: "#0DC2FF").opacity(0.55), lineWidth: 1.25)
                .allowsHitTesting(false)
        case .emeraldGlow:
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(hex: "#0DFF72").opacity(0.52), lineWidth: 1.25)
                .allowsHitTesting(false)
        case .violetPrism:
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(hex: "#A855F7").opacity(0.58), lineWidth: 1.5)
                .allowsHitTesting(false)
        case .championshipGold:
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    LinearGradient(
                        colors: [Color(hex: "#FFE138"), Color(hex: "#FF8E0D")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ).opacity(0.68),
                    lineWidth: 1.5
                )
                .allowsHitTesting(false)
        case .dualSpectrum:
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    LinearGradient(
                        colors: [Color(hex: "#0DC2FF"), Color(hex: "#F538FF")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ).opacity(0.72),
                    lineWidth: 1.5
                )
                .allowsHitTesting(false)
        case .apexPrismatic:
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    LinearGradient(
                        colors: [Color(hex: "#FF0D72"), Color(hex: "#FFE138"), Color(hex: "#0DC2FF"), Color(hex: "#F538FF")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.75
                )
                .allowsHitTesting(false)
        }
    }

    private var capsuleDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.12))
            .frame(width: 1, height: 11)
    }

    private func footerIconButton(
        icon: String,
        width: CGFloat = 25,
        tint: Color = .white.opacity(0.7),
        helpText: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundColor(tint)
                .frame(width: width, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(helpText)
    }
}
