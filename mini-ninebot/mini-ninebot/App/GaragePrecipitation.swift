import SwiftUI

/// Splits precipitation around the car so the near field does not flatten the scene.
struct GaragePrecipitation: View {
    let weather: TeslaWeather?
    let wind: Double?
    let foreground: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        if let weather, weather.isWet || weather == .snow || weather == .blizzard {
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || scenePhase != .active)) { timeline in
                let elapsed = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
                let crosswind = min(max(wind ?? (weather == .blizzard ? 45 : 13), 0), 85)
                Canvas(rendersAsynchronously: true) { context, size in
                    guard size.width > 1, size.height > 1 else { return }
                    if foreground && (weather == .storm || weather == .blizzard) {
                        drawGroundHaze(elapsed: elapsed, size: size, context: context,
                                       strength: weather == .blizzard ? 0.25 : weather == .storm ? 0.16 : 0.09)
                    }
                    if weather.isWet {
                        drawRain(weather, wind: crosswind, elapsed: elapsed, size: size, context: context)
                        if foreground && weather != .ice {
                            drawSplashes(elapsed: elapsed, size: size, context: context)
                        }
                    } else {
                        drawSnow(weather, wind: crosswind, elapsed: elapsed, size: size, context: context)
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func drawRain(_ weather: TeslaWeather, wind: Double, elapsed: Double, size: CGSize, context: GraphicsContext) {
        let count = weather == .storm ? 242 : weather == .ice ? 18 : 48
        for index in 0..<(foreground ? count / 2 : count) {
            let depth = seed(index, 2)
            let speed = (foreground ? 460.0 : 290.0) + 250 * depth
            let heavy = weather == .storm
            let length = (foreground ? 9.0 : 5.0) + (heavy ? 26 : 9) * depth
            let drift = wind * 2.0 + 18
            let y = wrap(elapsed * speed + seed(index, 3) * size.height, period: size.height + 2 * length) - length
            let x = wrap(seed(index, 0) * size.width + elapsed * drift, period: size.width + 24) - 12
            let start = CGPoint(x: x - (drift / speed) * length, y: y - length)
            let end = CGPoint(x: x, y: y)
            var path = Path()
            path.move(to: start)
            path.addLine(to: end)
            let alpha = (foreground ? 0.19 : 0.16) + depth * (heavy ? 0.23 : 0.14)
            context.stroke(path, with: .linearGradient(
                Gradient(colors: [.clear, Color(red: 0.78, green: 0.89, blue: 1).opacity(alpha), .white.opacity(alpha * 0.55)]),
                startPoint: start, endPoint: end
            ), style: StrokeStyle(lineWidth: 0.45 + depth * (foreground ? 1.2 : 0.55), lineCap: .round))
        }
    }

    private func drawSnow(_ weather: TeslaWeather, wind: Double, elapsed: Double, size: CGSize, context: GraphicsContext) {
        let severe = weather == .blizzard
        let count = severe ? 262 : 36
        for index in 0..<(foreground ? count / 2 : count) {
            let depth = seed(index, 2)
            let speed = (severe ? 58.0 : 24.0) + depth * 44
            let drift = (severe ? 35.0 : 4.0) + wind * (foreground ? 1.7 : 0.8)
            let phase = seed(index, 4) * 2 * .pi
            let sway = sin(elapsed * (1.1 + depth) + phase) * (8 + depth * 12)
            let x = wrap(seed(index, 0) * size.width + elapsed * drift + sway, period: size.width + 32) - 16
            let y = wrap(seed(index, 3) * size.height + elapsed * speed, period: size.height + 20) - 10
            let radius = (foreground ? 0.8 : 0.5) + depth * (foreground ? 3.0 : 1.6)
            let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
            let opacity = (foreground ? 0.55 : 0.33) + depth * 0.23
            context.fill(Path(ellipseIn: rect), with: .radialGradient(
                Gradient(colors: [.white.opacity(opacity), .white.opacity(opacity * 0.54), .clear]),
                center: CGPoint(x: x, y: y), startRadius: 0, endRadius: radius
            ))
        }
    }

    private func drawGroundHaze(elapsed: Double, size: CGSize, context: GraphicsContext, strength: Double) {
        for index in 0..<5 {
            let x = wrap(elapsed * (9 + seed(index, 1) * 12) + seed(index, 0) * size.width, period: size.width * 1.8) - size.width * 0.4
            let y = size.height * (0.68 + seed(index, 2) * 0.18)
            let radius = size.width * (0.19 + seed(index, 3) * 0.16)
            var mist = context
            mist.translateBy(x: x, y: y)
            mist.scaleBy(x: 1, y: 0.16 + seed(index, 4) * 0.09)
            let rect = CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)
            mist.fill(Path(ellipseIn: rect), with: .radialGradient(
                Gradient(colors: [Color(red: 0.71, green: 0.80, blue: 0.87).opacity(strength), .clear]),
                center: .zero, startRadius: 0, endRadius: radius
            ))
        }
    }

    private func drawSplashes(elapsed: Double, size: CGSize, context: GraphicsContext) {
        for index in 0..<14 {
            let progress = wrap(elapsed * (0.84 + seed(index, 1)) + seed(index, 4), period: 1)
            guard progress < 0.35 else { continue }
            let growth = progress / 0.35
            let x = 12 + (size.width - 24) * seed(index, 0)
            let y = size.height * (0.66 + 0.29 * seed(index, 3))
            let radius = 1 + growth * (5 + seed(index, 2) * 4)
            let rect = CGRect(x: x - radius, y: y - radius * 0.2, width: radius * 2, height: radius * 0.4)
            context.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(0.22 * (1 - growth))), lineWidth: 0.7)
        }
    }

    private func seed(_ index: Int, _ channel: Int) -> Double {
        let sample = sin(Double((index + 1) * 23 + (channel + 1) * 3571) * 12.9898) * 43758.5453
        return sample - floor(sample)
    }

    private func wrap(_ value: Double, period: Double) -> Double {
        value - floor(value / period) * period
    }
}
