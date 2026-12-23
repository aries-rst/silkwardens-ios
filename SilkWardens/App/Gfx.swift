import ImageIO
import SwiftUI

/// One picture or one frame of a sheet, ready for the canvas
struct Pic { let image: Image; let w, h: CGFloat }

/// Pictures from Res/img; sheets are cut into frames once
enum Gfx {
    private struct Key: Hashable { let name: String; let x, y, w, h: Int }
    private static var sheets = [String: CGImage](), frames = [Key: Pic](), missing = Set<String>(), loading = Set<String>()

    private static func read(_ name: String) -> CGImage? {
        for e in ["webp", "jpg"] {
            let u = Files.dir.appendingPathComponent("\(name).\(e)")
            if let s = CGImageSourceCreateWithURL(u as CFURL, nil), let i = CGImageSourceCreateImageAtIndex(s, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) { return i }
        }
        return nil
    }
    static func sheet(_ name: String) -> CGImage? {
        if let s = sheets[name] { return s }
        if missing.contains(name) { return nil }
        guard let i = read(name) else { missing.insert(name); return nil }
        sheets[name] = i; return i
    }
    /// decodes big sheets off the main thread, so that a new enemy does not make the battle stutter
    static func preload(_ names: [String]) {
        let list = names.filter { sheets[$0] == nil && !missing.contains($0) && !loading.contains($0) }
        if list.isEmpty { return }
        loading.formUnion(list)
        DispatchQueue.global(qos: .userInitiated).async {
            for n in list { let i = read(n); DispatchQueue.main.async { loading.remove(n); if let i = i { if sheets[n] == nil { sheets[n] = i } } else { missing.insert(n) } } }
        }
    }
    static func free() { sheets = sheets.filter { $0.key.hasPrefix("w_") || $0.key.hasPrefix("chest") }; frames = frames.filter { sheets[$0.key.name] != nil } }
    static func cut(_ name: String, _ x: Int, _ y: Int, _ w: Int, _ h: Int) -> Pic? {
        let k = Key(name: name, x: x, y: y, w: w, h: h)
        if let f = frames[k] { return f }
        guard let s = sheet(name), let c = s.cropping(to: CGRect(x: x, y: y, width: w, height: h)) else { return nil }
        let p = Pic(image: Image(decorative: c, scale: 1), w: CGFloat(w), h: CGFloat(h)); frames[k] = p; return p
    }
    static func whole(_ name: String) -> Pic? { guard let s = sheet(name) else { return nil }; return cut(name, 0, 0, s.width, s.height) }
    /// frame i of a horizontal strip of n frames
    static func strip(_ name: String, _ i: Int, _ n: Int) -> Pic? { guard let s = sheet(name) else { return nil }; let w = s.width / n; return cut(name, i * w, 0, w, s.height) }

    private static var hexes = [String: Color]()
    static func hex(_ s: String) -> Color {
        if let c = hexes[s] { return c }
        let v = Int(s.dropFirst(), radix: 16) ?? 0xffa030
        let c = Color(.sRGB, red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255, opacity: 1); hexes[s] = c; return c
    }
    static func rgba(_ r: Double, _ g: Double, _ b: Double, _ a: Double) -> Color { Color(.sRGB, red: r / 255, green: g / 255, blue: b / 255, opacity: min(max(a, 0), 1)) }
}
