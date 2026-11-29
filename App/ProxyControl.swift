import Foundation

func proxyIsOn(_ c: ProxyConfig) -> Bool {
    let cmd = c.mode == .auto ? "-getautoproxyurl" : "-getwebproxy"
    return field("Enabled", in: run(networksetup, [cmd, c.service]).output) == "Yes"
}

enum ImportResult { case auto, manual, nothing }

/// Sistemde o servis için kayıtlı proxy ayarlarını config'e aktarır.
/// Hem PAC hem manuel sunucu kayıtlıysa etkin olan seçilir; ikisi de kapalıysa PAC.
@discardableResult
func importSystemSettings(into c: inout ProxyConfig) -> ImportResult {
    let auto = run(networksetup, ["-getautoproxyurl", c.service]).output
    let web = run(networksetup, ["-getwebproxy", c.service]).output
    let pac = field("URL", in: auto).flatMap { $0 == "(null)" || $0.isEmpty ? nil : $0 }
    let manualHost = field("Server", in: web).flatMap { $0.isEmpty ? nil : $0 }
    let preferManual = manualHost != nil
        && (pac == nil || (field("Enabled", in: web) == "Yes" && field("Enabled", in: auto) != "Yes"))

    if let pac, !preferManual {
        c.mode = .auto
        c.pacURL = pac
        return .auto
    }
    if let host = manualHost {
        c.mode = .manual
        c.httpHost = host
        c.httpPort = field("Port", in: web) ?? c.httpPort
        let sec = run(networksetup, ["-getsecurewebproxy", c.service]).output
        let sHost = field("Server", in: sec) ?? ""
        let sPort = field("Port", in: sec) ?? ""
        c.sameForHTTPS = sHost.isEmpty || (sHost == host && sPort == c.httpPort)
        if !c.sameForHTTPS { c.httpsHost = sHost; c.httpsPort = sPort }
        let bp = run(networksetup, ["-getproxybypassdomains", c.service]).output
        if !bp.contains("There aren't any") {
            c.bypass = bp.split(separator: "\n").joined(separator: ", ")
        }
        return .manual
    }
    return .nothing
}

enum ProxyResult {
    case ok
    case needsApproval
    case failed(String)
}

/// Proxy'yi yardımcı servis aracılığıyla açar/kapatır.
func setProxy(_ on: Bool, _ c: ProxyConfig) -> ProxyResult {
    let helper = HelperClient.shared
    switch helper.install() {
    case .enabled: break
    case .requiresApproval: return .needsApproval
    case .notInstalled:
        return .failed(helper.lastError ?? String(localized: "The helper service could not be installed."))
    }

    let error: String?
    if !on {
        error = helper.call { p, r in p.disableProxies(c.service, withReply: r) }
    } else if c.mode == .auto {
        error = helper.call { p, r in p.setAutoProxy(c.service, url: c.pacURL, withReply: r) }
    } else {
        error = helper.call { p, r in
            p.setManualProxy(c.service,
                             httpHost: c.httpHost, httpPort: Int(c.httpPort) ?? 0,
                             httpsHost: c.effectiveHTTPSHost, httpsPort: Int(c.effectiveHTTPSPort) ?? 0,
                             bypass: c.bypassList, withReply: r)
        }
    }
    return error.map { .failed($0) } ?? .ok
}
