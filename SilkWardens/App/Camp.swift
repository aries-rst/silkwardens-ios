import SwiftUI

/// The camp between battles: cities, arsenal, chests, training, supplies (port of CampScreen.kt with the look of the first version)
struct CampView: View {
    @ObservedObject var app: App
    @State private var tab = Shots.tab
    @State private var unit = Shots.unit
    @State private var open: String?
    @State private var loot: Loot?
    @State private var settings = false
    @State private var help = false
    @State private var sure = ""
    private var m: Meta { app.meta }
    private let tabs = [("tabBattle", "flag.fill"), ("tabArsenal", "shield.fill"), ("tabCrates", "shippingbox.fill"), ("tabTrain", "figure.archery"), ("tabItems", "flame.fill")]
    private func act(_ ok: Bool, _ s: String) { app.audio.play(ok ? s : "deny"); app.changed() }

    var body: some View {
        ZStack {
            VStack(spacing: 7) {
                top
                ScrollView(showsIndicators: false) { VStack(spacing: 7) { switch tab { case 0: battle; case 1: arsenal; case 2: chests; case 3: training; default: items } }.padding(.vertical, 2) }.id("\(tab)\(unit)")
                if tab == 0 { Btn("\(Str.t("toBattle")) · \(Str.city(app.city))", .red, enabled: m.isOpen(app.city, app.diff), size: 19, minH: 44) { app.play() } }
                AdBanner(app: app)
            }.padding(.horizontal, 10).padding(.top, 8).padding(.bottom, 4)
            if let k = open { weapon(k) }
            if let l = loot { Panel(width: 520) { VStack(spacing: 10) { Txt(Str.list("crates")[l.tier], 20, Pal.gold, .heavy); LootView(app: app, loot: l); Btn(Str.t("gotIt"), .red) { loot = nil }.frame(width: 200) } } }
            if help { Panel(width: 620, close: { help = false }) { VStack(alignment: .leading, spacing: 7) { Txt(Str.t("howTo"), 20, Pal.gold, .heavy); ForEach(Array(Str.list("help").enumerated()), id: \.0) { i, s in Txt("\(i + 1). \(s)", 14) } } } }
            if settings { SettingsView(app: app) { settings = false } }
        }.onAppear { if Shots.settings { settings = true }; if let w = Shots.weapon { open = w } }
    }
    private var top: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) { Price(m.data.coins, 16); HStack(spacing: 3) { Sym("star.fill", 11, Pal.sun); Txt("\(m.totalStars)", 13, Pal.sun, .bold) } }.frame(minWidth: 78, alignment: .leading)
            ForEach(Array(tabs.enumerated()), id: \.0) { i, t in Btn(Str.t(t.0), tab == i ? .on : .brown, size: 15, minH: 42, pad: 3) { app.audio.play("tab"); tab = i; open = nil } }
            if AdManager.canReward { Btn(.brown, minH: 42, pad: 3, { AdManager.showRewarded { m.addCoins(300); app.audio.play("coin"); app.toast(Str.t("adCoinsGot").replacingOccurrences(of: "{n}", with: "300")) } }) { VStack(spacing: 0) { Sym("gift.fill", 13, Pal.sun); Txt("+300", 11, Pal.sun, .bold) } }.frame(width: 46) }
            Btn(.brown, minH: 42, pad: 2, { app.audio.play("click"); help = true }) { Sym("questionmark", 15) }.frame(width: 38)
            Btn(.brown, minH: 42, pad: 2, { app.audio.play("click"); settings = true }) { Sym("gearshape.fill", 16) }.frame(width: 38)
        }
    }

    // ---------- cities ----------
    private var chapters: [(Int, Int)] { var a = 1; return TD.level.chapters.map { let r = (a, a + $0 - 1); a += $0; return r } }
    @ViewBuilder private var battle: some View {
        let ch = chapters, here = ch.firstIndex { app.city >= $0.0 && app.city <= $0.1 } ?? 0, n = app.city
        HStack(spacing: 6) {
            ForEach(0..<ch.count, id: \.self) { i in
                Btn("\(i + 1). \(Str.list("chapters")[i])", i == here ? .on : .brown, enabled: m.levelOpen(ch[i].0), size: 12.5, minH: 34, pad: 4) { app.audio.play("tab"); var l = ch[i].0; while l < ch[i].1 && m.levelOpen(l + 1) { l += 1 }; pick(l) }
            }
        }
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6), spacing: 6) {
            ForEach(ch[here].0...ch[here].1, id: \.self) { i in
                let o = m.levelOpen(i)
                Btn(i == n ? .on : .brown, enabled: o, minH: 58, pad: 3, { app.audio.play("click"); pick(i) }) {
                    VStack(spacing: 1) {
                        HStack(spacing: 4) { Txt("\(i)", 17, .white, .heavy); if m.giftTier(i) != nil { Sym("gift.fill", 11, Pal.sun) } }
                        Txt(Str.city(i), 12).lineLimit(1)
                        if o { Txt(TD.level.difficulty.map { let s = m.stars(i, $0.id); return s == 0 ? "·" : "\(s)" }.joined(separator: " "), 12, Pal.sun, .bold) } else { Sym("lock.fill", 10, Pal.dim) }
                    }
                }
            }
        }
        HStack(spacing: 6) {
            ForEach(TD.level.difficulty, id: \.id) { d in
                let o = m.isOpen(n, d.id), w = Core.levelWaves(n, d.extra).count
                Btn(app.diff == d.id ? .on : .brown, enabled: o, minH: 76, pad: 3, { app.audio.play("click"); app.diff = d.id; app.changed() }) {
                    VStack(spacing: 2) {
                        Txt(Str.t("diff_\(d.id)"), 15, .white, .bold); Stars(n: m.stars(n, d.id), size: 12)
                        Txt(o ? "\(Str.t("diffInfo_\(d.id)")) · \(w) \(Str.t("waves"))" : Str.t("locked"), 11).lineLimit(1)
                        HStack(spacing: 4) { ForEach(1..<4) { s in Txt("★\(s) \(Int(m.value(n, d.id, s)))", 10, Pal.sun, .semibold) } }.lineLimit(1)
                    }
                }
            }
        }
        Txt("\(Str.t("starWin")) · ★★ \(Str.t("starLives")) \(Int(TD.level.stars[1])) · ★★★ \(Str.t("starLives")) \(Int(TD.level.stars[0]))", 12)
        Txt(Str.t("rewardNote"), 11.5, Pal.dim).multilineTextAlignment(.center)
        Txt("\(Str.t("stockNow")): \(Str.t("stakes")) \(m.stock("stakes")) · \(Str.t("potFull")) \(m.stock("pot"))", 12)
        let no = TD.types.filter { !m.isHired($0) }
        if !no.isEmpty { Txt("\(Str.t("notHiredList")): " + no.map { "\(Str.t($0)) \(Int(TD.units[$0]!.hire))" }.joined(separator: ", ") + " (\(Str.t("hireWhere")))", 11.5, Pal.dim).multilineTextAlignment(.center) }
    }
    private func pick(_ n: Int) { app.city = n; if !m.isOpen(n, app.diff) { app.diff = "normal" }; app.changed() }

    // ---------- squads ----------
    private var squads: some View {
        HStack(spacing: 6) { ForEach(TD.types, id: \.self) { t in Btn("\(Str.t("sq_\(t)")) · \(m.isHired(t) ? "\(m.lvl(t))" : Str.t("notHired"))", unit == t ? .on : .brown, size: 13, minH: 36, pad: 3) { app.audio.play("tab"); unit = t } } }
    }
    @ViewBuilder private var hire: some View {
        let c = TD.units[unit]!.hire
        Txt(Str.t("hireInfo"), 13, Pal.dim).multilineTextAlignment(.center)
        Btn(.red, enabled: m.data.coins >= c, minH: 46, { act(m.hire(unit), "buy") }) { HStack(spacing: 10) { Fighter2D(type: unit, s: 40); Txt("\(Str.t("hire")): \(Str.t("sq_\(unit)"))", 16, .white, .bold); Price(c, 16) } }.frame(maxWidth: 420)
    }

    // ---------- arsenal ----------
    @ViewBuilder private var arsenal: some View {
        squads
        if m.isHired(unit) { Txt(Str.t("loadoutInfo"), 12, Pal.dim) } else { hire }
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6), spacing: 6) {
            ForEach(TD.units[unit]!.weapons, id: \.id) { w in
                let has = m.owns(unit, w.id), kit = m.inKit(unit, w.id), c = m.colorOf(unit, w.id)
                Button { app.audio.play("click"); open = w.id } label: {
                    VStack(spacing: 1) {
                        weaponPic(unit, w.id).frame(height: 62).opacity(has ? 1 : 0.4)
                        Txt(Str.weapon(unit, w.id), 12, has ? .white : Pal.dim, .bold).lineLimit(1)
                        Txt(!has ? "\(Str.t("inCrates")) · \(Str.t("lvlShort")) \(Int(w.level))" : kit ? (m.data.def[unit] == w.id ? "★ " + Str.t("isDef") : "✔ " + Str.t("taken")) : m.usable(unit, w.id) ? Str.t("left") : "\(Str.t("lvlShort")) \(Int(w.level))", 10.5, kit ? Pal.sun : Pal.dim).lineLimit(1)
                    }.minimumScaleFactor(0.7).padding(5).frame(maxWidth: .infinity).background(Plate(look: has ? .brown : .flat))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(kit ? Pal.turq : c > 0 ? Pal.tint[c] : .clear, lineWidth: 2)).overlay(alignment: .topTrailing) { if has && c > 0 { Circle().fill(Pal.tint[c]).frame(width: 11, height: 11).padding(6) } }
                }.buttonStyle(Press())
            }
        }
    }
    private func power(_ name: String, _ v: Double, _ col: Color) -> some View {
        HStack(spacing: 6) {
            Txt(name, 12).frame(width: 74, alignment: .leading)
            GeometryReader { z in ZStack(alignment: .leading) { Capsule().fill(Color.black.opacity(0.45)); Capsule().fill(col).frame(width: z.size.width * min(1, v / 90)) } }.frame(height: 9)
            Txt("\(Int(v.rounded()))", 12, .white, .bold).frame(width: 34, alignment: .trailing)
        }
    }
    private func weapon(_ k: String) -> some View {
        let t = unit, w = TD.weapon(t, k), s = m.stats(t, k), p = Core.power(s), has = m.owns(t, k), kit = m.inKit(t, k), c = m.colorOf(t, k), colors = Str.list("colors"), hired = m.isHired(t), ready = m.usable(t, k)
        let last = kit && m.data.loadout[t]!.count < 2, full = !kit && m.data.loadout[t]!.count >= TD.data.loadoutSize, bonus = { (i: Int) in "+\(Int((Core.colorBonus(t, k, i) * 100).rounded()))% \(Str.t("damage"))" }
        let burn = s.burn + s.zoneDps
        let line = "\(Str.t("damage")) \(Str.num(s.damage))" + (s.multi != 0 ? " ×\(Int(s.multi))" : "") + (burn != 0 ? " · \(Str.t(s.poison ? "poisonShort" : "burnShort")) \(Str.num(burn))" : "")
        return Panel(width: 640, close: { open = nil; sure = "" }) {
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 6) {
                    weaponPic(t, k).frame(width: 150, height: 150).background(RoundedRectangle(cornerRadius: 12).fill(Pal.tint[c].opacity(0.16)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Pal.tint[c], lineWidth: 2)))
                    Txt("\(Str.t("colorTitle")): \(colors[c])", 13, Pal.tint[c], .bold); Txt(bonus(c), 12)
                }
                VStack(alignment: .leading, spacing: 5) {
                    Txt(Str.weapon(t, k), 19, Pal.gold, .heavy); Txt(Str.about(t, k), 13)
                    Txt("\(line) · \(Str.num(s.rate, 2)) \(Str.t("rate")) · \(Str.t("range")) \(Str.num(s.range, 2)) · \(Str.t("pierceName")) \(Int((s.pierce * 100).rounded()))%", 12)
                    Txt("\(Str.t("inBattle")): \(Int(s.cost)) (\(Int(TD.units[t]!.cost)) + \(Int(w.cost)))", 12, Pal.dim)
                    power(Str.t("barHp"), p.0, Gfx.hex("#69d24a")); power(Str.t("barArmor"), p.1, Gfx.hex("#7fb2e0"))
                    if !has { Txt("\(Str.t("fromCrates")) · \(Str.t("squadLevel")) \(Int(w.level))", 13, Pal.sun, .bold) }
                    else {
                        HStack(spacing: 6) {
                            Btn(last ? Str.t("lastOne") : kit ? Str.t("leave") : !ready ? "\(Str.t("squadLevel")) \(Int(w.level))" : full ? Str.t("noRoom") : Str.t("take"), enabled: hired && !last && (kit || ready && !full), size: 13, minH: 38, pad: 4) { act(m.toggleWeapon(t, k), "select") }
                            if kit { let d = m.data.def[t] == k; Btn(d ? "✔ " + Str.t("isDef") : Str.t("makeDef"), enabled: !d, size: 13, minH: 38, pad: 4) { act(m.setDefault(t, k), "select") } }
                            if w.price != 0 { Btn(sure == k ? Str.t("sellSure") : "\(Str.t("sellWeapon")) +\(Int(m.sellPrice(t, k)))", .flat, size: 13, minH: 38, pad: 4) { if sure == k { sure = ""; act(m.sellWeapon(t, k), "coin") } else { sure = k } } }
                        }
                        if let u = m.upCost(t, k) { Btn(.red, enabled: hired && m.data.coins >= u, minH: 40, { act(m.upgrade(t, k), "upgrade") }) { HStack(spacing: 8) { Txt("\(Str.t("upTo")): \(colors[c + 1]), \(bonus(c + 1))", 13, .white, .bold); Price(u, 15) } } } else { Txt(Str.t("maxed"), 13, Pal.sun, .bold) }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // ---------- chests ----------
    @ViewBuilder private var chests: some View {
        let c = TD.data.crates
        Txt("\(Str.t("cratesInfo")) \(Str.t("crateSupplies")): \(Str.t("stakes_0")) \(Int(c.supplies["stakes"]![0]))–\(Int(c.supplies["stakes"]![1])) \(Str.t("or")) \(Str.t("pot_0")) \(Int(c.supplies["pot"]![0]))–\(Int(c.supplies["pot"]![1])).", 12, Pal.dim).multilineTextAlignment(.center)
        HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { i in
                let b = c.tiers[i], price = m.cratePrice(i), sum = b.colors.reduce(0, +)
                VStack(spacing: 5) {
                    Txt(Str.list("crates")[i], 16, Pal.gold, .heavy); PicView("chest_\(i)").frame(height: 84); Txt("\(Str.t("crateWeapons")): \(b.items)", 13)
                    HStack(spacing: 8) { ForEach(0..<3, id: \.self) { k in HStack(spacing: 3) { Circle().fill(Pal.tint[k]).frame(width: 9, height: 9); Txt("\(Int((b.colors[k] / sum * 100).rounded()))%", 12) } } }
                    Btn(.red, enabled: m.data.coins >= price, minH: 40, { let l = m.buyCrate(i); act(l != nil, "chest"); loot = l }) { HStack { Txt(Str.t("buy"), 15, .white, .bold); Price(price, 15) } }
                }.padding(9).frame(maxWidth: .infinity).background(Plate(look: .flat))
            }
        }
        Txt(Str.t("giftInfo"), 12, Pal.dim).multilineTextAlignment(.center)
    }

    // ---------- training ----------
    @ViewBuilder private var training: some View {
        squads
        if !m.isHired(unit) { hire } else {
            let T = TD.data.training, cost = m.skillPrice(unit)
            HStack(spacing: 8) {
                Txt("\(Str.t("squadLevel")): \(m.lvl(unit)) / \(T.cap)", 14, .white, .bold); Spacer()
                if let c = cost { if c == 0 { Txt("\(Str.t("freeSteps")): \(m.lvl(unit) - m.spent(unit))", 14, Pal.sun, .bold) } else { Txt(Str.t("nextStep"), 13); Price(c, 15, ok: m.data.coins >= c) } } else { Txt(Str.t("capReached"), 14, Pal.sun, .bold) }
            }
            HStack(alignment: .top, spacing: 8) {
                ForEach(0..<2, id: \.self) { b in
                    VStack(spacing: 5) {
                        Txt(Str.t("branch_\(unit)_\(b)"), 14, Pal.gold, .bold)
                        ForEach(0..<3, id: \.self) { j in
                            let i = b * 3 + j, name = T.trees[unit]![b][j], n = m.data.skills[unit]![i], o = m.skillOpen(unit, i)
                            Btn(n > 0 ? .brown : .flat, enabled: o && n < T.steps && cost != nil && m.data.coins >= cost!, minH: 50, { act(m.learn(unit, i), "upgrade") }) {
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 1) { Txt(Str.t("sk_\(name)"), 14, .white, .bold); Txt(o ? Str.t("ski_\(name)") : Str.t("needPrev"), 11.5, Pal.dim).lineLimit(2) }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                                    HStack(spacing: 3) { ForEach(0..<T.steps, id: \.self) { q in Circle().fill(q < n ? Pal.sun : Color.black.opacity(0.4)).frame(width: 9, height: 9) } }
                                }
                            }
                        }
                    }.frame(maxWidth: .infinity)
                }
            }
            HStack(spacing: 8) {
                Btn(Str.t("resetSkills"), .flat, enabled: m.spent(unit) > 0, size: 13, minH: 42) { m.resetSkills(unit); act(true, "select") }
                let h = m.heroCost
                Btn(.brown, enabled: h.map { m.data.coins >= $0 } ?? false, minH: 42, { act(m.trainHero(), "buy") }) { HStack(spacing: 8) { VStack(spacing: 0) { Txt("\(Str.t("trainHero")) \(m.data.hero)/\(TD.data.heroTraining.costs.count)", 13, .white, .bold); Txt(Str.t("trainHeroInfo"), 10.5, Pal.dim) }; if let c = h { Price(c, 14) } else { Txt(Str.t("maxed"), 12, Pal.sun) } } }
            }
        }
    }

    // ---------- supplies ----------
    private var items: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(["stakes", "pot"], id: \.self) { k in
                let p = m.itemPrice(k), s = TD.skill.stakes, q = TD.skill.pot.tiers[0]
                VStack(spacing: 6) {
                    Txt(Str.t("\(k)_0"), 17, Pal.gold, .heavy); PicView(k == "stakes" ? "stakes_0" : "pot").frame(height: 84); Txt(Str.t("\(k)Info"), 13)
                    Txt(k == "stakes" ? "\(Str.t("damage")) \(Int(s.tiers[0].damage)) · \(Str.t("poisonShort")) \(Int(s.poison * s.poisonTime)) · \(Int(s.tiers[0].uses)) \(Str.t("uses"))" : "\(Str.t("damage")) \(Int(q.damage)) · \(Str.t("radiusShort")) \(Str.num(q.radius, 2)) · \(Str.t("burnShort")) \(Int(q.burn))", 12, Pal.dim)
                    Txt("\(Str.t("inStock")): \(m.stock(k))", 15, Pal.sun, .bold)
                    Btn(.red, enabled: m.data.coins >= p, minH: 42, { act(m.buyItem(k), "buy") }) { HStack { Txt("\(Str.t("buy")) 1", 15, .white, .bold); Price(p, 15) } }
                }.multilineTextAlignment(.center).padding(10).frame(maxWidth: .infinity).background(Plate(look: .flat))
            }
        }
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
