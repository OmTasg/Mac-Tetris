import SwiftUI

// MARK: - Active Study Lock Full Overlay View
struct StudyLockOverlayView: View {
    @ObservedObject var lockManager = StudyLockManager.shared
    @ObservedObject var engine: GameEngine
    @ObservedObject private var history = ScoreHistoryManager.shared
    var previewThemeOverride: StackerThemeID? = nil
    var isCoveredByModal: Bool = false
    @FocusState private var isFieldFocused: Bool

    private var activeTheme: StackerThemeID {
        if let override = previewThemeOverride {
            return override
        }
        let cumScore = history.cumulativeScore(liveScore: engine.score, isDead: engine.isDead, isShowcaseActive: engine.isShowcaseActive)
        return history.activeTheme(for: cumScore)
    }

    var body: some View {
        let theme = activeTheme
        let spec = theme.spec
        let isPreview = previewThemeOverride != nil

        ZStack {
            // Themed focus backdrop (pauses GPU/animation automatically when a modal menu covers it)
            ThemeBackdropView(theme: theme, animate: !isCoveredByModal)
                .ignoresSafeArea()

            if lockManager.sessionJustFinished && !isPreview {
                sessionCompletedContent(spec: spec)
            } else {
                activeLockContent(spec: spec, isPreview: isPreview)
            }

            if lockManager.showEmergencyUnlock && !isPreview {
                Color.black.opacity(0.84)
                    .ignoresSafeArea()
                    .onTapGesture {
                        lockManager.showEmergencyUnlock = false
                        lockManager.typedPhrase = ""
                        lockManager.unlockError = false
                    }

                emergencyUnlockSheet(theme: theme, spec: spec)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Active Lock Screen
    private func activeLockContent(spec: StackerThemeSpec, isPreview: Bool) -> some View {
        VStack(spacing: isPreview ? 10 : 14) {
            Spacer().frame(height: isPreview ? 8 : 12)

            // Header Lock Badge
            HStack(spacing: 6) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 15))
                    .foregroundColor(spec.accentColor)
                Text(isPreview ? "STUDY LOCK PREVIEW" : "STUDY LOCK ACTIVE")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.45))
            .background(spec.accentColor.opacity(0.14))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(spec.accentColor.opacity(0.48), lineWidth: 1)
            )

            Text(isPreview ? "Deep Work Focus Session" : lockManager.sessionLabel)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white.opacity(0.72))

            Spacer(minLength: 4)

            // Large Glowing Countdown
            VStack(spacing: 4) {
                Text(isPreview ? "25:00" : lockManager.formattedRemainingTime)
                    .font(.system(size: isPreview ? 42 : 46, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
                    .shadow(color: spec.accentColor.opacity(0.38), radius: 11, x: 0, y: 0)

                Text(isPreview ? "Sample Study Block Timer" : "Locked until \(lockManager.formattedEndTime)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.7))
            }

            // Progress Bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.black.opacity(0.45))
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.white.opacity(0.12), lineWidth: 0.5))
                        .frame(height: 6)

                    RoundedRectangle(cornerRadius: 4)
                        .fill(spec.accentGradient)
                        .frame(width: max(6, geo.size.width * CGFloat(isPreview ? 0.62 : lockManager.progress)), height: 6)
                }
            }
            .frame(height: 6)
            .padding(.horizontal, 36)

            // Total Successful Lock Time Tracker
            HStack(spacing: 5) {
                Image(systemName: "hourglass.bottomhalf.filled")
                    .font(.system(size: 9.5))
                    .foregroundColor(spec.accentColor)
                Text("\(lockManager.totalLockedMinutes) min successfully locked")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.95))

                if lockManager.totalLockedMinutes >= 60 {
                    Text("(\(lockManager.formattedTotalLockedTime))")
                        .font(.system(size: 9))
                        .foregroundColor(.white.opacity(0.65))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4.5)
            .background(Color.black.opacity(0.42))
            .clipShape(Capsule())
            .overlay(
                Capsule().stroke(spec.accentColor.opacity(0.38), lineWidth: 0.7)
            )

            Spacer()

            // Motivational Quote Card
            VStack(alignment: .center, spacing: 6) {
                Text(lockManager.currentQuote)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.94))
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(width: 260)
            .background(Color.black.opacity(0.50))
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(spec.accentColor.opacity(0.32), lineWidth: 0.8)
            )

            // Accountability Track Record
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 9))
                        .foregroundColor(.green)
                    Text("\(lockManager.completedCount) Completed")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundColor(.gray)
                }

                if lockManager.giveUpCount > 0 {
                    Text("•").foregroundColor(.gray.opacity(0.4)).font(.system(size: 8))
                    HStack(spacing: 4) {
                        Image(systemName: "hand.raised.fill")
                            .font(.system(size: 8.5))
                            .foregroundColor(.red)
                        Text("\(lockManager.giveUpCount) Gave Up")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(.red.opacity(0.85))
                    }
                }
            }

            Spacer().frame(height: 4)

            // Bottom Actions
            VStack(spacing: 8) {
                Button(action: {
                    if isPreview {
                        engine.previewingTheme = nil
                    } else {
                        AppDelegate.shared?.hidePanel()
                    }
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.down.right.and.arrow.up.left")
                            .font(.system(size: 10))
                        Text("Hide Stacker (Esc or ⌘W)")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .frame(width: 240, height: 32)
                    .background(Color.black.opacity(0.42))
                    .background(spec.accentColor.opacity(0.18))
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(spec.accentColor.opacity(0.42), lineWidth: 0.9)
                    )
                }
                .buttonStyle(.plain)

                if !isPreview {
                    Button(action: {
                        lockManager.showEmergencyUnlock.toggle()
                        if lockManager.showEmergencyUnlock {
                            AppDelegate.shared?.activateAndMakeKey()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                                self.isFieldFocused = true
                            }
                        }
                    }) {
                        Text(lockManager.showEmergencyUnlock ? "Hide Emergency Options" : "Emergency Unlock...")
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.65))
                            .underline()
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer().frame(height: isPreview ? 6 : 10)
        }
    }

    // MARK: - Session Completed Screen
    private func sessionCompletedContent(spec: StackerThemeSpec) -> some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 52))
                .foregroundColor(.green)
                .shadow(color: spec.accentColor.opacity(0.45), radius: 14, x: 0, y: 0)

            VStack(spacing: 6) {
                Text("STUDY SESSION COMPLETE!")
                    .font(.system(size: 16, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)

                Text("Great job staying focused and productive.")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.75))

                HStack(spacing: 4) {
                    Image(systemName: "hourglass.bottomhalf.filled")
                        .font(.system(size: 10))
                        .foregroundColor(spec.accentColor)
                    Text("Total Locked: \(lockManager.totalLockedMinutes) min (\(lockManager.formattedTotalLockedTime))")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(spec.accentColor)
                }
                .padding(.top, 4)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.45))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(spec.accentColor.opacity(0.32), lineWidth: 0.8))
            )

            Spacer()

            VStack(spacing: 10) {
                Button(action: {
                    lockManager.sessionJustFinished = false
                    engine.unpause()
                }) {
                    HStack {
                        Image(systemName: "play.fill")
                        Text("Resume Stacker")
                    }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(spec.buttonForegroundColor)
                    .frame(width: 220, height: 36)
                    .background(spec.accentGradient)
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)

                Button(action: {
                    lockManager.sessionJustFinished = false
                    engine.activeModalTab = .focusLock
                    engine.showHistory = true
                }) {
                    Text("Start Another Study Block")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.85))
                }
                .buttonStyle(.plain)
            }

            Spacer()
        }
    }

    // MARK: - Friction-based Emergency Unlock Sheet
    private func emergencyUnlockSheet(theme: StackerThemeID, spec: StackerThemeSpec) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("⚠️ Emergency Unlock")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.red)
                Spacer()
                Button("Close") {
                    lockManager.showEmergencyUnlock = false
                    lockManager.typedPhrase = ""
                    lockManager.unlockError = false
                }
                .font(.system(size: 11))
                .foregroundColor(.gray)
                .buttonStyle(.plain)
            }

            Divider().background(Color.gray.opacity(0.3))

            if lockManager.isStrictLock {
                VStack(spacing: 12) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 30))
                        .foregroundColor(.orange)

                    Text("Strict Mode Active")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)

                    Text("You enabled Strict Mode for this session. Stacker cannot be unlocked early under any circumstances.\n\nTake a deep breath and return to studying! 📚")
                        .font(.system(size: 11))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                }
                .padding(.vertical, 16)
            } else {
                Text("To prevent impulsive procrastination, you must type the exact sentence below character-for-character to unlock:")
                    .font(.system(size: 10.5))
                    .foregroundColor(.gray)
                    .lineSpacing(2)

                // Accountability Warning Banner
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10))
                        .foregroundColor(.red)
                    Text("Accountability: Given up \(lockManager.giveUpCount) time\(lockManager.giveUpCount == 1 ? "" : "s"). Breaking this will make it \(lockManager.giveUpCount + 1)!")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(.red.opacity(0.95))
                }
                .padding(6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(0.12))
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.red.opacity(0.3), lineWidth: 0.5)
                )

                Text("\"\(lockManager.requiredFrictionPhrase)\"")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(.yellow)
                    .textSelection(.enabled)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.black.opacity(0.5))
                    .cornerRadius(6)

                TextField("Type the phrase here to unlock...", text: $lockManager.typedPhrase)
                    .textFieldStyle(.plain)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(.white)
                    .focused($isFieldFocused)
                    .padding(8)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(6)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(lockManager.unlockError ? Color.red : (isFieldFocused ? Color.yellow.opacity(0.8) : Color.gray.opacity(0.4)), lineWidth: 1)
                    )
                    .onSubmit {
                        attemptUnlock()
                    }

                HStack {
                    Spacer()
                    Button("Cancel") {
                        lockManager.showEmergencyUnlock = false
                        lockManager.typedPhrase = ""
                        lockManager.unlockError = false
                    }
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
                    .buttonStyle(.plain)

                    let isMatch = lockManager.typedPhrase.trimmingCharacters(in: .whitespacesAndNewlines) == lockManager.requiredFrictionPhrase

                    Button("Break Lock") {
                        attemptUnlock()
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(isMatch ? .white : .gray)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(isMatch ? Color.red : Color.white.opacity(0.1))
                    .cornerRadius(6)
                    .disabled(!isMatch)
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .frame(width: 270)
        .background(
            ZStack {
                ThemeBackdropView(theme: theme, animate: false, cornerRadius: 12)
                RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.55))
            }
        )
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(spec.accentColor.opacity(0.45), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.6), radius: 20, x: 0, y: 10)
        .onAppear {
            AppDelegate.shared?.activateAndMakeKey()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                self.isFieldFocused = true
            }
        }
    }

    private func attemptUnlock() {
        if lockManager.emergencyUnlock(typedPhrase: lockManager.typedPhrase) {
            lockManager.showEmergencyUnlock = false
            lockManager.typedPhrase = ""
            lockManager.unlockError = false
        } else {
            lockManager.unlockError = true
        }
    }
}

// MARK: - Study Lock Setup Configuration View (Tabs in Modal Sheet)
struct StudyLockSetupView: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject var lockManager = StudyLockManager.shared
    @ObservedObject private var history = ScoreHistoryManager.shared
    var previewThemeOverride: StackerThemeID? = nil

    private let presets: [Int] = [15, 25, 45, 60, 90, 120]

    var body: some View {
        let isNudged = lockManager.activeNudgePrompt != nil
        let cumScore = history.cumulativeScore(liveScore: engine.score, isDead: engine.isDead, isShowcaseActive: engine.isShowcaseActive)
        let activeTheme = previewThemeOverride ?? history.activeTheme(for: cumScore)
        let spec = activeTheme.spec
        let setupAccent = activeTheme == .pureClassic ? Color.yellow : spec.accentColor
        let setupButtonFg = activeTheme == .pureClassic ? Color.black : spec.buttonForegroundColor

        VStack(alignment: .leading, spacing: 8) {
            // Header or Urgent Clean-Board Pressure Banner
            if let nudge = lockManager.activeNudgePrompt {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: nudge.skipAttemptCount > 0 ? "exclamationmark.triangle.fill" : "flag.checkered")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(nudge.skipAttemptCount > 0 ? .red : .orange)
                        Text(nudge.reasonTitle)
                            .font(.system(size: 10.5, weight: .black))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer()
                        Text(nudge.remainingBlocks == 0 ? "0 blk" : "\(nudge.remainingBlocks) blk")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(.black)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.orange)
                            .clipShape(Capsule())
                    }

                    Text(nudge.pressureMessage)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.white.opacity(0.92))
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(8)
                .background(
                    LinearGradient(
                        colors: [
                            (nudge.skipAttemptCount > 0 ? Color.red : Color.orange).opacity(0.24),
                            Color.orange.opacity(0.08)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke((nudge.skipAttemptCount > 0 ? Color.red : Color.orange).opacity(0.65), lineWidth: 1)
                )
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Study Lock / Focus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                    Text("Lock Stacker to focus without downtime distractions.")
                        .font(.system(size: 10.5))
                        .foregroundColor(.gray)
                }
            }

            // Focus & Accountability Stats Summary Card
            HStack(spacing: 0) {
                // 1. Completed
                VStack(spacing: 2) {
                    HStack(spacing: 3) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.green)
                        Text("\(lockManager.completedCount)")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)
                    }
                    Text("Completed")
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)

                Rectangle()
                    .fill(Color.white.opacity(0.1))
                    .frame(width: 1, height: 22)

                // 2. Total Time Locked
                VStack(spacing: 2) {
                    HStack(spacing: 3) {
                        Image(systemName: "hourglass.bottomhalf.filled")
                            .font(.system(size: 9.5))
                            .foregroundColor(.cyan)
                        Text(lockManager.formattedTotalLockedTime)
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundColor(.cyan)
                    }
                    Text("Total Locked")
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)

                Rectangle()
                    .fill(Color.white.opacity(0.1))
                    .frame(width: 1, height: 22)

                // 3. Gave Up
                VStack(spacing: 2) {
                    HStack(spacing: 3) {
                        Image(systemName: "hand.raised.fill")
                            .font(.system(size: 9))
                            .foregroundColor(lockManager.giveUpCount > 0 ? .red : .gray)
                        Text("\(lockManager.giveUpCount)")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundColor(lockManager.giveUpCount > 0 ? .red : .white.opacity(0.8))
                    }
                    Text("Gave Up")
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)

                Rectangle()
                    .fill(Color.white.opacity(0.1))
                    .frame(width: 1, height: 22)

                // 4. Focus Rate
                VStack(spacing: 2) {
                    Text("\(String(format: "%.0f%%", lockManager.disciplineRate))")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(lockManager.disciplineRate >= 80 ? .green : (lockManager.disciplineRate >= 50 ? .yellow : .red))
                    Text("Discipline")
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.38))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(setupAccent.opacity(0.22), lineWidth: 0.7)
            )

            // Presets
            VStack(alignment: .leading, spacing: 4) {
                Text("DURATION")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundColor(.gray.opacity(0.8))

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 5) {
                    ForEach(presets, id: \.self) { mins in
                        let isSelected = lockManager.setupSelectedMinutes == mins
                        Button(action: {
                            lockManager.setupSelectedMinutes = mins
                        }) {
                            VStack(spacing: 1) {
                                Text(formatPresetLabel(mins))
                                    .font(.system(size: 11.5, weight: .bold))
                                Text(presetSubtitle(mins))
                                    .font(.system(size: 8))
                                    .foregroundColor(isSelected ? setupButtonFg.opacity(0.72) : .gray.opacity(0.8))
                            }
                            .foregroundColor(isSelected ? setupButtonFg : .white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 34)
                            .background(isSelected ? setupAccent : Color.black.opacity(0.32))
                            .cornerRadius(8)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(isSelected ? setupAccent : Color.white.opacity(0.08), lineWidth: 0.6)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Custom Slider
            VStack(spacing: 3) {
                HStack {
                    Text("Custom Duration")
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                    Spacer()
                    Text("\(lockManager.setupSelectedMinutes) min")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(setupAccent)
                }

                Slider(value: Binding(
                    get: { Double(lockManager.setupSelectedMinutes) },
                    set: { lockManager.setupSelectedMinutes = Int($0) }
                ), in: 5...180, step: 5)
                .accentColor(setupAccent)
            }

            // Strict Mode Toggle
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Strict Lock")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.white)
                    Text("Disables emergency phrase unlock")
                        .font(.system(size: 8.5))
                        .foregroundColor(.gray)
                }
                Spacer()
                Toggle("", isOn: $lockManager.setupStrict)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color.white.opacity(0.05))
            .cornerRadius(8)

            // Clean-Board Auto-Prompt Toggle (shown when configuring normally)
            if !isNudged {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 4) {
                            Image(systemName: "bell.badge.fill")
                                .font(.system(size: 9))
                                .foregroundColor(lockManager.isBreakNudgeEnabled ? .orange : .gray)
                            Text("Break Guard")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(.white)
                        }
                        Text("Prompts to lock & close on clear board")
                            .font(.system(size: 8.5))
                            .foregroundColor(.gray)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { lockManager.isBreakNudgeEnabled },
                        set: { newVal in
                            if newVal != lockManager.isBreakNudgeEnabled {
                                lockManager.toggleBreakNudge(engine: engine)
                            }
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(lockManager.isBreakNudgeEnabled ? Color.orange.opacity(0.10) : Color.white.opacity(0.05))
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(lockManager.isBreakNudgeEnabled ? Color.orange.opacity(0.35) : Color.clear, lineWidth: 0.5)
                )
            }

            // Saved Game Note
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                    .font(.system(size: 9.5))
                Text("Board & score saved safely before locking.")
                    .font(.system(size: 9.5))
                    .foregroundColor(.gray.opacity(0.9))
            }

            // Primary Start Lock Button
            Button(action: {
                if isNudged {
                    lockManager.confirmLockFromNudge(engine: engine)
                    AppDelegate.shared?.hidePanel()
                } else {
                    engine.saveCurrentState()
                    engine.autoPause()
                    engine.showHistory = false
                    lockManager.startLock(
                        durationMinutes: lockManager.setupSelectedMinutes,
                        label: lockManager.setupSessionLabel,
                        strict: lockManager.setupStrict
                    )
                }
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 12))
                    Text(isNudged ? "Lock \(lockManager.setupSelectedMinutes)m & Close App" : "Lock Stacker for \(lockManager.setupSelectedMinutes)m")
                        .font(.system(size: 12.5, weight: .bold))
                }
                .foregroundColor(isNudged ? .black : setupButtonFg)
                .frame(maxWidth: .infinity)
                .frame(height: isNudged ? 38 : 35)
                .background(
                    isNudged
                    ? AnyShapeStyle(LinearGradient(colors: [Color.yellow, Color.orange], startPoint: .leading, endPoint: .trailing))
                    : AnyShapeStyle(activeTheme == .pureClassic ? AnyShapeStyle(Color.yellow) : AnyShapeStyle(spec.accentGradient))
                )
                .cornerRadius(8)
                .shadow(color: isNudged ? Color.orange.opacity(0.45) : (activeTheme == .pureClassic ? .clear : setupAccent.opacity(0.32)), radius: 8, x: 0, y: 2)
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
    }

    private func formatPresetLabel(_ mins: Int) -> String {
        if mins >= 60 {
            let h = mins / 60
            let m = mins % 60
            return m == 0 ? "\(h) hr" : "\(h)h \(m)m"
        }
        return "\(mins) min"
    }

    private func presetSubtitle(_ mins: Int) -> String {
        switch mins {
        case 15: return "Sprint"
        case 25: return "Pomodoro"
        case 45: return "Deep Focus"
        case 60: return "1 Hour"
        case 90: return "Long Block"
        case 120: return "2 Hours"
        default: return "Custom"
        }
    }
}
