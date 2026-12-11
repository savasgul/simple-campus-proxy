import SwiftUI
import AppKit
import Combine

final class SettingsModel: ObservableObject {
    @Published var draft: ProxyConfig
    @Published var launchAtLogin: Bool
    @Published var error: String?
    @Published var notice: String?      // "Sistemden Al" sonucu gibi bilgi mesajları
    @Published var helperState = HelperClient.shared.state
    let services: [String]

    var onSave: (ProxyConfig, Bool) -> String? = { _, _ in nil }
    var onClose: () -> Void = {}

    init(config: ProxyConfig, launchAtLogin: Bool) {
        draft = config
        self.launchAtLogin = launchAtLogin
        var list = listNetworkServices()
        if !list.contains(config.service) { list.insert(config.service, at: 0) }
        services = list
    }

    func importFromSystem() {
        error = nil
        let service = draft.service
        switch importSystemSettings(into: &draft) {
        case .auto:
            notice = String(localized: "Imported the automatic proxy (PAC) address saved for \(service).")
        case .manual:
            notice = String(localized: "Imported the manual proxy server saved for \(service).")
        case .nothing:
            notice = String(localized: "No proxy settings are saved for \(service).")
        }
    }

    func refreshHelper() {
        let s = HelperClient.shared.state
        if s != helperState { helperState = s }
    }

    func installHelper() {
        HelperClient.shared.install()
        refreshHelper()
        if helperState == .requiresApproval { HelperClient.shared.openApprovalSettings() }
        if helperState == .notInstalled, let e = HelperClient.shared.lastError { error = e }
    }

    func save() {
        notice = nil
        error = onSave(draft, launchAtLogin)
        if error == nil { onClose() }
    }
}

struct SettingsView: View {
    @ObservedObject var model: SettingsModel
    private let timer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("University") {
                    TextField("University name", text: $model.draft.universityName,
                              prompt: Text("e.g. Aydın Adnan Menderes University"))
                    TextField("Menu bar label", text: $model.draft.shortName, prompt: Text("e.g. ADÜ"))
                    LabeledContent("Preview") {
                        HStack(spacing: 12) {
                            Image(nsImage: statusImage(on: true, label: previewLabel))
                            Image(nsImage: statusImage(on: false, label: previewLabel))
                        }
                    }
                }

                Section {
                    Picker("Network service", selection: $model.draft.service) {
                        ForEach(model.services, id: \.self) { Text(verbatim: $0).tag($0) }
                    }
                    Picker("Proxy type", selection: $model.draft.mode) {
                        Text("Automatic (PAC file)").tag(ProxyMode.auto)
                        Text("Manual (server and port)").tag(ProxyMode.manual)
                    }
                    .pickerStyle(.radioGroup)
                } header: {
                    Text("Connection")
                } footer: {
                    Text("Safari does not ask for the proxy username and password. If your proxy requires them, enter them once in System Settings › Network › your connection › Details › Proxies, under Web proxy (HTTP) and Secure web proxy (HTTPS) (their switches can stay off); macOS keeps them in Keychain. This app does not store them.")
                        .font(.caption).foregroundStyle(.secondary)
                }

                if model.draft.mode == .auto {
                    Section {
                        TextField("PAC address", text: $model.draft.pacURL,
                                  prompt: Text(verbatim: "https://…/proxy.pac"))
                    } header: {
                        Text("Automatic proxy configuration")
                    } footer: {
                        Text("Usually listed on your university's IT page as the “proxy.pac” or “wpad.dat” address.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } else {
                    Section {
                        HStack {
                            TextField("HTTP server", text: $model.draft.httpHost,
                                      prompt: Text(verbatim: "proxy.university.edu"))
                            TextField("Port", text: $model.draft.httpPort).frame(width: 110)
                        }
                        Toggle("Use the same server for HTTPS", isOn: $model.draft.sameForHTTPS)
                        if !model.draft.sameForHTTPS {
                            HStack {
                                TextField("HTTPS server", text: $model.draft.httpsHost)
                                TextField("Port", text: $model.draft.httpsPort).frame(width: 110)
                            }
                        }
                        TextField("Bypass proxy for", text: $model.draft.bypass,
                                  prompt: Text(verbatim: "*.local, 169.254/16"))
                    } header: {
                        Text("Manual proxy")
                    } footer: {
                        Text("Separate addresses with commas.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }

                Section("Behavior") {
                    Toggle("Require Touch ID to toggle", isOn: $model.draft.requireTouchID)
                    Toggle("Launch at login", isOn: $model.launchAtLogin)
                }

                Section {
                    LabeledContent("Status") {
                        switch model.helperState {
                        case .enabled:
                            Label("Enabled", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                        case .requiresApproval:
                            HStack {
                                Label("Waiting for approval", systemImage: "exclamationmark.circle.fill")
                                    .foregroundStyle(.orange)
                                Button("Open System Settings") { HelperClient.shared.openApprovalSettings() }
                            }
                        case .notInstalled:
                            HStack {
                                Text("Not installed").foregroundStyle(.secondary)
                                Button("Install") { model.installHelper() }
                            }
                        }
                    }
                } header: {
                    Text("Helper service")
                } footer: {
                    Text("A small helper changes the network settings on the app's behalf, so you don't have to enter your Mac administrator password each time (this is not the proxy password). It must be allowed once in System Settings › General › Login Items & Extensions.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)

            // Mesajlar form içinde değil, düğmelerin üstünde: form kaydırılsa da hep görünür.
            if let error = model.error {
                messageBar(error, icon: "exclamationmark.triangle.fill", color: .red)
            } else if let notice = model.notice {
                messageBar(notice, icon: "checkmark.circle.fill", color: .green)
            }

            Divider()
            HStack {
                Button("Import from System") { model.importFromSystem() }
                    .help("Fills the form with the proxy settings currently saved for the selected network service.")
                Spacer()
                Button("Cancel") { model.onClose() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") { model.save() }
                    .keyboardShortcut(.defaultAction)
            }
            .padding(12)
        }
        .frame(width: 540, height: windowHeight)
        .onReceive(timer) { _ in model.refreshHelper() }
    }

    /// Formun kaydırmadan sığacağı yükseklik (gruplu Form kendi yüksekliğini bildirmediği için ekran
    /// görüntüsünden ölçülmüş değerler). Görünen içeriğe göre değişir; ekranın kullanılabilir alanıyla sınırlanır.
    private var windowHeight: CGFloat {
        var h: CGFloat = 820                                     // Otomatik (PAC) modu
        if model.draft.mode == .manual {
            h += 90                                              // sunucu, HTTPS anahtarı, bypass + açıklama
            if !model.draft.sameForHTTPS { h += 40 }             // ayrı HTTPS sunucusu satırı
        }
        if model.error != nil || model.notice != nil { h += 40 } // mesaj satırı
        let available = (NSScreen.main?.visibleFrame.height ?? 900) - 40
        return max(480, min(h, available))
    }

    private func messageBar(_ text: String, icon: String, color: Color) -> some View {
        Label(text, systemImage: icon)
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(color.opacity(0.08))
    }

    private var previewLabel: String {
        let l = model.draft.label
        return l.isEmpty ? "?" : String(l.prefix(8))
    }
}
