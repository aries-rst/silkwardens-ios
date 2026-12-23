import Foundation

/// Static game data (Res/game.json is made from data.json of the Android version). All numbers are Double, 0 means "no such property".
struct Weapon: Codable {
    let id: String, color: String, shot: String
    let cost, price, level, damage, rate, range, pierce, burn, burnTime, multi, slow, slowTime, hold, through, big, width: Double
    let zoneDps, splash, zoneTime, zoneSlow, shred, shredTime, siege, stun: Double
    let poison, quick: Bool
}
struct UnitDef: Codable { let id: String; let cost, hire: Double; let weapons: [Weapon] }
struct EnemyDef: Codable {
    struct Unload: Codable { let type: String; let count, coins: Double }
    struct Shoot: Codable { let every, range, fence, stun: Double }
    struct Haste: Codable { let k, radius: Double }
    struct Guard: Codable { let armor, radius: Double }
    let id: String, foot: String, art: String
    let hp, armor, speed, coins, lives, hit, unhorse, stakeK, breaks, fireK, slowRes, sapper, big, scale: Double
    let iron, fast, noHold, crush, machine, boss, mounted, drum: Bool
    let unload: Unload?, shoot: Shoot?, haste: Haste?, `guard`: Guard?
    var isBig: Bool { machine || hp >= 150 }
}
struct Group: Codable { var type: String; var n, gap, t: Double }
struct Wave: Codable { var hp: Double; var groups: [Group] }
struct Level: Codable {
    struct Start: Codable { let base, step, every: Double }
    struct Caravan: Codable { let waves: [Int]; let delay: Double; let camels: [String]; let gap: Double; let from, to: [Double]; let duration, coins, stakes, pot: Double }
    struct Drop: Codable { let chance, min, max: Double }
    struct FenceLvl: Codable { let cost, hp: Double }
    struct Fence: Codable { let at: [Double]; let slots: Int; let reach: Double; let levels: [FenceLvl] }
    struct Castle: Codable { let x, y: Double; let hero: [Double] }
    struct Route: Codable { let roads: [[[Double]]]; let pads: [[Double]] }
    struct Diff: Codable { let id: String; let hp: Double; let needs: String; let extra: Bool }
    let startCoins: Start, killGrow: Double, levels: Int, chapters: [Int], hpCurve: [[Double]], lives: Double, stars: [Double], waveCountdown: Double
    let caravan: Caravan, earlyBonusPerSec: Double, coinDrop: Drop, fence: Fence, unlock: [String: Double], instead: [String: String]
    let waveBase, waveEvery, expertWaves: Int, waveSize: Double, sizeRamp: [Double], castle: Castle, routeByCity, padsByCity: [Int], bossByCity: [String: String]
    let waves, extraWaves: [Wave], routes: [Route], difficulty: [Diff]
}
struct Colors: Codable { struct Bonus: Codable { let first, last: Double }; struct Sell: Codable { let share, min: Double; let mult: [Double] }; let bonus: Bonus; let share, cost: [Double]; let base, min: Double; let sell: Sell }
struct Crates: Codable {
    struct Tier: Codable { let price: Double; let items: Int; let weights, colors: [Double] }
    struct Free: Codable { let every, smallUntil: Int }
    let tiers: [Tier]; let growFrom, growStep: Double; let supplies: [String: [Double]]; let free: Free
}
struct Training: Codable { let levelDamage: Double; let costs: [Double]; let cap, steps, need: Int; let trees: [String: [[String]]]; let gain: [String: Double] }
struct HeroTraining: Codable { let costs: [Double]; let damage, range: Double }
struct HeroDef: Codable { let damage, rate, range: Double }
struct Skill: Codable {
    struct Rain: Codable { let cooldown, radius, share, bossShare, volleys, interval: Double; let slow: [Double] }
    struct StakeTier: Codable { let price, damage, uses: Double }
    struct Stakes: Codable { let start, radius, slow, slowTime, poison, poisonTime: Double; let tiers: [StakeTier] }
    struct PotTier: Codable { let price, damage, radius, burn: Double }
    struct Pot: Codable { let start, burnTime, fall: Double; let tiers: [PotTier] }
    let arrowRain: Rain, stakes: Stakes, pot: Pot
}
struct Reward: Codable { let `repeat`: [String: Double]; let table: [String: [Double]]; let factorTable: [Double] }
struct GameData: Codable {
    let units: [UnitDef], enemies: [EnemyDef], level: Level, colors: Colors, crates: Crates, training: Training, heroTraining: HeroTraining
    let sellRate, sellRateBefore: Double, loadoutSize: Int, hero: HeroDef, skill: Skill, reward: Reward
}

enum TD {
    static let data: GameData = try! JSONDecoder().decode(GameData.self, from: Files.data("game.json"))
    static var level: Level { data.level }
    static var skill: Skill { data.skill }
    static let units: [String: UnitDef] = Dictionary(uniqueKeysWithValues: data.units.map { ($0.id, $0) })
    static let types: [String] = data.units.map { $0.id }
    static let enemies: [String: EnemyDef] = Dictionary(uniqueKeysWithValues: data.enemies.map { ($0.id, $0) })
    private static let weapons: [String: Weapon] = Dictionary(uniqueKeysWithValues: data.units.flatMap { u in u.weapons.map { (u.id + ":" + $0.id, $0) } })
    static func weapon(_ type: String, _ id: String) -> Weapon { weapons[type + ":" + id]! }
    static let trees: [String: [String]] = data.training.trees.mapValues { $0.flatMap { $0 } }
    static func diff(_ id: String) -> Level.Diff { data.level.difficulty.first { $0.id == id } ?? data.level.difficulty[1] }
}
/// Math.round of Kotlin and JavaScript: halves go up
func jround(_ v: Double) -> Double { (v + 0.5).rounded(.down) }
func dist(_ ax: Double, _ ay: Double, _ bx: Double, _ by: Double) -> Double { hypot(ax - bx, ay - by) }
