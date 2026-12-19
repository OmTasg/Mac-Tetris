import SwiftUI

struct ScoreHistoryView: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject private var history = ScoreHistoryManager.shared
    @ObservedObject private var lockManager = StudyLockManager.shared
    @ObservedObject private var updater = UpdateManager.shared
    var previewThemeOverride: StackerThemeID? = nil

    var body: some View {
        let isPreview = previewThemeOverride != nil
        let isNudged = !isPreview && lockManager.activeNudgePrompt != nil
        let cumScore = history.cumulativeScore(liveScore: engine.score, isDead: engine.isDead, isShowcaseActive: engine.isShowcaseActive)
        let activeTheme = previewThemeOverride ?? history.activeTheme(for: cumScore)
        let themeSpec = activeTheme.spec

        ZStack {
            // Dimmed backdrop (disable lazy tap-out while pressured by a clean-board break nudge)
            Color.black.opacity(0.84)
                .ignoresSafeArea()
                .onTapGesture {
                    if !isNudged && !isPreview {
                        engine.showHistory = false
                    }
                }

            VStack(spacing: 8) {
                // Top Tab Switcher & Close Button
                HStack(spacing: 2) {
                    tabButton(title: "Scores", icon: "trophy.fill", tab: .leaderboard, accent: themeSpec.accentColor)
                    tabButton(title: "Stats", icon: "chart.bar.xaxis", tab: .analytics, accent: themeSpec.accentColor)
                    tabButton(title: "Themes", icon: "paintpalette.fill", tab: .customizations, accent: themeSpec.accentColor)
                    tabButton(title: "Lock", icon: "lock.fill", tab: .focusLock, accent: themeSpec.accentColor)

                    Spacer(minLength: 2)

                    if !isNudged {
                        Button(action: {
                            if isPreview {
                                engine.previewingTheme = nil
                            } else {
                                engine.showHistory = false
                            }
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.white.opacity(0.65))
                                .font(.system(size: 16))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 9)
                .padding(.top, 10)

                Divider()
                    .background(themeSpec.accentColor.opacity(0.28))

                // Tab Content
                switch engine.activeModalTab {
                case .leaderboard:
                    leaderboardContent
                case .analytics:
                    AnalyticsDashboardView(analytics: history.analytics, engine: engine)
                case .customizations:
                    CustomizationsTabView(engine: engine)
                case .focusLock:
                    StudyLockSetupView(engine: engine, previewThemeOverride: previewThemeOverride)
                }

                Divider()
                    .background(themeSpec.accentColor.opacity(0.28))

                // Footer
                HStack {
                    if isNudged {
                        Spacer()
                        if lockManager.sessionNudgeSkips >= 1 && !lockManager.confirmSkipStep {
                            Button("Skip Break (Requires Confirm)") {
                                lockManager.confirmSkipStep = true
                            }
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(.orange.opacity(0.85))
                            .buttonStyle(.plain)
                        } else {
                            Button(lockManager.confirmSkipStep ? "Confirm Skip — Really Keep Playing?" : "Skip Break (Keep Playing)") {
                                lockManager.dismissNudgeAsSkip(engine: engine)
                                engine.showHistory = false
                                engine.unpause()
                            }
                            .font(.system(size: 10.5, weight: lockManager.confirmSkipStep ? .bold : .medium))
                            .foregroundColor(lockManager.confirmSkipStep ? .red.opacity(0.95) : .gray.opacity(0.75))
                            .buttonStyle(.plain)
                        }
                        Spacer()
                    } else {
                        if case .readyToInstall(let ver, _) = updater.state, !lockManager.isLocked {
                            Button(action: {
                                updater.installStagedUpdateAndRelaunch()
                            }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "arrow.down.circle.fill")
                                        .font(.system(size: 10))
                                    Text("Update v\(ver)")
                                        .font(.system(size: 10, weight: .bold))
                                }
                                .foregroundColor(.black)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(Color.green))
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                        Button(isPreview ? "Exit Preview" : "Close") {
                            if isPreview {
                                engine.previewingTheme = nil
                            } else {
                                engine.showHistory = false
                            }
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 5)
                        .background(themeSpec.accentColor.opacity(0.20))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(themeSpec.accentColor.opacity(0.35), lineWidth: 0.7)
                        )
                        .cornerRadius(6)
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 10)
            }
            .frame(width: 282)
            .background(
                ZStack {
                    ThemeBackdropView(theme: activeTheme, animate: true, cornerRadius: 14)
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color.black.opacity(activeTheme == .pureClassic ? 0.0 : 0.25))
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(
                            isNudged ? Color.orange.opacity(0.75) : themeSpec.accentColor.opacity(activeTheme == .pureClassic ? 0.16 : 0.45),
                            lineWidth: isNudged ? 1.5 : 1.0
                        )
                }
            )
            .shadow(
                color: isNudged ? Color.orange.opacity(0.28) : (activeTheme == .pureClassic ? Color.black.opacity(0.5) : themeSpec.accentColor.opacity(0.18)),
                radius: 16
            )
        }
    }

    // MARK: - Leaderboard Tab Content
    private var leaderboardContent: some View {
        VStack(spacing: 8) {
            // Live Time Pill (Total app time & current run)
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    Image(systemName: "clock.fill")
                        .foregroundColor(.cyan)
                        .font(.system(size: 10))
                    Text("Total:")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.gray)
                    Text(formatTime(history.totalPlayTime))
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                }

                Text("•")
                    .foregroundColor(.gray.opacity(0.4))

                HStack(spacing: 4) {
                    Text("Run:")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.gray)
                    Text(engine.formattedRunTime)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(.yellow)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.08))
            )

            if history.entries.isEmpty && !isCurrentRunBest {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "gamecontroller")
                        .font(.system(size: 28))
                        .foregroundColor(.gray)
                    Text("No scores recorded yet")
                        .font(.system(size: 13))
                        .foregroundColor(.gray)
                    Text("Play a game and set your first record!")
                        .font(.system(size: 11))
                        .foregroundColor(.gray.opacity(0.8))
                    Spacer()
                }
                .frame(height: 270)
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        // Current live run highlighted at #1 if it's the personal best
                        if isCurrentRunBest {
                            HStack {
                                HStack(spacing: 3) {
                                    Text("#1")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(.yellow)
                                    Text("LIVE")
                                        .font(.system(size: 7.5, weight: .black))
                                        .foregroundColor(.black)
                                        .padding(.horizontal, 3)
                                        .padding(.vertical, 1)
                                        .background(Capsule().fill(Color.yellow))
                                }
                                .frame(width: 44, alignment: .leading)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(formatScore(engine.score))
                                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                                        .foregroundColor(.yellow)
                                        .lineLimit(1)
                                    HStack(spacing: 4) {
                                        Text("\(engine.linesCleared) lines")
                                        Text("•")
                                        Text("⏱ \(engine.formattedRunTime)")
                                        Text("•")
                                        Text("In Progress")
                                    }
                                    .font(.system(size: 9))
                                    .foregroundColor(.yellow.opacity(0.85))
                                    .lineLimit(1)
                                }

                                Spacer()

                                Image(systemName: "crown.fill")
                                    .foregroundColor(.yellow)
                                    .font(.system(size: 12))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color.yellow.opacity(0.18))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(Color.yellow.opacity(0.5), lineWidth: 1)
                                    )
                            )
                        }

                        ForEach(Array(history.entries.enumerated()), id: \.element.id) { index, entry in
                            let rank = isCurrentRunBest ? index + 2 : index + 1
                            HStack {
                                Text("#\(rank)")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(rankColor(rank - 1))
                                    .frame(width: 26, alignment: .leading)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(formatScore(entry.score))
                                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                    HStack(spacing: 4) {
                                        Text("\(entry.lines) lines")
                                        Text("•")
                                        Text("⏱ \(entry.formattedDuration)")
                                        Text("•")
                                        Text(entry.formattedDate)
                                    }
                                    .font(.system(size: 9))
                                    .foregroundColor(.gray)
                                    .lineLimit(1)
                                }

                                Spacer()

                                if rank == 1 {
                                    Image(systemName: "crown.fill")
                                        .foregroundColor(.yellow)
                                        .font(.system(size: 12))
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(rank == 1 ? Color.yellow.opacity(0.12) : Color.white.opacity(0.06))
                            )
                        }
                    }
                    .padding(.horizontal, 12)
                }
                .frame(maxHeight: 290)
            }
        }
    }

    private func tabButton(title: String, icon: String, tab: ModalSheetTab, accent: Color) -> some View {
        let selected = engine.activeModalTab == tab
        return Button(action: {
            engine.activeModalTab = tab
        }) {
            HStack(spacing: 2.5) {
                Image(systemName: icon)
                    .font(.system(size: 8.5, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .bold))
            }
            .fixedSize(horizontal: true, vertical: false)
            .foregroundColor(selected ? .white : .gray)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(selected ? accent.opacity(0.26) : Color.clear)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(selected ? accent.opacity(0.45) : Color.clear, lineWidth: 0.7)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private var isCurrentRunBest: Bool {
        guard !engine.isDead && engine.score > 0 else { return false }
        let topScore = history.entries.first?.score ?? 0
        return engine.score >= topScore
    }

    private func rankColor(_ rank: Int) -> Color {
        switch rank {
        case 0: return .yellow
        case 1: return Color(hex: "#D8D8D8")
        case 2: return Color(hex: "#CD7F32")
        default: return .gray
        }
    }
}

// MARK: - Analytics Dashboard View
struct AnalyticsDashboardView: View {
    let analytics: GameAnalytics
    @ObservedObject var engine: GameEngine
    @ObservedObject private var lockManager = StudyLockManager.shared
    @ObservedObject private var history = ScoreHistoryManager.shared

    private var liveRunScore: Int {
        (engine.isDead || engine.isShowcaseActive) ? 0 : max(0, engine.score)
    }

    private var cumulativeScore: Int {
        history.cumulativeScore(liveScore: engine.score, isDead: engine.isDead, isShowcaseActive: engine.isShowcaseActive)
    }

    private var isCurrentRunBest: Bool {
        guard !engine.isDead && engine.score > 0 else { return false }
        let topScore = history.entries.first?.score ?? 0
        return engine.score >= topScore
    }

    var body: some View {
        ScrollView(showsIndicators: true) {
            VStack(spacing: 12) {
                // Top Highlight if current run is your best run!
                if isCurrentRunBest {
                    currentRunBestBanner
                }

                // 0. All-Time Cumulative Score & Rank Progression Card
                cumulativeCareerCard

                // 0.5 Quick jump card to Customizations / Themes Tab
                themesShortcutBanner

                // 1. Archetype Banner
                archetypeBanner

                // 2. Time & Endurance Section
                VStack(alignment: .leading, spacing: 6) {
                    sectionHeader(title: "TIME & ENDURANCE", icon: "clock.fill", color: .cyan)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                        AnalyticsMetricTile(
                            title: "Total Play Time",
                            value: formatTime(analytics.totalPlayTime),
                            subtitle: "Active in-app play",
                            icon: "hourglass",
                            iconColor: .cyan
                        )

                        AnalyticsMetricTile(
                            title: "Longest Run",
                            value: formatTime(max(analytics.longestRunDuration, engine.currentRunTime)),
                            subtitle: "Survival record",
                            icon: "crown.fill",
                            iconColor: .yellow
                        )

                        AnalyticsMetricTile(
                            title: "Average Run",
                            value: formatTime(analytics.averageRunDuration),
                            subtitle: "\(formatScore(history.totalRunsRecordedCount)) runs logged",
                            icon: "timer",
                            iconColor: .green
                        )

                        AnalyticsMetricTile(
                            title: "Danger Zone",
                            value: formatTime(analytics.dangerZoneSurvivalTime),
                            subtitle: "Stack at row ≤ 6",
                            icon: "flame.fill",
                            iconColor: Color(hex: "#FF0D72")
                        )
                    }
                }

                // 3. Speed & Pacing Section
                VStack(alignment: .leading, spacing: 6) {
                    sectionHeader(title: "SPEED & EFFICIENCY", icon: "bolt.fill", color: .yellow)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                        AnalyticsMetricTile(
                            title: "Pieces / Min",
                            value: String(format: "%.1f", analytics.piecesPerMinute),
                            subtitle: "Drop speed rate",
                            icon: "speedometer",
                            iconColor: .orange
                        )

                        AnalyticsMetricTile(
                            title: "Score / Min",
                            value: String(format: "%.0f", analytics.scorePerMinute(liveScore: liveRunScore)),
                            subtitle: "Points efficiency",
                            icon: "chart.line.uptrend.xyaxis",
                            iconColor: .purple
                        )

                        AnalyticsMetricTile(
                            title: "Total Blocks",
                            value: formatScore(analytics.totalPiecesPlaced),
                            subtitle: "Placed & locked",
                            icon: "square.grid.3x3.fill",
                            iconColor: .blue
                        )

                        AnalyticsMetricTile(
                            title: "Avg Score / Run",
                            value: formatScore(analytics.averageScore),
                            subtitle: "All \(formatScore(history.totalRunsRecordedCount)) runs",
                            icon: "target",
                            iconColor: .mint
                        )
                    }
                }

                // 4. Tetris Rate & Clear Breakdown
                VStack(alignment: .leading, spacing: 6) {
                    sectionHeader(title: "LINE CLEAR MASTERY", icon: "sparkles", color: Color(hex: "#F538FF"))

                    // Tetris Rate Card with progress bar
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Tetris Rate")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.white)
                                Text("Lines from 4-line Tetrises")
                                    .font(.system(size: 9))
                                    .foregroundColor(.gray)
                            }

                            Spacer()

                            Text(String(format: "%.1f%%", analytics.tetrisRate))
                                .font(.system(size: 18, weight: .heavy, design: .monospaced))
                                .foregroundColor(Color(hex: "#F538FF"))
                        }

                        // Progress bar
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.1))
                                    .frame(height: 6)

                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [Color(hex: "#0DC2FF"), Color(hex: "#F538FF")],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: max(0, min(geo.size.width, geo.size.width * CGFloat(analytics.tetrisRate / 100.0))), height: 6)
                            }
                        }
                        .frame(height: 6)
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.white.opacity(0.06))
                    )

                    // Breakdown Rows
                    VStack(spacing: 4) {
                        clearBreakdownRow(name: "Tetris (4 lines)", count: analytics.tetrisCount, color: Color(hex: "#F538FF"), pts: "+731 ea")
                        clearBreakdownRow(name: "Triple (3 lines)", count: analytics.triplesCount, color: Color(hex: "#3877FF"), pts: "+428 ea")
                        clearBreakdownRow(name: "Double (2 lines)", count: analytics.doublesCount, color: Color(hex: "#0DFF72"), pts: "+225 ea")
                        clearBreakdownRow(name: "Single (1 line)", count: analytics.singlesCount, color: Color(hex: "#FF8E0D"), pts: "+90 ea")
                    }
                }

                // 5. Playstyle: Hard Drop Slammer vs Soft Drop
                VStack(alignment: .leading, spacing: 6) {
                    sectionHeader(title: "DROP AGGRESSION", icon: "arrow.down.to.line.compact", color: Color(hex: "#0DC2FF"))

                    VStack(spacing: 6) {
                        HStack {
                            Text("Hard Drops (Spacebar)")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.white)
                            Spacer()
                            Text("\(formatScore(analytics.hardDropCount)) (\(String(format: "%.0f%%", analytics.hardDropPercentage)))")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(Color(hex: "#0DC2FF"))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }

                        HStack {
                            Text("Total Rows Slammed")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.gray)
                            Spacer()
                            Text("\(formatScore(analytics.hardDropTotalRows)) rows")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.white.opacity(0.06))
                    )
                }

                // 6. Tetromino Distribution & Favorite Piece
                VStack(alignment: .leading, spacing: 6) {
                    sectionHeader(title: "PIECE RADAR", icon: "square.fill.on.square.fill", color: .mint)

                    if let favIdx = analytics.favoritePieceIndex,
                       let favType = TetrominoType(rawValue: favIdx) {
                        HStack(spacing: 10) {
                            Text(favType.name)
                                .font(.system(size: 18, weight: .black))
                                .foregroundColor(favType.color)
                                .frame(width: 32, height: 32)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(favType.color.opacity(0.2))
                                )

                            VStack(alignment: .leading, spacing: 1) {
                                Text("Most Placed: \(favType.name)-Piece")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.white)
                                Text("\(formatScore(analytics.pieceCounts[favIdx])) times dropped")
                                    .font(.system(size: 9))
                                    .foregroundColor(.gray)
                                    .lineLimit(1)
                            }
                            Spacer()
                        }
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.white.opacity(0.06))
                        )
                    }

                    // 7 piece mini bars
                    VStack(spacing: 4) {
                        ForEach(TetrominoType.allCases, id: \.rawValue) { piece in
                            let count = analytics.pieceCounts.indices.contains(piece.rawValue) ? analytics.pieceCounts[piece.rawValue] : 0
                            let pct = analytics.totalPiecesPlaced > 0 ? Double(count) / Double(analytics.totalPiecesPlaced) * 100.0 : 0

                            HStack(spacing: 6) {
                                Text(piece.name)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(piece.color)
                                    .frame(width: 14, alignment: .leading)

                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule()
                                            .fill(Color.white.opacity(0.08))
                                            .frame(height: 5)
                                        Capsule()
                                            .fill(piece.color)
                                            .frame(width: max(0, min(geo.size.width, geo.size.width * CGFloat(pct / 100.0))), height: 5)
                                    }
                                }
                                .frame(height: 5)

                                Text(formatScore(count))
                                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                                    .foregroundColor(.gray)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .frame(minWidth: 44, alignment: .trailing)
                            }
                        }
                    }
                    .padding(8)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.white.opacity(0.04))
                    )
                }

                // 7. Study Lock Accountability
                if lockManager.totalSessions > 0 {
                    VStack(alignment: .leading, spacing: 6) {
                        sectionHeader(title: "STUDY FOCUS & ACCOUNTABILITY", icon: "lock.shield.fill", color: .yellow)

                        VStack(spacing: 8) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Discipline Rate")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(.white)
                                    Text("Completed vs broken locks")
                                        .font(.system(size: 9))
                                        .foregroundColor(.gray)
                                }
                                Spacer()
                                Text(String(format: "%.0f%%", lockManager.disciplineRate))
                                    .font(.system(size: 17, weight: .heavy, design: .monospaced))
                                    .foregroundColor(lockManager.disciplineRate >= 80 ? .green : (lockManager.disciplineRate >= 50 ? .yellow : .red))
                            }

                            // Progress Bar
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(Color.red.opacity(0.4))
                                        .frame(height: 6)
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(Color.green)
                                        .frame(width: max(0, min(geo.size.width, geo.size.width * CGFloat(lockManager.disciplineRate / 100.0))), height: 6)
                                }
                            }
                            .frame(height: 6)

                            HStack {
                                HStack(spacing: 4) {
                                    Image(systemName: "checkmark.seal.fill")
                                        .foregroundColor(.green)
                                        .font(.system(size: 9))
                                    Text("\(lockManager.completedCount) Completed")
                                        .font(.system(size: 9.5, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.9))
                                }
                                Spacer()
                                HStack(spacing: 4) {
                                    Image(systemName: "hand.raised.fill")
                                        .foregroundColor(lockManager.giveUpCount > 0 ? .red : .gray)
                                        .font(.system(size: 9))
                                    Text("\(lockManager.giveUpCount) Gave Up")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundColor(lockManager.giveUpCount > 0 ? .red : .gray)
                                }
                            }

                            Divider().background(Color.white.opacity(0.1))

                            HStack {
                                Text("Total Time Locked")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(.gray)
                                Spacer()
                                Text("\(lockManager.totalLockedMinutes) min (\(lockManager.formattedTotalLockedTime))")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(.cyan)
                            }
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.white.opacity(0.06))
                        )
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .frame(maxHeight: 320)
    }

    // MARK: - Subviews
    private var currentRunBestBanner: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(Color.yellow.opacity(0.2))
                    .frame(width: 38, height: 38)
                Image(systemName: "crown.fill")
                    .foregroundColor(.yellow)
                    .font(.system(size: 16))
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text("CURRENT RUN IS YOUR BEST RUN!")
                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                        .foregroundColor(.yellow)
                    Text("LIVE")
                        .font(.system(size: 7.5, weight: .black))
                        .foregroundColor(.black)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.yellow))
                }

                Text("Score: \(engine.score) • \(engine.linesCleared) lines • ⏱ \(engine.formattedRunTime)")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(.white.opacity(0.95))
            }

            Spacer()
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.yellow.opacity(0.12))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.yellow.opacity(0.45), lineWidth: 1)
                )
        )
    }

    private var archetypeBanner: some View {
        let arch = analytics.archetype
        return HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(Color(hex: arch.color).opacity(0.2))
                    .frame(width: 38, height: 38)
                Image(systemName: arch.icon)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Color(hex: arch.color))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(arch.title.uppercased())
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text(arch.subtitle)
                    .font(.system(size: 9))
                    .foregroundColor(.gray)
                    .lineLimit(2)
            }
            Spacer()
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color(hex: arch.color).opacity(0.3), lineWidth: 1)
                )
        )
    }

    private var cumulativeCareerCard: some View {
        let total = cumulativeScore
        let curTier = CumulativeTierCatalog.currentTier(for: total)
        let nextTier = CumulativeTierCatalog.nextTier(for: total)
        let progress = CumulativeTierCatalog.progressToNext(for: total)
        let accent = Color(hex: curTier.hexColor)
        let nextColor = Color(hex: nextTier?.hexColor ?? curTier.hexColor)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(accent.opacity(0.22))
                        .frame(width: 40, height: 40)
                        .overlay(
                            Circle()
                                .stroke(accent.opacity(0.55), lineWidth: 1)
                        )
                    Image(systemName: curTier.icon)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(accent)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text("ALL-TIME SCORE")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundColor(.gray)
                        if liveRunScore > 0 {
                            Text("+\(formatCompactScore(liveRunScore)) LIVE")
                                .font(.system(size: 7.5, weight: .black, design: .monospaced))
                                .foregroundColor(.yellow)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(Color.yellow.opacity(0.16)))
                        }
                        Spacer()
                        Text("RANK \(curTier.numeral)")
                            .font(.system(size: 8.5, weight: .black, design: .monospaced))
                            .foregroundColor(.black)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(accent))
                    }

                    Text(formatScore(total))
                        .font(.system(size: 19, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    Text("\(curTier.title) • All \(formatScore(history.totalRunsRecordedCount)) runs")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(accent)
                        .lineLimit(1)
                }
            }

            VStack(spacing: 4) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.1))
                            .frame(height: 6)

                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [accent, nextColor],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(4, min(geo.size.width, geo.size.width * CGFloat(progress))), height: 6)
                    }
                }
                .frame(height: 6)

                HStack {
                    if let nxt = nextTier {
                        let remaining = max(0, nxt.minScore - total)
                        Text("Next: \(nxt.numeral) \(nxt.title)")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(.white.opacity(0.75))
                        Spacer()
                        Text("\(formatScore(remaining)) left")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(nextColor)
                    } else {
                        Text("MAX TIER ACHIEVED")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.yellow)
                        Spacer()
                        Text("\(CumulativeTierCatalog.allTiers.count) / \(CumulativeTierCatalog.allTiers.count)")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(.yellow)
                    }
                }

                if history.nonTop50GamesCount > 0 && history.nonTop50ScoreSum > 0 {
                    HStack {
                        Text("Includes +\(formatScore(history.nonTop50ScoreSum)) across \(formatScore(history.nonTop50GamesCount)) runs outside top 50")
                            .font(.system(size: 8, weight: .medium))
                            .foregroundColor(.white.opacity(0.55))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Spacer(minLength: 0)
                    }
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(
                    LinearGradient(
                        colors: [accent.opacity(0.14), Color.white.opacity(0.05)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(accent.opacity(0.42), lineWidth: 1)
                )
        )
    }

    private var themesShortcutBanner: some View {
        let total = cumulativeScore
        let unlockedCount = CumulativeTierCatalog.allTiers.filter { total >= $0.minScore }.count
        let activeTheme = history.activeTheme(for: total)
        let spec = activeTheme.spec

        return Button(action: {
            engine.activeModalTab = .customizations
        }) {
            HStack(spacing: 8) {
                Image(systemName: "paintpalette.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(spec.accentColor)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Themes & Customizations (\(unlockedCount)/\(CumulativeTierCatalog.allTiers.count))")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text("Equipped: \(spec.displayName)\(spec.isAnimated ? " · Animated" : "")")
                        .font(.system(size: 8.5))
                        .foregroundColor(spec.accentColor.opacity(0.9))
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.gray)
            }
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.black.opacity(0.35))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(spec.accentColor.opacity(0.30), lineWidth: 0.8)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func sectionHeader(title: String, icon: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 9))
                .foregroundColor(color)
            Text(title)
                .font(.system(size: 9.5, weight: .bold))
                .foregroundColor(.gray)
        }
        .padding(.top, 4)
    }

    private func clearBreakdownRow(name: String, count: Int, color: Color, pts: String) -> some View {
        HStack {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(name)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.white)
            Text(pts)
                .font(.system(size: 8.5))
                .foregroundColor(.gray.opacity(0.7))
            Spacer()
            Text(formatScore(count))
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.white.opacity(0.04))
        )
    }
}

// MARK: - Metric Tile Subview
struct AnalyticsMetricTile: View {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    let iconColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 9))
                    .foregroundColor(iconColor)
                Text(title)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(.gray)
                    .lineLimit(1)
            }

            Text(value)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(subtitle)
                .font(.system(size: 8))
                .foregroundColor(.gray.opacity(0.7))
                .lineLimit(1)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.white.opacity(0.06))
        )
    }
}

// MARK: - Customizations & Themes Tab View
struct CustomizationsTabView: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject private var history = ScoreHistoryManager.shared

    private var cumulativeScore: Int {
        history.cumulativeScore(liveScore: engine.score, isDead: engine.isDead, isShowcaseActive: engine.isShowcaseActive)
    }

    var body: some View {
        let total = cumulativeScore
        let allTiers = CumulativeTierCatalog.allTiers
        let unlockedCount = allTiers.filter { total >= $0.minScore }.count
        let activeTheme = history.activeTheme(for: total)
        let activeSpec = activeTheme.spec
        let currentTier = CumulativeTierCatalog.currentTier(for: total)
        let crestUnlocked = total >= CumulativeTierCatalog.headerBadgeRequiredScore

        ScrollView(showsIndicators: true) {
            VStack(alignment: .leading, spacing: 10) {
                // 1. Live Styled Preview Card (static thumbnail here; live shader runs behind the outer modal so GPU passes never duplicate!)
                ZStack {
                    ThemeBackdropView(theme: activeTheme, animate: false, cornerRadius: 10)

                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 5) {
                                Text(activeSpec.displayName)
                                    .font(.system(size: 13, weight: .black))
                                    .foregroundColor(.white)
                                    .lineLimit(1)

                                if activeSpec.isAnimated {
                                    HStack(spacing: 2) {
                                        Image(systemName: "sparkles")
                                            .font(.system(size: 7.5, weight: .bold))
                                        Text("ANIMATED")
                                            .font(.system(size: 7, weight: .black, design: .monospaced))
                                    }
                                    .foregroundColor(activeSpec.buttonForegroundColor)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(activeSpec.accentColor))
                                }
                            }

                            Text(activeSpec.tagline)
                                .font(.system(size: 9))
                                .foregroundColor(.white.opacity(0.78))
                                .fixedSize(horizontal: false, vertical: true)

                            HStack(spacing: 5) {
                                Text("Rank \(currentTier.numeral)")
                                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(activeSpec.accentColor)
                                Text("•")
                                    .font(.system(size: 8))
                                    .foregroundColor(.white.opacity(0.4))
                                Text("\(unlockedCount)/\(allTiers.count) Themes Unlocked")
                                    .font(.system(size: 8.5, weight: .medium))
                                    .foregroundColor(.white.opacity(0.75))
                            }
                            .padding(.top, 1)
                        }

                        Spacer(minLength: 4)

                        // Mini Study Lock / Focus preview widget
                        VStack(spacing: 2) {
                            Image(systemName: "lock.shield.fill")
                                .font(.system(size: 10))
                                .foregroundColor(activeSpec.accentColor)
                            Text("25:00")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                            Text("LOCKED")
                                .font(.system(size: 6.5, weight: .black, design: .monospaced))
                                .foregroundColor(activeSpec.accentColor.opacity(0.9))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.black.opacity(0.50))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(activeSpec.accentColor.opacity(0.45), lineWidth: 0.8)
                                )
                        )
                    }
                    .padding(10)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(activeSpec.accentColor.opacity(0.55), lineWidth: 1.0)
                )

                // 2. Top Bar Rank Crest Toggle + Quick Reset Row
                HStack(spacing: 8) {
                    Image(systemName: crestUnlocked ? "crown.fill" : "lock.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(crestUnlocked ? activeSpec.accentColor : .gray)

                    VStack(alignment: .leading, spacing: 1) {
                        Text("Header Rank Crest")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(crestUnlocked ? .white : .gray)
                        Text(crestUnlocked ? "Show compact Rank \(currentTier.numeral) pill in top bar" : "Unlocks at 1M cumulative score")
                            .font(.system(size: 8))
                            .foregroundColor(.gray)
                            .lineLimit(1)
                    }

                    Spacer()

                    if crestUnlocked {
                        Toggle("", isOn: Binding(
                            get: { history.isHeaderRankBadgeActive(for: total) },
                            set: { _ in history.toggleHeaderRankBadge(currentCumulativeScore: total) }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.black.opacity(0.32))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.white.opacity(0.08), lineWidth: 0.6)
                        )
                )

                // 3. All 20 Unlockable UI & Study Lock Themes
                HStack {
                    Text("MENU & STUDY LOCK THEMES")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(.gray)
                    Spacer()
                    if history.hasCustomCosmeticsActive {
                        Button("Reset Classic") {
                            history.resetCosmeticsToClassic()
                        }
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundColor(activeSpec.accentColor)
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 2)

                VStack(spacing: 6) {
                    ForEach(allTiers) { tier in
                        let unlocked = total >= tier.minScore
                        let isEquipped = activeTheme == tier.themeID
                        let spec = tier.themeID.spec
                        let tAccent = spec.accentColor

                        HStack(spacing: 7) {
                            // Swatch Preview (also clickable to preview!)
                            Button(action: {
                                engine.previewSurface = .studyLock
                                engine.previewingTheme = tier.themeID
                            }) {
                                ZStack {
                                    ThemeBackdropView(theme: tier.themeID, animate: false, cornerRadius: 7)
                                        .frame(width: 42, height: 34)
                                    Image(systemName: unlocked ? tier.icon : "lock.fill")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(unlocked ? tAccent : .white.opacity(0.65))
                                        .shadow(color: .black.opacity(0.8), radius: 2)
                                }
                                .frame(width: 42, height: 34)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7)
                                        .stroke(isEquipped ? tAccent : (unlocked ? tAccent.opacity(0.42) : Color.white.opacity(0.14)), lineWidth: isEquipped ? 1.4 : 0.8)
                                )
                            }
                            .buttonStyle(.plain)
                            .help("Preview \(spec.displayName) across Study Lock & menus")

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 4) {
                                    Text("\(tier.numeral). \(spec.displayName)")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(unlocked ? .white : .white.opacity(0.62))
                                        .lineLimit(1)

                                    if spec.isAnimated {
                                        Image(systemName: "sparkles")
                                            .font(.system(size: 8, weight: .bold))
                                            .foregroundColor(unlocked ? tAccent : tAccent.opacity(0.6))
                                    }

                                    Text(tier.minScore == 0 ? "Starter" : formatCompactScore(tier.minScore))
                                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                                        .foregroundColor(unlocked ? tAccent : tAccent.opacity(0.7))
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                }

                                Text(spec.tagline)
                                    .font(.system(size: 8))
                                    .foregroundColor(.gray)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            }

                            Spacer(minLength: 3)

                            HStack(spacing: 4) {
                                // Preview button available for BOTH unlocked & locked themes!
                                Button(action: {
                                    engine.previewSurface = .studyLock
                                    engine.previewingTheme = tier.themeID
                                }) {
                                    Image(systemName: "eye.fill")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.82))
                                        .frame(width: 22, height: 22)
                                        .background(Circle().fill(Color.white.opacity(0.10)))
                                        .overlay(Circle().stroke(tAccent.opacity(0.28), lineWidth: 0.6))
                                }
                                .buttonStyle(.plain)
                                .help("Preview \(spec.displayName) (incl. Study Lock)")

                                if unlocked {
                                    Button(action: {
                                        history.equipTheme(tier.themeID, currentCumulativeScore: total)
                                    }) {
                                        Text(isEquipped ? "Active" : "Equip")
                                            .font(.system(size: 8.5, weight: .bold))
                                            .foregroundColor(isEquipped ? spec.buttonForegroundColor : tAccent)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3.5)
                                            .background(
                                                Capsule().fill(isEquipped ? tAccent : tAccent.opacity(0.16))
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(6.5)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(isEquipped ? tAccent.opacity(0.12) : Color.black.opacity(0.32))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(isEquipped ? tAccent.opacity(0.55) : Color.white.opacity(0.06), lineWidth: isEquipped ? 1.0 : 0.6)
                                )
                        )
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .frame(maxHeight: 325)
    }
}
