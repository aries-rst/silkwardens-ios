import SwiftUI

enum Pal {
    static let gold = Gfx.hex("#e0b04a"), sun = Gfx.hex("#ffdf55"), sand = Gfx.hex("#f4e8cd"), dim = Gfx.hex("#cbb994"), bg1 = Gfx.hex("#5b391b"), bg2 = Gfx.hex("#2f1c0c"), panel = Gfx.rgba(42, 26, 14, 0.94), turq = Gfx.hex("#7fffd4"), bad = Gfx.hex("#ff6a55")
    static let lapis = Gfx.hex("#0e2a35"), edge = Gfx.hex("#c9973a"), shine = Gfx.hex("#f2c14e"), parch = Gfx.hex("#f3e6c8"), ink = Gfx.hex("#3b2a1a"), teal = Gfx.hex("#1f6f7a"), fire = Gfx.hex("#c8431e")
    static let tint = [Gfx.hex("#e39a56"), Gfx.hex("#dbe4ec"), Gfx.hex("#ffd24a")]
}
func Txt(_ s: String, _ size: CGFloat = 14, _ color: Color = Pal.sand, _ w: Font.Weight = .regular) -> Text { Text(verbatim: s).font(.system(size: size, weight: w)).foregroundColor(color) }

/// a heading in the style of an old book
func Title(_ s: String, _ size: CGFloat = 16, _ color: Color = Pal.shine) -> Text { Text(verbatim: s).font(.system(size: size, weight: .bold, design: .serif)).foregroundColor(color) }

/// Inside the camp the buttons and windows have the colours of night tiles instead of wood
private struct CampKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues { var camp: Bool { get { self[CampKey.self] } set { self[CampKey.self] = newValue } } }

enum Look { case brown, red, on, flat }
/// Brown, red (main) or chosen button with a gold rim, as in the first version of the game
struct Btn<L: View>: View {
    var look: Look, enabled: Bool, minH: CGFloat, pad: CGFloat, f: () -> Void; let label: L
    init(_ look: Look = .brown, enabled: Bool = true, minH: CGFloat = 40, pad: CGFloat = 8, _ f: @escaping () -> Void, @ViewBuilder label: () -> L) { self.look = look; self.enabled = enabled; self.minH = minH; self.pad = pad; self.f = f; self.label = label() }
    var body: some View {
        Button(action: f) {
            label.padding(.horizontal, pad).padding(.vertical, 5).frame(maxWidth: .infinity, minHeight: minH).background(Plate(look: look)).contentShape(Rectangle())
        }.buttonStyle(Press()).disabled(!enabled).opacity(enabled ? 1 : 0.45)
    }
}
extension Btn where L == Text {
    init(_ s: String, _ look: Look = .brown, enabled: Bool = true, size: CGFloat = 15, minH: CGFloat = 40, pad: CGFloat = 8, _ f: @escaping () -> Void) { self.init(look, enabled: enabled, minH: minH, pad: pad, f) { Txt(s, size, .white, .bold) } }
}
struct Press: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.multilineTextAlignment(.center).minimumScaleFactor(0.6).scaleEffect(c.isPressed ? 0.96 : 1).brightness(c.isPressed ? 0.08 : 0) } }
struct Plate: View {
    var look = Look.brown, r: CGFloat = 9
    @Environment(\.camp) private var camp
    private var colors: (String, String) {
        switch look {
        case .red: return camp ? ("#d04e26", "#a5350f") : ("#c9432b", "#8b2114")
        case .on: return camp ? ("#2b8a97", "#1f6f7a") : ("#c9432b", "#8b2114")
        case .flat: return camp ? ("#33464f", "#26363d") : ("#4d3f30", "#3a2f24")
        case .brown: return camp ? ("#24596b", "#17414f") : ("#8a5a2e", "#5f3a19")
        }
    }
    var body: some View {
        let (a, b) = colors
        RoundedRectangle(cornerRadius: r).fill(LinearGradient(colors: [Gfx.hex(a), Gfx.hex(b)], startPoint: .top, endPoint: .bottom))
            .overlay(RoundedRectangle(cornerRadius: r).strokeBorder(look == .on ? Pal.turq : look == .flat ? Gfx.hex("#8f7c5c") : Pal.gold, lineWidth: 1.6))
    }
}
struct PicView: View { let n: String; init(_ n: String) { self.n = n }; var body: some View { if let p = Gfx.whole(n) { p.image.resizable().interpolation(.high).scaledToFit() } else { Color.clear } } }
func weaponPic(_ t: String, _ k: String) -> PicView { PicView("w_\(t)_\(TD.units[t]!.weapons.firstIndex { $0.id == k }! + 1)") }
struct Coin: View { var s: CGFloat = 14; var body: some View { Circle().fill(RadialGradient(colors: [Gfx.hex("#fff3b0"), Gfx.hex("#e9a51c")], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: s * 0.75)).overlay(Circle().strokeBorder(Gfx.hex("#9a6408"), lineWidth: 1)).frame(width: s, height: s) } }
struct Price: View { let v: Double; var size: CGFloat = 14, ok = true; init(_ v: Double, _ size: CGFloat = 14, ok: Bool = true) { self.v = v; self.size = size; self.ok = ok }; var body: some View { HStack(spacing: 3) { Coin(s: size * 0.95); Txt(String(Int(v)), size, ok ? Pal.sun : Pal.bad, .bold) }.fixedSize() } }
struct Stars: View { let n: Int; var size: CGFloat = 13; var body: some View { HStack(spacing: 2) { ForEach(0..<3, id: \.self) { i in Image(systemName: i < n ? "star.fill" : "star").font(.system(size: size, weight: .bold)).foregroundColor(Pal.sun) } } } }
func Sym(_ n: String, _ s: CGFloat = 17, _ c: Color = .white) -> some View { Image(systemName: n).font(.system(size: s, weight: .bold)).foregroundColor(c) }

/// A window in the middle of the screen
struct Panel<V: View>: View {
    @Environment(\.camp) private var camp
    var width: CGFloat = 460; let close: (() -> Void)?; let v: V
    init(width: CGFloat = 460, close: (() -> Void)? = nil, @ViewBuilder _ v: () -> V) { self.width = width; self.close = close; self.v = v() }
    var body: some View {
        GeometryReader { z in
            ZStack {
                Color.black.opacity(0.6).ignoresSafeArea().onTapGesture { close?() }
                ViewThatFits(in: .vertical) { v.padding(16); ScrollView(showsIndicators: true) { v.padding(16) } }
                    .frame(width: min(width, z.size.width - 24)).frame(maxHeight: z.size.height - 16).fixedSize(horizontal: false, vertical: true)
                    .background(RoundedRectangle(cornerRadius: 16).fill(camp ? Pal.lapis : Pal.panel).overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Pal.gold, lineWidth: 2)))
                    .overlay(alignment: .topTrailing) { if let c = close { Button(action: c) { Sym("xmark", 14).frame(width: 34, height: 34).background(Circle().fill(Gfx.hex("#8b2114")).overlay(Circle().strokeBorder(Pal.gold, lineWidth: 1.5))) }.offset(x: 9, y: -7) } }
            }.frame(width: z.size.width, height: z.size.height)
        }
    }
}
struct Enemy2D: View { let type: String; var w: CGFloat, h: CGFloat; private static let r = Render(); var body: some View { Canvas { c, _ in Enemy2D.r.foePic(c, type, w, h) }.frame(width: w, height: h) } }
struct Fighter2D: View { let type: String; var s: CGFloat = 40; private static let r = Render(); var body: some View { Canvas { c, z in var q = c; q.translateBy(x: z.width * 0.45, y: z.height * 0.9); let k = z.height / 92; q.scaleBy(x: k, y: k); Fighter2D.r.fighter(q, type) }.frame(width: s, height: s) } }
struct Volume: View {
    let name: String, icon: String, v: Int, set: (Int) -> Void
    var body: some View {
        HStack(spacing: 8) {
            Sym(icon, 15, Pal.gold).frame(width: 24); Txt(name, 14).frame(width: 78, alignment: .leading)
            Btn("−", size: 18, minH: 34) { set(v - 1) }.frame(width: 42)
            HStack(spacing: 3) { ForEach(1...10, id: \.self) { i in RoundedRectangle(cornerRadius: 2).fill(i <= v ? Pal.sun : Color.white.opacity(0.15)).frame(width: 9, height: 20) } }
            Btn("+", size: 18, minH: 34) { set(v + 1) }.frame(width: 42)
        }
    }
}
