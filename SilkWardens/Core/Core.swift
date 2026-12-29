import Foundation

/// Battle logic without a screen: a line-by-line port of Core.kt (the balance was fitted with this logic).
struct Pt { var x, y, dx, dy: Double }
final class RoadPath {
    let pts: [(Double, Double)], len: [Double], start: Double, total: Double
    init(_ p: [(Double, Double)], _ l: [Double], _ s: Double) { pts = p; len = l; start = s; total = l.last! }
}
/// Weapon numbers with training, colour and level applied
struct Stats {
    var cost = 0.0, damage = 0.0, rate = 0.0, range = 0.0, pierce = 0.0, burn = 0.0, burnTime = 0.0, multi = 0.0, slow = 0.0, slowTime = 0.0, hold = 0.0, through = 0.0, big = 0.0, width = 0.0
    var zoneDps = 0.0, splash = 0.0, zoneTime = 0.0, zoneSlow = 0.0, shred = 0.0, shredTime = 0.0, siege = 0.0, stun = 0.0, poison = false, quick = false
    var crit = 0.0, doubleEvery = 0.0, fastK = 0.0, reach = 0.0, siegeK = 0.0, throughEvery = 0.0, holdSix = 0.0, hitSlow = 0.0, edge = 0.0
    init() {}
    init(_ w: Weapon) {
        cost = w.cost; damage = w.damage; rate = w.rate; range = w.range; pierce = w.pierce; burn = w.burn; burnTime = w.burnTime; multi = w.multi; slow = w.slow; slowTime = w.slowTime; hold = w.hold
        through = w.through; big = w.big; width = w.width; zoneDps = w.zoneDps; splash = w.splash; zoneTime = w.zoneTime; zoneSlow = w.zoneSlow; shred = w.shred; shredTime = w.shredTime
        siege = w.siege; stun = w.stun; poison = w.poison; quick = w.quick
    }
}
final class Unit {
    let type: String; var weapon: String; var cd = 0.2, spent: Double, paid: Double, n = 0, anim = 0.0, face = 1.0
    var cache: Stats?
    init(_ t: String, _ w: String, _ s: Double, _ p: Double) { type = t; weapon = w; spent = s; paid = p }
}
final class Pad { let i: Int, x: Double, y: Double; var unit: Unit?; init(_ i: Int, _ x: Double, _ y: Double) { self.i = i; self.x = x; self.y = y } }
final class Enemy {
    let id: Int, path: Int, wave: Int, mult: Double, ox: Double, oy: Double
    var def: EnemyDef, hp: Double, maxHp: Double, coins: Double, d: Double, x: Double, y: Double, face: Double, walk: Double
    var flash = 0.0, cd = 0.0, attack = 0.0, scd = 1.0, burn = 0.0, burnLeft = 0.0, burnSrc = "", poison = false, slowK = 0.0, slowLeft = 0.0, holdLeft = 0.0, holdImmune = 0.0
    var shred = 0.0, shredLeft = 0.0, haste = 0.0, guardK = 0.0, broken = 0.0, work = 0.0, hooks = 0.0, atFence = false, unloaded = false, rope: (Double, Double)?
    init(id: Int, path: Int, wave: Int, mult: Double, ox: Double, oy: Double, def: EnemyDef, hp: Double, d: Double, p: Pt) {
        self.id = id; self.path = path; self.wave = wave; self.mult = mult; self.ox = ox; self.oy = oy; self.def = def; self.hp = hp; maxHp = hp; coins = def.coins; self.d = d
        x = p.x + ox; y = p.y + oy; face = p.dx < 0 ? -1 : 1; walk = Double(id % 7)
    }
}
final class Shot {
    let arrow: Bool, source: String, look: String?; var st: Stats
    var x, y: Double, px = 0.0, py = 0.0, target: Enemy?, speed = 11.0, from: (Double, Double)?, done = false
    var x0 = 0.0, y0 = 0.0, tx = 0.0, ty = 0.0, t = 0.0, T = 0.8, heard = false
    init(arrow: Bool, _ source: String, _ look: String?, _ x: Double, _ y: Double, _ st: Stats) { self.arrow = arrow; self.source = source; self.look = look; self.x = x; self.y = y; px = x; py = y; self.st = st }
}
final class Rain { var x, y: Double, left: Double, t = 0.25, follow = true, fired = 0.0; let charge: Double; init(_ x: Double, _ y: Double, _ l: Double, _ c: Double) { self.x = x; self.y = y; left = l; charge = c } }
final class Stake { let x, y: Double; var left: Double, hit = Set<Int>(); init(_ x: Double, _ y: Double, _ l: Double) { self.x = x; self.y = y; left = l } }
final class Pot { let x, y: Double; var t = 0.0, done = false; init(_ x: Double, _ y: Double) { self.x = x; self.y = y } }
final class Zone { let x, y, r, dps, slow: Double, source: String; var t: Double; init(_ x: Double, _ y: Double, _ r: Double, _ t: Double, _ d: Double, _ s: Double, _ src: String) { self.x = x; self.y = y; self.r = r; self.t = t; dps = d; slow = s; source = src } }
final class Caravan { var t = 0.0, x: Double, y: Double; let offer: [String]; init(_ x: Double, _ y: Double, _ o: [String]) { self.x = x; self.y = y; offer = o } }
final class Fence { let lvl: Int; var hp: Double, hit = 0.0; let maxHp: Double; init(_ l: Int, _ h: Double) { lvl = l; hp = h; maxHp = h } }
struct Spawn { let type: String; var left: Double; let gap: Double; var t: Double; let mult: Double, wave: Int, side: Int }
struct HeroState { var x, y: Double, cd = 0.3, anim = 0.0, face = -1.0, stun = 0.0, calm = 0.0 }
struct Ev { var type: String, x = 0.0, y = 0.0, tx = 0.0, ty = 0.0, r = 0.0, n = 0.0, w = 0.0, face = 1.0, enemy = "", look = "", text = "", coins = 0.0 }

/// What the squads take into battle
struct Kit {
    var n = 1, squads: [String] = TD.types, skills: [String: [Int]] = [:], rank: [String: Int] = [:], hero = 0, color: [String: Int] = [:]
    var stakes = TD.skill.stakes.start, pot = TD.skill.pot.start, weapons: [String: [String]] = [:], def: [String: String] = [:], siege = false
}
struct BattleStats { var built = 0, swaps = 0, stakes = 0, pot = 0, rain = 0, kills = 0, early = 0, fenceBought = 0, damage: [String: Double] = [:], leaks: [Int] = [], dropCoins = 0.0 }

final class Game {
    let paths: [RoadPath], weapons: [String: [String]], def: [String: String], squads: [String], n: Int, diff: Level.Diff, coinK: Double
    private(set) var waves: [Wave]; let endless: Bool, skills: [String: [Int]], heroLvl: Int, color: [String: Int], rank: [String: Int], pads: [Pad], fenceD: Double
    var coins: Double, lives: Double, stakesStock: Double, potStock: Double, hero: HeroState
    var flip = 0, time = 0.0, wave = 0, countdown: Double?, spawns: [Spawn] = [], over: String?, stars = 0
    var enemies: [Enemy] = [], shots: [Shot] = [], rains: [Rain] = [], stakes: [Stake] = [], pots: [Pot] = [], zones: [Zone] = [], caravan: Caravan?, caravanIn: Double?
    var events: [Ev] = [], nextId = 1, fence: Fence?, rainCharge = 1.0, focus: Int?, stats = BattleStats()
    var random: () -> Double = { Double.random(in: 0..<1) }
    var path: RoadPath { paths[0] }
    /// waves fully beaten (for the siege reward)
    var beaten: Int { wave > 0 && spawns.isEmpty && enemies.isEmpty ? wave : max(0, wave - 1) }
    /// the siege never runs out of waves
    func grow() { waves.append(Core.siegeWave(waves.count)) }

    init(_ diffId: String, _ kit: Kit) {
        let level = TD.level
        diff = TD.diff(diffId); n = max(1, min(level.levels, kit.n))
        let route = level.routes[level.routeByCity[n - 1]]
        paths = Core.buildPaths(route)
        var ws = [String: [String]](), df = [String: String]()
        for u in TD.data.units {
            let list = kit.weapons[u.id] ?? Array(u.weapons.map { $0.id }.prefix(TD.data.loadoutSize))
            let sorted = list.enumerated().sorted { let a = TD.weapon(u.id, $0.element).cost, b = TD.weapon(u.id, $1.element).cost; return a == b ? $0.offset < $1.offset : a < b }.map { $0.element }
            ws[u.id] = sorted
            if let d = kit.def[u.id], list.contains(d) { df[u.id] = d } else { df[u.id] = sorted[0] }
        }
        weapons = ws; def = df; stakesStock = kit.stakes; potStock = kit.pot; squads = kit.squads
        let pn = n - 1 < level.padsByCity.count && level.padsByCity[n - 1] != 0 ? level.padsByCity[n - 1] : 11
        pads = route.pads.prefix(kit.siege ? Core.SIEGE_PADS : pn).enumerated().map { Pad($0.offset, $0.element[0], $0.element[1]) }
        endless = kit.siege
        coins = kit.siege ? Core.SIEGE_COINS : level.startCoins.base + level.startCoins.step * (Double(n) / level.startCoins.every).rounded(.down)
        coinK = kit.siege ? 1 : 1 + level.killGrow * Double(n - 1); lives = level.lives
        waves = kit.siege ? (0..<5).map { Core.siegeWave($0) } : Core.levelWaves(n, diff.extra); skills = kit.skills; heroLvl = kit.hero; color = kit.color; rank = kit.rank
        hero = HeroState(x: level.castle.hero[0], y: level.castle.hero[1])
        fenceD = Core.roadDistance(paths[0], level.fence.at[0], level.fence.at[1])
    }
}

enum Core {
    static func buildPath(_ road: [[Double]], _ off: Double = 0) -> RoadPath {
        let R = 0.6
        var pts = [(road[0][0], road[0][1])]
        for i in 1..<(road.count - 1) {
            let px = road[i - 1][0], py = road[i - 1][1], x = road[i][0], y = road[i][1], nx = road[i + 1][0], ny = road[i + 1][1]
            let a = hypot(px - x, py - y), b = hypot(nx - x, ny - y), r = min(R, min(a / 2, b / 2))
            let p0x = x + (px - x) / a * r, p0y = y + (py - y) / a * r, p1x = x + (nx - x) / b * r, p1y = y + (ny - y) / b * r
            for k in 0...8 {
                let t = Double(k) / 8, u = 1 - t
                let qx: Double = u * u * p0x + 2 * u * t * x + t * t * p1x
                let qy: Double = u * u * p0y + 2 * u * t * y + t * t * p1y
                pts.append((qx, qy))
            }
        }
        pts.append((road.last![0], road.last![1]))
        var len = [off]
        for i in 1..<pts.count { len.append(len[i - 1] + dist(pts[i - 1].0, pts[i - 1].1, pts[i].0, pts[i].1)) }
        return RoadPath(pts, len, off)
    }
    static func pointAt(_ path: RoadPath, _ d0: Double) -> Pt {
        let len = path.len, d = max(path.start, min(path.total, d0))
        var i = 1
        while i < len.count - 1 && len[i] < d { i += 1 }
        let dl = len[i] - len[i - 1], t = (d - len[i - 1]) / (dl == 0 ? 1 : dl), a = path.pts[i - 1], b = path.pts[i]
        return Pt(x: a.0 + (b.0 - a.0) * t, y: a.1 + (b.1 - a.1) * t, dx: b.0 - a.0, dy: b.1 - a.1)
    }
    static func nearestRoad(_ path: RoadPath, _ x: Double, _ y: Double) -> (d: Double, x: Double, y: Double) {
        var best = (d: Double.infinity, x: 0.0, y: 0.0)
        for i in 1..<path.pts.count {
            let a = path.pts[i - 1], b = path.pts[i], vx = b.0 - a.0, vy = b.1 - a.1, vv = vx * vx + vy * vy
            let t = max(0, min(1, ((x - a.0) * vx + (y - a.1) * vy) / (vv == 0 ? 1 : vv)))
            let px = a.0 + vx * t, py = a.1 + vy * t, d = dist(x, y, px, py)
            if d < best.d { best = (d, px, py) }
        }
        return best
    }
    static func buildPaths(_ route: Level.Route) -> [RoadPath] {
        let plain = route.roads.map { buildPath($0) }, m = plain.map { $0.total }.max()!
        return route.roads.enumerated().map { buildPath($0.element, m - plain[$0.offset].total) }
    }
    static func nearestAny(_ g: Game, _ x: Double, _ y: Double) -> (d: Double, x: Double, y: Double) {
        var best = nearestRoad(g.paths[0], x, y)
        for p in g.paths.dropFirst() { let r = nearestRoad(p, x, y); if r.d < best.d { best = r } }
        return best
    }
    static func waveSide(_ g: Game, _ w: Int) -> Int { g.paths.count < 2 ? 0 : w >= g.waves.count - 2 ? -1 : w < 2 ? 0 : (w + 1) % 2 }
    static func roadDistance(_ path: RoadPath, _ x: Double, _ y: Double) -> Double {
        var best = 0.0, bd = Double.infinity, d = 0.0
        while d <= path.total { let p = pointAt(path, d), r = dist(x, y, p.x, p.y); if r < bd { bd = r; best = d }; d += 0.02 }
        return best
    }

    // ---------- fence ----------
    static func nextFence(_ g: Game) -> Level.FenceLvl? { let l = TD.level.fence.levels, i = g.fence.map { $0.lvl + 1 } ?? 0; return i < l.count ? l[i] : nil }
    @discardableResult static func buyFence(_ g: Game) -> Bool {
        guard g.over == nil, let next = nextFence(g), g.coins >= next.cost else { return false }
        g.coins -= next.cost; g.stats.fenceBought += 1
        g.fence = Fence(g.fence.map { $0.lvl + 1 } ?? 0, next.hp)
        g.events.append(Ev(type: "build", x: TD.level.fence.at[0], y: TD.level.fence.at[1]))
        return true
    }

    // ---------- waves ----------
    static func cityHp(_ n: Int) -> Double {
        let p = TD.level.hpCurve, x = Double(n)
        if x <= p[0][0] { return p[0][1] }
        for i in 1..<p.count where x <= p[i][0] { return p[i - 1][1] + (p[i][1] - p[i - 1][1]) * (x - p[i - 1][0]) / (p[i][0] - p[i - 1][0]) }
        return p.last![1]
    }
    static func levelWaves(_ n: Int, _ extra: Bool) -> [Wave] {
        let L = TD.level, hp = cityHp(n), T = L.waves + (extra ? L.extraWaves : []), W = L.waveBase + n / L.waveEvery + (extra ? L.expertWaves : 0)
        func allowed(_ t0: String) -> String { var t = t0; while (L.unlock[t] ?? 0) > Double(n) { t = L.instead[t]! }; return t }
        let r0 = L.sizeRamp[0], r1 = L.sizeRamp[1]
        func weight(_ j: Int) -> Double { r0 + (r1 - r0) * (W > 1 ? Double(j) / Double(W - 1) : 0) }
        var sum = 0.0; for j in 0..<W { sum += weight(j) }
        let raw = (0..<W).map { L.waveSize * Double(W) * weight($0) / sum }
        var sizes = raw.map { Int($0.rounded(.down)) }
        let rest = Int(L.waveSize * Double(W)) - sizes.reduce(0, +)
        let part: [Double] = raw.map { (v: Double) -> Double in v - v.rounded(.down) }
        let order: [Int] = Array(0..<part.count).sorted { (a: Int, b: Int) -> Bool in part[a] == part[b] ? a < b : part[a] > part[b] }
        for o in order.prefix(rest) { sizes[o] += 1 }
        return sizes.enumerated().map { j, size in
            let x = W > 1 ? Double(j) / Double(W - 1) * Double(T.count - 1) : 0, i0 = Int(x.rounded(.down)), i1 = min(i0 + 1, T.count - 1), f = x - Double(i0)
            let tpl = f < 0.5 ? T[i0] : T[i1], base = tpl.groups.reduce(0) { $0 + $1.n }
            var counts = tpl.groups.map { max(1, Int(jround($0.n * Double(size) / base))) }
            let big = counts.firstIndex(of: counts.max()!)!
            counts[big] = max(1, counts[big] + size - counts.reduce(0, +))
            return Wave(hp: (T[i0].hp + (T[i1].hp - T[i0].hp) * f) * hp, groups: tpl.groups.enumerated().map { Group(type: allowed($0.element.type), n: Double(counts[$0.offset]), gap: $0.element.gap, t: $0.element.t) })
        }
    }

    // ---------- weapons ----------
    static func colorBonus(_ type: String, _ weapon: String, _ color: Int) -> Double {
        let ws = TD.units[type]!.weapons, c = TD.data.colors, i = Double(max(0, ws.firstIndex { $0.id == weapon }! - 1))
        return (c.bonus.first + (c.bonus.last - c.bonus.first) * i / Double(ws.count - 2)) * c.share[color]
    }
    private static func r1(_ v: Double) -> Double { jround(v * 10) / 10 }
    private static func r2(_ v: Double) -> Double { jround(v * 100) / 100 }

    static func unitStats(_ type: String, _ weapon: String, skills: [String: [Int]], rank: [String: Int], color: [String: Int]) -> Stats {
        let w = TD.weapon(type, weapon), t = TD.data.training, v = t.gain, tree = TD.trees[type]!, have = skills[type] ?? []
        func n(_ name: String) -> Double { if let i = tree.firstIndex(of: name), i < have.count { return Double(have[i]) }; return 0 }
        func g(_ k: String) -> Double { v[k]! }
        let k = (1 + t.levelDamage * Double(rank[type] ?? 0)) * (1 + colorBonus(type, weapon, color[type + ":" + weapon] ?? 0))
        var s = Stats(w)
        s.cost = TD.units[type]!.cost + w.cost
        s.damage = r1(w.damage * k); s.range = r2(w.range + g("range") * n("range")); s.rate = r2(w.rate * (1 + g("rate") * n("rate")))
        if w.burn != 0 { s.burn = r1(w.burn * k) }
        if w.zoneDps != 0 { s.zoneDps = r1(w.zoneDps * k) }
        if n("accuracy") != 0 { s.crit = g("accuracy") * n("accuracy") }
        if n("grouping") != 0 { s.doubleEvery = 11 - g("grouping") * n("grouping") }
        if n("fast") != 0 { s.fastK = g("fast") * n("fast") }
        if n("siege") != 0 { s.reach = g("siege") * n("siege"); s.siegeK = g("siegeDamage") * n("siege") }
        if n("through") != 0 { s.throughEvery = 11 - g("through") * n("through") }
        if n("big") != 0 { s.big = (w.big != 0 ? w.big : 1) * (1 + g("big") * n("big")) }
        if n("hook") != 0 { if w.hold != 0 { s.hold = r2(w.hold + g("hook") * n("hook")) } else { s.holdSix = r2(g("hook") * n("hook")) } }
        if n("burnTime") != 0 { let q = 1 + g("burnTime") * n("burnTime"); if s.burnTime != 0 { s.burnTime = r2(s.burnTime * q) }; if s.zoneTime != 0 { s.zoneTime = r2(s.zoneTime * q) } }
        if n("width") != 0 { let q = 1 + g("width") * n("width"); if s.width != 0 { s.width = r2(s.width * q) }; if s.splash != 0 { s.splash = r2(s.splash * q) } }
        if n("corrode") != 0 { s.shred = max(s.shred, g("corrode") * n("corrode")); if s.shredTime == 0 { s.shredTime = 2.5 } }
        if n("slow") != 0 { s.hitSlow = g("slow") * n("slow"); if s.zoneSlow != 0 { s.zoneSlow = min(0.75, s.zoneSlow + s.hitSlow) } }
        if n("tight") != 0 { s.edge = 0.5 + g("tight") * n("tight") }
        if n("radius") != 0 && s.splash != 0 { s.splash = r2(s.splash * (1 + g("radius") * n("radius"))) }
        if n("machine") != 0 { s.siege = (w.siege != 0 ? w.siege : 1) * (1 + g("machine") * n("machine")) }
        if n("stun") != 0 { s.stun = max(w.stun, r2(g("stun") * n("stun"))) }
        return s
    }
    static func unitStats(_ g: Game, _ type: String, _ weapon: String) -> Stats { unitStats(type, weapon, skills: g.skills, rank: g.rank, color: g.color) }
    /// damage per second against bare flesh and against iron
    static func power(_ s: Stats) -> (Double, Double) {
        let direct = s.damage * s.rate * (s.multi != 0 ? s.multi : 1), extra = s.burn + s.zoneDps, armor = 0.55 * (1 - s.shred)
        return (direct + extra, direct * (1 - armor * (1 - s.pierce)) + extra)
    }

    // ---------- fighters ----------
    static func placeCost(_ g: Game, _ type: String) -> Double { TD.units[type]!.cost + TD.weapon(type, g.def[type]!).cost }
    @discardableResult static func place(_ g: Game, _ i: Int, _ type: String) -> Bool {
        guard g.over == nil, g.pads.indices.contains(i), g.pads[i].unit == nil, let weapon = g.def[type], g.squads.contains(type) else { return false }
        let cost = placeCost(g, type), pad = g.pads[i]
        if g.coins < cost { return false }
        g.coins -= cost; pad.unit = Unit(type, weapon, cost, TD.weapon(type, weapon).cost); g.stats.built += 1
        g.events.append(Ev(type: "build", x: pad.x, y: pad.y))
        return true
    }
    static func swapCost(_ u: Unit, _ weapon: String) -> Double { max(0, TD.weapon(u.type, weapon).cost - u.paid) }
    @discardableResult static func swap(_ g: Game, _ i: Int, _ weapon: String) -> Bool {
        guard g.over == nil, g.pads.indices.contains(i), let u = g.pads[i].unit, u.weapon != weapon, g.weapons[u.type]?.contains(weapon) == true else { return false }
        let cost = swapCost(u, weapon)
        if g.coins < cost { return false }
        g.coins -= cost; u.spent += cost; u.paid += cost; u.weapon = weapon; u.cache = nil; u.cd = max(u.cd, 0.3); g.stats.swaps += 1
        g.events.append(Ev(type: "build", x: g.pads[i].x, y: g.pads[i].y))
        return true
    }
    static func sellValue(_ g: Game, _ u: Unit) -> Double { (u.spent * (g.wave == 0 ? TD.data.sellRateBefore : TD.data.sellRate)).rounded(.down) }
    @discardableResult static func sell(_ g: Game, _ i: Int) -> Bool {
        guard g.over == nil, g.pads.indices.contains(i), let u = g.pads[i].unit else { return false }
        g.coins += sellValue(g, u); g.pads[i].unit = nil
        g.events.append(Ev(type: "build", x: g.pads[i].x, y: g.pads[i].y))
        return true
    }

    // ---------- siege (endless mode) ----------
    static let SIEGE_PADS = 12, SIEGE_COINS = 200.0
    private static let SIEGE_BOSSES = ["commander", "giant_shield", "giant_mace", "general", "chief"]
    /// siege wave j (from 0): the campaign waves in a circle, more enemies and health each time, a boss every 10th wave
    static func siegeWave(_ j: Int) -> Wave {
        let L = TD.level, T = L.waves + L.extraWaves
        let tpl = j < 6 ? T[j] : T[2 + (j - 6) % (T.count - 2)]
        let city = 1 + Double(j) * 1.2
        func allowed(_ t0: String) -> String { var t = t0; while (L.unlock[t] ?? 0) > city { t = L.instead[t]! }; return t }
        let size = Double(min(45, 10 + j * 3 / 2)), base = tpl.groups.reduce(0) { $0 + $1.n }
        var out = tpl.groups.map { Group(type: allowed($0.type), n: max(1, jround($0.n * size / base)), gap: $0.gap, t: $0.t) }
        if j % 10 == 9 { out.append(Group(type: SIEGE_BOSSES[(j / 10) % SIEGE_BOSSES.count], n: 1, gap: 1, t: 8)) }
        return Wave(hp: 1.2 * pow(1.13, Double(j)), groups: out)
    }

    // ---------- enemies on the way ----------
    static func canCallWave(_ g: Game) -> Bool { g.over == nil && g.wave < g.waves.count && (g.wave == 0 || g.countdown != nil) }
    static func earlyBonus(_ g: Game) -> Double { g.countdown.map { $0.rounded(.up) * TD.level.earlyBonusPerSec } ?? 0 }
    static func waveGroups(_ g: Game, _ i: Int) -> [Group] {
        if !g.endless, let boss = TD.level.bossByCity[String(g.n)], i == g.waves.count - 1 { return g.waves[i].groups + [Group(type: boss, n: 1, gap: 1, t: 8)] }
        return g.waves[i].groups
    }
    static func waveInfo(_ g: Game, _ i: Int) -> [(String, Int)] {
        var out = [(String, Int)]()
        for gr in waveGroups(g, i) { if let k = out.firstIndex(where: { $0.0 == gr.type }) { out[k].1 += Int(gr.n) } else { out.append((gr.type, Int(gr.n))) } }
        return out
    }
    static func hpFor(_ b: EnemyDef, _ mult: Double) -> Double { jround(b.hp * (1 + (mult - 1) * b.scale)) }
    static func makeEnemy(_ g: Game, _ type: String, _ wave: Int, _ mult: Double, _ d0: Double, _ path: Int = 0) -> Enemy {
        let d = max(d0, g.paths[path].start), id = g.nextId; g.nextId += 1
        let p = pointAt(g.paths[path], d), def = TD.enemies[type]!
        return Enemy(id: id, path: path, wave: wave, mult: mult, ox: Double((id * 37) % 11 - 5) * 0.025, oy: Double((id * 53) % 11 - 5) * 0.025, def: def, hp: hpFor(def, mult), d: d, p: p)
    }
    static func startWave(_ g: Game) {
        let w = g.waves[g.wave], side = waveSide(g, g.wave)
        for gr in waveGroups(g, g.wave) { g.spawns.append(Spawn(type: gr.type, left: gr.n, gap: gr.gap, t: gr.t, mult: w.hp * (g.endless ? 1 : g.diff.hp), wave: g.wave, side: side)) }
        if g.endless { g.grow() }
        g.wave += 1; g.countdown = nil; g.stats.leaks.append(0)
        if g.endless ? g.wave % 4 == 2 : TD.level.caravan.waves.contains(g.wave) { g.caravanIn = TD.level.caravan.delay }
        g.events.append(Ev(type: "wave", n: Double(g.wave)))
    }
    @discardableResult static func callWave(_ g: Game) -> Bool {
        if !canCallWave(g) { return false }
        if g.countdown != nil { g.coins += earlyBonus(g); g.stats.early += 1 }
        startWave(g); return true
    }

    // ---------- skills ----------
    @discardableResult static func castRain(_ g: Game, _ x: Double, _ y: Double) -> Bool {
        if g.over != nil || g.rainCharge < 1 || g.wave == 0 { return false }
        let s = TD.skill.arrowRain
        g.rains.append(Rain(x, y, (s.volleys * g.rainCharge + 1e-6).rounded(.down), g.rainCharge)); g.rainCharge = 0; g.stats.rain += 1
        g.events.append(Ev(type: "rainStart", x: x, y: y, r: s.radius))
        return true
    }
    static func moveRain(_ g: Game, _ x: Double, _ y: Double) { for r in g.rains where r.follow { r.x = x; r.y = y } }
    static func releaseRain(_ g: Game) {
        for r in g.rains { r.follow = false } // the finger is up: the rest falls at the last point
    }
    static func canPlaceStakes(_ g: Game, _ x: Double, _ y: Double) -> (Double, Double)? {
        let r = nearestAny(g, x, y)
        if r.d > 0.7 || r.x < 0.3 || r.x > 14.4 { return nil }
        return g.stakes.contains { dist($0.x, $0.y, r.x, r.y) < 0.8 } ? nil : (r.x, r.y)
    }
    @discardableResult static func placeStakes(_ g: Game, _ x: Double, _ y: Double) -> Bool {
        guard g.over == nil, let r = canPlaceStakes(g, x, y), g.stakesStock > 0 else { return false }
        g.stakesStock -= 1; g.stats.stakes += 1; g.stakes.append(Stake(r.0, r.1, TD.skill.stakes.tiers[0].uses))
        g.events.append(Ev(type: "stakes", x: r.0, y: r.1))
        return true
    }
    private static func updateStakes(_ g: Game) {
        let c = TD.skill.stakes
        for p in g.stakes {
            for e in g.enemies {
                let b = e.def
                if p.left <= 0 || e.hp <= 0 || b.sapper != 0 || p.hit.contains(e.id) || dist(e.x, e.y, p.x, p.y) > c.radius { continue }
                if b.crush { p.left = 0; g.events.append(Ev(type: "stab", x: p.x, y: p.y)); continue }
                p.hit.insert(e.id); p.left -= 1; slow(e, c.slow, c.slowTime)
                let sk = b.stakeK != 0 ? b.stakeK : 1
                if b.breaks != 0 { e.broken = b.breaks }
                if !b.machine { ignite(e, c.poison * sk, c.poisonTime, "stakes", true) }
                hurt(g, e, c.tiers[0].damage * sk, "stakes")
                g.events.append(Ev(type: "stab", x: e.x, y: e.y))
            }
        }
        g.stakes.removeAll { $0.left <= 0 }
    }
    @discardableResult static func throwPot(_ g: Game, _ x: Double, _ y: Double) -> Bool {
        if g.over != nil || g.wave == 0 || g.potStock <= 0 { return false }
        g.potStock -= 1; g.stats.pot += 1; g.pots.append(Pot(x, y)); g.events.append(Ev(type: "potThrow", x: x, y: y)); return true
    }
    private static func updatePots(_ g: Game, _ dt: Double) {
        let c = TD.skill.pot, q = c.tiers[0]
        for p in g.pots {
            p.t += dt
            if p.t < c.fall { continue }
            p.done = true
            for e in g.enemies where dist(e.x, e.y, p.x, p.y) <= q.radius { ignite(e, q.burn, c.burnTime, "pot"); hurt(g, e, q.damage, "pot", kind: .fire) }
            g.events.append(Ev(type: "blast", x: p.x, y: p.y, r: q.radius))
        }
        g.pots.removeAll { $0.done }
    }
    private static func updateZones(_ g: Game, _ dt: Double) {
        for z in g.zones {
            z.t -= dt
            for e in g.enemies {
                if e.hp <= 0 || dist(e.x, e.y, z.x, z.y) > z.r { continue }
                if z.slow != 0 { slow(e, z.slow, 0.3) }
                if z.dps != 0 { hurt(g, e, z.dps * dt, z.source, quiet: true, kind: .fire) }
            }
        }
        g.zones.removeAll { $0.t <= 0 }
    }
    private static func updateCaravan(_ g: Game, _ dt: Double) {
        let c = TD.level.caravan
        if let t = g.caravanIn {
            g.caravanIn = t - dt
            if t - dt <= 0 { g.caravanIn = nil; g.caravan = Caravan(c.from[0], c.from[1], c.camels); g.events.append(Ev(type: "caravan")) }
        }
        guard let v = g.caravan else { return }
        v.t += dt
        let k = v.t / c.duration
        if k >= 1 { g.caravan = nil; return }
        v.x = c.from[0] + (c.to[0] - c.from[0]) * k; v.y = c.from[1] + (c.to[1] - c.from[1]) * k
    }
    static func caravanCoins(_ g: Game) -> Double { jround(TD.level.caravan.coins * g.coinK) }
    @discardableResult static func takeCaravan(_ g: Game, _ reward: String) -> Bool {
        guard g.over == nil, let v = g.caravan, v.offer.contains(reward) else { return false }
        var text = "↻"; let c = TD.level.caravan
        switch reward {
        case "rain": g.rainCharge += 1
        case "coins": let n = caravanCoins(g); g.coins += n; text = "+\(Int(n))"
        case "stakes": g.stakesStock += c.stakes; text = "+\(Int(c.stakes))"
        default: g.potStock += c.pot; text = "+\(Int(c.pot))"
        }
        g.caravan = nil; g.events.append(Ev(type: "gift", x: v.x, y: v.y, text: text)); return true
    }

    // ---------- effects on enemies ----------
    enum Kind { case plain, arrow, fire, stone }
    static func slow(_ e: Enemy, _ k0: Double, _ time: Double) {
        let k = k0 * (1 - e.def.slowRes)
        if k <= 0 { return }
        if !(e.slowLeft > 0) || k >= e.slowK { let old = e.slowK; e.slowK = k; e.slowLeft = max(time, k == old ? e.slowLeft : 0) }
    }
    static func ignite(_ e: Enemy, _ dps: Double, _ time: Double, _ source: String, _ poison: Bool = false) {
        if !(e.burnLeft > 0) || dps >= e.burn { e.burn = dps; e.burnLeft = time; e.burnSrc = source; e.poison = poison }
    }
    static func stun(_ e: Enemy, _ time: Double) { if time > 0 && !(e.holdImmune > 0) && !e.def.noHold { e.holdLeft = time; e.holdImmune = time + 2.5 } }
    static func speedOf(_ e: Enemy) -> Double {
        let a = e.def.speed * (e.haste != 0 ? 1 + e.haste : 1) * (e.broken != 0 ? e.broken : 1)
        return a * (e.holdLeft > 0 ? 0 : e.slowLeft > 0 ? 1 - e.slowK : 1)
    }
    static func armorOf(_ e: Enemy) -> Double { min(0.8, e.def.armor + e.guardK) * (e.shredLeft > 0 ? 1 - e.shred : 1) }
    static func hurt(_ g: Game, _ e: Enemy, _ amount0: Double, _ source: String, quiet: Bool = false, kind: Kind = .plain, pierce: Double = 0, quick: Bool = false) {
        if e.hp <= 0 { return }
        var amount = amount0; let b = e.def
        switch kind {
        case .arrow: amount *= 1 - armorOf(e) * (1 - pierce)
        case .fire: amount *= b.fireK != 0 ? b.fireK : 1
        case .stone: amount *= (1 - armorOf(e) * (1 - pierce)) * (b.fast && !quick ? 0.5 : 1)
        case .plain: break
        }
        let real = min(e.hp, amount)
        e.hp -= amount; if !quiet { e.flash = 0.1 }
        g.stats.damage[source, default: 0] += real
        if e.hp <= 0 {
            let reward = jround(e.coins * g.coinK), drop = TD.level.coinDrop
            g.coins += reward; g.stats.kills += 1
            g.events.append(Ev(type: "death", x: e.x, y: e.y, face: e.face, enemy: b.id, coins: reward))
            if g.random() < drop.chance {
                let n = jround((drop.min + (g.random() * (drop.max - drop.min + 1)).rounded(.down)) * g.coinK)
                g.coins += n; g.stats.dropCoins += n; g.events.append(Ev(type: "drop", x: e.x, y: e.y, n: n))
            }
        }
    }
    private static func inRange(_ g: Game, _ x: Double, _ y: Double, _ e: Enemy, _ range: Double, _ reach: Double) -> Bool { dist(x, y, e.x, e.y) <= range + (g.fence != nil && e.atFence ? reach : 0) }
    private static func target(_ g: Game, _ x: Double, _ y: Double, _ range: Double, _ reach: Double = 0, _ fit: ((Enemy) -> Bool)? = nil) -> Enemy? {
        var best: Enemy?
        for e in g.enemies where e.hp > 0 && e.x > -0.2 && e.y > -0.2 && e.y < 9.2 {
            if let b = best, e.d <= b.d { continue }
            if !inRange(g, x, y, e, range, reach) { continue }
            if let f = fit, !f(e) { continue }
            best = e
        }
        return best
    }
    static func focusOf(_ g: Game) -> Enemy? {
        if let id = g.focus, let e = g.enemies.first(where: { $0.id == id }), e.hp > 0, e.x > -0.2 { return e }
        g.focus = nil; return nil
    }
    private static func damageFence(_ g: Game, _ n: Double) {
        let f = g.fence!; f.hp -= n; f.hit = 0.15
        if f.hp > 0 { return }
        g.fence = nil; g.events.append(Ev(type: "fenceBreak", x: TD.level.fence.at[0], y: TD.level.fence.at[1]))
    }
    private static func updateAuras(_ g: Game) {
        for e in g.enemies { e.haste = 0; e.guardK = 0 }
        for a in g.enemies where a.hp > 0 && (a.def.haste != nil || a.def.guard != nil) {
            for e in g.enemies where e !== a {
                let d = dist(a.x, a.y, e.x, e.y)
                if let h = a.def.haste, d <= h.radius { e.haste = h.k }
                if let q = a.def.guard, d <= q.radius { e.guardK = q.armor }
            }
        }
    }
    private static func enemyShot(_ g: Game, _ e: Enemy, _ s: EnemyDef.Shoot, _ dt: Double) {
        e.scd -= dt
        if e.scd > 0 { return }
        let gap = g.fenceD - e.d, h = g.hero
        if s.fence != 0 && g.fence != nil && gap >= -0.1 && gap <= s.range {
            let at = TD.level.fence.at
            g.events.append(Ev(type: "eshot", x: e.x, y: e.y - 0.5, tx: at[0], ty: at[1] - 0.3)); damageFence(g, s.fence)
        } else if h.calm <= 0 && dist(e.x, e.y, h.x, h.y) <= s.range {
            g.events.append(Ev(type: "eshot", x: e.x, y: e.y - (e.def.machine ? 1.2 : 0.5), tx: h.x, ty: h.y - 0.35))
            g.hero.stun = s.stun; g.hero.calm = s.stun + 1.5
        } else { return }
        e.scd = s.every; e.attack = 0.25
    }
    private static func unload(_ g: Game, _ e: Enemy, _ born: inout [Enemy]) {
        guard let u = e.def.unload, !e.unloaded else { return }
        e.unloaded = true
        for i in 0..<Int(u.count) { let n = makeEnemy(g, u.type, e.wave, e.mult, max(0, e.d - 0.15 - Double(i) * 0.13), e.path); n.coins = u.coins; born.append(n) }
        g.events.append(Ev(type: "build", x: e.x, y: e.y))
    }
    private static func updateEnemies(_ g: Game, _ dt: Double) {
        var attackers = 0, born = [Enemy]()
        if let f = g.fence { f.hit = max(0, f.hit - dt) }
        updateAuras(g)
        for e in g.enemies {
            if e.hp <= 0 { continue }
            let base = e.def
            e.flash = max(0, e.flash - dt)
            if e.burnLeft > 0 {
                e.burnLeft -= dt; hurt(g, e, e.burn * dt, e.burnSrc, quiet: true, kind: e.poison ? .plain : .fire)
                if e.hp <= 0 { continue }
            }
            let speed = speedOf(e)
            e.slowLeft = max(0, e.slowLeft - dt); e.holdImmune = max(0, e.holdImmune - dt); e.holdLeft = max(0, e.holdLeft - dt); e.shredLeft = max(0, e.shredLeft - dt); e.attack = max(0, e.attack - dt)
            if let s = base.shoot { enemyShot(g, e, s, dt) }
            if base.unload != nil && e.d >= g.path.total - 2.5 { unload(g, e, &born) }
            if base.sapper != 0 {
                let p = g.stakes.first { $0.left > 0 && dist(e.x, e.y, $0.x, $0.y) <= 0.9 }
                e.work = p != nil ? e.work + dt : 0
                if let p = p { if e.work >= base.sapper { p.left = 0; e.work = 0; g.events.append(Ev(type: "build", x: p.x, y: p.y)) }; continue }
            }
            let stop = g.fenceD - 0.35 - Double(e.id % 4) * 0.17
            if g.fence != nil && e.d <= g.fenceD && e.d + speed * dt >= stop {
                if !e.atFence {
                    e.atFence = true; e.d = max(e.d, stop); e.cd = 0.5
                    let q = pointAt(g.paths[e.path], e.d)
                    e.x = q.x + e.ox; e.y = q.y + e.oy + Double(e.id % 3 - 1) * 0.17; e.face = 1
                }
                unload(g, e, &born)
                if attackers < TD.level.fence.slots { attackers += 1; e.cd -= dt; if e.cd <= 0 { e.cd = 1; e.attack = 0.25; damageFence(g, base.hit) } }
                continue
            }
            e.atFence = false; e.d += speed * dt; e.walk += dt * speed
            let p = pointAt(g.paths[e.path], e.d)
            e.x = p.x + e.ox; e.y = p.y + e.oy
            if abs(p.dx) > abs(p.dy) * 0.3 { e.face = p.dx < 0 ? -1 : 1 }
            if e.d >= g.path.total {
                e.hp = 0; g.lives = max(0, g.lives - base.lives); g.stats.leaks[e.wave] += 1
                g.events.append(Ev(type: "leak", x: e.x, y: e.y, n: base.lives))
            }
        }
        g.enemies += born
    }

    // ---------- shooting ----------
    private static func bonus(_ e: Enemy, _ s: Stats) -> Double {
        let b = e.def, a = (s.fastK != 0 && b.fast ? 1 + s.fastK : 1) * (s.big != 0 && b.isBig ? s.big : 1)
        return a * (s.siegeK != 0 && e.atFence ? 1 + s.siegeK : 1) * (s.siege != 0 && b.machine ? s.siege : 1)
    }
    private static func effects(_ e: Enemy, _ s: Stats, _ source: String) {
        if s.burn != 0 { ignite(e, s.burn, s.burnTime, source, s.poison) }
        if s.slow != 0 { slow(e, s.slow, s.slowTime) }
        if s.hitSlow != 0 { slow(e, s.hitSlow, 1.5) }
        if s.shred != 0 { e.shred = e.shredLeft > 0 ? max(e.shred, s.shred) : s.shred; e.shredLeft = s.shredTime }
    }
    private static func stream(_ g: Game, _ fx: Double, _ fy: Double, _ aim: Enemy, _ s: Stats, _ source: String, _ look: String) {
        let dx = aim.x - fx, dy = aim.y - fy, d0 = hypot(dx, dy), d = d0 == 0 ? 1 : d0, len = max(d, s.range), ux = dx / d, uy = dy / d
        for e in g.enemies {
            if e.hp <= 0 { continue }
            let ex = e.x - fx, ey = e.y - fy, along = ex * ux + ey * uy, side = abs(ex * uy - ey * ux)
            if e !== aim && (along < 0 || along > len || side > s.width) { continue }
            effects(e, s, source); hurt(g, e, s.damage * bonus(e, s), source, kind: .fire)
        }
        g.events.append(Ev(type: "flame", x: fx, y: fy - 0.6, tx: fx + ux * len, ty: fy + uy * len - 0.2, w: s.width, look: look))
    }
    private static func updateUnits(_ g: Game, _ dt: Double) {
        let foc = focusOf(g)
        for pad in g.pads {
            guard let u = pad.unit else { continue }
            u.cd -= dt; u.anim = max(0, u.anim - dt)
            if u.cd > 0 { continue }
            let type = u.type, w = TD.weapon(type, u.weapon)
            if u.cache == nil { u.cache = unitStats(g, type, u.weapon) }
            var s = u.cache!
            let reach = TD.level.fence.reach + s.reach, px = pad.x, py = pad.y
            func aim(_ fit: ((Enemy) -> Bool)? = nil) -> Enemy? { target(g, px, py, s.range, reach, fit) }
            var pick: Enemy?
            if let f = foc, inRange(g, px, py, f, s.range, reach) { pick = f }
            if pick == nil && w.siege != 0 { for e in g.enemies where e.hp > 0 && e.x > -0.2 && inRange(g, px, py, e, s.range, reach) && (pick == nil || e.hp > pick!.hp) { pick = e } }
            if pick == nil && w.hold != 0 { pick = aim { !($0.holdImmune > 0) && $0.def.unhorse != 0 } ?? aim { !($0.holdImmune > 0) && !$0.def.noHold } }
            guard let e = pick ?? aim() else { continue }
            u.cd = 1 / s.rate; u.anim = 0.35; u.face = e.x < px ? -1 : 1; u.n += 1
            let shot = w.shot != "" ? w.shot : type == "archer" || type == "crossbow" ? "arrow" : "lob"
            let hx = px + u.face * 0.2, hy = py - 0.45
            if s.crit != 0 && u.n % 5 == 0 { s.damage *= 1 + s.crit }
            var aims = [e]
            while aims.count < (s.multi != 0 ? Int(s.multi) : 1) { guard let o = aim({ x in !aims.contains { $0 === x } }) else { break }; aims.append(o) }
            if shot == "stream" { for o in aims { stream(g, px, py, o, s, type, u.weapon) } }
            else if shot == "arrow" {
                var a = Stats()
                a.damage = s.damage; a.pierce = s.pierce; a.burn = s.burn; a.burnTime = s.burnTime; a.poison = s.poison; a.slow = s.slow; a.slowTime = s.slowTime
                a.hold = s.hold != 0 ? s.hold : s.holdSix != 0 && u.n % 6 == 0 ? s.holdSix : 0
                a.fastK = s.fastK; a.big = s.big; a.siegeK = s.siegeK; a.siege = s.siege; a.multi = s.multi
                a.through = (s.through != 0 ? s.through : 1) + (s.throughEvery != 0 && u.n % Int(s.throughEvery) == 0 ? 1 : 0)
                func fire(_ x: Double, _ y: Double, _ o: Enemy) { let q = Shot(arrow: true, type, u.weapon, x, y, a); q.target = o; q.from = (hx, hy); q.speed = type == "archer" && w.big == 0 ? 11 : 15; g.shots.append(q) }
                for o in aims { fire(hx, hy, o) }
                if s.doubleEvery != 0 && u.n % Int(s.doubleEvery) == 0 { fire(hx - u.face * 0.35, hy - 0.15, e) }
            } else {
                for o in aims {
                    let T = type == "flamer" ? 0.6 : 0.8, q = Shot(arrow: false, type, u.weapon, px, py - 0.55, s)
                    if o.atFence { q.tx = o.x; q.ty = o.y } else { let p = pointAt(g.paths[o.path], o.d + speedOf(o) * T); q.tx = p.x; q.ty = p.y }
                    q.x0 = px; q.y0 = py - 0.55; q.T = T; q.st.stun = s.stun != 0 && u.n % 4 == 0 ? s.stun : 0
                    g.shots.append(q)
                }
            }
        }
    }
    static func heroStats(_ g: Game) -> (damage: Double, rate: Double, range: Double) {
        let h = TD.data.hero, t = TD.data.heroTraining, l = Double(g.heroLvl)
        return (jround(h.damage * (1 + t.damage * l)), h.rate, r2(h.range + t.range * l))
    }
    private static func updateHero(_ g: Game, _ dt: Double) {
        let c = TD.level.castle
        g.hero.calm = max(0, g.hero.calm - dt)
        if g.hero.stun > 0 { g.hero.stun -= dt; g.hero.anim = 0; return }
        g.hero.cd -= dt; g.hero.anim = max(0, g.hero.anim - dt)
        if g.hero.cd > 0 { return }
        let s = heroStats(g); var pick: Enemy?
        if let f = focusOf(g), inRange(g, c.x, c.y, f, s.range, 0) { pick = f }
        guard let e = pick ?? target(g, c.x, c.y, s.range) else { return }
        g.hero.cd = 1 / s.rate; g.hero.anim = 0.35; g.hero.face = e.x < g.hero.x ? -1 : 1
        var a = Stats(); a.damage = s.damage
        let q = Shot(arrow: true, "hero", nil, g.hero.x, g.hero.y - 0.35, a); q.target = e; g.shots.append(q)
    }
    private static func hook(_ g: Game, _ e: Enemy) {
        let b = e.def
        if b.unhorse == 0 { return }
        e.hooks += 1
        if e.hooks < b.unhorse { return }
        let k = e.hp / e.maxHp
        e.def = TD.enemies[b.foot]!; e.maxHp = hpFor(e.def, e.mult); e.hp = max(1, jround(e.maxHp * k)); e.hooks = 0; e.atFence = false; e.broken = 0
        g.events.append(Ev(type: "unhorse", x: e.x, y: e.y))
    }
    private static func updateShots(_ g: Game, _ dt: Double) {
        for s in g.shots {
            if s.arrow {
                let e = s.target!, dx = e.x - s.x, dy = e.y - 0.25 - s.y, d = hypot(dx, dy), step = s.speed * dt
                s.px = s.x; s.py = s.y
                if d > step { s.x += dx / d * step; s.y += dy / d * step; continue }
                s.done = true
                if e.hp <= 0 { g.events.append(Ev(type: "miss", x: e.x, y: e.y)); continue }
                var all = [e]
                if s.st.through > 1 {
                    let near = g.enemies.enumerated().filter { $0.element !== e && $0.element.hp > 0 && dist($0.element.x, $0.element.y, e.x, e.y) <= 1.3 }.map { (dist($0.element.x, $0.element.y, e.x, e.y), $0.offset, $0.element) }
                    all += near.sorted { $0.0 == $1.0 ? $0.1 < $1.1 : $0.0 < $1.0 }.prefix(Int(s.st.through) - 1).map { $0.2 }
                }
                for o in all {
                    effects(o, s.st, s.source)
                    if o === e { let was = o.holdLeft; stun(o, s.st.hold); if o.holdLeft > was { o.rope = s.from } }
                    hurt(g, o, s.st.damage * bonus(o, s.st), s.source, kind: .arrow, pierce: s.st.pierce)
                    if o === e && s.st.hold != 0 && o.hp > 0 { hook(g, o) }
                }
                g.events.append(Ev(type: "hit", x: e.x, y: e.y))
            } else {
                s.t += dt
                let k = min(1, s.t / s.T)
                s.x = s.x0 + (s.tx - s.x0) * k
                s.y = s.y0 + (s.ty - s.y0) * k - sin(Double.pi * k) * (s.source == "flamer" ? 1.0 : 1.4)
                if k < 1 { continue }
                s.done = true
                let st = s.st, fire = s.source == "flamer"
                for e in g.enemies {
                    let d = dist(e.x, e.y, s.tx, s.ty)
                    if e.hp <= 0 || d > st.splash { continue }
                    effects(e, st, s.source); stun(e, st.stun)
                    let part = d <= st.splash * 0.5 ? 1 : st.edge != 0 ? st.edge : 0.5
                    hurt(g, e, st.damage * part * bonus(e, st), s.source, kind: fire ? .fire : .stone, pierce: st.pierce, quick: st.quick)
                }
                if st.zoneTime != 0 { g.zones.append(Zone(s.tx, s.ty, st.splash, st.zoneTime, st.zoneDps, st.zoneSlow, s.source)) }
                g.events.append(Ev(type: "boom", x: s.tx, y: s.ty, r: st.splash))
            }
        }
        g.shots.removeAll { $0.done }
    }

    static func update(_ g: Game, _ dt: Double) {
        if g.over != nil { return }
        let rs = TD.skill.arrowRain
        if g.wave > 0 {
            g.time += dt
            g.rainCharge += dt / (rs.cooldown * rs.slow[min(rs.slow.count - 1, Int((g.rainCharge + 1e-6).rounded(.down)))])
        }
        for i in g.spawns.indices {
            g.spawns[i].t -= dt
            while g.spawns[i].left > 0 && g.spawns[i].t <= 0 {
                let s = g.spawns[i]; var side = s.side
                if side < 0 { side = g.flip % 2; g.flip += 1 }
                g.enemies.append(makeEnemy(g, s.type, s.wave, s.mult, 0, side))
                g.spawns[i].left -= 1; g.spawns[i].t += s.gap
            }
        }
        g.spawns.removeAll { $0.left <= 0 }
        updateZones(g, dt); updateEnemies(g, dt); updateUnits(g, dt); updateHero(g, dt); updateStakes(g); updatePots(g, dt); updateCaravan(g, dt)
        for r in g.rains {
            r.t -= dt
            if r.t <= 0 {
                r.t += rs.interval; r.left -= 1; r.fired += 1
                for e in g.enemies where dist(e.x, e.y, r.x, r.y) <= rs.radius { hurt(g, e, e.maxHp * (e.def.boss ? rs.bossShare : rs.share), "rain") }
                g.events.append(Ev(type: "volley", x: r.x, y: r.y, r: rs.radius))
            }
        }
        g.rains.removeAll { $0.left <= 0 }
        updateShots(g, dt)
        g.enemies.removeAll { $0.hp <= 0 }
        if g.lives <= 0 { g.over = "lose"; g.events.append(Ev(type: "over")); return }
        if g.wave > 0 && g.wave < g.waves.count && g.spawns.isEmpty {
            if let c = g.countdown { g.countdown = c - dt; if c - dt <= 0 { startWave(g) } } else { g.countdown = TD.level.waveCountdown }
        }
        if !g.endless && g.wave == g.waves.count && g.spawns.isEmpty && g.enemies.isEmpty {
            g.over = "win"; let st = TD.level.stars
            g.stars = g.lives >= st[0] ? 3 : g.lives >= st[1] ? 2 : 1
            g.events.append(Ev(type: "over"))
        }
    }
}
