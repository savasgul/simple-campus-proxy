import Foundation

let networksetup = "/usr/sbin/networksetup"

@discardableResult
func run(_ path: String, _ args: [String]) -> (status: Int32, output: String) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = args
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = pipe
    do { try p.run() } catch { return (-1, "\(error)") }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return (p.terminationStatus, String(data: data, encoding: .utf8) ?? "")
}

/// "Anahtar: değer" satırından değeri okur (networksetup çıktısı için).
func field(_ key: String, in output: String) -> String? {
    for line in output.split(separator: "\n") where line.hasPrefix(key + ": ") {
        return String(line.dropFirst(key.count + 2)).trimmingCharacters(in: .whitespaces)
    }
    return nil
}

func listNetworkServices() -> [String] {
    run(networksetup, ["-listallnetworkservices"]).output
        .split(separator: "\n")
        .dropFirst() // "An asterisk (*) denotes..." satırı
        .map { $0.hasPrefix("*") ? String($0.dropFirst()) : String($0) }
}

/// Girdi doğrulama — hem uygulama hem yardımcı servis kullanır.
enum Validate {
    static func matches(_ s: String, _ pattern: String) -> Bool {
        s.range(of: pattern, options: .regularExpression) != nil
    }
    static func pacURL(_ s: String) -> Bool {
        s.count <= 2048 && matches(s, #"^https?://[A-Za-z0-9.-]+(:[0-9]{1,5})?(/[A-Za-z0-9._~/%&=+?@-]*)?$"#)
    }
    static func host(_ s: String) -> Bool { s.count <= 253 && matches(s, #"^[A-Za-z0-9.-]+$"#) }
    static func port(_ p: Int) -> Bool { (1...65535).contains(p) }
    static func bypass(_ s: String) -> Bool { s.count <= 253 && matches(s, #"^[A-Za-z0-9.*/_:-]+$"#) }
    static func service(_ s: String) -> Bool { listNetworkServices().contains(s) }
}
