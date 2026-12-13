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

    var buttonForegroundColor: Color {
        switch accentHex.uppercased() {
        case "#FF2E63", "#FF3CAC":
            return .white
        default:
            return .black
        }
    }
}

enum ThemeBackdropStyle {
    case standard
    case subtleGameplay
}

struct ThemeBackdropView: View {
    let theme: StackerThemeID
    var animate: Bool = true
    var cornerRadius: CGFloat = 0
    var intensity: Double = 0.74
    var overlayAlpha: Double = 1.0
    var showBaseGradient: Bool = true
    var style: ThemeBackdropStyle = .standard
    var pauseAnimations: Bool = false
    @ObservedObject private var windowManager = WindowManager.shared

    var body: some View {
        let spec = theme.spec
        let isGameplay = (style == .subtleGameplay)
        let useMetal = spec.isAnimated && animate && MetalShaderPipeline.shared.pipelineState != nil
        let shouldAnimate = animate && !pauseAnimations && windowManager.isPanelVisible

        ZStack {
            if isGameplay {
                gameplayBaseLayer(spec: spec)
            } else if showBaseGradient {
                LinearGradient(
                    colors: [spec.bgTopColor, spec.bgBottomColor],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }

            if theme != .pureClassic && !useMetal {
                RadialGradient(
                    colors: [spec.accentColor.opacity((isGameplay ? 0.22 : 0.16) * overlayAlpha), Color.clear],
                    center: .topTrailing,
                    startRadius: 8,
                    endRadius: isGameplay ? 230 : 240
                )
                RadialGradient(
                    colors: [spec.secondaryAccentColor.opacity((isGameplay ? 0.18 : 0.13) * overlayAlpha), Color.clear],
                    center: .bottomLeading,
                    startRadius: 6,
                    endRadius: isGameplay ? 220 : 230
                )
            }

            if useMetal {
                MetalThemeShaderView(
                    modeIndex: spec.animationKind.metalModeIndex,
                    intensity: Float(isGameplay ? min(intensity, 0.48) : intensity),
                    overlayAlpha: Float(isGameplay ? min(overlayAlpha, 0.78) : overlayAlpha),
                    preferredFPS: isGameplay ? 15 : 24,
                    paused: !shouldAnimate
                )
            }

            // Crisp vector/astronomical/architectural layers paired with Metal shaders or static thumbnails
            if spec.animationKind != .none {
                if isGameplay {
                    if needsGameplayStaticSilhouette(spec.animationKind) {
                        Canvas { context, size in
                            drawGameplaySilhouette(kind: spec.animationKind, spec: spec, in: &context, size: size)
                        }
                        .opacity(0.62 * overlayAlpha)
                    }
                } else if spec.isAnimated && animate {
                    if needsStaticArchitectureLayer(spec.animationKind) {
                        Canvas { context, size in
                            drawStaticArchitectureLayer(kind: spec.animationKind, spec: spec, in: &context, size: size)
                        }
                        .opacity(overlayAlpha)
                    }

                    if needsForegroundOverlay(spec.animationKind) {
                        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !shouldAnimate)) { timeline in
                            let t = timeline.date.timeIntervalSinceReferenceDate
                            Canvas { context, size in
                                drawForegroundOverlay(kind: spec.animationKind, spec: spec, time: t, in: &context, size: size)
                            }
                            .opacity(overlayAlpha)
                        }
                    }
                } else {
                    Canvas { context, size in
                        drawStaticThumbnail(kind: spec.animationKind, spec: spec, in: &context, size: size)
                    }
                    .opacity(overlayAlpha)
                }
            }

            // Soft readability scrim during active gameplay so center playfield and HUD stay razor-sharp
            if isGameplay && theme != .pureClassic {
                gameplayReadabilityScrim(spec: spec)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func gameplayBaseLayer(spec: StackerThemeSpec) -> some View {
        ZStack {
            Color.black
            if theme != .pureClassic {
                LinearGradient(
                    colors: [
                        spec.bgTopColor.opacity(spec.isAnimated ? 0.45 : 0.82),
                        Color.black.opacity(spec.isAnimated ? 0.72 : 0.82),
                        spec.bgBottomColor.opacity(spec.isAnimated ? 0.50 : 0.85)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
    }

    @ViewBuilder
    private func gameplayReadabilityScrim(spec: StackerThemeSpec) -> some View {
        ZStack {
            // Keep top score + red ceiling line crisp without crushing the rest of the board
            LinearGradient(
                colors: [Color.black.opacity(0.28), Color.black.opacity(0.06), Color.clear],
                startPoint: .top,
                endPoint: .center
            )
            // Gentle center vignette so falling neon blocks pop while outer edges stay vivid
            RadialGradient(
                colors: [Color.black.opacity(spec.isAnimated ? 0.14 : 0.08), Color.clear],
                center: .center,
                startRadius: 24,
                endRadius: 215
            )
            // Subtle inner side accent aura framing the board
            HStack(spacing: 0) {
                LinearGradient(
                    colors: [spec.accentColor.opacity(0.15), Color.clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 18)
                Spacer()
                LinearGradient(
                    colors: [Color.clear, spec.secondaryAccentColor.opacity(0.14)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 18)
            }
        }
    }

    private func needsGameplayStaticSilhouette(_ kind: ThemeAnimationKind) -> Bool {
        kind == .spaceOdyssey || kind == .midnightCity || kind == .cyberpunkCity
    }

    private func drawGameplaySilhouette(kind: ThemeAnimationKind, spec: StackerThemeSpec, in context: inout GraphicsContext, size: CGSize) {
        switch kind {
        case .spaceOdyssey:
            drawSpaceOdysseyForeground(in: &context, size: size, time: 0.0, accent: spec.accentColor, secondary: spec.secondaryAccentColor, includeDynamicStreaks: false)
        case .midnightCity:
            drawMidnightCityStaticTowers(in: &context, size: size, accent: spec.accentColor, secondary: spec.secondaryAccentColor)
        case .cyberpunkCity:
            drawCyberpunkStaticTowers(in: &context, size: size, accent: spec.accentColor, secondary: spec.secondaryAccentColor)
        default:
            break
        }
    }

    private func needsStaticArchitectureLayer(_ kind: ThemeAnimationKind) -> Bool {
        kind == .midnightCity || kind == .cyberpunkCity
    }

    private func drawStaticArchitectureLayer(kind: ThemeAnimationKind, spec: StackerThemeSpec, in context: inout GraphicsContext, size: CGSize) {
        switch kind {
        case .midnightCity:
            drawMidnightCityStaticTowers(in: &context, size: size, accent: spec.accentColor, secondary: spec.secondaryAccentColor)
        case .cyberpunkCity:
            drawCyberpunkStaticTowers(in: &context, size: size, accent: spec.accentColor, secondary: spec.secondaryAccentColor)
        default:
            break
        }
    }

    private func needsForegroundOverlay(_ kind: ThemeAnimationKind) -> Bool {
        switch kind {
        case .digitalMatrix, .spaceOdyssey, .midnightCity, .cyberpunkCity, .apexSupernova:
            return true
        default:
            return false
        }
    }

    private func drawForegroundOverlay(
        kind: ThemeAnimationKind,
        spec: StackerThemeSpec,
        time t: Double,
        in context: inout GraphicsContext,
        size: CGSize
    ) {
        let accent = spec.accentColor
        let secondary = spec.secondaryAccentColor

        switch kind {
        case .digitalMatrix:
            drawMatrixOverlay(in: &context, size: size, time: t, accent: accent, secondary: secondary)
        case .spaceOdyssey:
            drawSpaceOdysseyForeground(in: &context, size: size, time: t, accent: accent, secondary: secondary)
        case .midnightCity:
            drawMidnightCityDynamic(in: &context, size: size, time: t, accent: accent)
        case .cyberpunkCity:
            drawCyberpunkDynamic(in: &context, size: size, time: t, accent: accent, secondary: secondary)
        case .apexSupernova:
            drawApexConstellations(in: &context, size: size, time: t)
        default:
            break
        }
    }

    /// Lightweight stylized static thumbnail for 20-tier gallery list scrolling at 60fps
    private func drawStaticThumbnail(kind: ThemeAnimationKind, spec: StackerThemeSpec, in context: inout GraphicsContext, size: CGSize) {
        let w = size.width
        let h = size.height
        let accent = spec.accentColor
        let secondary = spec.secondaryAccentColor

        switch kind {
        case .none:
            break
        case .metaballs:
            context.fill(Path(ellipseIn: CGRect(x: w * 0.20, y: h * 0.25, width: 12, height: 12)), with: .color(accent.opacity(0.45)))
            context.fill(Path(ellipseIn: CGRect(x: w * 0.45, y: h * 0.42, width: 14, height: 14)), with: .color(secondary.opacity(0.42)))
        case .outrunGrid:
            let sunRect = CGRect(x: w * 0.30, y: h * 0.16, width: w * 0.40, height: w * 0.40)
            context.fill(Path(ellipseIn: sunRect), with: .color(accent.opacity(0.42)))
            context.stroke(Path { p in p.move(to: CGPoint(x: 0, y: h * 0.56)); p.addLine(to: CGPoint(x: w, y: h * 0.56)) }, with: .color(secondary.opacity(0.45)), lineWidth: 0.9)
        case .voronoiCrystal:
            for (i, pt) in [(0.25, 0.35), (0.7, 0.3), (0.5, 0.72)].enumerated() {
                let p = CGPoint(x: pt.0 * w, y: pt.1 * h)
                context.stroke(Path(ellipseIn: CGRect(x: p.x - 8, y: p.y - 8, width: 16, height: 16)), with: .color((i == 1 ? secondary : accent).opacity(0.35)), lineWidth: 0.8)
            }
        case .digitalMatrix:
            drawMatrixOverlay(in: &context, size: size, time: 2.0, accent: accent, secondary: secondary)
        case .spaceOdyssey:
            drawSpaceOdysseyForeground(in: &context, size: size, time: 1.5, accent: accent, secondary: secondary)
        case .midnightCity:
            drawMidnightCityStaticTowers(in: &context, size: size, accent: accent, secondary: secondary)
        case .cyberpunkCity:
            drawCyberpunkStaticTowers(in: &context, size: size, accent: accent, secondary: secondary)
        case .gargantua:
            let r = min(w, h) * 0.24
            context.fill(Path(ellipseIn: CGRect(x: w * 0.5 - r, y: h * 0.5 - r, width: r * 2, height: r * 2)), with: .color(.black))
            context.stroke(Path(ellipseIn: CGRect(x: w * 0.5 - r * 1.9, y: h * 0.5 - r * 0.42, width: r * 3.8, height: r * 0.84)), with: .color(accent.opacity(0.65)), lineWidth: 1.4)
        case .strangeAttractor:
            var arc = Path()
            arc.addEllipse(in: CGRect(x: w * 0.18, y: h * 0.22, width: w * 0.64, height: h * 0.56))
            context.stroke(arc, with: .color(accent.opacity(0.45)), lineWidth: 1.1)
        case .nimitzAuroras:
            var wave = Path()
            wave.move(to: CGPoint(x: 0, y: h * 0.55))
            wave.addCurve(to: CGPoint(x: w, y: h * 0.42), control1: CGPoint(x: w * 0.35, y: h * 0.15), control2: CGPoint(x: w * 0.65, y: h * 0.78))
            context.stroke(wave, with: .color(accent.opacity(0.55)), lineWidth: 3.5)
        case .hyperTunnel:
            for k in 0..<2 {
                let s = 1.0 - Double(k) * 0.38
                let rect = CGRect(x: w * (1 - s) * 0.5, y: h * (1 - s) * 0.5, width: w * s, height: h * s)
                context.stroke(Path(roundedRect: rect, cornerRadius: 3), with: .color(accent.opacity(0.45)), lineWidth: 0.9)
            }
        case .apexSupernova:
            drawApexConstellations(in: &context, size: size, time: 1.2)
        }
    }

    // MARK: - Foreground Overlays Paired With Metal Shaders
    private func drawMatrixOverlay(in context: inout GraphicsContext, size: CGSize, time t: Double, accent: Color, secondary: Color) {
        let w = size.width
        let h = size.height
        let cols = w < 80 ? 6 : 16
        let colW = w / Double(cols)
        for c in 0..<cols {
            let phase = abs(sin(Double(c) * 45.123) * 981.3).truncatingRemainder(dividingBy: 1.0)
            let speed = 0.17 + Double(c % 5) * 0.04
            let headY = ((phase + t * speed).truncatingRemainder(dividingBy: 1.3) - 0.15) * h
            let x = (Double(c) + 0.5) * colW
            for seg in 0..<7 {
                let sy = headY - Double(seg) * (w < 80 ? 3.5 : 8.5)
                guard sy > -10 && sy < h + 10 else { continue }
                let alpha = max(0, (1.0 - Double(seg) / 7.0) * 0.25)
                let cw = w < 80 ? 1.8 : 3.0
                let ch = w < 80 ? 2.4 : 5.0
                let block = CGRect(x: x - cw * 0.5, y: sy, width: cw, height: ch)
                context.fill(Path(roundedRect: block, cornerRadius: 0.8), with: .color(seg == 0 ? secondary.opacity(alpha * 1.45) : accent.opacity(alpha)))
            }
        }
    }

    private func drawSpaceOdysseyForeground(in context: inout GraphicsContext, size: CGSize, time t: Double, accent: Color, secondary: Color, includeDynamicStreaks: Bool = true) {
        let w = size.width
        let h = size.height

        // Diagonal shooting meteors on main canvas (omitted during active gameplay to avoid distraction)
        if includeDynamicStreaks && w > 80 {
            for m in 0..<2 {
                let period = 4.0 + Double(m) * 2.4
                let phase = (t + Double(m) * 2.1).truncatingRemainder(dividingBy: period) / period
                if phase < 0.22 {
                    let prog = phase / 0.22
                    let sx = (0.16 + Double(m) * 0.52) * w + prog * 115.0
                    let sy = (0.12 + Double(m) * 0.20) * h + prog * 70.0
                    var meteor = Path()
                    meteor.move(to: CGPoint(x: sx, y: sy))
                    meteor.addLine(to: CGPoint(x: sx - 28.0, y: sy - 17.0))
                    context.stroke(meteor, with: .color(.white.opacity((1.0 - prog) * 0.42)), lineWidth: 1.2)
                    context.fill(Path(ellipseIn: CGRect(x: sx - 1.5, y: sy - 1.5, width: 3, height: 3)), with: .color(secondary.opacity((1.0 - prog) * 0.55)))
                }
            }
        }

        // Shaded Ringed Saturn Planet
        let px = w * 0.72
        let py = h * 0.30 + sin(t * 0.45) * (w > 80 ? 2.5 : 0.6)
        let pr = min(w, h) * (w > 80 ? 0.135 : 0.22)

        context.drawLayer { layer in
            layer.translateBy(x: px, y: py)
            layer.rotate(by: .degrees(-18))

            var backRing = Path()
            backRing.addEllipse(in: CGRect(x: -pr * 1.9, y: -pr * 0.42, width: pr * 3.8, height: pr * 0.84))
            layer.stroke(backRing, with: .color(secondary.opacity(0.20)), lineWidth: w > 80 ? 2.2 : 1.0)

            let localPlanet = CGRect(x: -pr, y: -pr, width: pr * 2, height: pr * 2)
            layer.fill(
                Path(ellipseIn: localPlanet),
                with: .linearGradient(
                    Gradient(colors: [accent.opacity(0.45), Color(hex: "#060414").opacity(0.92)]),
                    startPoint: CGPoint(x: -pr, y: -pr),
                    endPoint: CGPoint(x: pr * 0.75, y: pr * 0.85)
                )
            )
            layer.stroke(Path(ellipseIn: localPlanet), with: .color(accent.opacity(0.32)), lineWidth: 0.9)

            let frontClip = Path(CGRect(x: -pr * 2.1, y: 0, width: pr * 4.2, height: pr * 1.2))
            layer.clip(to: frontClip)
            layer.stroke(backRing, with: .color(secondary.opacity(0.36)), lineWidth: w > 80 ? 2.6 : 1.2)
        }

        if includeDynamicStreaks && w > 80 {
            let moonAngle = t * 0.55
            if sin(moonAngle) > -0.65 {
                let mx = px + cos(moonAngle) * (pr * 2.25)
                let my = py + sin(moonAngle) * (pr * 0.72)
                let mSize = 5.5 * (sin(moonAngle) > 0 ? 1.0 : 0.68)
                context.fill(Path(ellipseIn: CGRect(x: mx - mSize * 0.5, y: my - mSize * 0.5, width: mSize, height: mSize)), with: .color(Color(hex: "#E0E7FF").opacity(0.42)))
            }
        }
    }

    private static let midnightBackTowers: [(Double, Double, Double)] = [
        (0.02, 0.14, 0.50), (0.18, 0.16, 0.42), (0.38, 0.12, 0.46), (0.54, 0.18, 0.38), (0.76, 0.16, 0.47), (0.90, 0.12, 0.54)
    ]

    private static let midnightFrontTowers: [(Double, Double, Double, Bool)] = [
        (0.00, 0.12, 0.64, false), (0.10, 0.14, 0.52, true), (0.23, 0.11, 0.62, false),
        (0.33, 0.15, 0.44, true), (0.47, 0.12, 0.56, false), (0.58, 0.16, 0.40, true),
        (0.73, 0.13, 0.54, false), (0.85, 0.16, 0.60, true)
    ]

    private func drawMidnightCityStaticTowers(in context: inout GraphicsContext, size: CGSize, accent: Color, secondary: Color) {
        let w = size.width
        let h = size.height

        for b in Self.midnightBackTowers {
            let r = CGRect(x: b.0 * w, y: b.2 * h, width: b.1 * w, height: h * (1.0 - b.2))
            context.fill(Path(r), with: .color(Color.black.opacity(0.42)))
        }

        for (idx, tower) in Self.midnightFrontTowers.enumerated() {
            let bx = tower.0 * w
            let bw = tower.1 * w
            let by = tower.2 * h
            let rect = CGRect(x: bx, y: by, width: bw + 1, height: h - by)
            context.fill(Path(rect), with: .color(Color.black.opacity(0.76)))
            context.stroke(Path(rect), with: .color(accent.opacity(0.16)), lineWidth: 0.6)

            if w > 80 {
                let cols = max(2, Int(bw / 7.5))
                let rows = max(3, Int((h - by) / 9.5))
                for r in 0..<min(rows, 14) {
                    for c in 0..<min(cols, 5) {
                        let hHash = (idx * 29 + r * 19 + c * 11) % 9
                        if hHash == 0 || hHash == 3 || hHash == 5 {
                            let wx = bx + 3.0 + Double(c) * ((bw - 6.0) / Double(max(1, cols)))
                            let wy = by + 5.0 + Double(r) * 9.0
                            if wx + 2.5 < bx + bw && wy + 3.5 < h - 4 {
                                context.fill(
                                    Path(CGRect(x: wx, y: wy, width: 2.2, height: 3.0)),
                                    with: .color((hHash == 0 ? secondary : accent).opacity(0.24))
                                )
                            }
                        }
                    }
                }
                if tower.3 {
                    let ax = bx + bw * 0.5
                    var spire = Path()
                    spire.move(to: CGPoint(x: ax, y: by))
                    spire.addLine(to: CGPoint(x: ax, y: by - 14))
                    context.stroke(spire, with: .color(accent.opacity(0.24)), lineWidth: 0.8)
                }
            }
        }
    }

    private func drawMidnightCityDynamic(in context: inout GraphicsContext, size: CGSize, time t: Double, accent: Color) {
        let w = size.width
        let h = size.height
        if w > 80 {
            for (idx, tower) in Self.midnightFrontTowers.enumerated() where tower.3 {
                let ax = (tower.0 + tower.1 * 0.5) * w
                let by = tower.2 * h
                let pulse = 0.2 + 0.8 * max(0, sin(t * 2.4 + Double(idx)))
                context.fill(Path(ellipseIn: CGRect(x: ax - 1.6, y: by - 16, width: 3.2, height: 3.2)), with: .color(Color(hex: "#FF2E63").opacity(0.62 * pulse)))
            }
            drawRain(in: &context, size: size, time: t, color: accent.opacity(0.16), count: 22)
        }
    }

    private func drawCyberpunkStaticTowers(in context: inout GraphicsContext, size: CGSize, accent: Color, secondary: Color) {
        let w = size.width
        let h = size.height
        let megas: [(Double, Double, Double, Color)] = [
            (0.00, 0.18, 0.36, accent),
            (0.16, 0.14, 0.54, secondary),
            (0.68, 0.14, 0.50, accent),
            (0.80, 0.20, 0.32, secondary),
            (0.36, 0.28, 0.66, accent)
        ]
        for (idx, m) in megas.enumerated() {
            let rx = m.0 * w
            let rw = m.1 * w
            let ry = m.2 * h
            let rect = CGRect(x: rx, y: ry, width: rw, height: h - ry)
            context.fill(Path(rect), with: .color(Color.black.opacity(0.72)))
            let stripX = idx % 2 == 0 ? rx + rw - 3.0 : rx + 1.5
            context.fill(Path(CGRect(x: stripX, y: ry + 4, width: 1.8, height: min(50, (h - ry) * 0.55))), with: .color(m.3.opacity(0.28)))
        }
    }

    private func drawCyberpunkDynamic(in context: inout GraphicsContext, size: CGSize, time t: Double, accent: Color, secondary: Color) {
        let w = size.width
        let h = size.height
        if w > 80 {
            for lane in 0..<6 {
                let leftToRight = (lane % 2 == 0)
                let speed = 0.20 + Double(lane % 3) * 0.08
                let frac = (t * speed + Double(lane) * 0.29).truncatingRemainder(dividingBy: 1.35) - 0.18
                let xHead = leftToRight ? frac * w : (1.0 - frac) * w
                let xTail = xHead + (leftToRight ? -26.0 : 26.0)
                let y = (0.28 + Double(lane) * 0.075) * h
                var trail = Path()
                trail.move(to: CGPoint(x: xTail, y: y))
                trail.addLine(to: CGPoint(x: xHead, y: y))
                context.stroke(trail, with: .color((leftToRight ? accent : secondary).opacity(0.34)), lineWidth: 1.4)
                context.fill(Path(ellipseIn: CGRect(x: xHead - 1.5, y: y - 1.5, width: 3, height: 3)), with: .color(.white.opacity(0.55)))
            }
            drawRain(in: &context, size: size, time: t * 1.15, color: secondary.opacity(0.16), count: 20)
        }
    }

    private func drawApexConstellations(in context: inout GraphicsContext, size: CGSize, time t: Double) {
        let w = size.width
        let h = size.height
        let prism: [Color] = [Color(hex: "#FF0D72"), Color(hex: "#FFE138"), Color(hex: "#0DC2FF"), Color(hex: "#0DFF72"), Color(hex: "#F538FF")]
        let count = w < 80 ? 5 : 11
        var nodes: [CGPoint] = []
        for i in 0..<count {
            let bx = abs(sin(Double(i) * 31.7) * 419.1).truncatingRemainder(dividingBy: 1.0)
            let by = abs(cos(Double(i) * 53.9) * 297.3).truncatingRemainder(dividingBy: 1.0)
            let pt = CGPoint(
                x: (0.08 + bx * 0.84) * w + sin(t * 0.45 + Double(i)) * (w < 80 ? 1.5 : 7.0),
                y: (0.08 + by * 0.84) * h + cos(t * 0.38 + Double(i) * 1.4) * (w < 80 ? 1.5 : 7.0)
            )
            nodes.append(pt)
            context.fill(Path(ellipseIn: CGRect(x: pt.x - 1.5, y: pt.y - 1.5, width: 3, height: 3)), with: .color(prism[i % prism.count].opacity(0.45)))
        }
        let thresh = min(w, h) * 0.42
        for a in 0..<nodes.count {
            for b in (a + 1)..<nodes.count {
                let dist = hypot(nodes[a].x - nodes[b].x, nodes[a].y - nodes[b].y)
                if dist < thresh {
                    let frac = (1.0 - dist / thresh) * 0.22
                    var edge = Path()
                    edge.move(to: nodes[a])
                    edge.addLine(to: nodes[b])
                    context.stroke(edge, with: .color(prism[(a + b) % prism.count].opacity(frac)), lineWidth: 0.7)
                }
            }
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
