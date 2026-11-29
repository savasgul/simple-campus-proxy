# Simple Campus Proxy

A tiny macOS menu bar app that turns your university's proxy on and off with a single click.

Many universities give access to journals and databases only through a campus proxy. But while that
proxy is on, many desktop AI apps fail to connect. Most of them are built on Chromium (Electron), so
they behave like a browser: their traffic goes through the system proxy, and the campus proxy doesn't
let it through. (Command-line tools that ignore the system proxy usually keep working.) If you search for papers
while working with an AI assistant, you end up opening System Settings over and over: proxy off to talk
to the AI, back on for the next article, off again…

Simple Campus Proxy turns that back-and-forth into a single click in the menu bar: **on** to search and
download papers, **off** to use your AI app.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/menu-bar-dark.png">
    <img src="docs/menu-bar-light.png" width="256" alt="Menu bar icon with the proxy on (green dot) and off (red dot)">
  </picture>
</p>

[Türkçe açıklama aşağıda ↓](#türkçe)

## Features

- **One click:** left-click the menu bar icon to toggle the proxy; right-click (or Control-click) for the menu.
- **Clear status:** a mortarboard icon with your university's short name and a green (on) / red (off) dot.
- **Automatic (PAC) or manual** HTTP/HTTPS proxy, with a bypass list.
- **Import from System:** fills the settings with the proxy already saved on your Mac.
- **No password prompts:** a small, signed helper service changes the network settings, after a one-time approval.
- Optional **Touch ID** confirmation, **launch at login**, and a built-in **Uninstall…** option.
- English and Turkish interface; follows your system language.

<p align="center">
  <img src="docs/settings-en.png" width="380" alt="Settings window: automatic (PAC) proxy">
  &nbsp;
  <img src="docs/settings-manual-en.png" width="380" alt="Settings window: manual proxy">
</p>
<p align="center"><sub>Automatic (PAC) and manual proxy settings</sub></p>

## Requirements

macOS 13 Ventura or later, Apple silicon or Intel.

## Install

1. Download `SimpleCampusProxy-<version>.dmg` from [Releases](../../releases/latest).
2. Open the DMG and drag **Simple Campus Proxy** into **Applications**.
3. Open it from Applications. On first launch the settings window opens: enter your university's name,
   a short menu bar label, and the proxy details (or click **Import from System**), then **Save**.
4. The first time you toggle the proxy, macOS asks you to allow the helper service. Turn on
   **Simple Campus Proxy** in **System Settings › General › Login Items & Extensions**, then click the icon again.

The app is signed with a Developer ID and notarized by Apple.

> The app must run from the Applications folder; it will tell you if it doesn't.

### Proxy username and password

If your university's proxy requires a login, your browser or macOS will ask for it the first time you
connect. That prompt comes from the proxy server, not from this app. macOS can save the credentials in
your Keychain; Simple Campus Proxy never sees or stores them.

## Uninstall

Right-click the menu bar icon and choose **Uninstall…**. This turns the proxy off, removes the helper
service, the login item, and your settings, and moves the app to the Trash. If you only delete the app,
the helper service registration stays on your Mac.

## Security

- The helper service runs as root, but it can only do three things: set an automatic (PAC) proxy, set a
  manual proxy, and turn the proxies off. Every input is validated again in the helper, and
  `networksetup` is called with an argument list, never through a shell.
- The app and the helper check each other's code signature: the helper only accepts connections from this
  app signed by the same team, and the app only talks to a helper with that same signature.
- No `sudo`, no sudoers entries, no AppleScript "with administrator privileges".
- No network access, analytics, or data collection of its own.

## Building from source

```sh
./build.sh            # universal build, signs, installs to /Applications and launches
./build.sh --release  # Developer ID signing, notarization, DMG in build/
```

There is no Xcode project; the script uses `swiftc` directly. Building needs Xcode's command line tools
and an Apple code signing certificate (Apple Development or Developer ID) in your keychain. The helper
deliberately refuses connections from unsigned or ad-hoc signed builds. If you build under your own team,
change `BUNDLE_ID` in `build.sh` and `IDs` in `Shared/HelperProtocol.swift` together.

## License

[MIT](LICENSE) © 2026 Savaş Gül

---

## Türkçe

Üniversitenizin proxy'sini menü çubuğundan tek tıkla açıp kapatan küçük bir macOS uygulaması.

Birçok üniversite dergilere ve veri tabanlarına erişimi yalnızca kampüs proxy'si üzerinden veriyor.
Ama proxy açıkken birçok masaüstü yapay zekâ uygulaması bağlanamıyor. Bunların çoğu Chromium (Electron)
tabanlı olduğu için tarayıcı gibi davranıyor: trafikleri sistem proxy'sinden geçiyor ve kampüs proxy'si
bu bağlantıları geçirmiyor. (Sistem proxy'sini kullanmayan komut satırı araçları genelde etkilenmiyor.)
Makale tararken bir yandan yapay zekâ asistanıyla çalışıyorsanız, Sistem Ayarları'nı tekrar tekrar
açmak zorunda kalıyorsunuz: yapay zekâyı kullanmak için proxy'yi kapat, sonraki makale için yeniden aç,
sonra yine kapat…

Simple Campus Proxy bu gidip gelmeyi menü çubuğunda tek bir tıklamaya indiriyor: makale aramak ve
indirmek için **aç**, yapay zekâ uygulamanızı kullanmak için **kapat**.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/menu-bar-dark.png">
    <img src="docs/menu-bar-light.png" width="256" alt="Menü çubuğu simgesi: proxy açık (yeşil nokta) ve kapalı (kırmızı nokta)">
  </picture>
</p>

### Özellikler

- **Tek tık:** Menü çubuğu simgesine sol tıklayınca proxy açılır ya da kapanır. Sağ tık (veya Control+tık) menüyü açar.
- **Net durum:** Kep simgesi, üniversitenizin kısa adı ve yeşil (açık) ya da kırmızı (kapalı) nokta.
- **Otomatik (PAC) ya da manuel** HTTP/HTTPS proxy, proxy kullanılmayacak adres listesiyle.
- **Sistemden Al:** Mac'inizde kayıtlı proxy ayarlarını forma doldurur.
- **Şifre sorulmaz:** Ağ ayarlarını imzalı küçük bir yardımcı servis değiştirir. Bunun için bir kez onay vermeniz yeterli.
- İsteğe bağlı **Touch ID** onayı, **girişte otomatik başlatma** ve yerleşik **Kaldır…** seçeneği.
- Türkçe ve İngilizce arayüz. Sistem dilinize göre otomatik seçilir.

<p align="center">
  <img src="docs/settings-tr.png" width="380" alt="Ayarlar penceresi: otomatik (PAC) proxy">
  &nbsp;
  <img src="docs/settings-manual-tr.png" width="380" alt="Ayarlar penceresi: manuel proxy">
</p>
<p align="center"><sub>Otomatik (PAC) ve manuel proxy ayarları</sub></p>

### Gereksinimler

macOS 13 Ventura veya üstü. Apple Silicon ve Intel desteklenir.

### Kurulum

1. [Releases](../../releases/latest) sayfasından `SimpleCampusProxy-<sürüm>.dmg` dosyasını indirin.
2. DMG'yi açın ve **Simple Campus Proxy**'yi **Uygulamalar** klasörüne sürükleyin.
3. Uygulamayı Uygulamalar klasöründen açın. İlk açılışta ayarlar penceresi gelir. Üniversite adını, menü
   çubuğu için kısa bir yazıyı ve proxy bilgilerini girin ya da **Sistemden Al**'a basın. Sonra **Kaydet**'e basın.
4. Proxy'yi ilk kez açtığınızda macOS yardımcı servis için izin ister. **Sistem Ayarları › Genel › Giriş Öğeleri
   ve Genişletmeler** bölümünde **Simple Campus Proxy**'yi açın, sonra simgeye tekrar tıklayın.

Uygulama Developer ID ile imzalıdır ve Apple tarafından notarize edilmiştir.

> Uygulama Uygulamalar klasöründen çalışmalıdır. Başka bir yerden açılırsa sizi uyarır.

### Proxy kullanıcı adı ve parolası

Üniversitenizin proxy'si giriş gerektiriyorsa, ilk bağlantıda tarayıcınız ya da macOS kullanıcı adı ve
parola sorar. Bu istem uygulamadan değil, proxy sunucusundan gelir. macOS bilgileri Anahtar Zinciri'ne
kaydedebilir. Simple Campus Proxy bu bilgileri görmez ve saklamaz.

### Kaldırma

Menü çubuğu simgesine sağ tıklayıp **Kaldır…** seçin. Bu işlem proxy'yi kapatır; yardımcı servisi, giriş
öğesini ve ayarlarınızı siler; uygulamayı Çöp Sepeti'ne taşır. Yalnızca uygulamayı silerseniz yardımcı
servis kaydı Mac'inizde kalır.

### Güvenlik

- Yardımcı servis root olarak çalışır ama yalnızca üç şey yapabilir: otomatik (PAC) proxy ayarlamak,
  manuel proxy ayarlamak ve proxy'leri kapatmak. Uygulamadan gelen her girdiyi kendisi yeniden doğrular.
  `networksetup`'ı kabuk üzerinden değil, argüman listesiyle çağırır.
- Uygulama ve yardımcı servis birbirinin kod imzasını doğrular. Yardımcı servis yalnızca aynı ekip
  tarafından imzalanmış bu uygulamanın bağlantısını kabul eder; uygulama da yalnızca aynı imzayı taşıyan
  yardımcıyla konuşur.
- `sudo`, sudoers kaydı ya da AppleScript "with administrator privileges" kullanılmaz.
- Uygulamanın kendine ait ağ trafiği, analitiği ya da veri toplaması yoktur.

### Kaynaktan derleme

Yukarıdaki İngilizce **Building from source** bölümüne bakın.

### Lisans

[MIT](LICENSE) © 2026 Savaş Gül
