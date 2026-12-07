import SwiftUI

/// 聊天输入框冬季飘雪 + 边缘结霜冰晶彩蛋（纯 SwiftUI Canvas + TimelineView，零触控阻塞）。
/// - 飘雪层：悬浮于输入框上方约 112pt 区域，三层景深微粒缓降并轻柔摇摆，落至输入栏顶边自然淡出；
/// - 结霜层：沿输入框顶部边缘与右上/右侧圆角绘制冰霜高光、程序化枝状冰晶和微粒霜尘，不遮挡文字输入区；
/// - 自动适配深浅色模式、系统「减弱动态效果」并在退后台时暂停帧循环。
struct ComposerWinterSnowfallOverlay: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private static let particles: [SnowParticle] = {
        var rng = DeterministicRNG(seed: 20261207)
        return (0..<44).map { idx in
            let depth = idx % 3 // 0 = far, 1 = mid, 2 = near
            let radius: CGFloat
            let speed: Double
            let alpha: Double
            switch depth {
            case 0:
                radius = CGFloat(rng.nextRange(0.85, 1.3))
                speed = rng.nextRange(10, 16)
                alpha = rng.nextRange(0.24, 0.44)
            case 1:
                radius = CGFloat(rng.nextRange(1.35, 1.95))
                speed = rng.nextRange(17, 26)
                alpha = rng.nextRange(0.45, 0.72)
            default:
                radius = CGFloat(rng.nextRange(2.0, 2.75))
                speed = rng.nextRange(25, 36)
                alpha = rng.nextRange(0.68, 0.94)
            }
            return SnowParticle(
                xNorm: rng.nextRange(0.02, 0.98),
                yPhase: rng.nextRange(0.0, 1.0),
                radius: radius,
                speed: speed,
                swayAmp: CGFloat(rng.nextRange(4, 13)),
                swayFreq: rng.nextRange(0.45, 1.15),
                swayPhase: rng.nextRange(0.0, .pi * 2),
                baseAlpha: alpha,
                twinkleFreq: rng.nextRange(0.8, 2.0),
                hasHalo: depth == 2
            )
        }
    }()

    private var isPaused: Bool {
        scenePhase != .active || reduceMotion
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: isPaused)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas(rendersAsynchronously: true) { context, size in
                guard size.width > 10, size.height > 10 else { return }
                let height = Double(size.height)
                let width = Double(size.width)
                let flakeColor: Color = colorScheme == .dark
                    ? .white
                    : Color(red: 0.36, green: 0.62, blue: 0.90)
                let haloColor: Color = colorScheme == .dark
                    ? Color(red: 0.78, green: 0.91, blue: 1.0)
                    : Color(red: 0.48, green: 0.74, blue: 0.98)

                for p in Self.particles {
                    let progress = (p.yPhase + (t * p.speed) / height).truncatingRemainder(dividingBy: 1.0)
                    let yNorm = progress < 0 ? progress + 1.0 : progress
                    let y = yNorm * height

                    let sway = sin(t * p.swayFreq + p.swayPhase) * Double(p.swayAmp)
                    var x = p.xNorm * width + sway
                    if x < -4 { x += width + 8 }
                    if x > width + 4 { x -= width + 8 }

                    // Smooth fade-in at top, gentle melt right at composer rim
                    let topFade = min(1.0, yNorm / 0.22)
                    let bottomFade = yNorm > 0.86 ? max(0.0, (1.0 - yNorm) / 0.14) : 1.0
                    let twinkle = 0.84 + 0.16 * sin(t * p.twinkleFreq + p.swayPhase)
                    let opacity = p.baseAlpha * topFade * bottomFade * twinkle * (colorScheme == .dark ? 1.0 : 0.78)
                    guard opacity > 0.015 else { continue }

                    if p.hasHalo {
                        let haloR = p.radius * 2.15
                        let haloRect = CGRect(x: x - Double(haloR), y: y - Double(haloR), width: Double(haloR * 2), height: Double(haloR * 2))
                        context.fill(Path(ellipseIn: haloRect), with: .color(haloColor.opacity(opacity * 0.24)))
                    }

                    let r = Double(p.radius)
                    let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                    context.fill(Path(ellipseIn: rect), with: .color(flakeColor.opacity(opacity)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 输入框顶部与右侧边缘结霜冰晶层（贴合桌面端 Antigravity 2.0 冬季彩蛋质感）。
struct ComposerWinterFrostBorderOverlay: View {
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private static let frostDust: [FrostDustSpeck] = {
        var rng = DeterministicRNG(seed: 20261225)
        var specs: [FrostDustSpeck] = []
        // Concentrated near right edge & top-right corner
        for _ in 0..<68 {
            let edgeBias = pow(rng.nextRange(0.0, 1.0), 2.1)
            let xFromRight = edgeBias * 0.34 // within right 34%
            let yNorm = rng.nextRange(0.02, 0.96)
            specs.append(FrostDustSpeck(
                xNorm: 1.0 - xFromRight,
                yNorm: yNorm,
                radius: CGFloat(rng.nextRange(0.55, 1.25)),
                alpha: rng.nextRange(0.14, 0.42) * (1.0 - xFromRight / 0.38)
            ))
        }
        // Subtle top rim dusting across upper edge
        for _ in 0..<34 {
            let xNorm = rng.nextRange(0.04, 0.96)
            let yNorm = pow(rng.nextRange(0.0, 1.0), 2.4) * 0.18
            specs.append(FrostDustSpeck(
                xNorm: xNorm,
                yNorm: yNorm,
                radius: CGFloat(rng.nextRange(0.5, 1.05)),
                alpha: rng.nextRange(0.10, 0.30)
            ))
        }
        return specs
    }()

    private static let crystals: [FrostCrystalBranch] = [
        // Top-right corner cluster (signature desktop look)
        FrostCrystalBranch(anchorX: 0.965, anchorY: 0.04, angleDeg: 142, length: 24, twigs: 3, alpha: 0.44),
        FrostCrystalBranch(anchorX: 0.985, anchorY: 0.10, angleDeg: 162, length: 20, twigs: 3, alpha: 0.38),
        FrostCrystalBranch(anchorX: 0.925, anchorY: 0.02, angleDeg: 120, length: 18, twigs: 2, alpha: 0.34),
        FrostCrystalBranch(anchorX: 0.875, anchorY: 0.01, angleDeg: 108, length: 14, twigs: 2, alpha: 0.26),
        FrostCrystalBranch(anchorX: 0.825, anchorY: 0.01, angleDeg: 95, length: 11, twigs: 2, alpha: 0.22),
        // Right edge downward crystals
        FrostCrystalBranch(anchorX: 0.995, anchorY: 0.28, angleDeg: 175, length: 17, twigs: 2, alpha: 0.34),
        FrostCrystalBranch(anchorX: 0.995, anchorY: 0.48, angleDeg: 192, length: 15, twigs: 2, alpha: 0.30),
        FrostCrystalBranch(anchorX: 0.995, anchorY: 0.68, angleDeg: 205, length: 19, twigs: 3, alpha: 0.36),
        FrostCrystalBranch(anchorX: 0.980, anchorY: 0.86, angleDeg: 222, length: 16, twigs: 2, alpha: 0.30),
        // Delicate top-left hint for balance
        FrostCrystalBranch(anchorX: 0.045, anchorY: 0.02, angleDeg: 42, length: 14, twigs: 2, alpha: 0.22),
        FrostCrystalBranch(anchorX: 0.105, anchorY: 0.01, angleDeg: 70, length: 11, twigs: 2, alpha: 0.17),
    ]

    private var isPaused: Bool {
        scenePhase != .active || reduceMotion
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 15.0, paused: isPaused)) { timeline in
            let t = reduceMotion ? 0.0 : timeline.date.timeIntervalSinceReferenceDate
            let shimmer = 0.88 + 0.12 * sin(t * 1.15)
            Canvas(rendersAsynchronously: true) { context, size in
                guard size.width > 40, size.height > 20 else { return }

                let frostPrimary: Color = colorScheme == .dark
                    ? Color(red: 0.86, green: 0.94, blue: 1.0)
                    : Color(red: 0.32, green: 0.58, blue: 0.88)
                let frostHighlight: Color = colorScheme == .dark
                    ? .white
                    : Color(red: 0.45, green: 0.72, blue: 0.96)
                let modeScale: Double = colorScheme == .dark ? 1.0 : 0.72

                // 1. Crisp icy top rim line (echoes frost resting on top edge)
                let topInset = min(cornerRadius * 0.68, 18)
                var topRim = Path()
                topRim.move(to: CGPoint(x: topInset, y: 0.8))
                topRim.addLine(to: CGPoint(x: size.width - topInset, y: 0.8))
                context.stroke(
                    topRim,
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: frostHighlight.opacity(0.05 * modeScale), location: 0.0),
                            .init(color: frostHighlight.opacity(0.45 * shimmer * modeScale), location: 0.25),
                            .init(color: frostHighlight.opacity(0.68 * shimmer * modeScale), location: 0.78),
                            .init(color: frostHighlight.opacity(0.28 * shimmer * modeScale), location: 1.0),
                        ]),
                        startPoint: CGPoint(x: topInset, y: 0),
                        endPoint: CGPoint(x: size.width - topInset, y: 0)
                    ),
                    style: StrokeStyle(lineWidth: 1.3, lineCap: .round)
                )

                // 2. Soft frosted haze in the top-right corner
                let cornerCenter = CGPoint(x: size.width - 8, y: 8)
                let hazeRadius = min(size.width * 0.28, 96)
                let hazeRect = CGRect(
                    x: cornerCenter.x - hazeRadius,
                    y: cornerCenter.y - hazeRadius,
                    width: hazeRadius * 2,
                    height: hazeRadius * 2
                )
                context.fill(
                    Path(ellipseIn: hazeRect),
                    with: .radialGradient(
                        Gradient(colors: [
                            frostPrimary.opacity(0.14 * shimmer * modeScale),
                            frostPrimary.opacity(0.04 * shimmer * modeScale),
                            .clear
                        ]),
                        center: cornerCenter,
                        startRadius: 2,
                        endRadius: hazeRadius
                    )
                )

                // 3. Procedural dendritic ice crystal needles
                for branch in Self.crystals {
                    let start = CGPoint(x: branch.anchorX * size.width, y: branch.anchorY * size.height)
                    let rad = branch.angleDeg * .pi / 180.0
                    let end = CGPoint(
                        x: start.x + cos(rad) * branch.length,
                        y: start.y + sin(rad) * branch.length
                    )

                    var path = Path()
                    path.move(to: start)
                    path.addLine(to: end)

                    for i in 1...branch.twigs {
                        let frac = CGFloat(i) / CGFloat(branch.twigs + 1)
                        let origin = CGPoint(
                            x: start.x + (end.x - start.x) * frac,
                            y: start.y + (end.y - start.y) * frac
                        )
                        let twigLen = branch.length * (0.44 - 0.08 * frac)
                        for sign in [-1.0, 1.0] {
                            let twigRad = rad + sign * (52.0 * .pi / 180.0)
                            path.move(to: origin)
                            path.addLine(to: CGPoint(
                                x: origin.x + cos(twigRad) * twigLen,
                                y: origin.y + sin(twigRad) * twigLen
                            ))
                        }
                    }

                    context.stroke(
                        path,
                        with: .color(frostPrimary.opacity(branch.alpha * shimmer * modeScale)),
                        style: StrokeStyle(lineWidth: 0.75, lineCap: .round, lineJoin: .round)
                    )
                }

                // 4. Fine stippled frost dust
                for speck in Self.frostDust {
                    let cx = speck.xNorm * size.width
                    let cy = speck.yNorm * size.height
                    let r = speck.radius
                    let rect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
                    context.fill(
                        Path(ellipseIn: rect),
                        with: .color(frostPrimary.opacity(speck.alpha * shimmer * modeScale))
                    )
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct SnowParticle {
    let xNorm: Double
    let yPhase: Double
    let radius: CGFloat
    let speed: Double
    let swayAmp: CGFloat
    let swayFreq: Double
    let swayPhase: Double
    let baseAlpha: Double
    let twinkleFreq: Double
    let hasHalo: Bool
}

private struct FrostDustSpeck {
    let xNorm: Double
    let yNorm: Double
    let radius: CGFloat
    let alpha: Double
}

private struct FrostCrystalBranch {
    let anchorX: Double
    let anchorY: Double
    let angleDeg: Double
    let length: CGFloat
    let twigs: Int
    let alpha: Double
}

private struct DeterministicRNG {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    mutating func nextUnit() -> Double {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        z = z ^ (z >> 31)
        return Double(z >> 11) / Double(1 << 53)
    }

    mutating func nextRange(_ low: Double, _ high: Double) -> Double {
        low + (high - low) * nextUnit()
    }
}
