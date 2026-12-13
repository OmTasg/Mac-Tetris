import AppKit
import Metal
import MetalKit
import SwiftUI

struct ShaderUniforms {
    var time: Float
    var width: Float
    var height: Float
    var mode: Int32
    var intensity: Float
    var overlayAlpha: Float
}

final class MetalShaderPipeline {
    static let shared = MetalShaderPipeline()

    let device: MTLDevice?
    let commandQueue: MTLCommandQueue?
    let pipelineState: MTLRenderPipelineState?
    let compileError: String?

    static let mslSource = """
    #include <metal_stdlib>
    using namespace metal;

    struct Uniforms {
        float time;
        float width;
        float height;
        int mode;
        float intensity;
        float overlayAlpha;
    };

    struct VertexOut {
        float4 pos [[position]];
        float2 uv;
    };

    vertex VertexOut vs_theme(uint vid [[vertex_id]]) {
        float2 pts[3] = { float2(-1.0, -1.0), float2(3.0, -1.0), float2(-1.0, 3.0) };
        VertexOut out;
        out.pos = float4(pts[vid], 0.0, 1.0);
        out.uv = pts[vid] * 0.5 + 0.5;
        return out;
    }

    // --- Procedural Math Helpers ---
    float hash12(float2 p) {
        float3 p3 = fract(float3(p.xyx) * 0.1031);
        p3 += dot(p3, p3.yzx + 33.33);
        return fract((p3.x + p3.y) * p3.z);
    }

    float2 hash22(float2 p) {
        float3 p3 = fract(float3(p.xyx) * float3(0.1031, 0.1030, 0.0973));
        p3 += dot(p3, p3.yzx + 33.33);
        return fract((p3.xx + p3.yz) * p3.zy);
    }

    float noise2d(float2 p) {
        float2 i = floor(p);
        float2 f = fract(p);
        float2 u = f * f * (3.0 - 2.0 * f);
        float a = hash12(i + float2(0.0, 0.0));
        float b = hash12(i + float2(1.0, 0.0));
        float c = hash12(i + float2(0.0, 1.0));
        float d = hash12(i + float2(1.0, 1.0));
        return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
    }

    float fbmLow(float2 p) {
        float v = 0.0;
        float a = 0.5;
        float2x2 rot = float2x2(0.80, 0.60, -0.60, 0.80);
        for (int i = 0; i < 3; i++) {
            v += a * noise2d(p);
            p = rot * p * 2.03 + float2(17.1, 31.7);
            a *= 0.5;
        }
        return v;
    }

    float fbm(float2 p) {
        float v = 0.0;
        float a = 0.5;
        float2x2 rot = float2x2(0.80, 0.60, -0.60, 0.80);
        for (int i = 0; i < 4; i++) {
            v += a * noise2d(p);
            p = rot * p * 2.03 + float2(17.1, 31.7);
            a *= 0.5;
        }
        return v;
    }

    float3 iqPalette(float t, float3 a, float3 b, float3 c, float3 d) {
        return a + b * cos(6.28318 * (c * t + d));
    }

    float2 rotate2d(float2 p, float a) {
        float c = cos(a), s = sin(a);
        return float2(p.x * c - p.y * s, p.x * s + p.y * c);
    }

    // Mode 1: Bioluminescent Metaball Lava
    float3 renderMetaballs(float2 p, float t) {
        float field = 0.0;
        float3 colorSum = float3(0.0);
        for (int i = 0; i < 6; i++) {
            float fi = float(i);
            float2 center = float2(
                sin(t * (0.42 + fi * 0.07) + fi * 1.9) * 0.44,
                cos(t * (0.36 + fi * 0.05) + fi * 2.7) * 0.65
            );
            float d = length(p - center) + 0.001;
            float rad = 0.14 + 0.03 * sin(fi * 2.1 + t);
            float contrib = (rad * rad) / (d * d);
            field += contrib;
            float3 blobCol = mix(float3(0.04, 0.82, 0.92), float3(0.16, 0.96, 0.62), fract(fi * 0.37));
            colorSum += blobCol * contrib;
        }
        float3 normCol = colorSum / max(field, 0.001);
        float rim = smoothstep(0.85, 1.15, field) * (1.0 - smoothstep(1.15, 2.2, field));
        float core = smoothstep(1.1, 2.8, field) * 0.30;
        float3 bg = float3(0.01, 0.05, 0.08);
        return bg + normCol * (rim * 0.95 + core);
    }

    // Mode 2: Outrun Skyline & Raycast Perspective Grid
    float3 renderOutrun(float2 p, float t) {
        float3 bg = mix(float3(0.04, 0.01, 0.10), float3(0.18, 0.03, 0.24), clamp(1.0 - (p.y + 0.8), 0.0, 1.0));
        float horizon = -0.02;
        if (p.y > horizon) {
            // Segmented Retro Sun
            float2 sunPos = float2(0.0, 0.22);
            float sunD = length(p - sunPos);
            float sunMask = smoothstep(0.28, 0.272, sunD);
            float stripes = step(0.22, fract((p.y - horizon) * 18.0));
            float cut = p.y < 0.24 ? stripes : 1.0;
            float3 sunCol = mix(float3(1.0, 0.18, 0.56), float3(1.0, 0.85, 0.28), smoothstep(-0.05, 0.45, p.y));
            float sunHalo = exp(-sunD * 5.2) * 0.38;
            bg += float3(1.0, 0.22, 0.58) * sunHalo;
            bg = mix(bg, sunCol, sunMask * cut);

            // Distant Mountain Ridge Silhouette
            float mtnH = horizon + 0.04 + 0.09 * fbm(float2(p.x * 3.8 + 1.4, 2.1));
            float mtnMask = step(p.y, mtnH);
            float mtnEdge = exp(-abs(p.y - mtnH) * 90.0) * 0.45;
            bg = mix(bg, float3(0.02, 0.01, 0.06), mtnMask);
            bg += float3(0.0, 0.95, 0.88) * mtnEdge;
            return bg;
        } else {
            // Ground Perspective Floor Grid
            float z = 0.35 / max(horizon - p.y, 0.004);
            float x = p.x * z;
            float2 gridUV = float2(x * 1.4, z * 1.15 - t * 1.8);
            float2 g = abs(fract(gridUV - 0.5) - 0.5) / (float2(0.045) * max(1.0, z * 0.18));
            float line = 1.0 - clamp(min(g.x, g.y), 0.0, 1.0);
            float horizonFade = smoothstep(0.0, 0.35, horizon - p.y) * exp(-z * 0.065);
            float3 floorCol = float3(0.03, 0.01, 0.09);
            float3 gridCol = mix(float3(1.0, 0.18, 0.68), float3(0.0, 0.95, 0.85), clamp(abs(p.x) * 1.4, 0.0, 1.0));
            float horizonGlow = exp(-(horizon - p.y) * 18.0) * 0.42;
            return floorCol + gridCol * line * horizonFade * 0.85 + float3(1.0, 0.25, 0.65) * horizonGlow;
        }
    }

    // Mode 3: Animated Voronoi Energy Veins
    float3 renderVoronoi(float2 p, float t) {
        float2 x = p * 3.2;
        float2 n = floor(x);
        float2 f = fract(x);
        float d1 = 8.0, d2 = 8.0;
        float2 bestCell = float2(0.0);
        for (int j = -1; j <= 1; j++) {
            for (int i = -1; i <= 1; i++) {
                float2 g = float2(float(i), float(j));
                float2 o = hash22(n + g);
                o = 0.5 + 0.44 * sin(t * 0.95 + 6.2831 * o);
                float2 r = g + o - f;
                float d = dot(r, r);
                if (d < d1) {
                    d2 = d1;
                    d1 = d;
                    bestCell = o;
                } else if (d < d2) {
                    d2 = d;
                }
            }
        }
        float edge = sqrt(d2) - sqrt(d1);
        float vein = exp(-edge * 16.0);
        float inner = exp(-sqrt(d1) * 3.5) * 0.14;
        float3 col = iqPalette(bestCell.x * 0.5 + t * 0.08, float3(0.15, 0.2, 0.35), float3(0.25, 0.45, 0.55), float3(1.0, 1.0, 1.0), float3(0.1, 0.35, 0.65));
        return float3(0.02, 0.02, 0.06) + col * vein * 0.85 + col * inner;
    }

    // Mode 4: Digital Matrix CRT Bloom Backdrop
    float3 renderMatrixBg(float2 uv, float2 p, float t) {
        float scan = 0.90 + 0.10 * sin(uv.y * 260.0 + t * 4.0);
        float fog = fbm(float2(p.x * 2.2, p.y * 1.4 + t * 0.25));
        float3 col = float3(0.01, 0.06, 0.03) + float3(0.02, 0.20, 0.09) * fog * 0.65;
        return col * scan;
    }

    // Mode 5: Space Odyssey (Volumetric Domain-Warped FBM Nebula + Stars)
    float3 renderSpaceNebula(float2 p, float t) {
        float2 q = float2(fbmLow(p * 1.4 + float2(t * 0.04, -t * 0.02)), fbmLow(p * 1.4 + float2(5.2, 1.3)));
        float2 r = float2(fbmLow(p * 1.8 + 1.5 * q + float2(1.7, 9.2)), fbmLow(p * 1.8 + 1.5 * q + float2(8.3, 2.8) - t * 0.03));
        float f = fbm(p * 1.6 + 1.4 * r);
        float3 c1 = float3(0.02, 0.02, 0.08);
        float3 c2 = float3(0.12, 0.28, 0.72);
        float3 c3 = float3(0.54, 0.18, 0.78);
        float3 col = mix(c1, c2, clamp(f * 1.4, 0.0, 1.0));
        col = mix(col, c3, clamp(length(q) * 0.85, 0.0, 1.0));
        col *= smoothstep(0.18, 0.92, f);

        // Twinkling cosmic star layer
        float2 st = p * 22.0;
        float2 id = floor(st);
        float rnd = hash12(id);
        if (rnd > 0.955) {
            float d = length(fract(st) - 0.5);
            float twinkle = 0.55 + 0.45 * sin(t * 3.2 + rnd * 60.0);
            col += float3(0.8, 0.9, 1.0) * smoothstep(0.24, 0.0, d) * twinkle * 0.85;
        }
        return float3(0.015, 0.015, 0.05) + col * 0.75;
    }

    // Mode 6: Midnight City Wet Reflection & Haze
    float3 renderMidnightCityBg(float2 p, float t) {
        float3 sky = mix(float3(0.06, 0.12, 0.25), float3(0.02, 0.03, 0.09), smoothstep(-0.6, 0.8, p.y));
        float mist = fbm(float2(p.x * 2.5 - t * 0.08, p.y * 3.0)) * 0.25;
        float puddleMask = smoothstep(-0.25, -0.85, p.y);
        float ripple = sin(p.x * 26.0 + p.y * 45.0 + t * 2.8) * 0.5 + 0.5;
        float3 cityBounce = mix(float3(0.18, 0.58, 0.92), float3(0.95, 0.72, 0.22), smoothstep(-0.3, 0.3, sin(p.x * 4.5)));
        return sky + float3(0.05, 0.10, 0.22) * mist + cityBounce * puddleMask * (0.12 + 0.14 * ripple);
    }

    // Mode 7: Cyberpunk 2099 Bokeh & Rain-Slick Glass
    float3 renderCyberpunkBg(float2 p, float t) {
        float3 col = mix(float3(0.09, 0.02, 0.16), float3(0.02, 0.06, 0.14), smoothstep(-0.6, 0.8, p.y));
        // Floating neon bokeh city lights out of focus
        for (int i = 0; i < 9; i++) {
            float fi = float(i);
            float2 c = float2(sin(fi * 3.7 + t * 0.12) * 0.48, cos(fi * 2.3 + t * 0.09) * 0.65 - 0.1);
            float d = length(p - c);
            float radius = 0.09 + 0.04 * fract(fi * 0.41);
            float bokeh = smoothstep(radius, radius * 0.65, d) * 0.16;
            float3 neon = (i % 2 == 0) ? float3(0.0, 0.94, 1.0) : float3(1.0, 0.16, 0.52);
            col += neon * bokeh;
        }
        // Subtle cyber horizontal scan glow
        float wave = sin(p.y * 120.0 - t * 6.0) * 0.5 + 0.5;
        col *= 0.92 + 0.08 * wave;
        return col;
    }

    // Mode 8: Gargantua Gravitational Lensed Black Hole (Sonicether inspired!)
    float3 renderGargantua(float2 p, float t) {
        float2 center = float2(0.0, 0.08);
        float2 d = p - center;
        float r = length(d) + 0.0001;
        float angle = atan2(d.y, d.x);

        // Gravitational bending warp for background stars & upper/lower lensed disk halo
        float schwarzschild = 0.19;
        float bend = (schwarzschild * schwarzschild * 2.2) / max(r, schwarzschild * 0.92);
        float2 warpedDir = d / r;
        float2 lensedP = d + warpedDir * (-bend);

        // Bent starfield behind black hole
        float2 starUV = lensedP * 18.0;
        float starRnd = hash12(floor(starUV));
        float3 stars = float3(0.0);
        if (starRnd > 0.96) {
            float sd = length(fract(starUV) - 0.5);
            stars = float3(0.75, 0.85, 1.0) * smoothstep(0.25, 0.0, sd) * 0.55;
        }

        // Tilted relativistic accretion disk plane + turbulent FBM swirl
        float2 tilted = float2(d.x, d.y * 3.3);
        float diskR = length(tilted);
        float diskAngle = atan2(tilted.y, tilted.x) - t * 1.4 - 1.8 / max(diskR, 0.12);
        float swirlNoise = fbm(float2(diskR * 10.0, diskAngle * 2.0 + t * 0.6));
        float diskBand = exp(-abs(diskR - 0.34) * 9.5) * smoothstep(schwarzschild * 0.95, schwarzschild * 1.15, diskR);
        float doppler = 0.65 + 0.65 * clamp(-d.x / max(r, 0.08), -1.0, 1.0); // left approaching side is hotter/brighter
        float3 diskCol = mix(float3(0.95, 0.32, 0.08), float3(1.0, 0.86, 0.48), doppler * swirlNoise);

        // Gravitational-lensed Einstein halo bending disk light OVER & UNDER the shadow
        float haloR = abs(r - schwarzschild * 1.16);
        float einsteinArc = exp(-haloR * 24.0) * (0.45 + 0.55 * swirlNoise);
        float3 haloCol = mix(float3(1.0, 0.58, 0.18), float3(0.55, 0.62, 1.0), smoothstep(0.0, 0.4, r));

        // Shadow mask cleanly blocking center singularity
        float eventHorizonMask = smoothstep(schwarzschild * 0.96, schwarzschild * 1.03, r);
        float3 total = stars * eventHorizonMask + diskCol * diskBand * doppler * 1.25;
        // Front disk overlaps front of horizon, lensed halo wraps ring
        total = mix(float3(0.0), total, eventHorizonMask);
        if (d.y < 0.02) {
            total += diskCol * diskBand * doppler * 0.75;
        }
        total += haloCol * einsteinArc * 1.05;
        return float3(0.01, 0.008, 0.025) + total;
    }

    // Mode 9: Curl-Flow Strange Attractor Ribbons
    float3 renderAttractor(float2 p, float t) {
        float2 z = p * 1.6;
        float3 accum = float3(0.0);
        for (int i = 0; i < 6; i++) {
            float fi = float(i);
            z = float2(
                sin(z.y * 1.85 + t * 0.35) - cos(z.x * 1.45 - fi * 0.4),
                sin(z.x * 1.65 - t * 0.28) + cos(z.y * 1.35 + fi * 0.5)
            );
            float glow = exp(-length(z) * 1.65);
            float3 c = iqPalette(fi * 0.18 + t * 0.05, float3(0.45), float3(0.45), float3(1.0), float3(0.0, 0.25, 0.65));
            accum += c * glow * 0.24;
        }
        return float3(0.02, 0.01, 0.05) + accum;
    }

    // Mode 10: Nimitz Raymarched Aurora Curtains
    float3 renderAurora(float2 p, float t) {
        float3 col = float3(0.01, 0.02, 0.06);
        float2 st = p * 20.0;
        float rnd = hash12(floor(st));
        if (rnd > 0.962 && p.y > -0.1) {
            col += float3(0.7, 0.85, 1.0) * smoothstep(0.22, 0.0, length(fract(st) - 0.5)) * 0.48;
        }

        // Curtain raymarch steps above horizon (optimized 10-step fbmLow loop)
        if (p.y > -0.25) {
            float3 auroraAccum = float3(0.0);
            for (int i = 0; i < 10; i++) {
                float fi = float(i);
                float depth = 0.8 + fi * 0.28;
                float2 uv = float2(p.x * depth, (p.y + 0.18) * depth);
                float curtain = fbmLow(float2(uv.x * 2.2 + t * 0.16 + fi * 0.11, uv.y * 0.65 - t * 0.11));
                curtain = pow(smoothstep(0.36, 0.86, curtain), 2.1);
                float heightFade = exp(-abs(p.y - 0.15 - fi * 0.022) * 3.8);
                float3 aCol = mix(float3(0.05, 0.96, 0.56), float3(0.58, 0.22, 0.96), fi / 9.0);
                auroraAccum += aCol * curtain * heightFade * 0.20;
            }
            col += auroraAccum;
        }

        // Crisp dark horizon mountain range
        float ridge = -0.35 + 0.08 * fbmLow(float2(p.x * 4.5, 1.7));
        if (p.y < ridge) {
            col *= 0.22;
        }
        return col;
    }

    // Mode 11: 3D Raymarched Infinite Octagonal Tunnel
    float3 renderTunnel(float2 p, float t) {
        float2 centered = p - float2(sin(t * 0.6) * 0.08, cos(t * 0.5) * 0.06);
        float angle = atan2(centered.y, centered.x);
        // Octagonal angular shaping
        float seg = cos(floor(0.5 + angle / 0.785398) * 0.785398 - angle);
        float r = length(centered) * seg + 0.001;
        float z = 0.55 / r + t * 2.2;
        float ribs = smoothstep(0.82, 0.98, abs(sin(z * 3.5)));
        float rails = smoothstep(0.90, 0.99, abs(sin(angle * 4.0 + z * 0.25)));
        float depthFade = smoothstep(0.04, 0.52, r);
        float3 col = mix(float3(0.06, 0.12, 0.20), float3(0.0, 0.88, 1.0), ribs * 0.7 + rails * 0.45);
        return float3(0.015, 0.02, 0.04) + col * depthFade * 0.72;
    }

    // Mode 12: Apex Supernova Chromatic Cosmic Plasma
    float3 renderApexPlasma(float2 p, float t) {
        float2 q = float2(fbmLow(p * 1.5 + t * 0.12), fbmLow(p * 1.5 + float2(3.4, 7.1) - t * 0.09));
        float f = fbm(p * 1.9 + 1.8 * q + t * 0.08);
        float3 col = iqPalette(f * 1.3 + length(q) * 0.4 + t * 0.04, float3(0.28, 0.18, 0.34), float3(0.45, 0.42, 0.48), float3(1.0, 1.0, 1.0), float3(0.0, 0.25, 0.60));
        float coreWave = exp(-abs(length(p) - fract(t * 0.22) * 0.85) * 16.0) * 0.45;
        return float3(0.02, 0.01, 0.04) + col * smoothstep(0.25, 0.90, f) * 0.68 + col * coreWave;
    }

    fragment float4 fs_theme(VertexOut in [[stage_in]], constant Uniforms &u [[buffer(0)]]) {
        float2 res = max(float2(u.width, u.height), float2(1.0));
        float aspect = res.x / res.y;
        float2 p = (in.uv - 0.5) * float2(aspect * 1.65, 1.65);
        float t = u.time;

        float3 color = float3(0.02);
        switch (u.mode) {
            case 1: color = renderMetaballs(p, t); break;
            case 2: color = renderOutrun(p, t); break;
            case 3: color = renderVoronoi(p, t); break;
            case 4: color = renderMatrixBg(in.uv, p, t); break;
            case 5: color = renderSpaceNebula(p, t); break;
            case 6: color = renderMidnightCityBg(p, t); break;
            case 7: color = renderCyberpunkBg(p, t); break;
            case 8: color = renderGargantua(p, t); break;
            case 9: color = renderAttractor(p, t); break;
            case 10: color = renderAurora(p, t); break;
            case 11: color = renderTunnel(p, t); break;
            case 12: color = renderApexPlasma(p, t); break;
            default: color = float3(0.05); break;
        }

        // Soft vignette & global intensity toning so UI cards remain clean and legible
        float vig = clamp(1.0 - dot(in.uv - 0.5, in.uv - 0.5) * 0.85, 0.35, 1.0);
        color *= vig * u.intensity;
        float a = clamp(u.overlayAlpha, 0.0, 1.0);
        return float4(clamp(color, 0.0, 1.0) * a, a);
    }
    """

    private init() {
        guard let dev = MTLCreateSystemDefaultDevice() else {
            self.device = nil
            self.commandQueue = nil
            self.pipelineState = nil
            self.compileError = "Metal unavailable"
            return
        }
        self.device = dev
        self.commandQueue = dev.makeCommandQueue()

        do {
            let library = try dev.makeLibrary(source: Self.mslSource, options: nil)
            let desc = MTLRenderPipelineDescriptor()
            desc.vertexFunction = library.makeFunction(name: "vs_theme")
            desc.fragmentFunction = library.makeFunction(name: "fs_theme")
            desc.colorAttachments[0].pixelFormat = .bgra8Unorm
            self.pipelineState = try dev.makeRenderPipelineState(descriptor: desc)
            self.compileError = nil
        } catch {
            self.pipelineState = nil
            self.compileError = "\(error)"
        }
    }
}

final class ThemeMetalNSView: MTKView, MTKViewDelegate {
    var modeIndex: Int32 = 1
    var intensity: Float = 0.74
    var overlayAlpha: Float = 1.0
    var externalPaused: Bool = false {
        didSet { updatePauseState() }
    }
    var preferredFPS: Int = 24 {
        didSet {
            if preferredFramesPerSecond != preferredFPS {
                preferredFramesPerSecond = preferredFPS
            }
        }
    }
    private let startTimestamp = ProcessInfo.processInfo.systemUptime
    private var occlusionObserver: NSObjectProtocol?

    init(modeIndex: Int32, intensity: Float, overlayAlpha: Float, preferredFPS: Int = 24) {
        self.modeIndex = modeIndex
        self.intensity = intensity
        self.overlayAlpha = overlayAlpha
        self.preferredFPS = preferredFPS
        super.init(frame: .zero, device: MetalShaderPipeline.shared.device)
        self.wantsLayer = true
        self.layer?.isOpaque = false
        self.layer?.magnificationFilter = .linear
        if let metalLayer = self.layer as? CAMetalLayer {
            metalLayer.maximumDrawableCount = 2
            metalLayer.presentsWithTransaction = false
        }
        self.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        self.colorPixelFormat = .bgra8Unorm
        self.depthStencilPixelFormat = .invalid
        self.autoResizeDrawable = false
        self.preferredFramesPerSecond = preferredFPS
        self.isPaused = true
        self.enableSetNeedsDisplay = false
        self.framebufferOnly = true
        self.delegate = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        if let obs = occlusionObserver {
            NotificationCenter.default.removeObserver(obs)
        }
        isPaused = true
        delegate = nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let obs = occlusionObserver {
            NotificationCenter.default.removeObserver(obs)
            occlusionObserver = nil
        }
        if let win = window {
            occlusionObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeOcclusionStateNotification,
                object: win,
                queue: .main
            ) { [weak self] _ in
                self?.updatePauseState()
            }
        }
        updatePauseState()
    }

    override func viewDidHide() {
        super.viewDidHide()
        updatePauseState()
    }

    override func viewDidUnhide() {
        super.viewDidUnhide()
        updatePauseState()
    }

    override func layout() {
        super.layout()
        // Render fragment shader at crisp 1x logical resolution (75% fewer GPU pixels vs 2x Retina)
        let w = max(1.0, bounds.width.rounded(.up))
        let h = max(1.0, bounds.height.rounded(.up))
        let target = CGSize(width: w, height: h)
        if drawableSize != target {
            drawableSize = target
        }
        updatePauseState()
    }

    func updatePauseState() {
        let shouldRun: Bool
        if let win = window, !isHiddenOrHasHiddenAncestor, !externalPaused {
            shouldRun = win.isVisible && win.occlusionState.contains(.visible)
        } else {
            shouldRun = false
        }
        if isPaused == shouldRun {
            isPaused = !shouldRun
        }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        autoreleasepool {
            guard !isPaused,
                  let pipeline = MetalShaderPipeline.shared.pipelineState,
                  let queue = MetalShaderPipeline.shared.commandQueue,
                  let passDesc = view.currentRenderPassDescriptor,
                  let drawable = view.currentDrawable,
                  let cmdBuf = queue.makeCommandBuffer(),
                  let encoder = cmdBuf.makeRenderCommandEncoder(descriptor: passDesc) else {
                return
            }

            let elapsed = Float(ProcessInfo.processInfo.systemUptime - startTimestamp)
            var uniforms = ShaderUniforms(
                time: elapsed,
                width: Float(view.drawableSize.width),
                height: Float(view.drawableSize.height),
                mode: modeIndex,
                intensity: intensity,
                overlayAlpha: overlayAlpha
            )

            encoder.setRenderPipelineState(pipeline)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<ShaderUniforms>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()

            cmdBuf.present(drawable)
            cmdBuf.commit()
        }
    }
}

struct MetalThemeShaderView: NSViewRepresentable {
    let modeIndex: Int32
    var intensity: Float = 0.74
    var overlayAlpha: Float = 1.0
    var preferredFPS: Int = 24
    var paused: Bool = false

    func makeNSView(context: Context) -> ThemeMetalNSView {
        let v = ThemeMetalNSView(modeIndex: modeIndex, intensity: intensity, overlayAlpha: overlayAlpha, preferredFPS: preferredFPS)
        v.externalPaused = paused
        return v
    }

    func updateNSView(_ nsView: ThemeMetalNSView, context: Context) {
        nsView.modeIndex = modeIndex
        nsView.intensity = intensity
        nsView.overlayAlpha = overlayAlpha
        nsView.preferredFPS = preferredFPS
        nsView.externalPaused = paused
    }
}
