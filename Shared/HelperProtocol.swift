import Foundation
import Security

/// Kimlikler — build.sh içindeki BUNDLE_ID ile aynı olmalı.
enum IDs {
    static let app = "com.savasgul.SimpleCampusProxy"
    static let helper = "com.savasgul.SimpleCampusProxy.Helper"   // launchd etiketi, Mach servisi ve imza kimliği
    static let helperPlist = helper + ".plist"
}

/// Uygulama ↔ yardımcı servis arasındaki XPC arayüzü.
/// Yanıt: nil = başarılı, aksi hâlde hata açıklaması.
@objc(ProxyHelperProtocol) protocol ProxyHelperProtocol {
    func setAutoProxy(_ service: String, url: String, withReply reply: @escaping (String?) -> Void)
    func setManualProxy(_ service: String, httpHost: String, httpPort: Int,
                        httpsHost: String, httpsPort: Int, bypass: [String],
                        withReply reply: @escaping (String?) -> Void)
    func disableProxies(_ service: String, withReply reply: @escaping (String?) -> Void)
}

/// Çalışan programın imzasındaki Team ID.
func ownTeamID() -> String? {
    var code: SecCode?
    guard SecCodeCopySelf([], &code) == errSecSuccess, let code else { return nil }
    var staticCode: SecStaticCode?
    guard SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode else { return nil }
    var info: CFDictionary?
    guard SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
          let dict = info as? [String: Any] else { return nil }
    return dict[kSecCodeInfoTeamIdentifier as String] as? String
}

/// Karşı tarafın bizim ekibimizce imzalanmış belirli bir program olmasını şart koşar.
func codeRequirement(identifier: String, teamID: String) -> String {
    "identifier \"\(identifier)\" and anchor apple generic and certificate leaf[subject.OU] = \"\(teamID)\""
}
