import SwiftUI

/// Opens a chosen screen for the pictures made by the GitHub build: launch with "-shot battle_ru". Debug builds only.
enum Shots {
    #if DEBUG
    private static let name = UserDefaults.standard.string(forKey: "shot")
    #else
    private static let name: String? = nil
    #endif
    static var active: Bool { name != nil }
    private static var key: String { String(name?.split(separator: "_").first ?? "") }
    static var tab: Int { ["arsenal": 1, "weapon": 1, "chests": 2, "train": 4, "items": 3][key] ?? 0 }
    static var unit: String { key == "train" ? "crossbow" : "archer" }
    static var weapon: String? { key == "weapon" ? "fire" : nil }
    static var settings: Bool { key == "settings" }
    static var quiet: Bool { false }
    static func run(_ app: App) {
        #if DEBUG
        guard let s = name else { return }
        let x = s.split(separator: "_").map(String.init); if x.count < 2 { return }
        app.audio.set(music: 0, sound: 0); app.setLang(x[1])
        let m = app.meta
        if x[0] == "start" || ["first", "tutor", "tutrain"].contains(x[0]) { m.reset() } else {
            // a camp in the middle of the campaign
            m.reset(); m.addCoins(400000); for t in TD.types { m.hire(t); for i in 0..<14 { m.learn(t, [0, 3, 0, 3, 0, 3, 1, 4, 1, 4, 1, 4, 2, 5][i]) } }
            for i in 0..<16 { _ = m.buyCrate(i % 3) }
            for n in 1...12 { m.demoWin(n, "normal", n % 4 == 0 ? 2 : 3); if n < 7 { m.demoWin(n, "hard", 2) } }
            for t in TD.types { let k = TD.units[t]!.weapons[t == "archer" ? 5 : 4].id; m.demoWeapon(t, k); m.demoWeapon(t, TD.units[t]!.weapons[2].id) }
            m.addCoins(24680 - m.data.coins)
        }
        func fight(_ n: Int, _ d: String, _ sec: Int, _ place: [(Int, String, Int)], boss: Bool = false, siege: Bool = false, _ then: @escaping (BattleCtl) -> Void = { _ in }) {
            app.city = n; app.diff = d; if siege { app.playSiege() } else { app.play() }
            guard let b = app.battle else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                let g = b.g; g.coins += 5000
                for (i, t, w) in place { Core.place(g, i, t); let ws = g.weapons[t]!; Core.swap(g, i, ws[min(w, ws.count - 1)]) }
                Core.buyFence(g); Core.buyFence(g); g.coins = 236
                g.stats.stakes = 1; g.stats.swaps = 1; g.stats.pot = 1; g.stakesStock = 24; g.potStock = 5
                for i in 0..<(sec * 60) {
                    if i % 900 == 0 { Core.callWave(g) }
                    Core.update(g, 1.0 / 60); g.events.removeAll(); g.lives = 20
                    if boss && g.enemies.contains(where: { $0.def.boss && $0.x > 3 && $0.x < 11 && $0.y > 1.5 && $0.y < 6 }) { break }
                }
                b.shot(then)
            }
        }
        let squad = [(0, "archer", 2), (1, "catapult", 1), (2, "archer", 2), (3, "crossbow", 2), (4, "flamer", 1), (5, "archer", 1), (6, "crossbow", 1)]
        app.show(.camp)
        switch x[0] {
        case "start", "camp": app.city = x[0] == "camp" ? 6 : 1; app.changed()
        case "battle": fight(6, "normal", 34, squad)
        case "battle2": fight(12, "normal", 47, squad) { b in let g = b.g; if let e = g.enemies.first(where: { $0.x > 3 }) { Core.throwPot(g, e.x, e.y); Core.castRain(g, e.x + 1, e.y); Core.releaseRain(g) } }
        case "boss": fight(24, "normal", 400, squad, boss: true)
        case "boss2": fight(17, "normal", 400, squad, boss: true)
        case "battle3": fight(9, "normal", 40, squad)
        case "menu": fight(6, "normal", 12, Array(squad.prefix(5))) { b in b.open(.free(b.g.pads[6])) }
        case "swap": fight(6, "normal", 12, squad) { b in b.open(.unit(b.g.pads[0])) }
        case "enemy": app.city = 7; app.play(); DispatchQueue.main.asyncAfter(deadline: .now() + 2) { app.battle?.info(["shield", "iron", "horsearcher", "chariot"], Str.t("newEnemies")) }
        case "siege": fight(6, "normal", 400, squad + [(7, "flamer", 1), (8, "archer", 2), (9, "catapult", 1)], boss: true, siege: true)
        case "siegeend": fight(6, "normal", 60, squad, siege: true) { $0.quit() }
        case "first", "tutor", "tutrain":
            app.city = 1; app.play()
            if x[0] != "first" { DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                guard let g = app.battle?.g else { return }
                Core.place(g, 2, "archer"); g.coins += 200; Core.place(g, 1, "archer")
                if x[0] == "tutrain" { g.stats.stakes = 1; Core.callWave(g); for _ in 0..<700 { Core.update(g, 1.0 / 60) }; g.rainCharge = 1 }
            } }
        case "win": fight(1, "easy", 5, squad) { b in let g = b.g; g.lives = 20; g.wave = g.waves.count; g.spawns = []; g.enemies = [] }
        case "pause": fight(2, "normal", 20, squad) { $0.pause(true) }
        case "zoom": fight(6, "normal", 34, squad) { $0.view(1.9, 700, 220, 0, 0) }
        default: break
        }
        #endif
    }
}
#if DEBUG
extension Meta {
    func demoWin(_ n: Int, _ d: String, _ s: Int) { demo { $0.best["\(n):\(d)"] = s } }
    func demoWeapon(_ t: String, _ k: String) { demo { v in if !v.owned[t]!.contains(k) { v.owned[t]!.append(k) }; if !v.loadout[t]!.contains(k) { if v.loadout[t]!.count > 2 { v.loadout[t]!.removeFirst() }; v.loadout[t]!.append(k) }; if !v.loadout[t]!.contains(v.def[t]!) { v.def[t] = v.loadout[t]![0] } } }
}
#endif
