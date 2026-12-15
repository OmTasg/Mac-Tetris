import Foundation
import SwiftUI
import Combine

enum ModalSheetTab: String, CaseIterable {
    case leaderboard = "Leaderboard"
    case analytics = "Analytics"
    case customizations = "Themes"
    case focusLock = "Study Lock"
}

enum ThemePreviewSurface: String, CaseIterable {
    case gameplay = "Play"
    case studyLock = "Lock"
    case menu = "Menus"
    case paused = "Pause"
    case gameOver = "Game Over"
}

final class GameEngine: ObservableObject {
    @Published var arena: [[Int]]
    @Published var gridX: Int = 3
    @Published var gridY: Int = 2
    @Published var currentShape: [[Int]] = []
    @Published var currentShapeIndex: Int = 0
    @Published var currentRotation: Int = 0

    @Published var nextShapeIndex: Int = 0
    @Published var score: Int = 0 {
        didSet {
            if score > highscore {
                highscore = score
            }
        }
    }
    @Published var highscore: Int = 0
    @Published var linesCleared: Int = 0
    @Published var formattedRunTime: String = "00:00"
    @Published var isDead: Bool = false
    @Published var isPaused: Bool = false
    @Published var previewingTheme: StackerThemeID? = nil
    @Published var previewSurface: ThemePreviewSurface = .studyLock
    @Published var activeModalTab: ModalSheetTab = .leaderboard
    @Published var showHistory: Bool = false {
        didSet {
            if showHistory {
                endShowcaseModeIfNeeded()
                if !isDead && !isPaused {
                    autoPause()
                }
            } else if StudyLockManager.shared.activeNudgePrompt != nil {
                StudyLockManager.shared.dismissNudgeAsSkip(engine: self)
            }
        }
    }
    @Published private(set) var isStackInDangerZone: Bool = false
    @Published var isSpawning: Bool = false

    // Showcase auto-play controller (kept completely off-UI so the board looks indistinguishable from manual play)
    private(set) var isShowcaseActive: Bool = false
    private(set) var showcaseSpeedMode: ShowcaseSpeedMode = .normal
    private(set) var pieceSpawnCounter: Int = 0
    private let showcaseController = ShowcaseController()

    // Clean-board Break Nudge state tracking
    private var piecesSinceBreakWatch: Int = 0
    private var clearsSinceBreakWatch: Int = 0
    private var peakRowsSinceBreakWatch: Int = 0
    private var breakCooldownTarget: Int = 5
    private var lastClearedCountInMerge: Int = 0

    // Internal un-published time counter to prevent 60Hz SwiftUI invalidations
    var currentRunTime: Double = 0
    private var lastFormattedSecond: Int = -1
    private var totalPlayTimeAccumulator: Double = 0
    private var periodicSaveCounter: Int = 0

    // Discrete gravity & lock timers
    private var gravityCounter: Double = 0
    private var lockTimer: Int = 0
    private var lockResets: Int = 0
    private var totalGroundFrames: Int = 0
    private let maxLockResets: Int = 6
    private let maxTotalGroundFrames: Int = 60 // ~1.0s cap on ground to prevent infinite stalling while giving generous time
    private let standardLockDelay: Int = 22    // ~366ms generous grace period
    private let softDropLockDelay: Int = 10    // ~166ms comfortable lock window when holding Down
    private var isSoftDropping: Bool = false
    var isCurrentlySoftDropping: Bool { isSoftDropping }
    private var spawnDelayTimer: Int = 0
    private let spawnDelayFrames: Int = 0      // 0-frame seamless spawn delay for natural piece emergence
    private var softDropScoreAccumulator: Double = 0

    // Symmetrical, balanced & calibrated movement speeds (~18.5 cells/sec, tuned right between 3 and 4 frames)
    private(set) var isLeftHeld: Bool = false
    private(set) var isRightHeld: Bool = false
    private var isContinuouslyHolding: Bool = false
    private var dasCounter: Double = 0
    private var repeatCounter: Double = 0
    private let dasDelay: Double = 5.0            // ~83ms fast, responsive hold threshold (no laggy freeze)
    private let glideInterval: Double = 3.25      // ~54ms (18.5 cells/sec) - calibrated sweet spot
    private var arrInterval: Double { glideInterval }
    private var softDropSpeed: Double { glideInterval }
    private let normalGravitySpeed: Double = 21.0 // ~350ms per row (matches original DROP_INTERVAL: 350ms)

    private let bag = Bag()
    private var timer: Timer?

    init() {
        self.arena = Array(repeating: Array(repeating: 0, count: GameConfig.columns), count: GameConfig.rows)
        self.highscore = ScoreHistoryManager.shared.highestScore

        if let saved = StateManager.shared.loadState(), !saved.isDead {
            self.arena = saved.arenaMatrix
            self.gridX = saved.gridX
            self.gridY = saved.gridY
            self.currentShapeIndex = saved.currentShapeIndex
            self.currentRotation = saved.currentRotation
            let piece = TetrominoType(rawValue: saved.currentShapeIndex) ?? .t
            self.currentShape = piece.allRotationStates[saved.currentRotation % 4]
            self.nextShapeIndex = saved.nextShapeIndex
            self.bag.setBag(saved.bag)
            self.score = saved.score
            self.highscore = max(saved.highscore, ScoreHistoryManager.shared.highestScore)
            self.linesCleared = saved.linesCleared
            self.currentRunTime = saved.currentRunTime
            self.isDead = false
            self.isPaused = true
            self.pieceSpawnCounter = 1
            updateFormattedRunTime()
            updateDangerZoneStatus()
        } else {
            startNewGame()
        }
    }

    // MARK: - Showcase Auto-Play Mode Lifecycle
    func toggleShowcaseMode() {
        guard !StudyLockManager.shared.isLocked && !showHistory else { return }
        if !isShowcaseActive {
            startShowcaseMode()
        } else {
            switch showcaseSpeedMode {
            case .normal:
                showcaseSpeedMode = .fast
                showcaseController.updateSpeedMode(.fast, engine: self)
            case .fast:
                showcaseSpeedMode = .ludicrous
                showcaseController.updateSpeedMode(.ludicrous, engine: self)
            case .ludicrous:
                endShowcaseModeIfNeeded()
            }
        }
    }

    func stepShowcaseSpeedDown() {
        guard isShowcaseActive, !StudyLockManager.shared.isLocked, !showHistory else { return }
        switch showcaseSpeedMode {
        case .ludicrous:
            showcaseSpeedMode = .fast
            showcaseController.updateSpeedMode(.fast, engine: self)
        case .fast:
            showcaseSpeedMode = .normal
            showcaseController.updateSpeedMode(.normal, engine: self)
        case .normal:
            // Stay at Level 1 without ending Showcase Mode
            break
        }
    }

    private func startShowcaseMode() {
        guard !isShowcaseActive else { return }
        flushActiveTime(persist: true)
        resetHoldInputs()

        showcaseController.captureSnapshot(from: self, bagSnapshot: bag.captureSnapshot())
        showcaseSpeedMode = .normal
        showcaseController.updateSpeedMode(.normal, engine: self)
        totalPlayTimeAccumulator = 0
        periodicSaveCounter = 0
        isShowcaseActive = true

        if isDead {
            startNewShowcaseGame()
        } else {
            isPaused = false
            startLoop()
        }
    }

    func endShowcaseModeIfNeeded() {
        guard isShowcaseActive else { return }
        isShowcaseActive = false
        showcaseSpeedMode = .normal
        stopLoop()
        resetHoldInputs()
        totalPlayTimeAccumulator = 0
        periodicSaveCounter = 0

        if let snap = showcaseController.takeSnapshotAndClear() {
            arena = snap.arena.map { $0 }
            gridX = snap.gridX
            gridY = snap.gridY
            currentShape = snap.currentShape.map { $0 }
            currentShapeIndex = snap.currentShapeIndex
            currentRotation = snap.currentRotation
            nextShapeIndex = snap.nextShapeIndex
            bag.restoreSnapshot(snap.bagSnapshot)
            score = snap.score
            highscore = snap.highscore
            linesCleared = snap.linesCleared
            currentRunTime = snap.currentRunTime
            softDropScoreAccumulator = 0
            gravityCounter = 0
            lockTimer = 0
            lockResets = 0
            totalGroundFrames = 0
            spawnDelayTimer = 0
            isSpawning = false
            isDead = snap.isDead
            isPaused = snap.isDead ? false : true
            pieceSpawnCounter += 1
            updateFormattedRunTime()
            updateDangerZoneStatus()
        }
    }

    func startNewShowcaseGame() {
        guard isShowcaseActive else { return }
        arena = Array(repeating: Array(repeating: 0, count: GameConfig.columns), count: GameConfig.rows)
        score = 0
        linesCleared = 0
        currentRunTime = 0
        updateFormattedRunTime()
        isDead = false
        isPaused = false
        isStackInDangerZone = false
        resetHoldInputs()
        gravityCounter = 0
        lockTimer = 0
        lockResets = 0
        totalGroundFrames = 0
        spawnDelayTimer = 0
        isSpawning = false
        softDropScoreAccumulator = 0
        showcaseController.resetRunState()

        bag.restoreSnapshot(Bag.Snapshot(bag: [], recentPieces: [], piecesSinceLastI: 0))
        currentShapeIndex = bag.grabIndex(inDangerZone: false)
        nextShapeIndex = bag.grabIndex(inDangerZone: false)
        spawnPiece(shapeIndex: currentShapeIndex)
        startLoop()
    }

    func resetHoldInputs() {
        isLeftHeld = false
        isRightHeld = false
        isSoftDropping = false
        isContinuouslyHolding = false
        dasCounter = 0
        repeatCounter = 0
    }

    func updateFormattedRunTime() {
        lastFormattedSecond = Int(currentRunTime)
        formattedRunTime = formatClockTime(currentRunTime)
    }

    func updateDangerZoneStatus() {
        for r in 0...5 {
            if arena[r].contains(where: { $0 > 0 }) {
                isStackInDangerZone = true
                return
            }
        }
        isStackInDangerZone = false
    }

    // Clutch amnesty when close to the top (rows 0...6 or danger zone)
    var isCloseToTop: Bool {
        gridY <= 6 || isStackInDangerZone
    }

    func startNewGame() {
        guard !StudyLockManager.shared.isLocked else { return }
        endShowcaseModeIfNeeded()
        flushActiveTime(persist: true)
        // Archive any active in-progress run before resetting so restarted games still count toward all-time totals
        if !isDead && !isShowcaseActive && (score > 0 || linesCleared > 0) {
            ScoreHistoryManager.shared.recordGameFinished(score: score, lines: linesCleared, duration: currentRunTime)
            StateManager.shared.clearState()
        }
        arena = Array(repeating: Array(repeating: 0, count: GameConfig.columns), count: GameConfig.rows)
        score = 0
        linesCleared = 0
        currentRunTime = 0
        updateFormattedRunTime()
        isDead = false
        isPaused = false
        isSoftDropping = false
        isStackInDangerZone = false
        isLeftHeld = false
        isRightHeld = false
        isContinuouslyHolding = false
        dasCounter = 0
        repeatCounter = 0
        gravityCounter = 0
        lockTimer = 0
        lockResets = 0
        totalGroundFrames = 0
        spawnDelayTimer = 0
        isSpawning = false
        softDropScoreAccumulator = 0

        currentShapeIndex = bag.grabIndex(inDangerZone: isStackInDangerZone)
        nextShapeIndex = bag.grabIndex(inDangerZone: isStackInDangerZone)

        spawnPiece(shapeIndex: currentShapeIndex)
        resetBreakWatch(afterSkip: false)
        saveCurrentState()
        startLoop()
    }

    private func spawnPiece(shapeIndex: Int) {
        guard let pieceType = TetrominoType(rawValue: shapeIndex) else { return }
        pieceSpawnCounter += 1
        currentShapeIndex = shapeIndex
        currentRotation = 0
        currentShape = pieceType.allRotationStates[0]

        switch pieceType {
        case .o:
            gridX = 4
            gridY = 0
        case .i:
            gridX = 3
            gridY = 0
        case .l, .j:
            gridX = 3
            gridY = 0
        default:
            gridX = 3
            gridY = 0
        }

        // Ensure newly spawned piece sits cleanly above any blocks in row 3
        while !canPlace(shape: currentShape, atX: gridX, atY: gridY) && gridY > -3 {
            gridY -= 1
        }

        gravityCounter = 0
        repeatCounter = 0
        lockTimer = 0
        lockResets = 0
        totalGroundFrames = 0

        // When holding a direction across piece placement, maintain continuous glide
        // so the new piece moves at constant soft-drop speed without an extra DAS pause:
        if isLeftHeld || isRightHeld {
            isContinuouslyHolding = true
        } else {
            isContinuouslyHolding = false
            dasCounter = 0
        }
    }

    func startLoop() {
        guard !isPaused && !isDead else { return }
        if timer != nil { return }
        let t = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        t.tolerance = 0
        RunLoop.main.add(t, forMode: .common)
        self.timer = t
    }

    func stopLoop() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Game Loop (60 FPS)
    func tick() {
        guard !isPaused && !isDead else { return }

        // ONLY counts when actively playing the game
        let delta = 1.0 / 60.0
        currentRunTime += delta

        // Only notify SwiftUI once per second when formatted string changes (avoids 60Hz invalidation storms)
        let currentSec = Int(currentRunTime)
        if currentSec != lastFormattedSecond {
            lastFormattedSecond = currentSec
            formattedRunTime = formatClockTime(currentRunTime)
        }

        if !isShowcaseActive {
            totalPlayTimeAccumulator += delta
            if totalPlayTimeAccumulator >= 1.0 {
                ScoreHistoryManager.shared.addPlayTime(totalPlayTimeAccumulator, persistImmediately: false)
                totalPlayTimeAccumulator = 0
            }
            if isStackInDangerZone {
                ScoreHistoryManager.shared.addDangerZoneTime(delta)
            }

            // Periodic disk save every 30 seconds of continuous play to avoid SSD wear
            periodicSaveCounter += 1
            if periodicSaveCounter >= 1800 {
                periodicSaveCounter = 0
                ScoreHistoryManager.shared.save()
            }
        }

        // Spawn delay between pieces (0 by default for instant, seamless emergence)
        if spawnDelayTimer > 0 {
            spawnDelayTimer -= 1
            if spawnDelayTimer == 0 {
                isSpawning = false
                spawnPiece(shapeIndex: currentShapeIndex)
            }
            return
        }

        if isShowcaseActive {
            showcaseController.beforePhysicsTick(engine: self)
        }
        defer {
            if isShowcaseActive {
                showcaseController.afterPhysicsTick(engine: self)
            }
        }

        // 1. Smooth horizontal movement when holding keys
        handleHolding()

        // 2. Discrete Gravity & Fall
        let canFall = canPlace(shape: currentShape, atX: gridX, atY: gridY + 1)

        if canFall {
            lockTimer = 0
            totalGroundFrames = 0
            gravityCounter += 1.0
            let dropInterval = isSoftDropping ? softDropSpeed : normalGravitySpeed

            if gravityCounter >= dropInterval {
                gravityCounter -= dropInterval
                gridY += 1
                if isSoftDropping {
                    // +20% boost to soft drop (1.2 pts per row, integer-aligned via accumulator)
                    softDropScoreAccumulator += 1.2
                    let whole = Int(softDropScoreAccumulator)
                    if whole > 0 {
                        score += whole
                        softDropScoreAccumulator -= Double(whole)
                    }
                    if !isShowcaseActive {
                        ScoreHistoryManager.shared.recordSoftDrop()
                    }
                }
                // If piece just landed and completes a line, clear instantly with zero pause!
                if checkInstantLineClearOnRest() {
                    return
                }
            }
        } else {
            // Block resting on floor or on top of another block
            // Instant line clear check: no pause when completing lines!
            if checkInstantLineClearOnRest() {
                return
            }

            lockTimer += 1
            totalGroundFrames += 1

            // Dynamic amnesty when close to the top: gives players more time and resets to react
            let threshold: Int
            if isSoftDropping {
                threshold = isCloseToTop ? (softDropLockDelay + 6) : softDropLockDelay
            } else {
                threshold = isCloseToTop ? (standardLockDelay + 10) : standardLockDelay // ~533ms near ceiling vs 366ms lower
            }

            let maxGround = isCloseToTop ? 85 : maxTotalGroundFrames // ~1.42s total near ceiling vs 1.0s lower
            if lockTimer >= threshold || totalGroundFrames >= maxGround {
                lockPiece()
            }
        }
    }

    // MARK: - Line Completion Pre-Check & Instant Clear
    func wouldCompleteAnyLine() -> Bool {
        for r in 0..<currentShape.count {
            let boardRow = gridY + r
            guard boardRow >= 0 && boardRow < GameConfig.rows else { continue }
            guard currentShape[r].contains(where: { $0 != 0 }) else { continue }

            var rowComplete = true
            for c in 0..<GameConfig.columns {
                if arena[boardRow][c] > 0 {
                    continue
                }
                let pieceCol = c - gridX
                if pieceCol >= 0 && pieceCol < currentShape[r].count && currentShape[r][pieceCol] != 0 {
                    continue
                }
                rowComplete = false
                break
            }
            if rowComplete {
                return true
            }
        }
        return false
    }

    @discardableResult
    func checkInstantLineClearOnRest() -> Bool {
        guard !isDead && !isPaused && !isSpawning else { return false }
        if !canPlace(shape: currentShape, atX: gridX, atY: gridY + 1) {
            if wouldCompleteAnyLine() {
                lockPiece()
                return true
            }
        }
        return false
    }

    private func lockPiece() {
        guard !isDead && !isPaused else { return }
        lastClearedCountInMerge = 0
        mergeCurrentPiece()
        if !isDead {
            score += 12 // +20% boost to placement landing score (was 10)
        }
        lockTimer = 0
        totalGroundFrames = 0
        gravityCounter = 0
        lockResets = 0
        if !isDead {
            evaluateBreakNudgeAfterLock(clearedLines: lastClearedCountInMerge)
        }
    }

    // MARK: - Clean-Board Break Nudge Detection
    func resetBreakWatch(afterSkip: Bool) {
        let cleanliness = currentArenaCleanliness()
        piecesSinceBreakWatch = 0
        clearsSinceBreakWatch = 0
        peakRowsSinceBreakWatch = cleanliness.rowHeight
        if afterSkip {
            // Progressively stricter re-check cadence after skipping a break
            breakCooldownTarget = StudyLockManager.shared.sessionNudgeSkips >= 2 ? 3 : 4
        } else {
            // Wait until active clearing brings stack down near the bottom
            breakCooldownTarget = cleanliness.rowHeight >= 4 ? 3 : 5
        }
    }

    func currentArenaCleanliness() -> (occupiedCells: Int, rowHeight: Int, holes: Int) {
        var cells = 0
        var topRow = GameConfig.rows
        for r in 0..<GameConfig.rows {
            var rowHasBlock = false
            for c in 0..<GameConfig.columns where arena[r][c] > 0 {
                cells += 1
                rowHasBlock = true
            }
            if rowHasBlock && topRow == GameConfig.rows {
                topRow = r
            }
        }
        let rowHeight = GameConfig.rows - topRow
        var holes = 0
        if topRow < GameConfig.rows {
            for c in 0..<GameConfig.columns {
                var seenBlock = false
                for r in topRow..<GameConfig.rows {
                    if arena[r][c] > 0 {
                        seenBlock = true
                    } else if seenBlock {
                        holes += 1
                    }
                }
            }
        }
        return (cells, rowHeight, holes)
    }

    private func evaluateBreakNudgeAfterLock(clearedLines: Int) {
        guard !isShowcaseActive,
              !isDead,
              !StudyLockManager.shared.isLocked,
              StudyLockManager.shared.isBreakNudgeEnabled else {
            return
        }

        let clean = currentArenaCleanliness()
        piecesSinceBreakWatch += 1
        clearsSinceBreakWatch += clearedLines
        peakRowsSinceBreakWatch = max(peakRowsSinceBreakWatch, clean.rowHeight)

        // Strict near-empty triggers: only fire when board is completely cleared or practically nothing remains at the bottom
        let isPerfectClear = (clean.occupiedCells == 0 && clearedLines > 0 && piecesSinceBreakWatch >= 2)
        let isBottomRowClear = (clearedLines > 0 && clean.occupiedCells <= 8 && clean.rowHeight <= 1 && clean.holes == 0 && piecesSinceBreakWatch >= max(2, breakCooldownTarget - 1))
        let isAlmostNothingLeft = (clean.occupiedCells <= 5 && clean.rowHeight <= 2 && clean.holes == 0 && clearsSinceBreakWatch > 0 && piecesSinceBreakWatch >= breakCooldownTarget)

        guard isPerfectClear || isBottomRowClear || isAlmostNothingLeft else {
            return
        }

        let prompt = StudyLockManager.shared.makeNudgePrompt(
            remainingBlocks: clean.occupiedCells,
            rowHeight: clean.rowHeight,
            linesJustCleared: clearedLines,
            boardScore: score
        )
        StudyLockManager.shared.activeNudgePrompt = prompt
        activeModalTab = .focusLock
        showHistory = true
        NSSound(named: "Tink")?.play()
    }

    private func flushActiveTime(persist: Bool = false) {
        guard !isShowcaseActive else { return }
        if totalPlayTimeAccumulator > 0 {
            ScoreHistoryManager.shared.addPlayTime(totalPlayTimeAccumulator, persistImmediately: persist)
            totalPlayTimeAccumulator = 0
        } else if persist {
            ScoreHistoryManager.shared.save()
        }
    }

    // Reset lock delay on successful movement or rotation (with extra amnesty near the top)
    private func onPieceMovedOrRotated() {
        if !canPlace(shape: currentShape, atX: gridX, atY: gridY + 1) {
            let maxResets = isCloseToTop ? 10 : maxLockResets // 10 resets near ceiling vs 6 lower
            let maxGround = isCloseToTop ? 85 : maxTotalGroundFrames
            if lockResets < maxResets && totalGroundFrames < maxGround {
                lockTimer = 0
                lockResets += 1
            }
        }
    }

    // MARK: - Key Holding (Constant Lateral Movement Matching Down Speed)
    private func handleHolding() {
        guard (isLeftHeld && !isRightHeld) || (isRightHeld && !isLeftHeld) else {
            dasCounter = 0
            repeatCounter = 0
            isContinuouslyHolding = false
            return
        }

        if isContinuouslyHolding {
            // Continuous glide mode: move every arrInterval frames (matches soft-drop rate)
            repeatCounter += 1.0
            if repeatCounter >= arrInterval {
                repeatCounter -= arrInterval
                if isLeftHeld {
                    moveLeft()
                } else {
                    moveRight()
                }
            }
        } else {
            // Initial press threshold (DAS delay): prevents tap from accidentally repeating
            dasCounter += 1.0
            if dasCounter >= dasDelay {
                isContinuouslyHolding = true
                repeatCounter = 0
                if isLeftHeld {
                    moveLeft()
                } else {
                    moveRight()
                }
            }
        }
    }

    func setLeftHeld(_ held: Bool) {
        if held {
            resumeIfPaused()
            if !isLeftHeld {
                moveLeft()
                dasCounter = 0
                repeatCounter = 0
                isContinuouslyHolding = false
            }
        } else {
            dasCounter = 0
            repeatCounter = 0
            isContinuouslyHolding = false
        }
        isLeftHeld = held
    }

    func setRightHeld(_ held: Bool) {
        if held {
            resumeIfPaused()
            if !isRightHeld {
                moveRight()
                dasCounter = 0
                repeatCounter = 0
                isContinuouslyHolding = false
            }
        } else {
            dasCounter = 0
            repeatCounter = 0
            isContinuouslyHolding = false
        }
        isRightHeld = held
    }

    func moveLeft() {
        resumeIfPaused()
        guard !isDead && !isPaused && !isSpawning else { return }
        if canPlace(shape: currentShape, atX: gridX - 1, atY: gridY) {
            gridX -= 1
            onPieceMovedOrRotated()
            checkInstantLineClearOnRest()
        }
    }

    func moveRight() {
        resumeIfPaused()
        guard !isDead && !isPaused && !isSpawning else { return }
        if canPlace(shape: currentShape, atX: gridX + 1, atY: gridY) {
            gridX += 1
            onPieceMovedOrRotated()
            checkInstantLineClearOnRest()
        }
    }

    func setSoftDropping(_ active: Bool) {
        if active {
            resumeIfPaused()
            if !isSoftDropping {
                gravityCounter = 0
            }
        }
        isSoftDropping = active
    }

    // MARK: - Hard Drop (Spacebar)
    func hardDrop() {
        guard !isDead && !isPaused && !isSpawning else { return }

        var targetY = gridY
        while canPlace(shape: currentShape, atX: gridX, atY: targetY + 1) {
            targetY += 1
        }

        let rowsDropped = targetY - gridY
        if rowsDropped > 0 {
            // +20% boost to hard drop score (was rowsDropped * 2)
            score += Int(round(Double(rowsDropped) * 2.4))
        }
        if !isShowcaseActive {
            ScoreHistoryManager.shared.recordHardDrop(rows: rowsDropped)
        }

        gridY = targetY
        lockPiece()
    }

    // MARK: - Linear Rotation with Wall Kicks & Collision Protection
    func rotate(dir: Int = 1) {
        resumeIfPaused()
        guard !isDead && !isPaused && !isSpawning else { return }
        guard let piece = TetrominoType(rawValue: currentShapeIndex) else { return }

        // O-piece does not rotate
        if piece == .o { return }

        let nextRot = (currentRotation + dir + 4) % 4
        let testShape = piece.allRotationStates[nextRot]

        let lateralFirst = dir > 0 ? -1 : 1
        let lateralSecond = -lateralFirst

        // Strict horizontal kicks at current row (dy = 0):
        // 1. In place: (0, 0)
        // 2. 1-cell nudge in rotation direction: (lateralFirst, 0)
        // 3. 1-cell nudge in opposite direction: (lateralSecond, 0)
        var kicks: [(dx: Int, dy: Int)] = [
            (0, 0),
            (lateralFirst, 0),
            (lateralSecond, 0)
        ]

        // For the 4x4 I-piece only, allow 2-column wall kicks against outer board walls
        if piece == .i {
            kicks.append((lateralFirst * 2, 0))
            kicks.append((lateralSecond * 2, 0))
        }

        // Check horizontal candidates at the exact same row (gridY)
        for kick in kicks {
            let testX = gridX + kick.dx
            let testY = gridY + kick.dy
            if canPlace(shape: testShape, atX: testX, atY: testY) {
                gridX = testX
                gridY = testY
                currentRotation = nextRot
                currentShape = testShape
                onPieceMovedOrRotated()
                checkInstantLineClearOnRest()
                return
            }
        }

        // Only if the piece is colliding strictly with the empty bottom floor of the arena (row >= GameConfig.rows)
        // and NOT with any settled arena blocks, allow a single 1-row upward floor clearance (0, -1).
        // If it collides with ANY settled block, it is smashed against another piece and CANNOT rotate without free space.
        if isCollidingOnlyWithArenaFloor(shape: testShape, atX: gridX, atY: gridY) {
            if canPlace(shape: testShape, atX: gridX, atY: gridY - 1) {
                gridY -= 1
                currentRotation = nextRot
                currentShape = testShape
                onPieceMovedOrRotated()
                checkInstantLineClearOnRest()
                return
            }
        }
    }

    private func isCollidingOnlyWithArenaFloor(shape: [[Int]], atX testX: Int, atY testY: Int) -> Bool {
        var hitFloor = false
        for r in 0..<shape.count {
            for c in 0..<shape[r].count {
                if shape[r][c] != 0 {
                    let col = testX + c
                    let row = testY + r
                    if col < 0 || col >= GameConfig.columns {
                        return false // out of bounds laterally
                    }
                    if row >= 0 && row < GameConfig.rows && arena[row][col] != 0 {
                        return false // colliding with a settled block! Not allowed to kick up!
                    }
                    if row >= GameConfig.rows {
                        hitFloor = true
                    }
                }
            }
        }
        return hitFloor
    }

    // MARK: - Pause Controls
    func togglePause() {
        if isShowcaseActive {
            endShowcaseModeIfNeeded()
            return
        }
        guard !isDead else { return }
        flushActiveTime(persist: true)
        isPaused.toggle()
        if isPaused {
            stopLoop()
            saveCurrentState()
        } else {
            startLoop()
        }
    }

    func autoPause() {
        endShowcaseModeIfNeeded()
        isLeftHeld = false
        isRightHeld = false
        isSoftDropping = false
        isContinuouslyHolding = false
        dasCounter = 0
        repeatCounter = 0
        if !isDead && !isPaused {
            flushActiveTime(persist: true)
            isPaused = true
            stopLoop()
            saveCurrentState()
        }
    }

    func resumeIfPaused() {
        if isPaused && !isDead && !showHistory && !StudyLockManager.shared.isLocked {
            unpause()
        }
    }

    func unpause() {
        guard !isDead && isPaused && !showHistory && !StudyLockManager.shared.isLocked else { return }
        flushActiveTime(persist: true)
        isPaused = false
        startLoop()
    }

    // MARK: - Discrete Collision & Boundary Check
    func canPlace(shape: [[Int]], atX testX: Int, atY testY: Int) -> Bool {
        for r in 0..<shape.count {
            for c in 0..<shape[r].count {
                if shape[r][c] != 0 {
                    let col = testX + c
                    let row = testY + r

                    if col < 0 || col >= GameConfig.columns {
                        return false
                    }
                    if row >= GameConfig.rows {
                        return false
                    }
                    if row >= 0 && arena[row][col] != 0 {
                        return false
                    }
                }
            }
        }
        return true
    }

    // MARK: - Merging & Immediate Line Clearing
    private func mergeCurrentPiece() {
        guard let pieceType = TetrominoType(rawValue: currentShapeIndex) else { return }
        let colorIdx = pieceType.colorIndex

        for r in 0..<currentShape.count {
            for c in 0..<currentShape[r].count {
                if currentShape[r][c] != 0 {
                    let boardRow = gridY + r
                    let boardCol = gridX + c

                    if boardRow >= 0 && boardRow < GameConfig.rows && boardCol >= 0 && boardCol < GameConfig.columns {
                        arena[boardRow][boardCol] = colorIdx
                    }
                }
            }
        }

        if !isShowcaseActive {
            ScoreHistoryManager.shared.recordPiecePlaced(shapeIndex: currentShapeIndex)
        }

        // 1. Immediately clear completed lines FIRST so clutch clears pull blocks downward
        var cleared = 0
        var lineClearScore = 0.0

        for r in 0..<GameConfig.rows {
            if arena[r].allSatisfy({ $0 > 0 }) {
                arena.remove(at: r)
                arena.insert(Array(repeating: 0, count: GameConfig.columns), at: 0)

                // +20% boost to line clear score formula (was 75.0 base -> now 90.0 base)
                lineClearScore = (lineClearScore * 1.5) + 90.0
                cleared += 1
                linesCleared += 1
            }
        }

        if cleared > 0 {
            lastClearedCountInMerge = cleared
            score += Int(round(lineClearScore))
            if !isShowcaseActive {
                ScoreHistoryManager.shared.recordLineClears(count: cleared)
            }
        }

        // 2. Check death condition: ONLY end game if settled blocks remain strictly ABOVE the red line (rows 0..<3)
        var hitCeiling = false
        for r in 0..<GameConfig.deathLimitRow {
            if arena[r].contains(where: { $0 > 0 }) {
                hitCeiling = true
                break
            }
        }

        if hitCeiling {
            die()
            return
        }

        updateDangerZoneStatus()

        currentShapeIndex = nextShapeIndex
        nextShapeIndex = bag.grabIndex(inDangerZone: isStackInDangerZone)
        spawnPiece(shapeIndex: currentShapeIndex)
        isSpawning = false
        spawnDelayTimer = 0

        if !isShowcaseActive {
            saveCurrentState()
        }
    }

    private func die() {
        isDead = true
        stopLoop()
        if !isShowcaseActive {
            flushActiveTime(persist: true)
            ScoreHistoryManager.shared.recordGameFinished(score: score, lines: linesCleared, duration: currentRunTime)
            StateManager.shared.clearState()
        }
    }

    // MARK: - State Persistence
    func saveCurrentState() {
        guard !isDead && !isShowcaseActive else { return }
        flushActiveTime(persist: true)
        let state = SavedGameState(
            arenaMatrix: arena,
            gridX: gridX,
            gridY: gridY,
            currentShapeIndex: currentShapeIndex,
            currentRotation: currentRotation,
            nextShapeIndex: nextShapeIndex,
            bag: bag.getRemainingBag(),
            score: score,
            highscore: highscore,
            linesCleared: linesCleared,
            currentRunTime: currentRunTime,
            isDead: isDead,
            isPaused: isPaused
        )
        StateManager.shared.saveState(state)
    }

    // MARK: - Colors & Helpers
    var currentColor: Color {
        TetrominoType(rawValue: currentShapeIndex)?.color ?? .white
    }

    var nextColor: Color {
        TetrominoType(rawValue: nextShapeIndex)?.color ?? .white
    }

    var nextShapeMatrix: [[Int]] {
        TetrominoType(rawValue: nextShapeIndex)?.defaultMatrix ?? []
    }
}
