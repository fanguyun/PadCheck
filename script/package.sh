#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(plutil -extract CFBundleShortVersionString raw script/Info.plist)
arch=$(uname -m)
release="JoyCheck-$version"
image="$release-$arch.dmg"
source="$release-source.zip"
stage=$(mktemp -d .build/release.XXXXXXXX)
mkdir "$stage/image" "$stage/JoyCheck"
codesign --verify --strict dist/JoyCheck.app
ditto dist/JoyCheck.app "$stage/image/JoyCheck.app"
ln -s /Applications "$stage/image/Applications"
hdiutil create -volname "JoyCheck $version" -srcfolder "$stage/image" -format UDZO -fs HFS+ "$stage/$image"
hdiutil verify "$stage/$image"
cp Package.swift README.md .gitignore "$stage/JoyCheck/"
mkdir -p "$stage/JoyCheck/Sources/JoyCheck" "$stage/JoyCheck/Assets" "$stage/JoyCheck/script"
cp Sources/JoyCheck/*.swift "$stage/JoyCheck/Sources/JoyCheck/"
cp Assets/JoyCheck.png Assets/JoyCheck.svg "$stage/JoyCheck/Assets/"
cp script/Info.plist script/build_and_run.sh script/package.sh "$stage/JoyCheck/script/"
ditto -c -k --keepParent --norsrc "$stage/JoyCheck" "$stage/$source"
unzip -tq "$stage/$source"
mv -f "$stage/$image" "$stage/$source" dist/
