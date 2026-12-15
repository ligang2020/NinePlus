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
                Canvas { context, size in
                    guard size.width > 1, size.height > 1 else { return }
                    let elapsed = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
                    let crosswind = min(max(wind ?? (weather == .blizzard ? 45 : 13), 0), 85)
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

struct GarageSkyWeather: View {
    let weather: TeslaWeather?
    let isDay: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        if weather == .clear && isDay {
            Canvas { context, size in
                let center = CGPoint(x: size.width * 0.78, y: size.height * 0.27)
                let radius = min(size.width, size.height) * 0.036
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                    Gradient(stops: [.init(color: Color(red: 1, green: 0.94, blue: 0.76).opacity(0.79), location: 0.02),
                                     .init(color: Color(red: 1, green: 0.86, blue: 0.59).opacity(0.24), location: 0.32),
                                     .init(color: .clear, location: 1)]),
                    center: center, startRadius: radius * 0.3, endRadius: radius * 5.8))
                let disc = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: disc), with: .radialGradient(
                    Gradient(colors: [.white, Color(red: 1, green: 0.98, blue: 0.88), Color(red: 1, green: 0.92, blue: 0.70)]),
                    center: center, startRadius: 0, endRadius: radius))
            }
        } else if weather == .cloudy {
            TimelineView(.animation(minimumInterval: 1.0 / 24, paused: reduceMotion || scenePhase != .active)) { timeline in
                Canvas { context, size in
                    let time = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
                    let width = Double(size.width)
                    for index in 0..<4 {
                        let cloudWidth = width * (0.39 + Double(index % 3) * 0.115)
                        let period = width + 2 * cloudWidth
                        let distance = time * (5 + Double(index) * 1.6) + Double(index) * period / 4
                        let x = distance.truncatingRemainder(dividingBy: period) - cloudWidth
                        let y = size.height * (0.25 + Double(index) * 0.044)
                        GarageCloudArt.draw(in: context, origin: CGPoint(x: x, y: y), width: cloudWidth, daylight: isDay, opacity: 0.88)
                    }
                }
            }
        }
    }
}

/// Layered puffs with shaded lower edges. Shared by landscape art and live clouds.
enum GarageCloudArt {
    static func draw(in context: GraphicsContext, origin: CGPoint, width: CGFloat, daylight: Bool, opacity: Double) {
        let lobes: [(CGFloat, CGFloat, CGFloat)] = [
            (-0.34, 0.020, 0.17), (-0.19, -0.025, 0.20), (-0.035, -0.064, 0.235),
            (0.13, -0.019, 0.195), (0.30, 0.014, 0.16), (-0.018, 0.042, 0.37),
            (-0.235, -0.058, 0.105), (0.108, -0.083, 0.125),
        ]
        for (x, y, scale) in lobes {
            var layer = context
            layer.translateBy(x: origin.x + x * width, y: origin.y + y * width)
            layer.scaleBy(x: 1, y: 0.39 + scale * 0.59)
            let radius = width * scale
            let cloud = Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2))
            let upper = daylight ? Color.white : Color(red: 0.57, green: 0.65, blue: 0.80)
            let lower = daylight ? Color(red: 0.83, green: 0.89, blue: 0.94) : Color(red: 0.34, green: 0.43, blue: 0.57)
            layer.fill(cloud, with: .radialGradient(Gradient(colors: [upper.opacity(opacity * 0.82), lower.opacity(opacity * 0.49), .clear]),
                                                   center: CGPoint(x: -radius * 0.08, y: -radius * 0.18), startRadius: radius * 0.20, endRadius: radius * 0.94))
        }
    }
}
