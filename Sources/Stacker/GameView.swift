import SwiftUI

struct GameView: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject private var windowManager = WindowManager.shared
    @ObservedObject private var lockManager = StudyLockManager.shared
    @ObservedObject private var history = ScoreHistoryManager.shared

    var body: some View {
        let style = history.equippedVisualReward

        VStack(spacing: 0) {
            // Main Playing Area (Canvas + Header + Ceiling Line)
            ZStack(alignment: .top) {
                // Pure Solid Black Background
                Color.black
                    .ignoresSafeArea()

                // Main Arena Canvas (Exactly 300 x 540 pt)
                Canvas { context, size in
                    let cell = GameConfig.cellSize

                    // Optional subtle micro-grid background guide (unlocked by Tier II & Tier VIII)
                    if style == .grid || style == .phantom {
                        let gridColor = Color.white.opacity(0.05)
                        for col in 1..<GameConfig.columns {
                            let x = Double(col) * cell
                            var line = Path()
                            line.move(to: CGPoint(x: x, y: 0))
                            line.addLine(to: CGPoint(x: x, y: size.height))
                            context.stroke(line, with: .color(gridColor), lineWidth: 0.75)
                        }
                        for row in 1..<GameConfig.rows {
                            let y = Double(row) * cell
                            var line = Path()
                            line.move(to: CGPoint(x: 0, y: y))
                            line.addLine(to: CGPoint(x: size.width, y: y))
                            context.stroke(line, with: .color(gridColor), lineWidth: 0.75)
                        }
                    }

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
                                drawCell(in: &context, rect: rect, color: Color.fromIndex(val), style: style)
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
                                    drawCell(in: &context, rect: rect, color: engine.currentColor, style: style)
                                }
                            }
                        }
                    }
                }
                .frame(width: GameConfig.gameWidth, height: GameConfig.gameHeight)

                // Red Ceiling Line at Row 4
                Rectangle()
                    .fill(Color.red)
                    .frame(width: GameConfig.gameWidth, height: 1.5)
                    .offset(y: GameConfig.redLineY)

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
                        // Next Piece Indicator on the top-left
                        NextPieceView(shapeIndex: engine.nextShapeIndex)

                        Spacer()

                        HStack(spacing: 6) {
                            // Pause Button (❚❚ / ▶) on the top-right
                            Button(action: {
                                engine.togglePause()
                            }) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color.white.opacity(0.18))
                                        .frame(width: 32, height: 32)
                                    Image(systemName: engine.isPaused ? "play.fill" : "pause.fill")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(.white)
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
                                        .frame(width: 32, height: 32)
                                    Image(systemName: "xmark")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(.white.opacity(0.9))
                                }
                            }
                            .buttonStyle(.plain)
                            .help("Close Window (Esc or ⌘W)")
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 10)

                    // Giant Score Display
                    Text("\(engine.score)")
                        .font(.system(size: 44, weight: .bold, design: .default))
                        .foregroundColor(.white)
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
        .overlay(frameAuraOverlay(style: style))
        .clipped()
        .animation(.easeInOut(duration: 0.15), value: engine.showHistory)
        .animation(.easeInOut(duration: 0.15), value: lockManager.isBreakNudgeEnabled)
    }

    private func drawCell(in context: inout GraphicsContext, rect: CGRect, color: Color, style: ArenaVisualReward) {
        switch style {
        case .classic, .grid:
            context.fill(Path(rect), with: .color(color))

        case .silverWire:
            context.fill(Path(rect), with: .color(color))
            context.stroke(
                Path(rect.insetBy(dx: 0.75, dy: 0.75)),
                with: .color(.white.opacity(0.30)),
                lineWidth: 1.0
            )

        case .bevel, .apex:
            context.fill(Path(rect), with: .color(color))
            var topBevel = Path()
            topBevel.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            topBevel.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
            topBevel.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            context.stroke(topBevel, with: .color(.white.opacity(0.32)), lineWidth: 2.0)

            var bottomShade = Path()
            bottomShade.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            bottomShade.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            bottomShade.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            context.stroke(bottomShade, with: .color(.black.opacity(0.35)), lineWidth: 2.0)

        case .rounded, .phantom, .solar:
            let inset = rect.insetBy(dx: 0.85, dy: 0.85)
            let path = Path(roundedRect: inset, cornerRadius: 4.5)
            context.fill(path, with: .color(color))
            if style == .solar {
                context.stroke(path, with: .color(.white.opacity(0.28)), lineWidth: 0.8)
            } else if style == .phantom {
                context.stroke(path, with: .color(.white.opacity(0.22)), lineWidth: 0.8)
            }

        case .diamond:
            context.fill(Path(rect), with: .color(color))
            let gloss = CGRect(x: rect.minX + 1.5, y: rect.minY + 1.5, width: rect.width - 3, height: rect.height * 0.42)
            context.fill(Path(gloss), with: .color(.white.opacity(0.24)))

        case .obsidian:
            let inset = rect.insetBy(dx: 0.85, dy: 0.85)
            let path = Path(roundedRect: inset, cornerRadius: 2.5)
            context.fill(path, with: .color(color.opacity(0.78)))
            context.stroke(path, with: .color(color), lineWidth: 1.2)
        }
    }

    @ViewBuilder
    private func frameAuraOverlay(style: ArenaVisualReward) -> some View {
        switch style {
        case .diamond:
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(hex: "#3877FF").opacity(0.5), lineWidth: 1.5)
                .allowsHitTesting(false)
        case .obsidian:
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(hex: "#F538FF").opacity(0.55), lineWidth: 1.5)
                .allowsHitTesting(false)
        case .phantom:
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(hex: "#0DFF72").opacity(0.55), lineWidth: 1.5)
                .allowsHitTesting(false)
        case .solar:
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(hex: "#FF8E0D").opacity(0.6), lineWidth: 1.5)
                .allowsHitTesting(false)
        case .apex:
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    LinearGradient(
                        colors: [Color(hex: "#FF0D72"), Color(hex: "#FFE138"), Color(hex: "#0DC2FF"), Color(hex: "#F538FF")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2.0
                )
                .allowsHitTesting(false)
        default:
            EmptyView()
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
