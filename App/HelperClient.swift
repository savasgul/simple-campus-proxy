import Foundation
import ServiceManagement

enum HelperState {
    case enabled, requiresApproval, notInstalled
}

/// Yardımcı servisi kaydeder ve XPC ile konuşur.
final class HelperClient {
    static let shared = HelperClient()
    let service = SMAppService.daemon(plistName: IDs.helperPlist)
    private(set) var lastError: String?

    var state: HelperState {
        switch service.status {
        case .enabled: return .enabled
        case .requiresApproval: return .requiresApproval
        default: return .notInstalled
        }
    }

    /// Kayıtlı değilse kaydeder (macOS "arka plan öğesi eklendi" bildirimi gösterir).
    @discardableResult
    func install() -> HelperState {
        if state == .notInstalled {
            do { try service.register(); lastError = nil }
            catch { lastError = error.localizedDescription }
        }
        return state
    }

    /// Kaydı siler. Hata yoksa nil.
    func uninstall() -> String? {
        guard service.status == .enabled || service.status == .requiresApproval else { return nil }
        do { try service.unregister(); return nil }
        catch { return error.localizedDescription }
    }

    func openApprovalSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    /// Yanıtı bekleme süresi. networksetup birkaç saniyede biter; yardımcı hiç başlatılamıyorsa
    /// (ör. kayıt silinmiş/taşınmış bir uygulamayı gösteriyorsa) launchd mesajı süresiz bekletir.
    static let timeout: TimeInterval = 10

    /// İlk gelen sonuç (yanıt, hata ya da zaman aşımı) geçerli; sonrakiler yok sayılır.
    private final class Box {
        private let lock = NSLock()
        private var done = false
        private var stored: String?
        let semaphore = DispatchSemaphore(value: 0)

        var value: String? { lock.lock(); defer { lock.unlock() }; return stored }

        func finish(_ v: String?) {
            lock.lock(); defer { lock.unlock() }
            guard !done else { return }
            done = true
            stored = v
            semaphore.signal()
        }
    }

    /// Yardımcıya çağrı yapar ve en fazla `timeout` saniye bekler. nil = başarılı.
    func call(_ body: (ProxyHelperProtocol, @escaping (String?) -> Void) -> Void) -> String? {
        let c = NSXPCConnection(machServiceName: IDs.helper, options: .privileged)
        c.remoteObjectInterface = NSXPCInterface(with: ProxyHelperProtocol.self)
        // Karşıdaki servisin gerçekten bizim yardımcımız olduğunu doğrula.
        if let team = ownTeamID() {
            c.setCodeSigningRequirement(codeRequirement(identifier: IDs.helper, teamID: team))
        }
        c.resume()
        defer { c.invalidate() }

        let noResponse = String(localized: "The helper service did not respond. Make sure Simple Campus Proxy is in the Applications folder. If the problem continues, choose Uninstall… from the menu, then open the app again.")
        let result = Box()
        // Eşzamanlı proxy yerine asenkron proxy + semafor: yanıt gelmezse uygulama donmasın.
        // XPC yanıtları ana kuyruk dışında geldiği için ana iş parçacığında beklemek kilitlenmez.
        let proxy = c.remoteObjectProxyWithErrorHandler { error in
            result.finish(error.localizedDescription)
        } as? ProxyHelperProtocol
        guard let proxy else { return noResponse }
        body(proxy) { reply in result.finish(reply) }
        _ = result.semaphore.wait(timeout: .now() + Self.timeout)
        result.finish(noResponse)   // süre dolduysa bu sonuç geçerli olur
        return result.value
    }
}
