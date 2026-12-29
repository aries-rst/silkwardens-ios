import SwiftUI
import UIKit

final class Clock: ObservableObject { @Published var frame = 0 }
enum Menu { case none, free(Pad), unit(Pad) }

/// One battle on the screen: time, touches, skills, windows (port of BattleScreen.kt)
final class BattleCtl: NSObject, ObservableObject {
    unowned let app: App
    let city: Int, diff: String, siege: Bool, clock = Clock(), render = Render()
    private(set) var g: Game
    private(set) var ui = BUi(), menu = Menu.none, paused = false, speed = 1, cards: [String]?, cardsTitle = "", ask = false, result: BattleResult?, toast: String?
    private var link: CADisplayLink?, last = 0.0, acc = 0.0, hud = 0.0, overAt = 0.0, toastUntil = 0.0
    var size = CGSize.zero
    private var zoom = 1.0, panX = 0.0, panY = 0.0
    var zoomValue: Double { zoom }

    init(_ app: App, _ city: Int, _ diff: String, siege: Bool = false) {
        self.app = app; self.city = city; self.diff = diff; self.siege = siege; g = Game(diff, app.meta.kit(city, siege: siege)); super.init()
        tut = firstTut; awake()
        Gfx.preload([Render.mapName(city), "units", "fort", "hero", "camel_walk", "wall", "pot", "stake", "stakes_0", "stakes_1", "stakes_2"]); warm()
        link = CADisplayLink(target: self, selector: #selector(tick)); link!.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60); link!.add(to: .main, forMode: .common)
    }
    func stop() { link?.invalidate(); link = nil; UIApplication.shared.isIdleTimerDisabled = false }
    /// the screen does not go dark while the battle is running
    private func awake() { UIApplication.shared.isIdleTimerDisabled = !paused && overAt == 0 }
    private func warm() { let w = g.wave; if w < g.waves.count { Gfx.preload(Render.sheets(Core.waveInfo(g, w).map { $0.0 })) } }
    func background() { if g.wave > 0 && g.over == nil && !paused { pause(true) } }
    func changed() { objectWillChange.send() }

    @objc private func tick(_ l: CADisplayLink) {
        let now = l.timestamp, dt = last == 0 ? 0 : min(0.1, now - last); last = now
        if !paused && overAt == 0 { acc += dt * Double(speed); while acc >= 1.0 / 60 { Core.update(g, 1.0 / 60); acc -= 1.0 / 60 } }
        if !g.events.isEmpty || !g.shots.isEmpty {
            app.audio.battle(g); render.consume(g)
            if g.events.contains(where: { $0.type == "wave" }) { warm(); app.audio.setTrack("battle"); hud = 0 }
            g.events.removeAll()
        }
        if !paused { render.advance(dt * Double(speed)) }
        if g.over != nil && overAt == 0 { overAt = now; awake(); if tut >= 0 { endTut() }; cancel(); app.audio.setTrack(""); let r = app.meta.finish(g); DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { self.result = r; self.changed() } }
        guide()
        if !(0..<3).contains(tut) && cards == nil && !paused && g.over == nil && Core.canCallWave(g) && !Shots.active {
            let fresh = Core.waveInfo(g, g.wave).map { $0.0 }.filter { !app.meta.data.seen.contains($0) }
            if !fresh.isEmpty { app.meta.see(fresh); info(fresh, Str.t(fresh.count > 1 ? "newEnemies" : "newEnemy")) }
        }
        if toast != nil && now > toastUntil { toast = nil; hud = 0 }
        clock.frame &+= 1
        if now - hud > 0.12 { hud = now; changed() }
    }

    // ---------- the view of the field ----------
    private var k: Double { min(size.width / Render.W, size.height / Render.H) }
    private var offX: Double { (size.width - Render.W * k) / 2 }
    private var offY: Double { (size.height - Render.H * k) / 2 }
    func paint(_ c: GraphicsContext) {
        if size.width == 0 { return }
        var q = c; q.translateBy(x: offX + panX, y: offY + panY); q.scaleBy(x: k * zoom, y: k * zoom); render.draw(q, g, ui, offX / k)
    }
    func cell(_ p: CGPoint) -> (Double, Double) { ((p.x - offX - panX) / (k * zoom) / Render.U, (p.y - offY - panY) / (k * zoom) / Render.U) }
    func view(_ nz: Double, _ fx: Double, _ fy: Double, _ dx: Double, _ dy: Double) {
        let z2 = min(max(nz, 1), 3), nx = fx - offX - (fx - offX - panX) * z2 / zoom + dx, ny = fy - offY - (fy - offY - panY) * z2 / zoom + dy
        zoom = z2; panX = min(max(nx, Render.W * k * (1 - z2)), 0); panY = min(max(ny, Render.H * k * (1 - z2)), 0)
    }
    var zoomed: Bool { zoom > 1.01 }
    private func padAt(_ p: (Double, Double), _ r: Double) -> Pad? {
        g.pads.filter { hypot(p.0 - $0.x, p.1 - $0.y + ($0.unit != nil ? 0.3 : 0)) <= r }.min { hypot(p.0 - $0.x, p.1 - $0.y) < hypot(p.0 - $1.x, p.1 - $1.y) }
    }

    // ---------- touches ----------
    func say(_ s: String) { toast = s; toastUntil = CACurrentMediaTime() + 1.8; app.audio.play("deny"); changed() }
    func cancel() { menu = .none; ui = BUi(); changed() }
    func moving(_ p: CGPoint) { let c = cell(p); ui.mouse = c; if ui.rainOn { Core.moveRain(g, c.0, c.1) } }
    /// the finger went down: only the arrow rain starts at once and follows the finger
    func down(_ p: CGPoint) {
        if paused || g.over != nil { return }
        if ui.mode == "rain" { let c = cell(p); if Core.castRain(g, c.0, c.1) { ui.mode = nil; ui.rainOn = true; changed() } }
        ui.mouse = cell(p)
    }
    func up() { if ui.rainOn { ui.rainOn = false; Core.releaseRain(g); changed() } }
    var aiming: Bool { ui.mode != nil || ui.rainOn }
    func tap(_ p: CGPoint) {
        if paused || g.over != nil { return }
        let c = cell(p)
        if ui.mode == "stakes" { if Core.placeStakes(g, c.0, c.1) { app.meta.useItem("stakes"); ui.mode = nil } else { say(Str.t("pickRoad")) }; changed(); return }
        if ui.mode == "pot" { if Core.throwPot(g, c.0, c.1) { app.meta.useItem("pot"); ui.mode = nil }; changed(); return }
        let pad = padAt(c, 0.65)
        if let t = ui.place { if let q = pad, q.unit == nil { put(q, t); return } }
        if let v = g.caravan, let i = v.offer.indices.first(where: { hypot(c.0 - (v.x - Double($0) * TD.level.caravan.gap), c.1 - v.y + 0.35) <= 0.7 }) {
            let r = v.offer[i]; v.x -= Double(i) * TD.level.caravan.gap
            if Core.takeCaravan(g, r) && r == "stakes" { app.meta.gainItem(r, TD.level.caravan.stakes) }
            changed(); return
        }
        var foe: Enemy?, fd = 9.0
        for e in g.enemies { let d = hypot(c.0 - e.x, c.1 - (e.y - 0.4)); if e.hp > 0 && e.x > -0.2 && d <= 0.6 && d < fd { foe = e; fd = d } }
        if let f = foe, pad == nil || fd < hypot(c.0 - pad!.x, c.1 - pad!.y) { cancel(); g.focus = g.focus == f.id ? nil : f.id; app.audio.play("select"); return }
        cancel()
        guard let q = pad else { return }
        app.audio.play("click"); ui.selected = (q.x, q.y)
        if let u = q.unit { menu = .unit(q); ui.preview = (q.x, q.y, Core.unitStats(g, u.type, u.weapon).range) } else { menu = .free(q) }
        changed()
    }
    func put(_ pad: Pad, _ type: String) { if Core.place(g, pad.i, type) { cancel() } else { say(Str.t("noCoins")) } }
    func swap(_ pad: Pad, _ key: String) { if Core.swap(g, pad.i, key) { cancel() } else { say(Str.t("noCoins")) } }
    func sell(_ pad: Pad) { Core.sell(g, pad.i); cancel() }
    func card(_ t: String) { let was = ui.place; cancel(); app.audio.play("click"); if was != t { ui.place = t; changed() } }
    func drag(_ t: String, _ p: CGPoint) {
        if paused || g.over != nil { return }
        if ui.dragType == nil { cancel(); ui.dragType = t }
        let c = cell(p); ui.mouse = c; ui.dragMoved = true; ui.dragPad = padAt(c, 0.8).flatMap { $0.unit == nil ? $0 : nil }
    }
    func drop() { let t = ui.dragType, p = ui.dragPad; cancel(); if let t = t, let p = p { put(p, t) } }

    // ---------- buttons ----------
    func pause(_ v: Bool) { paused = v; cancel(); awake(); app.audio.setQuiet(v); changed() }
    func faster() { speed = speed % 3 + 1; app.audio.play("tab"); changed() }
    func call() { if Core.callWave(g) { menu = .none; changed() } }
    func mode(_ m: String) {
        if m != "stakes" && g.wave == 0 { return }
        if m == "rain" && g.rainCharge < 1 { return }
        let was = ui.mode; cancel(); if was == m { return }
        if m == "stakes" && g.stakesStock <= 0 || m == "pot" && g.potStock <= 0 { say(Str.t("noStock")); return }
        app.audio.play("click"); ui.mode = m; changed()
    }
    func fence() { cancel(); if !Core.buyFence(g) { say(Str.t("noCoins")) } }
    func info(_ t: [String], _ title: String) { cards = t; cardsTitle = title; pause(true) }
    func closeCards() { cards = nil; pause(false) }
    func askExit(_ v: Bool) { ask = v; pause(v) }
    func restart() {
        g = Game(diff, app.meta.kit(city, siege: siege)); result = nil; overAt = 0; doubled = false; tut = firstTut; ask = false; speed = 1; zoom = 1; panX = 0; panY = 0; acc = 0; warm(); app.audio.setTrack("camp"); pause(false)
    }
    /// leaving a siege ends it, and the beaten waves are paid for
    func quit() { if siege && g.beaten > 0 && g.over == nil { ask = false; pause(false); g.over = "lose" } else { app.leave(next: false) } }
    // ---------- the reward twice for a voluntary video ----------
    private(set) var doubled = false
    func double() {
        guard let r = result, !doubled else { return }
        AdManager.showRewarded { if self.doubled { return }; self.doubled = true; self.app.meta.addCoins(r.coins); self.app.audio.play("coin"); self.changed() }
    }
    // ---------- training in the first battle: one short task at a time, the battle itself does not change ----------
    static let TUT = 7 // 0 first fighter, 1 second one, 2 spikes, 3 start, 4 arrow rain, 5 stronger weapon, 6 fire pot
    private(set) var tut = -1
    private var firstTut: Int { city == 1 && !siege && app.meta.needsTut ? 0 : -1 }
    func endTut() { tut = -1; app.meta.endTut(); changed() }
    /// a fighter that can get a stronger weapon for the coins at hand
    private var forSwap: Pad? {
        g.pads.first { p in
            guard let u = p.unit else { return false }
            return g.weapons[u.type]!.contains { let c = Core.swapCost(u, $0); return c > 0 && g.coins >= c }
        }
    }
    private func done(_ n: Int) -> Bool {
        let units = g.pads.filter { $0.unit != nil }.count
        switch n {
        case 0: return units >= 1
        case 1: return units >= 2 || g.wave > 0 || !g.squads.contains { Core.placeCost(g, $0) <= g.coins }
        case 2: return g.stats.stakes > 0 || g.wave > 0 || g.stakesStock <= 0
        case 3: return g.wave > 0
        case 4: return g.stats.rain > 0
        case 5: return g.stats.swaps > 0 || g.wave >= 4
        default: return g.stats.pot > 0 || g.potStock <= 0
        }
    }
    private func guide() {
        while tut >= 0 && done(tut) { tut += 1; if tut >= BattleCtl.TUT { endTut() } }
        ui.hint = mark
    }
    /// the text of the step, nil while its moment has not come yet
    var lesson: String? {
        if tut < 0 || g.over != nil { return nil }
        if case .none = menu {} else { return nil }
        let m = ui.mode
        switch tut {
        case 2: return Str.t(m == "stakes" ? "tut_2b" : "tut_2")
        case 4: return m == "rain" ? Str.t("tut_4b") : g.rainCharge >= 1 && g.enemies.count >= 3 ? Str.t("tut_4") : nil
        case 5: return forSwap != nil ? Str.t("tut_5") : nil
        case 6: return m == "pot" ? Str.t("tut_6b") : g.enemies.count >= 5 ? Str.t("tut_6") : nil
        default: return Str.t("tut_\(tut)")
        }
    }
    /// the place on the field to point at
    private var mark: (Double, Double)? {
        if lesson == nil { return nil }
        let m = ui.mode
        switch tut {
        case 0: return g.pads.count > 2 ? (g.pads[2].x, g.pads[2].y) : nil
        case 1: return g.pads.first { $0.unit == nil }.map { ($0.x, $0.y) }
        case 2: return m == "stakes" ? (11.5, 4.4) : nil
        case 4, 6:
            if m == nil { return nil }
            let front = g.enemies.filter { $0.x > 0.5 && $0.x < 15 && $0.y > 0.5 && $0.y < 8.5 }.max { $0.d < $1.d }
            return front.map { ($0.x, $0.y) }
        case 5: return forSwap.map { ($0.x, $0.y) }
        default: return nil
        }
    }
    /// the button that blinks now
    func hot(_ name: String) -> Bool {
        if lesson == nil || ui.mode != nil { return false }
        let want = [2: "stakes", 3: "start", 4: "rain", 6: "pot"][tut]
        return want == name && Int(CACurrentMediaTime() * 2.5) % 2 == 0
    }
    /// a tip about a skill stays for six seconds, once in a battle, and does not cover the road any longer
    private var tips = [String: Double]()
    private func tip(_ k: String) -> String? {
        if g.wave > 0, tips[k] == nil { tips[k] = g.time }
        if let t = tips[k], g.time - t > 6 { return nil }
        return Str.t(k)
    }
    /// a tip for a beginner, one at a time
    var hint: String? {
        if g.over != nil || lesson != nil { return nil }
        if ui.mode == "rain" || ui.mode == "pot" { return Str.t("pickPoint") }
        if ui.mode == "stakes" { return Str.t("pickRoad") }
        if ui.place != nil { return Str.t("pickPad") }
        if case .none = menu {} else { return nil }
        if g.stats.built == 0 { return Str.t("coachPlace") }
        if g.stats.swaps == 0 && g.pads.contains(where: { p in p.unit.map { u in g.weapons[u.type]!.contains { let c = Core.swapCost(u, $0); return c > 0 && g.coins >= c } } ?? false }), let t = tip("coachSwap") { return t }
        if g.stats.stakes == 0 && g.wave >= 2 && g.stakesStock > 0, let t = tip("coachStakes") { return t }
        if g.stats.pot == 0 && g.wave >= 3 && g.potStock > 0 && g.enemies.count > 8, let t = tip("coachPot") { return t }
        return nil
    }
    #if DEBUG
    func shot(_ f: (BattleCtl) -> Void) { f(self); changed() }
    func open(_ m: Menu) { menu = m }
    #endif
}

/// Raw touches: tap, drag of the zoomed field, pinch, arrow rain under the finger
private struct Touch: UIViewRepresentable {
    let ctl: BattleCtl
    func makeUIView(context: Context) -> V { let v = V(); v.ctl = ctl; v.isMultipleTouchEnabled = true; v.backgroundColor = .clear; return v }
    func updateUIView(_ v: V, context: Context) { v.ctl = ctl }
    final class V: UIView {
        weak var ctl: BattleCtl?
        private var on = [UITouch](), start = CGPoint.zero, moved = false, pinched = false
        override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) {
            if on.isEmpty { start = t.first!.location(in: self); moved = false; pinched = false; ctl?.down(start) }
            on += t.filter { !on.contains($0) }
        }
        override func touchesMoved(_ t: Set<UITouch>, with e: UIEvent?) {
            guard let c = ctl else { return }
            if on.count >= 2 {
                pinched = true; let a = on[0], b = on[1], p = a.location(in: self), q = b.location(in: self), p0 = a.previousLocation(in: self), q0 = b.previousLocation(in: self)
                let d0 = hypot(p0.x - q0.x, p0.y - q0.y), d1 = hypot(p.x - q.x, p.y - q.y), mx = (p.x + q.x) / 2, my = (p.y + q.y) / 2
                if d0 > 0 { c.pinch(d1 / d0, mx, my, mx - (p0.x + q0.x) / 2, my - (p0.y + q0.y) / 2) }
                return
            }
            guard let a = on.first else { return }
            let p = a.location(in: self), z = a.previousLocation(in: self)
            if hypot(p.x - start.x, p.y - start.y) > 10 { moved = true }
            if c.aiming { c.moving(p) } else if moved && c.zoomed && !pinched { c.view(c.scale, 0, 0, p.x - z.x, p.y - z.y) }
        }
        override func touchesEnded(_ t: Set<UITouch>, with e: UIEvent?) { finish(t, true) }
        override func touchesCancelled(_ t: Set<UITouch>, with e: UIEvent?) { finish(t, false) }
        private func finish(_ t: Set<UITouch>, _ ok: Bool) {
            let p = on.first.map { $0.location(in: self) } ?? start
            on.removeAll { t.contains($0) }
            guard on.isEmpty, let c = ctl else { return }
            let rain = c.raining; c.up()
            if ok && !rain && !pinched && (!moved || c.aiming) { c.tap(c.aiming ? p : start) }
        }
    }
}
extension BattleCtl {
    var scale: Double { zoomValue }
    var raining: Bool { ui.rainOn }
    func pinch(_ f: Double, _ x: Double, _ y: Double, _ dx: Double, _ dy: Double) { view(zoomValue * f, x, y, dx, dy) }
}
private struct Field: View {
    @ObservedObject var clock: Clock; let ctl: BattleCtl
    var body: some View { let f = clock.frame; return Canvas { c, z in _ = f; ctl.size = z; ctl.paint(c) } }
}

struct BattleView: View {
    @ObservedObject var app: App; @ObservedObject var ctl: BattleCtl
    private var g: Game { ctl.g }
    var body: some View {
        ZStack {
            Field(clock: ctl.clock, ctl: ctl).ignoresSafeArea()
            Touch(ctl: ctl).ignoresSafeArea()
            hud
            menu
            windows
        }
    }
    // ---------- numbers and buttons over the field ----------
    private func time(_ s: Double) -> String { let n = max(0, Int(s.rounded(.up))); return "\(n / 60):" + String(format: "%02d", n % 60) }
    private var left: Double? {
        if g.wave == 0 || g.wave >= g.waves.count || g.over != nil { return nil }
        return g.countdown ?? max(0, g.spawns.map { $0.t + ($0.left - 1) * $0.gap }.max() ?? 0) + TD.level.waveCountdown
    }
    private var hud: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                HStack(spacing: 9) {
                    HStack(spacing: 3) { Sym("heart.fill", 14, Gfx.hex("#ff4f45")); Txt("\(Int(g.lives))", 16, .white, .bold) }
                    HStack(spacing: 3) { Coin(s: 15); Txt("\(Int(g.coins))", 16, .white, .bold) }
                    Txt(g.endless ? "\(Str.t("wave")) \(g.wave)" : "\(Str.t("wave")) \(g.wave)/\(g.waves.count)", 14, .white, .bold)
                    if let l = left { HStack(spacing: 2) { Sym("timer", 12, Pal.sand); Txt(time(l), 14, .white, .bold).monospacedDigit() } }
                }.lineLimit(1).fixedSize().padding(.horizontal, 10).frame(height: 36).background(RoundedRectangle(cornerRadius: 9).fill(Gfx.rgba(42, 26, 14, 0.85)).overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Pal.gold, lineWidth: 1.6)))
                Spacer(minLength: 0)
                if Core.canCallWave(g) && !Shots.quiet { wave }
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    Btn("×\(ctl.speed)", size: 16, minH: 36, pad: 2) { ctl.faster() }.frame(width: 44)
                    Btn(.brown, minH: 36, pad: 2, { app.audio.toggleMute(); ctl.changed() }) { Sym(app.audio.muted ? "speaker.slash.fill" : "speaker.wave.2.fill", 14) }.frame(width: 40)
                    Btn(.brown, minH: 36, pad: 2, { ctl.pause(true) }) { Sym("pause.fill", 15) }.frame(width: 40)
                    Btn(.red, minH: 36, pad: 2, { ctl.askExit(true) }) { Sym("xmark", 14) }.frame(width: 40)
                }
            }
            Spacer(minLength: 0)
            if ctl.toast == nil, let t = ctl.lesson { lesson(t) }
            if let t = ctl.toast ?? ctl.hint { Txt(t, 14, ctl.toast != nil ? .white : Pal.sun, .bold).multilineTextAlignment(.center).padding(.horizontal, 14).padding(.vertical, 6).background(Capsule().fill(Color.black.opacity(0.72))).padding(.bottom, 6).allowsHitTesting(false) }
            HStack(alignment: .bottom, spacing: 5) {
                ForEach(g.squads, id: \.self) { squad($0) }
                Spacer(minLength: 0)
                skill(Str.t("rain"), "\(Int(g.rainCharge * 100 + 1e-6))%", "rain", g.rainCharge >= 1 && g.wave > 0)
                skill(Str.t("stakes"), "× \(Int(g.stakesStock))", "stakes", g.stakesStock > 0)
                skill(Str.t("pot"), "× \(Int(g.potStock))", "pot", g.potStock > 0 && g.wave > 0)
                fence
            }
        }.padding(.horizontal, 8).padding(.top, 8).padding(.bottom, 6)
    }
    private func lesson(_ t: String) -> some View {
        HStack(spacing: 10) {
            Txt("\(ctl.tut + 1)/\(BattleCtl.TUT)", 14, Pal.sun, .heavy)
            Txt(t, 15, .white, .bold).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Btn(Str.t("tutSkip"), .flat, size: 11, minH: 30, pad: 8) { ctl.endTut() }.fixedSize()
        }.padding(.horizontal, 12).padding(.vertical, 7).background(RoundedRectangle(cornerRadius: 14).fill(Pal.lapis.opacity(0.95)).overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Pal.gold, lineWidth: 2)))
            .frame(maxWidth: 560).padding(.bottom, 6)
    }
    private var wave: some View {
        VStack(spacing: 3) {
            Btn(ctl.hot("start") ? .on : .red, minH: 36, pad: 12, { ctl.call() }) { Txt(g.wave == 0 ? Str.t("start") : "\(Str.t("next")) +\(Int(Core.earlyBonus(g)))", 14, .white, .bold).lineLimit(1) }.fixedSize()
            HStack(spacing: 3) {
                ForEach(Core.waveInfo(g, g.wave), id: \.0) { t, n in
                    Button { ctl.info([t], Str.t("e_\(t)")) } label: {
                        Enemy2D(type: t, w: 32, h: 32).overlay(alignment: .bottomTrailing) { Txt("×\(n)", 10, .white, .heavy).shadow(color: .black, radius: 1).shadow(color: .black, radius: 1) }.padding(2)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Gfx.rgba(95, 58, 25, 0.85)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Pal.gold.opacity(0.8), lineWidth: 1)))
                    }.buttonStyle(Press())
                }
            }
        }
    }
    private func squad(_ t: String) -> some View {
        let cost = Core.placeCost(g, t), ok = g.coins >= cost
        return VStack(spacing: 0) { Fighter2D(type: t, s: 34); Price(cost, 12, ok: ok) }.frame(width: 50, height: 52).background(Plate(look: ctl.ui.place == t ? .on : .brown)).opacity(ok ? 1 : 0.65).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global).onChanged { v in if hypot(v.translation.width, v.translation.height) > 10 { ctl.drag(t, v.location) } }.onEnded { v in if ctl.ui.dragType != nil { ctl.drop() } else { ctl.card(t) } })
    }
    private func skill(_ name: String, _ info: String, _ mode: String, _ on: Bool) -> some View {
        Btn(ctl.ui.mode == mode || ctl.hot(mode) ? .on : .brown, enabled: on, minH: 46, pad: 4, { ctl.mode(mode) }) { VStack(spacing: 1) { Txt(name, 10.5, Pal.sand, .semibold).lineLimit(2); Txt(info, 13, Pal.sun, .bold) } }.frame(width: 78)
    }
    @ViewBuilder private var fence: some View {
        let next = Core.nextFence(g)
        Btn(.brown, enabled: next.map { g.coins >= $0.cost } ?? false, minH: 46, pad: 4, { ctl.fence() }) {
            VStack(spacing: 1) { Txt(Str.t(g.fence != nil && next != nil ? "fenceUp" : "fence"), 10.5, Pal.sand, .semibold).lineLimit(2); if let n = next { Price(n.cost, 13) } else if let f = g.fence { Txt("\(Int(f.hp.rounded(.up)))/\(Int(f.maxHp))", 12, Pal.sun, .bold) } }
        }.frame(width: 78)
    }

    // ---------- fighters for a free place, weapons for a fighter ----------
    @ViewBuilder private var menu: some View {
        switch ctl.menu {
        case .none: EmptyView()
        case .free(let p): side(p) { ForEach(g.squads, id: \.self) { t in let key = g.def[t]!, c = Core.placeCost(g, t); opt(Str.t(t), Str.weapon(t, key), Str.about(t, key), Fighter2D(type: t, s: 48), c, g.coins >= c, false) { ctl.put(p, t) } } }
        case .unit(let p):
            if let u = p.unit {
                side(p) {
                    ForEach(g.weapons[u.type]!, id: \.self) { key in
                        let c = Core.swapCost(u, key), now = key == u.weapon
                        opt(Str.weapon(u.type, key), now ? Str.t("current") : c == 0 ? Str.t("free") : "", Str.about(u.type, key), weaponPic(u.type, key).frame(width: 48, height: 48), now || c == 0 ? nil : c, now || g.coins >= c, now) { if !now { ctl.swap(p, key) } }
                    }
                    Btn(.flat, minH: 38, { ctl.sell(p) }) { HStack { Txt(Str.t("sell"), 14, .white, .bold); Txt("+", 14, Pal.sun, .bold); Price(Core.sellValue(g, u), 14) } }
                }
            }
        }
    }
    private func side<V: View>(_ p: Pad, @ViewBuilder _ v: () -> V) -> some View {
        VStack(spacing: 6) { v() }.padding(9).frame(width: 292).background(RoundedRectangle(cornerRadius: 14).fill(Pal.panel).overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Pal.gold, lineWidth: 2)))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: p.x < 8 ? .trailing : .leading).padding(.horizontal, 10)
    }
    private func opt<P: View>(_ title: String, _ sub: String, _ about: String, _ pic: P, _ cost: Double?, _ ok: Bool, _ on: Bool, _ f: @escaping () -> Void) -> some View {
        Btn(on ? .on : .brown, minH: 54, pad: 6, f) {
            HStack(spacing: 7) {
                pic
                VStack(alignment: .leading, spacing: 1) { Txt(title, 14, .white, .bold).lineLimit(1); if sub != "" { Txt(sub, 11.5, Pal.sun, .semibold).lineLimit(1) }; Txt(about, 11, Pal.dim).lineLimit(2) }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                if let c = cost { Price(c, 15, ok: ok) }
            }
        }.opacity(ok ? 1 : 0.6)
    }

    // ---------- windows ----------
    @ViewBuilder private var windows: some View {
        if let r = ctl.result { end(r) }
        else if let list = ctl.cards {
            Panel(width: CGFloat(min(list.count, 4)) * 176 + 40) {
                VStack(spacing: 10) {
                    Txt(ctl.cardsTitle, 20, Pal.gold, .heavy)
                    ScrollView(.horizontal, showsIndicators: false) { HStack(alignment: .top, spacing: 8) { ForEach(list, id: \.self) { foe($0) } } }
                    Btn(Str.t("gotIt"), .red, size: 17) { ctl.closeCards() }.frame(width: 200)
                }
            }
        } else if ctl.ask {
            Panel(width: 340) { VStack(spacing: 10) { Txt(Str.t("leaveQ"), 20, Pal.gold, .heavy); Txt(Str.t(ctl.siege ? "leaveSiege" : "leaveInfo"), 14).multilineTextAlignment(.center); Btn(Str.t("resume")) { ctl.askExit(false) }; Btn(Str.t("camp"), .red) { ctl.quit() } } }
        } else if ctl.paused {
            Panel(width: 420) {
                VStack(spacing: 9) {
                    Txt(Str.t("pause"), 22, Pal.gold, .heavy)
                    Volume(name: Str.t("music"), icon: "music.note", v: app.audio.music) { app.audio.set(music: $0); ctl.changed() }
                    Volume(name: Str.t("sounds"), icon: "speaker.wave.2.fill", v: app.audio.sound) { app.audio.set(sound: $0); app.audio.play("hit"); ctl.changed() }
                    Btn(Str.t("resume"), .red, size: 17) { ctl.pause(false) }
                    HStack(spacing: 8) { Btn(Str.t("restart")) { ctl.restart() }; Btn(Str.t("camp")) { ctl.quit() } }
                }
            }
        }
    }
    private func foe(_ t: String) -> some View {
        let b = TD.enemies[t]!
        return VStack(spacing: 4) {
            Enemy2D(type: t, w: 120, h: 84); Txt(Str.t("e_\(t)"), 14, Pal.sun, .bold)
            Txt("\(Str.t("eHp")) \(Int(b.hp)) · \(Str.t("eArmor")) \(Int((b.armor * 100).rounded()))%\n\(Str.t("eSpeed")) \(Str.num(b.speed, 2)) · \(Str.t("eLives")) \(Int(b.lives))", 11)
            Txt(Str.t("t_\(t)"), 11.5, Pal.dim)
        }.multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(8).frame(width: 168).background(Plate(look: .flat))
    }
    @ViewBuilder private func head(_ r: BattleResult, _ win: Bool) -> some View {
        if ctl.siege {
            Title(Str.t("siege"), 24); Txt("\(Str.t("siegeWaves")): \(r.waves)", 20, .white, .heavy)
            if r.kind != "record" { Txt("\(Str.t("best")): \(app.meta.siegeBest)", 13, Pal.dim) }
        } else { Txt(Str.t(win ? "victory" : "defeat"), 26, Pal.gold, .heavy); Txt("\(Str.city(g.n)) · \(Str.t("diff_\(g.diff.id)"))", 14) }
    }
    private func end(_ r: BattleResult) -> some View {
        let win = g.over == "win"
        return Panel(width: 480) {
            VStack(spacing: 8) {
                head(r, win)
                if win { Stars(n: g.stars, size: 28) }
                HStack(spacing: 6) { Txt("+", 18, Pal.sun, .bold); Price(r.coins, 18); Txt(Str.t("toTreasury"), 15) }
                Txt(Str.t("result_\(r.kind)"), 12, Pal.dim)
                if r.coins > 0 && !ctl.doubled && AdManager.canReward { Btn(.on, minH: 42, { ctl.double() }) { HStack(spacing: 8) { Sym("play.rectangle.fill", 16); Txt("×2", 18, .white, .heavy); Txt("+", 16, Pal.sun, .bold); Price(r.coins, 17) } }.frame(width: 230) }
                if ctl.doubled { HStack(spacing: 6) { Sym("checkmark.circle.fill", 15, Pal.sun); Txt("×2  +", 16, Pal.sun, .heavy); Price(r.coins, 16) } }
                if let l = r.gift { Txt(Str.t("giftGot"), 15, Pal.sun, .bold); LootView(app: app, loot: l) }
                HStack(spacing: 8) {
                    if win && g.n < TD.level.levels { Btn(Str.t("toNext"), .red) { app.leave(next: true) } }
                    Btn(Str.t("restart")) { ctl.restart() }; Btn(Str.t("camp")) { app.leave(next: false) }
                }
                if win { Btn(.flat, minH: 34, { app.share(Str.t("shareText").replacingOccurrences(of: "{c}", with: Str.city(g.n)).replacingOccurrences(of: "{s}", with: String(repeating: "⭐️", count: g.stars))) }) { HStack { Sym("square.and.arrow.up", 13); Txt(Str.t("share"), 14, .white, .bold) } }.frame(width: 200) }
            }
        }
    }
}
