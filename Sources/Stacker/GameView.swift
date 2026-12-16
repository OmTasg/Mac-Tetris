import SwiftUI

struct GameView: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject private var windowManager = WindowManager.shared
    @ObservedObject private var lockManager = StudyLockManager.shared
    @ObservedObject private var history = ScoreHistoryManager.shared

    var body: some View {
        let activeCumScore = history.cumulativeScore(liveScore: engine.score, isDead: engine.isDead, isShowcaseActive: engine.isShowcaseActive)
        let activeTheme = history.activeTheme(for: activeCumScore)
        let effectiveTheme = engine.previewingTheme ?? activeTheme
        let themeSpec = activeTheme.spec
        let isClassic = (activeTheme == .pureClassic)
        let chromeAccent: Color? = isClassic ? nil : themeSpec.accentColor
        let showHeaderRank = !engine.isShowcaseActive && history.isHeaderRankBadgeActive(for: activeCumScore)
        let currentRankTier = CumulativeTierCatalog.currentTier(for: activeCumScore)

        ZStack {
            if let previewTheme = engine.previewingTheme {
                ThemePreviewOverlayView(
                    engine: engine,
                    theme: previewTheme,
                    cumulativeScore: activeCumScore
                )
            } else {
                VStack(spacing: 0) {
                    // Main Playing Area (Classic or Subtle Themed Arena Backdrop + Flat Neon Blocks + Header + Overlays)
                    ZStack(alignment: .top) {
                        if isClassic {
                            // Pure Classic keeps solid pitch black
                            Color.black
                                .ignoresSafeArea()
                        } else {
                            // Subtle, low-luminance gameplay backdrop that auto-pauses when covered by overlays
                            let isArenaCovered = engine.isPaused || engine.isDead || engine.showHistory || lockManager.isLocked || lockManager.sessionJustFinished
                            ThemeBackdropView(
                                theme: activeTheme,
                                animate: true,
                                intensity: 0.46,
                                overlayAlpha: 0.78,
                                style: .subtleGameplay,
                                pauseAnimations: isArenaCovered
                            )
                            .ignoresSafeArea()
                        }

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

                // Paused Badge Overlay (Hidden when modal or Study Lock covers screen so shaders never stack!)
                if engine.isPaused && !engine.isDead && !engine.showHistory && !lockManager.isLocked && !lockManager.sessionJustFinished {
                    ZStack {
                        if isClassic {
                            Color.black.opacity(0.20)
                        } else {
                            Color.black.opacity(0.32)
                            ThemeBackdropView(theme: activeTheme, animate: true, intensity: 0.65, overlayAlpha: 0.34, showBaseGradient: false)
                        }

                        VStack(spacing: 8) {
                            Spacer().frame(height: 240)
                            HStack(spacing: 8) {
                                Image(systemName: "pause.circle.fill")
                                    .font(.system(size: 22))
                                    .foregroundColor((chromeAccent ?? .white).opacity(0.9))
                                Text("PAUSED")
                                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                                    .foregroundColor(.white)
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(isClassic ? Color.black.opacity(0.85) : themeSpec.bgBottomColor.opacity(0.92))
                            )
                            .cornerRadius(10)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke((chromeAccent ?? .white).opacity(isClassic ? 0.3 : 0.48), lineWidth: 1.0)
                            )
                            .shadow(color: (chromeAccent ?? .black).opacity(isClassic ? 0.25 : 0.22), radius: 8)

                            Text("Click anywhere, Move, or Space to Resume")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(.white.opacity(0.86))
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
                        NextPieceView(shapeIndex: engine.nextShapeIndex, accentColor: chromeAccent)

                        Spacer()

                        HStack(spacing: 6) {
                            if engine.isShowcaseActive {
                                let level = engine.showcaseSpeedMode.rawValue
                                let tint: Color = level == 1 ? .white.opacity(0.84) : (level == 2 ? .cyan : .yellow)
                                Button(action: {
                                    engine.toggleShowcaseMode()
                                }) {
                                    HStack(spacing: 3) {
                                        HStack(alignment: .bottom, spacing: 1.5) {
                                            ForEach(1...3, id: \.self) { bar in
                                                RoundedRectangle(cornerRadius: 1)
                                                    .fill(bar <= level ? tint : Color.white.opacity(0.22))
                                                    .frame(width: 2.2, height: CGFloat(4 + bar * 2))
                                            }
                                        }
                                        Text("\(level)")
                                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                            .foregroundColor(tint)
                                    }
                                    .padding(.horizontal, 6.5)
                                    .frame(height: 24)
                                    .background(
                                        Capsule()
                                            .fill(Color.white.opacity(0.10))
                                            .overlay(Capsule().stroke(tint.opacity(0.38), lineWidth: 0.7))
                                    )
                                }
                                .buttonStyle(.plain)
                                .help("Auto-Play Speed \(level)/3 (` to cycle, 1 or Esc to stop)")
                            }

                            if showHeaderRank {
                                let badgeColor = isClassic ? Color(hex: currentRankTier.hexColor) : themeSpec.accentColor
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
                                            .overlay(Capsule().stroke(badgeColor.opacity(0.45), lineWidth: 0.7))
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
                                                .stroke((chromeAccent ?? .clear).opacity(0.45), lineWidth: 0.8)
                                        )
                                        .frame(width: 32, height: 32)
                                    Image(systemName: engine.isPaused ? "play.fill" : "pause.fill")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(chromeAccent ?? .white)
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
                                                .stroke((chromeAccent ?? .clear).opacity(0.45), lineWidth: 0.8)
                                        )
                                        .frame(width: 32, height: 32)
                                    Image(systemName: "xmark")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor((chromeAccent ?? .white).opacity(0.92))
                                }
                            }
                            .buttonStyle(.plain)
                            .help("Close Window (Esc or ⌘W)")
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 10)

                    // Giant Score Display (stays pure classic readable white during active play)
                    Text("\(engine.score)")
                        .font(.system(size: 44, weight: .bold, design: .default))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(.top, 2)
                }
                .frame(width: GameConfig.gameWidth)

                // "You died" Game Over Overlay (Hidden behind open modals/Study Lock to eliminate hidden shader passes)
                if engine.isDead && !engine.showHistory && !lockManager.isLocked && !lockManager.sessionJustFinished {
                    ZStack {
                        if !isClassic {
                            Color.black.opacity(0.38)
                            ThemeBackdropView(theme: activeTheme, animate: true, intensity: 0.70, overlayAlpha: 0.56, showBaseGradient: false)
                        } else {
                            Color.black.opacity(0.45)
                        }

                        VStack(spacing: 12) {
                            Spacer().frame(height: 185)
                            Text("You died")
                                .font(.system(size: 38, weight: .bold))
                                .foregroundColor(.red)
                            Text("Final Score: \(formatScore(engine.score))")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(.white)
                            Text("Lines: \(engine.linesCleared) • Time: \(engine.formattedRunTime)")
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.75))

                            Text("Press Space to Restart")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(isClassic ? .white : themeSpec.buttonForegroundColor)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 8)
                                .background(isClassic ? AnyShapeStyle(Color.white.opacity(0.2)) : AnyShapeStyle(themeSpec.accentGradient))
                                .cornerRadius(8)
                                .padding(.top, 6)

                            Button("View Scores & Analytics") {
                                engine.activeModalTab = .leaderboard
                                engine.showHistory = true
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(chromeAccent ?? .yellow)
                            .buttonStyle(.plain)
                        }
                        .frame(width: GameConfig.gameWidth)
                    }
                    .frame(width: GameConfig.gameWidth, height: GameConfig.gameHeight)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        engine.startNewGame()
                    }
                }

                // Active Study Lock Full Overlay (rendered below modal sheets so Scores/Stats/Themes stay clickable and pause Lock shader)
                if lockManager.isLocked || lockManager.sessionJustFinished {
                    StudyLockOverlayView(engine: engine, isCoveredByModal: engine.showHistory)
                        .transition(.opacity)
                }

                // Modal Sheets (Scores / Stats / Customizations / Study Lock)
                if engine.showHistory {
                    ScoreHistoryView(engine: engine)
                        .transition(.opacity)
                }
            }
            .frame(width: GameConfig.gameWidth, height: GameConfig.gameHeight)

            // Sleek Modern Footer Bar
            VStack(spacing: 0) {
                // Subtle 1px hairline border separating arena from footer (amber when Break Guard active, else theme accent)
                Rectangle()
                    .fill(
                        lockManager.isBreakNudgeEnabled && !lockManager.isLocked
                        ? Color.orange.opacity(0.55)
                        : (chromeAccent ?? .white).opacity(isClassic ? 0.08 : 0.22)
                    )
                    .frame(height: 1)

                HStack(alignment: .center, spacing: 5) {
                    // Left: Navigation Capsule (Scores, Stats, Themes, Study Lock, Break Guard)
                    if lockManager.isLocked {
                        HStack(spacing: 5) {
                            // Compact 3-item capsule for Scores, Stats & Themes (even during lock!)
                            HStack(spacing: 0) {
                                footerIconButton(icon: "trophy.fill", width: 21, tint: (chromeAccent ?? .white).opacity(0.85), helpText: "High Scores") {
                                    engine.activeModalTab = .leaderboard
                                    engine.showHistory = true
                                }
                                capsuleDivider
                                footerIconButton(icon: "chart.bar.xaxis", width: 21, tint: (chromeAccent ?? .white).opacity(0.85), helpText: "Game Stats") {
                                    engine.activeModalTab = .analytics
                                    engine.showHistory = true
                                }
                                capsuleDivider
                                footerIconButton(icon: "paintpalette.fill", width: 21, tint: chromeAccent ?? .white.opacity(0.85), helpText: "Themes & Customizations") {
                                    engine.activeModalTab = .customizations
                                    engine.showHistory = true
                                }
                            }
                            .background(Color.white.opacity(0.07))
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke((chromeAccent ?? .white).opacity(isClassic ? 0.12 : 0.28), lineWidth: 0.5))

                            // Glowing Lock Countdown Pill
                            let lockPillColor = chromeAccent ?? .yellow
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
                                .foregroundColor(lockPillColor)
                                .padding(.horizontal, 6)
                                .frame(height: 20)
                                .background(lockPillColor.opacity(0.15))
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(lockPillColor.opacity(0.45), lineWidth: 0.5))
                            }
                            .buttonStyle(.plain)
                            .help("Study Lock Active - Click to view")
                        }
                    } else {
                        HStack(spacing: 4) {
                            // 5-item segmented capsule (Scores, Stats, Themes, Study Lock, Break Guard)
                            HStack(spacing: 0) {
                                footerIconButton(icon: "trophy.fill", width: 19, tint: (chromeAccent ?? .white).opacity(0.85), helpText: "High Scores") {
                                    engine.activeModalTab = .leaderboard
                                    engine.showHistory = true
                                }
                                capsuleDivider
                                footerIconButton(icon: "chart.bar.xaxis", width: 19, tint: (chromeAccent ?? .white).opacity(0.85), helpText: "Game Stats") {
                                    engine.activeModalTab = .analytics
                                    engine.showHistory = true
                                }
                                capsuleDivider
                                footerIconButton(icon: "paintpalette.fill", width: 19, tint: chromeAccent ?? .white.opacity(0.78), helpText: "Themes & Customizations") {
                                    engine.activeModalTab = .customizations
                                    engine.showHistory = true
                                }
                                capsuleDivider
                                footerIconButton(icon: "lock.fill", width: 19, tint: (chromeAccent ?? .white).opacity(0.85), helpText: "Study Lock") {
                                    engine.activeModalTab = .focusLock
                                    engine.showHistory = true
                                }
                                capsuleDivider
                                footerIconButton(
                                    icon: "bell.badge.fill",
                                    width: 19,
                                    tint: lockManager.isBreakNudgeEnabled ? .orange : (chromeAccent ?? .white).opacity(0.75),
                                    helpText: "Break Guard: Auto-prompts Study Lock on clear board (Click or press N)"
                                ) {
                                    lockManager.toggleBreakNudge(engine: engine)
                                }
                            }
                            .background(Color.white.opacity(0.07))
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke((chromeAccent ?? .white).opacity(isClassic ? 0.12 : 0.28), lineWidth: 0.5))

                            // Active indicator pill that explicitly shows up at the bottom when Break Guard is armed
                            if lockManager.isBreakNudgeEnabled {
                                Button(action: {
                                    lockManager.toggleBreakNudge(engine: engine)
                                }) {
                                    HStack(spacing: 3) {
                                        Circle()
                                            .fill(Color.orange)
                                            .frame(width: 5, height: 5)
                                        Text("Break ON")
                                            .font(.system(size: 9, weight: .bold))
                                            .lineLimit(1)
                                    }
                                    .foregroundColor(.orange)
                                    .padding(.horizontal, 6)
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
                            .foregroundColor((chromeAccent ?? .white).opacity(isClassic ? 0.4 : 0.7))
                        Text(engine.formattedRunTime)
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundColor(.white.opacity(0.88))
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
                        .foregroundColor(windowManager.paneOpacity < 0.99 ? .cyan : (chromeAccent ?? .white).opacity(isClassic ? 0.7 : 0.9))
                        .padding(.horizontal, 6.5)
                        .frame(height: 20)
                        .fixedSize(horizontal: true, vertical: false)
                        .background(windowManager.paneOpacity < 0.99 ? Color.cyan.opacity(0.15) : Color.white.opacity(0.07))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule().stroke(
                                windowManager.paneOpacity < 0.99 ? Color.cyan.opacity(0.4) : (chromeAccent ?? .white).opacity(isClassic ? 0.12 : 0.28),
                                lineWidth: 0.5
                            )
                        )
                    }
                    .buttonStyle(.plain)
                    .help("Window Opacity (Click to cycle or use [ / ])")
                }
                .padding(.horizontal, 9)
                .frame(width: GameConfig.gameWidth, height: GameConfig.footerHeight - 1)
            }
            .frame(width: GameConfig.gameWidth, height: GameConfig.footerHeight)
            .background(isClassic ? Color(hex: "#0e0e11") : themeSpec.bgBottomColor)
                } // end VStack
            } // end else preview
        }
        .frame(width: GameConfig.gameWidth, height: GameConfig.totalHeight)
        .overlay(ThemeWindowRim(theme: effectiveTheme))
        .clipped()
        .animation(.easeInOut(duration: 0.15), value: engine.showHistory)
        .animation(.easeInOut(duration: 0.15), value: lockManager.isBreakNudgeEnabled)
        .animation(.easeInOut(duration: 0.15), value: engine.previewingTheme)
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

// MARK: - Interactive Multi-Surface Theme Preview
struct ThemePreviewOverlayView: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject private var history = ScoreHistoryManager.shared
    let theme: StackerThemeID
    let cumulativeScore: Int

    private var spec: StackerThemeSpec { theme.spec }
    private var requiredScore: Int { CumulativeTierCatalog.requiredScore(for: theme) }
    private var isUnlocked: Bool { cumulativeScore >= requiredScore }
    private var isEquipped: Bool { history.activeTheme(for: cumulativeScore) == theme }

    var body: some View {
        let previewHeight = GameConfig.totalHeight - 54.0

        VStack(spacing: 0) {
            // 1. Live Surface Viewport
            ZStack {
                switch engine.previewSurface {
                case .gameplay:
                    boardSampleView(surface: .gameplay)
                case .studyLock:
                    StudyLockOverlayView(engine: engine, previewThemeOverride: theme)
                case .menu:
                    ScoreHistoryView(engine: engine, previewThemeOverride: theme)
                case .paused:
                    boardSampleView(surface: .paused)
                case .gameOver:
                    boardSampleView(surface: .gameOver)
                }
            }
            .frame(width: GameConfig.gameWidth, height: previewHeight)
            .clipped()

            // 2. Preview Control Dock (Pinned cleanly at bottom 54pt)
            VStack(spacing: 6) {
                Rectangle()
                    .fill(spec.accentColor.opacity(0.32))
                    .frame(height: 1)

                HStack(spacing: 6) {
                    Image(systemName: "eye.fill")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(spec.accentColor)

                    Text(spec.displayName)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)

                    Text(isUnlocked ? "Unlocked" : "\(formatCompactScore(requiredScore))")
                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(isUnlocked ? .green : spec.accentColor)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill((isUnlocked ? Color.green : spec.accentColor).opacity(0.14)))

                    Spacer(minLength: 2)

                    if isUnlocked && !isEquipped {
                        Button("Equip") {
                            history.equipTheme(theme, currentCumulativeScore: cumulativeScore)
                            engine.previewingTheme = nil
                        }
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(spec.buttonForegroundColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(spec.accentColor))
                        .buttonStyle(.plain)
                    }

                    Button("Back") {
                        engine.previewingTheme = nil
                    }
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundColor(.white.opacity(0.9))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.opacity(0.16)))
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)

                // Segmented Surface Switcher (Play / Lock / Menus / Pause / Game Over)
                HStack(spacing: 4) {
                    ForEach(ThemePreviewSurface.allCases, id: \.self) { surface in
                        let selected = (engine.previewSurface == surface)
                        Button(action: {
                            engine.previewSurface = surface
                        }) {
                            Text(surface.rawValue)
                                .font(.system(size: 8.5, weight: .bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .foregroundColor(selected ? spec.buttonForegroundColor : .white.opacity(0.72))
                                .padding(.horizontal, 2)
                                .frame(maxWidth: .infinity)
                                .frame(height: 20)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(selected ? spec.accentColor : Color.white.opacity(0.08))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 5)
            }
            .frame(width: GameConfig.gameWidth, height: 54)
            .background(spec.bgBottomColor)
        }
        .frame(width: GameConfig.gameWidth, height: GameConfig.totalHeight)
    }

    private func boardSampleView(surface: ThemePreviewSurface) -> some View {
        let isClassic = (theme == .pureClassic)
        let accent: Color? = isClassic ? nil : spec.accentColor
        let isLivePlay = (surface == .gameplay)

        return ZStack(alignment: .top) {
            if isClassic {
                Color.black
            } else {
                ThemeBackdropView(
                    theme: theme,
                    animate: true,
                    intensity: 0.46,
                    overlayAlpha: 0.78,
                    style: .subtleGameplay,
                    pauseAnimations: !isLivePlay
                )
            }

            // Realistic pure flat neon sample blocks + mid-air falling tetromino during live Play preview
            Canvas { context, size in
                let cell = 30.0
                let baseY = size.height - cell * 3
                let sampleRows: [[Int]] = [
                    [0, 1, 1, 0, 0, 2, 0, 0, 0, 0],
                    [1, 1, 3, 3, 2, 2, 2, 0, 5, 5],
                    [4, 4, 3, 3, 6, 6, 7, 7, 5, 5]
                ]
                for (r, row) in sampleRows.enumerated() {
                    for (c, val) in row.enumerated() where val > 0 {
                        let rect = CGRect(x: Double(c) * cell, y: baseY + Double(r) * cell, width: cell, height: cell)
                        context.fill(Path(rect), with: .color(Color.fromIndex(val)))
                    }
                }
                if isLivePlay {
                    // Sample falling purple L-piece cleanly demonstrating block contrast over themed arena
                    let fallingCells = [(4, 6), (4, 7), (4, 8), (5, 8)]
                    for (col, row) in fallingCells {
                        let rect = CGRect(x: Double(col) * cell, y: Double(row) * cell, width: cell, height: cell)
                        context.fill(Path(rect), with: .color(Color.fromIndex(4)))
                    }
                }
            }

            Rectangle()
                .fill(Color.red)
                .frame(width: GameConfig.gameWidth, height: 1.5)
                .offset(y: GameConfig.redLineY)

            // Sample Header HUD
            VStack(spacing: 2) {
                HStack(alignment: .center) {
                    NextPieceView(shapeIndex: 0, accentColor: accent)
                    Spacer()
                    HStack(spacing: 6) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.white.opacity(0.18))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke((accent ?? .clear).opacity(0.45), lineWidth: 0.8))
                                .frame(width: 32, height: 32)
                            Image(systemName: "pause.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(accent ?? .white)
                        }
                        ZStack {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.white.opacity(0.18))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke((accent ?? .clear).opacity(0.45), lineWidth: 0.8))
                                .frame(width: 32, height: 32)
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor((accent ?? .white).opacity(0.9))
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)

                Text("108,492")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.top, 2)
            }

            Text("High score: \(formatScore(max(engine.highscore, 384512))) >")
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(.white.opacity(0.85))
                .offset(y: GameConfig.redLineY + 12)

            if !isLivePlay {
                let isGameOver = (surface == .gameOver)
                ZStack {
                    if !isClassic {
                        Color.black.opacity(isGameOver ? 0.38 : 0.32)
                        ThemeBackdropView(
                            theme: theme,
                            animate: true,
                            intensity: isGameOver ? 0.70 : 0.65,
                            overlayAlpha: isGameOver ? 0.56 : 0.34,
                            showBaseGradient: false
                        )
                    } else {
                        Color.black.opacity(isGameOver ? 0.45 : 0.20)
                    }

                    if isGameOver {
                        VStack(spacing: 10) {
                            Spacer().frame(height: 155)
                            Text("You died")
                                .font(.system(size: 36, weight: .bold))
                                .foregroundColor(.red)
                            Text("Final Score: 108,492")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.white)
                            Text("Press Space to Restart")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(isClassic ? .white : spec.buttonForegroundColor)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 7)
                                .background(isClassic ? AnyShapeStyle(Color.white.opacity(0.2)) : AnyShapeStyle(spec.accentGradient))
                                .cornerRadius(8)
                        }
                    } else {
                        VStack(spacing: 8) {
                            Spacer().frame(height: 205)
                            HStack(spacing: 8) {
                                Image(systemName: "pause.circle.fill")
                                    .font(.system(size: 22))
                                    .foregroundColor((accent ?? .white).opacity(0.9))
                                Text("PAUSED")
                                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                                    .foregroundColor(.white)
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 10).fill(isClassic ? Color.black.opacity(0.85) : spec.bgBottomColor.opacity(0.92)))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke((accent ?? .white).opacity(isClassic ? 0.3 : 0.48), lineWidth: 1.0))
                            .shadow(color: (accent ?? .black).opacity(0.22), radius: 8)
                        }
                    }
                }
            }
        }
    }
}
