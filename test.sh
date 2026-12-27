#!/bin/bash
# Test the default duxxed patch against both original APKs. Never sign or install here.
set -eu
cd "$(dirname "$0")"
: "${JAVA_HOME:=/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home}"
: "${ANDROID_HOME:=$HOME/Library/Android/sdk}"
export JAVA_HOME ANDROID_HOME
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/build-tools/36.0.0:$PATH"
jarfile="${MORPHE_JAR:-build/morphe-desktop-2.9.0-all.jar}"
echo "3da858a137836cf0c98499183320d8689a4df90c7fc62e560156ff6c9d4b54bd  $jarfile" | shasum -a 256 -c -
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for arch in arm64 arm; do
    apk="${1:-$HOME/Downloads}/Едадил+26.50.0+($arch).apk"
    code=47103
    abi=arm64-v8a
    if [ "$arch" = arm ]; then code=47101; abi=armeabi-v7a; fi
    apksigner verify --print-certs "$apk" | grep -F 'certificate SHA-256 digest: 51ccadf967c6eec705ac6f62c7f0d98d79c6dc827dc6a947a9c1c15997c9442d'
    aapt dump badging "$apk" | grep -F "name='com.edadeal.android' versionCode='$code' versionName='26.50.0'"
    mode=duxxed
    out="$tmp/$mode-$arch.apk"
    java -Xmx2400m -jar "$jarfile" patch -p edadeal-duxxed-1.0.1.mpp --unsigned -o "$out" "$apk"
    aapt dump badging "$out" | grep -F "name='com.edadeal.android.duxxed' versionCode='$code' versionName='26.50.0'"
    aapt dump badging "$out" | grep -F "native-code: '$abi'"
    zipalign -c -P 16 4 "$out"
    python3 - "$mode" "$out" "$apk" <<'PY'
import sys, zipfile, pathlib
mode, out, apk = sys.argv[1:]
with zipfile.ZipFile(out) as z, zipfile.ZipFile(apk) as original:
    libs = [x for x in original.namelist() if x.endswith('.so')]
    assert libs and all(z.read(i) == original.read(i) for i in libs)
    icons = {p.read_bytes() for p in pathlib.Path('assets/duck').glob('*')}
    matches = {z.read(i) for i in z.namelist() if i.endswith(('.webp','.png'))} & icons
    assert icons and matches == icons
    dex = [z.read(i) for i in z.namelist() if i.endswith('.dex')]
    assert any(b'duxxedScanner' in b for b in dex)
    assert any(b'duxxedSearch' in b for b in dex)
    assert any(b'https://ads.invalid/' in b for b in dex)
    print('PASS', mode, pathlib.Path(apk).name)
PY
done
