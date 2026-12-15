import SwiftUI
import UIKit

// Surviving v64 identifiers keep the user's photographic selections on upgrade.
enum GarageBackdrop: String, CaseIterable, Identifiable {
    case studio = "Studio"
    case pearl, alpine, coast, amber, obsidian, atelier

    var id: Self { self }

    var title: String {
        switch self {
        case .studio: "荧光字墙"
        case .pearl: "赤岩旷野"
        case .alpine: "阿尔卑斯山道"
        case .coast: "太平洋海崖"
        case .amber: "暮色海岸"
        case .obsidian: "午夜车库"
        case .atelier: "银幕片场"
        }
    }

    var photograph: String? {
        switch self {
        case .pearl, .alpine, .coast, .amber: "GaragePhoto-\(rawValue)"
        default: nil
        }
    }

    var reflectionTint: UIColor { GaragePaint.color(accent) }

    var accent: Int {
        switch self {
        case .studio: 0xB6EC37
        case .pearl: 0xD6956D
        case .alpine: 0x93ADB1
        case .coast: 0x72A8C2
        case .amber: 0xDFAB99
        case .obsidian: 0x72A3D4
        case .atelier: 0xD8D3C8
        }
    }

    var floor: Int {
        switch self {
        case .pearl: 0x36261F
        case .alpine: 0x343833
        case .coast: 0x252F36
        case .amber: 0x362C35
        case .studio, .obsidian, .atelier: 0x101317
        }
    }
}

struct GarageStudioArt: View {
    var theme: GarageBackdrop
    var isDay: Bool

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let floor = Color(uiColor: GaragePaint.color(theme.floor))
            ZStack {
                floor
                if let photo = theme.photograph {
                    Image(photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: size.width, height: size.height * 0.83)
                        .clipped()
                        .saturation(isDay ? 0.86 : 0.55)
                        .brightness(isDay ? 0.01 : -0.23)
                        .frame(height: size.height, alignment: .top)
                        .mask {
                            LinearGradient(stops: [
                                .init(color: .black, location: 0.53),
                                .init(color: .black.opacity(0.7), location: 0.67),
                                .init(color: .clear, location: 0.82)
                            ], startPoint: .top, endPoint: .bottom)
                        }
                } else {
                    studioWall(size: size)
                }
                Image("GarageAsphalt")
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: max(1, size.height * 0.39))
                    .clipped()
                    .colorMultiply(floor)
                    .opacity(isDay ? 0.56 : 0.36)
                    .mask { LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom) }
                    .frame(height: size.height, alignment: .bottom)
                LinearGradient(stops: [
                    .init(color: .black.opacity(0.71), location: 0),
                    .init(color: .black.opacity(0.15), location: 0.30),
                    .init(color: .clear, location: 0.55),
                    .init(color: .black.opacity(0.34), location: 1)
                ], startPoint: .top, endPoint: .bottom)
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
        .accessibilityHidden(true)
    }

    private func studioWall(size: CGSize) -> some View {
        let tint = Color(uiColor: theme.reflectionTint)
        let word = theme == .studio ? "LIVE RIDE" : theme == .atelier ? "MOTION" : "AFTER HOURS"
        let fontSize = min(size.width / (theme == .obsidian ? 5.9 : 4.6), size.height * 0.29)
        return ZStack {
            RadialGradient(colors: [tint.opacity(isDay ? 0.32 : 0.19), .clear],
                           center: UnitPoint(x: 0.68, y: 0.40), startRadius: 0, endRadius: size.width * 0.77)
            VStack(spacing: -fontSize * 0.28) {
                ForEach(0..<3) { row in
                    Text(word)
                        .font(.system(size: fontSize, weight: .black, design: .default).italic())
                        .tracking(-fontSize * 0.078)
                        .fixedSize()
                        .foregroundStyle(tint.opacity(row == 1 ? (isDay ? 0.70 : 0.46) : 0.22))
                        .offset(x: CGFloat(row - 1) * fontSize * 0.45)
                }
            }
            .position(x: size.width * 0.52, y: size.height * 0.40)
            .mask { LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom) }
        }
    }
}
