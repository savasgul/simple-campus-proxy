// Simple Campus Proxy — kampüs proxy'sini menü çubuğundan açıp kapatan minik uygulama.
// Sol tık: aç/kapa   •   Sağ tık: menü (Ayarlar, girişte başlat, çıkış)

import Cocoa
import SwiftUI
import ServiceManagement
import LocalAuthentication

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let menu = NSMenu()
    var timer: Timer?
    var config = ProxyConfig()
    var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard isInApplicationsFolder() else { return }
        buildMainMenu()
        let firstRun = ProxyConfig.load() == nil
        if let saved = ProxyConfig.load() {
            config = saved
        } else {
            importSystemSettings(into: &config)
        }

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(clicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        menu.delegate = self
        refresh()
        // Ayarlar'dan elle değiştirilirse de simge güncel kalsın.
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        if firstRun { openSettings() }
    }

    /// Yardımcı servis kaydı uygulamanın bulunduğu yere bağlıdır; DMG'den, İndirilenler'den ya da
    /// App Translocation altından çalışırsa kayıt silinen/kalkan bir yolu gösterir ve yardımcı başlatılamaz.
    func isInApplicationsFolder() -> Bool {
        let url = Bundle.main.bundleURL.resolvingSymlinksInPath()
        if url.path.hasPrefix("/Applications/") { return true }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = String(localized: "Move Simple Campus Proxy to the Applications folder")
        let folder = url.deletingLastPathComponent().path
        alert.informativeText = String(localized: "The app is running from “\(folder)”. Its helper service only works when the app is in the Applications folder. Drag the app to Applications, then open it from there.")
        alert.addButton(withTitle: String(localized: "Quit"))
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
        NSApp.terminate(nil)
        return false
    }

    // Metin alanlarında ⌘C/⌘V/⌘Z çalışsın diye (menü çubuğu uygulamalarında ana menü yoktur).
    func buildMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: String(localized: "Settings…"), action: #selector(openSettings), keyEquivalent: ",")
        appMenu.addItem(withTitle: String(localized: "Close Window"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        appMenu.addItem(withTitle: String(localized: "Quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)

        let editItem = NSMenuItem()
        let edit = NSMenu(title: String(localized: "Edit"))
        edit.addItem(withTitle: String(localized: "Undo"), action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: String(localized: "Redo"), action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: String(localized: "Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: String(localized: "Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: String(localized: "Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: String(localized: "Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)
        NSApp.mainMenu = main
    }

    func refresh() {
        let on = proxyIsOn(config)
        guard let button = statusItem.button else { return }
        button.image = statusImage(on: on, label: config.label)
        button.title = ""
        button.imagePosition = .imageOnly
        let name = config.displayName
        button.toolTip = on
            ? String(localized: "\(name) proxy is ON — click to turn it off")
            : String(localized: "\(name) proxy is OFF — click to turn it on")
    }

    @objc func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            toggle()
        }
    }

    @objc func toggle() {
        let target = !proxyIsOn(config)
        let context = LAContext()
        context.localizedFallbackTitle = String(localized: "Use Password")
        var error: NSError?
        // Touch ID; parmak izi yoksa/kullanılamıyorsa Mac giriş şifresine düşer.
        guard config.requireTouchID,
              context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            apply(target)
            return
        }
        let label = config.label
        let reason = target
            ? String(localized: "turn on the \(label) proxy")
            : String(localized: "turn off the \(label) proxy")
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, _ in
            DispatchQueue.main.async {
                if success { self.apply(target) }
            }
        }
    }

    func apply(_ target: Bool) {
        switch setProxy(target, config) {
        case .ok:
            break
        case .needsApproval:
            askForHelperApproval()
        case .failed(let detail):
            showAlert(String(localized: "Could not change the proxy setting"),
                      String(localized: "Check the details in Settings and try again.\n\n\(detail)"))
        }
        refresh()
    }

    func askForHelperApproval() {
        let alert = NSAlert()
        alert.messageText = String(localized: "Allow the helper service")
        alert.informativeText = String(localized: "Simple Campus Proxy uses a small helper to change network settings without asking for your Mac administrator password every time. Turn on “Simple Campus Proxy” under System Settings › General › Login Items & Extensions, then try again.")
        alert.addButton(withTitle: String(localized: "Open System Settings"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            HelperClient.shared.openApprovalSettings()
        }
    }

    func showAlert(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    // MARK: Menü
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let on = proxyIsOn(config)

        let header = NSMenuItem(title: config.displayName, action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        let status = NSMenuItem(title: on ? String(localized: "Proxy: ON") : String(localized: "Proxy: OFF"),
                                action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)

        let toggleItem = NSMenuItem(title: on ? String(localized: "Turn Proxy Off") : String(localized: "Turn Proxy On"),
                                    action: #selector(toggle), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)

        menu.addItem(.separator())

        let settings = NSMenuItem(title: String(localized: "Settings…"), action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)

        let login = NSMenuItem(title: String(localized: "Launch at Login"), action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)

        menu.addItem(.separator())
        let uninstallItem = NSMenuItem(title: String(localized: "Uninstall…"), action: #selector(uninstall), keyEquivalent: "")
        uninstallItem.target = self
        menu.addItem(uninstallItem)
        menu.addItem(NSMenuItem(title: String(localized: "Quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    // MARK: Kaldırma
    /// Proxy'yi kapatır, yardımcı servis ve giriş öğesi kayıtlarını, ayarları siler; uygulamayı Çöp'e taşır.
    /// Yalnızca uygulamayı silmek yardımcı kaydını geride bırakır (bkz. CLAUDE.md, bilinen tuzaklar).
    @objc func uninstall() {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = String(localized: "Uninstall Simple Campus Proxy?")
        alert.informativeText = String(localized: "This turns off the proxy, removes the helper service, the login item and your settings, and moves the app to the Trash.")
        alert.addButton(withTitle: String(localized: "Uninstall"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        timer?.invalidate()
        var problems: [String] = []
        let helper = HelperClient.shared

        // setProxy() kullanılmıyor: yardımcı kayıtlı değilse onu yeniden kurardı.
        if proxyIsOn(config) {
            let service = config.service
            let e = helper.state == .enabled
                ? helper.call { p, r in p.disableProxies(service, withReply: r) }
                : String(localized: "The helper service is not enabled.")
            if let e {
                problems.append(String(localized: "The proxy could not be turned off: \(e) You can turn it off in System Settings › Network."))
            }
        }
        if let e = helper.uninstall() {
            problems.append(String(localized: "Could not remove the helper service: \(e)"))
        }
        if let e = setLaunchAtLogin(false) {
            problems.append(String(localized: "Could not set launch at login: \(e)"))
        }
        UserDefaults.standard.removePersistentDomain(forName: IDs.app)

        let earlier = problems
        NSWorkspace.shared.recycle([Bundle.main.bundleURL]) { _, error in
            DispatchQueue.main.async {
                var all = earlier
                if let error {
                    all.append(String(localized: "The app could not be moved to the Trash: \(error.localizedDescription) Drag it to the Trash yourself."))
                }
                if !all.isEmpty {
                    self.showAlert(String(localized: "Uninstall finished with problems"), all.joined(separator: "\n\n"))
                }
                NSApp.terminate(nil)
            }
        }
    }

    @objc func toggleLogin() {
        if let e = setLaunchAtLogin(SMAppService.mainApp.status != .enabled) {
            showAlert(String(localized: "Could not set the login item"), e)
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) -> String? {
        let isEnabled = SMAppService.mainApp.status == .enabled
        guard enabled != isEnabled else { return nil }
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    // MARK: Ayarlar
    @objc func openSettings() {
        let model = SettingsModel(config: config, launchAtLogin: SMAppService.mainApp.status == .enabled)
        model.onSave = { [weak self] new, login in self?.saveSettings(new, launchAtLogin: login) }
        model.onClose = { [weak self] in self?.settingsWindow?.close() }
        let host = NSHostingController(rootView: SettingsView(model: model))

        if let w = settingsWindow {
            w.contentViewController = host
        } else {
            let w = NSWindow(contentViewController: host)
            w.title = String(localized: "Simple Campus Proxy Settings")
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            settingsWindow = w
        }
        settingsWindow?.center()
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    /// Hata yoksa nil döner ve pencere kapanır.
    func saveSettings(_ new: ProxyConfig, launchAtLogin: Bool) -> String? {
        if let e = new.validate() { return e }
        let old = config
        let proxyChanged = !old.sameProxy(as: new)
        let wasOn = proxyIsOn(old)

        config = new
        new.save()

        var problems: [String] = []
        // Proxy açıkken ayarları değişirse: eskisini kapat, yenisiyle aç.
        if proxyChanged && wasOn {
            _ = setProxy(false, old)
            if case .failed(let e) = setProxy(true, new) {
                problems.append(String(localized: "Settings were saved, but the proxy could not be turned on with the new settings: \(e)"))
            }
        }
        if let e = setLaunchAtLogin(launchAtLogin) {
            problems.append(String(localized: "Could not set launch at login: \(e)"))
        }
        refresh()
        return problems.isEmpty ? nil : problems.joined(separator: "\n")
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
