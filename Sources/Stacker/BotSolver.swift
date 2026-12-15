import Foundation

enum SolverAction: Equatable {
    case none
    case left
    case right
    case down
    case rotCW
    case rotCCW
}

struct SolverWaypoint {
    let preY: Int
    let x: Int
    let y: Int
    let rot: Int
    let action: SolverAction
}

struct BotPlacement {
    let targetX: Int
    let targetY: Int
    let targetRot: Int
    let isDirect: Bool
    let safeAtNextRow: Bool
    let clearsLines: Int
    let waypoints: [SolverWaypoint]
}

private struct SolverShapeMask {
    let minC: Int
    let maxC: Int
    let minR: Int
    let maxR: Int
    let rowMasks: [(dr: Int, normMask: UInt16)]
    let cells: [(dr: Int, dc: Int)]

    init(matrix: [[Int]]) {
        var minC = 99, maxC = -99, minR = 99, maxR = -99
        var pts: [(Int, Int)] = []
        for r in 0..<matrix.count {
            for c in 0..<matrix[r].count where matrix[r][c] != 0 {
                minC = min(minC, c)
                maxC = max(maxC, c)
                minR = min(minR, r)
                maxR = max(maxR, r)
                pts.append((r, c))
            }
        }
        self.minC = minC
        self.maxC = maxC
        self.minR = minR
        self.maxR = maxR
        self.cells = pts

        var masks: [(Int, UInt16)] = []
        if minR <= maxR {
            for r in minR...maxR {
                var m: UInt16 = 0
                for c in minC...maxC where matrix[r][c] != 0 {
                    m |= UInt16(1 << (c - minC))
                }
                if m != 0 {
                    masks.append((r, m))
                }
            }
        }
        self.rowMasks = masks
    }
}

private let allSolverMasks: [[SolverShapeMask]] = TetrominoType.allCases.map { piece in
    piece.allRotationStates.map { SolverShapeMask(matrix: $0) }
}

private struct SolverBitBoard {
    static let rows = GameConfig.rows
    static let cols = GameConfig.columns
    static let deathLimitRow = GameConfig.deathLimitRow
    static let fullRow: UInt16 = 0x3FF

    var r: [UInt16]

    init(arena: [[Int]]) {
        var rowBits = [UInt16](repeating: 0, count: Self.rows)
        let rowCount = min(arena.count, Self.rows)
        for rowIdx in 0..<rowCount {
            var bits: UInt16 = 0
            let colCount = min(arena[rowIdx].count, Self.cols)
            for colIdx in 0..<colCount where arena[rowIdx][colIdx] > 0 {
                bits |= (1 << colIdx)
            }
            rowBits[rowIdx] = bits
        }
        self.r = rowBits
    }

    @inline(__always)
    func canPlace(_ mask: SolverShapeMask, x: Int, y: Int) -> Bool {
        if x + mask.minC < 0 || x + mask.maxC >= Self.cols || y + mask.maxR >= Self.rows {
            return false
        }
        let shift = x + mask.minC
        for rm in mask.rowMasks {
            let rowIdx = y + rm.dr
            if rowIdx >= 0 && (r[rowIdx] & (rm.normMask << shift)) != 0 {
                return false
            }
        }
        return true
    }

    @inline(__always)
    func wouldCompleteAnyLine(_ mask: SolverShapeMask, x: Int, y: Int) -> Bool {
        let shift = x + mask.minC
        for rm in mask.rowMasks {
            let rowIdx = y + rm.dr
            if rowIdx >= 0 && rowIdx < Self.rows && (r[rowIdx] | (rm.normMask << shift)) == Self.fullRow {
                return true
            }
        }
        return false
    }

    @inline(__always)
    func dropY(_ mask: SolverShapeMask, x: Int, startY: Int) -> Int {
        var y = startY
        while canPlace(mask, x: x, y: y + 1) {
            y += 1
        }
        return y
    }

    mutating func place(_ mask: SolverShapeMask, x: Int, y: Int) -> (cleared: Int, hitCeiling: Bool, landingHeight: Double, erodedCells: Int) {
        let shift = x + mask.minC
        var occupiedInCleared = 0
        var clearedRows = 0

        for rm in mask.rowMasks {
            let rowIdx = y + rm.dr
            if rowIdx >= 0 && rowIdx < Self.rows {
                r[rowIdx] |= (rm.normMask << shift)
            }
        }

        for idx in 0..<Self.rows {
            if r[idx] == Self.fullRow {
                for rm in mask.rowMasks where y + rm.dr == idx {
                    occupiedInCleared += rm.normMask.nonzeroBitCount
                }
                r.remove(at: idx)
                r.insert(0, at: 0)
                clearedRows += 1
            }
        }

        var hitCeiling = false
        for idx in 0..<Self.deathLimitRow {
            if r[idx] != 0 {
                hitCeiling = true
                break
            }
        }

        let centerRow = Double(y) + Double(mask.minR + mask.maxR) * 0.5
        return (clearedRows, hitCeiling, Double(Self.rows) - centerRow, clearedRows * occupiedInCleared)
    }

    func simulateRotate(piece: TetrominoType, currentRot: Int, x: Int, y: Int, dir: Int) -> (nx: Int, ny: Int, nrot: Int)? {
        if piece == .o { return nil }
        let nrot = (currentRot + dir + 4) % 4
        let testMask = allSolverMasks[piece.rawValue][nrot]
        let lateralFirst = dir > 0 ? -1 : 1
        let lateralSecond = -lateralFirst

        var kicks: [(Int, Int)] = [
            (0, 0),
            (lateralFirst, 0),
            (lateralSecond, 0)
        ]
        if piece == .i {
            kicks.append((lateralFirst * 2, 0))
            kicks.append((lateralSecond * 2, 0))
        }

        for (dx, dy) in kicks {
            if canPlace(testMask, x: x + dx, y: y + dy) {
                return (x + dx, y + dy, nrot)
            }
        }

        // Arena-floor clearance kick (exact parity with GameEngine)
        var hitFloor = false
        for (dr, dc) in testMask.cells {
            let col = x + dc
            let row = y + dr
            if col < 0 || col >= Self.cols {
                hitFloor = false
                break
            }
            if row >= 0 && row < Self.rows && (r[row] & (1 << col)) != 0 {
                hitFloor = false
                break
            }
            if row >= Self.rows {
                hitFloor = true
            }
        }
        if hitFloor && canPlace(testMask, x: x, y: y - 1) {
            return (x, y - 1, nrot)
        }
        return nil
    }
}

enum BotSolver {
    static func findBestMove(
        arena: [[Int]],
        pieceIndex: Int,
        gridX: Int,
        gridY: Int,
        rotation: Int,
        nextPieceIndex: Int
    ) -> BotPlacement? {
        guard let curPiece = TetrominoType(rawValue: pieceIndex),
              let nextPiece = TetrominoType(rawValue: nextPieceIndex) else {
            return nil
        }

        let board = SolverBitBoard(arena: arena)
        let normRot = ((rotation % 4) + 4) % 4
        let candidates = findReachable(board: board, piece: curPiece, startX: gridX, startY: gridY, startRot: normRot)
        guard !candidates.isEmpty else { return nil }

        var holes0 = 0
        _ = evaluateHealth(board, landingHeight: 0, holesOut: &holes0)
        let maxH0 = maxHeight(board)

        var best3PlyMove: BotPlacement?
        var best3PlyScore = -Double.infinity

        var best2PlyMove: BotPlacement?
        var best2PlyScore = -Double.infinity

        var best1PlyMove: BotPlacement?
        var best1PlyScore = -Double.infinity

        struct TwoPlyCandidate {
            let placement: BotPlacement
            let boardAfter2: SolverBitBoard
            let score2: Double
            let maxHAfter2: Int
            let holesAfter2: Int
        }
        var topSurvivalPool: [TwoPlyCandidate] = []
        topSurvivalPool.reserveCapacity(candidates.count)

        for candidate in candidates {
            var b1 = board
            let mask1 = allSolverMasks[curPiece.rawValue][candidate.targetRot]
            let res1 = b1.place(mask1, x: candidate.targetX, y: candidate.targetY)

            if res1.hitCeiling { continue }

            var holes1 = 0
            let h1 = evaluateHealth(b1, landingHeight: res1.landingHeight, holesOut: &holes1)
            let c1 = clearBonus(
                res1.cleared,
                maxH: maxH0,
                holesBefore: holes0,
                holesAfter: holes1,
                erodedCells: res1.erodedCells
            )

            let fallback1 = c1 + h1
            if fallback1 > best1PlyScore {
                best1PlyScore = fallback1
                best1PlyMove = candidate
            }

            let p2List = findDirectPlacements(board: b1, piece: nextPiece)
            if p2List.isEmpty { continue }

            let maxH1 = maxHeight(b1)
            var bestP2 = -Double.infinity
            var bestB2: SolverBitBoard?
            var bestH2 = 0
            var bestHoles2 = 0

            for p2 in p2List {
                var b2 = b1
                let mask2 = allSolverMasks[nextPiece.rawValue][p2.rot]
                let res2 = b2.place(mask2, x: p2.x, y: p2.y)
                if res2.hitCeiling { continue }

                var holes2 = 0
                let h2 = evaluateHealth(b2, landingHeight: res2.landingHeight, holesOut: &holes2)
                let c2 = clearBonus(
                    res2.cleared,
                    maxH: maxH1,
                    holesBefore: holes1,
                    holesAfter: holes2,
                    erodedCells: res2.erodedCells
                )
                let s2 = h2 + c2 * 0.92
                if s2 > bestP2 {
                    bestP2 = s2
                    bestB2 = b2
                    bestH2 = maxHeight(b2)
                    bestHoles2 = holes2
                }
            }

            if bestP2 > -Double.infinity, let finalB2 = bestB2 {
                let total = c1 + 0.18 * h1 + bestP2
                if total > best2PlyScore {
                    best2PlyScore = total
                    best2PlyMove = candidate
                }
                topSurvivalPool.append(TwoPlyCandidate(
                    placement: candidate,
                    boardAfter2: finalB2,
                    score2: total,
                    maxHAfter2: bestH2,
                    holesAfter2: bestHoles2
                ))
            }
        }

        // 3rd-ply Expectimax Survival Verification across all 7 random future piece types
        // Ensures even tall 7-9 row multi-Tetris builds never trap us on any upcoming piece
        let needsDeepCheck = maxH0 >= 8 || holes0 > 0 || topSurvivalPool.contains(where: { $0.maxHAfter2 >= 9 || $0.holesAfter2 > 0 })
        if needsDeepCheck && topSurvivalPool.count > 1 {
            topSurvivalPool.sort { $0.score2 > $1.score2 }
            let poolLimit = min(6, topSurvivalPool.count)

            for idx in 0..<poolLimit {
                let item = topSurvivalPool[idx]
                var worstPiece3 = Double.infinity
                var sumPiece3 = 0.0
                var deadPieces = 0

                for thirdType in TetrominoType.allCases {
                    let p3List = findDirectPlacements(board: item.boardAfter2, piece: thirdType)
                    var bestP3 = -Double.infinity
                    for p3 in p3List {
                        var b3 = item.boardAfter2
                        let mask3 = allSolverMasks[thirdType.rawValue][p3.rot]
                        let res3 = b3.place(mask3, x: p3.x, y: p3.y)
                        if res3.hitCeiling { continue }

                        var holes3 = 0
                        let h3 = evaluateHealth(b3, landingHeight: res3.landingHeight, holesOut: &holes3)
                        let c3 = clearBonus(
                            res3.cleared,
                            maxH: item.maxHAfter2,
                            holesBefore: item.holesAfter2,
                            holesAfter: holes3,
                            erodedCells: res3.erodedCells
                        )
                        let s3 = h3 + c3 * 0.75
                        if s3 > bestP3 {
                            bestP3 = s3
                        }
                    }

                    if bestP3 == -Double.infinity {
                        deadPieces += 1
                        worstPiece3 = min(worstPiece3, -50_000.0)
                        sumPiece3 += -50_000.0
                    } else {
                        worstPiece3 = min(worstPiece3, bestP3)
                        sumPiece3 += bestP3
                    }
                }

                let meanPiece3 = sumPiece3 / Double(TetrominoType.allCases.count)
                let survivalScore = item.score2 * 0.55 + (0.48 * worstPiece3 + 0.52 * meanPiece3) * 0.45 - Double(deadPieces) * 25_000.0
                if survivalScore > best3PlyScore {
                    best3PlyScore = survivalScore
                    best3PlyMove = item.placement
                }
            }
        }

        return best3PlyMove ?? best2PlyMove ?? best1PlyMove ?? candidates.first
    }

    private static func maxHeight(_ b: SolverBitBoard) -> Int {
        for rowIdx in 0..<SolverBitBoard.rows where b.r[rowIdx] != 0 {
            return SolverBitBoard.rows - rowIdx
        }
        return 0
    }

    private static func evaluateHealth(_ b: SolverBitBoard, landingHeight: Double, holesOut: inout Int) -> Double {
        var rowTrans = 0
        var colTrans = 0
        var holes = 0
        var wellSums = 0
        var blockades = 0
        var heights = [Int](repeating: 0, count: SolverBitBoard.cols)

        var highestOccupiedRow = SolverBitBoard.rows
        for rowIdx in 0..<SolverBitBoard.rows where b.r[rowIdx] != 0 {
            highestOccupiedRow = rowIdx
            break
        }

        for c in 0..<SolverBitBoard.cols {
            let bit: UInt16 = 1 << c
            var foundTop = false
            var prevFilled = false
            var filledAbove = 0

            for rowIdx in highestOccupiedRow..<SolverBitBoard.rows {
                let filled = (b.r[rowIdx] & bit) != 0
                if filled {
                    if !foundTop {
                        heights[c] = SolverBitBoard.rows - rowIdx
                        foundTop = true
                    }
                    filledAbove += 1
                } else if foundTop {
                    holes += 1
                    blockades += filledAbove
                }
                if filled != prevFilled {
                    colTrans += 1
                    prevFilled = filled
                }
            }
            if !prevFilled {
                colTrans += 1
            }
        }

        for rowIdx in highestOccupiedRow..<SolverBitBoard.rows {
            let rowMask = b.r[rowIdx]
            var prev = true
            for c in 0..<SolverBitBoard.cols {
                let filled = (rowMask & (1 << c)) != 0
                if filled != prev {
                    rowTrans += 1
                    prev = filled
                }
            }
            if !prev {
                rowTrans += 1
            }
        }

        // Build clean single-column Tetris well on col 9 or col 0 up to stack height 9 when zero holes
        let maxH = SolverBitBoard.rows - highestOccupiedRow
        var bestEdgeWellDepth = 0
        var bestEdgeWellCol = -1
        if maxH <= 9 && holes == 0 {
            let d9 = heights[8] - heights[9]
            let d0 = heights[1] - heights[0]
            if d9 >= d0 && d9 > 0 && d9 <= 8 && heights[9] <= 2 {
                bestEdgeWellDepth = d9
                bestEdgeWellCol = 9
            } else if d0 > 0 && d0 <= 8 && heights[0] <= 2 {
                bestEdgeWellDepth = d0
                bestEdgeWellCol = 0
            }
        }

        for c in 0..<SolverBitBoard.cols {
            let leftH = (c == 0) ? SolverBitBoard.rows : heights[c - 1]
            let rightH = (c == SolverBitBoard.cols - 1) ? SolverBitBoard.rows : heights[c + 1]
            let depth = min(leftH, rightH) - heights[c]
            if depth > 0 {
                if c == bestEdgeWellCol { continue }
                wellSums += (depth * (depth + 1)) / 2
            }
        }

        var bumpiness = 0
        for c in 0..<(SolverBitBoard.cols - 1) {
            if (bestEdgeWellCol == 9 && c == 8) || (bestEdgeWellCol == 0 && c == 0) {
                continue
            }
            bumpiness += abs(heights[c] - heights[c + 1])
        }

        // Allow clean 5-9 row builds for back-to-back Tetrises, then enforce strong safety curve above row 9
        var heightPenalty = 0.0
        if maxH >= 10 {
            let over = Double(maxH - 9)
            heightPenalty = over * over * (maxH >= 12 ? 52.0 : 26.0)
        }
        if maxH >= 13 {
            heightPenalty += Double(maxH - 12) * 420.0
        }

        var wellBonus = 0.0
        if bestEdgeWellCol != -1 && holes == 0 {
            wellBonus = Double(min(bestEdgeWellDepth, 8)) * 14.0
        }

        let landingWeight = (holes == 0 && maxH <= 8) ? 1.9 : 4.5

        holesOut = holes
        return
            -landingWeight * landingHeight
            - 3.2 * Double(rowTrans)
            - 9.6 * Double(colTrans)
            - 98.0 * Double(holes)
            - 15.0 * Double(blockades)
            - 5.5 * Double(wellSums)
            - 2.6 * Double(bumpiness)
            - heightPenalty
            + wellBonus
    }

    private static func clearBonus(_ cleared: Int, maxH: Int, holesBefore: Int, holesAfter: Int, erodedCells: Int) -> Double {
        let fixedHoleBonus = Double(max(0, holesBefore - holesAfter)) * 55.0
        if maxH <= 8 && holesAfter == 0 && holesBefore == 0 {
            // Clean build zone: strongly favor 4-line Tetrises (and Triples) instead of skimming small singles/doubles
            switch cleared {
            case 4: return 680.0 + Double(erodedCells) * 4.0 + fixedHoleBonus
            case 3: return 170.0 + Double(erodedCells) * 3.0 + fixedHoleBonus
            case 2: return -12.0 + fixedHoleBonus
            case 1: return -48.0 + fixedHoleBonus
            default: return 0.0
            }
        } else {
            // Elevated (maxH >= 9) or hole-repair state: prioritize safe downstacking and clearing holes
            switch cleared {
            case 4: return 680.0 + Double(erodedCells) * 4.0 + fixedHoleBonus
            case 3: return 245.0 + Double(erodedCells) * 3.2 + fixedHoleBonus
            case 2: return 115.0 + Double(erodedCells) * 2.8 + fixedHoleBonus
            case 1: return 48.0 + Double(erodedCells) * 2.2 + fixedHoleBonus
            default: return 0.0
            }
        }
    }

    private static func computeDirectReachableAtRow(
        board: SolverBitBoard,
        piece: TetrominoType,
        startX: Int,
        y: Int,
        startRot: Int
    ) -> [Bool] {
        // 12 x values (-2...9) x 4 rotations
        var reachable = [Bool](repeating: false, count: 12 * 4)
        let mask0 = allSolverMasks[piece.rawValue][startRot]
        guard y >= -3, y < SolverBitBoard.rows, board.canPlace(mask0, x: startX, y: y) else {
            return reachable
        }

        @inline(__always) func key1D(_ x: Int, _ rot: Int) -> Int? {
            guard x >= -2 && x <= 9 && rot >= 0 && rot < 4 else { return nil }
            return (x + 2) * 4 + rot
        }

        var queue: [(Int, Int)] = [(startX, startRot)]
        if let k = key1D(startX, startRot) {
            reachable[k] = true
        }
        var qIdx = 0

        while qIdx < queue.count {
            let (cx, crot) = queue[qIdx]
            qIdx += 1
            let mask = allSolverMasks[piece.rawValue][crot]

            if board.canPlace(mask, x: cx - 1, y: y), let k = key1D(cx - 1, crot), !reachable[k] {
                reachable[k] = true
                queue.append((cx - 1, crot))
            }
            if board.canPlace(mask, x: cx + 1, y: y), let k = key1D(cx + 1, crot), !reachable[k] {
                reachable[k] = true
                queue.append((cx + 1, crot))
            }
            if piece != .o {
                for dir in [1, -1] {
                    if let (nx, ny, nrot) = board.simulateRotate(piece: piece, currentRot: crot, x: cx, y: y, dir: dir),
                       ny == y,
                       let k = key1D(nx, nrot),
                       !reachable[k] {
                        reachable[k] = true
                        queue.append((nx, nrot))
                    }
                }
            }
        }
        return reachable
    }

    private static func findReachable(
        board: SolverBitBoard,
        piece: TetrominoType,
        startX: Int,
        startY: Int,
        startRot: Int
    ) -> [BotPlacement] {
        let maskStart = allSolverMasks[piece.rawValue][startRot]
        guard board.canPlace(maskStart, x: startX, y: startY) else { return [] }

        let directAtStartY = computeDirectReachableAtRow(board: board, piece: piece, startX: startX, y: startY, startRot: startRot)
        let directAtNextY = computeDirectReachableAtRow(board: board, piece: piece, startX: startX, y: startY + 1, startRot: startRot)

        struct Node {
            let preY: Int
            let x: Int
            let y: Int
            let rot: Int
            let floorSteps: Int
            let parent: Int
            let act: SolverAction
        }

        // State space: y in -3...17 (21), x in -2...9 (12), rot in 0...3 (4)
        var visited = [Bool](repeating: false, count: 21 * 12 * 4)
        var seenResult = [Bool](repeating: false, count: 21 * 12 * 4)

        @inline(__always) func key(_ x: Int, _ y: Int, _ rot: Int) -> Int? {
            guard x >= -2 && x <= 9 && y >= -3 && y <= 17 && rot >= 0 && rot < 4 else { return nil }
            return ((y + 3) * 12 + (x + 2)) * 4 + rot
        }

        var queue = [Node]()
        queue.reserveCapacity(256)

        if let sk = key(startX, startY, startRot) {
            visited[sk] = true
            queue.append(Node(preY: startY, x: startX, y: startY, rot: startRot, floorSteps: 0, parent: -1, act: .none))
        }

        var qIdx = 0
        var results = [BotPlacement]()

        while qIdx < queue.count {
            let cur = queue[qIdx]
            let mask = allSolverMasks[piece.rawValue][cur.rot]
            let isResting = !board.canPlace(mask, x: cur.x, y: cur.y + 1)

            if isResting, let rk = key(cur.x, cur.y, cur.rot) {
                if !seenResult[rk] {
                    seenResult[rk] = true

                    let key1D = (cur.x >= -2 && cur.x <= 9) ? (cur.x + 2) * 4 + cur.rot : -1
                    let isDirectAtStart = key1D >= 0 && directAtStartY[key1D] && board.dropY(mask, x: cur.x, startY: startY) == cur.y
                    let isSafeNext = key1D >= 0 && directAtNextY[key1D] && board.dropY(mask, x: cur.x, startY: startY + 1) == cur.y

                    var waypoints = [SolverWaypoint]()
                    if !isDirectAtStart {
                        var idx = qIdx
                        while idx >= 0 {
                            let n = queue[idx]
                            if n.act != .none {
                                waypoints.append(SolverWaypoint(preY: n.preY, x: n.x, y: n.y, rot: n.rot, action: n.act))
                            }
                            idx = n.parent
                        }
                        waypoints.reverse()
                    }

                    // Count cleared lines quickly without copying whole board
                    var clears = 0
                    let shift = cur.x + mask.minC
                    for rm in mask.rowMasks {
                        let rIdx = cur.y + rm.dr
                        if rIdx >= 0 && rIdx < SolverBitBoard.rows && (board.r[rIdx] | (rm.normMask << shift)) == SolverBitBoard.fullRow {
                            clears += 1
                        }
                    }

                    results.append(BotPlacement(
                        targetX: cur.x,
                        targetY: cur.y,
                        targetRot: cur.rot,
                        isDirect: isDirectAtStart,
                        safeAtNextRow: isSafeNext,
                        clearsLines: clears,
                        waypoints: waypoints
                    ))
                }

                // Instant lock when resting + completing a line (matches GameEngine)
                if board.wouldCompleteAnyLine(mask, x: cur.x, y: cur.y) {
                    qIdx += 1
                    continue
                }
                if cur.floorSteps >= 3 {
                    qIdx += 1
                    continue
                }
            }

            let nextFloor = isResting ? cur.floorSteps + 1 : 0

            if !isResting, let k = key(cur.x, cur.y + 1, cur.rot), !visited[k] {
                visited[k] = true
                queue.append(Node(preY: cur.y, x: cur.x, y: cur.y + 1, rot: cur.rot, floorSteps: 0, parent: qIdx, act: .down))
            }
            if board.canPlace(mask, x: cur.x - 1, y: cur.y), let k = key(cur.x - 1, cur.y, cur.rot), !visited[k] {
                visited[k] = true
                queue.append(Node(preY: cur.y, x: cur.x - 1, y: cur.y, rot: cur.rot, floorSteps: nextFloor, parent: qIdx, act: .left))
            }
            if board.canPlace(mask, x: cur.x + 1, y: cur.y), let k = key(cur.x + 1, cur.y, cur.rot), !visited[k] {
                visited[k] = true
                queue.append(Node(preY: cur.y, x: cur.x + 1, y: cur.y, rot: cur.rot, floorSteps: nextFloor, parent: qIdx, act: .right))
            }
            if piece != .o {
                for (dir, act): (Int, SolverAction) in [(1, .rotCW), (-1, .rotCCW)] {
                    if let (nx, ny, nrot) = board.simulateRotate(piece: piece, currentRot: cur.rot, x: cur.x, y: cur.y, dir: dir),
                       let k = key(nx, ny, nrot), !visited[k] {
                        visited[k] = true
                        queue.append(Node(preY: cur.y, x: nx, y: ny, rot: nrot, floorSteps: nextFloor, parent: qIdx, act: act))
                    }
                }
            }
            qIdx += 1
        }

        return results
    }

    private static func findDirectPlacements(board: SolverBitBoard, piece: TetrominoType) -> [(x: Int, y: Int, rot: Int)] {
        let sx = (piece == .o) ? 4 : 3
        var sy = 0
        let mask0 = allSolverMasks[piece.rawValue][0]
        while !board.canPlace(mask0, x: sx, y: sy) && sy > -3 {
            sy -= 1
        }
        guard board.canPlace(mask0, x: sx, y: sy) else { return [] }

        let rots: [Int]
        switch piece {
        case .o: rots = [0]
        case .s, .z: rots = [0, 1]
        default: rots = [0, 1, 2, 3]
        }

        var results = [(Int, Int, Int)]()
        results.reserveCapacity(36)

        for rot in rots {
            let mask = allSolverMasks[piece.rawValue][rot]
            let minX = -mask.minC
            let maxX = (SolverBitBoard.cols - 1) - mask.maxC
            if minX <= maxX {
                for x in minX...maxX where board.canPlace(mask, x: x, y: sy) {
                    results.append((x, board.dropY(mask, x: x, startY: sy), rot))
                }
            }
        }
        return results
    }
}
