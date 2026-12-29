import SwiftUI

// The camp between battles: campaign map, arsenal, chests, supplies, training. Night tiles of Samarkand, gold and parchment.

func money(_ v: Double) -> String {
    let s = String(Int(v)); var out = ""
    for (i, c) in s.enumerated() { if i > 0 && (s.count - i) % 3 == 0 { out += "\u{00a0}" }; out.append(c) }
    return out
}
extension View {
    func panel(_ r: CGFloat = 12) -> some View { background(RoundedRectangle(cornerRadius: r).fill(Pal.lapis.opacity(0.92)).overlay(RoundedRectangle(cornerRadius: r).strokeBorder(Pal.edge, lineWidth: 1.5))) }
}
/// A flat button of the camp: gold for the main thing, teal for the rest
struct Key<L: View>: View {
    var fill: Color, enabled: Bool, minH: CGFloat, f: () -> Void; let label: L
    init(_ fill: Color = Pal.shine, enabled: Bool = true, minH: CGFloat = 38, _ f: @escaping () -> Void, @ViewBuilder label: () -> L) { self.fill = fill; self.enabled = enabled; self.minH = minH; self.f = f; self.label = label() }
    var body: some View {
        Button(action: f) { label.lineLimit(2).padding(.horizontal, 8).padding(.vertical, 4).frame(maxWidth: .infinity, minHeight: minH).background(RoundedRectangle(cornerRadius: 10).fill(fill)).contentShape(Rectangle()) }
            .buttonStyle(Press()).disabled(!enabled).opacity(enabled ? 1 : 0.45)
    }
}
struct Cash: View { let v: Double; var size: CGFloat = 14, color = Pal.ink; var body: some View { HStack(spacing: 3) { Coin(s: size * 0.95); Txt(money(v), size, color, .bold) }.fixedSize() } }

/// Dusk over the city, drawn by code
struct CampScene: View {
    var body: some View {
        Canvas { c, z in
            let w = z.width, h = z.height, kx = w / 800, ky = h / 360
            let sky = Gradient(stops: [.init(color: Gfx.hex("#14203f"), location: 0), .init(color: Gfx.hex("#5b3a5e"), location: 0.55), .init(color: Gfx.hex("#d9743a"), location: 0.8), .init(color: Gfx.hex("#f0b25a"), location: 1)])
            c.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            var seed = 7.0
            func rnd() -> CGFloat { seed = (seed * 16807).truncatingRemainder(dividingBy: 2147483647); return CGFloat(seed / 2147483647) }
            for _ in 0..<60 { let x = rnd() * w, y = rnd() * h * 0.42, r = rnd() * 1.1 + 0.4; c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.7))) }
            let dark = Gfx.hex("#2c2140")
            func rect(_ x: CGFloat, _ y: CGFloat, _ ww: CGFloat, _ hh: CGFloat) { c.fill(Path(CGRect(x: x * kx, y: y * ky, width: ww * kx, height: hh * ky)), with: .color(dark)) }
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * kx, y: y * ky) }
            func dome(_ x: CGFloat, _ d: CGFloat, _ up: CGFloat) {
                let y = 250 - up; rect(x, y, d, 400)
                var p = Path(); p.move(to: pt(x, y)); p.addQuadCurve(to: pt(x + d / 2, y - d * 0.95), control: pt(x - d * 0.1, y - d * 0.55)); p.addQuadCurve(to: pt(x + d, y), control: pt(x + d * 1.1, y - d * 0.55)); p.closeSubpath()
                c.fill(p, with: .color(dark)); rect(x + d / 2 - 1, y - d * 0.95 - 11, 2, 13)
            }
            dome(150, 50, 40); dome(480, 64, 48); dome(640, 40, 30)
            for (x, y) in [(125.0, 150.0), (215, 165), (455, 140), (560, 140), (700, 170)] { rect(x, y, 12, 400); rect(x - 3, y, 18, 7) }
            rect(200, 235, 280, 400); rect(540, 230, 400, 400)
            func dune(_ col: String, _ a: CGFloat, _ b: CGFloat, _ m: CGFloat, _ e: CGFloat) {
                var p = Path(); p.move(to: pt(0, a)); p.addQuadCurve(to: pt(420, m), control: pt(200, b)); p.addQuadCurve(to: pt(800, e), control: pt(620, 2 * m - b)); p.addLine(to: pt(800, 361)); p.addLine(to: pt(0, 361)); p.closeSubpath()
                c.fill(p, with: .color(Gfx.hex(col)))
            }
            dune("#8a4a2c", 270, 230, 275, 255); dune("#5e3220", 300, 270, 305, 290)
        }
    }
}

struct CampView: View {
    @ObservedObject var app: App
    @State private var tab = Shots.tab
    @State private var unit = Shots.unit
    @State private var train = Shots.unit
    @State private var pick: [String: String] = Shots.weapon.map { ["archer": $0] } ?? [:]
    @State private var loot: Loot?
    @State private var settings = false
    @State private var help = false
    @State private var sure = ""
    private var m: Meta { app.meta }
    private let tabs = [("tabBattle", "fort"), ("tabArsenal", "w_archer_3"), ("tabCrates", "chest_1"), ("tabItems", "pot"), ("tabTrain", "hero")]
    private func act(_ ok: Bool, _ s: String) { app.audio.play(ok ? s : "deny"); app.changed() }

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                rail
                VStack(spacing: 0) {
                    bar
                    page.frame(maxWidth: .infinity, maxHeight: .infinity)
                    AdBanner(app: app)
                }.padding(.horizontal, 9).padding(.bottom, 5)
            }
            if let l = loot { Panel(width: 560) { VStack(spacing: 10) { Title(Str.list("crates")[l.tier], 21); LootView(app: app, loot: l); Key(minH: 40, { app.audio.play("click"); loot = nil }) { Txt(Str.t("gotIt"), 16, Pal.ink, .bold) }.frame(width: 200) } } }
            if help { Panel(width: 620, close: { help = false }) { VStack(alignment: .leading, spacing: 7) { Title(Str.t("howTo"), 21); ForEach(Array(Str.list("help").enumerated()), id: \.0) { i, s in Txt("\(i + 1). \(s)", 14) } } } }
            if settings { SettingsView(app: app) { settings = false } }
        }.environment(\.camp, true).onAppear { if Shots.settings { settings = true } }
    }
    @ViewBuilder private var page: some View {
        switch tab {
        case 0: BattleTab(app: app)
        case 1: arsenal
        case 2: chests
        case 3: items
        default: training
        }
    }
    // ---------- navigation ----------
    private func dot(_ i: Int) -> Bool { i != tab && (i == 2 ? m.data.coins >= m.cratePrice(0) : i == 4 ? m.canTrain : false) }
    private var rail: some View {
        VStack(spacing: 0) {
            ForEach(0..<tabs.count, id: \.self) { i in
                Button { app.audio.play("tab"); tab = i; sure = "" } label: {
                    VStack(spacing: 3) { PicView(tabs[i].1).frame(width: 46, height: 34); Txt(Str.t(tabs[i].0), 10.5, tab == i ? Pal.lapis : Pal.parch, tab == i ? .bold : .medium).lineLimit(1).minimumScaleFactor(0.7) }
                        .frame(maxWidth: .infinity, maxHeight: .infinity).background(tab == i ? Pal.edge : Color.clear).contentShape(Rectangle())
                        .overlay(alignment: .topTrailing) { if dot(i) { Circle().fill(Gfx.hex("#e8553a")).overlay(Circle().strokeBorder(.white, lineWidth: 1.5)).frame(width: 12, height: 12).padding(.top, 7).padding(.trailing, 12) } }
                }.buttonStyle(.plain)
            }
        }.frame(width: 80).background(Pal.lapis.ignoresSafeArea()).overlay(alignment: .trailing) { Pal.edge.frame(width: 2).ignoresSafeArea() }
    }
    private var bar: some View {
        HStack(spacing: 8) {
            Title(tab == 0 ? Str.t("title") : Str.t(tabs[tab].0), 19).lineLimit(1).minimumScaleFactor(0.6); Spacer(minLength: 4)
            HStack(spacing: 3) { Sym("star.fill", 12, Pal.shine); Txt("\(m.totalStars)", 14, Pal.parch, .bold) }
            Cash(v: m.data.coins, size: 16, color: Pal.parch).padding(.horizontal, 11).padding(.vertical, 5).panel(16)
            if AdManager.canReward { Key(minH: 32, { AdManager.showRewarded { m.addCoins(300); app.audio.play("coin"); app.toast(Str.t("adCoinsGot").replacingOccurrences(of: "{n}", with: "300")) } }) { HStack(spacing: 4) { Sym("play.rectangle.fill", 13, Pal.ink); Txt("+300", 14, Pal.ink, .bold) } }.frame(width: 84) }
            Key(Pal.teal, minH: 32, { app.audio.play("click"); help = true }) { Sym("questionmark", 14) }.frame(width: 40)
            Key(Pal.teal, minH: 32, { app.audio.play("click"); settings = true }) { Sym("gearshape.fill", 15) }.frame(width: 40)
        }.frame(height: 46)
    }

    // ---------- squads on the left ----------
    private func squads(_ sel: Binding<String>, hero: Bool) -> some View {
        VStack(spacing: 5) {
            ForEach((hero ? ["hero"] : []) + TD.types, id: \.self) { t in
                let on = sel.wrappedValue == t
                Button { app.audio.play("tab"); sel.wrappedValue = t; sure = "" } label: {
                    VStack(spacing: 2) {
                        if t == "hero" { PicView("hero").frame(height: 32) } else { Fighter2D(type: t, s: hero ? 34 : 44) }
                        Txt(t == "hero" ? "\(Str.t("trainHero")) \(m.data.hero)" : Str.t("sq_\(t)") + (m.isHired(t) ? " \(m.lvl(t))" : ""), 10.5, on ? Pal.lapis : Pal.parch, .bold).lineLimit(1).minimumScaleFactor(0.65)
                    }.padding(.horizontal, 3).frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(RoundedRectangle(cornerRadius: 10).fill(on ? Pal.edge : Pal.lapis.opacity(0.92)).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Pal.edge, lineWidth: 1.5)))
                        .overlay(alignment: .topTrailing) { if t != "hero" && !m.isHired(t) { Sym("lock.fill", 10, Pal.shine).padding(6) } }.contentShape(Rectangle())
                }.buttonStyle(Press())
            }
        }.frame(width: 96)
    }
    private func hire(_ t: String) -> some View {
        let c = TD.units[t]!.hire
        return VStack(spacing: 10) {
            Fighter2D(type: t, s: 120); Title(Str.t("sq_\(t)"), 20); Txt(Str.t("hireInfo"), 13).multilineTextAlignment(.center).frame(maxWidth: 420)
            Key(enabled: m.data.coins >= c, minH: 42, { act(m.hire(t), "buy") }) { HStack(spacing: 8) { Txt(Str.t("hire"), 16, Pal.ink, .bold); Cash(v: c, size: 16) } }.frame(width: 230)
        }.padding(10).frame(maxWidth: .infinity, maxHeight: .infinity).panel()
    }

    // ---------- arsenal ----------
    private var arsenal: some View {
        HStack(spacing: 8) {
            squads($unit, hero: false)
            if !m.isHired(unit) { hire(unit) } else {
                let key = pick[unit] ?? m.data.def[unit]!
                GeometryReader { z in
                    let list = TD.units[unit]!.weapons, cols = z.size.width < 330 ? 3 : 4, wide = (z.size.width - CGFloat(cols - 1) * 6) / CGFloat(cols)
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(stride(from: 0, to: list.count, by: cols)), id: \.self) { r in
                                HStack(spacing: 6) { ForEach(list[r..<min(r + cols, list.count)], id: \.id) { w in card(w, w.id == key).frame(width: wide) } }
                            }
                        }
                    }.id(unit)
                }
                detail(key)
            }
        }
    }
    private func card(_ w: Weapon, _ on: Bool) -> some View {
        let has = m.owns(unit, w.id), kit = m.inKit(unit, w.id), rim: Color = has ? Pal.tint[m.colorOf(unit, w.id)] : Gfx.hex("#8d7c5c")
        return Button { app.audio.play("click"); pick[unit] = w.id; sure = "" } label: {
            VStack(spacing: 1) {
                weaponPic(unit, w.id).frame(height: 62).opacity(has ? 1 : 0.35)
                Txt(Str.weapon(unit, w.id), 11.5, Pal.ink, .bold).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                if !has { Sym("lock.fill", 10, Pal.ink.opacity(0.6)) } else if !m.usable(unit, w.id) { Txt("\(Str.t("lvlShort")) \(Int(w.level))", 10.5, Pal.fire, .bold) }
            }.padding(5).frame(maxWidth: .infinity).frame(height: 114)
                .background(RoundedRectangle(cornerRadius: 10).fill(Pal.parch).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(rim, lineWidth: 3)))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white, lineWidth: on ? 2.5 : 0))
                .overlay(alignment: .topLeading) { if kit { Txt(m.data.def[unit] == w.id ? "★ " + Str.t("isDef") : Str.t("taken"), 9, .white, .bold).lineLimit(1).fixedSize().padding(.horizontal, 6).padding(.vertical, 2).background(Capsule().fill(Pal.teal)).padding(4) } }
        }.buttonStyle(Press())
    }
    private func stat(_ name: String, _ v: Double, _ top: Double) -> some View {
        HStack(spacing: 6) {
            Txt(name, 11.5).lineLimit(1).minimumScaleFactor(0.7).frame(width: 56, alignment: .leading)
            GeometryReader { z in ZStack(alignment: .leading) { Capsule().fill(Gfx.hex("#07181f")); Capsule().fill(Pal.shine).frame(width: max(4, z.size.width * min(1, v / max(top, 0.01)))) } }.frame(height: 8)
            Txt(Str.num(v), 11.5, .white, .bold).frame(width: 32, alignment: .trailing)
        }
    }
    private func detail(_ k: String) -> some View {
        let t = unit, w = TD.weapon(t, k), s = m.stats(t, k), all = TD.units[t]!.weapons.map { m.stats(t, $0.id) }, has = m.owns(t, k), c = m.colorOf(t, k), colors = Str.list("colors")
        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 6) {
                Title(Str.weapon(t, k), 16, has ? Pal.tint[c] : Pal.parch)
                Txt((has ? colors[c] + " · " : "") + Str.about(t, k), 12)
                stat(Str.t("damage"), s.damage, all.map { $0.damage }.max() ?? 1)
                stat(Str.t("rate"), s.rate, all.map { $0.rate }.max() ?? 1)
                stat(Str.t("range"), s.range, all.map { $0.range }.max() ?? 1)
                Txt("\(Str.t("pierceName")) \(Int((s.pierce * 100).rounded()))% · \(Str.t("inBattle")): \(Int(s.cost))", 11, Pal.dim)
                if has { actions(t, k, w, c, colors) } else { Key(Pal.shine, { app.audio.play("tab"); tab = 2 }) { Txt(Str.t("fromCrates") + " ➜", 13, Pal.ink, .bold) } }
            }.padding(10).frame(maxWidth: .infinity, alignment: .leading)
        }.frame(width: 214).panel()
    }
    @ViewBuilder private func actions(_ t: String, _ k: String, _ w: Weapon, _ c: Int, _ colors: [String]) -> some View {
        let kit = m.inKit(t, k), ready = m.usable(t, k), last = kit && m.data.loadout[t]!.count < 2, full = !kit && m.data.loadout[t]!.count >= TD.data.loadoutSize
        let name = last ? Str.t("lastOne") : kit ? Str.t("leave") : !ready ? "\(Str.t("squadLevel")) \(Int(w.level))" : full ? Str.t("noRoom") : Str.t("take")
        Key(kit ? Pal.teal : Pal.shine, enabled: !last && (kit || ready && !full), { act(m.toggleWeapon(t, k), "select") }) { Txt(name, 13, kit ? .white : Pal.ink, .bold) }
        if kit && m.data.def[t] != k { Key(Pal.teal, { act(m.setDefault(t, k), "select") }) { Txt(Str.t("makeDef"), 13, .white, .bold) } }
        if let u = m.upCost(t, k) { Key(Pal.tint[min(c + 1, 2)], enabled: m.data.coins >= u, { act(m.upgrade(t, k), "upgrade") }) { HStack(spacing: 6) { Txt("\(Str.t("upTo")) \(colors[min(c + 1, 2)])", 12.5, Pal.ink, .bold); Cash(v: u, size: 13) } } }
        if w.price != 0 { Key(Gfx.hex("#8a3a2a"), minH: 32, { if sure == k { sure = ""; pick[t] = nil; act(m.sellWeapon(t, k), "coin") } else { sure = k } }) { Txt(sure == k ? Str.t("sellSure") : "\(Str.t("sellWeapon")) +\(Int(m.sellPrice(t, k)))", 12, .white, .bold) } }
    }

    // ---------- chests ----------
    private var chests: some View {
        HStack(spacing: 8) { ForEach(0..<3, id: \.self) { chest($0) } }
    }
    private func chest(_ i: Int) -> some View {
        let c = TD.data.crates, b = c.tiers[i], price = m.cratePrice(i), sum = b.colors.reduce(0, +), st = c.supplies["stakes"]!, pt = c.supplies["pot"]!
        return VStack(spacing: 6) {
            Title(Str.list("crates")[i], 17).lineLimit(1).minimumScaleFactor(0.7)
            PicView("chest_\(i)").frame(maxHeight: 110); Txt("\(Str.t("crateWeapons")): \(b.items)", 13, .white, .bold)
            GeometryReader { z in
                HStack(spacing: 0) { ForEach(0..<3, id: \.self) { k in Txt("\(Int((b.colors[k] / sum * 100).rounded()))%", 10.5, Pal.ink, .bold).lineLimit(1).minimumScaleFactor(0.6).frame(width: z.size.width * b.colors[k] / sum, height: 18).background(Pal.tint[k]) } }
            }.frame(height: 18).clipShape(Capsule())
            Txt(Str.list("colors").prefix(3).joined(separator: " · "), 11, Pal.dim).lineLimit(1).minimumScaleFactor(0.7)
            Txt("+ \(Str.t("stakes_0")) \(Int(st[0]))–\(Int(st[1])) \(Str.t("or")) \(Str.t("pot_0")) \(Int(pt[0]))–\(Int(pt[1]))", 11, Pal.dim).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            Key(enabled: m.data.coins >= price, { let l = m.buyCrate(i); act(l != nil, "chest"); loot = l }) { Cash(v: price, size: 16) }
        }.padding(10).frame(maxWidth: .infinity, maxHeight: .infinity).panel()
    }

    // ---------- supplies ----------
    private var items: some View { HStack(spacing: 8) { ForEach(["stakes", "pot"], id: \.self) { supply($0) } } }
    private func supply(_ k: String) -> some View {
        let p = m.itemPrice(k), s = TD.skill.stakes, q = TD.skill.pot.tiers[0]
        let line = k == "stakes" ? "\(Str.t("damage")) \(Int(s.tiers[0].damage)) · \(Str.t("poisonShort")) \(Int(s.poison * s.poisonTime)) · \(Int(s.tiers[0].uses)) \(Str.t("uses"))" : "\(Str.t("damage")) \(Int(q.damage)) · \(Str.t("radiusShort")) \(Str.num(q.radius, 2)) · \(Str.t("burnShort")) \(Int(q.burn))"
        return VStack(spacing: 6) {
            Title(Str.t("\(k)_0"), 18); PicView(k == "stakes" ? "stakes_0" : "pot").frame(maxHeight: 110); Txt(Str.t("\(k)Info"), 13).multilineTextAlignment(.center); Txt(line, 11.5, Pal.dim)
            Txt("\(Str.t("inStock")): \(m.stock(k))", 16, Pal.shine, .bold); Spacer(minLength: 0)
            HStack(spacing: 8) { ForEach([1, 5], id: \.self) { n in Key(enabled: m.data.coins >= p * Double(n), { var ok = true; for _ in 0..<n { ok = m.buyItem(k) && ok }; act(ok, "buy") }) { HStack(spacing: 6) { Txt("×\(n)", 15, Pal.ink, .heavy); Cash(v: p * Double(n), size: 14) } } } }
        }.padding(10).frame(maxWidth: .infinity, maxHeight: .infinity).panel()
    }

    // ---------- training ----------
    private var training: some View {
        HStack(spacing: 8) {
            squads($train, hero: true)
            if train == "hero" { heroPage } else if !m.isHired(train) { hire(train) } else { skills(train) }
        }
    }
    private var heroPage: some View {
        let h = m.heroCost
        return VStack(spacing: 10) {
            PicView("hero").frame(height: 130); Title("\(Str.t("trainHero")) · \(m.data.hero) / \(TD.data.heroTraining.costs.count)", 20); Txt(Str.t("trainHeroInfo"), 13).multilineTextAlignment(.center)
            if let c = h { Key(enabled: m.data.coins >= c, minH: 42, { act(m.trainHero(), "buy") }) { Cash(v: c, size: 17) }.frame(width: 200) } else { Txt(Str.t("maxed"), 15, Pal.shine, .bold) }
        }.padding(10).frame(maxWidth: .infinity, maxHeight: .infinity).panel()
    }
    private func skills(_ t: String) -> some View {
        let cost = m.skillPrice(t)
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Title("\(Str.t("sq_\(t)")) · \(Str.t("squadLevel")) \(m.lvl(t)) / \(TD.data.training.cap)", 16).lineLimit(1).minimumScaleFactor(0.6); Spacer(minLength: 4)
                if let c = cost { if c == 0 { Txt("\(Str.t("freeSteps")): \(m.lvl(t) - m.spent(t))", 13, Pal.shine, .bold) } else { Txt(Str.t("nextStep"), 12).lineLimit(1); Cash(v: c, size: 15, color: m.data.coins >= c ? Pal.shine : Pal.bad) } } else { Txt(Str.t("capReached"), 13, Pal.shine, .bold) }
            }
            ForEach(0..<2, id: \.self) { b in
                Txt(Str.t("branch_\(t)_\(b)"), 11.5, Pal.dim)
                HStack(spacing: 5) { ForEach(0..<3, id: \.self) { j in if j > 0 { Sym("arrow.right", 14, m.skillOpen(t, b * 3 + j) ? Pal.shine : Gfx.hex("#55707a")) }; node(t, b, j, cost) } }.frame(maxHeight: .infinity)
            }
            Key(Pal.teal, enabled: m.spent(t) > 0, minH: 30, { m.resetSkills(t); act(true, "select") }) { Txt(Str.t("resetSkills"), 12, .white, .bold) }.frame(width: 170)
        }.padding(10).frame(maxWidth: .infinity, maxHeight: .infinity).panel()
    }
    private func node(_ t: String, _ b: Int, _ j: Int, _ cost: Double?) -> some View {
        let T = TD.data.training, i = b * 3 + j, name = T.trees[t]![b][j], n = m.data.skills[t]![i], open = m.skillOpen(t, i), can = open && n < T.steps && cost != nil && m.data.coins >= cost!
        return Button { act(m.learn(t, i), "upgrade") } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) { if !open { Sym("lock.fill", 10, Pal.ink) }; Txt(Str.t("sk_\(name)"), 13, Pal.ink, .bold).lineLimit(1).minimumScaleFactor(0.7) }
                Txt(open ? Str.t("ski_\(name)") : Str.t("needPrev"), 11, Pal.ink).multilineTextAlignment(.leading).lineLimit(5).minimumScaleFactor(0.75)
                Spacer(minLength: 0)
                HStack(spacing: 3) { ForEach(0..<T.steps, id: \.self) { q in RoundedRectangle(cornerRadius: 3).fill(q < n ? Pal.teal : Gfx.hex("#cdb98a")).frame(height: 7) } }
            }.padding(8).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(RoundedRectangle(cornerRadius: 10).fill(Pal.parch).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(can ? Pal.shine : Pal.parch, lineWidth: 3))).contentShape(Rectangle())
        }.buttonStyle(Press()).disabled(!can).opacity(open ? 1 : 0.5)
    }
}

/// The campaign: the road through the cities and the chosen city on the right
private struct BattleTab: View {
    @ObservedObject var app: App
    private var m: Meta { app.meta }
    private func pick(_ n: Int) { app.audio.play("click"); app.city = n; if !m.isOpen(n, app.diff) { app.diff = "normal" }; app.changed() }
    var body: some View { HStack(spacing: 8) { map; side } }

    private static let STEP: CGFloat = 92
    private static func x(_ i: Int) -> CGFloat { 56 + CGFloat(i) * STEP }
    private static func y(_ i: Int, _ h: CGFloat) -> CGFloat { h * (0.47 + CGFloat(sin(Double(i) * 1.15)) * 0.2) }
    private var map: some View {
        GeometryReader { z in
            let h = z.size.height, n = TD.level.levels
            ScrollViewReader { to in
                ScrollView(.horizontal, showsIndicators: false) {
                    ZStack(alignment: .topLeading) {
                        HStack(spacing: 0) { ForEach(1...n, id: \.self) { Color.clear.frame(width: BattleTab.STEP, height: 1).id("at\($0)") } }.padding(.leading, 10)
                        road(n)
                        ForEach(1...n, id: \.self) { i in city(i).position(x: BattleTab.x(i - 1), y: BattleTab.y(i - 1, h)) }
                    }.frame(width: BattleTab.x(n - 1) + 60, height: h)
                }.onAppear { to.scrollTo("at\(app.city)", anchor: .center) }
            }
        }.background(Gfx.hex("#e6cf9e")).clipShape(RoundedRectangle(cornerRadius: 12)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Pal.edge, lineWidth: 1.5))
    }
    private func road(_ n: Int) -> some View {
        Canvas { c, z in
            for i in 0..<n * 2 { let x = CGFloat(i) * 47, y = CGFloat((i * 67) % 240) / 240 * z.height; var p = Path(); p.move(to: CGPoint(x: x, y: y)); p.addQuadCurve(to: CGPoint(x: x + 50, y: y), control: CGPoint(x: x + 25, y: y - 14)); c.stroke(p, with: .color(Gfx.hex("#cdae74")), lineWidth: 2) }
            var r = Path(); r.move(to: CGPoint(x: BattleTab.x(0), y: BattleTab.y(0, z.height)))
            for i in 1..<n { let a = BattleTab.x(i - 1), b = BattleTab.x(i), mid = (a + b) / 2, ya = BattleTab.y(i - 1, z.height), yb = BattleTab.y(i, z.height); r.addCurve(to: CGPoint(x: b, y: yb), control1: CGPoint(x: mid, y: ya), control2: CGPoint(x: mid, y: yb)) }
            c.stroke(r, with: .color(Gfx.hex("#a9793f")), lineWidth: 9); c.stroke(r, with: .color(Gfx.hex("#f6e7bf")), style: StrokeStyle(lineWidth: 3, dash: [7, 7]))
        }.allowsHitTesting(false)
    }
    private func city(_ i: Int) -> some View {
        let open = m.levelOpen(i), on = i == app.city, best = TD.level.difficulty.map { m.stars(i, $0.id) }.max() ?? 0, r: CGFloat = on ? 46 : 36
        return Button { pick(i) } label: {
            ZStack {
                Circle().fill(on ? Pal.fire : open ? Pal.teal : Gfx.hex("#9a8a6a")).overlay(Circle().strokeBorder(open ? Pal.shine : Gfx.hex("#7a6a4c"), lineWidth: 3.5)).frame(width: r, height: r)
                Txt("\(i)", 16, .white, .bold)
                Txt(Str.city(i), 11, Pal.ink, .bold).fixedSize().offset(y: r / 2 + 9)
                if best > 0 { HStack(spacing: 1) { ForEach(0..<best, id: \.self) { _ in Sym("star.fill", 10, Pal.fire) } }.offset(y: -r / 2 - 8) }
                if let g = m.giftTier(i) { PicView("chest_\(g)").frame(width: 28, height: 24).offset(x: 24, y: -r / 2 - 8) }
                if TD.level.bossByCity[String(i)] != nil { Sym("crown.fill", 13, Gfx.hex("#b8860b")).offset(x: -r / 2 - 6, y: -r / 2 + 2) }
            }.frame(width: 84, height: 92).contentShape(Rectangle())
        }.buttonStyle(Press())
    }

    private var side: some View {
        let n = app.city, open = m.isOpen(n, app.diff)
        return VStack(spacing: 6) {
            Color.clear.overlay { if let p = Gfx.whole(Render.mapName(n)) { p.image.resizable().scaledToFill() } }.clipped()
                .overlay(alignment: .bottom) { Title("\(n). \(Str.city(n))", 16, .white).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 8).padding(.vertical, 3).frame(maxWidth: .infinity, alignment: .leading).background(Color.black.opacity(0.65)) }
                .clipShape(RoundedRectangle(cornerRadius: 9))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) { ForEach(TD.level.difficulty, id: \.id) { diff(n, $0.id) } }
            if open { Key(Pal.fire, minH: 42, { app.play() }) { Title(Str.t("toBattle"), 20, .white) } }
            else { Txt(m.levelOpen(n) ? Str.t("locked") : Str.t("levelLocked"), 12.5, Gfx.hex("#ff9a7a"), .semibold).multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 42) }
            Key(Pal.teal, enabled: m.siegeOpen, minH: 34, { app.playSiege() }) { Txt(siege, 12.5, .white, .bold).minimumScaleFactor(0.75) }
        }.padding(8).frame(width: 238).frame(maxHeight: .infinity).panel()
    }
    private var siege: String { m.siegeOpen ? Str.t("siege") + (m.siegeBest > 0 ? " · \(Str.t("best")) \(m.siegeBest)" : "") : Str.t("siegeLocked").replacingOccurrences(of: "{0}", with: Str.city(Meta.SIEGE_AFTER)) }
    private func diff(_ n: Int, _ d: String) -> some View {
        let open = m.isOpen(n, d), on = app.diff == d, st = m.stars(n, d)
        return Button { app.audio.play("click"); app.diff = d; app.changed() } label: {
            VStack(alignment: .leading, spacing: 2) {
                Txt(Str.t("diff_\(d)"), 12.5, Pal.ink, .bold).lineLimit(1).minimumScaleFactor(0.7)
                HStack(spacing: 0) {
                    if open { HStack(spacing: 1) { ForEach(0..<3, id: \.self) { i in Sym(i < st ? "star.fill" : "star", 9, Pal.fire) } } } else { Sym("lock.fill", 10, Pal.ink) }
                    Spacer(minLength: 2); Txt(money(m.offer(n, d)), 11, Pal.ink, .semibold).lineLimit(1).minimumScaleFactor(0.7)
                }
            }.padding(.horizontal, 7).padding(.vertical, 5).background(RoundedRectangle(cornerRadius: 9).fill(on ? Pal.shine : Pal.parch).overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(.white, lineWidth: on ? 2 : 0))).opacity(open ? 1 : 0.55)
        }.buttonStyle(Press())
    }
}

/// What was in a chest
struct LootView: View {
    let app: App, loot: Loot
    var body: some View {
        VStack(spacing: 7) {
            HStack(alignment: .top, spacing: 8) {
                ForEach(Array(loot.items.enumerated()), id: \.0) { _, it in
                    VStack(spacing: 2) {
                        weaponPic(it.type, it.key).frame(height: 66); Txt(Str.weapon(it.type, it.key), 13, .white, .bold); Txt("\(Str.t("sq_\(it.type)")) · \(Str.list("colors")[it.color])", 11, Pal.tint[it.color])
                        Txt(it.result == "coins" ? "\(Str.t("lootCoins")) +\(Int(it.coins))" : Str.t(it.result == "better" ? "lootBetter" : "lootNew"), 12, Pal.sun, .bold)
                        if it.result != "coins" && !app.meta.usable(it.type, it.key) { Txt("\(Str.t("needLevel")) \(Int(TD.weapon(it.type, it.key).level))", 10.5, Pal.dim) }
                    }.multilineTextAlignment(.center).padding(7).frame(width: 150).background(RoundedRectangle(cornerRadius: 10).fill(Pal.tint[it.color].opacity(0.14)).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Pal.tint[it.color], lineWidth: 1.5)))
                }
            }
            HStack(spacing: 6) { PicView(loot.kind == "stakes" ? "stakes_0" : "pot").frame(width: 30, height: 30); Txt("\(Str.t("\(loot.kind)_0")) +\(loot.count)", 14, Pal.sun, .bold) }
        }
    }
}

struct SettingsView: View {
    @ObservedObject var app: App; let close: () -> Void
    @State private var sure = false
    var body: some View {
        Panel(width: 560, close: close) {
            VStack(spacing: 9) {
                Txt(Str.t("settings"), 20, Pal.gold, .heavy)
                HStack(spacing: 6) { ForEach(Str.langs, id: \.0) { l in Btn(l.1, Str.lang == l.0 ? .on : .brown, size: 14, minH: 36) { app.setLang(l.0) } } }
                Volume(name: Str.t("music"), icon: "music.note", v: app.audio.music) { app.audio.set(music: $0); app.changed() }
                Volume(name: Str.t("sounds"), icon: "speaker.wave.2.fill", v: app.audio.sound) { app.audio.set(sound: $0); app.audio.play("hit"); app.changed() }
                let p = app.premium!
                VStack(spacing: 6) {
                    HStack(spacing: 6) { Sym("crown.fill", 15, Pal.sun); Txt(p.active ? Str.t("premActive") : "Premium", 16, Pal.sun, .heavy) }
                    if !p.active {
                        Txt(Str.t("premText"), 13)
                        HStack(spacing: 6) {
                            Btn(.red, minH: 40, { app.audio.play("click"); p.buy() }) { if p.busy { ProgressView().tint(.white) } else { Txt(p.price.map { Str.t("premBuy").replacingOccurrences(of: "{p}", with: $0) } ?? Str.t("premBuy0"), 15, .white, .bold) } }.allowsHitTesting(!p.busy)
                            Btn(Str.t("premRestore"), size: 13) { app.audio.play("click"); p.restore() }.allowsHitTesting(!p.busy)
                        }
                    }
                }.padding(9).frame(maxWidth: .infinity).background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.25)))
                HStack(spacing: 6) {
                    Btn(Str.t("allGames"), size: 13, minH: 38) { app.openSite() }
                    if AdManager.privacyRequired { Btn(Str.t("adPrivacy"), size: 13, minH: 38) { AdManager.showPrivacy() } }
                    Btn(Str.t(sure ? "resetSure" : "resetSave"), .flat, size: 12, minH: 38) { if sure { app.meta.reset(); app.city = 1; app.diff = "normal"; app.audio.play("select"); close(); app.changed() } else { sure = true } }
                }
                HStack(spacing: 26) { link("privacy", "/privacy"); link("terms", "/terms") }
            }
        }
    }
    private func link(_ k: String, _ page: String) -> some View { Button { app.openSite(page) } label: { Txt(Str.t(k), 13, Pal.dim).underline().padding(.vertical, 5) } }
}
