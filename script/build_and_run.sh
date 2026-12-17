#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mode="${1:-run}"
bundle="$PWD/dist/JoyCheck.app"
executable="$bundle/Contents/MacOS/JoyCheck"
if [[ "$mode" != "--package" && -x "$executable" ]]; then
    pkill -f -x "$executable" || true
fi
configuration=debug
if [[ "$mode" == "--package" ]]; then
    configuration=release
fi
swift build -c "$configuration" --product JoyCheck
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
iconset=".build/JoyCheck.iconset"
mkdir -p "$iconset"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" Assets/JoyCheck.png --out "$iconset/icon_${size}x${size}.png" >/dev/null
    retina=$((size * 2))
    sips -z "$retina" "$retina" Assets/JoyCheck.png --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$bundle/Contents/Resources/JoyCheck.icns"
cp -f "$(swift build -c "$configuration" --show-bin-path)/JoyCheck" "$executable"
cp script/Info.plist "$bundle/Contents/Info.plist"
codesign --force --sign - "$bundle"
case "$mode" in
    --package) ./script/package.sh ;;
    --debug) lldb -- "$executable" ;;
    --verify) open -n "$bundle"
        sleep 2
        pgrep -x JoyCheck ;;
    --logs|--telemetry) open -n "$bundle"
        /usr/bin/log stream --info --predicate 'process == "JoyCheck"' ;;
    run) open -n "$bundle" ;;
    *) exit 2 ;;
esac
