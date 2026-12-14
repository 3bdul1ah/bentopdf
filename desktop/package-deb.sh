#!/usr/bin/env bash
set -euo pipefail

desktop_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
runtime=$(realpath -- "${1:?Pass a prepared Electron runtime directory}")
sandbox=$(realpath -- "${2:?Pass the matching Electron chrome-sandbox binary}")
output=$(realpath -m -- "${3:?Pass the output .deb path}")
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT

install -d -m755 "$stage"/{DEBIAN,usr/bin,usr/lib/bentopdf-desktop,usr/share/applications,usr/share/doc/bentopdf-desktop,usr/share/icons/hicolor/512x512/apps}
cp -a -- "$runtime/." "$stage/usr/lib/bentopdf-desktop/"
rm -f -- "$stage/usr/lib/bentopdf-desktop/chrome-sandbox"
chmod -R u=rwX,go=rX "$stage/usr/lib/bentopdf-desktop"
install -m4755 "$sandbox" "$stage/usr/lib/bentopdf-desktop/chrome-sandbox"
install -m755 "$desktop_dir/launcher" "$stage/usr/bin/bentopdf"
install -m644 "$desktop_dir/bentopdf.desktop" "$stage/usr/share/applications/"
install -m644 "$runtime/resources/app/site/images/favicon-512x512.png" "$stage/usr/share/icons/hicolor/512x512/apps/bentopdf.png"
install -m644 "$runtime/resources/app/LICENSE" "$stage/usr/share/doc/bentopdf-desktop/copyright"
install -m644 "$desktop_dir/assets/Noto-LICENSE" "$stage/usr/share/doc/bentopdf-desktop/Noto-LICENSE"
tar -xOzf "$desktop_dir/assets/coherentpdf-2.5.5.tgz" package/LICENSE.md > "$stage/usr/share/doc/bentopdf-desktop/CoherentPDF-LICENSE"
install -m644 "$desktop_dir/THIRD-PARTY.md" "$stage/usr/share/doc/bentopdf-desktop/"
install -m644 "$desktop_dir/control" "$stage/DEBIAN/control"
printf 'Installed-Size: %s\n' "$(du -sk "$stage/usr" | cut -f1)" >> "$stage/DEBIAN/control"

desktop-file-validate "$stage/usr/share/applications/bentopdf.desktop"
dpkg-deb --root-owner-group -Zzstd -z9 --threads-max=2 --build "$stage" "$output"
