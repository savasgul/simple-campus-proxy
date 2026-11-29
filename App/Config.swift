import Foundation

enum ProxyMode: String, Codable {
    case auto    // PAC dosyası
    case manual  // HTTP/HTTPS sunucusu
}

/// Kullanıcı ayarları (UserDefaults'ta JSON olarak saklanır).
struct ProxyConfig: Codable, Equatable {
    var universityName = ""
    var shortName = "PROXY"
    var service = "Wi-Fi"
    var mode = ProxyMode.auto
    var pacURL = ""
    var httpHost = ""
    var httpPort = "8080"
    var sameForHTTPS = true
    var httpsHost = ""
    var httpsPort = "8080"
    var bypass = "*.local, 169.254/16"
    var requireTouchID = false

    init() {}

    // Eksik alanlar varsayılanla doldurulur (ileride alan eklenirse eski ayarlar bozulmasın).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = ProxyConfig()
        universityName = try c.decodeIfPresent(String.self, forKey: .universityName) ?? d.universityName
        shortName      = try c.decodeIfPresent(String.self, forKey: .shortName) ?? d.shortName
        service        = try c.decodeIfPresent(String.self, forKey: .service) ?? d.service
        mode           = try c.decodeIfPresent(ProxyMode.self, forKey: .mode) ?? d.mode
        pacURL         = try c.decodeIfPresent(String.self, forKey: .pacURL) ?? d.pacURL
        httpHost       = try c.decodeIfPresent(String.self, forKey: .httpHost) ?? d.httpHost
        httpPort       = try c.decodeIfPresent(String.self, forKey: .httpPort) ?? d.httpPort
        sameForHTTPS   = try c.decodeIfPresent(Bool.self, forKey: .sameForHTTPS) ?? d.sameForHTTPS
        httpsHost      = try c.decodeIfPresent(String.self, forKey: .httpsHost) ?? d.httpsHost
        httpsPort      = try c.decodeIfPresent(String.self, forKey: .httpsPort) ?? d.httpsPort
        bypass         = try c.decodeIfPresent(String.self, forKey: .bypass) ?? d.bypass
        requireTouchID = try c.decodeIfPresent(Bool.self, forKey: .requireTouchID) ?? d.requireTouchID
    }

    // MARK: Kalıcılık
    static let defaultsKey = "config"

    static func load() -> ProxyConfig? {
        guard let json = UserDefaults.standard.string(forKey: defaultsKey),
              let data = json.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(ProxyConfig.self, from: data)
    }

    func save() {
        if let data = try? JSONEncoder().encode(self), let json = String(data: data, encoding: .utf8) {
            UserDefaults.standard.set(json, forKey: Self.defaultsKey)
        }
    }

    // MARK: Türetilen değerler
    var label: String { shortName.trimmingCharacters(in: .whitespaces) }
    var displayName: String {
        let n = universityName.trimmingCharacters(in: .whitespaces)
        return n.isEmpty ? label : n
    }
    var effectiveHTTPSHost: String { sameForHTTPS ? httpHost : httpsHost }
    var effectiveHTTPSPort: String { sameForHTTPS ? httpPort : httpsPort }
    var bypassList: [String] {
        bypass.split(whereSeparator: { $0 == "," || $0.isWhitespace }).map(String.init)
    }

    /// Proxy davranışını etkileyen alanlar aynı mı?
    func sameProxy(as o: ProxyConfig) -> Bool {
        service == o.service && mode == o.mode && pacURL == o.pacURL
            && httpHost == o.httpHost && httpPort == o.httpPort
            && effectiveHTTPSHost == o.effectiveHTTPSHost && effectiveHTTPSPort == o.effectiveHTTPSPort
            && bypassList == o.bypassList
    }

    // MARK: Doğrulama
    /// Hata yoksa nil, varsa kullanıcıya gösterilecek (yerelleştirilmiş) mesaj.
    func validate() -> String? {
        if label.isEmpty { return String(localized: "The menu bar label cannot be empty.") }
        if label.count > 8 { return String(localized: "The menu bar label can be at most 8 characters.") }
        if label.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) {
            return String(localized: "The menu bar label contains an invalid character.")
        }
        if !Validate.service(service) {
            return String(localized: "The selected network service (\(service)) was not found on this Mac.")
        }
        switch mode {
        case .auto:
            if !Validate.pacURL(pacURL) {
                return String(localized: "The PAC address is not valid. Example: https://proxy.university.edu/proxy.pac")
            }
        case .manual:
            if let e = checkHost(httpHost, httpPort, "HTTP") { return e }
            if !sameForHTTPS, let e = checkHost(httpsHost, httpsPort, "HTTPS") { return e }
            if let bad = bypassList.first(where: { !Validate.bypass($0) }) {
                return String(localized: "Invalid entry in the bypass list: \(bad)")
            }
        }
        return nil
    }

    private func checkHost(_ host: String, _ port: String, _ name: String) -> String? {
        if !Validate.host(host) { return String(localized: "The \(name) server address is not valid.") }
        guard let p = Int(port), Validate.port(p) else {
            return String(localized: "The \(name) port must be between 1 and 65535.")
        }
        return nil
    }
}
