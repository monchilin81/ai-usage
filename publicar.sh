#!/bin/zsh
# Prepara AI Usage para descargarla: la compila para Apple Silicon e Intel,
# la firma con el certificado «Developer ID Application», la manda a Apple a notarizar
# y deja «build/AI-Usage.zip» listo para subirlo a GitHub Releases.
# Necesita, una sola vez, las credenciales guardadas en el llavero con:
#   xcrun notarytool store-credentials ai-usage --apple-id <correo> --team-id <equipo>
set -e
cd "${0:A:h}"
perfil="${PERFIL:-ai-usage}"
app="build/AI Usage.app"
zip="build/AI-Usage.zip"

# Se usa la huella del certificado (el nombre lleva tilde y da problemas al copiarlo).
identidad=$(security find-identity -v -p codesigning | grep -m1 "Developer ID Application" | awk '{print $2}')
if [[ -z "$identidad" ]]; then echo "Falta el certificado «Developer ID Application» en el llavero."; exit 1; fi

# Hasta que Apple no la dé por buena no hay zip: así no se puede subir una a medias ni la de la versión anterior.
rm -f "$zip"
swift test
./construir.sh
# Binarios universales (Apple Silicon e Intel) en lugar de los de un solo procesador.
swift build -c release --arch arm64 --arch x86_64
bin=$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)
ext="$app/Contents/PlugIns/MiUsoWidget.appex"
cp "$bin/MiUso" "$app/Contents/MacOS/MiUso"
cp "$bin/MiUsoWidget" "$ext/Contents/MacOS/MiUsoWidget"
# Fuera los datos de depuración: llevan las rutas de las carpetas de este Mac.
strip -S "$app/Contents/MacOS/MiUso" "$ext/Contents/MacOS/MiUsoWidget"
for b in "$app/Contents/MacOS/MiUso" "$ext/Contents/MacOS/MiUsoWidget"; do
  otool -l "$b" | awk '/cmd LC_RPATH/{r=1} r&&$1=="path"{print $2; r=0}' | grep '^/Applications/Xcode' | sort -u | while read -r r; do install_name_tool -delete_rpath "$r" "$b"; done
done
if LC_ALL=C grep -aqE "/Users/|/private/|/var/folders/|/Applications/" "$app/Contents/MacOS/MiUso" "$ext/Contents/MacOS/MiUsoWidget"; then echo "Quedan rutas de este Mac dentro del programa."; exit 1; fi

codesign --force --options runtime --timestamp --entitlements Recursos/Widget.entitlements --sign "$identidad" "$ext"
codesign --force --options runtime --timestamp --sign "$identidad" "$app"
codesign --verify --deep --strict --verbose=2 "$app"

envio="build/para-notarizar.zip"
rm -f "$envio"
ditto -c -k --norsrc --noextattr --noqtn --keepParent "$app" "$envio"
xcrun notarytool submit "$envio" --keychain-profile "$perfil" --wait
rm -f "$envio"
xcrun stapler staple "$app"
spctl --assess --type execute --verbose "$app"

# El zip final lleva la app con el resultado de la notarización dentro, y sin los archivos «._» de macOS,
# que rompen la firma si se descomprime con otro programa.
ditto -c -k --norsrc --noextattr --noqtn --keepParent "$app" "$zip"
# Última comprobación, con lo que recibirá la gente: descomprimido con «unzip», firmado, aceptado por Apple y sin rutas.
prueba=$(mktemp -d)
unzip -q "$zip" -d "$prueba"
codesign --verify --deep --strict "$prueba/AI Usage.app"
xcrun stapler validate "$prueba/AI Usage.app"
spctl --assess --type execute "$prueba/AI Usage.app"
if LC_ALL=C grep -raqE "/Users/|/private/|/var/folders/" "$prueba/AI Usage.app"; then rm -f "$zip"; echo "Quedan rutas de este Mac dentro de la app."; exit 1; fi
echo "Listo: $zip"
echo "Cuando esté subido a GitHub Releases, pon la versión en «version» de avisos/avisos.json: así se avisa a quien tenga una anterior."
