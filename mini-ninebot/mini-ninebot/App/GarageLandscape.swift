import SwiftUI
import UIKit

enum GarageBackdrop: String, CaseIterable, Identifiable {
    case studio = "Studio"
    case atelier, obsidian, gallery, skylight, paddock, velvet, tunnel, prism, hangar

    // Migrate saved outdoor scenes to the default showroom.
    init?(rawValue: String) {
        switch rawValue {
        case "pearl", "alpine", "coast", "amber": self = .studio
        default:
            guard let theme = Self.allCases.first(where: { $0.rawValue == rawValue }) else { return nil }
            self = theme
        }
    }

    var id: Self { self }

    var title: String {
        switch self {
        case .studio: "云灰影棚"
        case .atelier: "暖调展厅"
        case .obsidian: "午夜灯廊"
        case .gallery: "弧幕美术馆"
        case .skylight: "天窗展厅"
        case .paddock: "赛车维修区"
        case .velvet: "酒红首映厅"
        case .tunnel: "冰蓝灯廊"
        case .prism: "霓虹车库"
        case .hangar: "银翼机库"
        }
    }

    var reflectionTint: UIColor { GaragePaint.color(accent) }

    var accent: Int {
        switch self {
        case .studio: 0xD3E5F3
        case .atelier: 0xF0C492
        case .obsidian: 0xA3BAF0
        case .gallery: 0xF0E7DB
        case .skylight: 0xB6DDF0
        case .paddock: 0xF49172
        case .velvet: 0xF397A9
        case .tunnel: 0x78DEEE
        case .prism: 0xC694F2
        case .hangar: 0xB6D1D1
        }
    }

    var wall: Int {
        switch self {
        case .studio: 0x455467
        case .atelier: 0x59463D
        case .obsidian: 0x252D45
        case .gallery: 0x5B5450
        case .skylight: 0x354D62
        case .paddock: 0x3E3C40
        case .velvet: 0x522530
        case .tunnel: 0x234956
        case .prism: 0x40375D
        case .hangar: 0x3D4B50
        }
    }

    var floor: Int {
        switch self {
        case .studio: 0x596571
        case .atelier: 0x69584D
        case .obsidian: 0x3A4456
        case .gallery: 0x67625F
        case .skylight: 0x526579
        case .paddock: 0x55555B
        case .velvet: 0x554049
        case .tunnel: 0x3B5A65
        case .prism: 0x4D465E
        case .hangar: 0x526066
        }
    }
}

/// Each showroom uses a fixed wall and a separate continuous ground layer.
/// The same composition is drawn in the picker and behind the 3D scene.
struct GarageStudioArt: View {
    var theme: GarageBackdrop
    var isDay: Bool

    var body: some View {
        Canvas { context, size in
            let width = size.width
            let height = size.height
            let tint = Color(uiColor: theme.reflectionTint)
            let wall = Color(uiColor: GaragePaint.color(theme.wall))
            let floor = Color(uiColor: GaragePaint.color(theme.floor))
            let frame = Path(CGRect(origin: .zero, size: size))
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * width, y: y * height) }
            func line(_ points: [CGPoint], color: Color, weight: CGFloat = 1) {
                let path = Path { path in
                    guard let first = points.first else { return }
                    path.move(to: first)
                    points.dropFirst().forEach { path.addLine(to: $0) }
                }
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: weight, lineCap: .round))
            }
            func glow(_ x: CGFloat, _ y: CGFloat, radius: CGFloat, color: Color) {
                context.fill(frame, with: .radialGradient(Gradient(colors: [color, .clear]),
                    center: point(x, y), startRadius: 0, endRadius: radius * width))
            }
            func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
                Path(CGRect(x: x * width, y: y * height, width: w * width, height: h * height))
            }

            context.fill(frame, with: .linearGradient(Gradient(colors: [Color(red: 0.06, green: 0.07, blue: 0.09), wall]),
                startPoint: .zero, endPoint: point(0, 0.62)))
            let brightness = isDay ? 1.0 : 0.67
            glow(0.64, 0.43, radius: 0.58, color: tint.opacity(0.27 * brightness))
            let lamp = tint.opacity(0.75 * brightness)
            let trim = tint.opacity(0.25 * brightness)

            switch theme {
            case .studio:
                // Seamless photography backdrop and two broad overhead softboxes.
                glow(0.30, 0.43, radius: 0.48, color: tint.opacity(0.37 * brightness))
                glow(0.78, 0.41, radius: 0.42, color: tint.opacity(0.30 * brightness))
                line([point(0.14, 0.30), point(0.41, 0.30)], color: trim, weight: 2)
                line([point(0.64, 0.27), point(0.92, 0.27)], color: trim, weight: 2)
            case .atelier:
                for index in 0..<31 {
                    let x = CGFloat(index) / 30
                    context.fill(rect(x, 0.16, 0.020, 0.47), with: .linearGradient(
                        Gradient(colors: [.black.opacity(0.40), trim]), startPoint: point(x, 0), endPoint: point(x + 0.02, 0)))
                }
                line([point(0, 0.57), point(1, 0.57)], color: lamp, weight: 1.5)
            case .obsidian:
                for x: CGFloat in [0.09, 0.21, 0.76, 0.86] {
                    glow(x, 0.40, radius: 0.13, color: trim)
                    line([point(x, 0.27), point(x, 0.59)], color: lamp, weight: 2)
                }
            case .gallery:
                let arch = Path { path in
                    path.move(to: point(0.16, 0.65))
                    path.addLine(to: point(0.16, 0.48))
                    path.addQuadCurve(to: point(0.84, 0.48), control: point(0.5, 0.01))
                    path.addLine(to: point(0.84, 0.65))
                }
                context.stroke(arch, with: .color(.black.opacity(0.25)), lineWidth: 8)
                context.stroke(arch, with: .color(trim), lineWidth: 2)
                glow(0.5, 0.40, radius: 0.34, color: tint.opacity(0.26 * brightness))
            case .skylight:
                context.fill(rect(0.12, 0.23, 0.76, 0.34), with: .linearGradient(
                    Gradient(colors: [trim, tint.opacity(0.45 * brightness), .clear]), startPoint: point(0, 0.23), endPoint: point(0, 0.60)))
                for index in 0...6 {
                    let x = 0.12 + CGFloat(index) * (0.76 / 6)
                    line([point(x, 0.23), point(x, 0.57)], color: .black.opacity(0.25), weight: 2)
                }
                line([point(0.12, 0.40), point(0.88, 0.40)], color: .black.opacity(0.27), weight: 2)
            case .paddock:
                for index in 0..<3 {
                    let x = 0.05 + CGFloat(index) * 0.32
                    context.fill(rect(x, 0.30, 0.26, 0.31), with: .color(.black.opacity(0.24)))
                    line([point(x, 0.31), point(x + 0.26, 0.31)], color: Color.white.opacity(0.52 * brightness), weight: 3)
                }
                context.fill(rect(0, 0.50, 1, 0.045), with: .color(trim))
            case .velvet:
                for index in 0..<19 {
                    let x = CGFloat(index) / 18
                    context.fill(rect(x, 0.13, 0.056, 0.48), with: .linearGradient(
                        Gradient(colors: [trim, .black.opacity(0.54)]), startPoint: point(x, 0), endPoint: point(x + 0.05, 0)))
                }
                glow(0.29, 0.39, radius: 0.34, color: tint.opacity(0.36 * brightness))
                glow(0.72, 0.39, radius: 0.34, color: tint.opacity(0.36 * brightness))
            case .tunnel:
                for index in 0..<5 {
                    let inset = CGFloat(index) * 0.072
                    let arch = Path { path in
                        path.move(to: point(inset, 0.61))
                        path.addQuadCurve(to: point(1 - inset, 0.61), control: point(0.5, -0.06 + inset * 1.56))
                    }
                    context.stroke(arch, with: .color(index == 0 ? lamp : trim), lineWidth: index == 0 ? 2.5 : 1.3)
                }
            case .prism:
                glow(0.17, 0.43, radius: 0.38, color: Color(red: 0.27, green: 0.69, blue: 1).opacity(0.49 * brightness))
                glow(0.83, 0.48, radius: 0.40, color: Color(red: 1, green: 0.30, blue: 0.65).opacity(0.36 * brightness))
                for index in 0..<3 {
                    let y = 0.38 + CGFloat(index) * 0.053
                    line([point(0.09, y), point(0.43 - CGFloat(index) * 0.054, y)], color: lamp, weight: 2)
                    line([point(0.72, y), point(0.91, y)], color: trim, weight: 2)
                }
            case .hangar:
                for index in 0...8 {
                    let x = CGFloat(index) / 8
                    line([point(x, 0.25), point(x, 0.60)], color: .black.opacity(0.26), weight: 2)
                }
                for y: CGFloat in [0.29, 0.41, 0.53] {
                    line([point(0, y), point(1, y)], color: trim)
                }
                line([point(0.14, 0.34), point(0.42, 0.34), point(0.86, 0.34)], color: lamp, weight: 2)
            }

            // A softly lit wall-to-floor junction survives all weather and cover sizes.
            context.fill(rect(0, 0.51, 1, 0.49), with: .linearGradient(
                Gradient(stops: [.init(color: .clear, location: 0), .init(color: floor, location: 0.25),
                                 .init(color: floor, location: 0.59), .init(color: floor.opacity(0.93), location: 1)]),
                startPoint: point(0, 0.51), endPoint: point(0, 1)))
            glow(0.56, 0.69, radius: 0.46, color: tint.opacity(0.24 * brightness))
            if theme == .paddock || theme == .hangar || theme == .skylight {
                for end: CGFloat in [-0.30, 0.18, 0.82, 1.30] {
                    line([point(0.5 + (end - 0.5) * 0.23, 0.65), point(end, 1)], color: .black.opacity(0.16))
                }
            }
            context.fill(frame, with: .linearGradient(Gradient(stops: [
                .init(color: .black.opacity(0.53), location: 0),
                .init(color: .black.opacity(0.29), location: 0.30),
                .init(color: .clear, location: 0.57),
                .init(color: .black.opacity(isDay ? 0.38 : 0.64), location: 1)
            ]), startPoint: .zero, endPoint: point(0, 1)))
        }
        .accessibilityHidden(true)
    }
}
