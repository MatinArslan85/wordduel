import SwiftUI

enum TutuMood { case normal, happy, sad, oops }

private extension Path {
    /// Minimal SVG path-data parser (M L C Q Z, absolute + relative l/q/c/m).
    static func svg(_ d: String) -> Path {
        var path = Path()
        let scanner = Scanner(string: d)
        scanner.charactersToBeSkipped = CharacterSet(charactersIn: " ,\n")
        var cur = CGPoint.zero
        var cmd: Character = "M"
        func num() -> CGFloat? { var v = 0.0; return scanner.scanDouble(&v) ? CGFloat(v) : nil }
        while !scanner.isAtEnd {
            if let c = scanner.scanCharacters(from: CharacterSet.letters)?.first { cmd = c }
            let rel = cmd.isLowercase
            switch Character(cmd.uppercased()) {
            case "M":
                guard let x = num(), let y = num() else { return path }
                cur = rel ? CGPoint(x: cur.x + x, y: cur.y + y) : CGPoint(x: x, y: y)
                path.move(to: cur); cmd = rel ? "l" : "L"
            case "L":
                guard let x = num(), let y = num() else { return path }
                cur = rel ? CGPoint(x: cur.x + x, y: cur.y + y) : CGPoint(x: x, y: y)
                path.addLine(to: cur)
            case "C":
                guard let x1 = num(), let y1 = num(), let x2 = num(), let y2 = num(), let x = num(), let y = num() else { return path }
                let o = rel ? cur : .zero
                let end = CGPoint(x: o.x + x, y: o.y + y)
                path.addCurve(to: end, control1: CGPoint(x: o.x + x1, y: o.y + y1), control2: CGPoint(x: o.x + x2, y: o.y + y2))
                cur = end
            case "Q":
                guard let x1 = num(), let y1 = num(), let x = num(), let y = num() else { return path }
                let o = rel ? cur : .zero
                let end = CGPoint(x: o.x + x, y: o.y + y)
                path.addQuadCurve(to: end, control: CGPoint(x: o.x + x1, y: o.y + y1))
                cur = end
            case "Z":
                path.closeSubpath()
            default:
                return path
            }
        }
        return path
    }
}

struct TutuPalette {
    let body, head, wing, belly: Color
    static func forSkin(_ id: String) -> TutuPalette {
        switch id {
        case "color.blue": return .init(body: Color(hex: 0x38BDF8), head: Color(hex: 0x7DD3FC), wing: Color(hex: 0x1D4ED8), belly: Color(hex: 0xFDE68A))
        case "color.purple": return .init(body: Color(hex: 0xA78BFA), head: Color(hex: 0xC4B5FD), wing: Color(hex: 0x6D28D9), belly: Color(hex: 0xFCE7F3))
        case "color.red": return .init(body: Color(hex: 0xF87171), head: Color(hex: 0xFCA5A5), wing: Color(hex: 0xB91C1C), belly: Color(hex: 0xFEF3C7))
        case "color.gold": return .init(body: Color(hex: 0xFBBF24), head: Color(hex: 0xFDE68A), wing: Color(hex: 0xD97706), belly: Color(hex: 0xFFFBEB))
        default: return .init(body: Color(hex: 0x22C55E), head: Color(hex: 0x4ADE80), wing: Color(hex: 0x2563EB), belly: Color(hex: 0xFDE68A))
        }
    }
}

/// Native SwiftUI drawing of the Tutu parrot mascot (200x200 design space).
struct TutuView: View {
    var mood: TutuMood = .normal
    var size: CGFloat = 100
    var skinColor = "color.green"
    var hat = "hat.none"
    var face = "face.none"
    @State private var bounce = false

    var body: some View {
        let pal = TutuPalette.forSkin(skinColor)
        Canvas { ctx, sz in
            let s = sz.width / 200
            var c = ctx
            c.scaleBy(x: s, y: s)
            func fill(_ d: String, _ color: Color) { c.fill(Path.svg(d), with: .color(color)) }
            func stroke(_ d: String, _ color: Color, _ w: CGFloat) {
                c.stroke(Path.svg(d), with: .color(color), style: StrokeStyle(lineWidth: w, lineCap: .round))
            }
            func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ color: Color, rot: Double = 0) {
                var cc = c
                cc.translateBy(x: cx, y: cy); cc.rotate(by: .degrees(rot))
                cc.fill(Path(ellipseIn: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2)), with: .color(color))
            }
            func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ color: Color) { ellipse(cx, cy, r, r, color) }

            fill("M84 168 L70 198 L90 192 L100 172Z", pal.wing)
            fill("M116 168 L130 198 L110 192 L100 172Z", pal.wing.opacity(0.85))
            fill("M94 170 L100 199 L106 170Z", Color(hex: 0xE5484D))
            fill("M100 40 C92 18 98 6 106 2 C104 16 110 26 108 42Z", Color(hex: 0xE5484D))
            fill("M92 44 C78 28 78 16 82 8 C86 22 96 30 100 44Z", Color(hex: 0xF97316))
            fill("M108 44 C120 30 126 22 126 12 C130 26 124 38 114 48Z", Color(hex: 0xF59E0B))
            ellipse(100, 112, 60, 68, pal.body)
            c.fill(Path(ellipseIn: CGRect(x: 40, y: 44, width: 120, height: 136)),
                   with: .radialGradient(Gradient(colors: [.clear, .black.opacity(0.18)]), center: CGPoint(x: 80, y: 80), startRadius: 60, endRadius: 140))
            ellipse(100, 138, 36, 38, pal.belly)
            ellipse(46, 124, 17, 38, pal.wing, rot: 16)
            stroke("M38 150 q6 10 14 10", pal.wing.opacity(0.6), 3)
            ellipse(154, 124, 17, 38, pal.wing, rot: -16)
            stroke("M162 150 q-6 10 -14 10", pal.wing.opacity(0.6), 3)
            ellipse(100, 92, 44, 32, pal.head)
            circle(70, 112, 7, Color(hex: 0xFB7185).opacity(0.55))
            circle(130, 112, 7, Color(hex: 0xFB7185).opacity(0.55))

            let ink = Color(hex: 0x111113)
            switch mood {
            case .happy:
                stroke("M68 92 Q80 76 92 92", ink, 5); stroke("M108 92 Q120 76 132 92", ink, 5)
            case .sad, .oops:
                circle(80, 90, 14, .white); circle(120, 90, 14, .white)
                circle(80, 95, 7, ink); circle(120, 95, 7, ink)
                stroke("M66 74 L92 80 M134 74 L108 80", ink, 4)
            case .normal:
                circle(80, 88, 15, .white); circle(120, 88, 15, .white)
                circle(82, 89, 8, ink); circle(122, 89, 8, ink)
                circle(85, 85, 3, .white); circle(125, 85, 3, .white)
            }
            fill("M100 98 C86 98 82 108 86 116 C90 124 98 128 100 136 C102 128 110 124 114 116 C118 108 114 98 100 98Z", Color(hex: 0xF59E0B))
            fill("M90 118 C94 124 98 128 100 136 C102 128 106 124 110 118 C106 122 94 122 90 118Z", Color(hex: 0xB45309))
            circle(94, 106, 2, Color(hex: 0xB45309)); circle(106, 106, 2, Color(hex: 0xB45309))
            stroke("M84 176 l-6 8 M84 176 l0 9 M84 176 l6 8 M116 176 l-6 8 M116 176 l0 9 M116 176 l6 8", Color(hex: 0xF59E0B), 4)

            // Face accessories
            if face == "face.shades" {
                c.fill(Path(roundedRect: CGRect(x: 60, y: 78, width: 36, height: 22), cornerRadius: 8), with: .color(.black.opacity(0.9)))
                c.fill(Path(roundedRect: CGRect(x: 104, y: 78, width: 36, height: 22), cornerRadius: 8), with: .color(.black.opacity(0.9)))
                stroke("M96 86 L104 86", .black, 3)
            } else if face == "face.glasses" {
                c.stroke(Path(ellipseIn: CGRect(x: 63, y: 71, width: 34, height: 34)), with: .color(Color(hex: 0x374151)), lineWidth: 3)
                c.stroke(Path(ellipseIn: CGRect(x: 103, y: 71, width: 34, height: 34)), with: .color(Color(hex: 0x374151)), lineWidth: 3)
                stroke("M97 88 L103 88", Color(hex: 0x374151), 3)
            }
            // Hats
            switch hat {
            case "hat.party":
                fill("M100 6 L72 52 L128 52Z", Color(hex: 0xEC4899))
                fill("M86 34 L114 34 L121 46 L79 46Z", Color(hex: 0xFDE047).opacity(0.9))
                circle(100, 6, 6, Color(hex: 0xFDE047))
            case "hat.crown":
                fill("M66 52 L70 20 L86 36 L100 12 L114 36 L130 20 L134 52Z", Color(hex: 0xFBBF24))
                circle(100, 30, 4, Color(hex: 0xEF4444)); circle(80, 40, 3, Color(hex: 0x3B82F6)); circle(120, 40, 3, Color(hex: 0x22C55E))
            case "hat.top":
                c.fill(Path(roundedRect: CGRect(x: 56, y: 44, width: 88, height: 8), cornerRadius: 4), with: .color(Color(hex: 0x1F2937)))
                c.fill(Path(roundedRect: CGRect(x: 72, y: 8, width: 56, height: 40), cornerRadius: 4), with: .color(Color(hex: 0x1F2937)))
                c.fill(Path(CGRect(x: 72, y: 36, width: 56, height: 7)), with: .color(Color(hex: 0xE5484D)))
            default: break
            }
        }
        .frame(width: size, height: size)
        .scaleEffect(bounce ? 1.06 : 1)
        .rotationEffect(.degrees(mood == .oops ? (bounce ? 4 : -4) : 0))
        .animation(.spring(response: 0.35, dampingFraction: 0.45), value: mood)
        .animation(.easeInOut(duration: 0.18).repeatCount(mood == .oops ? 5 : 1, autoreverses: true), value: bounce)
        .onChange(of: mood) { _, _ in bounce.toggle() }
        .accessibilityHidden(true)
    }
}

/// Tutu using whatever skin the player currently has equipped.
struct MyTutu: View {
    @Environment(AppStore.self) private var store
    var mood: TutuMood = .normal
    var size: CGFloat = 100
    var body: some View {
        TutuView(mood: mood, size: size, skinColor: store.data.color, hat: store.data.hat, face: store.data.face)
    }
}
