#!/bin/zsh
# Compila AI Usage y crea «build/AI Usage.app», firmada solo para este Mac.
# Con «./construir.sh instalar», además la lleva a Aplicaciones.
set -e
cd "${0:A:h}"
python3 textos.py
swift build -c release
app="build/AI Usage.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/MiUso" "$app/Contents/MacOS/"
ext="$app/Contents/PlugIns/MiUsoWidget.appex"
mkdir -p "$ext/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/MiUsoWidget" "$ext/Contents/MacOS/"
cp -R Recursos/animaciones "$app/Contents/Resources/"
[[ -f Recursos/AppIcon.icns ]] && cp Recursos/AppIcon.icns "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.damianvidal.miuso</string>
<key>CFBundleName</key><string>AI Usage</string>
<key>CFBundleDisplayName</key><string>AI Usage</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleExecutable</key><string>MiUso</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.7</string>
<key>CFBundleVersion</key><string>16</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>es</string><string>ca</string><string>en</string><string>fr</string><string>de</string></array>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
cat > "$ext/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.damianvidal.miuso.widget</string>
<key>CFBundleName</key><string>MiUsoWidget</string>
<key>CFBundleDisplayName</key><string>AI Usage</string>
<key>CFBundleExecutable</key><string>MiUsoWidget</string>
<key>CFBundlePackageType</key><string>XPC!</string>
<key>CFBundleShortVersionString</key><string>0.7</string>
<key>CFBundleVersion</key><string>16</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>es</string><string>ca</string><string>en</string><string>fr</string><string>de</string></array>
<key>CFBundleSupportedPlatforms</key><array><string>MacOSX</string></array>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>NSExtension</key><dict><key>NSExtensionPointIdentifier</key><string>com.apple.widgetkit-extension</string></dict>
</dict></plist>
P
# Primero el widget, con su jaula: solo puede leer la carpeta de datos de AI Usage.
codesign --force --options runtime --entitlements Recursos/Widget.entitlements --sign - "$ext"
codesign --force --options runtime --sign - "$app"
codesign --verify --deep --strict "$app"
if [[ "$1" == instalar ]]; then
  if pgrep -xq MiUso; then echo "AI Usage está abierta: ciérrala antes de instalar."; exit 1; fi
  destino="/Applications/AI Usage.app"
  rm -rf "$destino" && mv "$app" "$destino" && app="$destino"
fi
echo "Lista: $app"
