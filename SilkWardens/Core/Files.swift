import Foundation

enum Files {
    static let dir: URL = {
        if let p = ProcessInfo.processInfo.environment["RES_DIR"] { return URL(fileURLWithPath: p) }
        return Bundle.main.resourceURL!
    }()
    static func data(_ name: String) -> Data { (try? Data(contentsOf: dir.appendingPathComponent(name))) ?? Data() }
}
