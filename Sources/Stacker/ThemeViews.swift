import SwiftUI

extension StackerThemeSpec {
    var accentColor: Color { Color(hex: accentHex) }
    var secondaryAccentColor: Color { Color(hex: secondaryAccentHex) }
    var bgTopColor: Color { Color(hex: bgTopHex) }
    var bgBottomColor: Color { Color(hex: bgBottomHex) }
    var cardColor: Color { Color(hex: cardHex) }

    var accentGradient: LinearGradient {
        LinearGradient(
            colors: [accentColor, secondaryAccentColor],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// Ensures dark or bright accent buttons always have crisp text contrast.
    var buttonForegroundColor: Color {
        switch accentHex.uppercased() {
        case "#FF2E63", "#FF3CAC":
            return .white
        default:
            return .black
        }
    }
}

struct ThemeBackdropView: View {
    let theme: StackerThemeID
    var animate: Bool = true
    var cornerRadius: CGFloat = 0

    var body: some View {
        let spec = theme.spec

        ZStack {
            LinearGradient(
                colors: [spec.bgTopColor, spec.bgBottomColor],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Subtle ambient dual-corner radiance so even static themes feel rich without distraction
            if theme != .pureClassic {
                RadialGradient(
                    colors: [spec.accentColor.opacity(0.14), Color.clear],
                    center: .topTrailing,
                    startRadius: 8,
                    endRadius: 240
                )
                RadialGradient(
                    colors: [spec.secondaryAccentColor.opacity(0.11), Color.clear],
                    center: .bottomLeading,
                    startRadius: 6,
                    endRadius: 230
                )
            }

            if spec.animationKind != .none {
                if spec.isAnimated && animate {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        Canvas { context, size in
                            drawAnimatedScene(kind: spec.animationKind, spec: spec, time: t, in: &context, size: size)
                        }
                    }
                } else {
                    Canvas { context, size in
                        drawAnimatedScene(kind: spec.animationKind, spec: spec, time: 3.2, in: &context, size: size)
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .allowsHitTesting(false)
    }

    private func drawAnimatedScene(
        kind: ThemeAnimationKind,
        spec: StackerThemeSpec,
        time t: Double,
        in context: inout GraphicsContext,
        size: CGSize
    ) {
        let accent = spec.accentColor
        let secondary = spec.secondaryAccentColor

        switch kind {
        case .none:
            break
        case .bioluminescent:
            drawBioluminescent(in: &context, size: size, time: t, accent: accent, secondary: secondary)
        case .synthwaveGrid:
            drawSynthwaveHorizon(in: &context, size: size, time: t, accent: accent, secondary: secondary)
        case .fallingBlocks:
            drawFallingTetrominoes(in: &context, size: size, time: t, accent: accent, secondary: secondary)
        case .digitalCascade:
            drawDigitalMatrix(in: &context, size: size, time: t, accent: accent, secondary: secondary)
        case .deepSpace:
            drawSpaceOdyssey(in: &context, size: size, time: t, accent: accent, secondary: secondary)
        case .midnightCity:
            drawMidnightCity(in: &context, size: size, time: t, accent: accent, secondary: secondary)
        case .cyberpunkCity:
            drawCyberpunk2099(in: &context, size: size, time: t, accent: accent, secondary: secondary)
        case .blackHole:
            drawBlackHoleSingularity(in: &context, size: size, time: t, accent: accent, secondary: secondary)
        case .astralGeometry:
            drawAstralMandala(in: &context, size: size, time: t, accent: accent, secondary: secondary)
        case .tempestLightning:
            drawTempestLightning(in: &context, size: size, time: t, accent: accent, secondary: secondary)
        case .chronoCore:
            drawChronoCore(in: &context, size: size, time: t, accent: accent, secondary: secondary)
        case .apexSupernova:
            drawApexSupernova(in: &context, size: size, time: t, accent: accent, secondary: secondary)
        }
    }

    // MARK: - Tier IX: Bioluminescent Tide (Jellyfish Tendrils & Caustic Plankton)
    private func drawBioluminescent(in context: inout GraphicsContext, size: CGSize, time t: Double, accent: Color, secondary: Color) {
        let w = size.width
        let h = size.height

        for j in 0..<3 {
            let cx = w * ([0.26, 0.72, 0.48][j]) + sin(t * 0.5 + Double(j) * 2.1) * 14.0
            let cy = (1.15 - ((t * (0.045 + Double(j) * 0.012) + Double(j) * 0.34).truncatingRemainder(dividingBy: 1.3))) * h
            let r = min(w, h) * (0.07 + Double(j % 2) * 0.025)
            let col = j % 2 == 0 ? accent : secondary

            // Bell dome
            var bell = Path()
            bell.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            bell.closeSubpath()
            context.fill(bell, with: .color(col.opacity(0.14)))
            context.stroke(bell, with: .color(col.opacity(0.28)), lineWidth: 1.0)

            // Trailing sinuous tentacles
            for tendril in -1...1 {
                var path = Path()
                let txStart = cx + Double(tendril) * r * 0.45
                path.move(to: CGPoint(x: txStart, y: cy))
                for step in 1...6 {
                    let y = cy + Double(step) * (r * 0.42)
                    let sway = sin(t * 2.4 - Double(step) * 0.7 + Double(j + tendril)) * 4.5
                    path.addLine(to: CGPoint(x: txStart + sway, y: y))
                }
                context.stroke(path, with: .color(col.opacity(0.18)), lineWidth: 0.9)
            }
        }

        drawStars(in: &context, size: size, time: t, count: 22, speed: 0.04, accent: accent, secondary: secondary, maxAlpha: 0.32)
    }

    // MARK: - Tier X: Synthwave Horizon (Striped Sunset + Mountain Silhouette + Rolling Grid)
    private func drawSynthwaveHorizon(in context: inout GraphicsContext, size: CGSize, time t: Double, accent: Color, secondary: Color) {
        let w = size.width
        let h = size.height
        let horizonY = h * 0.48
        let sunR = min(w, h) * 0.19
        let cx = w * 0.5

        // Striped segmented retro sunset disc clipped above horizon
        let sunCenter = CGPoint(x: cx, y: horizonY - sunR * 0.35)
        let sunRect = CGRect(x: sunCenter.x - sunR, y: sunCenter.y - sunR, width: sunR * 2, height: sunR * 2)
        context.drawLayer { layer in
            let horizonClip = Path(CGRect(x: 0, y: 0, width: w, height: horizonY))
            layer.clip(to: horizonClip)
            layer.fill(
                Path(ellipseIn: sunRect),
                with: .linearGradient(
                    Gradient(colors: [Color(hex: "#FFD166").opacity(0.32), accent.opacity(0.24)]),
                    startPoint: CGPoint(x: cx, y: sunRect.minY),
                    endPoint: CGPoint(x: cx, y: horizonY)
                )
            )
            // Classic synthwave horizontal slice cutouts
            for slice in 0..<4 {
                let sy = horizonY - Double(slice + 1) * (sunR * 0.19)
                let sliceH = 1.6 + Double(3 - slice) * 0.65
                layer.fill(Path(CGRect(x: cx - sunR, y: sy, width: sunR * 2, height: sliceH)), with: .color(Color(hex: "#160728").opacity(0.85)))
            }
        }

        // Horizon mountain ridge silhouettes
        var mtn = Path()
        mtn.move(to: CGPoint(x: 0, y: horizonY))
        let ridgePts: [(Double, Double)] = [(0.12, -0.055), (0.24, -0.025), (0.37, -0.075), (0.52, -0.02), (0.68, -0.065), (0.83, -0.03), (0.94, -0.05), (1.0, 0)]
        for (rx, ryOff) in ridgePts {
            mtn.addLine(to: CGPoint(x: rx * w, y: horizonY + ryOff * h))
        }
        mtn.addLine(to: CGPoint(x: w, y: horizonY))
        mtn.closeSubpath()
        context.fill(mtn, with: .color(Color.black.opacity(0.65)))
        context.stroke(mtn, with: .color(secondary.opacity(0.24)), lineWidth: 0.8)

        // Scrolling perspective floor grid
        for i in -6...6 {
            var ray = Path()
            ray.move(to: CGPoint(x: cx + Double(i) * (w * 0.055), y: horizonY))
            ray.addLine(to: CGPoint(x: cx + Double(i) * (w * 0.24), y: h))
            context.stroke(ray, with: .color(secondary.opacity(0.17)), lineWidth: 0.8)
        }
        let scroll = (t * 0.42).truncatingRemainder(dividingBy: 1.0)
        for j in 0..<8 {
            let linear = (Double(j) + scroll) / 8.0
            let eased = pow(linear, 1.85)
            let y = horizonY + eased * (h - horizonY)
            var bar = Path()
            bar.move(to: CGPoint(x: 0, y: y))
            bar.addLine(to: CGPoint(x: w, y: y))
            context.stroke(bar, with: .color(accent.opacity(0.09 + 0.16 * eased)), lineWidth: 0.85)
        }
    }

    // MARK: - Tier XI: Tetromino Dreams (Tumbling Wireframe Pieces)
    private func drawFallingTetrominoes(in context: inout GraphicsContext, size: CGSize, time t: Double, accent: Color, secondary: Color) {
        let shapes: [[[Int]]] = [
            [[0, 1, 0], [1, 1, 1]],
            [[1, 1], [1, 1]],
            [[1, 1, 1, 1]],
            [[0, 0, 1], [1, 1, 1]],
            [[0, 1, 1], [1, 1, 0]],
            [[1, 1, 0], [0, 1, 1]]
        ]
        let palette: [Color] = [accent, secondary, Color(hex: "#0DFF72"), Color(hex: "#FFE138"), Color(hex: "#F538FF")]
        let w = size.width
        let h = size.height

        for i in 0..<10 {
            let s = shapes[i % shapes.count]
            let color = palette[i % palette.count]
            let rx = abs(sin(Double(i) * 29.3) * 811.7).truncatingRemainder(dividingBy: 1.0)
            let speed = 0.045 + Double(i % 3) * 0.016
            let yFrac = ((abs(cos(Double(i) * 14.1) * 412.9).truncatingRemainder(dividingBy: 1.0)) + t * speed).truncatingRemainder(dividingBy: 1.2) - 0.1
            let cx = (0.12 + rx * 0.76) * w
            let cy = yFrac * h
            let cell: Double = 7.0 + Double(i % 2) * 2.5
            let rotAngle = Angle.radians(t * (i % 2 == 0 ? 0.35 : -0.28) + Double(i))

            context.drawLayer { layer in
                layer.translateBy(x: cx, y: cy)
                layer.rotate(by: rotAngle)
                let offsetX = -Double(s[0].count) * cell * 0.5
                let offsetY = -Double(s.count) * cell * 0.5
                for r in 0..<s.count {
                    for c in 0..<s[r].count where s[r][c] != 0 {
                        let rect = CGRect(x: offsetX + Double(c) * cell, y: offsetY + Double(r) * cell, width: cell - 1, height: cell - 1)
                        layer.fill(Path(rect), with: .color(color.opacity(0.06)))
                        layer.stroke(Path(rect), with: .color(color.opacity(0.22)), lineWidth: 0.85)
                    }
                }
            }
        }
    }

    // MARK: - Tier XII: Digital Matrix
    private func drawDigitalMatrix(in context: inout GraphicsContext, size: CGSize, time t: Double, accent: Color, secondary: Color) {
        let w = size.width
        let h = size.height
        let cols = 15
        let colW = w / Double(cols)
        for c in 0..<cols {
            let phase = abs(sin(Double(c) * 45.123) * 981.3).truncatingRemainder(dividingBy: 1.0)
            let speed = 0.16 + Double(c % 5) * 0.04
            let headY = ((phase + t * speed).truncatingRemainder(dividingBy: 1.3) - 0.15) * h
            let x = (Double(c) + 0.5) * colW
            for seg in 0..<7 {
                let sy = headY - Double(seg) * 9.0
                guard sy > -10 && sy < h + 10 else { continue }
                let alpha = max(0, (1.0 - Double(seg) / 7.0) * 0.21)
                let block = CGRect(x: x - 1.6, y: sy, width: 3.2, height: 5.2)
                context.fill(Path(roundedRect: block, cornerRadius: 0.8), with: .color(seg == 0 ? secondary.opacity(alpha * 1.35) : accent.opacity(alpha)))
            }
        }
    }

    // MARK: - Tier XIII: Space Odyssey (Saturn Planet + Orbiting Moon + Meteors + Nebula)
    private func drawSpaceOdyssey(in context: inout GraphicsContext, size: CGSize, time t: Double, accent: Color, secondary: Color) {
        let w = size.width
        let h = size.height

        drawStars(in: &context, size: size, time: t, count: 40, speed: 0.03, accent: accent, secondary: secondary, maxAlpha: 0.36)

        // Shooting meteor streaks every ~3.5 seconds cleanly
        for m in 0..<2 {
            let period = 4.2 + Double(m) * 2.1
            let phase = (t + Double(m) * 2.3).truncatingRemainder(dividingBy: period) / period
            if phase < 0.24 {
                let prog = phase / 0.24
                let sx = (0.18 + Double(m) * 0.55) * w + prog * 110.0
                let sy = (0.12 + Double(m) * 0.22) * h + prog * 68.0
                var meteor = Path()
                meteor.move(to: CGPoint(x: sx, y: sy))
                meteor.addLine(to: CGPoint(x: sx - 26.0, y: sy - 16.0))
                context.stroke(meteor, with: .color(.white.opacity((1.0 - prog) * 0.38)), lineWidth: 1.2)
                context.fill(Path(ellipseIn: CGRect(x: sx - 1.5, y: sy - 1.5, width: 3, height: 3)), with: .color(secondary.opacity((1.0 - prog) * 0.5)))
            }
        }

        // Giant Ringed Saturn Planet in upper-right cosmic space
        let px = w * 0.72
        let py = h * 0.30 + sin(t * 0.45) * 2.5
        let pr = min(w, h) * 0.135
        let planetRect = CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)

        context.drawLayer { layer in
            layer.translateBy(x: px, y: py)
            layer.rotate(by: .degrees(-18))

            // Back ring arc
            var backRing = Path()
            backRing.addEllipse(in: CGRect(x: -pr * 1.9, y: -pr * 0.42, width: pr * 3.8, height: pr * 0.84))
            layer.stroke(backRing, with: .color(secondary.opacity(0.16)), lineWidth: 2.2)

            // Planet sphere with terminator shadow gradient
            let localPlanet = CGRect(x: -pr, y: -pr, width: pr * 2, height: pr * 2)
            layer.fill(
                Path(ellipseIn: localPlanet),
                with: .linearGradient(
                    Gradient(colors: [accent.opacity(0.32), Color(hex: "#080618").opacity(0.92)]),
                    startPoint: CGPoint(x: -pr, y: -pr),
                    endPoint: CGPoint(x: pr * 0.75, y: pr * 0.85)
                )
            )
            layer.stroke(Path(ellipseIn: localPlanet), with: .color(accent.opacity(0.28)), lineWidth: 0.9)

            // Front Saturn ring band (lower half elliptical sweep)
            let frontClip = Path(CGRect(x: -pr * 2.1, y: 0, width: pr * 4.2, height: pr * 1.2))
            layer.clip(to: frontClip)
            layer.stroke(backRing, with: .color(secondary.opacity(0.30)), lineWidth: 2.8)
            var innerRing = Path()
            innerRing.addEllipse(in: CGRect(x: -pr * 1.55, y: -pr * 0.34, width: pr * 3.1, height: pr * 0.68))
            layer.stroke(innerRing, with: .color(accent.opacity(0.22)), lineWidth: 1.2)
        }

        // Orbiting crescent moon / satellite
        let moonAngle = t * 0.55
        let mx = px + cos(moonAngle) * (pr * 2.25)
        let my = py + sin(moonAngle) * (pr * 0.72)
        let mScale = sin(moonAngle) > 0 ? 1.0 : 0.68
        let mSize = 6.0 * mScale
        if sin(moonAngle) > -0.65 {
            context.fill(Path(ellipseIn: CGRect(x: mx - mSize * 0.5, y: my - mSize * 0.5, width: mSize, height: mSize)), with: .color(Color(hex: "#E0E7FF").opacity(0.36)))
        }
        _ = planetRect
    }

    // MARK: - Tier XIV: Midnight City (Layered Skyscrapers + Lit Windows + Rain + Horizon Glow)
    private func drawMidnightCity(in context: inout GraphicsContext, size: CGSize, time t: Double, accent: Color, secondary: Color) {
        let w = size.width
        let h = size.height

        drawStars(in: &context, size: size, time: t, count: 16, speed: 0, accent: secondary, secondary: .white, maxAlpha: 0.24)

        // Subtle warm/cool horizon city haze
        context.fill(
            Path(CGRect(x: 0, y: h * 0.55, width: w, height: h * 0.45)),
            with: .linearGradient(
                Gradient(colors: [Color.clear, accent.opacity(0.11), secondary.opacity(0.14)]),
                startPoint: CGPoint(x: w * 0.5, y: h * 0.55),
                endPoint: CGPoint(x: w * 0.5, y: h)
            )
        )

        // Back distant silhouettes
        let backTowers: [(Double, Double, Double)] = [
            (0.02, 0.14, 0.48), (0.18, 0.16, 0.40), (0.38, 0.12, 0.44), (0.54, 0.18, 0.36), (0.76, 0.16, 0.45), (0.90, 0.12, 0.52)
        ]
        for b in backTowers {
            let r = CGRect(x: b.0 * w, y: b.2 * h, width: b.1 * w, height: h * (1.0 - b.2))
            context.fill(Path(r), with: .color(Color.black.opacity(0.38)))
        }

        // Foreground architectural skyline with lit window grids & rooftop beacons
        let frontTowers: [(Double, Double, Double, Bool)] = [
            (0.00, 0.12, 0.62, false), (0.10, 0.14, 0.51, true), (0.23, 0.11, 0.60, false),
            (0.33, 0.15, 0.43, true), (0.47, 0.12, 0.55, false), (0.58, 0.16, 0.39, true),
            (0.73, 0.13, 0.53, false), (0.85, 0.16, 0.59, true)
        ]
        for (idx, tower) in frontTowers.enumerated() {
            let bx = tower.0 * w
            let bw = tower.1 * w
            let by = tower.2 * h
            let rect = CGRect(x: bx, y: by, width: bw + 1, height: h - by)
            context.fill(Path(rect), with: .color(Color.black.opacity(0.72)))
            context.stroke(Path(rect), with: .color(accent.opacity(0.14)), lineWidth: 0.6)

            let cols = max(2, Int(bw / 7.5))
            let rows = max(3, Int((h - by) / 9.5))
            for r in 0..<min(rows, 14) {
                for c in 0..<min(cols, 5) {
                    let hHash = (idx * 29 + r * 19 + c * 11) % 9
                    if hHash == 0 || hHash == 3 || hHash == 5 {
                        let wx = bx + 3.0 + Double(c) * ((bw - 6.0) / Double(max(1, cols)))
                        let wy = by + 5.0 + Double(r) * 9.0
                        if wx + 2.5 < bx + bw && wy + 3.5 < h - 4 {
                            let isGold = (hHash == 0)
                            let flicker = 0.72 + 0.28 * sin(t * 0.9 + Double(idx + r * 2))
                            context.fill(
                                Path(CGRect(x: wx, y: wy, width: 2.2, height: 3.0)),
                                with: .color((isGold ? secondary : accent).opacity(0.24 * flicker))
                            )
                        }
                    }
                }
            }

            // Antenna spire + softly pulsing red aviation warning light
            if tower.3 {
                let ax = bx + bw * 0.5
                var spire = Path()
                spire.move(to: CGPoint(x: ax, y: by))
                spire.addLine(to: CGPoint(x: ax, y: by - 14))
                context.stroke(spire, with: .color(accent.opacity(0.22)), lineWidth: 0.8)
                let pulse = 0.2 + 0.8 * max(0, sin(t * 2.4 + Double(idx)))
                context.fill(Path(ellipseIn: CGRect(x: ax - 1.6, y: by - 16, width: 3.2, height: 3.2)), with: .color(Color(hex: "#FF2E63").opacity(0.55 * pulse)))
            }
        }

        drawRain(in: &context, size: size, time: t, color: accent.opacity(0.17), count: 26)
    }

    // MARK: - Tier XV: Cyberpunk 2099 (Megatowers + Flying Traffic Light Trails + Hologram Grid)
    private func drawCyberpunk2099(in context: inout GraphicsContext, size: CGSize, time t: Double, accent: Color, secondary: Color) {
        let w = size.width
        let h = size.height

        // Subtle holographic hex/grid scan in upper sky
        for row in 0..<5 {
            let y = Double(row + 1) * (h * 0.11)
            let scanAlpha = (row == Int(t * 2.0) % 5) ? 0.12 : 0.04
            var scanLine = Path()
            scanLine.move(to: CGPoint(x: 0, y: y))
            scanLine.addLine(to: CGPoint(x: w, y: y))
            context.stroke(scanLine, with: .color(accent.opacity(scanAlpha)), lineWidth: 0.7)
        }

        // Cyberpunk megastructures on left & right framing a neon canyon
        let megas: [(Double, Double, Double, Color)] = [
            (0.00, 0.18, 0.34, accent),
            (0.16, 0.14, 0.52, secondary),
            (0.68, 0.14, 0.48, accent),
            (0.80, 0.20, 0.30, secondary),
            (0.36, 0.28, 0.64, accent)
        ]
        for (idx, m) in megas.enumerated() {
            let rx = m.0 * w
            let rw = m.1 * w
            let ry = m.2 * h
            let rect = CGRect(x: rx, y: ry, width: rw, height: h - ry)
            context.fill(Path(rect), with: .color(Color.black.opacity(0.70)))
            // Glowing vertical cyber signage strips
            let stripX = idx % 2 == 0 ? rx + rw - 3.5 : rx + 2.0
            let glow = 0.55 + 0.45 * sin(t * 2.1 + Double(idx))
            context.fill(Path(CGRect(x: stripX, y: ry + 8, width: 1.8, height: min(54, (h - ry) * 0.55))), with: .color(m.3.opacity(0.28 * glow)))
        }

        // Smooth flying spinner traffic light-trails across the skyway lanes!
        for lane in 0..<6 {
            let leftToRight = (lane % 2 == 0)
            let speed = 0.18 + Double(lane % 3) * 0.08
            let offset = Double(lane) * 0.29
            let frac = (t * speed + offset).truncatingRemainder(dividingBy: 1.35) - 0.18
            let xHead = leftToRight ? frac * w : (1.0 - frac) * w
            let xTail = xHead + (leftToRight ? -24.0 : 24.0)
            let y = (0.28 + Double(lane) * 0.075) * h
            let col = leftToRight ? accent : secondary
            var trail = Path()
            trail.move(to: CGPoint(x: xTail, y: y))
            trail.addLine(to: CGPoint(x: xHead, y: y))
            context.stroke(trail, with: .color(col.opacity(0.28)), lineWidth: 1.4)
            context.fill(Path(ellipseIn: CGRect(x: xHead - 1.5, y: y - 1.5, width: 3, height: 3)), with: .color(.white.opacity(0.45)))
        }

        drawRain(in: &context, size: size, time: t * 1.15, color: secondary.opacity(0.15), count: 22)
    }

    // MARK: - Tier XVI: Singularity (Gravitational-Lensed Black Hole)
    private func drawBlackHoleSingularity(in context: inout GraphicsContext, size: CGSize, time t: Double, accent: Color, secondary: Color) {
        let w = size.width
        let h = size.height
        let cx = w * 0.5
        let cy = h * 0.44
        let rCore = min(w, h) * 0.145

        drawStars(in: &context, size: size, time: t, count: 24, speed: 0.02, accent: secondary, secondary: .white, maxAlpha: 0.25)

        // Einstein gravitational lensing upper & lower halo bending light around shadow sphere
        context.stroke(
            Path(ellipseIn: CGRect(x: cx - rCore * 1.16, y: cy - rCore * 1.16, width: rCore * 2.32, height: rCore * 2.32)),
            with: .color(accent.opacity(0.26)),
            lineWidth: 3.0
        )

        // Inward spiraling accretion particles
        for i in 0..<28 {
            let phase = (t * 0.35 + Double(i) * 0.17).truncatingRemainder(dividingBy: 1.0)
            let angle = Double(i) * 0.72 + t * 1.15
            let dist = rCore * (1.1 + (1.0 - phase) * 1.55)
            let px = cx + cos(angle) * dist
            let py = cy + sin(angle) * dist * 0.36
            let col = i % 3 == 0 ? secondary : accent
            let sz = 1.4 + phase * 1.1
            context.fill(Path(ellipseIn: CGRect(x: px - sz * 0.5, y: py - sz * 0.5, width: sz, height: sz)), with: .color(col.opacity((1.0 - phase) * 0.36)))
        }

        // Event Horizon deep void shadow sphere
        let coreRect = CGRect(x: cx - rCore, y: cy - rCore, width: rCore * 2, height: rCore * 2)
        context.fill(Path(ellipseIn: coreRect), with: .color(.black))
        context.stroke(Path(ellipseIn: coreRect), with: .color(accent.opacity(0.32)), lineWidth: 1.2)

        // Front bright relativistic Doppler accretion disk across center
        let diskRect = CGRect(x: cx - rCore * 2.25, y: cy - rCore * 0.30, width: rCore * 4.5, height: rCore * 0.60)
        context.stroke(
            Path(ellipseIn: diskRect),
            with: .linearGradient(
                Gradient(colors: [Color(hex: "#FDE68A").opacity(0.45), accent.opacity(0.32), secondary.opacity(0.16)]),
                startPoint: CGPoint(x: diskRect.minX, y: cy),
                endPoint: CGPoint(x: diskRect.maxX, y: cy)
            ),
            lineWidth: 2.4
        )
    }

    // MARK: - Tier XVII: Astral Geometry (Counter-Rotating Sacred Mandala Lattice)
    private func drawAstralMandala(in context: inout GraphicsContext, size: CGSize, time t: Double, accent: Color, secondary: Color) {
        let cx = size.width * 0.5
        let cy = size.height * 0.45
        let maxR = min(size.width, size.height) * 0.38
        let breath = 0.94 + 0.06 * sin(t * 1.1)

        for ring in 0..<4 {
            let sides = [6, 8, 6, 12][ring]
            let r = maxR * ([0.95, 0.72, 0.50, 0.30][ring]) * breath
            let rot = t * (ring % 2 == 0 ? 0.22 : -0.31) + Double(ring) * 0.4
            let col = ring % 2 == 0 ? accent : secondary
            var poly = Path()
            for v in 0...sides {
                let a = rot + (Double(v) / Double(sides)) * .pi * 2.0
                let pt = CGPoint(x: cx + cos(a) * r, y: cy + sin(a) * r)
                if v == 0 { poly.move(to: pt) } else { poly.addLine(to: pt) }
                if v < sides && ring < 2 {
                    var spoke = Path()
                    spoke.move(to: CGPoint(x: cx, y: cy))
                    spoke.addLine(to: pt)
                    context.stroke(spoke, with: .color(col.opacity(0.08)), lineWidth: 0.7)
                    context.fill(Path(ellipseIn: CGRect(x: pt.x - 1.5, y: pt.y - 1.5, width: 3, height: 3)), with: .color(col.opacity(0.28)))
                }
            }
            context.stroke(poly, with: .color(col.opacity(0.22)), lineWidth: 1.0)
        }
    }

    // MARK: - Tier XVIII: Midnight Tempest (Storm Clouds + Gale Rain + Forked Lightning)
    private func drawTempestLightning(in context: inout GraphicsContext, size: CGSize, time t: Double, accent: Color, secondary: Color) {
        let w = size.width
        let h = size.height

        drawRain(in: &context, size: size, time: t * 1.45, color: accent.opacity(0.18), count: 32)

        // Periodic subtle forked lightning flash every ~4.6 seconds
        let cycle = t.truncatingRemainder(dividingBy: 4.6)
        let isStrike = cycle < 0.28
        let strikeAlpha = isStrike ? sin((cycle / 0.28) * .pi) : 0.0

        if strikeAlpha > 0.02 {
            // Soft ambient cloud illumination
            context.fill(
                Path(CGRect(x: 0, y: 0, width: w, height: h * 0.45)),
                with: .linearGradient(
                    Gradient(colors: [secondary.opacity(0.16 * strikeAlpha), Color.clear]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: 0, y: h * 0.45)
                )
            )

            let seedShift = floor(t / 4.6)
            let startX = w * (0.28 + abs(sin(seedShift * 17.3)).truncatingRemainder(dividingBy: 0.46))
            var bolt = Path()
            bolt.move(to: CGPoint(x: startX, y: 0))
            let segs: [(Double, Double)] = [(-14, 0.14), (18, 0.27), (-22, 0.41), (12, 0.56), (-8, 0.71)]
            var curX = startX
            for (dx, yFrac) in segs {
                curX += dx
                bolt.addLine(to: CGPoint(x: curX, y: yFrac * h))
                if abs(dx) > 15 {
                    var branch = Path()
                    branch.move(to: CGPoint(x: curX, y: yFrac * h))
                    branch.addLine(to: CGPoint(x: curX + dx * 1.4, y: (yFrac + 0.13) * h))
                    context.stroke(branch, with: .color(accent.opacity(0.45 * strikeAlpha)), lineWidth: 0.9)
                }
            }
            context.stroke(bolt, with: .color(.white.opacity(0.65 * strikeAlpha)), lineWidth: 1.6)
        }
    }

    // MARK: - Tier XIX: Chrono Core (Rotating Mechanical / Plasma Gyroscope Rings)
    private func drawChronoCore(in context: inout GraphicsContext, size: CGSize, time t: Double, accent: Color, secondary: Color) {
        let cx = size.width * 0.5
        let cy = size.height * 0.46
        let maxR = min(size.width, size.height) * 0.40

        for idx in 0..<3 {
            let r = maxR * ([0.95, 0.70, 0.45][idx])
            let speed = [0.28, -0.45, 0.68][idx]
            let startDeg = (t * speed * 60.0).truncatingRemainder(dividingBy: 360.0)
            let col = idx % 2 == 0 ? secondary : accent

            // Segmented precision arc gauges
            for seg in 0..<3 {
                let sA = Angle.degrees(startDeg + Double(seg) * 120.0)
                let eA = Angle.degrees(startDeg + Double(seg) * 120.0 + 76.0)
                var arc = Path()
                arc.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: sA, endAngle: eA, clockwise: false)
                context.stroke(arc, with: .color(col.opacity(0.24)), lineWidth: idx == 0 ? 1.5 : 1.1)
            }

            // Precision tick marks on outer ring
            if idx == 0 {
                for tick in 0..<24 {
                    let a = Angle.degrees(startDeg * 0.5 + Double(tick) * 15.0).radians
                    var tp = Path()
                    tp.move(to: CGPoint(x: cx + cos(a) * (r + 3), y: cy + sin(a) * (r + 3)))
                    tp.addLine(to: CGPoint(x: cx + cos(a) * (r + 7), y: cy + sin(a) * (r + 7)))
                    context.stroke(tp, with: .color(accent.opacity(tick % 3 == 0 ? 0.25 : 0.10)), lineWidth: 0.8)
                }
            }
        }
    }

    // MARK: - Tier XX: Apex Supernova (Constellation Web + Prismatic Cosmic Torus)
    private func drawApexSupernova(in context: inout GraphicsContext, size: CGSize, time t: Double, accent: Color, secondary: Color) {
        let w = size.width
        let h = size.height
        let prism: [Color] = [Color(hex: "#FF0D72"), Color(hex: "#FFE138"), Color(hex: "#0DC2FF"), Color(hex: "#0DFF72"), Color(hex: "#F538FF")]

        // Gentle expanding prismatic supernova shockwave rings
        for wave in 0..<2 {
            let phase = (t * 0.22 + Double(wave) * 0.5).truncatingRemainder(dividingBy: 1.0)
            let r = min(w, h) * (0.12 + phase * 0.44)
            let alpha = (1.0 - phase) * 0.18
            let rect = CGRect(x: w * 0.5 - r, y: h * 0.45 - r, width: r * 2, height: r * 2)
            context.stroke(Path(ellipseIn: rect), with: .color(prism[wave % prism.count].opacity(alpha)), lineWidth: 1.5)
        }

        // Dynamic drifting constellation nodes connected by crystalline filaments
        var nodes: [CGPoint] = []
        for i in 0..<12 {
            let bx = abs(sin(Double(i) * 31.7) * 419.1).truncatingRemainder(dividingBy: 1.0)
            let by = abs(cos(Double(i) * 53.9) * 297.3).truncatingRemainder(dividingBy: 1.0)
            let x = (0.08 + bx * 0.84) * w + sin(t * 0.45 + Double(i)) * 8.0
            let y = (0.08 + by * 0.84) * h + cos(t * 0.38 + Double(i) * 1.4) * 8.0
            let pt = CGPoint(x: x, y: y)
            nodes.append(pt)
            let col = prism[i % prism.count]
            context.fill(Path(ellipseIn: CGRect(x: pt.x - 1.6, y: pt.y - 1.6, width: 3.2, height: 3.2)), with: .color(col.opacity(0.38)))
        }
        let thresh = min(w, h) * 0.34
        for a in 0..<nodes.count {
            for b in (a + 1)..<nodes.count {
                let dx = nodes[a].x - nodes[b].x
                let dy = nodes[a].y - nodes[b].y
                let dist = hypot(dx, dy)
                if dist < thresh {
                    let frac = (1.0 - dist / thresh) * 0.16
                    var edge = Path()
                    edge.move(to: nodes[a])
                    edge.addLine(to: nodes[b])
                    context.stroke(edge, with: .color(prism[(a + b) % prism.count].opacity(frac)), lineWidth: 0.7)
                }
            }
        }
    }

    // MARK: - Shared Subtle Atmospheric Helpers
    private func drawStars(in context: inout GraphicsContext, size: CGSize, time t: Double, count: Int, speed: Double, accent: Color, secondary: Color, maxAlpha: Double) {
        let w = size.width
        let h = size.height
        for i in 0..<count {
            let seed1 = abs(sin(Double(i) * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1.0)
            let seed2 = abs(cos(Double(i) * 78.233) * 19341.123).truncatingRemainder(dividingBy: 1.0)
            let yFrac = (seed2 + t * (speed + Double(i % 3) * 0.012)).truncatingRemainder(dividingBy: 1.0)
            let starSize = 1.0 + Double(i % 3) * 0.65
            let twinkle = 0.4 + 0.6 * (0.5 + 0.5 * sin(t * 2.1 + Double(i)))
            let color = (i % 3 == 0) ? accent : (i % 3 == 1 ? secondary : .white)
            context.fill(Path(ellipseIn: CGRect(x: seed1 * w, y: yFrac * h, width: starSize, height: starSize)), with: .color(color.opacity(twinkle * maxAlpha)))
        }
    }

    private func drawRain(in context: inout GraphicsContext, size: CGSize, time t: Double, color: Color, count: Int) {
        let w = size.width
        let h = size.height
        for i in 0..<count {
            let seedX = abs(sin(Double(i) * 41.3) * 719.2).truncatingRemainder(dividingBy: 1.0)
            let seedY = abs(cos(Double(i) * 23.7) * 419.1).truncatingRemainder(dividingBy: 1.0)
            let speed = 0.52 + Double(i % 3) * 0.14
            let prog = (seedY + t * speed).truncatingRemainder(dividingBy: 1.15)
            let y = (prog - 0.1) * h
            let x = seedX * w - prog * 16.0
            var streak = Path()
            streak.move(to: CGPoint(x: x, y: y))
            streak.addLine(to: CGPoint(x: x - 3.0, y: y + 10.0))
            context.stroke(streak, with: .color(color), lineWidth: 0.7)
        }
    }
}

struct ThemeWindowRim: View {
    let theme: StackerThemeID

    var body: some View {
        let spec = theme.spec
        let lineWidth: CGFloat = spec.isAnimated ? 1.4 : 1.2
        let inset = lineWidth / 2.0

        if theme == .pureClassic {
            EmptyView()
        } else if theme == .apexHologram {
            RoundedRectangle(cornerRadius: 12)
                .inset(by: inset)
                .stroke(
                    LinearGradient(
                        colors: [Color(hex: "#FF0D72"), Color(hex: "#FFE138"), Color(hex: "#0DC2FF"), Color(hex: "#0DFF72"), Color(hex: "#F538FF")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ).opacity(0.68),
                    lineWidth: 1.6
                )
                .allowsHitTesting(false)
        } else {
            RoundedRectangle(cornerRadius: 12)
                .inset(by: inset)
                .stroke(
                    LinearGradient(
                        colors: [spec.accentColor.opacity(0.55), spec.secondaryAccentColor.opacity(0.42)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: lineWidth
                )
                .allowsHitTesting(false)
        }
    }
}
