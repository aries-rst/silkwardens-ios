import SwiftUI

/// What the battle screen tells the picture: chosen skill, circles, a dragged fighter
struct BUi {
    var mode: String?, mouse: (Double, Double)?, rainOn = false
    var dragType: String?, dragMoved = false, dragPad: Pad?
    var place: String?, preview: (Double, Double, Double)?, selected: (Double, Double)?
    /// training: the place to tap
    var hint: (Double, Double)?
}
private final class Fx {
    let kind: String; var x, y: Double; let life: Double
    var t = 0.0, vx = 0.0, vy = 0.0, r = 0.0, color = Color.white, text = "", n = 0, enemy = "", face = 1.0, tx = 0.0, ty = 0.0, w = 0.0
    init(_ k: String, _ x: Double, _ y: Double, _ l: Double, _ set: (Fx) -> Void = { _ in }) { kind = k; self.x = x; self.y = y; life = l; set(self) }
}

/// Port of Render.kt: the field is 1280 x 720 units, a cell is 80 units
final class Render {
    static let U = 80.0, W = 1280.0, H = 720.0
    private static let CROP = 1.14, BY_CITY = [7, 5, 5, 3, 3, 3, 5, 6, 4, 7, 5, 3, 7, 3, 7, 4, 8, 3, 3, 8, 8, 6, 5, 4, 8, 8, 5, 7, 9, 7, 5, 9]
    private var fx = [Fx](), clock = 0.0
    typealias C = GraphicsContext

    static func mapName(_ n: Int) -> String { n <= 2 ? "map_0\(n)" : "map_0\(BY_CITY[min(n - 3, BY_CITY.count - 1)])" }
    /// sheets that a battle needs for these enemies
    static func sheets(_ types: [String]) -> [String] {
        types.flatMap { t -> [String] in
            if OWN[t] != nil { return ["boss_\(t)", "boss_\(t)_up", "boss_\(t)_down", "\(t)_death"] }
            let b = baseOf(t); if let s = SHEETS[b] { return [s.0, "\(b)_death"] }
            return [SPR[b]?.path ?? "", "\(b)_gallop", "foe_\(b)_up", "foe_\(b)_down", "\(b)_death"].filter { $0 != "" && (GALLOP_AX[b] != nil || !$0.hasSuffix("_gallop")) }
        }
    }

    // ---------- helpers ----------
    private func box(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path { Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)) }
    private func ell(_ c: C, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ fill: Color, _ line: Color? = nil, _ sw: Double = 2) {
        let p = box(x, y, rx, ry); c.fill(p, with: .color(fill)); if let l = line { c.stroke(p, with: .color(l), lineWidth: sw) }
    }
    private func ring(_ c: C, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ col: Color, _ w: Double) { c.stroke(box(x, y, rx, ry), with: .color(col), lineWidth: w) }
    private func seg(_ c: C, _ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ col: Color, _ w: Double) {
        var p = Path(); p.move(to: CGPoint(x: x0, y: y0)); p.addLine(to: CGPoint(x: x1, y: y1)); c.stroke(p, with: .color(col), style: StrokeStyle(lineWidth: w, lineCap: .round))
    }
    private func circle(_ c: C, _ x: Double, _ y: Double, _ r: Double, _ q: (Double, Double, Double)) {
        let p = box(x * Render.U, y * Render.U, r * Render.U, r * Render.U)
        c.fill(p, with: .color(Gfx.rgba(q.0, q.1, q.2, 0.14))); c.stroke(p, with: .color(Gfx.rgba(q.0, q.1, q.2, 0.8)), lineWidth: 2)
    }
    private func bar(_ c: C, _ x: Double, _ y: Double, _ w: Double, _ k: Double, _ col: Color? = nil) {
        c.fill(Path(CGRect(x: x - w / 2 - 1, y: y - 1, width: w + 2, height: 7)), with: .color(Gfx.rgba(20, 12, 6, 0.75)))
        c.fill(Path(CGRect(x: x - w / 2, y: y, width: w * max(0, k), height: 5)), with: .color(col ?? Gfx.hex(k > 0.5 ? "#69d24a" : k > 0.25 ? "#f0b52c" : "#e8453a")))
    }
    private func label(_ c: C, _ s: String, _ x: Double, _ y: Double, _ col: Color, _ a: Double = 1) {
        var c = c; c.opacity = a; let f = Font.system(size: 22, weight: .heavy)
        for (dx, dy) in [(-2.0, 0.0), (2, 0), (0, -2), (0, 2)] { c.draw(Text(s).font(f).foregroundColor(Gfx.hex("#2a1808")), at: CGPoint(x: x + dx, y: y - 7 + dy)) }
        c.draw(Text(s).font(f).foregroundColor(col), at: CGPoint(x: x, y: y - 7))
    }
    private func star(_ c: C, _ x: Double, _ y: Double, _ r: Double, _ col: Color) {
        var p = Path()
        for i in 0..<10 { let a = -Double.pi / 2 + Double(i) * Double.pi / 5, q = i % 2 == 0 ? r : r * 0.45, pt = CGPoint(x: x + cos(a) * q, y: y + sin(a) * q); if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) } }
        p.closeSubpath(); c.fill(p, with: .color(col)); c.stroke(p, with: .color(Gfx.hex("#4a2c00")), lineWidth: 1.2)
    }
    private func put(_ c: C, _ p: Pic?, _ x: Double, _ y: Double, _ w: Double, _ h: Double) { if let p = p { c.draw(p.image, in: CGRect(x: x, y: y, width: w, height: h)) } }
    private func at(_ c: C, _ x: Double, _ y: Double) -> C { var q = c; q.translateBy(x: x, y: y); return q }

    // ---------- enemies ----------
    private static let SHEETS = ["infantry": ("enemy_infantry", 0.28), "shield": ("sheet_shield", 0.3), "iron": ("sheet_iron", 0.31), "sapper": ("sheet_sapper", 0.28), "banner": ("sheet_banner", 0.3)]
    private struct Spr { let path: String, h, ax: Double, sh, top: Double; init(_ p: String, _ h: Double, _ a: Double, _ s: Double, _ t: Double) { path = p; self.h = h; ax = a; sh = s; top = t } }
    private static let SPR = ["rider": Spr("foe_rider", 97, 0.46, 30, 94), "horsearcher": Spr("foe_horsearcher", 99, 0.54, 30, 97), "armored": Spr("foe_armored", 99, 0.53, 31, 94), "cataphract": Spr("foe_cataphract", 106, 0.41, 35, 113),
                              "commander": Spr("foe_commander", 109, 0.56, 38, 128), "chariot": Spr("foe_chariot", 112, 0.5, 70, 126), "ram": Spr("foe_ram", 86, 0.48, 50, 84), "tower": Spr("foe_tower", 152, 0.5, 40, 164)]
    private static let GALLOP_AX = ["rider": 0.487, "horsearcher": 0.502, "armored": 0.505, "cataphract": 0.498, "commander": 0.491]
    private static let SHADOW: [String: Double] = ["infantry": 14, "shield": 16, "iron": 17, "sapper": 14, "banner": 15], FOOT_TOP: [String: Double] = ["infantry": 66, "shield": 66, "iron": 68, "sapper": 66, "banner": 98]
    private static let OWN: [String: Double] = ["giant_shield": 128, "giant_mace": 130, "chief": 128, "general": 134]
    private static let FDEATH: [String: (Double, Double)] = ["infantry": (0.25, 318.0 / 340), "shield": (0.22, 352.0 / 370), "iron": (0.27, 312.0 / 330), "sapper": (0.2, 0.95), "banner": (0.24, 402.0 / 420), "chariot": (0.34, 0.966), "ram": (0.2, 0.975), "tower": (0.26, 0.98),
        "chief": (0.27, 0.976), "giant_mace": (0.28, 0.976), "general": (0.32, 0.976), "giant_shield": (0.29, 0.974), "rider": (0.3, 0.97), "horsearcher": (0.3, 0.97), "armored": (0.3, 0.97), "cataphract": (0.3, 0.97), "commander": (0.3, 0.97)]

    private static func baseOf(_ t: String) -> String { let a = TD.enemies[t]!.art; return a == "" ? t : a }
    private static func big(_ t: String) -> Double { let d = TD.enemies[t]!; return d.art != "" ? d.big : 1 }
    static func shadowTop(_ t: String) -> (Double, Double) {
        if let h = OWN[t] { return (30, h) }
        let b = baseOf(t), k = big(t)
        return (((SPR[b]?.sh ?? SHADOW[b] ?? 16) * k).rounded(.down), ((SPR[b]?.top ?? FOOT_TOP[b] ?? 70) * k).rounded(.down))
    }
    private func quarter(_ walk: Double) -> Int { var q = (walk * 18 / (2 * Double.pi)).truncatingRemainder(dividingBy: 1); if q < 0 { q += 1 }; return Int(q * 4 + 0.001) % 4 }
    private struct Look { var type = "", walk = 0.4, attack = 0.0, atFence = false, cd = 1.0, work = 0.0, flash = 0.0 }

    /// the picture for a card: fits the enemy into a w x h box
    func foePic(_ c: C, _ type: String, _ w: Double, _ h: Double) {
        let (sh, top) = Render.shadowTop(type), k = min(min(h / (top + 14), w / (max(sh, 20) * 2 + 44)), 1.2)
        var q = at(c, w / 2, h - 5); q.scaleBy(x: k, y: k); foe(q, Look(type: type), 0)
    }
    /// dir: 0 sideways, 1 down, -1 up; the feet are at (0, 0)
    private func foe(_ c0: C, _ e: Look, _ dir: Int) {
        let t = e.type, b = Render.baseOf(t), k = Render.big(t), walk = e.walk, attack = e.attack > 0 ? 1 : e.atFence ? (e.cd < 0.35 ? 2 : 3) : 0, orange = Gfx.hex("#ff9a2a")
        if let h = Render.OWN[t] {
            if dir != 0, let v = Gfx.whole("boss_\(t)_\(dir < 0 ? "up" : "down")") {
                let w = h * v.w / v.h, s = sin(walk * 8); var q = c0; q.rotate(by: .degrees(s * 2)); q.translateBy(x: 0, y: -abs(s) * 2.5)
                put(q, v, -w / 2, -h + 1, w, h); star(c0, 4, -h - 9, 10, orange); return
            }
            if let p = Gfx.strip("boss_\(t)", attack != 0 ? 0 : quarter(walk), 4) { let w = h * p.w / p.h; put(c0, p, (attack == 1 ? 10 : 0) - w / 2, -h + 1, w, h); star(c0, 4, -h - 9, 10, orange) }
            return
        }
        var c = c0; c.scaleBy(x: k, y: k)
        if let s = Render.SHEETS[b] {
            let q = quarter(walk), kk = s.1; var idx = 0, dx = 0.0, dy = 0.0
            if dir == 0 { idx = attack == 1 ? 4 : attack == 2 ? 6 : attack == 3 ? 0 : q; dx = attack == 1 ? 11 : attack == 2 ? -6 : 0 }
            else {
                let first = dir < 0 ? 11 : 7, go = dir < 0 ? -1.0 : 1.0
                idx = attack == 1 ? first + 3 : attack == 2 ? first + 2 : attack == 3 ? first : first + (q < 2 ? 0 : 1)
                dy = attack == 1 ? 10 * go : attack == 2 ? -5 * go : q % 2 == 1 ? -1.8 : 0
            }
            let bob = e.work > 0 ? sin(clock * 11) * 1.5 : 0
            put(c, Gfx.cut(s.0, (idx % 5) * 380, (idx / 5) * 300, 380, 300), dx - 190 * kk, dy + bob - 280 * kk, 380 * kk, 300 * kk)
        } else if let s = Render.SPR[b] {
            let hit = attack == 1 ? 9.0 : 0
            var f = (walk * (b == "cataphract" || b == "commander" ? 13 : 18) / (2 * Double.pi)).truncatingRemainder(dividingBy: 1); if f < 0 { f += 1 }
            let i = min(3, Int(f * 4))
            if dir == 0, let ax = Render.GALLOP_AX[b], let p = Gfx.strip("\(b)_gallop", i, 4) {
                let w = s.h * p.w / p.h; put(c, p, -w * ax + hit, -s.h - [0.0, 3, 0, 2][i], w, s.h)
            } else {
                let v = dir != 0 ? Gfx.whole("foe_\(b)_\(dir < 0 ? "up" : "down")") : nil
                if let p = v ?? Gfx.whole(s.path) {
                    let w = s.h * p.w / p.h, bob = e.atFence || TD.enemies[t]!.machine ? 0 : abs(sin(walk * 9)) * 1.5
                    put(c, p, -w * (v != nil ? 0.5 : s.ax) + hit, -s.h - bob, w, s.h)
                }
            }
        }
        if TD.enemies[t]!.boss || TD.enemies[t]!.art != "" { star(c0, 4, -Render.shadowTop(t).1 - 9, 10, orange) }
        if e.flash > 0 { ell(c0, 0, -30, 18, 30, Gfx.rgba(255, 255, 255, 0.12)) }
    }
    private func die(_ c: C, _ f: Fx) {
        let t = f.enemy, b = Render.baseOf(t), own = Render.OWN[t] != nil, k = TD.enemies[t]!.art != "" && !own ? Render.big(t) : 1
        guard let d = Render.FDEATH[t] ?? Render.FDEATH[b], let p = Gfx.strip("\(own ? t : b)_death", f.t < 0.16 ? 0 : f.t < 0.34 ? 1 : f.t < 0.52 ? 2 : 3, 4) else { ell(c, 0, 0, 30, 8, Gfx.rgba(60, 40, 30, 0.4)); return }
        let s = d.0 * k; var q = c; q.scaleBy(x: f.face, y: 1); q.opacity = min(1, max(0, (f.life - f.t) / 0.3))
        put(q, p, -p.w * s / 2, -p.h * d.1 * s, p.w * s, p.h * s)
    }

    // ---------- effects ----------
    func consume(_ g: Game) {
        func rnd() -> Double { Double.random(in: 0..<1) }
        func bits(_ n: Int, _ x: Double, _ y: Double, _ l: Double, _ vx: Double, _ vy: Double, _ a: String, _ b: String) { for i in 0..<n { fx.append(Fx("bit", x, y, l) { $0.vx = (rnd() - 0.5) * vx; $0.vy = -rnd() * vy; $0.color = Gfx.hex(i % 2 == 1 ? a : b) }) } }
        func circ(_ e: Ev, _ l: Double, _ c: Color, _ r: Double? = nil) { fx.append(Fx("ring", e.x * Render.U, e.y * Render.U, l) { $0.r = r ?? e.r * Render.U; $0.color = c }) }
        func text(_ x: Double, _ y: Double, _ l: Double, _ s: String, _ c: String) { fx.append(Fx("text", x, y, l) { $0.text = s; $0.color = Gfx.hex(c) }) }
        for e in g.events {
            let x = e.x * Render.U, y = e.y * Render.U
            switch e.type {
            case "death":
                let d = TD.enemies[e.enemy]!
                fx.append(Fx("body", x, y, d.unhorse != 0 || d.machine || e.enemy == "chariot" ? 1.8 : 1.5) { $0.enemy = e.enemy; $0.face = e.face < 0 ? -1 : 1 })
                if fx.filter({ $0.kind == "body" }).count > 16, let i = fx.firstIndex(where: { $0.kind == "body" }) { fx.remove(at: i) }
                text(x, y - 40, 0.8, "+\(Int(e.coins))", "#ffdf55")
                if d.machine { bits(26, x, y - 35, 0.7, 200, 160, "#a8713a", "#6a4524") }
            case "drop": fx.append(Fx("coin", x, y, 1.3) { $0.n = Int(e.n) })
            case "stab": bits(5, x, y, 0.35, 110, 120, "#e8cf9a", "#e8cf9a")
            case "fenceBreak": bits(30, x, y - 10, 0.7, 260, 220, "#a8713a", "#d9b37a"); text(x, y - 70, 1.4, Str.t("fenceBroken"), "#ff5a4a")
            case "boom": circ(e, 0.35, Gfx.rgba(210, 180, 130, 1)); bits(14, x, y, 0.55, 220, 190, "#8d7a5c", "#8d7a5c")
            case "volley": for _ in 0..<16 { let a = rnd() * 6.28, r = sqrt(rnd()) * e.r * Render.U; fx.append(Fx("fall", x + cos(a) * r, y + sin(a) * r, 0.3)) }
            case "blast": circ(e, 0.45, Gfx.rgba(255, 140, 30, 1)); bits(34, x, y, 0.65, 300, 260, "#ff7a1f", "#ffd24a")
            case "flame": fx.append(Fx("flame", x, y, 0.55) { $0.tx = e.tx * Render.U; $0.ty = e.ty * Render.U; $0.w = e.w * Render.U; $0.color = Gfx.hex(TD.weapon("flamer", e.look).color) })
            case "rainStart": circ(e, 1.1, Gfx.rgba(255, 230, 140, 1))
            case "leak": text(x - 30, y - 60, 1.1, "-\(Int(e.n)) ♥", "#ff5a4a")
            case "unhorse": text(x, y - 55, 0.9, Str.t("unhorsed"), "#d8f6ff"); circ(e, 0.35, Gfx.rgba(220, 230, 240, 1), 40)
            case "eshot": fx.append(Fx("eshot", x, y, 0.3) { $0.tx = e.tx * Render.U; $0.ty = e.ty * Render.U })
            case "build", "stakes": circ(e, 0.4, Gfx.rgba(255, 245, 210, 1), 48)
            case "gift": text(x, y - 50, 1.2, e.text, "#ffdf55")
            default: break
            }
        }
    }
    func advance(_ dt: Double) { clock += dt; for f in fx { f.t += dt }; fx.removeAll { $0.t >= $0.life } }

    // ---------- own side ----------
    private static let ROW: [String: (Int, Double)] = ["archer": (0, 0.32), "crossbow": (1, 0.32), "flamer": (2, 0.36), "catapult": (3, 0.37)]
    func fighter(_ c: C, _ type: String, anim: Double = 0, cd: Double = 1, face: Double = 1, stars: Int = 0) {
        let ready = cd < 0.25, f = type == "catapult" ? (anim > 0.15 ? 2 : anim > 0 ? 3 : ready ? 1 : 0) : (anim > 0.2 ? 2 : ready ? 1 : anim > 0 ? 3 : 0), (row, k) = Render.ROW[type]!
        var q = c; q.scaleBy(x: face, y: 1)
        if type == "flamer" || type == "catapult" { ell(q, 0, 3, 36, 11, Gfx.rgba(0, 0, 0, 0.22)) }
        put(q, Gfx.cut("units", f * 300, row * 260, 300, 260), (anim > 0.2 && (type == "crossbow" || type == "catapult") ? -4 : 0) - 150 * k, 6 - 240 * k, 300 * k, 260 * k)
        for i in 0..<stars { star(c, (Double(i) - Double(stars - 1) / 2) * 15, 17, 7, Gfx.hex("#ffd24a")) }
    }
    private func pad(_ c: C, _ free: Bool) {
        ell(c, 3, 17, 42, 22, Gfx.rgba(0, 0, 0, 0.24)); ell(c, 0, 8, 38, 21, Gfx.hex("#a88f66"), Gfx.hex("#4f3d24"))
        ell(c, 0, 1, 38, 21, Gfx.hex("#dccba2"), Gfx.hex("#4f3d24")); ell(c, 0, 1, 30, 16, Gfx.hex("#c9b588"), Gfx.hex("#8d7a55"))
        if free { c.stroke(box(0, 1, 25, 13), with: .color(Gfx.rgba(255, 226, 122, 0.65 + 0.35 * sin(clock * 2.5))), style: StrokeStyle(lineWidth: 3.5, dash: [9, 6])) }
    }
    private func rope(_ c: C, _ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ sag: Double) {
        var p = Path(); p.move(to: CGPoint(x: x0, y: y0)); p.addQuadCurve(to: CGPoint(x: x1, y: y1), control: CGPoint(x: (x0 + x1) / 2, y: (y0 + y1) / 2 + sag))
        c.stroke(p, with: .color(Gfx.hex("#4a2f18")), lineWidth: 4.5); c.stroke(p, with: .color(Gfx.hex("#d9b574")), lineWidth: 2.2)
    }
    private func camel(_ c: C, _ walk: Double) {
        ell(c, 0, 1, 38, 7, Gfx.rgba(0, 0, 0, 0.22))
        if let p = Gfx.strip("camel_walk", [0, 1, 3, 0, 4, 2][Int((walk * 6).rounded(.down)) % 6], 5) { let w = 80 * p.w / p.h; put(c, p, -w / 2, -80, w, 80) }
    }
    private func badge(_ c: C, _ kind: String, _ x: Double, _ y: Double) {
        ell(c, x, y, 19, 19, Gfx.hex(kind == "stakes" ? "#e2c88c" : "#6b4222"), Gfx.hex("#ffd24a"), 3)
        switch kind {
        case "stakes": put(c, Gfx.whole("stake"), x - 6, y - 17, 12, 34)
        case "coins": for (dx, dy) in [(-6.0, 5.0), (6, 5), (0, -4)] { ell(c, x + dx, y + dy, 7.5, 7.5, Gfx.hex("#ffcf3a"), Gfx.hex("#7a5200"), 1.8); ell(c, x + dx, y + dy, 3.5, 3.5, Gfx.hex("#ffe58a")) }
        default: for dx in [-8.0, 0, 8] { seg(c, x + dx, y + 12, x + dx, y - 8, Gfx.hex("#f1e2bd"), 2.5); seg(c, x + dx, y - 14, x + dx, y - 6, Gfx.hex("#dfe6ea"), 4); seg(c, x + dx - 3, y + 13, x + dx, y + 8, Gfx.hex("#e0483c"), 2.5) }
        }
    }
    private func fence(_ c: C, _ lvl: Int, _ k: Double) {
        ell(c, 2, 8, 22, 48, Gfx.rgba(0, 0, 0, 0.22))
        if lvl > 0, let w = Gfx.whole("wall") {
            let h = 42 * w.h / w.w, cut = Int(w.h * 0.6)
            for i in 0..<6 {
                let base = -22 + Double(i) * 16
                if (k <= 0.75 && i == 2) || (k <= 0.4 && (i == 4 || i == 1)) { put(c, Gfx.cut("wall", 0, cut, Int(w.w), Int(w.h) - cut), -21, base - h * 0.4, 42, h * 0.4) } else { put(c, w, -21, base - h, 42, h) }
            }
        } else {
            for i in 0..<7 {
                let y = -44 + Double(i) * 15, p = Path(roundedRect: CGRect(x: -7, y: y - 20, width: 14, height: 32), cornerRadius: 3)
                c.fill(p, with: .color(Gfx.hex(k > 0.4 + Double(i) * 0.05 ? "#a8713a" : "#6a4a2c"))); c.stroke(p, with: .color(Gfx.hex("#3a2618")), lineWidth: 1.5)
            }
        }
    }
    private func route(_ c: C, _ g: Game) {
        let t = clock.truncatingRemainder(dividingBy: 3), blink = t < 0.6 && t.truncatingRemainder(dividingBy: 0.3) < 0.15, ready = Core.canCallWave(g), alpha = blink ? 0.2 : ready ? 1 : 0.7
        var drawn = [(Double, Double, Int)]()
        for (i, path) in g.paths.enumerated() {
            var d = path.start + 0.8
            while d < path.total - 0.8 {
                let p = Core.pointAt(path, d); d += 1.1
                if drawn.contains(where: { $0.2 != i && hypot($0.0 - p.x, $0.1 - p.y) < 0.8 }) { continue }
                drawn.append((p.x, p.y, i))
                var q = at(c, p.x * Render.U, p.y * Render.U); q.rotate(by: .radians(atan2(p.dy, p.dx))); q.opacity = alpha
                var a = Path(); a.move(to: CGPoint(x: -12, y: -15)); a.addLine(to: CGPoint(x: 10, y: 0)); a.addLine(to: CGPoint(x: -12, y: 15)); a.addLine(to: CGPoint(x: -5, y: 0)); a.closeSubpath()
                q.fill(a, with: .color(ready ? Gfx.rgba(200, 56, 30, 1) : Gfx.rgba(168, 87, 44, 1))); q.stroke(a, with: .color(Gfx.rgba(255, 240, 200, 1)), lineWidth: 2)
            }
        }
        if g.paths.count > 1 && ready && g.wave < g.waves.count && clock.truncatingRemainder(dividingBy: 0.8) < 0.55 {
            let side = Core.waveSide(g, g.wave), cream = Gfx.hex("#fff0c8")
            for (i, path) in g.paths.enumerated() where side < 0 || side == i {
                var d = path.start, p = Core.pointAt(path, d)
                while d < path.total && (p.x < 0.6 || p.y < 1.4 || p.y > 7.4) { d += 0.1; p = Core.pointAt(path, d) }
                let x = p.x * Render.U, y = p.y * Render.U
                ell(c, x, y, 30, 30, Gfx.hex("#c8381e"), cream); c.fill(Path(CGRect(x: x - 4, y: y - 17, width: 8, height: 21)), with: .color(cream)); ell(c, x, y + 13, 4.5, 4.5, cream)
            }
        }
    }

    // ---------- the whole picture ----------
    func draw(_ c: C, _ g: Game, _ ui: BUi, _ side: Double) {
        let U = Render.U, W = Render.W, H = Render.H
        if let m = Gfx.whole(Render.mapName(g.n)) {
            let mw = W * Render.CROP, mh = H * Render.CROP, x = -(mw - W) / 2, y = -(mh - H) / 2
            put(c, m, x, y, mw, mh)
            if side > -x { for q in [x, x + mw] { var f = at(c, q, 0); f.scaleBy(x: -1, y: 1); put(f, m, q == x ? 0 : -mw, y, mw, mh) } } // mirrored edges for wide phones
        } else { c.fill(Path(CGRect(x: -side, y: 0, width: W + side * 2, height: H)), with: .color(Gfx.hex("#7f9f4a"))) }
        for z in g.zones {
            let x = z.x * U, y = z.y * U, r = z.r * U, a = min(1, z.t)
            if z.dps > 0 {
                ell(c, x, y, r * 1.05, r * 0.7, Gfx.rgba(235, 80, 0, 0.35 * a))
                for i in 0..<9 {
                    let q = Double(i) * 2.4, d = 0.2 + Double(i % 4) * 0.2, s = 1 + sin(clock * 9 + Double(i)) * 0.3, px = x + cos(q) * r * d, py = y + sin(q) * r * d * 0.6 + 6
                    ell(c, px, py, 7 * s, 14 * s, Gfx.rgba(255, 110, 20, 0.9 * a)); ell(c, px, py + 3, 3.5 * s, 6 * s, Gfx.rgba(255, 210, 74, a))
                }
            } else { ell(c, x, y, r, r * 0.65, Gfx.rgba(25, 18, 12, 0.6 * a)); for i in 0..<6 { let q = Double(i) * 1.9; ell(c, x + cos(q) * r * 0.55, y + sin(q) * r * 0.35, 12, 8, Gfx.rgba(20, 14, 10, 0.75 * a)) } }
        }
        route(c, g)
        for f in fx where f.kind == "body" { die(at(c, f.x, f.y + 12), f) }
        for p in g.pads { pad(at(c, p.x * U, p.y * U), p.unit == nil) }
        if ui.dragType != nil || ui.place != nil { let s = sin(clock * 7); for p in g.pads where p.unit == nil { ring(c, p.x * U, p.y * U, 40 + 3 * s, 27 + 2 * s, Gfx.rgba(120, 255, 160, 0.95), 4) } }
        if let q = ui.preview { circle(c, q.0, q.1, q.2, (255, 255, 255)) }
        if let q = ui.selected { circle(c, q.0, q.1, 0.55, (255, 225, 90)) }

        // things that hide each other are drawn from the far ones to the near ones
        var items = [(Double, (C) -> Void)]()
        items.append((6.15, { c in
            let h = g.hero
            if let fort = Gfx.whole("fort"), let hero = Gfx.whole("hero") {
                let w = 170.0, fh = w * fort.h / fort.w, x = 1110.0, y = 530 - fh; self.put(c, fort, x, y, w, fh)
                let hw = 82 * hero.w / hero.h; var q = self.at(c, x + w * 0.42, y + fh * 0.32); q.scaleBy(x: h.face, y: 1)
                self.put(q, hero, -hw * 0.5 - (h.anim > 0.15 ? 3 : 0), -82, hw, 82)
            }
            if h.stun > 0 { for i in 0..<3 { let a = self.clock * 6 + Double(i) * 2.1; self.star(c, h.x * U + cos(a) * 18, h.y * U - 72 + sin(a) * 6, 7, Gfx.hex("#ffe14a")) } }
        }))
        for p in g.pads { if let u = p.unit { let st = (g.skills[u.type] ?? []).reduce(0, +) / 10; items.append((p.y, { c in self.fighter(self.at(c, p.x * U, p.y * U + 6), u.type, anim: u.anim, cd: u.cd, face: u.face, stars: st) })) } }
        if let v = g.fence {
            let a = TD.level.fence.at, x = a[0] * U, y = a[1] * U
            items.append((a[1] + 0.3, { c in self.fence(self.at(c, x + (v.hit > 0 ? sin(self.clock * 90) * 3 : 0), y), v.lvl, v.hp / v.maxHp); self.bar(c, x, y - 80, 56, v.hp / v.maxHp) }))
        }
        for p in g.stakes {
            items.append((p.y - 0.6, { c in
                let q = self.at(c, p.x * U, p.y * U + 6), k = p.left / TD.skill.stakes.tiers[0].uses
                self.ell(q, 0, 8, 32, 15, Gfx.rgba(222, 196, 130, 0.45))
                let n = k > 0.66 ? 0 : k > 0.33 ? 1 : 2
                guard let b = Gfx.whole("stakes_\(n)") else { return }
                let f: CGFloat = min(CGFloat(66) / b.w, CGFloat(46) / b.h), w: CGFloat = b.w * f, h: CGFloat = b.h * f
                self.put(q, b, -w / 2, 20 - h, w, h)
            }))
        }
        for e in g.enemies where e.x > -0.9 && (e.def.haste != nil || e.def.guard != nil) {
            let r = (e.def.haste?.radius ?? e.def.guard!.radius) * U
            ell(c, e.x * U, e.y * U + 12, r, r * 0.7, e.def.haste != nil ? Gfx.rgba(255, 120, 60, 0.1) : Gfx.rgba(255, 215, 60, 0.12))
        }
        for e in g.enemies where e.x > -0.9 { items.append((e.y, { c in self.enemy(c, g, e) })) }
        if let v = g.caravan {
            let cc = TD.level.caravan, a = max(0, min(1, min(v.t * 2, (cc.duration - v.t) / 2)))
            for (i, r) in v.offer.enumerated() {
                items.append((v.y, { c in
                    var q = self.at(c, (v.x - Double(i) * cc.gap) * U, v.y * U + 14); q.opacity = a
                    self.camel(q, v.t * 0.7 + Double(i) * 0.35); self.badge(q, r, -8, -92 - abs(sin(self.clock * 4 + Double(i))) * 4)
                    if i == 1 { self.label(q, Str.t("tapMe"), 0, 30, Gfx.hex("#ffdf55")) }
                }))
            }
        }
        for it in items.enumerated().sorted(by: { $0.element.0 == $1.element.0 ? $0.offset < $1.offset : $0.element.0 < $1.element.0 }) { it.element.1(c) }

        if let id = g.focus, let f = g.enemies.first(where: { $0.id == id }) { let w = (0.5 + sin(clock * 6) * 0.04) * U; ring(c, f.x * U, f.y * U + 12, w, w * 0.55, Gfx.rgba(255, 60, 50, 0.95), 4) }
        for p in g.pots {
            let k = min(1, p.t / TD.skill.pot.fall)
            circle(c, p.x, p.y, TD.skill.pot.tiers[0].radius * k, (255, 150, 40))
            if let j = Gfx.whole("pot") { let h = 54.4, w = h * j.w / j.h; put(c, j, p.x * U - w * 0.47, p.y * U - (1 - k) * 260 - h + 18, w, h) }
        }
        for s in g.shots { shot(c, s) }
        for f in fx where f.kind != "body" { effect(c, f) }

        if let h = ui.hint { pointer(c, h) }
        if let t = ui.dragType, ui.dragMoved, let m = ui.mouse {
            let x = ui.dragPad?.x ?? m.0, y = ui.dragPad?.y ?? m.1
            circle(c, x, y, Core.unitStats(g, t, g.def[t]!).range, ui.dragPad != nil ? (120, 255, 160) : (255, 255, 255)); fighter(at(c, x * U, y * U + 6), t)
        }
        if let m = ui.mouse, let mode = ui.mode {
            switch mode {
            case "rain": circle(c, m.0, m.1, TD.skill.arrowRain.radius, (255, 220, 100))
            case "pot": circle(c, m.0, m.1, TD.skill.pot.tiers[0].radius, (255, 120, 30))
            default: let r = Core.canPlaceStakes(g, m.0, m.1); circle(c, r?.0 ?? m.0, r?.1 ?? m.1, TD.skill.stakes.radius, r != nil ? (255, 150, 40) : (255, 60, 50))
            }
        }
        if ui.rainOn { for r in g.rains where r.follow { circle(c, r.x, r.y, TD.skill.arrowRain.radius, (255, 220, 100)) } }
        if side > 0 { for x in [-side - 4, W] { c.fill(Path(CGRect(x: x, y: -4, width: side + 4, height: H + 8)), with: .color(Gfx.rgba(30, 18, 9, 0.8))) } }
    }
    /// training: a ring and a bouncing arrow over the place to tap
    private func pointer(_ c: C, _ p: (Double, Double)) {
        let x = p.0 * Render.U, y = p.1 * Render.U, s = sin(CACurrentMediaTime() * 6), top = y - 78 - abs(s) * 16
        c.stroke(box(x, y, 46 + 5 * s, 32 + 4 * s), with: .color(Gfx.hex("#ffe27a")), lineWidth: 5)
        var q = Path(); q.move(to: CGPoint(x: x - 11, y: top - 34))
        for (dx, dy) in [(11.0, -34.0), (11, 0), (25, 0), (0, 30), (-25, 0), (-11, 0)] { q.addLine(to: CGPoint(x: x + dx, y: top + dy)) }
        q.closeSubpath(); c.fill(q, with: .color(Gfx.hex("#f2c14e"))); c.stroke(q, with: .color(Gfx.hex("#3b2a1a")), lineWidth: 3)
    }
    private func enemy(_ c: C, _ g: Game, _ e: Enemy) {
        let U = Render.U, t = e.def.id, b = e.def, (shadow, top) = Render.shadowTop(t), x = e.x * U, y = e.y * U + 12
        ell(c, x, y, shadow, b.machine ? 11 : 6, Gfx.rgba(0, 0, 0, 0.25))
        var dir = 0
        if !e.atFence { let w = Core.pointAt(g.paths[e.path], e.d); if abs(w.dy) > abs(w.dx) { dir = w.dy > 0 ? 1 : -1 } }
        var q = at(c, x, y); if dir == 0 { q.scaleBy(x: e.face == 0 ? 1 : e.face, y: 1) }
        foe(q, Look(type: t, walk: e.walk, attack: e.attack, atFence: e.atFence, cd: e.cd, work: e.work, flash: e.flash), dir)
        if e.work > 0 { bar(c, x, y + 8, 30, e.work / b.sapper, Gfx.hex("#ffd24a")) }
        if e.slowLeft > 0 { ring(c, x, y, 19, 8, Gfx.rgba(140, 220, 255, 0.9), 3) }
        if e.shredLeft > 0 { ell(c, x - 17, y - 34, 5, 7, Gfx.hex("#9be33c"), Gfx.hex("#2f4a10")); ring(c, x, y, 23, 11, Gfx.rgba(155, 227, 60, 0.9), 2) }
        if e.holdLeft > 0 { if let r = e.rope { rope(c, r.0 * U, r.1 * U, x - 18, y - 24, 6) }; ring(c, x, y - 24, 19, 7, Gfx.hex("#d9b574"), 3) }
        if e.burnLeft > 0 {
            if e.poison { for i in 0..<4 { let k = (clock * 0.9 + Double(i) / 4 + Double(e.id) * 0.31).truncatingRemainder(dividingBy: 1); ell(c, x - 12 + Double(i) * 8, y - 18 - k * 26, 3.5 - k * 1.5, 3.5 - k * 1.5, Gfx.rgba(130, 225, 60, 1 - k)) } }
            else { for (dx, k) in [(-8.0, 0.0), (7, 2.4)] { let s = 1 + sin(clock * 17 + k + Double(e.id)) * 0.3; ell(c, x + dx, y - 26 - k * 4, 5 * s, 9 * s, Gfx.rgba(255, 110, 20, 0.9)); ell(c, x + dx, y - 23 - k * 4, 2.5 * s, 4 * s, Gfx.hex("#ffd24a")) } }
        }
        let main = b.machine || b.guard != nil || b.boss
        if e.hp < e.maxHp || main { bar(c, x, y - top, main ? 58 : 34, e.hp / e.maxHp) }
    }
    private func shot(_ c: C, _ s: Shot) {
        let U = Render.U, x = s.x * U, y = s.y * U
        if s.arrow {
            if s.st.hold != 0, let f = s.from { rope(c, f.0 * U, f.1 * U, x, y, 14) }
            let dx = s.x - s.px, dy = s.y - s.py, d0 = hypot(dx, dy), d = d0 == 0 ? 1 : d0, len = s.source == "catapult" ? 46.0 : s.look == "long" ? 34 : s.look != nil ? 22 : 18, tx = x - dx / d * len, ty = y - dy / d * len
            if s.source == "archer" && s.st.burn != 0 { seg(c, tx, ty, x, y, Gfx.rgba(255, 120, 20, 0.75), 7); seg(c, tx, ty, x, y, Gfx.hex("#4a2f18"), 2.5); ell(c, x, y, 6, 6, Gfx.hex(s.st.poison ? "#8be04a" : "#ff8a1f")) }
            else if s.source != "archer" { seg(c, tx, ty, x, y, Gfx.hex("#1c1c24"), s.source == "catapult" ? 6 : 4); ell(c, x, y, 3.5, 3.5, Gfx.hex("#e8f0ff")) }
            else { seg(c, tx, ty, x, y, Gfx.hex("#4a2f18"), 3); ell(c, x, y, 2.5, 2.5, Gfx.hex("#eef6ff")) }
        } else {
            let k = s.t / s.T
            ell(c, (s.x0 + (s.tx - s.x0) * k) * U, (s.y0 + (s.ty - s.y0) * k) * U + 10, 8, 4, Gfx.rgba(0, 0, 0, 0.25))
            ell(c, x, y, 9, 9, Gfx.hex(TD.weapon(s.source, s.look!).color), Gfx.hex("#2a1808"))
        }
    }
    private func effect(_ c0: C, _ f: Fx) {
        let k = min(1, f.t / f.life), a = 1 - k * k; var c = c0
        switch f.kind {
        case "ring": c.opacity = a; let r = f.r * (0.4 + 0.6 * k); ring(c, f.x, f.y, r, r, f.color, 6 * (1 - k) + 1)
        case "bit": c.opacity = a; let s = 4 * (1 - k) + 1; ell(c, f.x + f.vx * f.t, f.y + f.vy * f.t + 260 * f.t * f.t, s, s, f.color)
        case "fall": let y = f.y - (1 - k) * 220; seg(c, f.x + 6 * (1 - k), y - 22, f.x, y, Gfx.hex("#4a2f18"), 3)
        case "flame":
            for i in 1...14 {
                let q = Double(i) / 14; if q > k * 3 { break }
                let r = 5 + f.w * 0.6 * q, px = f.x + (f.tx - f.x) * q + Double.random(in: -0.25...0.25) * r, py = f.y + (f.ty - f.y) * q + Double.random(in: -0.2...0.2) * r
                c.opacity = (1 - k) * 0.78; ell(c, px, py, r, r * 0.7, f.color); c.opacity = 1 - k; ell(c, px, py, r * 0.45, r * 0.3, Gfx.rgba(255, 226, 122, 1))
            }
        case "eshot":
            func p(_ q: Double) -> (Double, Double) { (f.x + (f.tx - f.x) * q, f.y + (f.ty - f.y) * q - sin(Double.pi * q) * 30) }
            let u = p(max(0, k - 0.15)), v = p(k); seg(c, u.0, u.1, v.0, v.1, Gfx.hex("#2a170c"), 3.5); ell(c, v.0, v.1, 3, 3, Gfx.hex("#ff6a4a"))
        case "coin":
            let fly = max(0, (k - 0.55) / 0.45), m = fly * fly, hop = sin(min(1, k / 0.55) * Double.pi) * 55, x = f.x + (130 - f.x) * m, y = f.y - 14 - hop + (40 - (f.y - 14)) * m
            ell(c, x, y, 3 + 11 * abs(cos(f.t * 11)), 14, Gfx.hex("#ffd24a"), Gfx.hex("#8a5a00")); if fly == 0 { label(c, "+\(f.n)", x, y - 22, Gfx.hex("#fff08a")) }
        case "text": label(c, f.text, f.x, f.y - k * 30, f.color, a)
        default: break
        }
    }
}
