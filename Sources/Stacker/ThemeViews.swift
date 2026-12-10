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

    /// Ensures dark or bright theme accent buttons always have crisp text contrast.
    var buttonForegroundColor: Color {
        switch accentHex.uppercased() {
        case "#FF2E63", "#FF3CAC", "#FF5722":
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

            // Signature ambient dual-corner radiance so every theme feels rich even when static
            if theme != .pureClassic {
                RadialGradient(
                    colors: [spec.accentColor.opacity(0.24), Color.clear],
                    center: .topTrailing,
                    startRadius: 8,
                    endRadius: 240
                )
                RadialGradient(
                    colors: [spec.secondaryAccentColor.opacity(0.20), Color.clear],
                    center: .bottomLeading,
                    startRadius: 6,
                    endRadius: 230
                )
            }

            if spec.isAnimated {
                if animate {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        Canvas { context, size in
                            drawAnimatedEffect(kind: spec.animationKind, spec: spec, time: t, in: &context, size: size)
                        }
                    }
                } else {
                    Canvas { context, size in
                        drawAnimatedEffect(kind: spec.animationKind, spec: spec, time: 2.4, in: &context, size: size)
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .allowsHitTesting(false)
    }

    private func drawAnimatedEffect(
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

        case .cyberPulse:
            // Sweeping diagonal cyber beams + pulsing geometric ring
            let sweep = (t * 0.28).truncatingRemainder(dividingBy: 1.0)
            let xOff = (sweep * 2.2 - 0.6) * w
            var beam = Path()
            beam.move(to: CGPoint(x: xOff - 40, y: 0))
            beam.addLine(to: CGPoint(x: xOff + 30, y: 0))
            beam.addLine(to: CGPoint(x: xOff - 90, y: h))
            beam.addLine(to: CGPoint(x: xOff - 160, y: h))
            beam.closeSubpath()
            context.fill(beam, with: .color(accent.opacity(0.11)))

            let pulse = 0.5 + 0.5 * sin(t * 2.4)
            let radius = min(w, h) * (0.28 + 0.14 * pulse)
            let ringRect = CGRect(x: w * 0.5 - radius, y: h * 0.45 - radius, width: radius * 2, height: radius * 2)
            context.stroke(Path(ellipseIn: ringRect), with: .color(secondary.opacity(0.16 + 0.12 * pulse)), lineWidth: 1.4)

        case .synthwaveGrid:
            // Retro glowing sunset disc + scrolling perspective grid lines
            let horizonY = h * 0.46
            let sunR = min(w, h) * 0.20
            let sunRect = CGRect(x: w * 0.5 - sunR, y: horizonY - sunR * 0.85, width: sunR * 2, height: sunR * 2)
            context.fill(
                Path(ellipseIn: sunRect),
                with: .linearGradient(
                    Gradient(colors: [Color(hex: "#FFD166").opacity(0.45), accent.opacity(0.32), Color.clear]),
                    startPoint: CGPoint(x: w * 0.5, y: sunRect.minY),
                    endPoint: CGPoint(x: w * 0.5, y: sunRect.maxY)
                )
            )
            // Horizon line
            var hLine = Path()
            hLine.move(to: CGPoint(x: 0, y: horizonY))
            hLine.addLine(to: CGPoint(x: w, y: horizonY))
            context.stroke(hLine, with: .color(accent.opacity(0.45)), lineWidth: 1.2)

            // Vertical vanishing perspective rays
            for i in -6...6 {
                var ray = Path()
                ray.move(to: CGPoint(x: w * 0.5 + Double(i) * (w * 0.055), y: horizonY))
                ray.addLine(to: CGPoint(x: w * 0.5 + Double(i) * (w * 0.24), y: h))
                context.stroke(ray, with: .color(secondary.opacity(0.24)), lineWidth: 0.9)
            }
            // Horizontal moving depth lines
            let speed = (t * 0.55).truncatingRemainder(dividingBy: 1.0)
            for j in 0..<8 {
                let linear = (Double(j) + speed) / 8.0
                let eased = pow(linear, 1.85)
                let y = horizonY + eased * (h - horizonY)
                var bar = Path()
                bar.move(to: CGPoint(x: 0, y: y))
                bar.addLine(to: CGPoint(x: w, y: y))
                context.stroke(bar, with: .color(accent.opacity(0.12 + 0.26 * eased)), lineWidth: 1.0)
            }

        case .starwarp:
            let count = 42
            for i in 0..<count {
                let seed1 = sin(Double(i) * 12.9898) * 43758.5453
                let seed2 = cos(Double(i) * 78.233) * 19341.123
                let rx = abs(seed1.truncatingRemainder(dividingBy: 1.0))
                let baseY = abs(seed2.truncatingRemainder(dividingBy: 1.0))
                let speed = 0.08 + Double(i % 4) * 0.055
                let yFrac = (baseY + t * speed).truncatingRemainder(dividingBy: 1.0)
                let starSize = 1.2 + Double(i % 3) * 0.9
                let twinkle = 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 3.0 + Double(i)))
                let color = (i % 3 == 0) ? accent : (i % 3 == 1 ? secondary : .white)
                let rect = CGRect(x: rx * w, y: yFrac * h, width: starSize, height: starSize * (1.2 + speed * 5.0))
                context.fill(Path(roundedRect: rect, cornerRadius: starSize * 0.5), with: .color(color.opacity(twinkle * 0.55)))
            }

        case .digitalCascade:
            let cols = 16
            let colW = w / Double(cols)
            for c in 0..<cols {
                let phase = abs(sin(Double(c) * 45.123) * 981.3).truncatingRemainder(dividingBy: 1.0)
                let speed = 0.22 + Double(c % 5) * 0.05
                let headY = ((phase + t * speed).truncatingRemainder(dividingBy: 1.3) - 0.15) * h
                let x = (Double(c) + 0.5) * colW
                for seg in 0..<6 {
                    let sy = headY - Double(seg) * 9.5
                    guard sy > -10 && sy < h + 10 else { continue }
                    let alpha = max(0, (1.0 - Double(seg) / 6.0) * 0.34)
                    let block = CGRect(x: x - 2.0, y: sy, width: 4.0, height: 6.0)
                    context.fill(Path(roundedRect: block, cornerRadius: 1.0), with: .color(seg == 0 ? secondary.opacity(alpha * 1.3) : accent.opacity(alpha)))
                }
            }

        case .auroraWaves:
            drawWaveRibbon(in: &context, size: size, time: t, yCenter: h * 0.28, amp: h * 0.12, freq: 1.8, speed: 0.9, color: accent.opacity(0.24))
            drawWaveRibbon(in: &context, size: size, time: t + 1.4, yCenter: h * 0.50, amp: h * 0.14, freq: 1.4, speed: -0.7, color: secondary.opacity(0.20))
            drawWaveRibbon(in: &context, size: size, time: t + 2.7, yCenter: h * 0.72, amp: h * 0.10, freq: 2.2, speed: 0.6, color: accent.opacity(0.16))

        case .risingEmbers:
            for i in 0..<28 {
                let s1 = abs(sin(Double(i) * 91.7) * 513.2).truncatingRemainder(dividingBy: 1.0)
                let speed = 0.12 + Double(i % 4) * 0.04
                let progress = (s1 + t * speed).truncatingRemainder(dividingBy: 1.0)
                let y = (1.0 - progress) * h
                let baseX = abs(cos(Double(i) * 33.9) * 197.4).truncatingRemainder(dividingBy: 1.0) * w
                let x = baseX + sin(t * 2.2 + Double(i)) * 12.0
                let sizePx = (2.0 + Double(i % 3) * 1.1) * (1.0 - progress * 0.45)
                let alpha = sin(progress * .pi) * 0.55
                let rect = CGRect(x: x, y: y, width: sizePx, height: sizePx)
                context.fill(Path(ellipseIn: rect), with: .color((i % 2 == 0 ? accent : secondary).opacity(alpha)))
            }

        case .solarCorona:
            let cx = w * 0.5
            let cy = h * 0.34
            let pulse = 0.5 + 0.5 * sin(t * 1.8)
            for ring in 0..<3 {
                let phase = ((t * 0.32 + Double(ring) * 0.33).truncatingRemainder(dividingBy: 1.0))
                let r = min(w, h) * (0.14 + phase * 0.48)
                let alpha = (1.0 - phase) * 0.32
                let rect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
                context.stroke(Path(ellipseIn: rect), with: .color((ring % 2 == 0 ? accent : secondary).opacity(alpha)), lineWidth: 2.0)
            }
            let coreR = min(w, h) * (0.12 + 0.02 * pulse)
            context.fill(Path(ellipseIn: CGRect(x: cx - coreR, y: cy - coreR, width: coreR * 2, height: coreR * 2)), with: .color(accent.opacity(0.14)))

        case .floatingOrbs:
            for i in 0..<10 {
                let fx = 0.5 + 0.42 * sin(t * (0.35 + Double(i % 3) * 0.14) + Double(i) * 1.7)
                let fy = 0.5 + 0.42 * cos(t * (0.28 + Double(i % 4) * 0.11) + Double(i) * 2.1)
                let radius = 14.0 + Double(i % 4) * 8.0
                let color = i % 2 == 0 ? accent : secondary
                let rect = CGRect(x: fx * w - radius, y: fy * h - radius, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: rect), with: .color(color.opacity(0.12)))
                context.stroke(Path(ellipseIn: rect), with: .color(color.opacity(0.22)), lineWidth: 1.0)
            }

        case .plasmaVortex:
            let cx = w * 0.5
            let cy = h * 0.48
            for arc in 0..<5 {
                let angleOffset = t * (0.7 + Double(arc) * 0.18) + Double(arc) * 1.25
                var p = Path()
                for step in 0...32 {
                    let frac = Double(step) / 32.0
                    let a = angleOffset + frac * .pi * 2.2
                    let r = (0.08 + frac * 0.42) * min(w, h)
                    let pt = CGPoint(x: cx + cos(a) * r, y: cy + sin(a) * r * 0.85)
                    if step == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
                context.stroke(p, with: .color((arc % 2 == 0 ? accent : secondary).opacity(0.24)), lineWidth: 2.0)
            }

        case .supernovaRift:
            let cx = w * 0.5
            let cy = h * 0.45
            let spin = t * 0.65
            for i in 0..<24 {
                let angle = spin + Double(i) * (.pi * 2.0 / 24.0)
                let orbitR = min(w, h) * (0.22 + Double(i % 3) * 0.11)
                let x = cx + cos(angle) * orbitR
                let y = cy + sin(angle) * orbitR * 0.52
                let sz = 2.0 + Double(i % 3) * 1.2
                context.fill(Path(ellipseIn: CGRect(x: x - sz * 0.5, y: y - sz * 0.5, width: sz, height: sz)), with: .color((i % 2 == 0 ? accent : secondary).opacity(0.45)))
            }
            drawWaveRibbon(in: &context, size: size, time: t * 0.8, yCenter: cy, amp: h * 0.08, freq: 2.0, speed: 0.7, color: accent.opacity(0.18))

        case .liquidMercury:
            for band in 0..<3 {
                let phase = ((t * 0.22 + Double(band) * 0.33).truncatingRemainder(dividingBy: 1.0))
                let xStart = (phase * 1.8 - 0.4) * w
                var p = Path()
                p.move(to: CGPoint(x: xStart, y: 0))
                p.addLine(to: CGPoint(x: xStart + 44, y: 0))
                p.addLine(to: CGPoint(x: xStart - 36, y: h))
                p.addLine(to: CGPoint(x: xStart - 80, y: h))
                p.closeSubpath()
                context.fill(p, with: .color((band % 2 == 0 ? accent : secondary).opacity(0.14)))
            }

        case .apexHologram:
            let colors: [Color] = [Color(hex: "#FF0D72"), Color(hex: "#FFE138"), Color(hex: "#0DC2FF"), Color(hex: "#0DFF72"), Color(hex: "#F538FF")]
            for (idx, col) in colors.enumerated() {
                drawWaveRibbon(
                    in: &context,
                    size: size,
                    time: t + Double(idx) * 0.9,
                    yCenter: h * (0.18 + Double(idx) * 0.16),
                    amp: h * 0.09,
                    freq: 1.6 + Double(idx) * 0.25,
                    speed: idx % 2 == 0 ? 0.95 : -0.8,
                    color: col.opacity(0.18)
                )
            }
            for i in 0..<18 {
                let s1 = abs(sin(Double(i) * 61.3) * 293.7).truncatingRemainder(dividingBy: 1.0)
                let s2 = abs(cos(Double(i) * 19.7) * 431.1).truncatingRemainder(dividingBy: 1.0)
                let twinkle = 0.25 + 0.75 * (0.5 + 0.5 * sin(t * 3.6 + Double(i)))
                let c = colors[i % colors.count]
                let r = 1.6 + Double(i % 2) * 1.0
                context.fill(Path(ellipseIn: CGRect(x: s1 * w, y: s2 * h, width: r, height: r)), with: .color(c.opacity(twinkle * 0.65)))
            }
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
        let bandHalf = max(12.0, amp * 0.65)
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
        if theme == .pureClassic {
            EmptyView()
        } else if theme == .apexHologram {
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    LinearGradient(
                        colors: [Color(hex: "#FF0D72"), Color(hex: "#FFE138"), Color(hex: "#0DC2FF"), Color(hex: "#0DFF72"), Color(hex: "#F538FF")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2.0
                )
                .allowsHitTesting(false)
        } else {
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    LinearGradient(
                        colors: [spec.accentColor.opacity(0.82), spec.secondaryAccentColor.opacity(0.68)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: spec.isAnimated ? 1.8 : 1.5
                )
                .allowsHitTesting(false)
        }
    }
}
