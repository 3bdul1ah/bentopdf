#!/usr/bin/env bash
set -euo pipefail

desktop=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source_dir=$(realpath -- "$desktop/..")
if [ ! -f "$source_dir/package-lock.json" ]; then
    source_dir=$(realpath -- "$source_dir/bentopdf")
fi
output=$(realpath -m -- "${1:-bentopdf-desktop_2.8.12-1_amd64.deb}")
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

electron_version=45.7.0
electron_checksum=12d485d751fd7b301898d7186704f8826e639d9d246be12edc7f3bb0090e768d
zip="$work/electron.zip"
runtime="$work/runtime"

if [ -n "${BENTOPDF_ELECTRON_ZIP:-}" ]; then
    cp -- "$BENTOPDF_ELECTRON_ZIP" "$zip"
else
    curl -fL "https://github.com/electron/electron/releases/download/v$electron_version/electron-v$electron_version-linux-x64.zip" -o "$zip"
fi
printf '%s  %s\n' "$electron_checksum" "$zip" | sha256sum -c -
unzip -q "$zip" -d "$runtime"
install -d "$runtime/resources/app"
cp -- "$desktop/main.cjs" "$desktop/package.json" "$source_dir/LICENSE" "$runtime/resources/app/"
app_site="$runtime/resources/app/site"

export SIMPLE_MODE=true
export VITE_WASM_PYMUPDF_URL=app://bentopdf/wasm/pymupdf/
export VITE_WASM_GS_URL=app://bentopdf/wasm/gs/
export VITE_WASM_CPDF_URL=app://bentopdf/wasm/cpdf/
export VITE_TESSERACT_WORKER_URL=app://bentopdf/wasm/ocr/worker.min.js
export VITE_TESSERACT_CORE_URL=app://bentopdf/wasm/ocr/core
export VITE_TESSERACT_LANG_URL=app://bentopdf/wasm/ocr/lang-data
export VITE_TESSERACT_AVAILABLE_LANGUAGES=eng
export VITE_OCR_FONT_BASE_URL=app://bentopdf/wasm/ocr/fonts

(
    cd -- "$source_dir"
    if [ -e dist ] || [ -L dist ]; then
        printf '%s\n' 'Use a fresh extraction of the source archive. A dist directory already exists.' >&2
        exit 1
    fi
    trap 'if [ -L dist ] && [ "$(readlink dist)" = "$app_site" ]; then unlink dist; fi' EXIT
    HUSKY=0 npm ci --ignore-scripts --allow-remote=all --no-audit --no-fund
    node scripts/generate-static-tool-links.mjs
    npm run build:docker -- --outDir "$app_site"
    ln -s -- "$app_site" dist
    NODE_OPTIONS=--max-old-space-size=3072 node scripts/generate-i18n-pages.mjs

    wasm="$app_site/wasm"
    mkdir -p "$wasm"/{pymupdf,gs,cpdf,ocr/{core,lang-data,fonts}}
    tar -xzf bentopdf-airgap-bundle/bentopdf-pymupdf-wasm-0.11.16.tgz -C "$wasm/pymupdf" --strip-components=1
    tar -xzf bentopdf-airgap-bundle/bentopdf-gs-wasm-0.1.1.tgz -C "$wasm/gs" --strip-components=2 package/assets
    tar -xzf "$desktop/assets/coherentpdf-2.5.5.tgz" -C "$wasm/cpdf" --strip-components=2 package/dist
    cp -- node_modules/tesseract.js/dist/worker.min.js "$wasm/ocr/"
    cp -a -- node_modules/tesseract.js-core/. "$wasm/ocr/core/"
    cp -- "$desktop/assets/eng.traineddata.gz" "$wasm/ocr/lang-data/"
    cp -- "$desktop/assets/NotoSans-Regular.ttf" "$wasm/ocr/fonts/"
)

cp -- "$runtime/chrome-sandbox" "$work/chrome-sandbox"
"$desktop/package-deb.sh" "$runtime" "$work/chrome-sandbox" "$output"
