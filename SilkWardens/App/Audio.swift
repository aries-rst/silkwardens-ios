import AVFoundation
import Foundation

/// Music of the camp and of the battle, and the sounds; two volumes 0...10
final class Audio {
    private(set) var music = 5, sound = 8
    private var pool = [String: [AVAudioPlayer]](), last = [String: Double](), player: AVAudioPlayer?, track = "", wanted = "camp", front = false, quiet = false
    private let queue = DispatchQueue(label: "sfx", qos: .userInteractive)

    init() {
        let u = UserDefaults.standard; if u.object(forKey: "vMusic") != nil { music = u.integer(forKey: "vMusic"); sound = u.integer(forKey: "vSound") }
        queue.async {
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers]); try? AVAudioSession.sharedInstance().setActive(true)
            for f in (try? FileManager.default.contentsOfDirectory(atPath: Files.dir.path)) ?? [] where f.hasSuffix(".wav") {
                let n = String(f.dropLast(4)), d = Files.data(f), many = ["arrow", "bolt", "hit", "stone", "death_infantry"].contains(n) ? 4 : 2
                let a = (0..<many).compactMap { _ in try? AVAudioPlayer(data: d) }; for p in a { p.prepareToPlay() }
                self.pool[n] = a
            }
        }
    }
    private func curve(_ v: Int) -> Float { powf(Float(v) / 10, 1.6) }
    func play(_ n: String, gap: Double = 0.05) {
        if sound == 0 { return }
        let now = Date().timeIntervalSinceReferenceDate; if now - (last[n] ?? 0) < gap { return }; last[n] = now
        let v = curve(sound)
        queue.async { guard let a = self.pool[n], let p = a.first(where: { !$0.isPlaying }) ?? a.first else { return }; p.volume = v; p.currentTime = 0; p.play() }
    }
    /// sounds of one battle step
    func battle(_ g: Game) {
        for s in g.shots where !s.heard {
            s.heard = true
            if !s.arrow { play("stone", gap: 0.09) } else if s.source == "crossbow" { play(s.st.hold != 0 ? "hook" : "bolt", gap: 0.07) } else { play(s.st.poison ? "arrowPoison" : s.st.burn != 0 ? "arrowFire" : "arrow", gap: 0.06) }
        }
        for e in g.events {
            switch e.type {
            case "death": let d = TD.enemies[e.enemy]!; play(d.machine ? "death_ram" : d.boss ? "death_giant_mace" : d.unhorse != 0 || e.enemy == "chariot" ? "death_rider" : "death_infantry", gap: 0.12)
            case "over": play(g.over == "win" ? "ode" : "lose")
            case "wave": play(Int(e.n) >= g.waves.count ? "waveFinal" : "wave")
            case "fenceBreak": play("fence")
            case "rainStart": play("rain")
            case "drop": play("coin", gap: 0.1)
            case "hit": play("hit", gap: 0.08)
            case "blast": play("blast"); play("potBreak")
            case "leak": play("leak", gap: 0.4); if g.lives > 0 && g.lives <= 5 { play("lifeLow", gap: 0.8) }
            case "boom": play("boom", gap: 0.12); if !g.zones.isEmpty { play("crackle", gap: 0.4) }
            case "flame": play("flame", gap: 0.18)
            case "eshot", "miss", "stab": play(e.type, gap: 0.12)
            case "build", "stakes", "unhorse", "volley", "potThrow", "caravan", "gift": play(e.type)
            default: break
            }
        }
    }
    func setTrack(_ t: String) { wanted = t; update() }
    func onFront(_ v: Bool) { front = v; update() }
    /// softer while the battle is paused
    func setQuiet(_ v: Bool) { if quiet != v { quiet = v; update() } }
    private func update() {
        if !front || music == 0 || wanted == "" { player?.pause(); if wanted == "" { track = "" }; return }
        if track != wanted || player == nil { player?.stop(); track = wanted; player = try? AVAudioPlayer(contentsOf: Files.dir.appendingPathComponent("music_\(wanted).m4a")); player?.numberOfLoops = -1 }
        player?.volume = curve(music) * (quiet ? 0.4 : 0.9); if player?.isPlaying == false { player?.play() }
    }
    func set(music m: Int? = nil, sound s: Int? = nil) {
        if let m = m { music = min(max(m, 0), 10) }; if let s = s { sound = min(max(s, 0), 10) }
        UserDefaults.standard.set(music, forKey: "vMusic"); UserDefaults.standard.set(sound, forKey: "vSound"); update()
    }
    /// the speaker button: everything off, or back to the usual volumes
    var muted: Bool { music == 0 && sound == 0 }
    func toggleMute() { if muted { set(music: 5, sound: 8) } else { set(music: 0, sound: 0) } }
}
