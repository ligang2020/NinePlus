import SwiftUI
import UIKit

enum GarageBackdrop: String, CaseIterable, Identifiable {
    // Keep v62 identifiers so existing selections migrate in place.
    case studio = "Studio"
    case pearl, titanium, obsidian, jade, glacier, amber, violet, cobalt, gallery, retro, concrete
    case alpine, salt, coast, cherry, paper, bubble, radish, encore, concert, atelier, milano, nordic
    case monaco, oval, rally, alphabet, numbers, safari

    enum Motif {
        case sky, canyon, sea, skyline, hill, mountain, snow, aurora, cherry, paper, bubble
        case radish, encore, concert, editorial, fashion, nordic, race, oval, rally, type, safari
    }

    struct Artwork {
        let title: String
        let motif: Motif
        let sky: Int
        let haze: Int
        let terrain: Int
        let ground: Int
        let ink: String

        init(_ title: String, _ motif: Motif, _ sky: Int, _ haze: Int, _ terrain: Int, _ ground: Int, _ ink: String = "") {
            self.title = title
            self.motif = motif
            self.sky = sky
            self.haze = haze
            self.terrain = terrain
            self.ground = ground
            self.ink = ink
        }
    }

    var id: Self { self }
    var title: String { art.title }
    var reflectionTint: UIColor { GaragePaint.color(art.haze) }

    var photograph: String? {
        switch self {
        case .pearl, .coast, .alpine, .amber: "GaragePhoto-\(rawValue)"
        default: nil
        }
    }

    var art: Artwork {
        switch self {
        case .studio: .init("云海天际", .sky, 0x78ADCF, 0xDEEEF1, 0xA0BED0, 0xA5B9BE)
        case .pearl: .init("赤岩峡谷", .canyon, 0x689BB8, 0xEBC29E, 0x9B6850, 0x776458)
        case .titanium: .init("银湾公路", .sea, 0x789FB1, 0xD6E8E8, 0x789EA0, 0x929FA3)
        case .obsidian: .init("静夜天际", .skyline, 0x4C637A, 0xC6A0A4, 0x47576F, 0x55616B)
        case .jade: .init("抹茶丘陵", .hill, 0xA6C7AA, 0xECEDC9, 0x71A185, 0xA5B496)
        case .glacier: .init("冰川垭口", .snow, 0x8DAFD8, 0xE1EEF4, 0x7D9DBA, 0x9AB0C1)
        case .amber: .init("落日海岸", .sea, 0xD1908B, 0xFFD7A2, 0xA7888F, 0xAD9792)
        case .violet: .init("极光旷野", .aurora, 0x7D8FB8, 0xDCC5E8, 0x5B7F94, 0x8491AB)
        case .cobalt: .init("钴蓝晴空", .sky, 0x578DCE, 0xD6EAFF, 0x81AED2, 0x849FBB)
        case .gallery: .init("蜜桃云岛", .bubble, 0xE797B6, 0xFFE0CF, 0xDC9CA9, 0xD4A9B5)
        case .retro: .init("暖调邮票", .paper, 0xB9AE89, 0xF0DFAC, 0x9C9B65, 0xC6B18A, "POST")
        case .concrete: .init("石灰谷", .canyon, 0x9DBABD, 0xE0E3D1, 0x939688, 0x929187)
        case .alpine: .init("阿尔卑斯", .mountain, 0x7DA7C5, 0xDCE8E5, 0x668486, 0x829898)
        case .salt: .init("盐镜天光", .sky, 0x99B1D3, 0xF5E7E5, 0xA0B0C9, 0xC1BEC9)
        case .coast: .init("翡翠海角", .sea, 0x74B2BD, 0xDCF4DC, 0x357F83, 0x7EAA9D)
        case .cherry: .init("樱花漫步", .cherry, 0xBEB8DB, 0xFDE3E0, 0xC980A4, 0xCCA8BE)
        case .paper: .init("纸上漫游", .paper, 0xB6C2D5, 0xF2E8D3, 0x7B9DA9, 0xA5ADAB, "ROAM")
        case .bubble: .init("汽水星球", .bubble, 0x78B6D2, 0xE8F6E9, 0x67A6B9, 0x9AC2BA)
        case .radish: .init("五月天 · 萝卜田", .radish, 0x93C4CD, 0xF2EBC6, 0x86A774, 0xB8BE91)
        case .encore: .init("五月天 · 萝卜安可", .encore, 0x978AC6, 0xF2CFD9, 0x947BAF, 0xAC9AB7, "ENCORE")
        case .concert: .init("五月天 · 荧光海", .concert, 0x6179BD, 0xBBC7E6, 0x525991, 0x7E8FB1, "MAY")
        case .atelier: .init("巴黎时装周", .editorial, 0xA09B92, 0xEEE8D8, 0x807E76, 0xA29D91, "ATELIER")
        case .milano: .init("米兰潮牌", .fashion, 0xB77F76, 0xF0CDAD, 0x97665B, 0xAC847C, "MILANO")
        case .nordic: .init("北欧户外", .nordic, 0x7FA7B0, 0xDFEBDF, 0x567D7A, 0x829991, "NORTH")
        case .monaco: .init("摩纳哥赛道", .race, 0x77B4D2, 0xE8F3F3, 0x789696, 0x8C9A9E, "GP")
        case .oval: .init("极速椭圆", .oval, 0x7786AE, 0xE3DFEC, 0x5F698D, 0x838799, "24H")
        case .rally: .init("山地拉力", .rally, 0x9AB1BE, 0xFFE2BB, 0x9D886E, 0x9B8977, "RALLY")
        case .alphabet: .init("字母档案", .type, 0x7199BA, 0xDCE4DA, 0x627F9B, 0x8B9FA8, "TYPE")
        case .numbers: .init("零号片场", .type, 0x85968F, 0xDCE8BF, 0x62775D, 0x899387, "00")
        case .safari: .init("动物迁徙", .safari, 0xC69B7B, 0xF9DCAA, 0xA28361, 0xAD936F)
        }
    }
}

struct GarageStudioArt: View {
    var theme: GarageBackdrop
    var isDay: Bool

    var body: some View {
        ZStack {
            Canvas { context, size in
                LandscapePainter(context: context, size: size, isDay: isDay, theme: theme).draw()
            }
            if let photo = theme.photograph {
                GeometryReader { proxy in
                    Image(photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height * 0.92)
                        .clipped()
                        .overlay {
                            LinearGradient(colors: [isDay ? Color.white.opacity(0.48) : Color.black.opacity(0.36),
                                                    .clear], startPoint: .top, endPoint: .center)
                        }
                        .brightness(isDay ? 0.02 : -0.34)
                        .saturation(isDay ? 0.92 : 0.54)
                        .mask {
                            LinearGradient(stops: [.init(color: .black, location: 0.61),
                                                   .init(color: .black.opacity(0.52), location: 0.76),
                                                   .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)
                        }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

private struct LandscapePainter {
    let context: GraphicsContext
    let size: CGSize
    let isDay: Bool
    let theme: GarageBackdrop

    private var art: GarageBackdrop.Artwork { theme.art }
    private var bounds: CGRect { CGRect(origin: .zero, size: size) }
    private var seed: Int { theme.rawValue.utf8.reduce(0) { $0 + Int($1) } }

    func draw() {
        let haze = color(art.haze, exposure: 0.29)
        let ground = color(art.ground, exposure: 0.32)
        context.fill(Path(bounds), with: .linearGradient(
            Gradient(stops: [.init(color: color(art.sky, exposure: 0.19), location: 0),
                             .init(color: haze, location: 0.59),
                             .init(color: ground, location: 0.83),
                             .init(color: ground, location: 1)]),
            startPoint: .zero, endPoint: p(0, 1)))

        if !isDay { drawStars() }
        if art.motif == .aurora { drawAurora() }
        if [.sky, .sea, .mountain, .snow, .canyon, .hill, .rally, .nordic, .safari].contains(art.motif) {
            for index in 0..<5 {
                let x = unit(index, 1)
                let y = 0.20 + unit(index, 2) * 0.28
                GarageCloudArt.draw(in: context, origin: p(x, y), width: size.width * (0.30 + unit(index, 3) * 0.26), daylight: isDay, opacity: 0.33)
            }
        }

        switch art.motif {
        case .sky: drawHorizon()
        case .sea: drawCoast()
        case .skyline: drawSkyline()
        case .canyon: drawCanyon()
        case .mountain, .snow, .nordic, .rally, .aurora: drawMountains()
        case .hill, .cherry, .paper, .bubble, .radish, .encore, .safari: drawHills()
        case .concert: drawConcert()
        case .race, .oval: drawTrack()
        case .editorial, .fashion, .type: break
        }
        if !art.ink.isEmpty { drawTypography() }
        if art.motif == .cherry { drawPetals() }
        if art.motif == .bubble { drawBubbles() }
        if art.motif == .radish || art.motif == .encore {
            drawRadish(x: 0.82, y: 0.49, scale: 0.93)
            drawRadish(x: 0.11, y: 0.57, scale: 0.48)
        }
        if art.motif == .safari { drawBirds() }
        drawGround()
    }

    private func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * size.width, y: y * size.height) }
    private func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: x * size.width, y: y * size.height, width: w * size.width, height: h * size.height)
    }
    private func color(_ hex: Int, exposure: Double = 0.38) -> Color {
        let m = isDay ? 1 : exposure
        let r = Double((hex >> 16) & 255) / 255 * m
        let g = Double((hex >> 8) & 255) / 255 * m
        let b = Double(hex & 255) / 255 * m
        return Color(red: r, green: g, blue: b + (isDay ? 0 : 0.065))
    }
    private func unit(_ i: Int, _ channel: Int) -> CGFloat {
        let n = sin(Double(i * 151 + channel * 731 + seed) * 82.263) * 43758.5453
        return CGFloat(n - floor(n))
    }
    private func ellipse(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ fill: Color) {
        context.fill(Path(ellipseIn: box(x, y, w, h)), with: .color(fill))
    }
    private func line(_ points: [CGPoint], color: Color, width: CGFloat) {
        var path = Path()
        path.addLines(points)
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
    private func ridge(_ path: Path, top: Color, bottom: CGFloat = 0.75) {
        var terrain = path
        terrain.addLine(to: p(1.05, bottom))
        terrain.addLine(to: p(-0.05, bottom))
        terrain.closeSubpath()
        context.fill(terrain, with: .linearGradient(Gradient(colors: [top, color(art.haze, exposure: 0.29).opacity(0.94), .clear]),
                                                     startPoint: p(0, bottom - 0.40), endPoint: p(0, bottom)))
    }

    private func drawHorizon() {
        for i in 0..<3 {
            var crest = Path()
            let y = 0.57 + CGFloat(i) * 0.029
            crest.move(to: p(-0.05, y))
            crest.addCurve(to: p(1.05, y + 0.02), control1: p(0.34, y + 0.07), control2: p(0.71, y - 0.04))
            ridge(crest, top: color(art.terrain).opacity(0.25 - Double(i) * 0.05), bottom: 0.69 + CGFloat(i) * 0.035)
        }
    }
    private func drawCoast() {
        for i in 0..<9 {
            let y = 0.53 + CGFloat(i) * CGFloat(i) * 0.0029
            var wave = Path()
            wave.move(to: p(-0.05, y))
            wave.addCurve(to: p(1.05, y - 0.043), control1: p(0.34, y + 0.047), control2: p(0.74, y - 0.02))
            ridge(wave, top: color(art.terrain).opacity(0.18), bottom: y + 0.09)
            context.stroke(wave, with: .color(.white.opacity(isDay ? 0.25 : 0.09)), lineWidth: 0.7)
        }
    }
    private func drawCanyon() {
        for layer in 0..<3 {
            var cliff = Path()
            let y = 0.27 + CGFloat(layer) * 0.093
            cliff.move(to: p(-0.05, y))
            for i in 0...56 {
                let x = CGFloat(i) / 56
                let cut = x > 0.34 && x < 0.74 ? 0.25 * sin((x - 0.34) / 0.40 * .pi) : 0
                let terrace = floor(x * 8 + CGFloat(layer) * 0.4) * 0.010
                cliff.addLine(to: p(x, y + cut + terrace + unit(i, layer + 10) * 0.02))
            }
            ridge(cliff, top: color(art.terrain, exposure: 0.32 + Double(layer) * 0.06).opacity(0.66), bottom: 0.72 + CGFloat(layer) * 0.04)
        }
        for i in 0..<25 {
            let x = unit(i, 41)
            guard x < 0.35 || x > 0.72 else { continue }
            let y = 0.31 + unit(i, 42) * 0.19
            line([p(x, y), p(x - 0.005, y + 0.05), p(x - 0.014, y + 0.14)], color: .black.opacity(0.09), width: 0.8)
        }
    }
    private func drawMountains() {
        for layer in 0..<3 {
            let base = 0.53 + CGFloat(layer) * 0.043
            let peaks: [CGFloat] = layer == 0 ? [0.11, 0.27, 0.61, 0.84] : [0.08, 0.48, 0.73, 0.96]
            var skyline = Path()
            for i in 0...54 {
                let x = CGFloat(i) / 54
                let offset = CGFloat(layer) * 0.027
                var relief: CGFloat = 0
                for (index, peak) in peaks.enumerated() {
                    let influence = max(0, 1 - abs(x - peak - offset) / 0.27)
                    let height = 0.13 + unit(index + layer, 9) * 0.19
                    relief = max(relief, influence * height)
                }
                let distanceScale = 1 - CGFloat(layer) * 0.19
                let rockGrain = unit(i, layer + 20) * 0.026
                let point = p(x, base - relief * distanceScale - rockGrain)
                if i == 0 { skyline.move(to: point) } else { skyline.addLine(to: point) }
            }
            ridge(skyline, top: color(art.terrain, exposure: 0.33 + Double(layer) * 0.08).opacity(0.57 + Double(layer) * 0.14))
            if art.motif == .snow || (art.motif == .mountain && layer == 0) {
                context.stroke(skyline, with: .color(.white.opacity(isDay ? 0.50 : 0.18)), style: StrokeStyle(lineWidth: size.width * 0.008, lineCap: .round, lineJoin: .round))
            }
        }
    }
    private func drawHills() {
        for i in 0..<4 {
            let y = 0.52 + CGFloat(i) * 0.040
            var shape = Path()
            shape.move(to: p(-0.05, y))
            shape.addCurve(to: p(0.50, y + 0.044), control1: p(0.13, y - unit(i, 32) * 0.19), control2: p(0.31, y + 0.03))
            shape.addCurve(to: p(1.06, y - 0.03), control1: p(0.71, y + 0.058), control2: p(0.88, y - 0.17))
            ridge(shape, top: color(art.terrain, exposure: 0.34 + Double(i) * 0.035).opacity(0.50 + Double(i) * 0.075), bottom: y + 0.18)
        }
    }
    private func drawTypography() {
        let titleSize = min(size.width * (art.ink.count > 5 ? 0.181 : 0.31), size.height * 0.30)
        let font: Font = (art.motif == .editorial || art.motif == .fashion) ? .system(size: titleSize, weight: .regular, design: .serif) : .system(size: titleSize, weight: .black, design: .monospaced)
        let label = Text(art.ink).font(font).tracking(-titleSize * 0.06)
            .foregroundStyle((isDay ? color(art.terrain) : .white).opacity(isDay ? 0.36 : 0.23))
        context.draw(label, at: p(0.5, 0.35))
    }
    private func drawSkyline() {
        for i in 0..<43 {
            let x = CGFloat(i) / 42
            let h = 0.019 + unit(i, 15) * unit(i, 17) * 0.16
            let w = 0.018 + unit(i, 18) * 0.029
            context.fill(Path(box(x, 0.61 - h, w, h)), with: .color(color(art.terrain).opacity(0.64)))
            if i.isMultiple(of: 3) {
                for j in 1...3 {
                    ellipse(x + 0.008, 0.61 - h * CGFloat(j) / 4, 0.003, 0.003, .yellow.opacity(isDay ? 0.25 : 0.60))
                }
            }
        }
    }
    private func drawTrack() {
        if art.motif == .race { drawSkyline() }
        for i in 0..<4 {
            let y = 0.56 + CGFloat(i) * 0.035
            var track = Path()
            track.move(to: p(-0.06, y - 0.08))
            track.addCurve(to: p(1.06, y + 0.09), control1: p(0.39, y + 0.16), control2: p(0.83, y - 0.12))
            ridge(track, top: color(art.terrain).opacity(0.45), bottom: y + 0.19)
            context.stroke(track, with: .color((i == 1 ? Color.red : .white).opacity(0.45)),
                           style: StrokeStyle(lineWidth: size.width * (i == 1 ? 0.008 : 0.002), dash: i == 1 ? [size.width * 0.034, size.width * 0.024] : []))
        }
    }
    private func drawConcert() {
        for i in 0..<8 {
            let x = 0.12 + CGFloat(i) * 0.11
            var beam = Path()
            beam.move(to: p(x, 0.59))
            beam.addQuadCurve(to: p(x + (0.5 - x) * 0.75, 0.16), control: p(x + 0.04, 0.37))
            beam.addLine(to: p(x + 0.07, 0.56))
            beam.closeSubpath()
            context.fill(beam, with: .linearGradient(Gradient(colors: [.clear, (i.isMultiple(of: 2) ? Color.cyan : .pink).opacity(0.25)]), startPoint: p(0, 0.16), endPoint: p(0, 0.59)))
        }
        for i in 0..<70 {
            let x = unit(i, 3), y = 0.55 + unit(i, 4) * 0.12
            ellipse(x, y, 0.004, 0.008, (i.isMultiple(of: 2) ? Color.cyan : .pink).opacity(0.40))
        }
    }
    private func drawPetals() {
        for i in 0..<30 {
            let x = unit(i, 11), y = 0.18 + unit(i, 12) * 0.56
            ellipse(x, y, 0.009 + unit(i, 13) * 0.017, 0.004 + unit(i, 14) * 0.008,
                    color(i.isMultiple(of: 2) ? 0xFCBDCD : 0xF6D5E3, exposure: 0.49).opacity(0.70))
        }
    }
    private func drawBubbles() {
        for i in 0..<12 {
            let x = unit(i, 11), y = 0.17 + unit(i, 12) * 0.52
            let w = 0.025 + unit(i, 13) * 0.12
            let height = w * size.width / max(size.height, 1)
            let bubble = Path(ellipseIn: box(x, y, w, height))
            context.fill(bubble, with: .linearGradient(Gradient(colors: [.white.opacity(0.30), .clear, .purple.opacity(0.17)]), startPoint: p(x, y), endPoint: p(x + w, y + height)))
            context.stroke(bubble, with: .color(.white.opacity(0.32)), lineWidth: 0.7)
        }
    }
    private func drawRadish(x: CGFloat, y: CGFloat, scale: CGFloat) {
        for i in 0..<3 {
            let offset = CGFloat(i - 1) * 0.043 * scale
            var leaf = Path()
            leaf.move(to: p(x, y))
            leaf.addQuadCurve(to: p(x + offset, y - (i == 1 ? 0.12 : 0.09) * scale), control: p(x + offset * 2, y - 0.10 * scale))
            leaf.addQuadCurve(to: p(x, y), control: p(x + offset / 2, y - 0.075 * scale))
            context.fill(leaf, with: .color(color(0x58A777, exposure: 0.61)))
        }
        var body = Path()
        body.move(to: p(x - 0.076 * scale, y + 0.035 * scale))
        body.addQuadCurve(to: p(x + 0.077 * scale, y + 0.035 * scale), control: p(x, y - 0.075 * scale))
        body.addQuadCurve(to: p(x, y + 0.15 * scale), control: p(x + 0.10 * scale, y + 0.11 * scale))
        body.addQuadCurve(to: p(x - 0.076 * scale, y + 0.035 * scale), control: p(x - 0.094 * scale, y + 0.105 * scale))
        context.fill(body, with: .linearGradient(Gradient(colors: [color(0xF57F99, exposure: 0.62), color(0xFFF0DF, exposure: 0.63)]), startPoint: p(x, y), endPoint: p(x, y + 0.15 * scale)))
        for dx: CGFloat in [-0.027, 0.020] { ellipse(x + dx * scale, y + 0.039 * scale, 0.009 * scale, 0.012 * scale, .black.opacity(0.65)) }
    }
    private func drawBirds() {
        for i in 0..<11 {
            let x = 0.16 + unit(i, 62) * 0.73, y = 0.25 + unit(i, 61) * 0.23
            let w = 0.014 + unit(i, 63) * 0.029
            var bird = Path()
            bird.move(to: p(x - w, y - 0.010))
            bird.addQuadCurve(to: p(x, y), control: p(x - w * 0.43, y - 0.018))
            bird.addQuadCurve(to: p(x + w, y - 0.017), control: p(x + w * 0.53, y - 0.024))
            context.stroke(bird, with: .color(color(0x5E4B45, exposure: 0.87).opacity(0.67)), lineWidth: max(0.4, size.width * 0.0022))
        }
    }
    private func drawAurora() {
        for i in 0..<8 {
            let y = 0.24 + CGFloat(i) * 0.017
            var ribbon = Path()
            ribbon.move(to: p(-0.08, y + 0.13))
            ribbon.addCurve(to: p(1.08, y - 0.055), control1: p(0.39, y - 0.27), control2: p(0.59, y + 0.20))
            context.stroke(ribbon, with: .color(Color.mint.opacity(isDay ? 0.09 : 0.21)), lineWidth: size.width * 0.024)
        }
    }
    private func drawStars() {
        for i in 0..<35 { ellipse(unit(i, 91), unit(i, 92) * 0.46, 0.0029, 0.0029, .white.opacity(0.20 + Double(unit(i, 93)) * 0.62)) }
    }
    private func drawGround() {
        let tint = color(art.ground, exposure: 0.30)
        context.fill(Path(box(0, 0.58, 1, 0.42)), with: .linearGradient(Gradient(stops: [
            .init(color: .clear, location: 0), .init(color: tint.opacity(0.34), location: 0.38),
            .init(color: tint.opacity(0.84), location: 0.86)]), startPoint: p(0, 0.58), endPoint: p(0, 1)))
        let count = size.width < 160 ? 38 : 230
        for i in 0..<count {
            let depth = unit(i, 54), y = 0.65 + depth * depth * 0.35
            let w = (0.001 + 0.005 * unit(i, 55)) * (0.4 + depth)
            ellipse(unit(i, 53), y, w, w * 0.27, (i.isMultiple(of: 3) ? Color.white : .black).opacity(Double(depth) * (isDay ? 0.16 : 0.11)))
        }
    }
}
