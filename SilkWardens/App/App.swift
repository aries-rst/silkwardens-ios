import SwiftUI
import UIKit

/// Texts of the interface: Russian, Uzbek, English
enum Str {
    static let langs = [("ru", "Русский"), ("uz", "O'zbekcha"), ("en", "English")]
    static var lang = "en"
    private static let all: [String: [String: Any]] = Dictionary(uniqueKeysWithValues: langs.map { ($0.0, (try? JSONSerialization.jsonObject(with: Files.data("strings_\($0.0).json"))) as? [String: Any] ?? [:]) })
    static func t(_ k: String) -> String { all[lang]?[k] as? String ?? all["ru"]?[k] as? String ?? k }
    static func list(_ k: String) -> [String] { all[lang]?[k] as? [String] ?? [] }
    static func num(_ v: Double, _ digits: Int = 1) -> String {
        let r = String(format: "%.\(digits)f", v), s = r.contains(".") ? String(r.reversed().drop { $0 == "0" }.reversed()) : r, c = s.hasSuffix(".") ? String(s.dropLast()) : s
        return lang == "en" ? c : c.replacingOccurrences(of: ".", with: ",")
    }
    static func city(_ n: Int) -> String { let c = list("cities"); return n >= 1 && n <= c.count ? c[n - 1] : "\(n)" }
    static func weapon(_ t: String, _ k: String) -> String { Str.t("w_\(t)_\(k)") }
    static func about(_ t: String, _ k: String) -> String { Str.t("d_\(t)_\(k)") }
}

enum Page { case splash, lang, camp, battle }

final class App: ObservableObject {
    let audio = Audio(), meta: Meta
    private(set) var premium: Premium!
    private(set) var screen = Page.splash
    private(set) var battle: BattleCtl?
    var city = 1, diff = "normal"
    private(set) var toastText: String?
    private var front = false

    init() {
        let u = UserDefaults.standard
        meta = Meta(u.data(forKey: "save")) { u.set($0, forKey: "save") }
        let phone = String((Locale.preferredLanguages.first ?? "en").prefix(2)); Str.lang = u.string(forKey: "lang") ?? (["ru", "uz"].contains(phone) ? phone : "en")
        premium = Premium(self); city = meta.lastOpen
    }
    func changed() { objectWillChange.send() }
    func show(_ p: Page) { screen = p; changed() }
    func start() { DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { if self.screen == .splash { self.audio.setTrack("camp"); self.show(UserDefaults.standard.string(forKey: "lang") == nil ? .lang : .camp) } } }
    func setLang(_ l: String) { Str.lang = l; UserDefaults.standard.set(l, forKey: "lang"); audio.play("select"); if screen == .lang { show(.camp) } else { changed() } }
    func toast(_ s: String) { toastText = s; changed(); DispatchQueue.main.asyncAfter(deadline: .now() + 2) { if self.toastText == s { self.toastText = nil; self.changed() } } }

    func play() {
        guard meta.isOpen(city, diff) else { return }
        audio.play("start"); battle = BattleCtl(self, city, diff); audio.setTrack("camp"); show(.battle)
    }
    func playSiege() {
        guard meta.siegeOpen else { return }
        audio.play("start"); battle = BattleCtl(self, Meta.SIEGE_CITY, "normal", siege: true); audio.setTrack("camp"); show(.battle)
    }
    /// back to the camp; every third battle ends with an interstitial
    func leave(next: Bool) {
        let n = meta.countBattle(), watched = battle?.doubled ?? false; battle?.stop()
        AdManager.afterBattle(n, skip: watched) {
            self.battle = nil; Gfx.free(); if next { self.city = min(self.city + 1, TD.level.levels) }
            if !self.meta.isOpen(self.city, self.diff) { self.diff = "normal" }
            self.audio.setQuiet(false); self.audio.setTrack("camp"); self.show(.camp)
        }
    }
    func onFront(_ v: Bool) { front = v; audio.onFront(v); if !v { battle?.background() } }
    func share(_ text: String) {
        guard let vc = AdManager.topVC() else { return }
        let a = UIActivityViewController(activityItems: [text + "\nhttps://arestilabs.com"], applicationActivities: nil)
        a.popoverPresentationController?.sourceView = vc.view; vc.present(a, animated: true)
    }
    func openSite(_ page: String = "") { UIApplication.shared.open(URL(string: "https://arestilabs.com" + page)!) }
}

@main
struct SilkWardensApp: SwiftUI.App {
    @StateObject private var app = App()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            Root(app: app).preferredColorScheme(.dark).statusBarHidden(true).persistentSystemOverlays(.hidden)
                .onAppear { app.premium.start(); app.onFront(true); app.start(); AdManager.start(app); Shots.run(app) }
        }.onChange(of: phase) { p in if p == .active { app.onFront(true); AdManager.start(app) } else { app.onFront(false) } }
    }
}

struct Root: View {
    @ObservedObject var app: App
    var body: some View {
        ZStack {
            if app.screen == .battle { Color.black.ignoresSafeArea() } else { CampScene().ignoresSafeArea() }
            switch app.screen {
            case .splash:
                VStack(spacing: 10) {
                    PicView("fort").frame(height: 130)
                    Title(Str.t("title"), 32).multilineTextAlignment(.center); Txt("ARESTI Labs", 16, Pal.sand)
                }.padding()
            case .lang:
                VStack(spacing: 12) { PicView("fort").frame(height: 90); ForEach(Str.langs, id: \.0) { l in Btn(l.1, .brown, size: 19, minH: 48) { app.setLang(l.0) }.frame(width: 260) } }.environment(\.camp, true)
            case .camp: CampView(app: app)
            case .battle: if let b = app.battle { BattleView(app: app, ctl: b).id(ObjectIdentifier(b)) }
            }
            if let t = app.toastText { Txt(t, 16, .white, .bold).padding(.horizontal, 18).padding(.vertical, 11).background(Capsule().fill(Color.black.opacity(0.85))).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 60).allowsHitTesting(false) }
        }
    }
}
