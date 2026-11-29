// Simple Campus Proxy yardımcı servisi.
// launchd tarafından root olarak, ihtiyaç olduğunda başlatılır; yalnızca ağ servisinin
// proxy ayarlarını değiştirir. Sadece aynı ekipçe imzalanmış Simple Campus Proxy bağlanabilir.

import Foundation

final class Helper: NSObject, NSXPCListenerDelegate, ProxyHelperProtocol {
    let teamID = ownTeamID()
    let queue = DispatchQueue(label: "helper.work")
    var lastActivity = Date()

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection c: NSXPCConnection) -> Bool {
        guard let teamID else { return false }   // imzasız derlemede kimseyi kabul etme
        c.setCodeSigningRequirement(codeRequirement(identifier: IDs.app, teamID: teamID))
        c.exportedInterface = NSXPCInterface(with: ProxyHelperProtocol.self)
        c.exportedObject = self
        c.resume()
        return true
    }

    /// networksetup çalıştırır; hata varsa çıktıyı döner.
    private func ns(_ args: [String]) -> String? {
        let r = run(networksetup, args)
        if r.status != 0 || r.output.contains("** Error") {
            return "networksetup \(args.first ?? ""): \(r.output.trimmingCharacters(in: .whitespacesAndNewlines))"
        }
        return nil
    }

    private func perform(_ steps: [[String]]) -> String? {
        for s in steps { if let e = ns(s) { return e } }
        return nil
    }

    private func work(_ reply: @escaping (String?) -> Void, _ body: () -> String?) {
        queue.sync {
            lastActivity = Date()
            reply(body())
        }
    }

    func setAutoProxy(_ service: String, url: String, withReply reply: @escaping (String?) -> Void) {
        work(reply) {
            guard Validate.service(service) else { return "invalid service" }
            guard Validate.pacURL(url) else { return "invalid PAC URL" }
            return perform([
                ["-setwebproxystate", service, "off"],
                ["-setsecurewebproxystate", service, "off"],
                ["-setautoproxyurl", service, url],
                ["-setautoproxystate", service, "on"],
            ])
        }
    }

    func setManualProxy(_ service: String, httpHost: String, httpPort: Int,
                        httpsHost: String, httpsPort: Int, bypass: [String],
                        withReply reply: @escaping (String?) -> Void) {
        work(reply) {
            guard Validate.service(service) else { return "invalid service" }
            guard Validate.host(httpHost), Validate.port(httpPort),
                  Validate.host(httpsHost), Validate.port(httpsPort) else { return "invalid host/port" }
            guard bypass.count <= 100, bypass.allSatisfy(Validate.bypass) else { return "invalid bypass list" }
            return perform([
                ["-setautoproxystate", service, "off"],
                ["-setwebproxy", service, httpHost, String(httpPort)],
                ["-setsecurewebproxy", service, httpsHost, String(httpsPort)],
                ["-setproxybypassdomains", service] + (bypass.isEmpty ? ["Empty"] : bypass),
                ["-setwebproxystate", service, "on"],
                ["-setsecurewebproxystate", service, "on"],
            ])
        }
    }

    func disableProxies(_ service: String, withReply reply: @escaping (String?) -> Void) {
        work(reply) {
            guard Validate.service(service) else { return "invalid service" }
            return perform([
                ["-setautoproxystate", service, "off"],
                ["-setwebproxystate", service, "off"],
                ["-setsecurewebproxystate", service, "off"],
            ])
        }
    }
}

// Önceki sürümlerin kurduğu sudoers kurallarını temizle (artık gerekmiyor).
for legacy in ["/etc/sudoers.d/adu-proxy", "/etc/sudoers.d/simple-campus-proxy"] {
    try? FileManager.default.removeItem(atPath: legacy)
}

let helper = Helper()
let listener = NSXPCListener(machServiceName: IDs.helper)
listener.delegate = helper
listener.resume()

// Bir dakika boşta kalınca çık; launchd gerektiğinde yeniden başlatır.
// (Uygulama güncellenince yeni yardımcı sürümü de böylece devreye girer.)
let idleTimer = DispatchSource.makeTimerSource(queue: helper.queue)
idleTimer.schedule(deadline: .now() + 15, repeating: 15)
idleTimer.setEventHandler {
    if Date().timeIntervalSince(helper.lastActivity) > 60 { exit(0) }
}
idleTimer.resume()

dispatchMain()
