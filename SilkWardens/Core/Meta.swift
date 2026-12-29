import Foundation

/// Everything that is kept between battles
struct Save: Codable {
    var coins = 0.0, hero = 0
    var best: [String: Int] = [:], hired: [String: Bool] = [:], level: [String: Int] = [:], skills: [String: [Int]] = [:]
    var owned: [String: [String]] = [:], loadout: [String: [String]] = [:], def: [String: String] = [:], color: [String: Int] = [:]
    var gifts: [Int] = [], seen: [String] = [], stakes = 0.0, pot = 0.0, battles = 0
    // optional: saves made by the earlier builds do not have them
    var siege: Int?, tutDone: Bool?
}
struct LootItem { let type: String, key: String, color: Int; var result = "new", coins = 0.0 }
struct Loot { let tier: Int, items: [LootItem], kind: String, count: Int }
struct BattleResult { let coins: Double, kind: String, gift: Loot?; var waves = 0 }

/// The camp: coins, stars, weapons, skills, chests, supplies (port of Meta.kt)
final class Meta {
    private(set) var data: Save
    var random: () -> Double = { Double.random(in: 0..<1) }
    private let write: (Data) -> Void
    private var T: Training { TD.data.training }

    init(_ saved: Data?, _ write: @escaping (Data) -> Void) {
        self.write = write; data = Meta.fresh()
        if let d = saved, let s = try? JSONDecoder().decode(Save.self, from: d) { data = s }
    }
    private static func free(_ t: String) -> [String] { TD.units[t]!.weapons.filter { $0.price == 0 }.map { $0.id } }
    private static func fresh() -> Save {
        var s = Save()
        for u in TD.data.units {
            let f = free(u.id)
            s.hired[u.id] = u.hire == 0; s.level[u.id] = 0; s.skills[u.id] = TD.trees[u.id]!.map { _ in 0 }
            s.owned[u.id] = f; s.loadout[u.id] = Array(f.prefix(TD.data.loadoutSize)); s.def[u.id] = f[0]
        }
        s.stakes = TD.skill.stakes.start; s.pot = TD.skill.pot.start
        return s
    }
    func save() { if let d = try? JSONEncoder().encode(data) { write(d) } }
    func reset() { let seen = data.battles; data = Meta.fresh(); data.battles = seen; save() }
    private func pay(_ p: Double) -> Bool { if data.coins < p { return false }; data.coins -= p; return true }
    private func round5(_ n: Double) -> Double { jround(n / 5) * 5 }
    func addCoins(_ n: Double) { data.coins += n; save() }
    #if DEBUG
    func demo(_ f: (inout Save) -> Void) { f(&data); save() }
    #endif
    func countBattle() -> Int { data.battles += 1; save(); return data.battles }
    func see(_ t: [String]) { data.seen += t; save() }

    // ---------- cities and rewards ----------
    func stars(_ n: Int, _ d: String) -> Int { data.best["\(n):\(d)"] ?? 0 }
    var totalStars: Int { data.best.values.reduce(0, +) }
    func levelDone(_ n: Int) -> Bool { TD.level.difficulty.contains { stars(n, $0.id) != 0 } }
    func levelOpen(_ n: Int) -> Bool { n == 1 || levelDone(n - 1) }
    var lastOpen: Int { (1...TD.level.levels).last { levelOpen($0) } ?? 1 }
    func isOpen(_ n: Int, _ d: String) -> Bool { let need = TD.diff(d).needs; return levelOpen(n) && (need == "" || stars(n, need) > 0) }
    func value(_ n: Int, _ d: String, _ count: Int) -> Double { count == 0 ? 0 : jround(TD.data.reward.table[d]![count - 1] * TD.data.reward.factorTable[n - 1]) }
    /// the most a win gives here now: with 3 stars, or for a repeat when they are already there
    func offer(_ n: Int, _ d: String) -> Double { let old = stars(n, d); return old >= 3 ? jround(value(n, d, 3) * TD.data.reward.repeat[d]!) : value(n, d, 3) - value(n, d, old) }

    // ---------- siege ----------
    /// the siege always goes on one map (Samarkand), so that records can be compared
    static let SIEGE_CITY = 6, SIEGE_AFTER = 3
    var siegeOpen: Bool { levelDone(Meta.SIEGE_AFTER) }
    var siegeBest: Int { data.siege ?? 0 }
    func siegeReward(_ waves: Int) -> Double { var s = 0.0; for i in 0..<max(0, waves) { s += 40 + 14 * Double(i + 1) }; return round5(s) }
    private func finishSiege(_ g: Game) -> BattleResult {
        let w = g.beaten, coins = siegeReward(w), record = w > siegeBest
        if record { data.siege = w }
        data.coins += coins; save()
        return BattleResult(coins: coins, kind: record ? "record" : "siege", gift: nil, waves: w)
    }
    func endTut() { data.tutDone = true; save() }
    var needsTut: Bool { data.tutDone != true && totalStars == 0 }

    func finish(_ g: Game) -> BattleResult {
        if g.endless { return finishSiege(g) }
        let d = g.diff.id, old = stars(g.n, d), got = g.over == "win" ? g.stars : 0
        var coins = 0.0, kind = "lose"
        if got != 0 {
            if got > old { coins = value(g.n, d, got) - value(g.n, d, old); kind = old != 0 ? "better" : "first"; data.best["\(g.n):\(d)"] = got }
            else { coins = jround(value(g.n, d, got) * TD.data.reward.repeat[d]!); kind = "repeat" }
        }
        data.coins += coins
        var gift: Loot?
        if got != 0, let t = giftTier(g.n) { data.gifts.append(g.n); gift = openCrate(t) }
        save()
        return BattleResult(coins: coins, kind: kind, gift: gift)
    }

    // ---------- hire and training ----------
    func isHired(_ t: String) -> Bool { data.hired[t] == true }
    var squads: [String] { TD.types.filter(isHired) }
    @discardableResult func hire(_ t: String) -> Bool { if isHired(t) || !pay(TD.units[t]!.hire) { return false }; data.hired[t] = true; save(); return true }
    func spent(_ t: String) -> Int { data.skills[t]!.reduce(0, +) }
    func lvl(_ t: String) -> Int { data.level[t] ?? 0 }
    /// 0 = a free step is left after a reset, nil = the squad is fully trained
    func skillPrice(_ t: String) -> Double? { spent(t) < lvl(t) ? 0 : lvl(t) < T.cap ? T.costs[lvl(t)] : nil }
    func skillOpen(_ t: String, _ i: Int) -> Bool { i % 3 == 0 || data.skills[t]![i - 1] >= T.need }
    @discardableResult func learn(_ t: String, _ i: Int) -> Bool {
        guard isHired(t), skillOpen(t, i), data.skills[t]![i] < T.steps, let c = skillPrice(t), pay(c) else { return false }
        if spent(t) >= lvl(t) { data.level[t] = lvl(t) + 1 }
        data.skills[t]![i] += 1; save(); return true
    }
    func resetSkills(_ t: String) { data.skills[t] = data.skills[t]!.map { _ in 0 }; save() }
    var heroCost: Double? { let c = TD.data.heroTraining.costs; return data.hero < c.count ? c[data.hero] : nil }
    @discardableResult func trainHero() -> Bool { guard let c = heroCost, pay(c) else { return false }; data.hero += 1; save(); return true }

    /// something in training can be bought right now (the red dot in the camp)
    var canTrain: Bool {
        if let h = heroCost, h <= data.coins { return true }
        return TD.types.contains { t in
            if !isHired(t) { return TD.units[t]!.hire <= data.coins }
            guard let p = skillPrice(t), p <= data.coins else { return false }
            return data.skills[t]!.indices.contains { skillOpen(t, $0) && data.skills[t]![$0] < T.steps }
        }
    }

    // ---------- weapons ----------
    func usable(_ t: String, _ k: String) -> Bool { Double(lvl(t)) >= TD.weapon(t, k).level }
    func owns(_ t: String, _ k: String) -> Bool { data.owned[t]!.contains(k) }
    func inKit(_ t: String, _ k: String) -> Bool { data.loadout[t]!.contains(k) }
    @discardableResult func toggleWeapon(_ t: String, _ k: String) -> Bool {
        if !isHired(t) || !owns(t, k) { return false }
        if let i = data.loadout[t]!.firstIndex(of: k) {
            if data.loadout[t]!.count < 2 { return false }
            data.loadout[t]!.remove(at: i); if data.def[t] == k { data.def[t] = data.loadout[t]![0] }
        } else if usable(t, k) && data.loadout[t]!.count < TD.data.loadoutSize { data.loadout[t]!.append(k) } else { return false }
        save(); return true
    }
    @discardableResult func setDefault(_ t: String, _ k: String) -> Bool { if !inKit(t, k) { return false }; data.def[t] = k; save(); return true }
    func colorOf(_ t: String, _ k: String) -> Int { data.color[t + ":" + k] ?? 0 }
    func upCost(_ t: String, _ k: String) -> Double? {
        let c = TD.data.colors, i = colorOf(t, k)
        return i < c.cost.count ? round5(max(c.min, TD.weapon(t, k).price * c.base)) * c.cost[i] : nil
    }
    @discardableResult func upgrade(_ t: String, _ k: String) -> Bool {
        guard isHired(t), owns(t, k), let c = upCost(t, k), pay(c) else { return false }
        data.color[t + ":" + k] = colorOf(t, k) + 1; save(); return true
    }
    func sellPrice(_ t: String, _ k: String, _ color: Int? = nil) -> Double { let c = TD.data.colors.sell; return round5(max(c.min, TD.weapon(t, k).price * c.share) * c.mult[color ?? colorOf(t, k)]) }
    @discardableResult func sellWeapon(_ t: String, _ k: String) -> Bool {
        if !owns(t, k) || TD.weapon(t, k).price == 0 { return false }
        data.coins += sellPrice(t, k); data.owned[t]!.removeAll { $0 == k }; data.color[t + ":" + k] = nil
        data.loadout[t]!.removeAll { $0 == k }
        if data.loadout[t]!.isEmpty { data.loadout[t] = [Meta.free(t)[0]] }
        if !data.loadout[t]!.contains(data.def[t]!) { data.def[t] = data.loadout[t]![0] }
        save(); return true
    }
    func stats(_ t: String, _ k: String) -> Stats { Core.unitStats(t, k, skills: data.skills, rank: data.level, color: data.color) }

    // ---------- chests ----------
    private func roll<A>(_ list: [A], _ w: (A) -> Double) -> A {
        var sum = 0.0; for x in list { sum += w(x) }
        var r = random() * sum
        for x in list { r -= w(x); if r < 0 { return x } }
        return list.last!
    }
    func giftTier(_ n: Int) -> Int? { let f = TD.data.crates.free; return n % f.every != 0 || data.gifts.contains(n) ? nil : n <= f.smallUntil ? 0 : 1 }
    private func gain(_ t: String, _ k: String, _ color: Int) -> LootItem {
        var it = LootItem(type: t, key: k, color: color); let id = t + ":" + k
        if !owns(t, k) {
            data.owned[t]!.append(k); if color != 0 { data.color[id] = color }
            if usable(t, k) && data.loadout[t]!.count < TD.data.loadoutSize { data.loadout[t]!.append(k) }
        } else if color > colorOf(t, k) { data.color[id] = color; it.result = "better" }
        else { it.result = "coins"; it.coins = sellPrice(t, k, color); data.coins += it.coins }
        return it
    }
    func openCrate(_ tier: Int) -> Loot {
        let c = TD.data.crates, box = c.tiers[tier]; var items = [LootItem]()
        let pool = squads.flatMap { t in TD.units[t]!.weapons.enumerated().filter { $0.element.price != 0 }.map { (t, $0.element.id, $0.offset) } }
        for n in 0..<box.items {
            let fresh = pool.filter { !owns($0.0, $0.1) }
            let w = roll(n == 0 && !fresh.isEmpty ? fresh : pool) { box.weights[$0.2 - 2] }
            items.append(gain(w.0, w.1, roll([0, 1, 2]) { box.colors[$0] }))
        }
        let kind = random() < 0.5 ? "stakes" : "pot", ab = c.supplies[kind]!
        let count = Int(ab[0] + (random() * (ab[1] - ab[0] + 1)).rounded(.down))
        gainItem(kind, Double(count))
        return Loot(tier: tier, items: items, kind: kind, count: count)
    }
    func cratePrice(_ tier: Int) -> Double {
        let c = TD.data.crates, n = Double(data.owned.values.reduce(0) { $0 + $1.count })
        return jround(c.tiers[tier].price * (1 + max(0, n - c.growFrom) / c.growStep) / 500) * 500
    }
    func buyCrate(_ tier: Int) -> Loot? { pay(cratePrice(tier)) ? openCrate(tier) : nil }

    // ---------- supplies ----------
    func stock(_ kind: String) -> Int { Int(kind == "stakes" ? data.stakes : data.pot) }
    func itemPrice(_ kind: String) -> Double { kind == "stakes" ? TD.skill.stakes.tiers[0].price : TD.skill.pot.tiers[0].price }
    @discardableResult func buyItem(_ kind: String) -> Bool { if !pay(itemPrice(kind)) { return false }; gainItem(kind, 1); return true }
    func useItem(_ kind: String) { gainItem(kind, -1) }
    func gainItem(_ kind: String, _ n: Double) { if kind == "stakes" { data.stakes = max(0, data.stakes + n) } else { data.pot = max(0, data.pot + n) }; save() }

    func kit(_ n: Int, siege: Bool = false) -> Kit {
        Kit(n: n, squads: squads, skills: data.skills, rank: data.level, hero: data.hero, color: data.color, stakes: data.stakes, pot: data.pot, weapons: data.loadout, def: data.def, siege: siege)
    }
}
