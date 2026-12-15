import Foundation

enum ShowcaseSpeedMode: Int, CaseIterable {
    case normal = 1     // Level 1: Natural human pace (~1.5 PPS)
    case fast = 2       // Level 2: Brisk pro pace (~5 PPS)
    case ludicrous = 3  // Level 3: Absurdly fast (1 full piece per frame / 60 PPS)
}

struct HumanSnapshot {
    let arena: [[Int]]
    let gridX: Int
    let gridY: Int
    let currentShape: [[Int]]
    let currentShapeIndex: Int
    let currentRotation: Int
    let nextShapeIndex: Int
    let bagSnapshot: Bag.Snapshot
    let score: Int
    let highscore: Int
    let linesCleared: Int
    let currentRunTime: Double
    let isDead: Bool
    let isPaused: Bool
}

final class ShowcaseController {
    private enum DropStyle {
        case confidentSlam(confirmDelay: Int)
        case softDropCheckThenSlam(stopRow: Int, postCheckPause: Int, allowDiagonalStart: Bool)
        case fullSoftDrop
    }

    private struct PiecePlan {
        let spawnID: Int
        let placement: BotPlacement
        let targetMatrix: [[Int]]

        var frameCount: Int = 0

        // Direct movement / rotation schedule
        var rotQueue: [Int]
        var nextRotFrame: Int
        var rotDone: Bool

        var aimX: Int
        var hasOvershoot: Bool
        var finalTargetX: Int
        var overshootPauseFrames: Int = 0

        let lateralStartFrame: Int
        let useHoldForLateral: Bool
        let tapIntervalFrames: Int
        var nextLateralFrame: Int
        var lateralStarted: Bool = false
        var lateralDone: Bool = false

        // Drop finish state
        let dropStyle: DropStyle
        var alignedFrame: Int?
        var waitingPostCheckPause: Int = 0
        var softDropCheckDone: Bool = false

        // Tuck / Overhang state
        var waypointIndex: Int = 0
        var nextTuckActionFrame: Int = 0
    }

    private(set) var snapshot: HumanSnapshot?
    var speedMode: ShowcaseSpeedMode = .normal
    private var activePlan: PiecePlan?
    private var lastMoveDir: Int = 0
    private var flowStreak: Int = 0

    func captureSnapshot(from engine: GameEngine, bagSnapshot: Bag.Snapshot) {
        snapshot = HumanSnapshot(
            arena: engine.arena.map { $0 },
            gridX: engine.gridX,
            gridY: engine.gridY,
            currentShape: engine.currentShape.map { $0 },
            currentShapeIndex: engine.currentShapeIndex,
            currentRotation: engine.currentRotation,
            nextShapeIndex: engine.nextShapeIndex,
            bagSnapshot: bagSnapshot,
            score: engine.score,
            highscore: engine.highscore,
            linesCleared: engine.linesCleared,
            currentRunTime: engine.currentRunTime,
            isDead: engine.isDead,
            isPaused: engine.isPaused
        )
        resetRunState()
    }

    func takeSnapshotAndClear() -> HumanSnapshot? {
        let captured = snapshot
        snapshot = nil
        resetRunState()
        return captured
    }

    func resetRunState() {
        activePlan = nil
        lastMoveDir = 0
        flowStreak = 0
    }

    func updateSpeedMode(_ mode: ShowcaseSpeedMode, engine: GameEngine) {
        speedMode = mode
        activePlan = nil
        engine.resetHoldInputs()
    }

    func beforePhysicsTick(engine: GameEngine) {
        guard !engine.isDead && !engine.isPaused && !engine.isSpawning else { return }

        if speedMode == .ludicrous {
            stepLudicrous(engine: engine)
            return
        }

        // If a brand-new piece spawned (or plan invalidated), plan cleanly from live coordinates
        if activePlan == nil || activePlan?.spawnID != engine.pieceSpawnCounter {
            engine.resetHoldInputs()
            activePlan = buildPlan(for: engine)
        }

        guard var plan = activePlan else { return }
        plan.frameCount += 1
        let startSpawnID = plan.spawnID

        if plan.placement.isDirect {
            stepDirectPlan(&plan, engine: engine)
        } else {
            stepTuckPlan(&plan, engine: engine)
        }

        // Only store updated plan if piece didn't lock during this tick's action
        if engine.pieceSpawnCounter == startSpawnID {
            activePlan = plan
        } else {
            engine.resetHoldInputs()
            activePlan = nil
        }
    }

    func afterPhysicsTick(engine: GameEngine) {
        // Piece locked/cleared during handleHolding or gravity -> stop any held keys immediately
        guard let plan = activePlan, plan.spawnID == engine.pieceSpawnCounter else {
            engine.resetHoldInputs()
            activePlan = nil
            return
        }

        if plan.placement.isDirect {
            // Stop lateral hold the instant we reach aimX so we never slip a frame too far
            if (engine.isLeftHeld || engine.isRightHeld) && engine.gridX == plan.aimX {
                engine.setLeftHeld(false)
                engine.setRightHeld(false)
            }

            // Stop visual-check soft drop cleanly once reaching target check row
            if case .softDropCheckThenSlam(let stopRow, let postPause, _) = plan.dropStyle,
               !plan.softDropCheckDone,
               engine.isCurrentlySoftDropping,
               engine.gridY >= stopRow {
                engine.setSoftDropping(false)
                var updated = plan
                updated.softDropCheckDone = true
                updated.waitingPostCheckPause = updated.frameCount + postPause
                activePlan = updated
            }
        } else {
            // For tuck paths, stop soft drop cleanly on arrival at the next maneuver row
            if engine.isCurrentlySoftDropping,
               plan.waypointIndex < plan.placement.waypoints.count {
                let wp = plan.placement.waypoints[plan.waypointIndex]
                if wp.action != .down && engine.gridY >= wp.preY {
                    engine.setSoftDropping(false)
                    var updated = plan
                    updated.nextTuckActionFrame = max(updated.nextTuckActionFrame, updated.frameCount + Int.random(in: 1...3))
                    activePlan = updated
                }
            }
        }
    }

    private func stepLudicrous(engine: GameEngine) {
        engine.resetHoldInputs()
        activePlan = nil
        let startSpawnID = engine.pieceSpawnCounter

        guard let placement = BotSolver.findBestMove(
            arena: engine.arena,
            pieceIndex: engine.currentShapeIndex,
            gridX: engine.gridX,
            gridY: engine.gridY,
            rotation: engine.currentRotation,
            nextPieceIndex: engine.nextShapeIndex
        ), let piece = TetrominoType(rawValue: engine.currentShapeIndex) else {
            return
        }

        if placement.isDirect {
            let rotSeq = buildRotationSequence(
                piece: piece,
                currentRot: ((engine.currentRotation % 4) + 4) % 4,
                targetRot: placement.targetRot
            )
            for dir in rotSeq {
                engine.rotate(dir: dir)
                if engine.pieceSpawnCounter != startSpawnID { return }
            }

            for _ in 0..<10 {
                if engine.gridX == placement.targetX { break }
                let prevX = engine.gridX
                if placement.targetX < engine.gridX {
                    engine.moveLeft()
                } else {
                    engine.moveRight()
                }
                if engine.pieceSpawnCounter != startSpawnID { return }
                if engine.gridX == prevX { break }
            }

            if engine.pieceSpawnCounter == startSpawnID {
                engine.hardDrop()
            }
        } else {
            for wp in placement.waypoints {
                switch wp.action {
                case .down:
                    if engine.canPlace(shape: engine.currentShape, atX: engine.gridX, atY: engine.gridY + 1) {
                        engine.gridY += 1
                        if engine.checkInstantLineClearOnRest() { return }
                    }
                case .left:
                    engine.moveLeft()
                case .right:
                    engine.moveRight()
                case .rotCW:
                    engine.rotate(dir: 1)
                case .rotCCW:
                    engine.rotate(dir: -1)
                case .none:
                    break
                }
                if engine.pieceSpawnCounter != startSpawnID { return }
            }
            if engine.pieceSpawnCounter == startSpawnID {
                engine.hardDrop()
            }
        }
    }

    // MARK: - Plan Construction
    private func buildPlan(for engine: GameEngine) -> PiecePlan? {
        guard let placement = BotSolver.findBestMove(
            arena: engine.arena,
            pieceIndex: engine.currentShapeIndex,
            gridX: engine.gridX,
            gridY: engine.gridY,
            rotation: engine.currentRotation,
            nextPieceIndex: engine.nextShapeIndex
        ) else {
            return nil
        }

        guard let piece = TetrominoType(rawValue: engine.currentShapeIndex) else { return nil }
        let targetMatrix = piece.allRotationStates[placement.targetRot % 4]
        let isFast = (speedMode == .fast)

        // Rhythm modulation: alternating brisk flow bursts vs measured human pacing
        if flowStreak <= 0 {
            if Double.random(in: 0...1) < 0.45 {
                flowStreak = Int.random(in: 3...7)
            }
        } else {
            flowStreak -= 1
        }

        // Compute minimal human-natural rotation taps
        let rotQueue = buildRotationSequence(
            piece: piece,
            currentRot: ((engine.currentRotation % 4) + 4) % 4,
            targetRot: placement.targetRot
        )

        // Optional harmless 1-cell overshoot & correction (Level 1 only)
        var aimX = placement.targetX
        var hasOvershoot = false
        let initialDX = placement.targetX - engine.gridX
        let dropDist = placement.targetY - engine.gridY
        if !isFast,
           placement.isDirect,
           abs(initialDX) >= 3,
           dropDist >= 8,
           !engine.isStackInDangerZone,
           Double.random(in: 0...1) < 0.065 {
            let stepDir = initialDX > 0 ? 1 : -1
            let candidateOvershoot = placement.targetX + stepDir
            if engine.canPlace(shape: targetMatrix, atX: candidateOvershoot, atY: engine.gridY),
               engine.canPlace(shape: targetMatrix, atX: candidateOvershoot, atY: engine.gridY + 4) {
                aimX = candidateOvershoot
                hasOvershoot = true
            }
        }

        let absDX = abs(aimX - engine.gridX)
        let rotCount = rotQueue.count

        // Reaction latency (Level 1 realistic human vs Level 2 snappy pro)
        var reaction: Int
        if isFast {
            reaction = (absDX <= 1 && rotCount <= 1) ? Int.random(in: 1...2) : Int.random(in: 2...4)
        } else {
            if absDX <= 1 && rotCount <= 1 {
                reaction = Int.random(in: 9...14)
            } else if rotCount == 2 || absDX >= 4 {
                reaction = Int.random(in: 14...21)
            } else {
                reaction = Int.random(in: 12...17)
            }

            if flowStreak > 0 {
                reaction = max(7, reaction - Int.random(in: 2...3))
            }
            if absDX >= 2 && initialDX != 0 && ((initialDX > 0 ? 1 : -1) == lastMoveDir) && Double.random(in: 0...1) < 0.35 {
                reaction = max(7, reaction - Int.random(in: 1...2))
            }
            if dropDist >= 7 && placement.safeAtNextRow && Double.random(in: 0...1) < 0.14 {
                reaction += Int.random(in: 6...13)
            }
            if !placement.safeAtNextRow {
                reaction = min(reaction, 7)
            }
            if dropDist <= 4 {
                reaction = min(reaction, 5)
            }
        }

        // Remember lateral direction bias
        if initialDX != 0 {
            lastMoveDir = initialDX > 0 ? 1 : -1
        }

        // Choose tap vs hold for lateral distance
        let useHold: Bool
        if isFast {
            useHold = absDX >= 2
        } else if absDX >= 3 {
            useHold = true
        } else if absDX == 2 {
            useHold = Double.random(in: 0...1) < 0.35
        } else {
            useHold = false
        }

        // Check if current rotation collides at aimX so we rotate BEFORE sliding if needed
        let currentShapeFitsTargetX = engine.canPlace(shape: engine.currentShape, atX: aimX, atY: engine.gridY)
        let mustRotateBeforeSlide = !rotQueue.isEmpty && !currentShapeFitsTargetX

        let lateralStart: Int
        let firstRotFrame: Int
        if isFast {
            firstRotFrame = reaction
            lateralStart = mustRotateBeforeSlide ? reaction + (rotCount == 2 ? 3 : 2) : reaction
        } else if mustRotateBeforeSlide {
            firstRotFrame = reaction
            lateralStart = reaction + (rotCount == 2 ? Int.random(in: 9...12) : Int.random(in: 3...6))
        } else {
            let offset = rotCount > 0 ? Int.random(in: -2...4) : 0
            lateralStart = reaction + (offset < 0 ? 2 : 0)
            firstRotFrame = max(5, lateralStart + offset)
        }

        // Drop finish profile
        let dropStyle: DropStyle
        if isFast {
            dropStyle = .confidentSlam(confirmDelay: Int.random(in: 1...2))
        } else if dropDist <= 4 {
            dropStyle = .fullSoftDrop
        } else if dropDist <= 7 {
            let roll = Double.random(in: 0...1)
            if roll < 0.40 {
                dropStyle = .confidentSlam(confirmDelay: Int.random(in: 5...9))
            } else if roll < 0.80 {
                let stopRow = min(placement.targetY - 2, engine.gridY + Int.random(in: 2...4))
                let diag = placement.safeAtNextRow && absDX >= 1 && Double.random(in: 0...1) < 0.30
                dropStyle = .softDropCheckThenSlam(stopRow: stopRow, postCheckPause: Int.random(in: 3...6), allowDiagonalStart: diag)
            } else {
                dropStyle = .fullSoftDrop
            }
        } else {
            let roll = Double.random(in: 0...1)
            if roll < 0.48 {
                var confirm = (absDX == 0 && rotCount == 0) ? Int.random(in: 5...9) : Int.random(in: 6...11)
                if Double.random(in: 0...1) < 0.15 {
                    confirm += Int.random(in: 4...7)
                }
                dropStyle = .confidentSlam(confirmDelay: confirm)
            } else {
                let checkRows = min(dropDist - 2, Int.random(in: 4...9))
                let stopRow = min(placement.targetY - 2, engine.gridY + checkRows)
                let diag = placement.safeAtNextRow && absDX >= 1 && Double.random(in: 0...1) < 0.30
                dropStyle = .softDropCheckThenSlam(stopRow: stopRow, postCheckPause: Int.random(in: 3...7), allowDiagonalStart: diag)
            }
        }

        return PiecePlan(
            spawnID: engine.pieceSpawnCounter,
            placement: placement,
            targetMatrix: targetMatrix,
            rotQueue: rotQueue,
            nextRotFrame: firstRotFrame,
            rotDone: rotQueue.isEmpty,
            aimX: aimX,
            hasOvershoot: hasOvershoot,
            finalTargetX: placement.targetX,
            lateralStartFrame: lateralStart,
            useHoldForLateral: useHold,
            tapIntervalFrames: isFast ? 2 : Int.random(in: 7...11),
            nextLateralFrame: lateralStart,
            lateralDone: absDX == 0,
            dropStyle: dropStyle,
            nextTuckActionFrame: reaction
        )
    }

    private func buildRotationSequence(piece: TetrominoType, currentRot: Int, targetRot: Int) -> [Int] {
        if piece == .o { return [] }
        if piece == .s || piece == .z {
            if (currentRot % 2) == (targetRot % 2) { return [] }
            return Double.random(in: 0...1) < 0.78 ? [1] : [-1]
        }
        let diff = (targetRot - currentRot + 4) % 4
        switch diff {
        case 1: return [1]
        case 3: return [-1]
        case 2: return Double.random(in: 0...1) < 0.85 ? [1, 1] : [-1, -1]
        default: return []
        }
    }

    // MARK: - Direct Execution
    private func stepDirectPlan(_ plan: inout PiecePlan, engine: GameEngine) {
        let f = plan.frameCount
        let fTargetX = plan.finalTargetX

        // If gravity pushed us past expected landing or blocked the placement, re-solve cleanly
        if engine.gridY > plan.placement.targetY {
            engine.resetHoldInputs()
            activePlan = nil
            return
        }

        // 1. Scheduled Rotations (overlapped with lateral movement)
        if !plan.rotDone && f >= plan.nextRotFrame {
            if isRotationMatched(engine: engine, targetRot: plan.placement.targetRot, targetMatrix: plan.targetMatrix) {
                plan.rotQueue.removeAll()
                plan.rotDone = true
            } else if let dir = plan.rotQueue.first {
                plan.rotQueue.removeFirst()
                let beforeX = engine.gridX
                engine.rotate(dir: dir)
                if engine.pieceSpawnCounter != plan.spawnID { return }

                // If wall-kick shifted gridX, ensure lateral controller adjusts smoothly
                if engine.gridX != beforeX && engine.gridX != plan.aimX {
                    plan.lateralDone = false
                }

                if plan.rotQueue.isEmpty || isRotationMatched(engine: engine, targetRot: plan.placement.targetRot, targetMatrix: plan.targetMatrix) {
                    plan.rotQueue.removeAll()
                    plan.rotDone = true
                } else {
                    plan.nextRotFrame = f + (speedMode == .fast ? 2 : Int.random(in: 9...13))
                }
            }
        }

        // 2. Lateral Movement toward aimX
        if engine.gridX == plan.aimX {
            if plan.hasOvershoot && plan.aimX != fTargetX {
                // Reached intentional overshoot cell -> brief human beat then tap back to true targetX
                engine.setLeftHeld(false)
                engine.setRightHeld(false)
                if plan.overshootPauseFrames == 0 {
                    plan.overshootPauseFrames = f + Int.random(in: 8...12)
                } else if f >= plan.overshootPauseFrames {
                    plan.hasOvershoot = false
                    plan.aimX = fTargetX
                    plan.nextLateralFrame = f
                    plan.lateralDone = false
                }
            } else {
                engine.setLeftHeld(false)
                engine.setRightHeld(false)
                plan.lateralDone = true
            }
        } else if f >= plan.lateralStartFrame {
            plan.lateralDone = false
            let dir = plan.aimX < engine.gridX ? -1 : 1

            let isHoldingBlocked: Bool = {
                guard plan.rotDone else { return false }
                let nextX = engine.gridX + dir
                return !engine.canPlace(shape: engine.currentShape, atX: nextX, atY: engine.gridY)
            }()

            if isHoldingBlocked {
                engine.resetHoldInputs()
                activePlan = nil
                return
            }

            if plan.useHoldForLateral && !plan.lateralStarted && abs(plan.aimX - engine.gridX) >= 2 {
                plan.lateralStarted = true
                if dir < 0 {
                    engine.setRightHeld(false)
                    engine.setLeftHeld(true)
                } else {
                    engine.setLeftHeld(false)
                    engine.setRightHeld(true)
                }
                if engine.pieceSpawnCounter != plan.spawnID { return }
                if engine.gridX == plan.aimX {
                    engine.setLeftHeld(false)
                    engine.setRightHeld(false)
                    plan.lateralDone = true
                }
            } else if !engine.isLeftHeld && !engine.isRightHeld && f >= plan.nextLateralFrame {
                let prevX = engine.gridX
                if dir < 0 {
                    engine.moveLeft()
                } else {
                    engine.moveRight()
                }
                if engine.pieceSpawnCounter != plan.spawnID { return }

                // If blocked horizontally before rotating, wait for rotation instead of spamming failed steps
                if engine.gridX == prevX && !plan.rotDone {
                    plan.nextLateralFrame = f + 3
                } else if engine.gridX == prevX && plan.rotDone {
                    // Board state changed unexpectedly (e.g. gravity drop hit a block): re-solve
                    engine.resetHoldInputs()
                    activePlan = nil
                    return
                } else {
                    plan.nextLateralFrame = f + plan.tapIntervalFrames
                    if engine.gridX == plan.aimX && !(plan.hasOvershoot && plan.aimX != fTargetX) {
                        plan.lateralDone = true
                    }
                }
            }
        }

        // Self-check if rotation drifted or needs correction
        if plan.rotDone && !isRotationMatched(engine: engine, targetRot: plan.placement.targetRot, targetMatrix: plan.targetMatrix) {
            if engine.pieceSpawnCounter != plan.spawnID { return }
            engine.resetHoldInputs()
            activePlan = nil
            return
        }

        let aligned = f >= plan.lateralStartFrame
            && plan.rotDone
            && !plan.hasOvershoot
            && engine.gridX == fTargetX
            && isRotationMatched(engine: engine, targetRot: plan.placement.targetRot, targetMatrix: plan.targetMatrix)

        // Optional diagonal overlap during visual-check soft drop (only when path downward is clear)
        if !aligned,
           case .softDropCheckThenSlam(let stopRow, _, let diag) = plan.dropStyle,
           diag,
           !plan.softDropCheckDone,
           plan.rotDone,
           f >= plan.lateralStartFrame,
           abs(fTargetX - engine.gridX) <= 2,
           engine.gridY + 2 < stopRow,
           !engine.isCurrentlySoftDropping {
            let nextCol = engine.gridX + (fTargetX > engine.gridX ? 1 : (fTargetX < engine.gridX ? -1 : 0))
            if engine.canPlace(shape: engine.currentShape, atX: engine.gridX, atY: engine.gridY + 2)
                && engine.canPlace(shape: engine.currentShape, atX: nextCol, atY: engine.gridY + 2)
                && engine.canPlace(shape: engine.currentShape, atX: fTargetX, atY: engine.gridY + 2) {
                engine.setSoftDropping(true)
            }
        }

        // 3. Drop Finish once strictly aligned at targetX & targetRot
        if aligned {
            if plan.alignedFrame == nil {
                plan.alignedFrame = f
            }
            let waitStart = plan.alignedFrame ?? f

            switch plan.dropStyle {
            case .confidentSlam(let confirmDelay):
                if f - waitStart >= confirmDelay {
                    engine.hardDrop()
                }

            case .softDropCheckThenSlam(let stopRow, let postPause, _):
                if !plan.softDropCheckDone {
                    if engine.gridY >= stopRow {
                        engine.setSoftDropping(false)
                        plan.softDropCheckDone = true
                        plan.waitingPostCheckPause = f + postPause
                    } else if !engine.isCurrentlySoftDropping {
                        engine.setSoftDropping(true)
                    }
                } else if f >= plan.waitingPostCheckPause {
                    engine.hardDrop()
                }

            case .fullSoftDrop:
                if !engine.isCurrentlySoftDropping {
                    engine.setSoftDropping(true)
                }
            }
        }
    }

    // MARK: - Tuck / Overhang Execution
    private func stepTuckPlan(_ plan: inout PiecePlan, engine: GameEngine) {
        let waypoints = plan.placement.waypoints
        let f = plan.frameCount

        // Wait initial human reaction beat
        if f < plan.lateralStartFrame && plan.waypointIndex == 0 {
            return
        }

        guard plan.waypointIndex < waypoints.count else {
            // Reached end of tuck maneuver -> lock cleanly
            engine.setLeftHeld(false)
            engine.setRightHeld(false)
            if engine.canPlace(shape: engine.currentShape, atX: engine.gridX, atY: engine.gridY + 1) {
                engine.hardDrop()
            } else if !engine.isCurrentlySoftDropping {
                engine.setSoftDropping(true)
            }
            return
        }

        // Skip redundant .down waypoints by soft-dropping smoothly to the next non-down maneuver row
        while plan.waypointIndex < waypoints.count && waypoints[plan.waypointIndex].action == .down {
            if engine.gridY >= waypoints[plan.waypointIndex].y {
                plan.waypointIndex += 1
            } else {
                break
            }
        }

        guard plan.waypointIndex < waypoints.count else {
            engine.setSoftDropping(false)
            engine.hardDrop()
            return
        }

        let wp = waypoints[plan.waypointIndex]
        if wp.action == .down {
            // Find the target row of consecutive down steps
            var targetDropRow = wp.y
            var scan = plan.waypointIndex
            while scan < waypoints.count && waypoints[scan].action == .down {
                targetDropRow = waypoints[scan].y
                scan += 1
            }
            if engine.gridY < targetDropRow {
                if !engine.isCurrentlySoftDropping {
                    engine.setSoftDropping(true)
                }
            } else {
                engine.setSoftDropping(false)
                plan.waypointIndex = scan
                plan.nextTuckActionFrame = f + Int.random(in: 1...3)
            }
            return
        }

        // Non-down waypoint (.left, .right, .rotCW, .rotCCW): must match wp.preY
        if engine.gridY < wp.preY {
            if !engine.isCurrentlySoftDropping {
                engine.setSoftDropping(true)
            }
            return
        } else if engine.gridY > wp.preY {
            // Gravity passed preY -> re-solve dynamically
            engine.resetHoldInputs()
            activePlan = nil
            return
        }

        engine.setSoftDropping(false)
        guard f >= plan.nextTuckActionFrame else { return }

        switch wp.action {
        case .left:
            engine.moveLeft()
        case .right:
            engine.moveRight()
        case .rotCW:
            engine.rotate(dir: 1)
        case .rotCCW:
            engine.rotate(dir: -1)
        case .down, .none:
            break
        }

        if engine.pieceSpawnCounter != plan.spawnID { return }

        if engine.gridX == wp.x && engine.gridY == wp.y && ((engine.currentRotation % 4) + 4) % 4 == wp.rot {
            plan.waypointIndex += 1
            plan.nextTuckActionFrame = f + (speedMode == .fast ? 2 : Int.random(in: 6...9))
        } else {
            // Re-solve if state diverged
            engine.resetHoldInputs()
            activePlan = nil
        }
    }

    private func isRotationMatched(engine: GameEngine, targetRot: Int, targetMatrix: [[Int]]) -> Bool {
        if ((engine.currentRotation % 4) + 4) % 4 == targetRot {
            return true
        }
        return engine.currentShape == targetMatrix
    }
}
