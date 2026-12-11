#!/bin/zsh
# Simple Campus Proxy derleme betiği.
#
#   ./build.sh            Derler, imzalar, /Applications içine kurar ve başlatır.
#   ./build.sh --release  Ayrıca Developer ID ile imzalar, Apple'a notarize ettirir
#                         ve dağıtıma hazır bir DMG üretir (build/ klasörüne).
#
# Release için bir kez:  xcrun notarytool store-credentials SimpleCampusProxy \
#                          --apple-id <apple-id> --team-id V8SJ9D6F7Z
set -euo pipefail
cd "$(dirname "$0")"

NAME="Simple Campus Proxy"
VERSION="1.1.2"
BUILD_NUMBER="6"
BUNDLE_ID="com.savasgul.SimpleCampusProxy"      # Shared/HelperProtocol.swift içindeki IDs ile aynı olmalı
HELPER_ID="$BUNDLE_ID.Helper"
NOTARY_PROFILE="SimpleCampusProxy"
RELEASE=0; [[ "${1:-}" == "--release" ]] && RELEASE=1

OUT="build"
APP="$OUT/$NAME.app"
rm -rf "$OUT"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Library/LaunchDaemons" "$OUT/obj"

# --- İmza kimliği: Developer ID varsa o, yoksa Apple Development ---
pick_identity() { security find-identity -v -p codesigning | grep "$1" | head -1 | awk '{print $2}' || true; }
IDENTITY="${SIGN_IDENTITY:-$(pick_identity 'Developer ID Application')}"
IDENTITY_KIND="Developer ID"
if [[ -z "$IDENTITY" ]]; then
    (( RELEASE )) && { echo "HATA: --release için 'Developer ID Application' sertifikası gerekli."; exit 1; }
    IDENTITY="$(pick_identity 'Apple Development')"
    IDENTITY_KIND="Apple Development"
fi
[[ -z "$IDENTITY" ]] && { echo "HATA: Kod imzalama sertifikası bulunamadı."; exit 1; }
echo "İmza: $IDENTITY_KIND ($IDENTITY)"

# --- Derleme (Apple Silicon + Intel) ---
build_universal() {   # build_universal <çıktı> <kaynaklar...>
    local out="$1"; shift
    local base="$OUT/obj/$(basename "$out")"
    for arch in arm64 x86_64; do
        swiftc -O -target "$arch-apple-macos13.0" "$@" -o "$base-$arch"
    done
    lipo -create "$base-arm64" "$base-x86_64" -output "$out"
}
echo "Derleniyor…"
build_universal "$APP/Contents/MacOS/SimpleCampusProxy"       Shared/*.swift App/*.swift
build_universal "$APP/Contents/MacOS/SimpleCampusProxyHelper" Shared/*.swift Helper/*.swift

# --- Kaynaklar ---
sed -e "s|__BUNDLE_ID__|$BUNDLE_ID|g" -e "s|__VERSION__|$VERSION|g" -e "s|__BUILD__|$BUILD_NUMBER|g" \
    Support/Info.plist > "$APP/Contents/Info.plist"
sed -e "s|__BUNDLE_ID__|$BUNDLE_ID|g" -e "s|__HELPER_ID__|$HELPER_ID|g" \
    Support/Helper.plist > "$APP/Contents/Library/LaunchDaemons/$HELPER_ID.plist"
cp -R Resources/*.lproj "$APP/Contents/Resources/"
cp Support/AppIcon.icns "$APP/Contents/Resources/"
plutil -lint -s "$APP/Contents/Info.plist" "$APP/Contents/Library/LaunchDaemons/$HELPER_ID.plist" \
    "$APP"/Contents/Resources/*.lproj/Localizable.strings

# --- İmzalama (önce yardımcı, sonra uygulama; hardened runtime) ---
TS=(--timestamp=none); (( RELEASE )) && TS=(--timestamp)
codesign --force --options runtime "${TS[@]}" --identifier "$HELPER_ID" --sign "$IDENTITY" \
    "$APP/Contents/MacOS/SimpleCampusProxyHelper"
codesign --force --options runtime "${TS[@]}" --sign "$IDENTITY" "$APP"
codesign --verify --strict --deep "$APP"
echo "İmza doğrulandı."

if (( RELEASE )); then
    # --- DMG + notarization ---
    DMG="$OUT/SimpleCampusProxy-$VERSION.dmg"
    STAGE="$OUT/dmg"
    mkdir -p "$STAGE"
    ditto "$APP" "$STAGE/$NAME.app"
    ln -s /Applications "$STAGE/Applications"
    hdiutil create -volname "$NAME" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
    codesign --force --timestamp --sign "$IDENTITY" "$DMG"
    echo "Apple'a notarization için gönderiliyor (birkaç dakika sürebilir)…"
    xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
    spctl -a -t open --context context:primary-signature -v "$DMG"
    echo "Hazır: $DMG"
else
    # --- Yerel kurulum ---
    pkill -x SimpleCampusProxy 2>/dev/null || true
    sleep 0.5
    rm -rf "/Applications/$NAME.app"
    ditto "$APP" "/Applications/$NAME.app"
    open "/Applications/$NAME.app"
    echo "Kuruldu ve başlatıldı: /Applications/$NAME.app"
fi
