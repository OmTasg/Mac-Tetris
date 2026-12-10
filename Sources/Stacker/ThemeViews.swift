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

    /// Ensures light or vivid theme accent buttons always have readable text contrast.
    var buttonForegroundColor: Color {
        switch accentHex.uppercased() {
        case "#FF2A85", "#FF3CAC", "#FF5722":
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

            // Toned-down atmospheric glow so themes remain refined and non-distracting
            if theme != .pureClassic {
                RadialGradient(
                    colors: [spec.accentColor.opacity(0.16), Color.clear],
                    center: .topTrailing,
                    startRadius: 8,
                    endRadius: 240
                )
                RadialGradient(
                    colors: [spec.secondaryAccentColor.opacity(0.13), Color.clear],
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
                            drawBackdropPattern(kind: spec.animationKind, spec: spec, time: t, in: &context, size: size)
                        }
                    }
                } else {
                    Canvas { context, size in
                        drawBackdropPattern(kind: spec.animationKind, spec: spec, time: 2.4, in: &context, size: size)
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .allowsHitTesting(false)
    }

    private func drawBackdropPattern(
        kind: ThemeAnimationKind,
        spec: StackerThemeSpec,
        time t: Double,
        in context: inout GraphicsContext,
        size: CGSize
    ) {
        let accent = spec.accentColor
        let secondary = spec.secondaryAccentColor
        let w = size.width
        let h = size.height

        switch kind {
        case .none:
            break

        case .staticCity:
            drawCitySkyline(in: &context, size: size, accent: accent, secondary: secondary, time: 0, animatedBeacons: false)

        case .staticSpace:
            drawStarField(in: &context, size: size, accent: accent, secondary: secondary, count: 34, speedMultiplier: 0, time: 0, streakFactor: 0)

        case .staticOrbit:
            drawOrbitalEarth(in: &context, size: size, accent: accent, secondary: secondary, sweepTime: nil)

        case .cyberPulse:
            let sweep = (t * 0.24).truncatingRemainder(dividingBy: 1.0)
            let xOff = (sweep * 2.2 - 0.6) * w
            var beam = Path()
            beam.move(to: CGPoint(x: xOff - 36, y: 0))
            beam.addLine(to: CGPoint(x: xOff + 24, y: 0))
            beam.addLine(to: CGPoint(x: xOff - 84, y: h))
            beam.addLine(to: CGPoint(x: xOff - 144, y: h))
            beam.closeSubpath()
            context.fill(beam, with: .color(accent.opacity(0.08)))

            let pulse = 0.5 + 0.5 * sin(t * 2.0)
            let radius = min(w, h) * (0.28 + 0.12 * pulse)
            let ringRect = CGRect(x: w * 0.5 - radius, y: h * 0.45 - radius, width: radius * 2, height: radius * 2)
            context.stroke(Path(ellipseIn: ringRect), with: .color(secondary.opacity(0.11 + 0.08 * pulse)), lineWidth: 1.2)

        case .synthwaveGrid:
            let horizonY = h * 0.48
            let sunR = min(w, h) * 0.19
            let sunRect = CGRect(x: w * 0.5 - sunR, y: horizonY - sunR * 0.85, width: sunR * 2, height: sunR * 2)
            context.fill(
                Path(ellipseIn: sunRect),
                with: .linearGradient(
                    Gradient(colors: [Color(hex: "#FFD166").opacity(0.32), accent.opacity(0.22), Color.clear]),
                    startPoint: CGPoint(x: w * 0.5, y: sunRect.minY),
                    endPoint: CGPoint(x: w * 0.5, y: sunRect.maxY)
                )
            )
            var hLine = Path()
            hLine.move(to: CGPoint(x: 0, y: horizonY))
            hLine.addLine(to: CGPoint(x: w, y: horizonY))
            context.stroke(hLine, with: .color(accent.opacity(0.30)), lineWidth: 1.0)

            for i in -6...6 {
                var ray = Path()
                ray.move(to: CGPoint(x: w * 0.5 + Double(i) * (w * 0.055), y: horizonY))
                ray.addLine(to: CGPoint(x: w * 0.5 + Double(i) * (w * 0.24), y: h))
                context.stroke(ray, with: .color(secondary.opacity(0.16)), lineWidth: 0.8)
            }
            let speed = (t * 0.42).truncatingRemainder(dividingBy: 1.0)
            for j in 0..<8 {
                let linear = (Double(j) + speed) / 8.0
                let eased = pow(linear, 1.85)
                let y = horizonY + eased * (h - horizonY)
                var bar = Path()
                bar.move(to: CGPoint(x: 0, y: y))
                bar.addLine(to: CGPoint(x: w, y: y))
                context.stroke(bar, with: .color(accent.opacity(0.09 + 0.17 * eased)), lineWidth: 0.85)
            }

        case .starwarp:
            drawStarField(in: &context, size: size, accent: accent, secondary: secondary, count: 38, speedMultiplier: 1.0, time: t, streakFactor: 3.4)

        case .digitalCascade:
            let cols = 15
            let colW = w / Double(cols)
            for c in 0..<cols {
                let phase = abs(sin(Double(c) * 45.123) * 981.3).truncatingRemainder(dividingBy: 1.0)
                let speed = 0.18 + Double(c % 5) * 0.042
                let headY = ((phase + t * speed).truncatingRemainder(dividingBy: 1.3) - 0.15) * h
                let x = (Double(c) + 0.5) * colW
                for seg in 0..<6 {
                    let sy = headY - Double(seg) * 9.5
                    guard sy > -10 && sy < h + 10 else { continue }
                    let alpha = max(0, (1.0 - Double(seg) / 6.0) * 0.22)
                    let block = CGRect(x: x - 1.75, y: sy, width: 3.5, height: 5.5)
                    context.fill(Path(roundedRect: block, cornerRadius: 1.0), with: .color(seg == 0 ? secondary.opacity(alpha * 1.25) : accent.opacity(alpha)))
                }
            }

        case .rainyNightCity:
            drawStarField(in: &context, size: size, accent: secondary, secondary: .white, count: 14, speedMultiplier: 0, time: t, streakFactor: 0)
            drawCitySkyline(in: &context, size: size, accent: accent, secondary: secondary, time: t, animatedBeacons: true)
            drawRainStreaks(in: &context, size: size, time: t, color: accent.opacity(0.18), count: 24)

        case .cosmicNebula:
            drawStarField(in: &context, size: size, accent: accent, secondary: secondary, count: 30, speedMultiplier: 0.25, time: t, streakFactor: 0.4)
            drawWaveRibbon(in: &context, size: size, time: t * 0.5, yCenter: h * 0.34, amp: h * 0.10, freq: 1.5, speed: 0.55, color: accent.opacity(0.13))
            drawWaveRibbon(in: &context, size: size, time: t * 0.5 + 1.8, yCenter: h * 0.56, amp: h * 0.11, freq: 1.2, speed: -0.45, color: secondary.opacity(0.11))

            // Subtle ringed planet silhouette in upper-right distance
            let px = w * 0.72
            let py = h * 0.28 + sin(t * 0.6) * 2.5
            let pr = min(w, h) * 0.11
            let pRect = CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)
            context.fill(
                Path(ellipseIn: pRect),
                with: .linearGradient(
                    Gradient(colors: [accent.opacity(0.24), Color.black.opacity(0.65)]),
                    startPoint: CGPoint(x: pRect.minX, y: pRect.minY),
                    endPoint: CGPoint(x: pRect.maxX, y: pRect.maxY)
                )
            )
            var ring = Path()
            ring.addEllipse(in: CGRect(x: px - pr * 1.65, y: py - pr * 0.32, width: pr * 3.3, height: pr * 0.64))
            context.stroke(ring, with: .color(secondary.opacity(0.26)), lineWidth: 1.1)

        case .cyberAlley:
            drawCitySkyline(in: &context, size: size, accent: accent, secondary: secondary, time: t, animatedBeacons: true)
            // Soft cyber vertical neon light strips on building edges
            for idx in 0..<4 {
                let rx = [0.16, 0.38, 0.66, 0.87][idx] * w
                let pulse = 0.5 + 0.5 * sin(t * 2.2 + Double(idx) * 1.5)
                let col = idx % 2 == 0 ? accent : secondary
                let signRect = CGRect(x: rx, y: h * 0.52, width: 2.0, height: h * 0.18)
                context.fill(Path(signRect), with: .color(col.opacity(0.14 + 0.16 * pulse)))
            }
            drawRainStreaks(in: &context, size: size, time: t * 1.15, color: secondary.opacity(0.20), count: 28)

        case .eventHorizon:
            let cx = w * 0.5
            let cy = h * 0.44
            let rCore = min(w, h) * 0.14
            // Swirling accretion orbit particles
            for i in 0..<26 {
                let angle = t * (0.55 + Double(i % 3) * 0.12) + Double(i) * (.pi * 2.0 / 26.0)
                let orbitR = min(w, h) * (0.18 + Double(i % 4) * 0.065)
                let x = cx + cos(angle) * orbitR
                let y = cy + sin(angle) * orbitR * 0.46
                let sz = 1.6 + Double(i % 3) * 0.8
                let c = i % 2 == 0 ? accent : secondary
                context.fill(Path(ellipseIn: CGRect(x: x - sz * 0.5, y: y - sz * 0.5, width: sz, height: sz)), with: .color(c.opacity(0.32)))
            }
            // Inner golden photon ring + dark singularity core
            context.stroke(
                Path(ellipseIn: CGRect(x: cx - rCore * 1.32, y: cy - rCore * 0.58, width: rCore * 2.64, height: rCore * 1.16)),
                with: .color(accent.opacity(0.30)),
                lineWidth: 1.5
            )
            context.fill(Path(ellipseIn: CGRect(x: cx - rCore, y: cy - rCore, width: rCore * 2, height: rCore * 2)), with: .color(Color.black.opacity(0.88)))
            context.stroke(Path(ellipseIn: CGRect(x: cx - rCore, y: cy - rCore, width: rCore * 2, height: rCore * 2)), with: .color(accent.opacity(0.28)), lineWidth: 1.2)

        case .auroraWaves:
            drawStarField(in: &context, size: size, accent: accent, secondary: .white, count: 18, speedMultiplier: 0, time: t, streakFactor: 0)
            drawWaveRibbon(in: &context, size: size, time: t, yCenter: h * 0.28, amp: h * 0.10, freq: 1.7, speed: 0.72, color: accent.opacity(0.15))
            drawWaveRibbon(in: &context, size: size, time: t + 1.4, yCenter: h * 0.48, amp: h * 0.12, freq: 1.3, speed: -0.58, color: secondary.opacity(0.13))

        case .risingEmbers:
            for i in 0..<24 {
                let s1 = abs(sin(Double(i) * 91.7) * 513.2).truncatingRemainder(dividingBy: 1.0)
                let speed = 0.09 + Double(i % 4) * 0.032
                let progress = (s1 + t * speed).truncatingRemainder(dividingBy: 1.0)
                let y = (1.0 - progress) * h
                let baseX = abs(cos(Double(i) * 33.9) * 197.4).truncatingRemainder(dividingBy: 1.0) * w
                let x = baseX + sin(t * 1.8 + Double(i)) * 10.0
                let sizePx = (1.8 + Double(i % 3) * 0.9) * (1.0 - progress * 0.45)
                let alpha = sin(progress * .pi) * 0.38
                let rect = CGRect(x: x, y: y, width: sizePx, height: sizePx)
                context.fill(Path(ellipseIn: rect), with: .color((i % 2 == 0 ? accent : secondary).opacity(alpha)))
            }

        case .orbitalStation:
            drawOrbitalEarth(in: &context, size: size, accent: secondary, secondary: accent, sweepTime: t)
            for band in 0..<2 {
                let phase = ((t * 0.18 + Double(band) * 0.48).truncatingRemainder(dividingBy: 1.0))
                let xStart = (phase * 1.8 - 0.4) * w
                var p = Path()
                p.move(to: CGPoint(x: xStart, y: 0))
                p.addLine(to: CGPoint(x: xStart + 36, y: 0))
                p.addLine(to: CGPoint(x: xStart - 30, y: h))
                p.addLine(to: CGPoint(x: xStart - 66, y: h))
                p.closeSubpath()
                context.fill(p, with: .color((band == 0 ? accent : secondary).opacity(0.08)))
            }

        case .apexHologram:
            let colors: [Color] = [Color(hex: "#FF0D72"), Color(hex: "#FFE138"), Color(hex: "#0DC2FF"), Color(hex: "#0DFF72"), Color(hex: "#F538FF")]
            for (idx, col) in colors.enumerated() {
                drawWaveRibbon(
                    in: &context,
                    size: size,
                    time: t + Double(idx) * 0.9,
                    yCenter: h * (0.20 + Double(idx) * 0.15),
                    amp: h * 0.08,
                    freq: 1.5 + Double(idx) * 0.22,
                    speed: idx % 2 == 0 ? 0.72 : -0.62,
                    color: col.opacity(0.11)
                )
            }
            drawStarField(in: &context, size: size, accent: accent, secondary: secondary, count: 18, speedMultiplier: 0.15, time: t, streakFactor: 0)
        }
    }

    private func drawStarField(
        in context: inout GraphicsContext,
        size: CGSize,
        accent: Color,
        secondary: Color,
        count: Int,
        speedMultiplier: Double,
        time t: Double,
        streakFactor: Double
    ) {
        let w = size.width
        let h = size.height
        for i in 0..<count {
            let seed1 = sin(Double(i) * 12.9898) * 43758.5453
            let seed2 = cos(Double(i) * 78.233) * 19341.123
            let rx = abs(seed1.truncatingRemainder(dividingBy: 1.0))
            let baseY = abs(seed2.truncatingRemainder(dividingBy: 1.0))
            let speed = (0.05 + Double(i % 4) * 0.038) * speedMultiplier
            let yFrac = (baseY + t * speed).truncatingRemainder(dividingBy: 1.0)
            let starSize = 1.1 + Double(i % 3) * 0.7
            let twinkle = 0.35 + 0.55 * (0.5 + 0.5 * sin(t * 2.4 + Double(i)))
            let color = (i % 3 == 0) ? accent : (i % 3 == 1 ? secondary : .white)
            let rect = CGRect(x: rx * w, y: yFrac * h, width: starSize, height: starSize * (1.0 + speed * streakFactor * 5.0))
            context.fill(Path(roundedRect: rect, cornerRadius: starSize * 0.5), with: .color(color.opacity(twinkle * 0.42)))
        }
    }

    private func drawCitySkyline(
        in context: inout GraphicsContext,
        size: CGSize,
        accent: Color,
        secondary: Color,
        time t: Double,
        animatedBeacons: Bool
    ) {
        let w = size.width
        let h = size.height
        // Normalized (xStart, width, topYFrac) skyline towers
        let buildings: [(Double, Double, Double)] = [
            (0.00, 0.11, 0.72), (0.09, 0.13, 0.58), (0.20, 0.10, 0.68),
            (0.28, 0.14, 0.50), (0.40, 0.11, 0.62), (0.49, 0.13, 0.46),
            (0.60, 0.10, 0.66), (0.68, 0.14, 0.54), (0.80, 0.11, 0.63), (0.89, 0.12, 0.70)
        ]

        for (idx, b) in buildings.enumerated() {
            let bx = b.0 * w
            let bw = b.1 * w
            let by = b.2 * h
            let rect = CGRect(x: bx, y: by, width: bw + 1, height: h - by)
            context.fill(Path(rect), with: .color(Color.black.opacity(0.62)))
            context.stroke(Path(rect), with: .color(accent.opacity(0.14)), lineWidth: 0.6)

            // Lit windows grid
            let cols = max(2, Int(bw / 8.0))
            let rows = max(3, Int((h - by) / 10.0))
            for r in 0..<min(rows, 10) {
                for c in 0..<min(cols, 4) {
                    let hash = (idx * 31 + r * 17 + c * 13) % 7
                    if hash == 0 || hash == 2 {
                        let wx = bx + 3.0 + Double(c) * (bw - 6.0) / Double(max(1, cols))
                        let wy = by + 4.0 + Double(r) * 9.0
                        if wx + 2.5 < bx + bw && wy + 3.0 < h {
                            let winColor = (hash == 0) ? secondary : accent
                            context.fill(Path(CGRect(x: wx, y: wy, width: 2.2, height: 3.2)), with: .color(winColor.opacity(0.26)))
                        }
                    }
                }
            }

            // Rooftop beacon on tallest towers
            if animatedBeacons && (idx == 3 || idx == 5 || idx == 7) {
                let blink = 0.25 + 0.75 * max(0, sin(t * 2.6 + Double(idx)))
                let bxPos = bx + bw * 0.5
                context.fill(Path(ellipseIn: CGRect(x: bxPos - 1.5, y: by - 4, width: 3, height: 3)), with: .color(accent.opacity(0.45 * blink)))
            }
        }
    }

    private func drawRainStreaks(in context: inout GraphicsContext, size: CGSize, time t: Double, color: Color, count: Int) {
        let w = size.width
        let h = size.height
        for i in 0..<count {
            let seedX = abs(sin(Double(i) * 41.3) * 719.2).truncatingRemainder(dividingBy: 1.0)
            let seedY = abs(cos(Double(i) * 23.7) * 419.1).truncatingRemainder(dividingBy: 1.0)
            let speed = 0.55 + Double(i % 3) * 0.16
            let prog = (seedY + t * speed).truncatingRemainder(dividingBy: 1.15)
            let y = (prog - 0.1) * h
            let x = seedX * w - prog * 18.0
            var streak = Path()
            streak.move(to: CGPoint(x: x, y: y))
            streak.addLine(to: CGPoint(x: x - 3.5, y: y + 11.0))
            context.stroke(streak, with: .color(color), lineWidth: 0.75)
        }
    }

    private func drawOrbitalEarth(in context: inout GraphicsContext, size: CGSize, accent: Color, secondary: Color, sweepTime: Double?) {
        let w = size.width
        let h = size.height
        let radius = max(w, h) * 0.85
        let arcRect = CGRect(x: w * 0.5 - radius, y: h * 0.76, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: arcRect), with: .color(Color.black.opacity(0.68)))
        context.stroke(Path(ellipseIn: arcRect), with: .color(accent.opacity(0.32)), lineWidth: 2.2)
        context.stroke(Path(ellipseIn: arcRect.insetBy(dx: -3, dy: -3)), with: .color(secondary.opacity(0.14)), lineWidth: 3.0)
        if let t = sweepTime {
            let twinkle = 0.35 + 0.45 * sin(t * 2.0)
            drawStarField(in: &context, size: size, accent: secondary, secondary: .white, count: 16, speedMultiplier: 0.08, time: t, streakFactor: 0)
            context.fill(Path(ellipseIn: CGRect(x: w * 0.76, y: h * 0.22, width: 3.5, height: 3.5)), with: .color(accent.opacity(twinkle * 0.45)))
        } else {
            drawStarField(in: &context, size: size, accent: secondary, secondary: .white, count: 16, speedMultiplier: 0, time: 0, streakFactor: 0)
        }
    }

    private func drawWaveRibbon(
        in context: inout GraphicsContext,
        size: CGSize,
        time: Double,
        yCenter: Double,
        amp: Double,
        freq: Double,
        speed: Double,
        color: Color
    ) {
        let w = size.width
        var path = Path()
        let bandHalf = max(10.0, amp * 0.62)
        let steps = 20
        for s in 0...steps {
            let x = (Double(s) / Double(steps)) * w
            let angle = (Double(s) / Double(steps)) * .pi * freq + time * speed
            let y = yCenter + sin(angle) * amp - bandHalf
            if s == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
        }
        for s in stride(from: steps, through: 0, by: -1) {
            let x = (Double(s) / Double(steps)) * w
            let angle = (Double(s) / Double(steps)) * .pi * freq + time * speed + 0.6
            let y = yCenter + sin(angle) * amp + bandHalf
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.closeSubpath()
        context.fill(path, with: .color(color))
    }
}

struct ThemeWindowRim: View {
    let theme: StackerThemeID

    var body: some View {
        let spec = theme.spec
        let lineWidth: CGFloat = spec.isAnimated ? 1.5 : 1.3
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
                    ).opacity(0.75),
                    lineWidth: 1.7
                )
                .allowsHitTesting(false)
        } else {
            RoundedRectangle(cornerRadius: 12)
                .inset(by: inset)
                .stroke(
                    LinearGradient(
                        colors: [spec.accentColor.opacity(0.62), spec.secondaryAccentColor.opacity(0.48)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: lineWidth
                )
                .allowsHitTesting(false)
        }
    }
}
